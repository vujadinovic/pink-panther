"""A/B test statistics for Pink Heist (the game logs, this module analyses).

Everything the report (docs/ab_test/) explains is here, written out by hand so every formula can be
read and checked; tests/test_abstats.py compares the hand-written ones with scipy.

Pipeline:  JSONL events  ->  one row per session  ->  checks (integrity, SRM)  ->  metrics  ->  tests.
"""
from __future__ import annotations

import hashlib
import json
import math
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Iterable, Sequence

import numpy as np
from scipy import stats

BUCKETS = 10_000
# Must match scripts/ab/ab_config.gd. The analysis recomputes every assignment with it.
# Version 4 (design1 vs design3) is the last test: since 2026-12-08 the experiment is disabled in the
# game (design 3 is the only menu), so no new assignments are logged. Kept for the v4 data.
EXPERIMENTS = {
    "menu_design": {
        "version": 4,
        "salt": "menu_design_v4_c91e",
        "unit": "session",
        "control": "design1",
        "weights": {"design1": 50.0, "design3": 50.0},
    },
}
# Primary metric: the session opened a match within this many seconds of first seeing the menu.
CONVERSION_WINDOW_S = 300.0


# --- 1. Assignment (mirror of ABTest.bucket / variant_for_bucket in GDScript) -----------------

def bucket(salt: str, unit_id: str) -> int:
    """0..9999 from the first 32 bits of sha256("salt:unit_id")."""
    digest = hashlib.sha256(f"{salt}:{unit_id}".encode("utf-8")).hexdigest()
    return int(digest[:8], 16) % BUCKETS


def variant_for_bucket(weights: dict[str, float], b: int) -> str:
    """Arms sorted by name; each owns a share of the buckets proportional to its weight."""
    names = sorted(weights)
    total = sum(weights[n] for n in names)
    cumulative = 0.0
    for name in names:
        cumulative += weights[name]
        if b < cumulative / total * BUCKETS:
            return name
    return names[-1]


# --- 2. Loading events and building the session table ---------------------------------------

def load_events(paths: Iterable[Path]) -> list[dict]:
    """Read every *.jsonl file (or folder of them). Bad lines are counted and skipped, duplicates
    (the same file copied twice) are dropped."""
    events, seen, bad = [], set(), 0
    files: list[Path] = []
    for p in paths:
        p = Path(p)
        files.extend(sorted(p.glob("**/*.jsonl")) if p.is_dir() else [p])
    for f in files:
        for line in f.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            try:
                e = json.loads(line)
            except json.JSONDecodeError:
                bad += 1
                continue
            key = (e.get("session_id"), e.get("event"), e.get("t"))
            if key in seen:
                continue
            seen.add(key)
            events.append(e)
    events.sort(key=lambda e: (e.get("ts", 0.0), e.get("t", 0.0)))
    if bad:
        print(f"warning: {bad} unreadable lines skipped")
    return events


@dataclass
class Session:
    session_id: str
    install_id: str
    variant: str | None = None
    bucket: int | None = None
    forced: bool = False
    version: int | None = None
    unit: str = "session"
    build: str = ""
    start_ts: float = math.inf
    exposed: bool = False
    first_exposure_t: float | None = None
    converted: bool = False          # primary metric
    time_to_match: float | None = None
    matches_started: int = 0
    matches_ended: int = 0
    ended_cleanly: bool = False      # a session_end event arrived (guardrail: crashes)
    duration: float | None = None
    prior_matches: int = 0           # CUPED covariate: the install's matches before this session
    extra: dict = field(default_factory=dict)


def build_sessions(events: Sequence[dict], experiment: str = "menu_design") -> list[Session]:
    """One row per session. Only events of the session itself are used (no joins needed)."""
    sessions: dict[str, Session] = {}
    for e in events:
        sid = e["session_id"]
        s = sessions.setdefault(sid, Session(sid, e["install_id"]))
        s.start_ts = min(s.start_ts, e.get("ts", math.inf))
        props = e.get("props", {})
        kind = e["event"]
        if kind == "session_start":
            s.build = props.get("build", "")
        elif kind == "assignment" and props.get("experiment") == experiment:
            s.variant = e["arms"].get(experiment)
            s.bucket = props.get("bucket")
            s.forced = bool(props.get("forced", False))
            s.version = props.get("version")
            s.unit = props.get("unit", "session")
        elif kind == "exposure" and props.get("experiment") == experiment:
            if not s.exposed:
                s.exposed = True
                s.first_exposure_t = e["t"]
        elif kind == "match_started":
            s.matches_started += 1
            if s.exposed and s.time_to_match is None:
                s.time_to_match = e["t"] - s.first_exposure_t
                s.converted = s.time_to_match <= CONVERSION_WINDOW_S
        elif kind == "match_ended":
            s.matches_ended += 1
        elif kind == "session_end":
            s.ended_cleanly = True
            s.duration = props.get("duration")
    # Pre-period covariate for CUPED: matches the same computer started in earlier sessions.
    by_install: dict[str, list[Session]] = {}
    for s in sessions.values():
        by_install.setdefault(s.install_id, []).append(s)
    for rows in by_install.values():
        rows.sort(key=lambda r: r.start_ts)
        running = 0
        for r in rows:
            r.prior_matches = running
            running += r.matches_started
    return list(sessions.values())


