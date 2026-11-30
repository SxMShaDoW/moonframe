#!/usr/bin/env python3
"""Unit tests for scripts/check-invariants.py."""

from __future__ import annotations

import importlib.util
import pathlib
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-invariants.py"
SPEC = importlib.util.spec_from_file_location("check_invariants", SCRIPT)
assert SPEC is not None and SPEC.loader is not None
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)


class TestCheckInvariants(unittest.TestCase):
    def test_flags_pid_only_temp_filename(self) -> None:
        bad = 'let temp = file.with_extension(format!("{}.tmp", std::process::id()));'
        errs = MOD.check_rust_source("crates/foo/src/lib.rs", bad)
        self.assertEqual(len(errs), 1)
        self.assertIn("no-pid-only-temp", errs[0])

        good = 'let temp = file.with_extension(format!("{}-{seq}.tmp", std::process::id()));'
        self.assertEqual(MOD.check_rust_source("crates/foo/src/lib.rs", good), [])

    def test_flags_adhoc_http_host_split(self) -> None:
        bad = """
        let Some(rest) = url.strip_prefix("http://") else { return false; };
        let host = host.rsplit_once(':').map_or(host, |(h, _)| h);
        """
        errs = MOD.check_rust_source("crates/foo/src/net.rs", bad)
        self.assertEqual(len(errs), 1)
        self.assertIn("no-adhoc-http-host-split", errs[0])

    def test_gated_providers_sync_catches_missing_provider_and_key(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = pathlib.Path(td)
            pkg = root / "crates/moonframe-packages/src/packages.rs"
            pkg.parent.mkdir(parents=True)
            pkg.write_text(
                'const GATED: &[(&str, &str, &[&str])] = &[\n'
                '    ("acp", include_str!("x"), &["allow"]),\n'
                '];\n',
                encoding="utf-8",
            )
            acp = root / "app/providers/acp/provider.toml"
            acp.parent.mkdir(parents=True)
            acp.write_text("[settings]\nallow = {}\nstarters = [\"feedback\"]\n", encoding="utf-8")

            gh = root / "app/providers/github/provider.toml"
            gh.parent.mkdir(parents=True)
            gh.write_text("[settings]\naccounts = [\"forge\"]\n", encoding="utf-8")

            errs = MOD.check_gated_providers(root)
            self.assertEqual(len(errs), 2)
            self.assertTrue(any("starters" in e for e in errs))
            self.assertTrue(any("github" in e for e in errs))


if __name__ == "__main__":
    unittest.main()
