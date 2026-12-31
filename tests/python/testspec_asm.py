F = "missile_asm.lua"
TESTS = [
    ("agm122", "AGM-122 ASM", F, [], [(25.0, 16500, 900.0)], ""),
    ("agm45", "AGM-45 ASM", F, [], [(85.0, 40000, 2000.0)], ""),
    ("agm88", "AGM-88 ASM", F, [], [(95.0, 80000, 4000.0)], ""),
    ("kh31", "KH-31 ASM", F,
     ["self.assertGreaterEqual(values[\"burntime\"], 50)"],
     [(110.0, 110000, 5500.0)], ""),
    ("agm65", "AGM-65 ASM", F,
     ["self.assertAlmostEqual(3.5, values[\"burntime\"], delta=0.01)"],
     [(65.0, 22000, 1600.0)], ""),
    ("as30", "AS-30 ASM", F,
     ["self.assertAlmostEqual(22, values[\"fusetime\"], delta=0.01)"],
     [(22.0, 11000, 550.0)], ""),
    ("kh23", "KH-23 ASM", F, [], [(18.0, 10000, 500.0)], ""),
    ("kh25", "KH-25 ASM", F, [], [(17.0, 10000, 500.0)], ""),
    ("kh29", "KH-29 ASM", F, [], [(22.0, 12000, 600.0)], ""),
]
