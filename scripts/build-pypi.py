#!/usr/bin/env python3
"""scripts/build-pypi.py: build the PyPI wheels for one released version from
its verified tarballs. Writes four wheels, one per platform, to <out-dir>.

    python3 scripts/build-pypi.py <version> <assets-dir> [<out-dir>]

assets-dir holds the release's files with their signatures already checked:
release-mirror.yml passes the ones it verified, and a build by hand takes the
GitHub Release's (gh release download v<version> -R trycamy/cli -D <dir>).
This script checks only that each tarball matches the manifest beside it, so
it downloads nothing itself: an unverified download would carry its own
matching manifest.

A wheel carries the camy binary exactly as the tarball holds it, as a script:
pip, pipx and uv copy it into the environment's bin directory as `camy`, with
no Python in between, and download nothing else. There is no source package.

The same commit of this repository, the same tarballs and the same zlib give
the same bytes: entries are written in a fixed order with a fixed date and
fixed modes. A build from another commit or with another zlib can differ from
the files PyPI already has.

Standard library only, Python 3.9 or later.
"""

from __future__ import annotations

import base64
import hashlib
import importlib.util
import io
import re
import sys
import tarfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# The page PyPI shows is made from README.md (scripts/package-readme.py).
_spec = importlib.util.spec_from_file_location("package_readme", ROOT / "scripts" / "package-readme.py")
package_readme = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(package_readme)

# tarball platform -> the wheel's platform tags. The binary is static, so one
# Linux wheel serves glibc and musl; macOS 13 is the oldest the binary runs on.
PLATFORMS = {
    "darwin_arm64": ["macosx_13_0_arm64"],
    "darwin_amd64": ["macosx_13_0_x86_64"],
    "linux_arm64": ["manylinux_2_17_aarch64", "manylinux2014_aarch64", "musllinux_1_1_aarch64"],
    "linux_amd64": ["manylinux_2_17_x86_64", "manylinux2014_x86_64", "musllinux_1_1_x86_64"],
}

METADATA = """\
Metadata-Version: 2.4
Name: camy
Version: {version}
Summary: Camy in your terminal: the same agent, memory, and cloud computer you use at camy.ai, as one binary you can pipe, script, and schedule.
Author-email: CamyAI <support@camy.ai>
License-Expression: LicenseRef-Camy-CLI
License-File: LICENSE.md
License-File: THIRD-PARTY-NOTICES.md
Keywords: camy,cli,terminal,agent,assistant,inbox,email,calendar,automation,approvals
Classifier: Development Status :: 5 - Production/Stable
Classifier: Environment :: Console
Classifier: Intended Audience :: Developers
Classifier: Intended Audience :: End Users/Desktop
Classifier: Operating System :: MacOS
Classifier: Operating System :: POSIX :: Linux
Classifier: Programming Language :: Go
Classifier: Programming Language :: Python :: 3
Classifier: Topic :: Communications :: Email
Classifier: Topic :: Office/Business :: Scheduling
Classifier: Topic :: Software Development
Classifier: Topic :: Utilities
Requires-Python: >=3.9
Description-Content-Type: text/markdown
Project-URL: Homepage, https://camy.ai
Project-URL: Documentation, https://github.com/trycamy/cli/tree/main/docs
Project-URL: Changelog, https://github.com/trycamy/cli/blob/main/CHANGELOG.md
Project-URL: Issues, https://github.com/trycamy/cli/issues
Project-URL: Release notes, https://github.com/trycamy/cli/releases
Project-URL: Source, https://github.com/trycamy/cli

"""

# LICENSE.md links to sibling files by relative path; inside a package they do
# not exist, so point them at the repository (as scripts/build-npm.sh does).
LICENSE_LINKS = {
    "](CONTRIBUTING.md)": "](https://github.com/trycamy/cli/blob/main/CONTRIBUTING.md)",
    "](THIRD-PARTY-NOTICES.md)": "](https://github.com/trycamy/cli/blob/main/THIRD-PARTY-NOTICES.md)",
}


def fail(message: str) -> "None":
    sys.stderr.write(f"build-pypi: {message}\n")
    sys.exit(1)


def sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def record_digest(data: bytes) -> str:
    return "sha256=" + base64.urlsafe_b64encode(hashlib.sha256(data).digest()).rstrip(b"=").decode()


def manifest(assets: Path, version: str) -> dict[str, str]:
    path = assets / f"SHA256SUMS-{version}"
    if not path.is_file():
        fail(f"no SHA256SUMS-{version} in {assets}")
    sums = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if len(parts) == 2:
            sums[parts[1].lstrip("*")] = parts[0]
    return sums


