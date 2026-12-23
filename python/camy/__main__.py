"""python -m camy: hand over to the camy binary this package installed.

The package puts the binary in the environment's own bin directory, as the
camy command. Nothing here stands between that command and the binary.

Another camy can sit in the same places (Homebrew's, the installer's), so the
name proves nothing. The binary is the one this package's own install record
(RECORD) lists, and it runs only if its bytes have the digest listed there.
"""

from __future__ import annotations

import base64
import csv
import hashlib
import os
import sys
from importlib.metadata import distributions


def _digest(path: str) -> str:
    """The file's SHA-256 the way a RECORD spells it, or "" if unreadable."""
    try:
        with open(path, "rb") as handle:
            digest = hashlib.sha256(handle.read()).digest()
    except OSError:
        return ""
    return "sha256=" + base64.urlsafe_b64encode(digest).rstrip(b"=").decode()


def _find() -> tuple[str, list[str]]:
    """The binary's path, or "" when none qualifies, and the folders tried."""
    # The site-packages folder this package is in, and only that one.
    site = os.path.realpath(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    tried: list[str] = []
    for dist in distributions(name="camy", path=[site]):
        # Read RECORD itself: dist.files leaves out rows whose file is missing.
        for row in csv.reader((dist.read_text("RECORD") or "").splitlines()):
            if len(row) < 2 or row[0].split("/")[-2:] != ["bin", "camy"]:
                continue
            # pip install --target records ../../bin/camy, but the file is at
            # <target>/bin/camy.
            for name in (row[0], "bin/camy"):
                path = os.path.normpath(os.path.join(site, name))
                if os.path.dirname(path) not in tried:
                    tried.append(os.path.dirname(path))
                if row[1].startswith("sha256=") and _digest(path) == row[1] and os.access(path, os.X_OK):
                    return path, tried
    return "", tried or [site]


def main() -> None:
    path, tried = _find()
    if path:
        # Replaces this process, so signals, the terminal and the exit code
        # are the binary's own.
        os.execv(path, ["camy", *sys.argv[1:]])
    sys.stderr.write("camy: the camy binary is not where this package installed it (looked in "
                     + ", ".join(tried) + "). Install camy again.\n")
    sys.exit(1)


if __name__ == "__main__":
    main()
