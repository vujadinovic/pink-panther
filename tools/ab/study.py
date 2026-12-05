#!/usr/bin/env python3
"""Monte Carlo studies behind the report (docs/ab_test/): every number in the report comes from here.

    python3 tools/ab/study.py [--reps 2000]

Writes docs/ab_test/fig/*.pdf, docs/ab_test/generated/results.tex (LaTeX macros) and the two demo
analyses (generated/demo_ab.txt, demo_aa.txt). All data here is SIMULATED.

Studies:
  hash      the buckets of 100 000 random ids are uniform (chi-square) and two salts are independent
  aa        A/A: how often each test says "significant" when there is no effect (must be ~5%),
            for unit = session and for unit = install analysed per session (the classic mistake)
  pvalues   A/A p-values are uniform on [0, 1]
  peeking   checking after every 50 sessions and stopping at the first p < 0.05
  power     power by sessions per arm: formula vs simulation
  coverage  95% CI coverage with few sessions (Wald vs Newcombe vs cluster-robust)
"""
from __future__ import annotations

import argparse
import contextlib
import io
import math
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy import stats  # noqa: E402

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import abstats as ab  # noqa: E402
import analyze  # noqa: E402
import simulate  # noqa: E402

ROOT = HERE.parent.parent
DOC = ROOT / "docs" / "ab_test"
FIG = DOC / "fig"
GEN = DOC / "generated"

plt.rcParams.update({
    "font.family": "serif",
    "font.serif": ["Latin Modern Roman", "DejaVu Serif"],
    "mathtext.fontset": "cm",
    "axes.unicode_minus": True,
    "font.size": 10,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "figure.figsize": (5.6, 2.9),
    "savefig.bbox": "tight",
})
INK = "#222222"
GREY = "#8a8a8a"
ACCENT = "#c2185b"  # the game's pink, used once per figure for the thing to look at


def expit(v: np.ndarray) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-v))


def population(rng: np.random.Generator, installs: int, lift: float, unit: str, p0: float = 0.6,
               sigma_u: float = 1.0, sessions_mean: float = 2.0):
    """Session-level draw of the simulate.py model (vectorized; Bernoulli(1/2) arms instead of the
    hash: for random ids the hash is a fair coin, which the `hash` study checks)."""
    per = 1 + rng.poisson(sessions_mean, installs)
    cluster = np.repeat(np.arange(installs), per)
    u = rng.normal(0, sigma_u, installs)[cluster]
    if unit == "session":
        is_b = rng.random(len(cluster)) < 0.5
    else:
        is_b = (rng.random(installs) < 0.5)[cluster]
    p = np.clip(expit(math.log(p0 / (1 - p0)) + u) + lift * is_b, 0, 1)
    y = (rng.random(len(cluster)) < p).astype(float)
    return y, is_b, cluster


def naive_z(y: np.ndarray, is_b: np.ndarray) -> float:
    xa, na, xb, nb = y[~is_b].sum(), (~is_b).sum(), y[is_b].sum(), is_b.sum()
    pooled = (xa + xb) / (na + nb)
    se = math.sqrt(pooled * (1 - pooled) * (1 / na + 1 / nb))
    return 2 * stats.norm.sf(abs((xb / nb - xa / na) / se)) if se > 0 else 1.0


# --- studies --------------------------------------------------------------------------------------

