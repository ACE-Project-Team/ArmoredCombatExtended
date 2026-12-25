"""Append naval kinematic regression tests (speed anchors need custom asserts)."""

PATH = "tests/python/test_large_world_battlespace.py"
KEYS = '"launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",'

# name, gunid, file, [(time, dist, disttol)], [(time, speed, speedtol)]
SPECS = [
    ("tomahawk", "BGM-109 Tomahawk", "missile_naval.lua",
     [(600.0, 145000, 7000.0)], [(300.0, 244, 15.0)]),
    ("harpoon", "AGM-84 Harpoon", "missile_naval.lua",
     [(430.0, 124000, 6200.0)], [(200.0, 290, 15.0)]),
    ("stormshadow", "Storm Shadow ASM", "missile_naval.lua",
     [(900.0, 244000, 12000.0)], [(450.0, 270, 20.0)]),
    ("kalibr", "3M-54 Kalibr", "missile_naval.lua",
     [(600.0, 140000, 7000.0)], [(300.0, 235, 15.0)]),
    ("blackshark", "Black Shark Torp", "missile_naval.lua",
     [(1945.0, 50000, 2500.0)], [(1000.0, 25.7, 2.0)]),
    ("g7a", "G7a Torp", "missile_naval.lua",
     [(388.0, 8000, 400.0)], [(200.0, 20.6, 2.0)]),
    ("mk13", "Mk13 Torp", "missile_naval.lua",
     [(333.0, 5760, 300.0)], [(170.0, 17.2, 2.0)]),
    ("mk54", "Mk54 Torp", "missile_naval.lua",
     [(440.0, 9100, 500.0)], [(220.0, 20.6, 2.0)]),
    ("ninem317me", "9M317ME SAM", "missile_naval.lua",
     [(50.0, 50000, 2500.0)], []),
    ("scaled_5v55", "Scaled 5V55 SAM", "missile_mininaval.lua",
     [(62.0, 75000, 3750.0)], []),
    ("scaled_tomahawk", "Scaled BGM-109 Tomahawk", "missile_mininaval.lua",
     [(600.0, 145000, 7000.0)], [(300.0, 244, 15.0)]),
]


def make(name, gunid, file, dists, speeds):
    times = sorted({t for t, _, _ in dists} | {t for t, _, _ in speeds})
    timesstr = ", ".join(str(t) for t in times)
    body = f'''
    def test_{name}_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "{file}").read_text(encoding="utf-8")
        values = missile_values(data, "{gunid}", (
            {KEYS}
        ))
        samples, final = simulate_missile(values, ({timesstr},))
'''
    for t, dist, tol in dists:
        body += f"\n        self.assertAlmostEqual({dist}, samples[{t}][0], delta={tol})"
    for t, speed, tol in speeds:
        body += f"\n        self.assertAlmostEqual({speed}, samples[{t}][1], delta={tol})"
    body += "\n"
    return body


def main():
    src = open(PATH, encoding="utf-8").read()
    tests = "".join(make(*spec) for spec in SPECS)
    marker = 'if __name__ == "__main__":'
    src = src.replace(marker, tests + "\n" + marker, 1)
    open(PATH, "w", encoding="utf-8", newline="\n").write(src)
    print(f"appended {len(SPECS)} tests")


if __name__ == "__main__":
    main()
