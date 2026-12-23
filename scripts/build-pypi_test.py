#!/usr/bin/env python3
"""scripts/build-pypi_test.py: test scripts/build-pypi.py with made-up
release files. No network. It installs the wheel for this computer with pip
in a temporary folder to see the binary land where camy looks for it.

    python3 scripts/build-pypi_test.py
"""

from __future__ import annotations

import base64
import hashlib
import io
import os
import platform
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "scripts" / "build-pypi.py"
V = "9.9.9"
PLATFORMS = ["darwin_arm64", "darwin_amd64", "linux_arm64", "linux_amd64"]
WHEELS = [
    f"camy-{V}-py3-none-macosx_13_0_arm64.whl",
    f"camy-{V}-py3-none-macosx_13_0_x86_64.whl",
    f"camy-{V}-py3-none-manylinux_2_17_aarch64.manylinux2014_aarch64.musllinux_1_1_aarch64.whl",
    f"camy-{V}-py3-none-manylinux_2_17_x86_64.manylinux2014_x86_64.musllinux_1_1_x86_64.whl",
]
HOST = {("Darwin", "arm64"): 0, ("Darwin", "x86_64"): 1, ("Linux", "aarch64"): 2, ("Linux", "x86_64"): 3}

passed = 0


def check(condition: bool, what: str) -> None:
    global passed
    if not condition:
        print(f"FAIL  {what}")
        sys.exit(1)
    passed += 1
    print(f"ok    {what}")


def fake_binary(plat: str) -> bytes:
    # A shell script stands in for the binary: any of the four hosts runs it.
    return f'#!/bin/sh\necho "camy v{V} ({plat})"\n'.encode()


def tarball(files: dict[str, bytes], link: str = "") -> bytes:
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode="w:gz") as tar:
        for name, data in files.items():
            info = tarfile.TarInfo(name)
            info.size, info.mode = len(data), 0o755 if name == "camy" else 0o644
            tar.addfile(info, io.BytesIO(data))
        if link:
            info = tarfile.TarInfo(link)
            info.type, info.linkname = tarfile.SYMTYPE, "/bin/sh"
            tar.addfile(info)
    return buffer.getvalue()


def assets(folder: Path, tamper: str = "", link: bool = False, manifest: bool = True) -> None:
    folder.mkdir(parents=True)
    lines = []
    for plat in PLATFORMS:
        files = {"README.md": b"readme\n", "THIRD-PARTY-NOTICES.md": b"notices\n"}
        if link and plat == "linux_amd64":
            data = tarball(files, link="camy")
        else:
            data = tarball({"camy": fake_binary(plat), **files})
        name = f"camy_{V}_{plat}.tar.gz"
        lines.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
        (folder / name).write_bytes(data + (b"x" if tamper == plat else b""))
    if manifest:
        (folder / f"SHA256SUMS-{V}").write_text("".join(lines), encoding="utf-8")


def build(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, str(BUILD), *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)


def digest(data: bytes) -> str:
    return "sha256=" + base64.urlsafe_b64encode(hashlib.sha256(data).digest()).rstrip(b"=").decode()