def from_tarball(data: bytes, name: str) -> bytes:
    """One regular file from the top of the tarball, by its exact name."""
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for member in tar:
            if member.name in (name, "./" + name):
                if not member.isreg():
                    fail(f"{name} in the tarball is not a regular file")
                handle = tar.extractfile(member)
                if handle is None:
                    fail(f"{name} in the tarball cannot be read")
                return handle.read()
    fail(f"the tarball holds no {name}")
    return b""


def wheel_name(version: str, tags: list[str]) -> str:
    return f"camy-{version}-py3-none-{'.'.join(tags)}.whl"


def wheel_files(version: str, tags: list[str], binary: bytes, notices: bytes) -> list[tuple[str, bytes, int]]:
    """The wheel's entries in order: (path, bytes, mode). RECORD comes last."""
    info = f"camy-{version}.dist-info"
    license_text = (ROOT / "LICENSE.md").read_text(encoding="utf-8")
    for old, new in LICENSE_LINKS.items():
        license_text = license_text.replace(old, new)
    try:
        readme = package_readme.build("pypi", version)
    except package_readme.Unexpected as problem:
        fail(str(problem))
    wheel = "Wheel-Version: 1.0\nGenerator: camy-build-pypi\nRoot-Is-Purelib: false\n" + "".join(
        f"Tag: py3-none-{tag}\n" for tag in tags)
    files = [
        ("camy/__init__.py", (ROOT / "python" / "camy" / "__init__.py").read_bytes(), 0o644),
        ("camy/__main__.py", (ROOT / "python" / "camy" / "__main__.py").read_bytes(), 0o644),
        # pip, pipx and uv install a script as <environment>/bin/camy, as it is
        (f"camy-{version}.data/scripts/camy", binary, 0o755),
        (f"{info}/licenses/LICENSE.md", license_text.encode("utf-8"), 0o644),
        (f"{info}/licenses/THIRD-PARTY-NOTICES.md", notices, 0o644),
        (f"{info}/METADATA", (METADATA.format(version=version) + readme).encode("utf-8"), 0o644),
        (f"{info}/WHEEL", wheel.encode("utf-8"), 0o644),
    ]
    record = "".join(f"{path},{record_digest(data)},{len(data)}\n" for path, data, _ in files)
    record += f"{info}/RECORD,,\n"
    files.append((f"{info}/RECORD", record.encode("utf-8"), 0o644))
    return files


def write_wheel(path: Path, files: list[tuple[str, bytes, int]]) -> None:
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, data, mode in files:
            entry = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            entry.create_system = 3  # Unix, so the mode below is read
            entry.external_attr = (0o100000 | mode) << 16
            entry.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(entry, data, compresslevel=9)


def check_wheel(path: Path, version: str, binary: bytes) -> None:
    """Read the wheel back: its binary is the tarball's, and RECORD is true."""
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        script = f"camy-{version}.data/scripts/camy"
        if archive.read(script) != binary:
            fail(f"{path.name}: the binary is not the tarball's")
        if archive.getinfo(script).external_attr >> 16 != 0o100755:
            fail(f"{path.name}: the binary is not marked executable")
        listed = {}
        for line in archive.read(f"camy-{version}.dist-info/RECORD").decode("utf-8").splitlines():
            name, digest, _size = line.rsplit(",", 2)
            listed[name] = digest
        if sorted(listed) != sorted(names):
            fail(f"{path.name}: RECORD does not list exactly the wheel's files")
        for name, digest in listed.items():
            if digest and digest != record_digest(archive.read(name)):
                fail(f"{path.name}: RECORD has the wrong digest for {name}")


def main() -> None:
    if len(sys.argv) not in (3, 4):
        fail("usage: build-pypi.py <version> <assets-dir> [<out-dir>] "
             "(assets-dir: the folder of release files whose signatures were verified)")
    version, assets = sys.argv[1], Path(sys.argv[2])
    out = Path(sys.argv[3]) if len(sys.argv) == 4 else ROOT / "python" / "dist"
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        fail(f"unexpected version '{version}'")
    sums = manifest(assets, version)
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("camy-*.whl"):
        old.unlink()
    for platform, tags in PLATFORMS.items():
        tarball = f"camy_{version}_{platform}.tar.gz"
        if not (assets / tarball).is_file():
            fail(f"no {tarball} in {assets}")
        data = (assets / tarball).read_bytes()
        if sums.get(tarball) != sha256_hex(data):
            fail(f"checksum mismatch for {tarball}")
        binary = from_tarball(data, "camy")
        notices = from_tarball(data, "THIRD-PARTY-NOTICES.md")
        path = out / wheel_name(version, tags)
        write_wheel(path, wheel_files(version, tags, binary, notices))
        check_wheel(path, version, binary)
        print(f"{sha256_hex(path.read_bytes())}  {path.name}  ({path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
