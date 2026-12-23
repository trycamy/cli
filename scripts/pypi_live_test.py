#!/usr/bin/env python3
"""scripts/pypi_live_test.py: check a version of camy as PyPI serves it.

    python3 scripts/pypi_live_test.py <version>

It compares every file inside the four wheels on PyPI with what this checkout
builds from the GitHub Release's tarballs, reads each wheel's attestation, and
installs, runs and removes camy with pip, uv, uvx and pipx, in a folder of its
own that it deletes afterwards. Nothing on this computer outside that folder
is changed.

The tarballs are checked against the release's SHA256SUMS-<version>. That
manifest's own signatures are what docs/verifying-releases.md checks; this
script does not repeat them.

The last line says "all good" only when every part ran and passed. A tool
that is not installed here is named as not run, and the exit code is 0. Any
failed check exits 1. A part that cannot finish (a missing version, no
network, a tool that hangs) is a failed check, and the other parts still run,
with one exception: nothing is installed or run unless all four wheels and
their attestations passed first. pip then installs from PyPI and is given
their digests, so it takes only a file that was checked; uv, uvx and pipx
install the checked file itself. An installed camy is run only if it is the
binary that was checked.

Standard library only, Python 3.9 or later.
"""

from __future__ import annotations

import base64
import hashlib
import importlib.util
import io
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.error
import urllib.request
import zipfile
from pathlib import Path
from typing import Callable

RELEASES = "https://github.com/trycamy/cli/releases/download"
# scripts/build-pypi.py, for the files a wheel of this checkout must hold
_spec = importlib.util.spec_from_file_location("build_pypi", Path(__file__).resolve().parent / "build-pypi.py")
build_pypi = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(build_pypi)
PUBLISHER = {"kind": "GitHub", "repository": "trycamy/cli", "workflow": "release-mirror.yml", "environment": "pypi"}
PLATFORMS = {
    "darwin_arm64": "macosx_13_0_arm64",
    "darwin_amd64": "macosx_13_0_x86_64",
    "linux_arm64": "manylinux_2_17_aarch64.manylinux2014_aarch64.musllinux_1_1_aarch64",
    "linux_amd64": "manylinux_2_17_x86_64.manylinux2014_x86_64.musllinux_1_1_x86_64",
}

failures: list[str] = []
not_run: list[str] = []
# sha256 of each wheel on PyPI, once all four have passed check_files
verified: dict[str, str] = {}
# the bytes of each wheel that passed, to install from, and its binary's sha256
wheels: dict[str, bytes] = {}
binaries: dict[str, str] = {}
HOSTS = {("Darwin", "arm64"): "darwin_arm64", ("Darwin", "x86_64"): "darwin_amd64",
         ("Linux", "aarch64"): "linux_arm64", ("Linux", "x86_64"): "linux_amd64"}


def ok(text: str) -> None:
    print(f"ok    {text}")


def bad(text: str) -> None:
    failures.append(text)
    print(f"FAIL  {text}")


def part(name: str, check: Callable[..., None], *args: object) -> None:
    """Run one part. Whatever stops it is reported, and the next part runs."""
    try:
        check(*args)
    except Exception as error:  # the point is to report any of them
        bad(f"{name}: {type(error).__name__}: {error}")


def get(url: str, accept: str = "") -> bytes:
    if not url.startswith("https://"):
        raise ValueError(f"not https: {url}")
    request = urllib.request.Request(url, headers={"Accept": accept} if accept else {})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def member(tarball: bytes, name: str) -> bytes:
    with tarfile.open(fileobj=io.BytesIO(tarball), mode="r:gz") as tar:
        for entry in tar:
            if entry.name in (name, "./" + name) and entry.isreg():
                handle = tar.extractfile(entry)
                if handle is not None:
                    return handle.read()
    raise ValueError(f"no {name} in the tarball")


def check_files(version: str) -> None:
    """The four wheels on PyPI hold the GitHub Release's binaries."""
    listing = json.loads(get(f"https://pypi.org/pypi/camy/{version}/json"))
    files = {f["filename"]: f for f in listing["urls"]}
    want = {f"camy-{version}-py3-none-{tag}.whl": tarball for tarball, tag in PLATFORMS.items()}
    if sorted(files) != sorted(want):
        bad(f"PyPI lists {sorted(files)}, not the four wheels")
        return
    ok("PyPI lists four wheels and no source package")
    manifest = {}
    for line in get(f"{RELEASES}/v{version}/SHA256SUMS-{version}").decode("utf-8").splitlines():
        parts = line.split()
        if len(parts) == 2:
            manifest[parts[1].lstrip("*")] = parts[0]
    before = len(failures)
    for name, plat in want.items():
        part(name, check_wheel, version, files[name], plat, manifest)
        part(f"{name}: attestation", check_attestation, version, name, files[name]["digests"]["sha256"])
    if len(failures) == before:
        verified.update({name: files[name]["digests"]["sha256"] for name in want})