def decoy(path: Path) -> None:
    """Another program named camy, which python -m camy must never run."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("#!/bin/sh\necho decoy\n", encoding="utf-8")
    path.chmod(0o755)


def check_module(work: Path, wheel: Path, want: str) -> None:
    """python -m camy runs this package's own binary, or nothing.

    Both installs here put the binary outside the interpreter's own bin
    directory, where a decoy named camy waits.
    """
    # pip refuses --user in a virtual environment that cannot see the user's
    # packages; --system-site-packages is what lets it see them.
    venv = work / "venv-module"
    subprocess.run([sys.executable, "-m", "venv", "--system-site-packages", str(venv)], check=True)
    decoy(venv / "bin" / "camy")
    base = {k: v for k, v in os.environ.items() if not k.startswith(("PIP_", "PYTHON"))}
    base.update(PIP_DISABLE_PIP_VERSION_CHECK="1", PIP_CONFIG_FILE=os.devnull)

    target = work / "deep" / "target"
    decoy(target.parent.parent / "bin" / "camy")  # where pip's RECORD wrongly says the binary is
    user = work / "user"
    for label, args, extra in [
        ("pip install --target", ["--target", str(target)], {"PYTHONPATH": str(target)}),
        ("pip install --user", ["--user", "--ignore-installed"], {"PYTHONUSERBASE": str(user)}),
    ]:
        env = {**base, **extra}
        installed = subprocess.run([str(venv / "bin" / "python"), "-m", "pip", "install", "--no-index", "-q", *args, str(wheel)],
                                   env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        binary = (target if "PYTHONPATH" in extra else user) / "bin" / "camy"
        check(installed.returncode == 0 and binary.is_file(),
              f"{label} works{': ' + installed.stdout.strip() if installed.returncode else ''}")

        def module() -> subprocess.CompletedProcess:
            return subprocess.run([str(venv / "bin" / "python"), "-m", "camy", "--version"], env=env, cwd=str(work),
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

        result = module()
        check(result.returncode == 0 and result.stdout == want, f"{label}: python -m camy runs this package's binary, not another camy")
        decoy(binary)
        result = module()
        check(result.returncode == 1 and result.stdout == "" and "Install camy again." in result.stderr and "Traceback" not in result.stderr,
              f"{label}: python -m camy refuses a binary that was replaced")
        binary.unlink()
        result = module()
        check(result.returncode == 1 and result.stdout == "" and "Install camy again." in result.stderr and "Traceback" not in result.stderr,
              f"{label}: python -m camy says so when the binary is gone")


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="camy-pypi-test-") as tmp:
        work = Path(tmp)
        assets(work / "assets")
        first = build(V, str(work / "assets"), str(work / "one"))
        check(first.returncode == 0, "four made-up tarballs build")
        check(sorted(p.name for p in (work / "one").iterdir()) == sorted(WHEELS), "the four wheels have the names PyPI expects")

        second = build(V, str(work / "assets"), str(work / "two"))
        check(second.returncode == 0 and all((work / "one" / w).read_bytes() == (work / "two" / w).read_bytes() for w in WHEELS),
              "a second build makes the same bytes")

        page = subprocess.run([sys.executable, str(ROOT / "scripts" / "package-readme.py"), "pypi", V],
                              capture_output=True, text=True).stdout
        for wheel, plat in zip(WHEELS, PLATFORMS):
            with zipfile.ZipFile(work / "one" / wheel) as archive:
                names = archive.namelist()
                script = f"camy-{V}.data/scripts/camy"
                check(archive.read(script) == fake_binary(plat), f"{plat}: the wheel's script is the tarball's binary")
                check(archive.getinfo(script).external_attr >> 16 == 0o100755, f"{plat}: the script is executable")
                check(names[-1] == f"camy-{V}.dist-info/RECORD" and "entry_points.txt" not in "".join(names),
                      f"{plat}: RECORD is last and there is no Python launcher")
                record = archive.read(names[-1]).decode().splitlines()
                check([line.rsplit(",", 2)[0] for line in record] == names, f"{plat}: RECORD lists exactly the wheel's files")
                check(all(line.endswith(",,") or line.rsplit(",", 2)[1] == digest(archive.read(line.rsplit(",", 2)[0])) for line in record),
                      f"{plat}: RECORD's digests are true")
                meta = archive.read(f"camy-{V}.dist-info/METADATA").decode()
                check(f"\nVersion: {V}\n" in meta and len(page) > 2000 and meta.endswith("\n\n" + page),
                      f"{plat}: METADATA has the version and ends with the page text made from README.md")
                head = meta[: -len(page)].splitlines()
                check([sum(line.startswith(field) for line in head) for field in ("Classifier: ", "Project-URL: ")] == [12, 6]
                      and len(next(line for line in head if line.startswith("Keywords: ")).split(",")) == 10,
                      f"{plat}: METADATA has the twelve classifiers, six links and ten keywords")

        for label, kwargs, message in [
            ("a tarball that does not match the manifest", {"tamper": "linux_arm64"}, "checksum mismatch"),
            ("a folder with no manifest", {"manifest": False}, "no SHA256SUMS-"),
            ("a tarball whose camy is a link", {"link": True}, "not a regular file"),
        ]:
            folder = work / label.replace(" ", "-")
            assets(folder, **kwargs)
            result = build(V, str(folder), str(work / "refused"))
            check(result.returncode == 1 and message in result.stderr, f"{label} is refused")
        check(build("9.9", str(work / "assets")).returncode == 1, "a version that is not X.Y.Z is refused")

        host = HOST.get((platform.system(), platform.machine()))
        if host is None:
            print(f"skip  no wheel for {platform.system()} {platform.machine()}: the install is not tried here")
        else:
            venv = work / "venv"
            env = {**os.environ, "PIP_DISABLE_PIP_VERSION_CHECK": "1"}
            subprocess.run([sys.executable, "-m", "venv", str(venv)], check=True)
            installed = subprocess.run([str(venv / "bin" / "pip"), "install", "--no-index", "-q", str(work / "one" / WHEELS[host])],
                                       env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            check(installed.returncode == 0, f"pip installs this computer's wheel{': ' + installed.stdout.strip() if installed.returncode else ''}")
            camy = venv / "bin" / "camy"
            check(camy.read_bytes() == fake_binary(PLATFORMS[host]) and os.access(camy, os.X_OK),
                  "pip puts the binary at bin/camy as it is, executable")
            records = list(venv.glob(f"lib/python*/site-packages/camy-{V}.dist-info/RECORD"))
            check(len(records) == 1 and f"../../../bin/camy,{digest(camy.read_bytes())}," in records[0].read_text(encoding="utf-8"),
                  "pip's RECORD names bin/camy with its digest, which is how camy knows pip owns it")
            want = f"camy v{V} ({PLATFORMS[host]})\n"
            check(subprocess.run([str(camy), "--version"], stdout=subprocess.PIPE, text=True).stdout == want, "bin/camy runs")
            check(subprocess.run([str(venv / "bin" / "python"), "-m", "camy", "--version"], stdout=subprocess.PIPE, text=True).stdout == want,
                  "python -m camy runs the same binary")
            subprocess.run([str(venv / "bin" / "pip"), "uninstall", "-y", "-q", "camy"], env=env, check=True)
            check(not camy.exists(), "pip uninstall removes bin/camy")
            check_module(work, work / "one" / WHEELS[host], want)
    print(f"{passed} passed")


if __name__ == "__main__":
    main()
