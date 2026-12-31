"""Append per-missile kinematic regression tests to the largeworld suite."""
import sys

PATH = "tests/python/test_large_world_battlespace.py"
KEYS = '"launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",'


def make(name, gunid, file, checks, samples_spec, extra_keys=""):
    keylist = KEYS + (f' "{extra_keys}",' if extra_keys else "")
    body = f'''
    def test_{name}_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "{file}").read_text(encoding="utf-8")
        values = missile_values(data, "{gunid}", (
            {keylist}
        ))
'''
    for chk in checks:
        body += f"\n        {chk}"
    times = ", ".join(str(t) for t, _, _ in samples_spec)
    body += f'''
        samples, final = simulate_missile(values, ({times},))
'''
    for t, dist, tol in samples_spec:
        body += f"\n        self.assertAlmostEqual({dist}, samples[{t}][0], delta={tol})"
    body += "\n"
    return body


def main():
    jobs_module = __import__(sys.argv[1])
    src = open(PATH, encoding="utf-8").read()
    tests = ""
    for spec in jobs_module.TESTS:
        tests += make(*spec)
    marker = 'if __name__ == "__main__":'
    if marker in src:
        src = src.replace(marker, tests + "\n" + marker, 1)
    else:
        src = src.rstrip() + "\n" + tests + "\n"
    open(PATH, "w", encoding="utf-8", newline="\n").write(src)
    print(f"appended {len(jobs_module.TESTS)} tests")


if __name__ == "__main__":
    main()
