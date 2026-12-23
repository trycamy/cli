#!/usr/bin/env python3
"""scripts/package-readme_test.py: the PyPI and npm page text against this
checkout's README.md. Offline; standard library only.

    python3 scripts/package-readme_test.py

The page is read here with html.parser and patterns of this file's own, not
with the patterns scripts/package-readme.py writes it with, so a link form
that script misses is still seen.
"""

from __future__ import annotations

import importlib.util
import re
import subprocess
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("package_readme", ROOT / "scripts" / "package-readme.py")
package_readme = importlib.util.module_from_spec(spec)
spec.loader.exec_module(package_readme)

V = "9.8.7"
BLOB = f"https://github.com/trycamy/cli/blob/v{V}/"
RAW = f"https://raw.githubusercontent.com/trycamy/cli/v{V}/"
passed = 0
failed = []


def check(condition: bool, what: str) -> None:
    global passed
    if condition:
        passed += 1
    else:
        failed.append(what)
        print(f"FAIL: {what}")


def prose(text: str) -> str:
    """The text without its fenced code samples."""
    out, inside = [], False
    for line in text.splitlines():
        if line.startswith("```"):
            inside = not inside
        elif not inside:
            out.append(line)
    return "\n".join(out)


class Tags(HTMLParser):
    """Every address an HTML tag in the text points at: (tag, attribute, value)."""

    def __init__(self) -> None:
        super().__init__()
        self.found = []

    def handle_starttag(self, tag, attrs):
        for name, value in attrs:
            if name in ("src", "href", "srcset", "poster", "data", "action"):
                self.found.append((tag, name, value or ""))


def targets(text: str) -> tuple[list[str], list[str]]:
    """(pictures, links) the page points at, in HTML and in Markdown."""
    body = prose(text)
    tags = Tags()
    tags.feed(body)
    pictures = [value for tag, name, value in tags.found if tag == "img" or name != "href"]
    links = [value for tag, name, value in tags.found if tag != "img" and name == "href"]
    for bang, target in re.findall(r"(!?)\[[^\]]*\]\(\s*<?([^)\s>]*)", body):
        (pictures if bang else links).append(target)
    links += re.findall(r"\]\(\s*<?([^)\s>]*)", re.sub(r"!?\[[^\]]*\]\(\s*<?[^)\s>]*", "", body))  # [![a](b)](c)
    links += re.findall(r"^ {0,3}\[[^\]]+\]:[ \t]*(\S+)", body, flags=re.M)
    return pictures, links


def sections(text: str) -> dict[str, str]:
    """The text under each '## ' heading, by heading."""
    parts = re.split(r"^## (.+)\n", text, flags=re.M)
    return {parts[i]: parts[i + 1] for i in range(1, len(parts), 2)}


def anchors(path: Path) -> set[str]:
    """The anchors GitHub gives a Markdown file's headings."""
    out = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            title = line.lstrip("#").strip().lower()
            out.add(re.sub(r"\s", "-", re.sub(r"[^\w\s-]", "", title)))
    return out


def words(text: str) -> list[str]:
    text = re.sub(r"<[^>]+>", " ", text)                    # tags
    text = re.sub(r"\]\([^)]*\)", "]", text)                # link targets
    return re.sub(r"&nbsp;|·", " ", text).split()


def refused(root: Path, kind: str = "pypi") -> bool:
    try:
        package_readme.build(kind, V, root)
    except package_readme.Unexpected:
        return True
    return False


