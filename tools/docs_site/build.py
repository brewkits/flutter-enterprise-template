"""Builds the documentation site from the pages listed below.

    python3 -m venv .venv-docs
    .venv-docs/bin/pip install -r tools/docs_site/requirements.txt
    .venv-docs/bin/python tools/docs_site/build.py            # build/docs_site/site
    .venv-docs/bin/python tools/docs_site/build.py --serve    # http://127.0.0.1:8000

A page is public only when it is in PAGES (or an ADR); a new file in doc/ is
not. Left out on purpose: audits, signing, CI, release and certificate
runbooks. Fails on a broken link between public pages, and on an email
address, key or local path in one.

Links to files that are not public become plain text, so the site never
points at what its readers cannot open. With --repo-public they become links
to the repository; use it once everybody can read that.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
OUT = ROOT / "build" / "docs_site"
REPOSITORY = "https://github.com/brewkits/flutter-enterprise-template"

# Source in the repository -> page on the site.
PAGES = {
    "tools/docs_site/index.md": "index.md",
    "doc/guides/new_app_on_base.md": "guides/new_app_on_base.md",
    "doc/guides/privacy_consent.md": "guides/privacy_consent.md",
    "doc/processes/releasing_the_library.md": "processes/releasing_the_library.md",
    "doc/processes/troubleshooting.md": "processes/troubleshooting.md",
    "packages/integrations/flutter_base_social_login/README.md": "packages/social_login.md",
    "packages/integrations/flutter_base_purchases/README.md": "packages/purchases.md",
    **{
        f"doc/architecture/{name}.md": f"architecture/{name}.md"
        for name in (
            "account_deletion",
            "architecture_deep_dive",
            "biometric_login",
            "database_schema",
            "hmac_session_keys",
            "modular_feature_creation_guide",
            "networking_and_mocking",
            "sdui_and_feature_flags",
            "social_login",
            "subscriptions",
        )
    },
    **{
        f"doc/guidelines/{name}.md": f"guidelines/{name}.md"
        for name in ("coding_guidelines_bloc_cubit", "component_catalog")
    },
    **{f"doc/adr/{p.name}": f"adr/{p.name}" for p in sorted((ROOT / "doc/adr").glob("*.md"))},
}

FORBIDDEN = {
    "an email address": re.compile(r"[\w.+-]+@(?!example\.)[\w-]+\.(?:com|net|org|io|dev|vn)\b"),
    "a Google API key": re.compile(r"AIza[0-9A-Za-z_-]{20,}"),
    "a private key": re.compile(r"BEGIN [A-Z ]*PRIVATE KEY"),
    "a token": re.compile(r"\b(?:ghp|gho|github_pat|sk_live|xox[bp])_?[0-9A-Za-z_-]{16,}"),
    "a path on somebody's computer": re.compile(r"/(?:Users|home)/(?!runner\b)[a-z]\w+"),
}

LINK = re.compile(r"(!?)\[([^\]]*)\]\(([^)\s]+)\)")


def rewrite(text: str, source: Path, page: str, repo_public: bool) -> str:
    def link(match: re.Match) -> str:
        bang, label, target = match.groups()
        blob = f"{REPOSITORY}/blob/main/"
        if target.startswith(blob):
            path, _, anchor = target[len(blob) :].partition("#")
        elif re.match(r"[a-z]+:|#", target):
            if target.startswith(REPOSITORY) and not repo_public:
                return label
            return match.group(0)
        else:
            path, _, anchor = target.partition("#")
            path = os.path.relpath((source.parent / path).resolve(), ROOT)
        if not (ROOT / path).exists():
            sys.exit(f"{source.relative_to(ROOT)}: broken link to {target}")
        if path in PAGES:
            to = os.path.relpath(PAGES[path], os.path.dirname(page) or ".")
            return f"{bang}[{label}]({to}{'#' + anchor if anchor else ''})"
        return f"{bang}[{label}]({blob}{path})" if repo_public else label

    # Code blocks stay as they are.
    parts = re.split(r"(^```.*?^```$)", text, flags=re.M | re.S)
    return "".join(part if i % 2 else LINK.sub(link, part) for i, part in enumerate(parts))


def main() -> None:
    options = argparse.ArgumentParser()
    options.add_argument("--serve", action="store_true")
    options.add_argument("--repo-public", action="store_true")
    args = options.parse_args()

    shutil.rmtree(OUT, ignore_errors=True)
    problems = []
    for source, page in PAGES.items():
        path = ROOT / source
        text = path.read_text()
        for what, pattern in FORBIDDEN.items():
            problems += [f"{source}: {what}: {found}" for found in pattern.findall(text)]
        target = OUT / "docs" / page
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(rewrite(text, path, page, args.repo_public))
    if problems:
        sys.exit("Not for a public page:\n" + "\n".join(problems))

    # The decisions' titles are long; the list of them is generated.
    menu = "".join(f"      - adr/{Path(p).name}\n" for p in PAGES if p.startswith("doc/adr/") and "README" not in p)
    (OUT / "mkdocs.yml").write_text((HERE / "mkdocs.yml").read_text() + menu)
    command = ["serve"] if args.serve else ["build", "--strict"]
    raise SystemExit(subprocess.run([sys.executable, "-m", "mkdocs", *command], cwd=OUT, check=False).returncode)


if __name__ == "__main__":
    main()
