-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 120mmM (12.0cm, 440kg). Scaling is relative to these base values.
ACE.DefineGunClass("MO", {
	type = "Gun",
	spread = 0.5,
	name = "Mortar",
	desc = ACE.Translation.GunClasses[10],
	muzzleflash = "MO",
	rofmod = 2, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	maxrof = 35, -- maximum rounds per minute
	year = 1915,
	sound = "ace_weapons/multi_sound/40mm_multi.mp3",

	model        = "models/mortar/mortar_120mm.mdl",
	caliber      = { base = 12, min = 5, max = 38 }, -- cm
	mass         = 440, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 180, propweight = 0.9 }, -- at base caliber
} )
