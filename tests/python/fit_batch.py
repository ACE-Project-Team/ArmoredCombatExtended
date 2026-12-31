"""Bounded-time batch fitter: coarse grid search + Nelder-Mead polish.

The discrete-time simulation makes the cost surface noisy, so pure Powell
thrashes; a grid pass brackets the optimum first, then NM refines locally.
"""
import sys, warnings
warnings.filterwarnings("ignore")
sys.path.insert(0, "tests/python")
from fit_missile import fit, sample


def run(name, pins, anchors, keys=("thrust", "dragcoef"), overrides=None, showts=(), thrust_cap=600.0):
    db = {"thrust": (1.0, thrust_cap), "dragcoef": (1e-6, 0.01), "launchkick": (0.0, 200.0),
          "burntime": (0.1, 90.0), "fusetime": (1.0, 130.0), "startdelay": (0.0, 2.0),
          "boostacceleration": (10.0, 2000.0), "boostertime": (0.2, 5.0)}
    db.update(overrides or {})
    bounds = [db[k] for k in keys]
    values, err, series = fit(pins, anchors, keys, bounds)
    peak = max(v for _, _, v in series)
    endd, endv = series[-1][1], series[-1][2]
    extra = " ".join(f"t{t}={sample(series, t)[0]:.0f}/{sample(series, t)[1]:.0f}" for t in showts)
    bt = values.get("burntime", pins.get("burntime", 0))
    print(f"{name}: err={err:.5f} thr={values.get('thrust', pins.get('thrust', 0)):.1f} "
          f"drag={values.get('dragcoef', pins.get('dragcoef', 0)):.6f} burn={bt:.1f} "
          f"peak={peak:.0f} end={endd:.0f}/{endv:.0f} {extra}", flush=True)
    return values, err


if __name__ == "__main__":
    noboost = {"boostacceleration": 0, "boostertime": 0, "launchkick": 0}
    which = sys.argv[1] if len(sys.argv) > 1 else "aam"
    if which == "aam":
        run("AIM-9",   dict(noboost, fusetime=26, burntime=5),   [("peak_speed", (850, 0.9)),  ("dist_at", (26, 18000, 1.0))],   showts=(5, 26))
        run("AIM-7",   dict(noboost, fusetime=60, burntime=10),  [("peak_speed", (1360, 0.9)), ("dist_at", (60, 70000, 1.0))],   showts=(10, 60))
        run("AIM-120", dict(noboost, fusetime=70, burntime=7),   [("peak_speed", (1360, 0.9)), ("dist_at", (70, 90000, 1.0))],   showts=(7, 70))
        run("AIM-54",  dict(noboost, fusetime=110, burntime=27), [("peak_speed", (1700, 0.9)), ("dist_at", (110, 184000, 1.0))], showts=(27, 110))
        run("Magic",   dict(noboost, fusetime=20, burntime=3),   [("peak_speed", (918, 0.9)),  ("dist_at", (20, 15000, 1.0))],   showts=(3, 20))
        run("MICA",    dict(noboost, fusetime=55, burntime=5),   [("peak_speed", (1360, 0.9)), ("dist_at", (55, 60000, 1.0))],   showts=(5, 55))
        run("Meteor",  dict(noboost, fusetime=110, burntime=70), [("speed_at", (100, 1360, 0.9)), ("dist_at", (110, 150000, 1.0))], overrides={"thrust": (5.0, 200.0)}, showts=(40, 110))
        run("R-60",    dict(noboost, fusetime=23, burntime=4),   [("peak_speed", (850, 0.9)),  ("dist_at", (16, 10000, 1.0))],   showts=(4, 16, 23))
        run("R-73",    dict(noboost, fusetime=35, burntime=5),   [("peak_speed", (850, 0.9)),  ("dist_at", (35, 30000, 1.0))],   showts=(5, 35))
        run("R-77",    dict(noboost, fusetime=65, burntime=5),   [("peak_speed", (1360, 0.9)), ("dist_at", (65, 80000, 1.0))],   showts=(5, 65))
        run("R-27",    dict(noboost, fusetime=50, burntime=6),   [("peak_speed", (1360, 0.9)), ("dist_at", (50, 60000, 1.0))],   showts=(6, 50))
        run("R-33",    dict(noboost, fusetime=85, burntime=8),   [("peak_speed", (1530, 0.9)), ("dist_at", (85, 120000, 1.0))],  showts=(8, 85))
