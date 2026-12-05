#!/usr/bin/env python3
"""Synthetic playtest logs with a KNOWN effect, in exactly the format the game writes.

    python3 tools/ab/simulate.py out_folder --installs 150 --lift 0.08 --seed 1

Used to check the pipeline end to end (the analysis must find the effect we put in, and nothing in
an A/A test). Every number it produces is simulated, never real player data.

Model (per computer i, per session s):
    u_i ~ N(0, sigma_u^2)                               computer effect (a keen player converts more)
    arm  = hash(salt, session id)                       the game's own assignment (abstats.bucket)
    P(convert) = expit(logit(p0) + u_i) + lift * [arm = B]   (lift is on the probability scale)
    time to match ~ LogNormal(log(t0) + log(time_ratio) [B], 0.7)
    matches in the session = 1 + Poisson(1.5 exp(0.5 u_i)) if converted, else 0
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


def expit(v: float) -> float:
    return 1.0 / (1.0 + math.exp(-v))


def simulate(out: Path, installs: int = 150, lift: float = 0.08, time_ratio: float = 1.0,
             p0: float = 0.6, sigma_u: float = 1.0, sessions_mean: float = 2.0, seed: int = 1,
             unit: str = "session", experiment: str = "menu_design") -> int:
    rng = np.random.default_rng(seed)
    cfg = ab.EXPERIMENTS[experiment]
    out.mkdir(parents=True, exist_ok=True)
    total = 0
    t_epoch = 1_796_400_000.0
    for i in range(installs):
        install_id = rng.bytes(16).hex()
        u = rng.normal(0.0, sigma_u)
        lines = []
        ts = t_epoch + rng.uniform(0, 86_400)
        for _ in range(1 + rng.poisson(sessions_mean)):
            session_id = rng.bytes(16).hex()
            b = ab.bucket(cfg["salt"], session_id if unit == "session" else install_id)
            arm = ab.variant_for_bucket(cfg["weights"], b)
            is_b = arm != cfg["control"]
            arms = {experiment: arm}

            def event(kind: str, t: float, props: dict, with_arms: bool = True) -> None:
                lines.append(json.dumps({
                    "schema": 1, "ts": ts + t, "t": round(t, 3), "event": kind, "install_id": install_id,
                    "session_id": session_id, "arms": arms if with_arms else {}, "props": props}))

            event("session_start", 0.7, {"build": "release", "platform": "Linux", "sim": True}, False)
            event("assignment", 0.71, {"experiment": experiment, "version": cfg["version"], "unit": unit,
                                       "bucket": b, "forced": False})
            event("exposure", 1.0, {"experiment": experiment, "n": 1, "scene": "sim"})
            p = min(max(expit(math.log(p0 / (1 - p0)) + u) + (lift if is_b else 0.0), 0.0), 1.0)
            t = 1.0
            started = 0
            if rng.random() < p:
                t += rng.lognormal(math.log(25.0) + (math.log(time_ratio) if is_b else 0.0), 0.7)
                for k in range(1 + rng.poisson(1.5 * math.exp(0.5 * u))):
                    started += 1
                    event("match_started", t, {"mode": "local", "map": "standard", "index": started})
                    t += rng.uniform(60, 240)
                    event("match_ended", t, {"winner": "panther", "reason": "escaped", "index": started})
                    t += rng.uniform(3, 20)
            else:
                t += rng.lognormal(math.log(40.0), 0.8)
            if rng.random() > 0.01:  # 1% "crashes": no session_end
                event("session_end", t, {"reason": "window_closed", "duration": round(t, 2),
                                         "matches_started": started})
            ts += t + rng.uniform(600, 86_400)
        (out / f"ab_events_{install_id[:8]}.jsonl").write_text("\n".join(lines) + "\n")
        total += len(lines)
    return total


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", type=Path)
    parser.add_argument("--installs", type=int, default=150)
    parser.add_argument("--lift", type=float, default=0.08, help="absolute lift of B's conversion")
    parser.add_argument("--time-ratio", type=float, default=1.0, help="B's time to match / A's")
    parser.add_argument("--unit", choices=["session", "install"], default="session")
    parser.add_argument("--seed", type=int, default=1)
    args = parser.parse_args()
    n = simulate(args.out, args.installs, args.lift, args.time_ratio, seed=args.seed, unit=args.unit)
    print(f"wrote {n} simulated events to {args.out}")


if __name__ == "__main__":
    main()