def analysis_set(sessions: Sequence[Session], experiment: str = "menu_design",
                 include_debug: bool = True) -> list[Session]:
    """The sessions that count: exposed, not forced, the current version of the experiment."""
    version = EXPERIMENTS[experiment]["version"]
    rows = [s for s in sessions if s.exposed and s.variant and not s.forced and s.version == version]
    if not include_debug:
        rows = [s for s in rows if s.build == "release"]
    return rows


# --- 3. Data-quality checks ---------------------------------------------------------------------

def assignment_mismatches(sessions: Sequence[Session], experiment: str = "menu_design") -> list[str]:
    """Recompute every arm from the ids; any difference means a bug (or tampered data)."""
    cfg = EXPERIMENTS[experiment]
    bad = []
    for s in sessions:
        if s.variant is None or s.forced or s.version != cfg["version"]:
            continue
        unit = s.session_id if s.unit == "session" else s.install_id
        b = bucket(cfg["salt"], unit)
        if b != s.bucket or variant_for_bucket(cfg["weights"], b) != s.variant:
            bad.append(s.session_id)
    return bad


def srm_test(counts: dict[str, int], weights: dict[str, float]) -> tuple[float, float]:
    """Sample ratio mismatch: Pearson chi-square goodness of fit of the arm counts to the weights.
    Returns (chi2, p). p < 0.001 = the split is broken: do not trust any other result."""
    names = sorted(weights)
    n = sum(counts.get(k, 0) for k in names)
    total_w = sum(weights.values())
    chi2 = 0.0
    for k in names:
        expected = n * weights[k] / total_w
        chi2 += (counts.get(k, 0) - expected) ** 2 / expected
    return chi2, float(stats.chi2.sf(chi2, df=len(names) - 1))


# --- 4. Frequentist tests -----------------------------------------------------------------------

@dataclass
class PropResult:
    p_a: float
    p_b: float
    diff: float
    ci_wald: tuple[float, float]
    ci_newcombe: tuple[float, float]
    z: float
    p_value: float
    p_fisher: float


def wilson_ci(x: int, n: int, alpha: float = 0.05) -> tuple[float, float]:
    """Wilson score interval for one proportion (good also for small n and p near 0 or 1)."""
    if n == 0:
        return (0.0, 1.0)
    z = stats.norm.ppf(1 - alpha / 2)
    p = x / n
    centre = (p + z * z / (2 * n)) / (1 + z * z / n)
    half = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / (1 + z * z / n)
    return centre - half, centre + half


def two_proportions(x_a: int, n_a: int, x_b: int, n_b: int, alpha: float = 0.05) -> PropResult:
    """B minus A. z-test with the pooled variance (H0: p_a = p_b), Wald CI with the unpooled one,
    Newcombe's hybrid score CI (method 10), and Fisher's exact test for small samples."""
    p_a, p_b = x_a / n_a, x_b / n_b
    diff = p_b - p_a
    pooled = (x_a + x_b) / (n_a + n_b)
    se0 = math.sqrt(pooled * (1 - pooled) * (1 / n_a + 1 / n_b))
    z = diff / se0 if se0 > 0 else 0.0
    p_value = 2 * stats.norm.sf(abs(z))
    zc = stats.norm.ppf(1 - alpha / 2)
    se = math.sqrt(p_a * (1 - p_a) / n_a + p_b * (1 - p_b) / n_b)
    la, ua = wilson_ci(x_a, n_a, alpha)
    lb, ub = wilson_ci(x_b, n_b, alpha)
    newcombe = (diff - math.sqrt((p_b - lb) ** 2 + (ua - p_a) ** 2),
                diff + math.sqrt((ub - p_b) ** 2 + (p_a - la) ** 2))
    _, p_fisher = stats.fisher_exact([[x_b, n_b - x_b], [x_a, n_a - x_a]])
    return PropResult(p_a, p_b, diff, (diff - zc * se, diff + zc * se), newcombe, z, p_value,
                      float(p_fisher))


