-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 40mmSL (4.0cm, 1kg). Scaling is relative to these base values.
ACE.DefineGunClass("SL", {
	type		= "Gun",
	spread		= 0.2,
	name		= "Smoke Launcher",
	desc		= ACE.Translation.GunClasses[14],
	muzzleflash = "MO",
	rofmod		= 50, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	year		= 1941,
	sound		= "ace_weapons/multi_sound/smoke_multi.mp3",
	nolights	= true,

	model        = "models/launcher/40mmsl.mdl",
	caliber      = { base = 4, min = 2, max = 5 }, -- cm
	mass         = 1, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 17.5, propweight = 0.007 }, -- at base caliber
} )
