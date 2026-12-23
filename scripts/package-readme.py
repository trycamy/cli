#!/usr/bin/env python3
"""scripts/package-readme.py: the text of the camy page on PyPI and on npm,
made from this repository's README.md.

    python3 scripts/package-readme.py pypi|npm <version>

README.md is written for GitHub: relative links, a light and a dark picture,
a row of badges, and an install section that leads with the installer. A
registry page needs absolute links, one picture, and its own install command
first. Everything else on the page is the README's own words, unchanged.

The text comes from the README.md of the commit the packages are built from:
in a release that is the release's own commit. Links and pictures point at the
release's tag (v<version>), which exists by the time release-mirror.yml builds
the packages. A later run from a newer commit can make different text, which
PyPI and npm refuse for a version they already hold.

Anything in README.md this script does not expect stops the build: a part it
needs that is missing, a section between Install and Sixty seconds, or a link
written in a form it does not make absolute. A build that fails is better
than a page with a section missing or a link that leads nowhere.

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
FENCE = re.compile(r"(^```.*?^```[ \t]*$)", re.M | re.S)
# Every way a page can still point somewhere, read more broadly than the
# rewriting below writes: any quoting, any letter case, titles, <targets>.
ATTRIBUTE = re.compile(r"""\b(src|href|srcset|poster)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]*))""", re.I)
TARGET = re.compile(r"\]\(\s*(<[^>]*>|[^)\s]*)")
DEFINITION = re.compile(r"^ {0,3}\[[^\]]+\]:[ \t]*\S+", re.M)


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
    def install(m: "re.Match[str]") -> str:
        if re.search(r"^## ", m.group(0)[len("## Install\n"):], re.M):
            raise Unexpected("README.md has a section between Install and Sixty seconds; this script would drop it")
        return INSTALL[kind].format(blob=blob)

    text = once(r"## Install\n.*?(?=## Sixty seconds\n)", install, text, "the Install section before Sixty seconds", re.S)
    # The tagline's fixed line breaks suit GitHub's wide column; here, and on
    # a phone, the sentence wraps by itself.
    text = once(r"(<b>Camy in your terminal\.</b><br>\n)(.*?)(\n</p>)",
                lambda m: m.group(1) + m.group(2).replace("<br>\n", "\n") + m.group(3), text, "the tagline", re.S)
    text = once(r'(<p align="center">\s*<sub>© [^<]*</sub>\s*</p>)',
                lambda m: LICENSE_LINE.format(blob=blob) + m.group(1), text, "the copyright line")

    # Relative links and pictures do not resolve off GitHub. A picture needs
    # the file itself (raw); a link needs the page that shows it (blob). Code
    # samples are left as they are.
    def absolute(base: str, target: str) -> str:
        if target.startswith("/") or not re.fullmatch(r"[\w./#-]+", target):
            raise Unexpected(f"README.md points at {target!r}, a form this script does not make absolute")
        return base + target

    def attribute(m: "re.Match[str]") -> str:
        name, target = m.group(1), m.group(2)
        if ABSOLUTE.match(target):
            return m.group(0)
        return f'{name}="{absolute(raw if name == "src" else blob, target)}"'

    def picture(m: "re.Match[str]") -> str:
        return m.group(0) if ABSOLUTE.match(m.group(2)) else f"{m.group(1)}({absolute(raw, m.group(2))})"

    def link(m: "re.Match[str]") -> str:
        return m.group(0) if ABSOLUTE.match(m.group(1)) else f"]({absolute(blob, m.group(1))})"

    def prose(part: str) -> str:
        part = re.sub(r'\b(src|href)="([^"]+)"', attribute, part)
        part = re.sub(r"(!\[[^\]]*\])\(([^)\s]+)\)", picture, part)
        part = re.sub(r"\]\(([^)\s]+)\)", link, part)
        # What is left, read broadly: nothing may still be relative.
        for m in ATTRIBUTE.finditer(part):
            value = next(v for v in m.groups()[1:] if v is not None)
            if m.group(1).lower() != m.group(1) or m.group(1) in ("srcset", "poster") or not re.match(r"(https?:|mailto:)", value):
                raise Unexpected(f"the page text still has {m.group(0)!r}: not an absolute link this script wrote")
        for m in TARGET.finditer(part):
            if not re.match(r"(https?:|mailto:)", m.group(1)):
                raise Unexpected(f"the page text still has the link target {m.group(1)!r}: not absolute")
        m = DEFINITION.search(part)
        if m:
            raise Unexpected(f"README.md has a reference-style link ({m.group(0).strip()!r}); write it inline")
        return part

    text = "".join(part if i % 2 else prose(part) for i, part in enumerate(FENCE.split(text)))

    for left, what in [("<picture", "a picture element"), ("<source", "a dark picture"), ("shields.io", "a badge")]:
        if left in text:
            raise Unexpected(f"the page text still has {what}")
    return text


def main() -> None:
    if len(sys.argv) != 3:
        sys.stderr.write("usage: package-readme.py pypi|npm <version>\n")
        sys.exit(2)
    try:
        sys.stdout.buffer.write(build(sys.argv[1], sys.argv[2]).encode("utf-8"))  # UTF-8 whatever the locale
    except Unexpected as problem:
        sys.stderr.write(f"package-readme: {problem}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