def welch_t(a: np.ndarray, b: np.ndarray) -> tuple[float, float, float]:
    """Welch's t-test (unequal variances). Returns (t, df, two-sided p)."""
    va, vb = a.var(ddof=1) / len(a), b.var(ddof=1) / len(b)
    t = (b.mean() - a.mean()) / math.sqrt(va + vb)
    df = (va + vb) ** 2 / (va ** 2 / (len(a) - 1) + vb ** 2 / (len(b) - 1))
    return t, df, float(2 * stats.t.sf(abs(t), df))


def mann_whitney(a: np.ndarray, b: np.ndarray) -> tuple[float, float]:
    """Rank test, no normality assumed. Returns (U for B, p). Also gives P(B > A) = U / (n_a n_b)."""
    res = stats.mannwhitneyu(b, a, alternative="two-sided")
    return float(res.statistic), float(res.pvalue)


def holm(p_values: dict[str, float]) -> dict[str, float]:
    """Holm-Bonferroni adjusted p-values (family-wise error <= alpha over the secondary metrics)."""
    items = sorted(p_values.items(), key=lambda kv: kv[1])
    m, running, out = len(items), 0.0, {}
    for i, (k, p) in enumerate(items):
        running = max(running, min(1.0, (m - i) * p))
        out[k] = running
    return out


# --- 5. Resampling ------------------------------------------------------------------------------

def bootstrap_diff(a: np.ndarray, b: np.ndarray, stat: Callable[[np.ndarray], float] = np.mean,
                   n_boot: int = 4000, alpha: float = 0.05,
                   rng: np.random.Generator | None = None) -> tuple[float, float]:
    """Percentile bootstrap CI for stat(B) - stat(A), resampling each arm on its own."""
    rng = rng or np.random.default_rng(0)
    ia = rng.integers(0, len(a), size=(n_boot, len(a)))
    ib = rng.integers(0, len(b), size=(n_boot, len(b)))
    if stat is np.mean:
        diffs = b[ib].mean(axis=1) - a[ia].mean(axis=1)
    else:
        diffs = np.array([stat(b[ib[k]]) - stat(a[ia[k]]) for k in range(n_boot)])
    return float(np.quantile(diffs, alpha / 2)), float(np.quantile(diffs, 1 - alpha / 2))


def cluster_bootstrap_diff(y: np.ndarray, is_b: np.ndarray, cluster: np.ndarray,
                           n_boot: int = 2000, alpha: float = 0.05,
                           rng: np.random.Generator | None = None) -> tuple[float, float, float]:
    """CI for mean(B) - mean(A) when rows are not independent: resample whole clusters (computers),
    keep all their sessions. Returns (low, high, bootstrap standard error)."""
    rng = rng or np.random.default_rng(0)
    ids, inv = np.unique(cluster, return_inverse=True)
    k = len(ids)
    # Per cluster sums, so one resample is a weighted sum (fast, no Python loop over rows).
    sb = np.bincount(inv, weights=y * is_b, minlength=k)
    nb = np.bincount(inv, weights=is_b.astype(float), minlength=k)
    sa = np.bincount(inv, weights=y * (1 - is_b), minlength=k)
    na = np.bincount(inv, weights=(1 - is_b).astype(float), minlength=k)
    w = rng.multinomial(k, np.full(k, 1.0 / k), size=n_boot).astype(float)  # cluster counts
    with np.errstate(invalid="ignore", divide="ignore"):
        diffs = (w @ sb) / (w @ nb) - (w @ sa) / (w @ na)
    diffs = diffs[np.isfinite(diffs)]
    return (float(np.quantile(diffs, alpha / 2)), float(np.quantile(diffs, 1 - alpha / 2)),
            float(diffs.std(ddof=1)))


# --- 6. Bayesian view ---------------------------------------------------------------------------

