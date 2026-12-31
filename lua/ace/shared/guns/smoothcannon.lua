-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 120mmSBC (12.0cm, 2286kg). Scaling is relative to these base values.
ACE.DefineGunClass("SBC", {
	type = "Gun",
	spread = 0.12,
	largeworld = {
		spread = 0.034, -- Fit to Nammo 120mm <0.30 NATO mil sigma-type dispersion; ACE cone radius is 2 sigma.
	},
	name = "Smooth-Bore Cannon",
	desc = ACE.Translation.GunClasses[15],
	muzzleflash = "C",
	rofmod = 1.7, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	maxrof = 20, -- maximum rounds per minute
	sound = "ace_weapons/multi_sound/120mm_multi.mp3",
	year = 1960,

	model        = "models/tankgun_new/tankgun_120mm.mdl",
	caliber      = { base = 12, min = 5, max = 20 }, -- cm
	length       = { base = 48, min = 30, max = 70 }, -- L/d
	mass         = 2286, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 115, propweight = 30 }, -- at base caliber
} )
