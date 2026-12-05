#!/usr/bin/env python3
"""Analyse the A/B logs of Pink Heist.

    python3 tools/ab/analyze.py <folder or .jsonl files> [--release-only] [--json out.json]

Copy user://ab/ab_events_*.jsonl from every playtest computer into one folder first
(Linux: ~/.local/share/godot/app_userdata/Pink Heist MP/ab/).

Order of the report (the order matters: a failed check makes everything after it untrustworthy):
  1. data quality: sessions, computers, recomputed assignments, sample ratio mismatch (SRM)
  2. primary metric (decided before the test): conversion = opened a match within 300 s of the menu
  3. secondary metrics (Holm-corrected): time to the first match, matches per session (+ CUPED)
  4. guardrail: sessions that ended cleanly (no crash)
  5. Bayesian summary and the decision
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import abstats as ab  # noqa: E402

ALPHA = 0.05


def fmt_ci(ci: tuple[float, float], pct: bool = True) -> str:
    if pct:
        return f"[{ci[0] * 100:+.1f}, {ci[1] * 100:+.1f}] pp"
    return f"[{ci[0]:+.2f}, {ci[1]:+.2f}]"


def analyse(paths: list[Path], experiment: str = "menu_design", release_only: bool = False) -> dict:
    cfg = ab.EXPERIMENTS[experiment]
    arms = sorted(cfg["weights"])
    control = cfg["control"]
    treatment = [a for a in arms if a != control][0]
    out: dict = {"experiment": experiment, "control": control, "treatment": treatment}

    events = ab.load_events(paths)
    sessions = ab.build_sessions(events, experiment)
    rows = ab.analysis_set(sessions, experiment, include_debug=not release_only)
    print(f"== {experiment} v{cfg['version']}: {control} (A, control) vs {treatment} (B)")
    print(f"events {len(events)}, sessions {len(sessions)}, analysed (exposed, not forced) {len(rows)}, "
          f"computers {len({r.install_id for r in rows})}")
    out.update(events=len(events), sessions=len(sessions), analysed=len(rows),
               installs=len({r.install_id for r in rows}))
    if len(rows) < 4:
        print("too few sessions to analyse")
        return out

    # 1. Data quality ---------------------------------------------------------------------------
    print("\n-- 1. data quality")
    mismatches = ab.assignment_mismatches(sessions, experiment)
    print(f"assignments recomputed from the ids: {len(mismatches)} mismatches")
    counts = {a: sum(r.variant == a for r in rows) for a in arms}
    chi2, p_srm = ab.srm_test(counts, cfg["weights"])
    srm = p_srm < 0.001
    print(f"split {counts}; SRM chi2 = {chi2:.2f}, p = {p_srm:.3f} -> {'SRM! stop here' if srm else 'ok'}")
    out.update(mismatches=len(mismatches), counts=counts, srm_chi2=chi2, srm_p=p_srm, srm=srm)

    is_b = np.array([r.variant == treatment for r in rows])
    cluster = np.array([r.install_id for r in rows])
    a_rows = [r for r in rows if r.variant == control]
    b_rows = [r for r in rows if r.variant == treatment]

    # 2. Primary metric -------------------------------------------------------------------------
    print(f"\n-- 2. primary: conversion (a match within {ab.CONVERSION_WINDOW_S:.0f} s of the menu)")
    x_a, n_a = sum(r.converted for r in a_rows), len(a_rows)
    x_b, n_b = sum(r.converted for r in b_rows), len(b_rows)
    pr = ab.two_proportions(x_a, n_a, x_b, n_b, ALPHA)
    y = np.array([float(r.converted) for r in rows])
    d, se_cl, z_cl, p_cl = ab.cluster_delta_diff(y, is_b, cluster)
    lo, hi, _ = ab.cluster_bootstrap_diff(y, is_b, cluster)
    print(f"A {x_a}/{n_a} = {pr.p_a:.3f}   B {x_b}/{n_b} = {pr.p_b:.3f}   diff {pr.diff * 100:+.1f} pp")
    print(f"  z-test (sessions independent)  z = {pr.z:.2f}, p = {pr.p_value:.4f}, Wald CI {fmt_ci(pr.ci_wald)}")
    print(f"  Newcombe score CI {fmt_ci(pr.ci_newcombe)}, Fisher exact p = {pr.p_fisher:.4f}")
    print(f"  cluster-robust (by computer)   z = {z_cl:.2f}, p = {p_cl:.4f}, "
          f"CI {fmt_ci((d - 1.96 * se_cl, d + 1.96 * se_cl))}; cluster bootstrap CI {fmt_ci((lo, hi))}")
    out["primary"] = {"x_a": x_a, "n_a": n_a, "x_b": x_b, "n_b": n_b, "p_a": pr.p_a, "p_b": pr.p_b,
                      "diff": pr.diff, "z": pr.z, "p": pr.p_value, "ci_wald": pr.ci_wald,
                      "ci_newcombe": pr.ci_newcombe, "p_fisher": pr.p_fisher, "se_cluster": se_cl,
                      "p_cluster": p_cl, "ci_cluster": (d - 1.96 * se_cl, d + 1.96 * se_cl),
                      "ci_cluster_boot": (lo, hi)}

    # 3. Secondary metrics ------------------------------------------------------------------------
    print("\n-- 3. secondary (Holm-corrected)")
    secondary_p: dict[str, float] = {}
    t_a = np.array([r.time_to_match for r in a_rows if r.converted])
    t_b = np.array([r.time_to_match for r in b_rows if r.converted])
    if len(t_a) > 2 and len(t_b) > 2:
        t, df, p_t = ab.welch_t(np.log(t_a), np.log(t_b))
        u, p_u = ab.mann_whitney(t_a, t_b)
        ci_med = ab.bootstrap_diff(t_a, t_b, stat=np.median, n_boot=2000)
        ratio = math.exp(np.log(t_b).mean() - np.log(t_a).mean())
        print(f"time to first match (converters only): median A {np.median(t_a):.1f} s, B {np.median(t_b):.1f} s; "
              f"geometric-mean ratio B/A {ratio:.2f}")
        print(f"  Welch t on log(time) t = {t:.2f} (df {df:.0f}), p = {p_t:.4f}; Mann-Whitney p = {p_u:.4f}, "
              f"P(B slower than A) = {u / (len(t_a) * len(t_b)):.2f}; median diff bootstrap CI "
              f"{fmt_ci(ci_med, pct=False)} s")
        secondary_p["time_to_match"] = p_t
        out["time_to_match"] = {"median_a": float(np.median(t_a)), "median_b": float(np.median(t_b)),
                                "ratio": ratio, "p_welch_log": p_t, "p_mw": p_u, "ci_median": ci_med}
    m = np.array([float(r.matches_started) for r in rows])
    x = np.array([float(r.prior_matches) for r in rows])
    d_m, se_m, _, p_m = ab.cluster_delta_diff(m, is_b, cluster)
    m_adj, theta, reduction = ab.cuped(m, x)
    d_c, se_c, _, p_c = ab.cluster_delta_diff(m_adj, is_b, cluster)
    print(f"matches per session: A {m[~is_b].mean():.2f}, B {m[is_b].mean():.2f}, diff {d_m:+.2f} "
          f"(SE {se_m:.3f}, p = {p_m:.4f})")
    print(f"  CUPED with prior matches of the computer: theta {theta:.3f}, variance -{reduction * 100:.0f}%, "
          f"diff {d_c:+.2f} (SE {se_c:.3f}, p = {p_c:.4f})")
    secondary_p["matches_per_session"] = p_c
    out["matches"] = {"a": float(m[~is_b].mean()), "b": float(m[is_b].mean()), "diff": d_m, "se": se_m,
                      "p": p_m, "theta": theta, "reduction": reduction, "diff_cuped": d_c,
                      "se_cuped": se_c, "p_cuped": p_c}
    adjusted = ab.holm(secondary_p)
    print("  Holm-adjusted: " + ", ".join(f"{k} {v:.4f}" for k, v in adjusted.items()))
    out["holm"] = adjusted

    # 4. Guardrail ------------------------------------------------------------------------------------
    clean_a = sum(r.ended_cleanly for r in a_rows) / n_a
    clean_b = sum(r.ended_cleanly for r in b_rows) / n_b
    print(f"\n-- 4. guardrail: sessions that ended cleanly A {clean_a:.3f}, B {clean_b:.3f}")
    guard_ok = clean_b >= clean_a - 0.02
    out["guardrail"] = {"a": clean_a, "b": clean_b, "ok": guard_ok}

    # 5. Bayes and decision ------------------------------------------------------------------------------
    bayes = ab.beta_binomial(x_a, n_a, x_b, n_b)
    print(f"\n-- 5. Bayes (Beta(1,1) prior): P(B > A) = {bayes['p_b_better']:.3f}, "
          f"95% CrI [{bayes['cri_low'] * 100:+.1f}, {bayes['cri_high'] * 100:+.1f}] pp, "
          f"expected loss if B: {bayes['loss_choose_b'] * 100:.2f} pp")
    p_base = max(min(pr.p_a, 0.99), 0.01)
    print(f"design: with {min(n_a, n_b)} sessions per arm the MDE (alpha 5%, power 80%) is "
          f"{ab.mde_two_proportions(p_base, min(n_a, n_b)) * 100:.1f} pp; "
          f"+5 pp needs {ab.sample_size_two_proportions(p_base, 0.05)} per arm")
    out["bayes"] = bayes
    if srm or mismatches:
        decision = "INVALID: fix the data problem first"
    elif pr.diff > 0 and p_cl < ALPHA and guard_ok:
        decision = f"SHIP {treatment}"
    elif pr.diff < 0 and p_cl < ALPHA:
        decision = f"KEEP {control}"
    else:
        decision = "NO DECISION: no significant difference (keep collecting up to the planned n)"
    print(f"\n== decision: {decision}")
    out["decision"] = decision
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="+", type=Path)
    parser.add_argument("--experiment", default="menu_design")
    parser.add_argument("--release-only", action="store_true", help="drop debug builds (editor runs)")
    parser.add_argument("--json", type=Path, help="also write the numbers as JSON")
    args = parser.parse_args()
    result = analyse(args.paths, args.experiment, args.release_only)
    if args.json:
        args.json.write_text(json.dumps(result, indent=2, default=float))


if __name__ == "__main__":
    main()
