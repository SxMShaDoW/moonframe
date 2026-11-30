#!/usr/bin/env python3
"""Enforce architectural and security invariants across the repository.

Rules enforced:
  1. gated-providers-sync: every app/providers/*/provider.toml declaring a
     privileged mod gate key under [settings] (accounts, allow, folders,
     recorders, starters, writers) must be listed in
     crates/moonframe-packages/src/packages.rs GATED with all of those keys.
  2. no-pid-only-temp: forbids PID-only temp filenames such as
     `format!("{}.tmp", std::process::id())` or `.partial` without a sequence
     counter or random nonce in Rust production code.
  3. no-adhoc-http-host-split: forbids ad-hoc `strip_prefix("http://")` paired
     with `rsplit_once(':')` URL host checks in Rust code (use a real URI parser).
"""

from __future__ import annotations

import pathlib
import re
import sys
import tomllib

GATE_KEYS = ("accounts", "allow", "folders", "recorders", "starters", "writers")

PID_ONLY_TEMP_RE = re.compile(
    r'format!\(\s*"[^"]*\{\}\.(?:tmp|partial)"\s*,\s*(?:std::)?process::id\(\)\s*\)'
)

GATED_ENTRY_RE = re.compile(
    r'\(\s*"([^"]+)"\s*,\s*include_str!\([^)]+\)\s*,\s*&\[([^\]]+)\]\s*,?\s*\)',
    re.S,
)


def parse_gated_table(packages_rs: str) -> dict[str, set[str]]:
    start = packages_rs.find("const GATED:")
    if start == -1:
        return {}
    end = packages_rs.find("];", start)
    block = packages_rs[start:end]
    result: dict[str, set[str]] = {}
    for match in GATED_ENTRY_RE.finditer(block):
        provider = match.group(1)
        keys = set(re.findall(r'"([^"]+)"', match.group(2)))
        result[provider] = keys
    return result


def check_gated_providers(root: pathlib.Path) -> list[str]:
    errors: list[str] = []
    packages_path = root / "crates/moonframe-packages/src/packages.rs"
    if not packages_path.exists():
        return errors
    gated = parse_gated_table(packages_path.read_text(encoding="utf-8"))
    providers_dir = root / "app/providers"
    if not providers_dir.exists():
        return errors
    for manifest in sorted(providers_dir.glob("*/provider.toml")):
        name = manifest.parent.name
        data = tomllib.loads(manifest.read_text(encoding="utf-8"))
        settings = data.get("settings", {})
        if not isinstance(settings, dict):
            continue
        present = {k for k in GATE_KEYS if k in settings}
        if not present:
            continue
        if name not in gated:
            errors.append(
                f"gated-providers-sync: {manifest.relative_to(root)} declares "
                f"{sorted(present)}, but `{name}` is missing from GATED in "
                "crates/moonframe-packages/src/packages.rs"
            )
            continue
        missing = present - gated[name]
        if missing:
            errors.append(
                f"gated-providers-sync: {manifest.relative_to(root)} declares "
                f"{sorted(missing)}, which is missing from GATED[\"{name}\"] in "
                "crates/moonframe-packages/src/packages.rs"
            )
    return errors


def check_rust_source(rel_path: str, text: str) -> list[str]:
    errors: list[str] = []
    for match in PID_ONLY_TEMP_RE.finditer(text):
        line = text.count("\n", 0, match.start()) + 1
        errors.append(
            f"no-pid-only-temp: {rel_path}:{line} uses PID-only temp filename; "
            "add a monotonic sequence counter or use tempfile"
        )
    if 'strip_prefix("http://")' in text and "rsplit_once(':')" in text:
        errors.append(
            f"no-adhoc-http-host-split: {rel_path} combines strip_prefix(\"http://\") "
            "with rsplit_once(':'); parse with a real URI parser instead"
        )
    return errors


def check_repo(root: pathlib.Path) -> list[str]:
    errors = check_gated_providers(root)
    crates_dir = root / "crates"
    if crates_dir.exists():
        for rs in sorted(crates_dir.rglob("*.rs")):
            rel = rs.relative_to(root).as_posix()
            errors.extend(check_rust_source(rel, rs.read_text(encoding="utf-8")))
    return errors


def main() -> int:
    root = pathlib.Path(__file__).resolve().parent.parent
    errors = check_repo(root)
    if errors:
        for err in errors:
            print(f"FAIL: {err}", file=sys.stderr)
        return 1
    print("All architectural invariants passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