def check_wheel(version: str, file: dict, plat: str, manifest: dict[str, str]) -> None:
    """One wheel on PyPI holds exactly the files this checkout builds from its
    tarball: the same names in the same order, and the same bytes in each."""
    name, tarball_name = file["filename"], f"camy_{version}_{plat}.tar.gz"
    wheel = get(file["url"])
    if sha256(wheel) != file["digests"]["sha256"]:
        bad(f"{name}: the download does not match PyPI's own digest")
        return
    tarball = get(f"{RELEASES}/v{version}/{tarball_name}")
    if manifest.get(tarball_name) != sha256(tarball):
        bad(f"{tarball_name}: does not match SHA256SUMS-{version}")
        return
    want = build_pypi.wheel_files(version, build_pypi.PLATFORMS[plat], member(tarball, "camy"), member(tarball, "THIRD-PARTY-NOTICES.md"))
    with zipfile.ZipFile(io.BytesIO(wheel)) as archive:
        names = archive.namelist()
        if names != [path for path, _, _ in want]:
            bad(f"{name}: it holds {names}, not the files a wheel of {version} holds")
            return
        differ = [path for path, data, _ in want if archive.read(path) != data]
    if differ:
        bad(f"{name}: these files are not what this checkout builds from {tarball_name}: {', '.join(differ)} "
            "(run this from the commit the version was published from)")
    else:
        ok(f"{name}: every file in it is what this checkout builds from {tarball_name}")
        wheels[name] = wheel
        binaries[name] = sha256(member(tarball, "camy"))


def check_attestation(version: str, name: str, digest: str) -> None:
    """PyPI holds an attestation for the file, from this repository's workflow,
    and its statement names this file with this sha256.

    PyPI verifies the attestation's signature when the file is uploaded. This
    reads back whose it is and what it is about; it does not check the
    signature again.
    """
    url = f"https://pypi.org/integrity/camy/{version}/{name}/provenance"
    try:
        provenance = json.loads(get(url, "application/vnd.pypi.integrity.v1+json"))
    except urllib.error.HTTPError as error:
        bad(f"{name}: no attestation on PyPI (HTTP {error.code})")
        return
    for bundle in provenance.get("attestation_bundles") or []:
        publisher = bundle.get("publisher") or {}
        if not all(publisher.get(k) == v for k, v in PUBLISHER.items()):
            continue
        for attestation in bundle.get("attestations") or []:
            statement = json.loads(base64.b64decode(attestation["envelope"]["statement"]))
            for subject in statement.get("subject") or []:
                if subject.get("name") == name and (subject.get("digest") or {}).get("sha256") == digest:
                    ok(f"{name}: attested by trycamy/cli, release-mirror.yml, environment pypi, for this sha256")
                    return
    bad(f"{name}: no attestation from trycamy/cli's release-mirror.yml in the pypi environment names this file and its sha256")