def study_hash(macros: dict) -> None:
    rng = np.random.default_rng(10)
    n = 100_000
    ids = [rng.bytes(16).hex() for _ in range(n)]
    b1 = np.array([ab.bucket("menu_design_v1_a7c3", i) for i in ids])
    b2 = np.array([ab.bucket("other_experiment", i) for i in ids])
    counts = np.bincount(b1 // 500, minlength=20)
    chi = stats.chisquare(counts)
    arm1, arm2 = b1 < 5000, b2 < 5000
    table = np.array([[np.sum(arm1 & arm2), np.sum(arm1 & ~arm2)], [np.sum(~arm1 & arm2), np.sum(~arm1 & ~arm2)]])
    ind = stats.chi2_contingency(table, correction=False)
    macros.update(HashN=f"{n:,}".replace(",", "\\,"), HashChi=f"{chi.statistic:.1f}", HashP=f"{chi.pvalue:.2f}",
                  HashIndChi=f"{ind[0]:.2f}", HashIndP=f"{ind[1]:.2f}",
                  HashShareA=f"{arm1.mean() * 100:.2f}")
    fig, ax = plt.subplots(figsize=(5.6, 2.3))
    ax.bar(np.arange(20) * 500 + 250, counts, width=460, color=GREY)
    ax.axhline(n / 20, color=ACCENT, lw=1.2, label=r"očekivano $n/20$")
    ax.set_xlabel(r"bucket ($0, \dots, 9999$), grupe po 500")
    ax.set_ylabel("broj id-jeva")
    ax.set_ylim(0, n / 20 * 1.25)
    ax.legend(frameon=False, loc="upper right")
    fig.savefig(FIG / "hash.pdf")
    plt.close(fig)


def study_aa(macros: dict, reps: int) -> dict:
    rng = np.random.default_rng(20)
    res = {}
    for unit in ("session", "install"):
        p_naive, p_cluster = [], []
        for _ in range(reps):
            y, is_b, cl = population(rng, 150, 0.0, unit, sigma_u=1.5)
            p_naive.append(naive_z(y, is_b))
            p_cluster.append(ab.cluster_delta_diff(y, is_b, cl)[3])
        res[unit] = (np.array(p_naive), np.array(p_cluster))
    se = math.sqrt(0.05 * 0.95 / reps)
    macros.update(AAReps=f"{reps}", AAMcse=f"{se * 100:.1f}",
                  AAfprSessNaive=f"{(res['session'][0] < 0.05).mean() * 100:.1f}",
                  AAfprSessCluster=f"{(res['session'][1] < 0.05).mean() * 100:.1f}",
                  AAfprInstNaive=f"{(res['install'][0] < 0.05).mean() * 100:.1f}",
                  AAfprInstCluster=f"{(res['install'][1] < 0.05).mean() * 100:.1f}")
    # p-value histogram (A/A, unit session, naive): should be flat
    fig, axes = plt.subplots(1, 2, figsize=(5.8, 2.3), sharey=True)
    for ax, (key, title) in zip(axes, [("session", "jedinica = sesija"), ("install", "jedinica = računar")]):
        ax.hist(res[key][0], bins=20, range=(0, 1), color=GREY, edgecolor="white")
        ax.axhline(reps / 20, color=ACCENT, lw=1.2)
        ax.set_title(title + ", naivni $z$-test", fontsize=9)
        ax.set_xlabel("$p$-vrednost")
    axes[0].set_ylabel("broj A/A testova")
    fig.savefig(FIG / "pvalues.pdf")
    plt.close(fig)
    return res


def study_peeking(macros: dict, reps: int) -> None:
    rng = np.random.default_rng(30)
    max_n, step = 2000, 50
    looks = np.arange(step, max_n + 1, step)
    stopped_at = np.full(reps, np.inf)
    final_sig = 0
    for r in range(reps):
        y = (rng.random(max_n) < 0.6).astype(float)
        is_b = rng.random(max_n) < 0.5
        cy_b, cn_b = np.cumsum(y * is_b), np.cumsum(is_b)
        cy_a, cn_a = np.cumsum(y * ~is_b), np.cumsum(~is_b)
        for k, n in enumerate(looks):
            i = n - 1
            pa, pb = cy_a[i] / cn_a[i], cy_b[i] / cn_b[i]
            pooled = (cy_a[i] + cy_b[i]) / n
            se = math.sqrt(pooled * (1 - pooled) * (1 / cn_a[i] + 1 / cn_b[i]))
            if se > 0 and 2 * stats.norm.sf(abs(pb - pa) / se) < 0.05:
                stopped_at[r] = min(stopped_at[r], k + 1)
                if k == len(looks) - 1:
                    final_sig += 1
    n_looks = np.arange(1, len(looks) + 1)
    fpr_by_looks = np.array([(stopped_at <= k).mean() for k in n_looks])
    # Bonferroni-like fix for comparison: alpha / number of looks (conservative).
    macros.update(PeekLooks=f"{len(looks)}", PeekStep=f"{step}", PeekMaxN=f"{max_n}",
                  PeekFpr=f"{fpr_by_looks[-1] * 100:.1f}", PeekFixed=f"{final_sig / reps * 100:.1f}",
                  PeekFprTen=f"{fpr_by_looks[9] * 100:.1f}")
    fig, ax = plt.subplots()
    ax.plot(n_looks, fpr_by_looks * 100, color=ACCENT, lw=1.6, label=r"stani čim $p<0.05$")
    ax.axhline(5, color=GREY, ls="--", lw=1, label="nominalnih 5%")
    ax.set_xlabel(r"broj pogleda na podatke (jedan na svakih %d sesija)" % step)
    ax.set_ylabel("lažno pozitivni (%)")
    ax.set_ylim(0, max(30, fpr_by_looks[-1] * 110))
    ax.legend(frameon=False)
    fig.savefig(FIG / "peeking.pdf")
    plt.close(fig)


def study_power(macros: dict, reps: int) -> None:
    rng = np.random.default_rng(40)
    p0 = 0.6
    ns = np.array([25, 50, 100, 200, 300, 400, 600, 800, 1000])
    fig, ax = plt.subplots()
    for lift, style in [(0.05, ":"), (0.10, "--"), (0.15, "-")]:
        theory = [ab.power_two_proportions(p0, lift, int(n)) for n in ns]
        ax.plot(ns, theory, ls=style, color=INK, lw=1.2, label=rf"$\delta = {int(lift * 100)}$ pp")
        sim = []
        for n in ns[::2]:
            hits = 0
            for _ in range(max(reps // 4, 200)):
                a = rng.random(n) < p0
                b = rng.random(n) < p0 + lift
                hits += ab.two_proportions(int(a.sum()), n, int(b.sum()), n).p_value < 0.05
            sim.append(hits / max(reps // 4, 200))
        ax.plot(ns[::2], sim, "o", color=ACCENT, ms=3.5)
    ax.axhline(0.8, color=GREY, lw=0.8)
    ax.set_xlabel(r"sesija po grani ($n$)")
    ax.set_ylabel("moć testa")
    ax.legend(frameon=False, loc="lower right")
    fig.savefig(FIG / "power.pdf")
    plt.close(fig)
    macros.update(NFive=f"{ab.sample_size_two_proportions(p0, 0.05)}",
                  NTen=f"{ab.sample_size_two_proportions(p0, 0.10)}",
                  NFifteen=f"{ab.sample_size_two_proportions(p0, 0.15)}",
                  MdeHundred=f"{ab.mde_two_proportions(p0, 100) * 100:.1f}",
                  MdeFifty=f"{ab.mde_two_proportions(p0, 50) * 100:.1f}")


def study_coverage(macros: dict, reps: int) -> None:
    rng = np.random.default_rng(50)
    lift = 0.10
    cover = {"wald": 0, "newcombe": 0, "cluster": 0}
    # true lift on the probability scale, with the clip at 1: estimate it from a huge population
    yb, ib, _ = population(np.random.default_rng(51), 400_000, lift, "session")
    true = yb[ib].mean() - yb[~ib].mean()
    for _ in range(reps):
        y, is_b, cl = population(rng, 25, lift, "session")
        xa, na, xb, nb = int(y[~is_b].sum()), int((~is_b).sum()), int(y[is_b].sum()), int(is_b.sum())
        if min(na, nb) < 2:
            continue
        r = ab.two_proportions(xa, na, xb, nb)
        d, se, _, _ = ab.cluster_delta_diff(y, is_b, cl)
        cover["wald"] += r.ci_wald[0] <= true <= r.ci_wald[1]
        cover["newcombe"] += r.ci_newcombe[0] <= true <= r.ci_newcombe[1]
        cover["cluster"] += d - 1.96 * se <= true <= d + 1.96 * se
    macros.update(CovWald=f"{cover['wald'] / reps * 100:.1f}",
                  CovNewcombe=f"{cover['newcombe'] / reps * 100:.1f}",
                  CovCluster=f"{cover['cluster'] / reps * 100:.1f}", CovTrue=f"{true * 100:.1f}")


def demos(macros: dict) -> None:
    import tempfile
    for name, lift, ratio, seed in [("demo_ab", 0.08, 0.8, 7), ("demo_aa", 0.0, 1.0, 8)]:
        with tempfile.TemporaryDirectory() as tmp:
            simulate.simulate(Path(tmp), installs=150, lift=lift, time_ratio=ratio, seed=seed)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                out = analyze.analyse([Path(tmp)])
            text = buf.getvalue().replace(tmp, "<folder>")
        (GEN / f"{name}.txt").write_text(text)
        key = "Ab" if name == "demo_ab" else "Aa"
        macros[f"Demo{key}Diff"] = f"{out['primary']['diff'] * 100:+.1f}"
        macros[f"Demo{key}P"] = f"{out['primary']['p_cluster']:.4f}"
        macros[f"Demo{key}Sessions"] = f"{out['analysed']}"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--reps", type=int, default=2000)
    args = parser.parse_args()
    FIG.mkdir(parents=True, exist_ok=True)
    GEN.mkdir(parents=True, exist_ok=True)
    macros: dict[str, str] = {}
    for step in (study_hash, demos):
        step(macros)
        print("done", step.__name__)
    for step in (study_aa, study_peeking, study_power, study_coverage):
        step(macros, args.reps)
        print("done", step.__name__)
    lines = ["% Generated by tools/ab/study.py: do not edit. All values come from SIMULATED data."]
    lines += [f"\\newcommand{{\\{k}}}{{{v}}}" for k, v in sorted(macros.items())]
    (GEN / "results.tex").write_text("\n".join(lines) + "\n")
    for k, v in sorted(macros.items()):
        print(f"  {k} = {v}")


if __name__ == "__main__":
    main()
