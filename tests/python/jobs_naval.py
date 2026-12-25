CRUISE_TLAM = ["Fit to the published Tomahawk cruise profile: 880 km/h (~244 m/s) turbojet cruise speed (navy.mil fact file; globalsecurity.org).",
  "The turbojet sustains the entire flight, so the burn covers the whole fusetime. fusetime is a derived gameplay endurance",
  "covering ~145 km; the published 1600 km range is beyond any practical in-game engagement."]
CRUISE_HARPOON = ["Fit to the published Harpoon profile: Mach 0.85 high-subsonic cruise (CSIS Missile Threat; navy.mil fact file),",
  "covering the full published 124 km air-launched range. The turbojet sustains the entire flight, so burn covers the whole fusetime."]
CRUISE_SS = ["Fit to the export Storm Shadow envelope: 250 km class range at Mach 0.8-0.95 cruise (globalsecurity.org Storm Shadow specs).",
  "The TRI 60 turbojet sustains the entire flight, so burn covers the whole fusetime."]
CRUISE_KALIBR = ["Fit to the published 3M-54 cruise profile: Mach 0.6-0.8 subsonic cruise fitted at 235 m/s (CSIS Missile Threat SS-N-27).",
  "The turbojet sustains the entire flight, so burn covers the whole fusetime. fusetime is a derived gameplay endurance;",
  "the supersonic terminal dart stage is not representable in the ACE single-stage model."]

def cruise(keys):
    return keys

JOBS_NAVAL = [
("BGM-109 Tomahawk", CRUISE_TLAM,
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","39.9",None),("burntime","600","Turbojet sustains the entire flight."),
  ("fusetime","600",None),("dragcoef","0.000668",None)]),
("AGM-84 Harpoon", CRUISE_HARPOON,
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","61.3",None),("burntime","430","Turbojet sustains the entire flight."),
  ("fusetime","430",None),("dragcoef","0.000725",None)]),
("Storm Shadow ASM", CRUISE_SS,
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","14.3",None),("burntime","900","Turbojet sustains the entire flight."),
  ("fusetime","900",None),("dragcoef","0.000187",None)]),
("3M-54 Kalibr", CRUISE_KALIBR,
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","42.5",None),("burntime","600","Turbojet sustains the entire flight."),
  ("fusetime","600",None),("dragcoef","0.000764",None)]),
("Black Shark Torp",
 ["Fit to the published Black Shark envelope: 50+ knots fitted at 50 kt (25.7 m/s) with 50 km range",
  "(en.wikipedia.org/wiki/Black_Shark_torpedo; naval-technology.com). The electric motor runs continuously,",
  "so burn covers the whole fusetime and the fitted thrust/drag ratio holds the published speed."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","1",None),("burntime","1950","Motor runs continuously."),
  ("fusetime","1950",None),("dragcoef","0.00155",None)]),
("G7a Torp",
 ["Fit to the published G7a middle speed setting: 40 knots (20.6 m/s) with 8000 m range (uboat.net; NavWeaps WWII torpedo tables).",
  "The published settings are 44 kt/6 km, 40 kt/8 km and 30 kt/14 km; the wartime-standard 40 kt setting is fitted here.",
  "The motor runs continuously, so burn covers the whole fusetime."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","1.1",None),("burntime","390","Motor runs continuously."),
  ("fusetime","390",None),("dragcoef","0.002555",None)]),
("Mk13 Torp",
 ["Fit to the published Mark 13 Mod 1+ envelope: 33.5 knots (17.2 m/s) with 6300 yard (5760 m) range",
  "(National Museum of the USAF fact sheet). The motor runs continuously, so burn covers the whole fusetime."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","1",None),("burntime","335","Motor runs continuously."),
  ("fusetime","335",None),("dragcoef","0.003436",None)]),
("Mk54 Torp",
 ["Fit to the published Mark 54 estimates: 40+ knots fitted at 40 kt (20.6 m/s) with ~9.1 km range",
  "(weaponsystems.net; en.wikipedia.org/wiki/Mark_54_lightweight_torpedo). Exact performance is classified;",
  "these are the standard published estimates. The motor runs continuously, so burn covers the whole fusetime."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","1",None),("burntime","445","Motor runs continuously."),
  ("fusetime","445",None),("dragcoef","0.002444",None)]),
("9M317ME SAM",
 ["Fit to the published 9M317ME envelope: 50 km maximum missile range at Mach 4.5 / 1550 m/s (missilery.info Shtil-1).",
  "thrust, burntime and fusetime are derived; the low fitted drag stands in for the high-altitude profile ACE cannot represent.",
  "radarseekrange is derived to cover the engagement envelope."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","129.4",None),("burntime","15",None),
  ("fusetime","50",None),("dragcoef","0.000022",None),("radarseekrange","50000","Derived, not a cited statistic.")]),
]

# Scaled mininaval versions share the parent fits; identical kinematics, smaller airframes.
def scaled(jobs, skip=()):
    out = []
    for mid, comments, keys in jobs:
        scaled_id = "Scaled " + mid
        if mid in skip:
            continue
        out.append((scaled_id,
                    ["Same fitted values as the parent definition; the scaled airframe shares its kinematics."] + comments,
                    keys))
    return out

JOBS_MININAVAL = scaled(JOBS_NAVAL, skip=("Mk54 Torp",))

# The scaled 5V55 shares the SAM-file fit (see missile_sam.lua).
JOBS_MININAVAL.append((
 "Scaled 5V55 SAM",
 ["Same fitted values as the 5V55 SAM definition; the scaled airframe shares its kinematics.",
  "Fit to the published 5V55R envelope: 75 km maximum range (CSIS Missile Threat S-300) at 1860 m/s",
  "(globalsecurity.org S-300 missile list). thrust, burntime and fusetime are derived; motor data is not published."],
 [("boostacceleration","0",None),("boostertime","0",None),("thrust","168",None),("burntime","12",None),
  ("fusetime","62",None),("dragcoef","0.000012",None)]))
