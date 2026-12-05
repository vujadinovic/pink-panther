"""Tests for abstats: `python3 -m unittest tools/ab/test_abstats.py` (or run the file)."""
from __future__ import annotations

import math
import sys
import unittest
from pathlib import Path

import numpy as np
from scipy import stats

sys.path.insert(0, str(Path(__file__).resolve().parent))
import abstats as ab  # noqa: E402


class HashParity(unittest.TestCase):
    def test_same_values_as_godot(self) -> None:
        # Printed by tests/ab/ab_test.gd (GDScript String.sha256_text + hex_to_int).
        self.assertEqual(ab.bucket("salt", "unit-1"), 8462)
        self.assertEqual(ab.bucket("menu_design_v1_a7c3", "0" * 32), 4974)

    def test_weights(self) -> None:
        w = {"b": 3.0, "a": 1.0}
        self.assertEqual(ab.variant_for_bucket(w, 2499), "a")
        self.assertEqual(ab.variant_for_bucket(w, 2500), "b")

    def test_uniform(self) -> None:
        rng = np.random.default_rng(3)
        buckets = np.array([ab.bucket("s", rng.bytes(16).hex()) for _ in range(50_000)])
        counts = np.bincount(buckets // 1000, minlength=10)
        self.assertGreater(stats.chisquare(counts).pvalue, 0.001)


class Tests(unittest.TestCase):
    def test_z_equals_chi2_without_correction(self) -> None:
        r = ab.two_proportions(30, 100, 45, 110)
        chi2 = stats.chi2_contingency([[30, 70], [45, 65]], correction=False)[0]
        self.assertAlmostEqual(r.z ** 2, chi2, places=8)

    def test_newcombe_reference(self) -> None:
        # Newcombe (1998), Statistics in Medicine 17, table II, example (a): 56/70 vs 48/80,
        # method 10: 0.0524 .. 0.3339 (for p1 - p2; ours is B - A, so B = 56/70).
        r = ab.two_proportions(48, 80, 56, 70)
        self.assertAlmostEqual(r.ci_newcombe[0], 0.0524, places=3)
        self.assertAlmostEqual(r.ci_newcombe[1], 0.3339, places=3)

    def test_wilson_reference(self) -> None:
        # Newcombe (1998), Stat. Med. 17, 857-872, 81/263: Wilson 0.2553 .. 0.3662.
        lo, hi = ab.wilson_ci(81, 263)
        self.assertAlmostEqual(lo, 0.2553, places=3)
        self.assertAlmostEqual(hi, 0.3662, places=3)

    def test_welch_matches_scipy(self) -> None:
        rng = np.random.default_rng(1)
        a, b = rng.normal(0, 1, 40), rng.normal(0.3, 2, 55)
        t, _, p = ab.welch_t(a, b)
        ref = stats.ttest_ind(b, a, equal_var=False)
        self.assertAlmostEqual(t, ref.statistic, places=10)
        self.assertAlmostEqual(p, ref.pvalue, places=10)

    def test_srm(self) -> None:
        chi2, p = ab.srm_test({"a": 500, "b": 500}, {"a": 1, "b": 1})
        self.assertEqual(chi2, 0.0)
        self.assertLess(ab.srm_test({"a": 450, "b": 550}, {"a": 1, "b": 1})[1], 0.01)

    def test_holm(self) -> None:
        self.assertEqual(ab.holm({"x": 0.01, "y": 0.04, "z": 0.03}),
                         {"x": 0.03, "z": 0.06, "y": 0.06})


class Design(unittest.TestCase):
    def test_sample_size_gives_power(self) -> None:
        n = ab.sample_size_two_proportions(0.5, 0.05)
        self.assertGreaterEqual(ab.power_two_proportions(0.5, 0.05, n), 0.8)
        self.assertLess(ab.power_two_proportions(0.5, 0.05, n - 20), 0.8)

    def test_cuped_keeps_mean_reduces_variance(self) -> None:
        rng = np.random.default_rng(2)
        x = rng.normal(0, 1, 5000)
        y = 2 * x + rng.normal(0, 1, 5000)
        adj, theta, red = ab.cuped(y, x)
        self.assertAlmostEqual(adj.mean(), y.mean(), places=10)
        self.assertAlmostEqual(theta, 2.0, delta=0.05)
        self.assertAlmostEqual(red, 0.8, delta=0.02)  # 1 - corr^2 = 1 - 4/5


class Clusters(unittest.TestCase):
    def test_singleton_clusters_equal_unpooled_se(self) -> None:
        rng = np.random.default_rng(4)
        y = rng.random(400) < 0.4
        is_b = rng.random(400) < 0.5
        d, se, _, _ = ab.cluster_delta_diff(y.astype(float), is_b, np.arange(400))
        pa, pb = y[~is_b].mean(), y[is_b].mean()
        se_unpooled = math.sqrt(pa * (1 - pa) / (~is_b).sum() + pb * (1 - pb) / is_b.sum())
        self.assertAlmostEqual(d, pb - pa, places=12)
        self.assertAlmostEqual(se, se_unpooled, delta=0.002)


class Pipeline(unittest.TestCase):
    def test_simulated_effect_is_found(self) -> None:
        import tempfile
        import simulate
        from analyze import analyse
        with tempfile.TemporaryDirectory() as tmp:
            simulate.simulate(Path(tmp), installs=300, lift=0.15, seed=11)
            out = analyse([Path(tmp)])
        self.assertEqual(out["mismatches"], 0)
        self.assertFalse(out["srm"])
        lo, hi = out["primary"]["ci_cluster"]
        self.assertLess(lo, 0.15)
        self.assertGreater(hi, 0.15 - 0.03)  # the clip at p = 1 makes the real lift a bit smaller
        self.assertTrue(out["decision"].startswith("SHIP"))


if __name__ == "__main__":
    unittest.main()
