"""
CLI Test Runner for the TYHI WK-20 Opaque-Box 4-Tier E2E Verification Suite.
Enforces strict no-skip-pass semantics (`len(result.skipped) == 0`).

Usage:
    python.exe run_e2e.py --tier {1,2,3,4,all} [--target <dir>] [--self-test] [--json-out <path>] [--verbose]
"""
from __future__ import annotations

import argparse
import io
import json
import os
import shutil
import sys
import tempfile
import time
import unittest
from pathlib import Path
from typing import Any

THIS_DIR = Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

TIER_MODULES: dict[str, str] = {
    "1": "test_tier1_features",
    "2": "test_tier2_boundaries",
    "3": "test_tier3_pairwise",
    "4": "test_tier4_scenarios",
}


class StructuredTestResult(unittest.TextTestResult):
    def __init__(self, stream: Any, descriptions: bool, verbosity: int) -> None:
        super().__init__(stream, descriptions, verbosity)
        self.records: list[dict[str, Any]] = []
        self._starts: dict[str, float] = {}

    def startTest(self, test: unittest.TestCase) -> None:
        self._starts[test.id()] = time.perf_counter()
        super().startTest(test)

    def _record(self, test: unittest.TestCase, status: str, message: str = "") -> None:
        dt_ms = (time.perf_counter() - self._starts.get(test.id(), time.perf_counter())) * 1000.0
        parts = test.id().split(".")
        mod = parts[0] if parts else ""
        method = parts[-1] if parts else test.id()
        tier = "unknown"
        for t, m in TIER_MODULES.items():
            if mod.startswith(m):
                tier = f"tier{t}"
                break
        self.records.append({
            "id": test.id(),
            "module": mod,
            "tier": tier,
            "method": method,
            "status": status,
            "duration_ms": round(dt_ms, 2),
            "message": message,
        })

    def addSuccess(self, test: unittest.TestCase) -> None:
        super().addSuccess(test)
        self._record(test, "PASS")

    def addFailure(self, test: unittest.TestCase, err: Any) -> None:
        super().addFailure(test, err)
        self._record(test, "FAIL", self._exc_info_to_string(err, test))

    def addError(self, test: unittest.TestCase, err: Any) -> None:
        super().addError(test, err)
        self._record(test, "ERROR", self._exc_info_to_string(err, test))

    def addSkip(self, test: unittest.TestCase, reason: str) -> None:
        super().addSkip(test, reason)
        self._record(test, "SKIP_PROHIBITED", reason)


def _parse_tiers(tier_arg: str) -> list[str]:
    raw = tier_arg.strip().lower()
    if raw == "all":
        return ["1", "2", "3", "4"]
    tokens = [t.strip() for t in raw.split(",") if t.strip()]
    if not tokens or any(t not in TIER_MODULES for t in tokens):
        raise ValueError(f"Invalid --tier value: '{tier_arg}'. Expected 1, 2, 3, 4, or all.")
    seen: list[str] = []
    for t in tokens:
        if t not in seen:
            seen.append(t)
    return seen


def _load_suite(tiers: list[str], method_filter: list[str] | None = None) -> unittest.TestSuite:
    loader = unittest.TestLoader()
    suite = unittest.TestSuite()
    for t in tiers:
        mod = __import__(TIER_MODULES[t])
        loaded = loader.loadTestsFromModule(mod)
        if method_filter is None:
            suite.addTests(loaded)
        else:
            for grp in loaded:
                for tc in grp:
                    if any(tc.id().endswith(mf) or mf in tc.id() for mf in method_filter):
                        suite.addTest(tc)
    return suite


def _run_suite(target_dir: Path, tiers: list[str], verbose: bool = False, method_filter: list[str] | None = None) -> tuple[StructuredTestResult, str]:
    os.environ["WK20_E2E_TARGET"] = str(target_dir.resolve())
    suite = _load_suite(tiers, method_filter=method_filter)
    buf = io.StringIO()
    stream = sys.stdout if verbose and method_filter is None else buf
    runner = unittest.TextTestRunner(
        stream=stream,
        verbosity=2 if (verbose and method_filter is None) else 1,
        resultclass=StructuredTestResult,
    )
    result = runner.run(suite)
    return result, buf.getvalue()


