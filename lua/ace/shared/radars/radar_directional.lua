
ACE.DefineRadarClass("DIR-AM", {
	name = "Directional Anti-missile Radar",
	type = "Anti-missile",
	desc = ACE.Translation.Radar[1],
} )




ACE.DefineRadar("SmallDIR-AM", {
	name		= "Small Directional Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[2],
	model		= "models/radar/radar_sml.mdl",
	class		= "DIR-AM",
	weight		= 50,
	viewcone	= 45, -- half of the total cone.  'viewcone = 30' means 60 degs total viewcone.
	largeworld	= {
		range	= 157480, -- 4 km in source units; RADA aCHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 120
} )


ACE.DefineRadar("MediumDIR-AM", {
	name		= "Medium Directional Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[3],
	model		= "models/radar/radar_mid.mdl", -- medium one is for now scalled big one - will be changed
	class		= "DIR-AM",
	weight		= 200,
	viewcone	= 60, -- half of the total cone.  'viewcone = 30' means 60 degs total viewcone.
	largeworld	= {
		range	= 551181, -- 14 km in source units; RADA ieMHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 200
} )


ACE.DefineRadar("LargeDIR-AM", {
	name		= "Large Directional Anti-Missile Radar",
	ent			= "acf_missileradar",
	desc		= ACE.Translation.Radar[4],
	model		= "models/radar/radar_big.mdl",
	class		= "DIR-AM",
	weight		= 300,
	viewcone	= 90, -- half of the total cone.  'viewcone = 30' means 60 degs total viewcone.
	largeworld	= {
		range	= 944882, -- 24 km in source units; RADA exMHR maximum direct-attack rocket/missile detection range under favorable conditions.
	},
	acepoints = 280
} )