def beta_binomial(x_a: int, n_a: int, x_b: int, n_b: int, prior: tuple[float, float] = (1.0, 1.0),
                  draws: int = 200_000, rng: np.random.Generator | None = None) -> dict[str, float]:
    """Posterior Beta(a + x, b + n - x) per arm. P(B > A), the expected loss of choosing B (how much
    conversion we lose on average if B is in fact worse) and a 95% credible interval of p_B - p_A."""
    rng = rng or np.random.default_rng(0)
    a0, b0 = prior
    pa = rng.beta(a0 + x_a, b0 + n_a - x_a, draws)
    pb = rng.beta(a0 + x_b, b0 + n_b - x_b, draws)
    d = pb - pa
    return {
        "p_b_better": float((d > 0).mean()),
        "loss_choose_b": float(np.maximum(pa - pb, 0).mean()),
        "loss_choose_a": float(np.maximum(pb - pa, 0).mean()),
        "cri_low": float(np.quantile(d, 0.025)),
        "cri_high": float(np.quantile(d, 0.975)),
    }


# --- 7. Design: power, MDE, CUPED ---------------------------------------------------------------

def sample_size_two_proportions(p_a: float, delta: float, alpha: float = 0.05,
                                power: float = 0.8) -> int:
    """Sessions per arm for a two-sided z-test to detect p_b = p_a + delta."""
    p_b = p_a + delta
    p_bar = (p_a + p_b) / 2
    za, zb = stats.norm.ppf(1 - alpha / 2), stats.norm.ppf(power)
    n = (za * math.sqrt(2 * p_bar * (1 - p_bar)) + zb * math.sqrt(p_a * (1 - p_a) + p_b * (1 - p_b))) ** 2
    return math.ceil(n / delta ** 2)


def mde_two_proportions(p_a: float, n_per_arm: int, alpha: float = 0.05, power: float = 0.8) -> float:
    """Smallest absolute lift detectable with n per arm (normal approximation, variance at p_a)."""
    za, zb = stats.norm.ppf(1 - alpha / 2), stats.norm.ppf(power)
    return (za + zb) * math.sqrt(2 * p_a * (1 - p_a) / n_per_arm)


def power_two_proportions(p_a: float, delta: float, n_per_arm: int, alpha: float = 0.05) -> float:
    p_b = p_a + delta
    p_bar = (p_a + p_b) / 2
    za = stats.norm.ppf(1 - alpha / 2)
    se0 = math.sqrt(2 * p_bar * (1 - p_bar) / n_per_arm)
    se1 = math.sqrt((p_a * (1 - p_a) + p_b * (1 - p_b)) / n_per_arm)
    return float(stats.norm.sf((za * se0 - abs(delta)) / se1))


def cuped(y: np.ndarray, x: np.ndarray) -> tuple[np.ndarray, float, float]:
    """CUPED (Deng et al., 2013): y' = y - theta (x - mean x), theta = cov(x, y) / var(x), x measured
    before the experiment (so not affected by the arm). Same mean, smaller variance by the factor
    1 - corr(x, y)^2. Returns (y', theta, variance reduction)."""
    if x.var() == 0:
        return y.copy(), 0.0, 0.0
    theta = float(np.cov(x, y, ddof=1)[0, 1] / x.var(ddof=1))
    adjusted = y - theta * (x - x.mean())
    return adjusted, theta, float(1 - adjusted.var(ddof=1) / y.var(ddof=1))


def cluster_delta_diff(y: np.ndarray, is_b: np.ndarray, cluster: np.ndarray,
                       alpha: float = 0.05) -> tuple[float, float, float, float]:
    """mean(B) - mean(A) with a cluster-robust standard error (delta method, Liang-Zeger).
    Each arm's mean is a ratio of cluster sums R = S / N. Its linearization per cluster c is
    (S_c - R N_c) / N, and the difference d = R_B - R_A has
        Var(d) ~ K / (K - 1) * sum_c e_c^2,   e_c = (S_Bc - R_B N_Bc) / N_B - (S_Ac - R_A N_Ac) / N_A.
    This works whether a cluster holds rows of one arm (unit = install) or of both (unit = session).
    Returns (diff, se, z, p)."""
    _, inv = np.unique(cluster, return_inverse=True)
    k = inv.max() + 1
    b = is_b.astype(float)
    sb = np.bincount(inv, weights=y * b, minlength=k)
    nb = np.bincount(inv, weights=b, minlength=k)
    sa = np.bincount(inv, weights=y * (1 - b), minlength=k)
    na = np.bincount(inv, weights=1 - b, minlength=k)
    rb, ra = sb.sum() / nb.sum(), sa.sum() / na.sum()
    e = (sb - rb * nb) / nb.sum() - (sa - ra * na) / na.sum()
    se = math.sqrt(k / (k - 1) * float((e ** 2).sum()))
    d = rb - ra
    z = d / se if se > 0 else 0.0
    return d, se, z, float(2 * stats.norm.sf(abs(z)))