def run(cmd: list[str], env: dict[str, str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=600)


def check_camy(label: str, camy: list[str], env: dict[str, str], version: str, update: str, binary: str = "") -> None:
    """camy runs at this version and names its installer's own update command.
    When camy[0] is the installed file, it is run only if it is the binary that
    was checked (binary: its sha256)."""
    if binary and sha256(Path(os.path.realpath(camy[0])).read_bytes()) != binary:
        bad(f"{label}: the camy it installed is not the binary that was checked; not run")
        return
    shown = run([*camy, "--version"], env)
    # uvx says what it installed before camy prints its own line
    lines = shown.stdout.splitlines() or [""]
    first = next((line for line in lines if line.startswith("camy v")), lines[0])
    if shown.returncode == 0 and first.startswith(f"camy v{version} "):
        ok(f"{label}: runs as {first}")
    else:
        bad(f"{label}: camy --version gave {first!r} (exit {shown.returncode})")
    updated = run([*camy, "update"], env)
    if updated.returncode == 2 and update in updated.stdout:
        ok(f"{label}: camy update names `{update}`")
    else:
        bad(f"{label}: camy update did not name `{update}` (exit {updated.returncode}): {updated.stdout.strip()!r}")


def check_installs(version: str, work: Path, plat: str) -> None:
    """Install, run and remove, with each tool this computer has. pip installs
    from PyPI and takes only a file whose sha256 was checked. uv, uvx and pipx
    install that checked file itself, from the work folder."""
    home = work / "home"
    home.mkdir()
    name = f"camy-{version}-py3-none-{PLATFORMS[plat]}.whl"
    local, binary = work / name, binaries[name]
    local.write_bytes(wheels[name])
    base = {"HOME": str(home), "PATH": os.environ.get("PATH", ""), "TERM": "dumb", "NO_COLOR": "1",
            "PIP_DISABLE_PIP_VERSION_CHECK": "1", "PIP_NO_CACHE_DIR": "1", "PIP_CONFIG_FILE": "/dev/null",
            "PIPX_HOME": str(work / "pipx"), "PIPX_BIN_DIR": str(work / "pipx-bin"), "PIPX_MAN_DIR": str(work / "pipx-man"),
            "UV_TOOL_DIR": str(work / "uv-tools"), "UV_TOOL_BIN_DIR": str(work / "uv-bin"), "UV_CACHE_DIR": str(work / "uv-cache"),
            "UV_NO_CONFIG": "1"}
    part("pip", check_pip, version, work, base, binary)
    if shutil.which("uv"):
        part("uv", check_uv, version, work, base, str(local), binary)
    else:
        not_run.append("uv")
    if shutil.which("uvx"):
        part("uvx", check_camy, "uvx", ["uvx", "--from", str(local), "camy"], base, version, "uvx camy@latest")
    else:
        not_run.append("uvx")
    if shutil.which("pipx"):
        part("pipx", check_pipx, version, work, base, str(local), binary)
    else:
        not_run.append("pipx")


def check_pip(version: str, work: Path, base: dict[str, str], binary: str) -> None:
    venv = work / "venv"
    made = run([sys.executable, "-m", "venv", str(venv)], base)
    # pip takes only a file whose sha256 is one of the four just checked
    wanted = work / "requirements.txt"
    wanted.write_text(f"camy=={version} " + " ".join(f"--hash=sha256:{d}" for d in verified.values()) + "\n", encoding="utf-8")
    installed = run([str(venv / "bin" / "pip"), "install", "--require-hashes", "-r", str(wanted)], base) if made.returncode == 0 else made
    if installed.returncode != 0:
        bad(f"pip: install failed: {installed.stdout.strip()[-300:]!r}")
    else:
        check_camy("pip", [str(venv / "bin" / "camy")], base, version, "pip install --upgrade camy", binary)
        if sha256((venv / "bin" / "camy").read_bytes()) != binary:
            return
        module = run([str(venv / "bin" / "python"), "-m", "camy", "--version"], base)
        if module.returncode == 0 and module.stdout.startswith(f"camy v{version} "):
            ok("pip: python -m camy runs the same binary")
        else:
            bad(f"pip: python -m camy gave {module.stdout.strip()!r}")
        run([str(venv / "bin" / "pip"), "uninstall", "-y", "camy"], base)
        if (venv / "bin" / "camy").exists():
            bad("pip: pip uninstall left bin/camy behind")
        else:
            ok("pip: pip uninstall removes it")


def check_uv(version: str, work: Path, base: dict[str, str], local: str, binary: str) -> None:
    installed = run(["uv", "tool", "install", local], base)
    camy = work / "uv-bin" / "camy"
    if installed.returncode != 0 or not camy.exists():
        bad(f"uv: tool install failed: {installed.stdout.strip()[-300:]!r}")
        return
    check_camy("uv", [str(camy)], base, version, "uv tool upgrade camy", binary)
    run(["uv", "tool", "uninstall", "camy"], base)
    if camy.exists():
        bad("uv: uv tool uninstall left camy behind")
    else:
        ok("uv: uv tool uninstall removes it")


def check_pipx(version: str, work: Path, base: dict[str, str], local: str, binary: str) -> None:
    installed = run(["pipx", "install", local], base)
    camy = work / "pipx-bin" / "camy"
    if installed.returncode != 0 or not camy.exists():
        bad(f"pipx: install failed: {installed.stdout.strip()[-300:]!r}")
        return
    check_camy("pipx", [str(camy)], base, version, "pipx upgrade camy", binary)
    run(["pipx", "uninstall", "camy"], base)
    if camy.exists():
        bad("pipx: pipx uninstall left camy behind")
    else:
        ok("pipx: pipx uninstall removes it")


def main() -> None:
    if len(sys.argv) != 2 or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", sys.argv[1]):
        sys.stderr.write("usage: pypi_live_test.py <version>\n")
        sys.exit(2)
    version = sys.argv[1]
    part("PyPI files", check_files, version)
    host = (platform.system(), platform.machine())
    if not verified:
        # Nothing from PyPI is installed or run unless its files passed.
        not_run.append("every install (the files on PyPI did not pass)")
    elif host in HOSTS:
        work = Path(tempfile.mkdtemp(prefix="camy-pypi-"))
        try:
            part("installs", check_installs, version, work, HOSTS[host])
        finally:
            shutil.rmtree(work, ignore_errors=True)
    else:
        not_run.append(f"every install (no wheel for {host[0]} {host[1]})")
    if failures:
        if not_run:
            print("not run: " + ", ".join(not_run))
        print(f"{len(failures)} failed")
        sys.exit(1)
    print("all good" if not not_run else "good, but not run here: " + ", ".join(not_run))


if __name__ == "__main__":
    main()
