"""Kinematic fitter for large-world missile overrides.

Fits ACE missile parameters (thrust, dragcoef, launchkick, ...) to published
performance anchors using the same straight-line integration as the contract
tests. Derived values must still be reviewed and documented per CONTRIBUTING.md.

Usage example:
    python tests/python/fit_missile.py --pin launchkick=76.2 --pin burntime=1.6 \
        --anchor speed_at:1.6:329 --anchor dist_at:20.5:3750 --fit thrust --fit dragcoef
"""

from __future__ import annotations

import argparse
import sys

from scipy.optimize import minimize


def simulate_series(values, dt=1 / 66):
    """Straight-line ACE missile integration; returns list of (t, dist, vel)."""
    time = 0.0
    distance = 0.0
    velocity = values.get("launchkick", 0.0)
    out = []

    boost_delay = values.get("boostdelay", 0.0)
    boost_time = values.get("boostertime", 0.0)
    motor_start = boost_delay + boost_time if boost_time > 0 else 0.0
    burn_start = motor_start + values.get("startdelay", 0.0)
    burn_end = burn_start + values.get("burntime", 0.0)
    flight_end = motor_start + values.get("fusetime", 0.0)
    if flight_end <= 0:
        flight_end = burn_end + 30.0

    while time < flight_end:
        acceleration = 0.0
        if boost_time > 0 and boost_delay <= time < boost_delay + boost_time:
            acceleration = values.get("boostacceleration", 0.0)
        elif burn_start <= time < burn_end:
            acceleration = values.get("thrust", 0.0)

        velocity += acceleration * dt
        distance += velocity * dt
        velocity -= values.get("dragcoef", 0.0) * velocity * velocity * dt
        time += dt
        out.append((time, distance, velocity))

    return out


def sample(series, t):
    for time, dist, vel in series:
        if time >= t:
            return dist, vel
    return series[-1][1], series[-1][2]


def evaluate(values, anchors):
    series = simulate_series(values)
    peak = max(v for _, _, v in series)
    errors = []
    for kind, args in anchors:
        if kind == "dist_at":
            t, target, weight = args
            got = sample(series, t)[0]
        elif kind == "speed_at":
            t, target, weight = args
            got = sample(series, t)[1]
        elif kind == "peak_speed":
            target, weight = args[0], args[1]
            got = peak
        else:
            raise ValueError(kind)
        errors.append(weight * ((got - target) / max(target, 1e-9)) ** 2)
    return sum(errors), series


def fit(pins, anchors, fit_keys, bounds):
    base = dict(pins)

    def pack(x):
        values = dict(base)
        for key, val in zip(fit_keys, x):
            values[key] = val
        return values

    def cost(x):
        values = pack(x)
        err, _ = evaluate(values, anchors)
        return err

    x0 = [base.get(k, (lo + hi) / 2) for k, (lo, hi) in zip(fit_keys, bounds)]
    result = minimize(cost, x0, method="Powell", bounds=bounds,
                      options={"maxiter": 4000, "xtol": 1e-5, "ftol": 1e-8})
    values = pack(result.x)
    err, series = evaluate(values, anchors)
    return values, err, series


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pin", action="append", default=[], help="key=value fixed parameter")
    parser.add_argument("--fit", action="append", default=[], help="parameter name to fit")
    parser.add_argument("--anchor", action="append", default=[],
                        help="kind:args e.g. dist_at:20.5:3750 or speed_at:1.6:329 or peak:450, optional :weight")
    parser.add_argument("--show", type=float, nargs="*", default=[], help="print dist/vel at these times")
    args = parser.parse_args()

    pins = {}
    for p in args.pin:
        k, v = p.split("=")
        pins[k] = float(v)

    anchors = []
    for a in args.anchor:
        parts = a.split(":")
        kind = parts[0]
        if kind == "peak_speed":
            target = float(parts[1]); weight = float(parts[2]) if len(parts) > 2 else 1.0
            anchors.append((kind, (target, weight)))
        else:
            t = float(parts[1]); target = float(parts[2]); weight = float(parts[3]) if len(parts) > 3 else 1.0
            anchors.append((kind, (t, target, weight)))

    default_bounds = {
        "thrust": (1.0, 400.0),
        "dragcoef": (1e-6, 0.01),
        "launchkick": (0.0, 200.0),
        "burntime": (0.1, 60.0),
        "fusetime": (1.0, 130.0),
        "startdelay": (0.0, 2.0),
    }
    fit_keys = args.fit or ["thrust", "dragcoef"]
    bounds = [default_bounds[k] for k in fit_keys]

    values, err, series = fit(pins, anchors, fit_keys, bounds)
    print("fit error:", round(err, 8))
    for k in fit_keys:
        print(f"  {k} = {values[k]:.6g}")
    for k, v in sorted(pins.items()):
        print(f"  {k} = {v:g} (pinned)")
    for t in args.show:
        d, v = sample(series, t)
        print(f"  t={t}: dist={d:.1f} m, vel={v:.1f} m/s")
    peak = max(v for _, _, v in series)
    print(f"  peak velocity {peak:.1f} m/s (Mach {peak/340.3:.2f})")


if __name__ == "__main__":
    main()
