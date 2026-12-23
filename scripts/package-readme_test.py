#!/usr/bin/env python3
"""scripts/package-readme_test.py: the PyPI and npm page text against this
checkout's README.md. Offline; standard library only.

    python3 scripts/package-readme_test.py
"""

from __future__ import annotations

import importlib.util
import re
import shutil
import sys
import tempfile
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


def main() -> None:
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    pages = {kind: package_readme.build(kind, V) for kind in ("pypi", "npm")}

    for kind, page in pages.items():
        targets = re.findall(r'\b(?:src|href)="([^"]+)"', page) + re.findall(r"\]\(([^)\s]+)\)", page)
        check(bool(targets) and all(t.startswith(("https://", "mailto:")) for t in targets),
              f"{kind}: every link and picture is absolute")
        check("<picture" not in page and "<source" not in page and "shields.io" not in page,
              f"{kind}: no dark picture and no badge")

        # Every file the page points at is in this checkout, so it is at the tag.
        missing = []
        for target in targets:
            for prefix in (BLOB, RAW):
                if target.startswith(prefix):
                    rel, _, anchor = target[len(prefix):].partition("#")
                    if not (ROOT / rel).is_file():
                        missing.append(rel)
                    elif anchor and anchor not in anchors(ROOT / rel):
                        missing.append(f"{rel}#{anchor}")
        check(not missing, f"{kind}: every linked file, picture and section exists here (missing: {missing})")
        own = [t for t in targets if "trycamy/cli" in t and not t.startswith((BLOB, RAW))]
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

    # Outside the parts this script names, the page is the README word for word.
    def words(text: str) -> list[str]:
        text = re.sub(r"<[^>]+>", " ", text)                    # tags
        text = re.sub(r"\]\([^)]*\)", "]", text)                # link targets
        return re.sub(r"&nbsp;|·", " ", text).split()

    kept = ["Sixty seconds", "What it does", "The leash", "Scripts"]
    check(all(words(sections(pages["pypi"])[k]) == words(sections(readme)[k]) for k in kept),
          "Sixty seconds, What it does, The leash and Scripts are README.md word for word")
    doc_page = sections(pages["pypi"])["Documentation"].replace(package_readme.LICENSE_LINE.format(blob=BLOB), "")
    check(words(doc_page) == words(sections(readme)["Documentation"]),
          "Documentation and the foot are README.md word for word, plus the license line")
    top = lambda text: words(text.split("## Install")[0])
    readme_top = [w for w in top(re.sub(r'<p align="center">\s*<a [^>]*><img alt="Latest release".*?</p>', "", readme, flags=re.S))]
    readme_top.remove("Install")
    check(top(pages["pypi"]) == readme_top, "above Install: README.md word for word, without the badges and the Install link")

    for label, args in [("an unknown registry", ("brew", V)), ("a version that is not a release", ("pypi", "v1"))]:
        try:
            package_readme.build(*args)
            check(False, f"{label} is refused")
        except package_readme.Unexpected:
            check(True, f"{label} is refused")

    # A README that lost a part this script needs stops the build.
    with tempfile.TemporaryDirectory(prefix="camy-readme-test-") as tmp:
        for label, old, new in [
            ("no Install section", "## Install\n", "## Setup\n"),
            ("no Sixty seconds section", "## Sixty seconds\n", "## First minute\n"),
            ("no badges row", 'alt="Latest release"', 'alt="Release"'),
            ("no copyright line", "<sub>© ", "<sub>(c) "),
            ("a link to a place on the page", "## Sixty seconds\n", '## Sixty seconds\n\n<a href="#scripts">Scripts</a>\n'),
        ]:
            root = Path(tmp) / label.replace(" ", "-")
            root.mkdir()
            changed = readme.replace(old, new, 1)
            (root / "README.md").write_text(changed, encoding="utf-8")
            try:
                package_readme.build("pypi", V, root)
                check(False, f"a README with {label} is refused")
            except package_readme.Unexpected:
                check(changed != readme, f"a README with {label} is refused")
        shutil.rmtree(tmp, ignore_errors=True)

    print(f"{passed} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
