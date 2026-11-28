-- Unified scalable gun class. A single definition covers the whole caliber
-- (and, where present, barrel-length) envelope — the spawn menu shows sliders
-- instead of the old fixed per-caliber list. Legacy ids like the retired
-- per-caliber defs resolve to this class through
-- lua/ace/shared/ace_legacy_gun_aliases.lua, and the scaling math lives in
-- lua/ace/shared/sh_ace_gunpack.lua. When adding a new gun class, copy this
-- pattern: pick pivot values from a real reference gun.
-- Pivot spec: 40mmGL (4.0cm, 55kg). Scaling is relative to these base values.
ACE.DefineGunClass("GL", {
	type = "Gun",
	spread = 0.4,
	name = "Grenade Launcher",
	desc = ACE.Translation.GunClasses[6],
	muzzleflash = "MO",
	rofmod = 1, -- flat reload-time multiplier at any caliber; >1 slower, <1 faster
	year = 1970,
	sound = "ace_weapons/multi_sound/12_7mm_multi.mp3",
	nolights	= true, -- no muzzle-flash light entity: grenade launchers flash small and the dynamic light spam is not worth it
	noloader = true,
	magsize = 48, -- rounds at base caliber; scales inverse-sqrt with caliber
	magreload = 7.5, -- seconds at base caliber; scales with caliber^0.7

	model        = "models/launcher/40mmgl.mdl",
	caliber      = { base = 4, min = 3.01, max = 5 }, -- cm
	mass         = 55, -- kg at base caliber + base length
	tubefrac     = 0.44, -- fraction of total mass in the barrel tube; tube mass scales with bore area x length, the rest with volume (Rh-120 L/44->L/55 calibrated)
	massoverhead = 0.08, -- fraction of mass that never scales (mechanism floor, calibrated vs real KwK 36/39/40 weights)
	round        = { maxlength = 7.5, propweight = 0.01 }, -- at base caliber
} )
