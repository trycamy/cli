#!/usr/bin/env python3
"""scripts/package-readme.py: the text of the camy page on PyPI and on npm,
made from this repository's README.md.

    python3 scripts/package-readme.py pypi|npm <version>

README.md is written for GitHub: relative links, a light and a dark picture,
a row of badges, and an install section that leads with the installer. A
registry page needs absolute links, one picture, and its own install command
first. Everything else on the page is the README's own words, unchanged, so a
release's pages say what that release's README says.

Links and pictures point at the release's tag (v<version>), which exists by
the time release-mirror.yml builds the packages.

Any part of README.md this script expects and does not find stops the build:
a page with a section missing is worse than a build that fails.

Standard library only, Python 3.9 or later.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = "https://github.com/trycamy/cli"
RAW = "https://raw.githubusercontent.com/trycamy/cli"

# Each registry's own install section, in place of the README's. {blob} is the
# address of this repository's files at the release's tag.
INSTALL = {
    "pypi": """\
## Install

```bash
uv tool install camy     # or: pipx install camy
```

`pip install camy` works too, inside a virtual environment. It runs on macOS 13
or later and Linux, on arm64 and x86_64. The binary is the signed release, byte
for byte, and nothing else is downloaded when you install.

[Installation]({blob}docs/installation.md#pip-pipx-and-uv) covers updating and
removing it, and the other ways to install: the installer, Homebrew and npm.

""",
    "npm": """\
## Install

```bash
npm install -g @camy/cli
```

This package installs the `camy` command; the binary for your platform arrives
as an optional dependency, and nothing is fetched at install time. It runs on
macOS 13 or later and Linux, on arm64 and x64.

[Installation]({blob}docs/installation.md#npm) covers updating and removing it,
and the other ways to install: the installer, Homebrew, and pip, pipx or uv.

""",
}
LICENSE_LINE = "Use of camy is under [Camy's license]({blob}LICENSE.md).\n\n"
ABSOLUTE = re.compile(r"(https?:|mailto:|#)")


class Unexpected(Exception):
    """README.md is not shaped the way this script expects."""


def once(pattern: str, replacement, text: str, what: str, flags: int = 0) -> str:
    text, count = re.subn(pattern, replacement, text, flags=flags)
    if count != 1:
        raise Unexpected(f"README.md: expected {what} once, found it {count} times")
    return text


def build(kind: str, version: str, root: Path = ROOT) -> str:
    if kind not in INSTALL:
        raise Unexpected(f"no page text for {kind!r}: pypi or npm")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise Unexpected(f"{version!r} is not a released version (1.2.3)")
    blob, raw = f"{REPO}/blob/v{version}/", f"{RAW}/v{version}/"
    text = (root / "README.md").read_text(encoding="utf-8")

    # One picture, the light one: a registry page has no dark theme to match.
    text = re.sub(r"<picture>\s*<source[^>]*>\s*(<img[^>]*>)\s*</picture>", r"\1", text)
    # The badges: the registry shows the version, the platforms and the links.
    text = once(r'<p align="center">\s*<a [^>]*><img alt="Latest release".*?</p>\n\n', "", text, "the badges row", re.S)
    # The jump to the install section: it is the next thing on the page.
    text = once(r'[ \t]*<a href="#install">Install</a>&nbsp;&nbsp;·&nbsp;&nbsp;\n', "", text, "the Install link")
    text = once(r"## Install\n.*?(?=## Sixty seconds\n)", lambda _: INSTALL[kind].format(blob=blob), text,
                "the Install section before Sixty seconds", re.S)
    # The tagline's fixed line breaks suit GitHub's wide column; here, and on
    # a phone, the sentence wraps by itself.
    text = once(r"(<b>Camy in your terminal\.</b><br>\n)(.*?)(\n</p>)",
                lambda m: m.group(1) + m.group(2).replace("<br>\n", "\n") + m.group(3), text, "the tagline", re.S)
    text = once(r'(<p align="center">\s*<sub>© [^<]*</sub>\s*</p>)',
                lambda m: LICENSE_LINE.format(blob=blob) + m.group(1), text, "the copyright line")

    # Relative links and pictures do not resolve off GitHub.
    def attribute(m: "re.Match[str]") -> str:
        name, target = m.group(1), m.group(2)
        if ABSOLUTE.match(target):
            return m.group(0)
        return f'{name}="{(raw if name == "src" else blob) + target}"'

    def markdown(m: "re.Match[str]") -> str:
        return m.group(0) if ABSOLUTE.match(m.group(1)) else f"]({blob}{m.group(1)})"

    text = re.sub(r'\b(src|href)="([^"]+)"', attribute, text)
    text = re.sub(r"\]\(([^)\s]+)\)", markdown, text)

    for left, what in [("<picture", "a picture element"), ("<source", "a dark picture"), ("shields.io", "a badge"),
                       ('href="#', "a link to a place on the page"), ("](#", "a link to a place on the page")]:
        if left in text:
            raise Unexpected(f"the page text still has {what}")
    return text


def main() -> None:
    if len(sys.argv) != 3:
        sys.stderr.write("usage: package-readme.py pypi|npm <version>\n")
        sys.exit(2)
    try:
        sys.stdout.write(build(sys.argv[1], sys.argv[2]))
    except Unexpected as problem:
        sys.stderr.write(f"package-readme: {problem}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
