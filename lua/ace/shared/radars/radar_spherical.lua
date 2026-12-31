
ACE.DefineRadarClass("OMNI-AM", {
	name = "Spherical Anti-missile Radar",
	type = "Anti-missile",
	desc = ACE.Translation.Radar[5],
} )




ACE.DefineRadar("SmallOMNI-AM", {
	name		= "Small Spherical Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[6],
	model		= "models/radar/radar_sp_sml.mdl",
	class		= "OMNI-AM",
	weight		= 300,
	range		= 7874, -- range in inches.
	largeworld	= {
		range	= 157480, -- 4 km in source units; RADA aCHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 450 --In current system roughly amounts to ~300pts
} )


ACE.DefineRadar("MediumOMNI-AM", {
	name		= "Medium Spherical Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[7],
	model		= "models/radar/radar_sp_mid.mdl", -- medium one is for now scalled big one - will be changed
	class		= "OMNI-AM",
	weight		= 600,
	range		= 15748, -- range in inches.
	largeworld	= {
		range	= 551181, -- 14 km in source units; RADA ieMHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 600 --In current system roughly amounts to ~400pts
} )


ACE.DefineRadar("LargeOMNI-AM", {
	name		= "Large Spherical Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[8],
	model		= "models/radar/radar_sp_big.mdl",
	class		= "OMNI-AM",
	weight		= 1200,
	range		= 31496, -- range in inches.
	largeworld	= {
		range	= 944882, -- 24 km in source units; RADA exMHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 900 --In current system roughly amounts to ~600pts
} )
