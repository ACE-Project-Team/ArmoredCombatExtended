-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 155mmHW (15.5cm, 2100kg). Scaling is relative to these base values.
ACE.DefineGunClass("HW", {
	type = "Gun",
	spread = 0.15,
	name = "Howitzer",
	desc = ACE.Translation.GunClasses[8],
	muzzleflash = "C",
	rofmod = 1.5, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	maxrof = 20, -- maximum rounds per minute
	year = 1900,
	sound = "ace_weapons/multi_sound/howitzer_multi.mp3",

	model        = "models/howitzer/howitzer_155mm.mdl",
	caliber      = { base = 15.5, min = 7.5, max = 40.6 }, -- cm
	length       = { base = 30, min = 20, max = 40 }, -- L/d
	mass         = 2100, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 124, propweight = 13.5 }, -- at base caliber
} )