def _run_self_test(tiers: list[str], verbose: bool) -> tuple[dict[str, Any], int]:
    from e2e_fixtures import (
        build_synthetic_wk20_tree,
        mutate_m1_missing_deliverable,
        mutate_m2_quarantine_contamination,
        mutate_m3_broken_sw_dag_and_material,
        mutate_m4_static_wrong_res_video,
        mutate_m5_sw_warning_low_fps_missing_part,
        run_common_unit_checks,
    )

    unit_report = run_common_unit_checks()
    if verbose:
        print(f"[self-test] Common parser/solver unit checks: {len(unit_report)} passed")

    with tempfile.TemporaryDirectory(prefix="wk20_e2e_selftest_") as td:
        td_path = Path(td)
        base_tree = td_path / "positive_tree"
        if verbose:
            print(f"[self-test] Building synthetic v2.0 WK-20 tree in {base_tree} ...")
        t0 = time.perf_counter()
        build_synthetic_wk20_tree(base_tree)
        if verbose:
            print(f"[self-test] Synthetic tree built in {time.perf_counter() - t0:.2f}s. Running tiers {tiers} ...")

        pos_res, _ = _run_suite(base_tree, tiers, verbose=verbose)
        pos_ok = (
            pos_res.testsRun > 0
            and len(pos_res.failures) == 0
            and len(pos_res.errors) == 0
            and len(pos_res.skipped) == 0
        )

        # 5 Mandatory Negative Mutants
        mutants_cfg = [
            (
                "M1_missing_deliverable",
                mutate_m1_missing_deliverable,
                ["1", "3", "4"],
                ["test_T1_F09_01", "test_T1_F10_01", "test_T3_10", "test_T4_5", "test_T4_6"],
            ),
            (
                "M2_quarantine_contamination",
                mutate_m2_quarantine_contamination,
                ["1", "2", "4"],
                ["test_T1_F05_05", "test_T2_F01_01", "test_T2_F02_06", "test_T2_F05_02", "test_T4_1"],
            ),
            (
                "M3_broken_sw_dag_and_material",
                mutate_m3_broken_sw_dag_and_material,
                ["3", "4"],
                ["test_T3_02", "test_T3_15", "test_T3_16", "test_T4_2", "test_T4_7"],
            ),
            (
                "M4_static_wrong_res_video",
                mutate_m4_static_wrong_res_video,
                ["2", "3", "4"],
                ["test_T2_F10_02", "test_T3_18", "test_T3_20", "test_T4_5"],
            ),
            (
                "M5_sw_warning_low_fps_missing_part",
                mutate_m5_sw_warning_low_fps_missing_part,
                ["1", "2", "3", "4"],
                ["test_T1_F08_01", "test_T1_F10_03", "test_T1_F11_06", "test_T2_F10_02", "test_T3_05", "test_T3_18", "test_T4_2", "test_T4_7"],
            ),
        ]

        mutant_reports: list[dict[str, Any]] = []
        all_mutants_caught = True
        for name, mut_fn, m_tiers, m_filters in mutants_cfg:
            m_dir = td_path / name
            shutil.copytree(base_tree, m_dir)
            mut_fn(m_dir)
            m_res, _ = _run_suite(m_dir, m_tiers, verbose=False, method_filter=m_filters)
            caught = (len(m_res.failures) + len(m_res.errors)) > 0 and len(m_res.skipped) == 0
            if not caught:
                all_mutants_caught = False
            failed_ids = [r["method"] for r in m_res.records if r["status"] in ("FAIL", "ERROR")]
            mutant_reports.append({
                "mutant": name,
                "caught": caught,
                "tests_run": m_res.testsRun,
                "failed_count": len(m_res.failures) + len(m_res.errors),
                "skipped_count": len(m_res.skipped),
                "failed_methods": failed_ids,
            })
            if verbose:
                status_str = "CAUGHT" if caught else "ESCAPED (BAD!)"
                print(f"[self-test] Mutant {name}: {status_str} (failed {len(failed_ids)}/{m_res.testsRun}: {failed_ids})")

        overall_ok = pos_ok and all_mutants_caught and len(unit_report) > 0
        report = {
            "mode": "self-test",
            "tiers": tiers,
            "tests_run": pos_res.testsRun,
            "passed": pos_res.testsRun - len(pos_res.failures) - len(pos_res.errors) - len(pos_res.skipped),
            "failures": len(pos_res.failures),
            "errors": len(pos_res.errors),
            "skipped": len(pos_res.skipped),
            "unit_checks": unit_report,
            "mutants": mutant_reports,
            "overall_pass": overall_ok,
            "records": pos_res.records,
        }
        return report, (0 if overall_ok else 1)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="TYHI WK-20 Opaque-Box 4-Tier E2E Runner")
    parser.add_argument("--tier", default="all", help="Tiers to execute: 1, 2, 3, 4, comma list, or all")
    parser.add_argument("--target", default=str(THIS_DIR.parent), help="Path to wk20_build directory")
    parser.add_argument("--self-test", action="store_true", help="Run against ephemeral synthetic v2.0 WK-20 tree + 5 negative mutants")
    parser.add_argument("--json-out", default=None, help="Optional path to write structured JSON report")
    parser.add_argument("--verbose", "-v", action="store_true", help="Verbose test output")

    try:
        args = parser.parse_args(argv)
        tiers = _parse_tiers(args.tier)
    except SystemExit as exc:
        if exc.code is None:
            return 0
        return exc.code if isinstance(exc.code, int) else 2
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    if args.self_test:
        report, exit_code = _run_self_test(tiers, verbose=args.verbose)
    else:
        target_dir = Path(args.target)
        if not target_dir.exists() or not target_dir.is_dir():
            print(f"ERROR: --target directory does not exist: {target_dir}", file=sys.stderr)
            return 2

        res, captured = _run_suite(target_dir, tiers, verbose=args.verbose)
        if not args.verbose and captured:
            print(captured)

        skip_violation = len(res.skipped) > 0
        if skip_violation:
            print(f"FAIL: skip-pass loophole prohibited ({len(res.skipped)} skipped tests)", file=sys.stderr)

        overall_ok = (
            res.testsRun > 0
            and len(res.failures) == 0
            and len(res.errors) == 0
            and not skip_violation
        )
        report = {
            "mode": "target",
            "target": str(target_dir.resolve()),
            "tiers": tiers,
            "tests_run": res.testsRun,
            "passed": res.testsRun - len(res.failures) - len(res.errors) - len(res.skipped),
            "failures": len(res.failures),
            "errors": len(res.errors),
            "skipped": len(res.skipped),
            "overall_pass": overall_ok,
            "records": res.records,
        }
        exit_code = 0 if overall_ok else 1

    if args.json_out:
        out_p = Path(args.json_out)
        out_p.parent.mkdir(parents=True, exist_ok=True)
        out_p.write_text(json.dumps(report, indent=2), encoding="utf-8")

    summary = (
        f"[E2E SUMMARY] mode={report['mode']} tiers={','.join(tiers)} "
        f"run={report['tests_run']} pass={report['passed']} "
        f"fail={report['failures']} err={report['errors']} skip={report['skipped']} "
        f"exit={exit_code}"
    )
    print(summary)
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
