-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 14.5mmATR (1.4cm, 15kg). Scaling is relative to these base values.
ACE.DefineGunClass("ATR", {
	type = "Gun",
	spread = 0.01,
	name = "Anti-Tank Rifle",
	desc = ACE.Translation.GunClasses[1],
	muzzleflash = "MG",
	rofmod = 10, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	year = 1917,
	sound = "ace_weapons/multi_sound/7_62mm_multi.mp3",

	model        = "models/machinegun/machinegun_145mm.mdl",
	caliber      = { base = 1.45, min = 0.792, max = 2 }, -- cm
	mass         = 15, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 21, propweight = 3.8 }, -- at base caliber
} )
