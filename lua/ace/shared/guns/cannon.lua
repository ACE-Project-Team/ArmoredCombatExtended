-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 120mmC (12.0cm, 2100kg). Scaling is relative to these base values.
ACE.DefineGunClass("C", {
	type = "Gun",
	spread = 0.1,
	name = "Cannon",
	desc = ACE.Translation.GunClasses[4],
	muzzleflash = "C",
	rofmod = 1.5, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	maxrof = 19, -- maximum rounds per minute
	sound = "ace_weapons/multi_sound/100mm_multi.mp3",

	model        = "models/tankgun/tankgun_120mm.mdl",
	caliber      = { base = 12, min = 3.7, max = 20 }, -- cm
	length       = { base = 45, min = 15, max = 70 }, -- L/d; short end absorbs the retired shortcannon class
	mass         = 2100, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 110, propweight = 18 }, -- at base caliber
} )