def main() -> None:
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    pages = {kind: package_readme.build(kind, V) for kind in ("pypi", "npm")}

    for kind, page in pages.items():
        pictures, links = targets(page)
        check(len(pictures) == 5 and all(p.startswith(RAW + "docs/assets/") and p.endswith(".png") for p in pictures),
              f"{kind}: five pictures, each the file itself at the release's tag")
        check(len(links) >= 20 and all(t.startswith(("https://", "mailto:")) for t in links),
              f"{kind}: every link is absolute")
        check("<picture" not in page and "<source" not in page and "shields.io" not in page,
              f"{kind}: no dark picture and no badge")

        # Every file the page points at is in this checkout, so it is at the tag.
        missing = []
        for target in pictures + links:
            for prefix in (BLOB, RAW):
                if target.startswith(prefix):
                    rel, _, anchor = target[len(prefix):].partition("#")
                    if not (ROOT / rel).is_file():
                        missing.append(rel)
                    elif anchor and anchor not in anchors(ROOT / rel):
                        missing.append(f"{rel}#{anchor}")
        check(not missing, f"{kind}: every linked file, picture and section exists here (missing: {missing})")
        own = [t for t in pictures + links if "trycamy/cli" in t and not t.startswith((BLOB, RAW))]
        check(not own, f"{kind}: links into this repository point at the release's tag (not: {own})")

        got, want = sections(page), sections(readme)
        check(list(got) == list(want), f"{kind}: the same sections as README.md, in the same order")
        check(got.get("Install", "") == package_readme.INSTALL[kind].format(blob=BLOB).split("\n", 1)[1],
              f"{kind}: the Install section is this registry's own")
        check(page.count("](" + BLOB + "LICENSE.md).") == 1 and page.rstrip().endswith("</p>"),
              f"{kind}: the license line sits above the copyright line")

    check("uv tool install camy" in pages["pypi"] and "npm install -g" not in pages["pypi"],
          "pypi: installs with uv, pipx or pip, not npm")
    check("npm install -g @camy/cli" in pages["npm"] and "uv tool install" not in pages["npm"],
          "npm: installs with npm, not uv")

    # Outside the Install section the two pages are the same text.
    strip = lambda kind: pages[kind].replace(package_readme.INSTALL[kind].format(blob=BLOB), "")
    check(strip("pypi") == strip("npm"), "the two pages differ only in their Install section")

    # Outside the parts the script names, the page is the README word for word.
    page_sections, readme_sections = sections(pages["pypi"]), sections(readme)
    kept = ["Sixty seconds", "What it does", "The leash", "Scripts"]
    check(all(k in page_sections and words(page_sections[k]) == words(readme_sections.get(k, "")) for k in kept),
          "Sixty seconds, What it does, The leash and Scripts are README.md word for word")
    doc_page = page_sections.get("Documentation", "").replace(package_readme.LICENSE_LINE.format(blob=BLOB), "")
    check(bool(doc_page) and words(doc_page) == words(readme_sections.get("Documentation", "")),
          "Documentation and the foot are README.md word for word, plus the license line")
    top = lambda text: words(text.split("## Install")[0])
    readme_top = top(re.sub(r'<p align="center">\s*<a [^>]*><img alt="Latest release".*?</p>', "", readme, flags=re.S))
    if "Install" in readme_top:
        readme_top.remove("Install")
    check(top(pages["pypi"]) == readme_top, "above Install: README.md word for word, without the badges and the Install link")

    for label, args in [("an unknown registry", ("brew", V)), ("a version that is not a release", ("pypi", "v1"))]:
        try:
            package_readme.build(*args)
            check(False, f"{label} is refused")
        except package_readme.Unexpected:
            check(True, f"{label} is refused")

    out = subprocess.run([sys.executable, str(ROOT / "scripts" / "package-readme.py"), "npm", V],
                         capture_output=True, env={"LC_ALL": "en_US.ISO8859-1", "PATH": "/usr/bin:/bin"})
    check(out.returncode == 0 and out.stdout == pages["npm"].encode("utf-8"), "the command writes UTF-8 whatever the locale")

    with tempfile.TemporaryDirectory(prefix="camy-readme-test-") as tmp:
        def variant(label: str, old: str, new: str) -> Path:
            root = Path(tmp) / re.sub(r"\W+", "-", label)
            root.mkdir()
            changed = readme.replace(old, new, 1)
            assert changed != readme, label
            (root / "README.md").write_text(changed, encoding="utf-8")
            return root

        # A README that lost a part the script needs, or gained something it
        # would drop or leave pointing nowhere, stops the build.
        here = "## Sixty seconds\n"
        for label, old, new in [
            ("no Install section", "## Install\n", "## Setup\n"),
            ("no Sixty seconds section", here, "## First minute\n"),
            ("no badges row", 'alt="Latest release"', 'alt="Release"'),
            ("no copyright line", "<sub>© ", "<sub>(c) "),
            ("a section between Install and Sixty seconds", here, "## Requirements\n\nmacOS 13.\n\n" + here),
            ("a link to a place on the page", here, here + '\n<a href="#scripts">Scripts</a>\n'),
            ("a link with a title", here, here + '\n[Chat](docs/chat.md "Chat")\n'),
            ("a reference-style link", here, here + "\n[Chat][chat]\n\n[chat]: docs/chat.md\n"),
            ("a single-quoted link", here, here + "\n<a href='docs/chat.md'>Chat</a>\n"),
            ("an unquoted link", here, here + "\n<a href=docs/chat.md>Chat</a>\n"),
            ("an upper-case HREF", here, here + '\n<a HREF="docs/chat.md">Chat</a>\n'),
            ("a srcset", here, here + '\n<img src="docs/assets/camy-chat.png" srcset="docs/assets/camy-chat.png 2x" alt="x">\n'),
            ("a link in angle brackets", here, here + "\n[Chat](<docs/chat.md>)\n"),
            ("a link from the repository's root", here, here + "\n[Chat](/docs/chat.md)\n"),
        ]:
            check(refused(variant(label, old, new)), f"a README with {label} is refused")

        # Forms the script does make absolute, and code samples it leaves alone.
        root = variant("a Markdown picture", here, here + "\n![A chat](docs/assets/camy-chat.png)\n")
        page = package_readme.build("pypi", V, root)
        check(f"![A chat]({RAW}docs/assets/camy-chat.png)" in page, "a Markdown picture points at the file itself")
        sample = '```html\n<a href="docs/chat.md">[Chat](docs/chat.md)</a>\n```\n'
        root = variant("a code sample", here, here + "\n" + sample)
        check(sample in package_readme.build("npm", V, root), "a code sample with a link in it is left as written")

    print(f"{passed} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
