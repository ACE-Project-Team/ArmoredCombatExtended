--[[------------------------
	1.- This is the file that displays the main menu, such as guns, ammo, mobility and subfolders.

	2.- Almost everything here has been documented, you should find the responsible function easily.

	3.- If you are going to do changes, please not to be a shitnuckle and write a note alongside the code that you´ve changed/edited. This should avoid issues with future developers.

]]--------------------------

local Classes = ACE.Classes
local ACFEnts = ACE.Weapons

local radarClasses    = Classes.Radar
local radars          = ACFEnts.Radars

local MainMenuIcon = "icon16/world.png"
local ItemIcon = "icon16/brick.png"
local ItemIcon2 = "icon16/newspaper.png"

local function AmmoBuildList( ParentNode, NodeName, AmmoTable )

	local AmmoNode = ParentNode:AddNode( NodeName, ItemIcon )

	table.sort(AmmoTable, function(a,b) return a.id < b.id end )

	for _,AmmoTable in pairs(AmmoTable) do

		local EndNode = AmmoNode:AddNode( AmmoTable.name or "No Name" )
		EndNode.mytable = AmmoTable

		function EndNode:DoClick()
			RunConsoleCommand( "acemenu_type", self.mytable.type )
			acemenupanel:UpdateDisplay( self.mytable )
		end

		EndNode.Icon:SetImage( ItemIcon2 )

	end
end

function PANEL:Init( )

	acemenupanel = self.Panel

	-- -- height
	self:SetTall( ScrH() - 150 )

	-- --Weapon Select
	local TreePanel = vgui.Create( "DTree", self )

--[[=========================
	Table distribution
]]--=========================

	self.GunClasses		= {}
	self.MisClasses		= {}
	self.ModClasses		= {}

	local FinalContainer = {}

	for ID,Table in pairs(Classes) do

		self.GunClasses[ID] = {}
		self.MisClasses[ID] = {}
		self.ModClasses[ID] = {}

		for ClassID,Class in pairs(Table) do

			Class.id = ClassID

			--Table content for Guns folder
			if Class.type == "Gun" then

				--print("Gun detected!")
				table.insert(self.GunClasses[ID], Class)

			--Table content for Missiles folder
			elseif Class.type == "missile" then

				--print("Missile detected!")
				table.insert(self.MisClasses[ID], Class)

			else

				--print("Modded Gun detected!")
				table.insert(self.ModClasses[ID], Class)

			end

		end

		table.sort(self.GunClasses[ID], function(a,b) return a.id < b.id end )
		table.sort(self.MisClasses[ID], function(a,b) return a.id < b.id end )
		table.sort(self.ModClasses[ID], function(a,b) return a.id < b.id end )

	end

	for ID,Table in pairs(ACFEnts) do

		FinalContainer[ID] = {}

		for _,Data in pairs(Table) do
			table.insert( FinalContainer[ID], Data )
		end

		if ID == "Guns" then
			table.sort(FinalContainer[ID], function(a,b) if a.gunclass == b.gunclass then return a.caliber < b.caliber else return a.gunclass < b.gunclass end end)
		else
			table.sort(FinalContainer[ID], function(a,b) return a.id < b.id end )
		end

	end


	------------------- ACE information folder -------------------


	HomeNode = TreePanel:AddNode( "ACE Main Menu" , MainMenuIcon ) --Main Menu folder
	HomeNode:SetExpanded(true)
	HomeNode.mytable = {}
	HomeNode.mytable.guicreate = (function( _, Table ) ACE.HomeGUICreate( Table ) end or nil)
	HomeNode.mytable.guiupdate = (function( _, Table ) ACE.HomeGUIUpdate( Table ) end or nil)

	function HomeNode:DoClick()
		acemenupanel:UpdateDisplay(self.mytable)
	end

	------------------- Guns folder -------------------

	local Guns = HomeNode:AddNode( "Guns" , "icon16/attach.png" ) --Guns folder

	for _,Class in pairs(self.GunClasses["GunClass"]) do

		if Class.id ~= "BAL" then

		local NodeName = Class.id == "AL" and "Autoloader" or ( Class.name or "No Name" )
		local SubNode = Guns:AddNode( NodeName , ItemIcon )

		-- Fully-scalable classes collapse into family entries (ACF-3 style): one
		-- unified caliber/length UI per weapon line, each caliber resolving to
		-- the nearest concrete def at spawn time. Classes made of distinct lines
		-- (drum vs breech autoloaders, marked by `family` on the defs) get one
		-- child node per line instead of a single merged entry.
		local familyLines = ACE.GunScale and ACE.GunScale.Families( Class.id )
		local famCover = 0
		if familyLines then for _, f in ipairs( familyLines ) do famCover = famCover + #f.defs end end
		local total = 0
		for _, Ent in pairs(FinalContainer["Guns"]) do
			if Ent.gunclass == Class.id then total = total + 1 end
		end

		if famCover > 0 and famCover == total then
			local function SetupFamilyNode( node, fam, displayName )
				node.mytable = {
					id       = fam.defs[1].id,
					ent      = fam.defs[1].ent,
					type     = "Guns",
					name     = displayName,
					model    = fam.defs[1].model,
					class    = Class.id,
					gunclass = Class.id,
					family   = fam,
					guicreate = function( _, Table ) ACE.GunFamilyGUICreate( Table ) end,
					guiupdate = function() return end,
				}

				function node:DoClick()
					RunConsoleCommand( "acemenu_type", self.mytable.type )
					acemenupanel:UpdateDisplay( self.mytable )
				end
			end

			if #familyLines == 1 then
				SetupFamilyNode( SubNode, familyLines[1], Class.id == "AL" and "Autoloader" or ( Class.name or Class.id ) )
			else
				for _, fam in ipairs( familyLines ) do
					local FamNode = SubNode:AddNode( fam.name )
					SetupFamilyNode( FamNode, fam, fam.name )
					FamNode.Icon:SetImage( "icon16/newspaper.png" )
				end
			end
		else
			for _, Ent in pairs(FinalContainer["Guns"]) do
				if Ent.gunclass == Class.id then

					local EndNode = SubNode:AddNode( Ent.name or "No Name")
					EndNode.mytable = Ent

					function EndNode:DoClick()
						RunConsoleCommand( "acemenu_type", self.mytable.type )
						acemenupanel:UpdateDisplay( self.mytable )
					end

					EndNode.Icon:SetImage( "icon16/newspaper.png" )
				end
			end
		end
		end

	end

	------------------- Missiles folder -------------------

	local Missiles = HomeNode:AddNode( "Missiles" , "icon16/wand.png" ) --Missiles folder

	for _,Class in pairs(self.MisClasses["GunClass"]) do

		local SubNode = Missiles:AddNode( Class.name or "No Name" , ItemIcon )

		for _, Ent in pairs(FinalContainer["Guns"]) do
			if Ent.gunclass == Class.id then

				local EndNode = SubNode:AddNode( Ent.name or "No Name")
				EndNode.mytable = Ent

				function EndNode:DoClick()
				RunConsoleCommand( "acemenu_type", self.mytable.type )
				acemenupanel:UpdateDisplay( self.mytable )
				end
				EndNode.Icon:SetImage( "icon16/newspaper.png" )
			end
		end
	end


	------------------- Ammo folder -------------------

	local Ammo = HomeNode:AddNode( "Ammo" , "icon16/box.png" ) --Ammo folder

	AmmoBuildList( Ammo, "Armor Piercing Rounds", list.Get("APRoundTypes") ) -- AP Content
	AmmoBuildList( Ammo, "High Explosive Rounds", list.Get("HERoundTypes") )	-- HE/HEAT Content
	AmmoBuildList( Ammo, "Special Purpose Rounds", list.Get("SPECSRoundTypes") ) -- Special Content

	-- Explosives live under Ammo. One entry ("Explosives") that opens the scalable
	-- charge config directly - shape/size are chosen inside the menu, no extra leaf.
	for _, Data in pairs(FinalContainer["Explosives"] or {}) do
		local ExploNode = Ammo:AddNode("Explosives", "icon16/bomb.png")
		ExploNode.mytable = Data
		function ExploNode:DoClick()
			RunConsoleCommand("acemenu_type", self.mytable.type)
			acemenupanel:UpdateDisplay(self.mytable)
		end
		break
	end

	do
		--[[==================================================
							Mobility folder
		]]--==================================================

		local Mobility    = HomeNode:AddNode( "Mobility" , "icon16/car.png" )	--Mobility folder
		local Engines     = Mobility:AddNode( "Engines" , ItemIcon )
		local Gearboxes   = Mobility:AddNode( "Gearboxes" , ItemIcon  )
		local FuelTanks   = Mobility:AddNode( "Fuel Tanks" , ItemIcon  )

		local EngineCatNodes    = {} --Stores all Engine Cats Nodes (V12, V8, I4, etc)
		local GearboxCatNodes   = {} --Stores all Gearbox Cats Nodes (CVT, Transfer, etc)

		-------------------- Engine folder --------------------

		--TODO: Do a menu like fueltanks to engines & gearboxes? Would be cleaner.

		--Creates the engine category
		for _, EngineData in pairs(FinalContainer["Engines"]) do

			local category = EngineData.category or "Missing Cat?"

			if not EngineCatNodes[category] then

				local Node = Engines:AddNode(category , ItemIcon)

				EngineCatNodes[category] = Node

			end
		end

		--Populates engine categories
		for _, EngineData in pairs(FinalContainer["Engines"]) do

			local name = EngineData.name or "Missing Name"
			local category = EngineData.category or ""

			if EngineCatNodes[category] then
				local Item = EngineCatNodes[category]:AddNode( name, ItemIcon )

				function Item:DoClick()
				RunConsoleCommand( "acemenu_type", EngineData.type )
				acemenupanel:UpdateDisplay( EngineData )
				end
			end
		end

		-------------------- Gearbox folder --------------------

		--Creates the gearbox category
		for _, GearboxData in pairs(FinalContainer["Gearboxes"]) do

			local category = GearboxData.category

			if not GearboxCatNodes[category] then

				local Node = Gearboxes:AddNode(category or "Missing?" , ItemIcon)

				GearboxCatNodes[category] = Node

			end
		end

		--Populates gearbox categories
		for _, GearboxData in pairs(FinalContainer["Gearboxes"]) do

			local name = GearboxData.name or "Missing Name"
			local category = GearboxData.category or ""

			if GearboxCatNodes[category] then
				local Item = GearboxCatNodes[category]:AddNode( name, ItemIcon )

				function Item:DoClick()
				RunConsoleCommand( "acemenu_type", GearboxData.type )
				acemenupanel:UpdateDisplay( GearboxData )
				end
			end
		end

		-------------------- FuelTank folder --------------------

		--Creates the only button to access to fueltank config menu.
		for _, FuelTankData in pairs(FinalContainer["FuelTanks"]) do

			function FuelTanks:DoClick()
				RunConsoleCommand( "acemenu_type", FuelTankData.type )
				acemenupanel:UpdateDisplay( FuelTankData )
			end

			break
		end
	end
	do
		--[[==================================================
							Sensor folder
		]]--==================================================

		local sensors	= HomeNode:AddNode("Sensors" , "icon16/transmit.png") --Sensor folder name

		local antimissile = sensors:AddNode("Anti-Missile Radar" , ItemIcon  )
		local tracking	= sensors:AddNode("Tracking Radar", ItemIcon)
		local search	= sensors:AddNode("Search Radar", ItemIcon)
		local sonar		= sensors:AddNode("Sonar Array", ItemIcon)
		local irst		= sensors:AddNode("IRST", ItemIcon)

		local nods = {}

		if radarClasses then
			for k, v in pairs(radarClasses) do  --calls subfolders
				if v.type == "Anti-missile" then
					nods[k] = antimissile:AddNode( v.name or "No Name" , ItemIcon	)
				elseif v.type == "Tracking-Radar" then
					nods[k] = tracking
				elseif v.type == "Search-Radar" then
					nods[k] = search
				elseif v.type == "Sonar" then
					nods[k] = sonar
				elseif v.type == "IRST" then
					nods[k] = irst
				end
			end

			--calls subfolders content
			for _, Ent in pairs(radars) do

				local curNode = nods[Ent.class]

				if curNode then

					local EndNode = curNode:AddNode( Ent.name or "No Name" )
					EndNode.mytable = Ent

					function EndNode:DoClick()
						RunConsoleCommand( "acemenu_type", self.mytable.type )
						acemenupanel:UpdateDisplay( self.mytable )
					end
					EndNode.Icon:SetImage( "icon16/newspaper.png" )
				end
			end --end radar folder
		end

	end
	do
	--[[==================================================
						Tools folder
	]]--==================================================

	local toolsNode	= HomeNode:AddNode("Tools" , "icon16/plugin.png") --Tools folder name

		for _, ToolData in pairs(FinalContainer["Tools"]) do
			local ItemNode = toolsNode:AddNode( ToolData.name or "No Name" , ItemIcon2 )
			function ItemNode:DoClick()
				RunConsoleCommand( "acemenu_type", ToolData.type )
				acemenupanel:UpdateDisplay( ToolData )
			end
		end

	end
	do
	--[[==================================================
						Crew folder
	]]--==================================================

		local CrewNode = HomeNode:AddNode("Crew", "icon16/user.png")

		CrewNode.mytable = {
			-- IMPORTANT: default to a valid crewseat so left-click spawns something even if user doesn't touch UI
			type = "Crewseats",
			id = "Crewseat_Driver",
			guicreate = function(_, Table) ACE.CrewMenuGUICreate(Table) end,
			guiupdate = function() return end
		}

		function CrewNode:DoClick()
			acemenupanel:UpdateDisplay(self.mytable)
		end
	end
	do
	--[[==================================================
						Extras folder
	]]--==================================================

		local extrasNode = HomeNode:AddNode("Extras", "icon16/bricks.png")

		for _, ExtrasData in pairs(FinalContainer["Extras"] or {}) do
			local ItemNode = extrasNode:AddNode(ExtrasData.name or "No Name", ItemIcon2)
			ItemNode.mytable = ExtrasData

			function ItemNode:DoClick()
				RunConsoleCommand("acemenu_type", self.mytable.type)
				acemenupanel:UpdateDisplay(self.mytable)
			end
		end
	end
	do

	--[[==================================================
						Settings folder
	]]--==================================================

	local OptionsNode = TreePanel:AddNode( "Settings" ) --Options folder

	local CLNod	= OptionsNode:AddNode("Client" , "icon16/user.png") --Client folder
	local SVNod	= OptionsNode:AddNode("Server", "icon16/cog.png")  --Server folder

	CLNod.mytable  = {}
	SVNod.mytable  = {}

	CLNod.mytable.guicreate = (function( _, Table ) ACE.CLGUICreate( Table ) end or nil)
	SVNod.mytable.guicreate = (function( _, Table ) ACE.SVGUICreate( Table ) end or nil)

	function CLNod:DoClick()
		acemenupanel:UpdateDisplay(self.mytable)
	end
	function SVNod:DoClick()
		acemenupanel:UpdateDisplay(self.mytable)
	end
	OptionsNode.Icon:SetImage( "icon16/wrench_orange.png" )

	end

	do

	--[[==================================================
					About folder
	]]--==================================================

	local Contact =  TreePanel:AddNode( "About" , "icon16/information.png" ) --Options folder
	Contact.mytable = {}

	Contact.mytable.guicreate = (function( _, Table ) ACE.ContactGUICreate( Table ) end or nil)

	function Contact:DoClick()
		acemenupanel:UpdateDisplay(self.mytable)
	end

	end

	self.WeaponSelect = TreePanel

end

function PANEL:UpdateRoundCostPreview()

	local DisplayTable = self.ActiveDisplayTable
	if not istable(DisplayTable) or DisplayTable.type ~= "Ammo" or DisplayTable.Type == "Refill" then return end
	if not ACE.GetRoundFromCVars or not ACE.Points.RoundFromBullet or not ACE.Points.BaseRoundCost then return end
	if not IsValid(self.CustomDisplay) then return end

	local RoundType = ACE.RoundTypes[DisplayTable.Type or ""]
	if not RoundType or not isfunction(RoundType.convert) then return end

	local RawData = ACE.GetRoundFromCVars()
	local Success, BulletData = pcall(RoundType.convert, self, RawData)
	if not Success or not istable(BulletData) then return end
	BulletData.Id = RawData.Id
	BulletData.Type = DisplayTable.Type or RawData.Type
	BulletData.Data7 = RawData.Data7

	local Round = ACE.Points.RoundFromBullet(BulletData)
	if not Round then return end

	local Cost = string.Comma(math.Round(ACE.Points.BaseRoundCost(Round)))
	self:CPanelText("ACEBaseRoundCost", "Base Round Cost: " .. Cost .. "\nCrate Inventory Points: 0", "DermaDefaultBold")
	self.CustomDisplay:PerformLayout()

end

function PANEL:QueueRoundCostPreview()

	local DisplayTable = self.ActiveDisplayTable
	self.RoundCostPreviewToken = (self.RoundCostPreviewToken or 0) + 1
	local Token = self.RoundCostPreviewToken
	timer.Simple(0, function()
		if not IsValid(self) or self.ActiveDisplayTable ~= DisplayTable or self.RoundCostPreviewToken ~= Token then return end
		self:UpdateRoundCostPreview()
	end)

end

function PANEL:UpdateDisplay( Table )

	RunConsoleCommand( "acemenu_id", Table.id or 0 )

	--If a previous display exists, erase it
	if ( acemenupanel.CustomDisplay ) then
	acemenupanel.CustomDisplay:Clear(true)
	acemenupanel.CustomDisplay = nil
	acemenupanel.CData = nil
	end
	--Create the space to display the custom data
	acemenupanel.CustomDisplay = vgui.Create( "DPanelList", acemenupanel )
	acemenupanel.CustomDisplay:SetSpacing( 10 )
	acemenupanel.CustomDisplay:EnableHorizontal( false )
	acemenupanel.CustomDisplay:EnableVerticalScrollbar( false )
	acemenupanel.CustomDisplay:SetSize( acemenupanel:GetWide(), acemenupanel:GetTall() )

	if not acemenupanel["CData"] then
	--Create a table for the display to store data
	acemenupanel["CData"] = {}
	end

	acemenupanel.ActiveDisplayTable = Table
	acemenupanel.CreateAttribs = Table.guicreate

	local UpdateAttribs = Table.guiupdate
	if Table.type == "Ammo" and isfunction(UpdateAttribs) then
		acemenupanel.UpdateAttribs = function(Panel, ...)
			local Result = UpdateAttribs(Panel, ...)
			Panel:QueueRoundCostPreview()
			return Result
		end
	else
		acemenupanel.UpdateAttribs = UpdateAttribs
	end

	acemenupanel:CreateAttribs( Table )
	acemenupanel:QueueRoundCostPreview()

	acemenupanel:PerformLayout()

end

function PANEL:PerformLayout()

	--Starting positions
	local vspacing = 10
	local ypos = 0

	--Selection Tree panel
	acemenupanel.WeaponSelect:SetPos( 0, ypos )
	acemenupanel.WeaponSelect:SetSize( acemenupanel:GetWide(), ScrH() * 0.4 )
	ypos = acemenupanel.WeaponSelect.Y + acemenupanel.WeaponSelect:GetTall() + vspacing

	if acemenupanel.CustomDisplay then
	--Custom panel
	acemenupanel.CustomDisplay:SetPos( 0, ypos )
	acemenupanel.CustomDisplay:SetSize( acemenupanel:GetWide(), acemenupanel:GetTall() - acemenupanel.WeaponSelect:GetTall() - 10 )
	ypos = acemenupanel.CustomDisplay.Y + acemenupanel.CustomDisplay:GetTall() + vspacing
	end

end

--[[=========================
	ACE information folder content
]]--=========================
function ACE.HomeGUICreate()

	if not acemenupanel.CustomDisplay then return end

	local versionstring

	if ACE.CurrentVersion and ACE.CurrentVersion > 0 then
	if ACE.Version >= ACE.CurrentVersion then
		versionstring = "Up To Date"
		color = Color(0,225,0,255)
	else
		versionstring = "Out Of Date"
		color = Color(225,0,0,255)

	end
	else
	versionstring = "No internet Connection available!"
	color = Color(225,0,0,255)
	end

	local versiontext = "GitHub Version: " .. ACE.CurrentVersion .. "\nCurrent Version: " .. ACE.Version

	acemenupanel["CData"]["VersionInit"] = vgui.Create( "DLabel" )
	acemenupanel["CData"]["VersionInit"]:SetText(versiontext)
	acemenupanel["CData"]["VersionInit"]:SetDark( true )
	acemenupanel["CData"]["VersionInit"]:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"]["VersionInit"] )


	acemenupanel["CData"]["VersionText"] = vgui.Create( "DLabel" )

	acemenupanel["CData"]["VersionText"]:SetFont("Trebuchet18")
	acemenupanel["CData"]["VersionText"]:SetText("ACE Is " .. versionstring .. "!\n\n")
	acemenupanel["CData"]["VersionText"]:SetDark( true )
	acemenupanel["CData"]["VersionText"]:SizeToContents()

	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"]["VersionText"] )
	-- end version

	acemenupanel:CPanelText("Header", "Changelog")  --changelog screen

--[[=========================
	Changelog table maker
]]--=========================

	if acemenupanel.Changelog then
	acemenupanel["CData"]["Changelist"] = vgui.Create( "DTree" )

	for i = 0, table.maxn(acemenupanel.Changelog) - 100 do

		local k = table.maxn(acemenupanel.Changelog) - i

		local Node = acemenupanel["CData"]["Changelist"]:AddNode( "Rev " .. k )
			Node.mytable = {}
			Node.mytable["rev"] = k
				function Node:DoClick()

				acemenupanel:UpdateAttribs( Node.mytable )

			end
		Node.Icon:SetImage( "icon16/newspaper.png" )

	end

	acemenupanel.CData.Changelist:SetSize( acemenupanel.CustomDisplay:GetWide(), 60 )

	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"]["Changelist"] )

	acemenupanel.CustomDisplay:PerformLayout()

	acemenupanel:UpdateAttribs( {rev = table.maxn(acemenupanel.Changelog)} )
	end

end

--[[=========================
	ACE information folder content updater
]]--=========================
function ACE.HomeGUIUpdate( Table )

	acemenupanel:CPanelText("Changelog", acemenupanel.Changelog[Table["rev"]])
	acemenupanel.CustomDisplay:PerformLayout()

	local color
	local versionstring

	if ACE.CurrentVersion > 0 then
		if ACE.Version >= ACE.CurrentVersion then
			versionstring = "Up To Date"
			color = Color(0,225,0,255)
		else
			versionstring = "Out Of Date"
			color = Color(225,0,0,255)
		end
	else
		versionstring = "No internet Connection available!"
		color = Color(225,0,0,255)
	end

	local txt

	if ACE.CurrentVersion > 0 then
		txt = "ACE Is " .. versionstring .. "!\n\n"
	else
		txt = versionstring
	end

	acemenupanel["CData"]["VersionText"]:SetText(txt)
	acemenupanel["CData"]["VersionText"]:SetDark( true )
	acemenupanel["CData"]["VersionText"]:SetColor(color)
	acemenupanel["CData"]["VersionText"]:SizeToContents()

end

--[[=========================
	Changelog.txt
]]--=========================

function ACE.ChangelogHTTPCallBack(contents)
	local Temp = string.Explode( "*", contents )

	acemenupanel.Changelog = {}  --changelog table
	for _,String in pairs(Temp) do
		acemenupanel.Changelog[tonumber(string.sub(String,2,4))] = string.Trim(string.sub(String, 5))
	end

	table.SortByKey(acemenupanel.Changelog,true)

	local Table = {}
	Table.guicreate = (function( _, Table ) ACE.HomeGUICreate( Table ) end or nil)
	Table.guiupdate = (function( _, Table ) ACE.HomeGUIUpdate( Table ) end or nil)
	acemenupanel:UpdateDisplay( Table )

end

http.Fetch("http://raw.github.com/ACE-Project-Team/ArmoredCombatExtended/master/changelog.txt", ACE.ChangelogHTTPCallBack, function() end)

--[[=========================
	Clientside folder content
]]--=========================
function ACE.CLGUICreate()

	local Client = acemenupanel["CData"]["Options"]

	Client = vgui.Create( "DLabel" )
	Client:SetPos( 0, 0 )
	Client:SetColor( Color(10,10,10) )
	Client:SetText("ACE - Client Side Control Panel")
	Client:SetFont("DermaDefaultBold")
	Client:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( Client )

	local Sub = vgui.Create( "DLabel" )
	Sub:SetPos( 0, 0 )
	Sub:SetColor( Color(10,10,10) )
	Sub:SetText("Client Side parameters can be adjusted here.")
	Sub:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( Sub )

	local Sounds = vgui.Create( "DForm" )
	Sounds:SetName("Sounds")

	Sounds:CheckBox("Allow Tinnitus Noise", "ace_tinnitus")
	Sounds:ControlHelp( "Allows the ear tinnitus effect to be applied when an explosive was detonated too close to your position, improving the inmersion during combat." )

	Sounds:NumSlider( "Ambient overall sounds", "ace_sound_volume", 0, 100, 0 )
	Sounds:ControlHelp( "Adjusts the volume of ACE sounds like explosions, penetrations, ricochets, etc. Engines and some mechanic sounds are not affected yet." )

	acemenupanel.CustomDisplay:AddItem( Sounds )

	local Effects = vgui.Create( "DForm" )
	Effects:SetName("Rendering")

	Effects:CheckBox("Allow lighting rendering", "ace_enable_lighting")
	Effects:ControlHelp( "Enables lighting for explosions, muzzle flashes and rocket motors, increasing the inmersion during combat, however, may impact heavily the performance and it's possible it doesn't render properly in certain map surfaces." )

	Effects:CheckBox("Draw Mobility rope links", "ace_mobility_rope_links")
	Effects:ControlHelp( "Allow you to see the links between engines and gearboxes (requires dupe restart)" )

	acemenupanel.CustomDisplay:AddItem( Effects )

	local DupeSection = vgui.Create( "DForm" )
	DupeSection:SetName("Dupe Loader")

	DupeSection:Help( "If for some reason, your ace dupe folder was damaged or deleted, you can restore them here." )
	DupeSection:Button("Restore ace dupe folders", "ace_dupes_remount" )

	acemenupanel.CustomDisplay:AddItem( DupeSection )

end

-- i'm not touching the rest of the menu code, it's going to be redone eventually anyways
-- throwing some helpers here for now
local function updateSetting(setting, value)
	net.Start("ACE_SettingsSync")
	net.WriteString(setting)
	net.WriteFloat(value)
	net.SendToServer()
end

local function addHelpText(text, parent)
	local label = vgui.Create("DLabel", parent)
	label:SetText(text)
	label:SetFont("DermaDefault")
	label:SetWrap(true)
	label:SetAutoStretchVertical(true)
	label:DockMargin(34, 0, 34, 0)
	label:SetColor(Color(47, 149, 241))
	label:Dock(TOP)

	return label
end

local function addCheckbox(text, setting, parent)
	local checkbox = vgui.Create("DCheckBoxLabel", parent)
	checkbox:SetText(text)
	checkbox:DockMargin(10, 10, 10, 0)
	checkbox:Dock(TOP)
	checkbox:SetDark(true)

	function checkbox:OnChange(value)
		if self.suppressOnChange then return end

		updateSetting(setting, value and 1 or 0)
	end

	function checkbox:SetValueNoSync(value)
		self.suppressOnChange = true
		self:SetChecked(value > 0)
		self.suppressOnChange = false
	end

	return checkbox
end

local function addSlider(text, min, max, decimals, default, setting, parent)
	local slider = vgui.Create("DNumSlider", parent)
	slider:SetText(text)
	slider:SetDark(true)
	slider:SetMin(min)
	slider:SetMax(max)
	slider:SetDecimals(decimals)
	slider:DockMargin(10, 0, 10, -5)
	slider:Dock(TOP)

	function slider:OnValueChanged(value)
		if self.suppressOnChange then return end

		timer.Create("ACE_DebounceSettingUpdate_" .. setting, 0.25, 1, function()
			updateSetting(setting, math.Round(value, decimals))
		end)
	end

	slider:SetDefaultValue(default)

	function slider:SetValueNoSync(value)
		self.suppressOnChange = true
		self:SetValue(value)
		self.suppressOnChange = false
	end

	return slider
end


--[[=========================
	Serverside folder content
]]--=========================
function ACE.SVGUICreate()	--Serverside folder content
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	if not ply:IsSuperAdmin() then
		local Note = vgui.Create( "DLabel" )
		Note:SetPos( 0, 0 )
		Note:SetColor( Color(10,10,10) )
		Note:SetText("Only superadmins can view and access this menu")
		Note:SizeToContents()
		acemenupanel.CustomDisplay:AddItem( Note )

		return
	end

	local Server = acemenupanel["CData"]["Options"]

	Server = vgui.Create( "DLabel" )
	Server:SetPos( 0, 0 )
	Server:SetColor( Color(10,10,10) )
	Server:SetText("ACE - Serverside Control Panel")
	Server:SetFont("DermaDefaultBold")
	Server:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( Server )

	local Sub = vgui.Create( "DLabel" )
	Sub:SetPos( 0, 0 )
	Sub:SetColor( Color(10,10,10) )
	Sub:SetText("Serverside parameters can be adjusted here")
	Sub:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( Sub )

	local settings = {}

	-- General settings
	local general = vgui.Create("DCollapsibleCategory")
	general:SetLabel("General")
	general:SetExpanded(false)

	settings.ace_gunfire = addCheckbox("Enable gunfire", "ace_gunfire", general)
	addHelpText("Master switch to enable or disable the firing of ACE weaponry.", general)

	settings.ace_hepush = addCheckbox("Enable HE push", "ace_hepush", general)
	addHelpText("Large explosions will push contraptions.", general)

	settings.ace_kepush = addCheckbox("Enable KE push", "ace_kepush", general)
	addHelpText("Kinetic impacts will push contraptions.", general)

	settings.ace_recoilpush = addCheckbox("Enable recoil force", "ace_recoilpush", general)
	addHelpText("Gun recoil will push contraptions.", general)

	settings.ace_legacyrecoil = addCheckbox("Enable legacy recoil", "ace_legacyrecoil", general)
	addHelpText("Applies recoil as a straight force at the baseplate's center of mass, with no torque/tipping effect (legacy behavior).", general)

	settings.ace_wind = addSlider("Wind strength", 0, 2000, 0, 600, "ace_wind", general)
	addHelpText("Global wind speed in u/s. 0 to disable.", general)

	settings.ace_largeworld_mode = addSlider("Large-world tuning", 0, 2, 0, 1, "ace_largeworld_mode", general)
	addHelpText("Gameplay tuning for large worlds: 0 disables it, 1 enables it automatically when extended coordinates are active, and 2 forces it on.", general)

	acemenupanel.CustomDisplay:AddItem(general)

	local damageScaling = vgui.Create("DCollapsibleCategory")
	damageScaling:SetLabel("Damage Scaling")
	damageScaling:SetExpanded(false)

	settings.ace_healthmod = addSlider("Health multiplier", 0.1, 10, 2, 1, "ace_healthmod", damageScaling)
	addHelpText("Global health multiplier.", damageScaling)

	settings.ace_armormod = addSlider("Armor multiplier", 0.1, 10, 2, 1, "ace_armormod", damageScaling)
	addHelpText("Global armor multiplier.", damageScaling)

	acemenupanel.CustomDisplay:AddItem(damageScaling)

	local debrisSpalling = vgui.Create("DCollapsibleCategory")
	debrisSpalling:SetLabel("Debris & Spalling")
	debrisSpalling:SetExpanded(false)

	settings.ace_debris_lifetime = addSlider("Debris lifetime", 0, 60, 0, 30, "ace_debris_lifetime", debrisSpalling)
	addHelpText("How many seconds debris will remain on the map before being deleted (0 means never).", debrisSpalling)

	settings.ace_debris_children = addSlider("Child debris chance", 0, 1, 2, 1, "ace_debris_children", debrisSpalling)
	addHelpText("Adjusts the chance of creating debris when a contraption's base has been destroyed.", debrisSpalling)

	settings.ace_spalling = addCheckbox("Enable spalling", "ace_spalling", debrisSpalling)
	addHelpText("Enables the creation of spall fragments from armor penetrations. Moderately performance intensive.", debrisSpalling)

	settings.ace_spalling_multiplier = addSlider("Spalling multiplier", 0.1, 1, 2, 1, "ace_spalling_multiplier", debrisSpalling)
	addHelpText("Multiplier for how much spalling is generated during impacts.", debrisSpalling)

	acemenupanel.CustomDisplay:AddItem(debrisSpalling)

	local cookingOff = vgui.Create("DCollapsibleCategory")
	cookingOff:SetLabel("Cooking Off / Scaled Explosions")
	cookingOff:SetExpanded(false)

	settings.ace_explosions_scaled_he_max = addSlider("Max HE per explosion", 50, 1000, 0, 100, "ace_explosions_scaled_he_max", cookingOff)
	addHelpText("The maximum amount of HE weight (kg) to detonate at once.", cookingOff)

	settings.ace_explosions_scaled_ents_max = addSlider("Max ents per explosion", 1, 20, 0, 5, "ace_explosions_scaled_ents_max", cookingOff)
	addHelpText("The maximum amount of entities to detonate in one scaled explosion.", cookingOff)

	acemenupanel.CustomDisplay:AddItem(cookingOff)

	local legality = vgui.Create("DCollapsibleCategory")
	legality:SetLabel("Vehicle Legality")
	legality:SetExpanded(false)

	settings.ace_legalcheck = addCheckbox("Enable legality checks", "ace_legalcheck", legality)
	addHelpText("Master switch for enabling legality checks in ACE.", legality)

	settings.ace_legality_enginesrequirefuel = addCheckbox("Engines require fuel", "ace_legality_enginesrequirefuel", legality)
	addHelpText("Engines require fuel to run.", legality)

	settings.ace_legality_largeenginesneeddriver = addCheckbox("Large engines need driver", "ace_legality_largeenginesneeddriver", legality)
	addHelpText("Large engines require a linked driver crew entity to operate.", legality)

	settings.ace_legality_largeenginethreshold = addSlider("Threshold", 0, 1000, 0, 100, "ace_legality_largeenginethreshold", legality)
	settings.ace_legality_largeenginethreshold:DockMargin(34, 0, 34, -5)
	addHelpText("HP threshold defining a 'large' engine.", legality)

	settings.ace_legality_largegunsneedgunner = addCheckbox("Large guns need gunner", "ace_legality_largegunsneedgunner", legality)
	addHelpText("Large guns require a linked gunner crew entity to operate.", legality)

	settings.ace_legality_largegunthreshold = addSlider("Threshold", 0, 200, 0, 40, "ace_legality_largegunthreshold", legality)
	settings.ace_legality_largegunthreshold:DockMargin(34, 0, 34, -5)
	addHelpText("Caliber (mm) threshold defining a 'large' gun.", legality)

	settings.ace_legal_ignore_model = addCheckbox("Allow any model", "ace_legal_ignore_model", legality)
	addHelpText("Allow ACE entities to use any model.", legality)

	settings.ace_legal_ignore_solid = addCheckbox("Allow not solid", "ace_legal_ignore_solid", legality)
	addHelpText("Allow ACE entities to be non-solid.", legality)

	settings.ace_legal_ignore_mass = addCheckbox("Allow any mass", "ace_legal_ignore_mass", legality)
	addHelpText("Allow ACE entities to have any mass.", legality)

	settings.ace_legal_ignore_material = addCheckbox("Allow any material", "ace_legal_ignore_material", legality)
	addHelpText("Allow ACE entities to use any armor material.", legality)

	settings.ace_legal_ignore_inertia = addCheckbox("Allow any inertia", "ace_legal_ignore_inertia", legality)
	addHelpText("Allow ACE entities to have any inertia.", legality)

	settings.ace_legal_ignore_makesphere = addCheckbox("Allow makesphere", "ace_legal_ignore_makesphere", legality)
	addHelpText("Allow ACE entities to be made spherical.", legality)

	settings.ace_legal_ignore_visclip = addCheckbox("Allow visclip", "ace_legal_ignore_visclip", legality)
	addHelpText("Allow ACE entities to be visclipped.", legality)

	acemenupanel.CustomDisplay:AddItem(legality)

	local propProtection = vgui.Create("DCollapsibleCategory")
	propProtection:SetLabel("Prop Protection")
	propProtection:SetExpanded(false)

	settings.ace_enable_dp = addCheckbox("Enable Damage Protection", "ace_enable_dp", propProtection)
	addHelpText("Enable ACE's built-in damage protection.", propProtection)

	settings.ace_restrictinfo = addCheckbox("Restrict ACE info", "ace_restrictinfo", propProtection)
	addHelpText("Restricts information gathering of ACE entities via E2/Starfall.", propProtection)
	addHelpText("Enabling this will only allow you to gather information on ACE entities owned by you.", propProtection)

	acemenupanel.CustomDisplay:AddItem(propProtection)

	net.Start("ACE_SettingsSync")
	net.WriteString("_request")
	net.SendToServer()

	net.Receive("ACE_SettingsSync", function()
		local size = net.ReadUInt(16)
		local receivedSettings = util.JSONToTable(util.Decompress(net.ReadData(size)))

		for convar, value in pairs(receivedSettings) do
			if settings[convar] then
				settings[convar]:SetValueNoSync(value)
			end
		end
	end)
end

--[[=========================
	About folder content
]]--=========================
function ACE.ContactGUICreate()

	acemenupanel["CData"]["Contact"] = vgui.Create( "DLabel" )
	acemenupanel["CData"]["Contact"]:SetPos( 0, 0 )
	acemenupanel["CData"]["Contact"]:SetColor( Color(10,10,10) )
	acemenupanel["CData"]["Contact"]:SetText("About")
	acemenupanel["CData"]["Contact"]:SetFont("Trebuchet24")
	acemenupanel["CData"]["Contact"]:SizeToContents()
	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"]["Contact"] )

	-- Stencil a circle, then draw the logo through it so it comes out round
	local logoMat = Material("ace/ace_logo.png")
	local Logo = vgui.Create("DPanel")
	Logo:SetSize(128, 128)
	Logo:SetPaintBackground(false)
	Logo:Dock(TOP)
	Logo:DockMargin(0, 5, 0, 5)
	function Logo:Paint(w, h)
		local r = math.min(w, h) / 2
		local cx, cy = w / 2, h / 2
		render.ClearStencil()
		render.SetStencilEnable(true)
		render.SetStencilWriteMask(255)
		render.SetStencilTestMask(255)
		render.SetStencilReferenceValue(1)
		render.SetStencilCompareFunction(STENCIL_NEVER)
		render.SetStencilFailOperation(STENCIL_REPLACE)
		render.SetStencilZFailOperation(STENCIL_REPLACE)
		render.SetStencilPassOperation(STENCIL_KEEP)
		draw.NoTexture()
		surface.SetDrawColor(0, 0, 0, 255)
		local poly = {}
		for i = 0, 360, 10 do
			local rad = math.rad(i)
			poly[#poly + 1] = { x = cx + math.cos(rad) * r, y = cy + math.sin(rad) * r }
		end
		surface.DrawPoly(poly)
		render.SetStencilCompareFunction(STENCIL_EQUAL)
		render.SetStencilFailOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_KEEP)
		render.SetStencilPassOperation(STENCIL_KEEP)
		surface.SetMaterial(logoMat)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(cx - r, cy - r, r * 2, r * 2)
		render.SetStencilEnable(false)
	end
	acemenupanel.CustomDisplay:AddItem(Logo)

	acemenupanel:CPanelText("desc1","If you want to contribute to ACE by providing us feedback, report bugs or tell us suggestions about new stuff to be added, our discord is a good place.")
	acemenupanel:CPanelText("desc2","Don't forget to check out our wiki, contains valuable information about how to use this addon. It's on WIP, but expect more content in future.")
	-- Line the descriptions up with the rest of the panel
	if acemenupanel["CData"]["desc1_text"] then acemenupanel["CData"]["desc1_text"]:SetTextInset(0, 0) end
	if acemenupanel["CData"]["desc2_text"] then acemenupanel["CData"]["desc2_text"]:SetTextInset(0, 0) end

	-- Expanded categories can run past the bottom, so let the panel scroll
	acemenupanel.CustomDisplay:EnableVerticalScrollbar(true)
	local function refreshAboutLayout()
		timer.Simple(0.15, function()
			if not IsValid(acemenupanel) or not IsValid(acemenupanel.CustomDisplay) then return end
			acemenupanel.CustomDisplay:PerformLayout()
			acemenupanel:PerformLayout()
		end)
	end

	local function addAboutButton(parent, text, url)
		local btn = vgui.Create("DButton", parent)
		btn:SetText(text)
		btn:Dock(TOP)
		btn:DockMargin(5, 5, 5, 0)
		btn:SetTall(28)
		btn.DoClick = function() gui.OpenURL(url) end
		return btn
	end

	local learn = vgui.Create("DCollapsibleCategory")
	learn:SetLabel("Learn")
	learn:SetExpanded(true)
	addAboutButton(learn, "Open Wiki & Docs", "https://acegmod.com/wiki")
	addAboutButton(learn, "Learn About ACE", "https://acegmod.com/about")
	learn.OnToggle = refreshAboutLayout
	acemenupanel.CustomDisplay:AddItem(learn)

	local play = vgui.Create("DCollapsibleCategory")
	play:SetLabel("Play")
	play:SetExpanded(false)
	addAboutButton(play, "Official Collection (Steam)", "https://steamcommunity.com/sharedfiles/filedetails/?id=3282568819")
	addAboutButton(play, "Servers to Play On", "https://acegmod.com/servers")
	play.OnToggle = refreshAboutLayout
	acemenupanel.CustomDisplay:AddItem(play)

	local create = vgui.Create("DCollapsibleCategory")
	create:SetLabel("Create & Share")
	create:SetExpanded(false)
	addAboutButton(create, "Addons for ACE (Projects)", "https://acegmod.com/projects")
	addAboutButton(create, "Public Dupes (Stuff Street)", "https://acegmod.com/stuff-street")
	addAboutButton(create, "Content Creation Guide (Branding)", "https://acegmod.com/branding")
	create.OnToggle = refreshAboutLayout
	acemenupanel.CustomDisplay:AddItem(create)

	local community = vgui.Create("DCollapsibleCategory")
	community:SetLabel("Community & Support")
	community:SetExpanded(false)
	addAboutButton(community, "Join our Discord!", "https://discord.gg/Y8aEYU6")
	addAboutButton(community, "Give Feedback / Report Bug", "https://github.com/ACE-Project-Team/ArmoredCombatExtended/issues/new/choose")
	addAboutButton(community, "Support Developers", "https://acegmod.com/funding")
	community.OnToggle = refreshAboutLayout
	acemenupanel.CustomDisplay:AddItem(community)

end

--===========================================================================================
-----Ammo & Gun selection content
--===========================================================================================

do

	local function CreateIdForCrate( self )

		if not acemenupanel.AmmoPanelConfig["LegacyAmmos"] then

			local X = math.Round( acemenupanel.AmmoPanelConfig["Crate_Length"], 1 )
			local Y = math.Round(acemenupanel.AmmoPanelConfig["Crate_Width"], 1 )
			local Z = math.Round(acemenupanel.AmmoPanelConfig["Crate_Height"], 1)

			local Id = X .. ":" .. Y .. ":" .. Z

			acemenupanel.AmmoData["Id"] = Id
			RunConsoleCommand( "acemenu_id", Id )

		end

		self:UpdateAttribs()

	end

	function PANEL:AmmoSelect( Blacklist, skipGunSelect )

	if not acemenupanel.CustomDisplay then return end
	if not Blacklist then Blacklist = {} end

	if not acemenupanel.AmmoData then

		acemenupanel.AmmoData               = {}
		acemenupanel.AmmoData["Id"]         = "10:10:10"  --default Ammo dimension on list
		acemenupanel.AmmoData["IdLegacy"]   = "Shell100mm"
		acemenupanel.AmmoData["Type"]       = "Ammo"
		acemenupanel.AmmoData["Classname"]  = Classes.GunClass["MG"]["name"]
		acemenupanel.AmmoData["ClassData"]  = Classes.GunClass["MG"]["id"]
		acemenupanel.AmmoData["Data"]       = ACE.GunScale.ResolveDef("12.7mmMG")["round"]
	end

	if not acemenupanel.AmmoPanelConfig then

		acemenupanel.AmmoPanelConfig = {}
		acemenupanel.AmmoPanelConfig["ExpandedCatNew"] = true
		acemenupanel.AmmoPanelConfig["ExpandedCatOld"] = false
		acemenupanel.AmmoPanelConfig["LegacyAmmos"]	= false
		acemenupanel.AmmoPanelConfig["Crate_Length"]  = 10
		acemenupanel.AmmoPanelConfig["Crate_Width"]	= 10
		acemenupanel.AmmoPanelConfig["Crate_Height"]  = 10

	end

	local MainPanel = self

	-- Gun bridge: the last gun node visited this menu session exports its
	-- class/def/caliber through GunSync. Adopt it once per distinct pick;
	-- round-type flips rebuild this panel with the key unchanged, so
	-- ammo-side tweaks survive them.
	local Sync = acemenupanel.GunSync
	if Sync and not skipGunSelect then
		local SyncKey = Sync.class .. "|" .. Sync.id .. "|" .. tostring( Sync.calMM )
		if acemenupanel.AmmoData.AdoptedGunKey ~= SyncKey and ACFEnts.Guns[Sync.id] and Classes.GunClass[Sync.class] then
			acemenupanel.AmmoData["ClassData"]  = Classes.GunClass[Sync.class].id
			acemenupanel.AmmoData["Classname"]  = Classes.GunClass[Sync.class].name
			acemenupanel.AmmoData["GunId"]      = Sync.id
			acemenupanel.AmmoData["GunCalMM"]   = Sync.calMM
			acemenupanel.AmmoData["Data"]       = ACFEnts.Guns[Sync.id]["round"]
			acemenupanel.AmmoData.AdoptedGunKey   = SyncKey
		end
	end

	-- Gun keys belonging to a class, in stable order. Scalable classes carry
	-- exactly one synthetic def keyed by the class letter.
	local function ClassGunKeys( classId )
		local keys = {}
		for Key, Value in pairs( ACFEnts.Guns ) do
			if classId == Value.gunclass then keys[#keys + 1] = Key end
		end
		table.sort( keys )
		return keys
	end

	-- Selects a gun def for the crate: swaps the round data in and configures
	-- the caliber slider. No attrib refresh -- the caller sequences that.
	-- keepCal preserves a live caliber override; explicit user selections
	-- pass false so a re-picked def starts at its base caliber.
	local function SelectGunDef( gun, keepCal )
		acemenupanel.AmmoData["Data"] = ACFEnts["Guns"][gun]["round"]
		if not keepCal then acemenupanel.AmmoData["GunCalMM"] = nil end
		MainPanel:UpdateGunCalSlider( gun )
	end

	-- A one-entry caliber dropdown carries no information. Scalable classes
	-- always have a single def, so select it outright and hide the widget;
	-- multi-def classes keep the dropdown as before. Reselecting the live
	-- def keeps the caliber override, so the cranked value survives the
	-- round-type switches that rebuild this panel.
	local function AutoSelectSingleDef()
		local keys = ClassGunKeys( acemenupanel.AmmoData["ClassData"] )
		if #keys == 1 then
			acemenupanel.CData.CaliberSelect:SetVisible( false )
		elseif #keys > 1 then
			-- Multi-def classes (bombs, ACF-3 imports) keep the dropdown, but
			-- still need a selection or the slider and round data go stale.
			acemenupanel.CData.CaliberSelect:SetVisible( true )
			acemenupanel.CData.CaliberSelect:SetText( ACFEnts.Guns[keys[1]].id )
		end
		-- Reselect the live def when it belongs to this class (round-type
		-- switches rebuild the panel); otherwise fall back to the first def.
		local cur = acemenupanel.AmmoData["GunId"]
		local pick = table.HasValue( keys, cur ) and cur or keys[1]
		if pick then
			SelectGunDef( pick, cur == pick )
		end
	end
	local CrateNewCat = vgui.Create( "DCollapsibleCategory" )	-- Create a collapsible category
	acemenupanel.CustomDisplay:AddItem(CrateNewCat)
	CrateNewCat:SetLabel( "Crate Config" )						-- Set the name ( label )
	CrateNewCat:SetPos( 25, 50 )		-- Set position
	CrateNewCat:SetSize( 250, 100 )	-- Set size
	CrateNewCat:SetExpanded( acemenupanel.AmmoPanelConfig["ExpandedCatNew"] )

	function CrateNewCat:OnToggle( bool )
		acemenupanel.AmmoPanelConfig["ExpandedCatNew"] = bool
	end

	local CrateNewPanel = vgui.Create( "DPanelList" )
	CrateNewPanel:SetSpacing( 10 )
	CrateNewPanel:EnableHorizontal( false )
	CrateNewPanel:EnableVerticalScrollbar( true )
	CrateNewPanel:SetPaintBackground( false )
	CrateNewCat:SetContents( CrateNewPanel )

	local CrateOldCat = vgui.Create( "DCollapsibleCategory" )
	acemenupanel.CustomDisplay:AddItem(CrateOldCat)
	CrateOldCat:SetLabel( "Crate Config (legacy)" )
	CrateOldCat:SetPos( 25, 50 )
	CrateOldCat:SetSize( 250, 100 )
	CrateOldCat:SetExpanded( acemenupanel.AmmoPanelConfig["ExpandedCatOld"] )

	function CrateOldCat:OnToggle( bool )
		acemenupanel.AmmoPanelConfig["ExpandedCatOld"] = bool
	end

	local CrateOldPanel = vgui.Create( "DPanelList" )
	CrateOldPanel:SetSpacing( 10 )
	CrateOldPanel:EnableHorizontal( false )
	CrateOldPanel:EnableVerticalScrollbar( true )
	CrateOldPanel:SetPaintBackground( false )
	CrateOldCat:SetContents( CrateOldPanel )

	--===========================================================================================
	-----Creating the ammo crate selection
	--===========================================================================================

	--------------- NEW CONFIG ---------------
	do

		local MinCrateSize = ACE.CrateMinimumSize
		local MaxCrateSize = ACE.CrateMaximumSize

		acemenupanel:CPanelText("Crate_desc_new", "\nAdjust the dimensions for your crate. In inches.", nil, CrateNewPanel)

		local LengthSlider = vgui.Create( "DNumSlider" )
		LengthSlider:SetText( "Length" )
		LengthSlider:SetDark( true )
		LengthSlider:SetMin( MinCrateSize )
		LengthSlider:SetMax( MaxCrateSize )
		LengthSlider:SetValue( acemenupanel.AmmoPanelConfig["Crate_Length"] or 10 )
		LengthSlider:SetDecimals( 1 )

		function LengthSlider:OnValueChanged( value )
			acemenupanel.AmmoPanelConfig["Crate_Length"] = value
			CreateIdForCrate( MainPanel )
		end
		CrateNewPanel:AddItem(LengthSlider)

		local WidthSlider = vgui.Create( "DNumSlider" )
		WidthSlider:SetText( "Width" )
		WidthSlider:SetDark( true )
		WidthSlider:SetMin( MinCrateSize )
		WidthSlider:SetMax( MaxCrateSize )
		WidthSlider:SetValue( acemenupanel.AmmoPanelConfig["Crate_Width"] or 10 )
		WidthSlider:SetDecimals( 1 )

		function WidthSlider:OnValueChanged( value )
			acemenupanel.AmmoPanelConfig["Crate_Width"] = value
			CreateIdForCrate( MainPanel )
		end
		CrateNewPanel:AddItem(WidthSlider)

		local HeightSlider = vgui.Create( "DNumSlider" )
		HeightSlider:SetText( "Height" )
		HeightSlider:SetDark( true )
		HeightSlider:SetMin( MinCrateSize )
		HeightSlider:SetMax( MaxCrateSize )
		HeightSlider:SetValue( acemenupanel.AmmoPanelConfig["Crate_Height"] or 10 )
		HeightSlider:SetDecimals( 1 )

		function HeightSlider:OnValueChanged( value )
			acemenupanel.AmmoPanelConfig["Crate_Height"] = value
			CreateIdForCrate( MainPanel )
		end
		CrateNewPanel:AddItem(HeightSlider)

	end

	--------------- OLD CONFIG ---------------
	do

		acemenupanel:CPanelText("Crate_desc_legacy", "\nChoose a crate in the legacy way. Remember to enable the checkbox below to do so.", nil, CrateOldPanel)
		acemenupanel:CPanelText("Crate_desc_legacy2", "DISCLAIMER: These crates are deprecated and dont't follow any proper format like the capacity or size. Don't trust on these crates, apart they might be removed in a future!", nil, CrateOldPanel)

		local LegacyCheck = vgui.Create( "DCheckBoxLabel" ) -- Create the checkbox
		LegacyCheck:SetPos( 25, 50 )							-- Set the position
		LegacyCheck:SetText("Use Legacy Mode")					-- Set the text next to the box
		LegacyCheck:SetDark( true )
		LegacyCheck:SetChecked( acemenupanel.AmmoPanelConfig["LegacyAmmos"] or false )						-- Initial value
		LegacyCheck:SizeToContents()							-- Make its size the same as the contents

		function LegacyCheck:OnChange( val )
			acemenupanel.AmmoPanelConfig["LegacyAmmos"] = val
			if val then
				acemenupanel.AmmoData["Id"] =  acemenupanel.AmmoData["IdLegacy"]
				RunConsoleCommand( "acemenu_id", acemenupanel.AmmoData["Id"] )
			else
				CreateIdForCrate( MainPanel )
			end

			MainPanel:UpdateAttribs()

		end

		CrateOldPanel:AddItem(LegacyCheck)

		local AmmoComboBox = vgui.Create( "DComboBox", CrateOldPanel )	--Every display and slider is placed in the Round table so it gets trashed when selecting a new round type
		AmmoComboBox:SetSize(acemenupanel.CustomDisplay:GetWide(), 30)

		for Key, Value in pairs( ACFEnts.Ammo ) do

			AmmoComboBox:AddChoice( Value.id , Key ) --Creates the list

		end

		AmmoComboBox.OnSelect = function( _ , _ , data )	-- calls the ID of the list
			if acemenupanel.AmmoPanelConfig["LegacyAmmos"] then
			RunConsoleCommand( "acemenu_id", data )
			acemenupanel.AmmoData["Id"] = data
			end

			acemenupanel.AmmoData["IdLegacy"] = data

			if acemenupanel.CData.CrateDisplay then

			local cratemodel = ACFEnts.Ammo[acemenupanel.AmmoData["IdLegacy"]].model
			acemenupanel.CData.CrateDisplay:SetModel(cratemodel)
			acemenupanel:CPanelText("CrateDesc", ACFEnts.Ammo[acemenupanel.AmmoData["IdLegacy"]].desc, nil, CrateOldPanel)

			end

			MainPanel:UpdateAttribs()

		end

		AmmoComboBox:SetText(acemenupanel.AmmoData["IdLegacy"])
		RunConsoleCommand( "acemenu_id", acemenupanel.AmmoData["Id"] )

		CrateOldPanel:AddItem(AmmoComboBox)

	--===========================================================================================
	-----Creating the Model display
	--===========================================================================================

		--Used to create the general model display
		if not acemenupanel.CData.CrateDisplay then

			acemenupanel:CPanelText("CrateDesc", ACFEnts.Ammo[acemenupanel.AmmoData["IdLegacy"]].desc, nil, CrateOldPanel)

			acemenupanel.CData.CrateDisplay = vgui.Create( "DModelPanel", CrateOldPanel )
			acemenupanel.CData.CrateDisplay:SetSize(acemenupanel.CustomDisplay:GetWide(),acemenupanel.CustomDisplay:GetWide() / 2)
			acemenupanel.CData.CrateDisplay:SetCamPos( Vector( 250, 500, 250 ) )
			acemenupanel.CData.CrateDisplay:SetLookAt( Vector( 0, 0, 0 ) )
			acemenupanel.CData.CrateDisplay:SetFOV( 10 )
			acemenupanel.CData.CrateDisplay:SetModel(ACFEnts.Ammo[acemenupanel.AmmoData["IdLegacy"]].model)
			acemenupanel.CData.CrateDisplay.LayoutEntity = function() end

			CrateOldPanel:AddItem(acemenupanel.CData.CrateDisplay)

		end

	end

	-- Gunless round types (refill crates) skip the class/caliber controls:
	-- their convert path ignores gun data, so the widgets would be dead weight.
	if not skipGunSelect then

	--===========================================================================================
	-----Creating the gun Class display
	--===========================================================================================

	acemenupanel.CData.ClassSelect = vgui.Create( "DComboBox", acemenupanel.CustomDisplay)
	acemenupanel.CData.ClassSelect:SetSize(100, 30)

	local DComboList = {}

	for _, GunTable in pairs( Classes.GunClass ) do

		if not table.HasValue( Blacklist, GunTable.id ) then
			acemenupanel.CData.ClassSelect:AddChoice( GunTable.name , GunTable.id )
			DComboList[GunTable.id] = true

		end
	end

	acemenupanel.CData.ClassSelect:SetText( acemenupanel.AmmoData["Classname"] .. (not DComboList[acemenupanel.AmmoData["ClassData"]] and " - update caliber!" or "" ))
	acemenupanel.CData.ClassSelect:SetColor( not DComboList[acemenupanel.AmmoData["ClassData"]] and Color(255,0,0) or Color(0,0,0) )

	acemenupanel.CData.ClassSelect.OnSelect = function( _ , index , data )

		data = acemenupanel.CData.ClassSelect:GetOptionData(index) -- Why?

		acemenupanel.AmmoData["Classname"] = Classes.GunClass[data]["name"]
		acemenupanel.AmmoData["ClassData"] = Classes.GunClass[data]["id"]

		acemenupanel.CData.ClassSelect:SetColor( Color(0,0,0) )

		acemenupanel.CData.CaliberSelect:Clear()

		for Key, Value in pairs( ACFEnts.Guns ) do

			if acemenupanel.AmmoData["ClassData"] == Value.gunclass then
			acemenupanel.CData.CaliberSelect:AddChoice( Value.id , Key )
			end

		end

		AutoSelectSingleDef()

		MainPanel:UpdateAttribs()
		MainPanel:UpdateAttribs() --Note : this is intentional
	end

	acemenupanel.CustomDisplay:AddItem( acemenupanel.CData.ClassSelect )

	--===========================================================================================
	-----Creating the caliber selection display
	--===========================================================================================

	acemenupanel.CData.CaliberSelect = vgui.Create( "DComboBox", acemenupanel.CustomDisplay )
	acemenupanel.CData.CaliberSelect:SetSize(100, 30)

	acemenupanel.CData.CaliberSelect:SetText(acemenupanel.AmmoData["Data"]["id"]  )

	for Key, Value in pairs( ACFEnts.Guns ) do

		if acemenupanel.AmmoData["ClassData"] == Value.gunclass then
			acemenupanel.CData.CaliberSelect:AddChoice( Value.id , Key )
		end

	end

	acemenupanel.CData.CaliberSelect.OnSelect = function( _ , _ , gun )

		SelectGunDef( gun )
		MainPanel:UpdateAttribs()
		MainPanel:UpdateAttribs() --Note : this is intentional

	end

	acemenupanel.CustomDisplay:AddItem( acemenupanel.CData.CaliberSelect )

	--===========================================================================================
	-----Creating the scalable round caliber slider (only for scalable gun defs)
	--===========================================================================================

	acemenupanel.CData.GunCalSlider = vgui.Create( "DNumSlider", acemenupanel.CustomDisplay )
	local GunCalSlider = acemenupanel.CData.GunCalSlider
	GunCalSlider:SetText( "Round caliber (mm)" )
	GunCalSlider:SetDark( true )
	GunCalSlider:SetDecimals( 1 )
	GunCalSlider:SetVisible( false )

	GunCalSlider.OnValueChanged = function( _, val )
		-- Same programmatic-change guard as AmmoSlider: SetMin/SetMax/SetValue
		-- fire this handler while the slider is being configured.
		-- One decimal is the slider's own precision; raw floats would leak
		-- full-precision noise into the keyed ids that ride crates and dupes.
		acemenupanel.AmmoData["GunCalMM"] = math.floor( val * 10 + 0.5 ) / 10
		if GunCalSlider.ACEProgrammatic then return end

		-- Close the loop: the gun menu adopts this convar when it opens, so a
		-- caliber dialed from the ammo side shows up on the gun node too.
		RunConsoleCommand( "acemenu_guncal", tostring( acemenupanel.AmmoData["GunCalMM"] ) )

		MainPanel:UpdateAmmoProxy()
		MainPanel:UpdateAttribs()
	end

	acemenupanel.CustomDisplay:AddItem( GunCalSlider )

	-- Configure the initial selection now that the slider exists; the
	-- trailing guiupdate in the round's guicreate covers the refresh.
	AutoSelectSingleDef()

	end

	end
end

--- Rebuilds acemenupanel.AmmoData["Data"] so .id resolves to the parameterized
-- key ("120mmC@140") when a caliber override is active. This exists because
-- every one of the ~20 round-type guiupdate functions reads Data.id directly
-- and passes it into the networked acemenu_data1 string — rather than editing
-- each round file, the proxy table intercepts the id in one place and the
-- key flows downstream untouched.
function PANEL:UpdateAmmoProxy()

	local Data = acemenupanel.AmmoData["Data"]
	local GunId = ( istable( Data ) and rawget( Data, "id" ) ) or acemenupanel.AmmoData["GunId"]
	local Round = GunId and ACFEnts["Guns"][GunId] and ACFEnts["Guns"][GunId]["round"]
	if not Round then return end

	local Limits = ACE.GunScale and ACE.GunScale.Limits( GunId )
	local CalMM = acemenupanel.AmmoData["GunCalMM"]

	if not Limits or not CalMM or math.abs( CalMM - Limits.basecal * 10 ) < 0.05 then
		acemenupanel.AmmoData["Data"] = Round
		return
	end

	local Key = ACE.GunScale.Key( GunId, CalMM )
	acemenupanel.AmmoData["Data"] = setmetatable( {}, {
		__index = function( _, k )
			if k == "id" then return Key end
			return Round[k]
		end
	} )

end

--- Shows/configures the round-caliber slider for a selected gun def, or hides
-- it when the def isn't scalable. Resets Data to the raw round table.
function PANEL:UpdateGunCalSlider( gun )

	local Slider = acemenupanel.CData and acemenupanel.CData.GunCalSlider
	acemenupanel.AmmoData["GunId"] = gun

	local Limits = ACE.GunScale and ACE.GunScale.Limits( gun )
	if not Limits or not Slider then
		if Slider then Slider:SetVisible( false ) end
		acemenupanel.AmmoData["GunCalMM"] = nil
		self:UpdateAmmoProxy()
		return
	end

	-- Capture the override before configuring: SetMin/SetMax fire OnValueChanged,
	-- and that handler writes straight into GunCalMM ahead of the programmatic
	-- guard, so reading it afterwards would return clamp cascade junk.
	-- A live caliber override wins over the base: panel rebuilds reconfigure
	-- the slider without losing the cranked value.
	local calMM = acemenupanel.AmmoData["GunCalMM"] or Limits.basecal * 10
	Slider:SetText( string.format( "Caliber, mm (%g-%g)", Limits.calmin * 10, Limits.calmax * 10 ) )
	Slider.ACEProgrammatic = true
	Slider:SetMin( Limits.calmin * 10 )
	Slider:SetMax( Limits.calmax * 10 )
	Slider:SetValue( calMM )
	Slider.ACEProgrammatic = false
	-- Deterministic final state regardless of which cascade writes fired:
	-- the override is whatever the slider actually displays after clamping.
	acemenupanel.AmmoData["GunCalMM"] = Slider:GetValue()
	Slider:SetVisible( true )

	self:UpdateAmmoProxy()

end

function PANEL:AmmoSlider(Name, Value, Min, Max, Decimals, Title, Desc) --Variable name in the table, Value, Min value, Max Value, slider text title, slider decimeals, description text below slider

	if not acemenupanel["CData"][Name] then

	acemenupanel["CData"][Name] = vgui.Create( "DNumSlider", acemenupanel.CustomDisplay )
	acemenupanel["CData"][Name].Label:SetSize( 0 )  --Note : this is intentional
	acemenupanel["CData"][Name]:SetTall( 50 )	-- make the slider taller to fit the new label
	acemenupanel["CData"][Name]:SetMin( 0 )
	acemenupanel["CData"][Name]:SetMax( 1000 )
	acemenupanel["CData"][Name]:SetDark( true )
	acemenupanel["CData"][Name]:SetDecimals( Decimals )

	acemenupanel["CData"][Name .. "_label"] = vgui.Create( "DLabel", acemenupanel["CData"][Name]) -- recreating the label
	acemenupanel["CData"][Name .. "_label"]:SetPos( 0, 0)
	acemenupanel["CData"][Name .. "_label"]:SetText( Title )
	acemenupanel["CData"][Name .. "_label"]:SizeToContents()
	acemenupanel["CData"][Name .. "_label"]:SetDark( true )

	if acemenupanel.AmmoData[Name] then
			acemenupanel["CData"][Name]:SetValue(acemenupanel.AmmoData[Name])
	end

	acemenupanel["CData"][Name].OnValueChanged = function( _, val )

	--Programmatic SetMin/SetMax/SetValue (below) fire DNumSlider:ValueChanged, which calls
	--this handler. Record the value so AmmoData tracks what the slider shows, but don't call
	--UpdateAttribs from here or it recurses into a client stack overflow.
	--Coupled sliders (propellant/projectile clamped against MaxTotalLength) rely on this write:
	--without it guiupdate re-reads a stale AmmoData next drag and the clamp never commits.
	if acemenupanel["CData"][Name].ACEProgrammatic then
		acemenupanel.AmmoData[Name] = val

		return
	end

	if acemenupanel.AmmoData[Name] ~= val then

		acemenupanel.AmmoData[Name] = val
			self:UpdateAttribs( Name )
		end

	end

	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"][Name] )

	end

	acemenupanel["CData"][Name].ACEProgrammatic = true
	acemenupanel["CData"][Name]:SetMin( Min )
	acemenupanel["CData"][Name]:SetMax( Max )
	acemenupanel["CData"][Name]:SetValue( Value )
	acemenupanel["CData"][Name].ACEProgrammatic = false

	if not acemenupanel["CData"][Name .. "_text"] and Desc then

	acemenupanel["CData"][Name .. "_text"] = vgui.Create( "DLabel" )
	acemenupanel["CData"][Name .. "_text"]:SetText( Desc or "" )
	acemenupanel["CData"][Name .. "_text"]:SetDark( true )
	acemenupanel["CData"][Name .. "_text"]:SetTall( 20 )
	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"][Name .. "_text"] )

	end

	acemenupanel["CData"][Name .. "_text"]:SetText( Desc )
	acemenupanel["CData"][Name .. "_text"]:SetSize( acemenupanel.CustomDisplay:GetWide(), 14 )
	acemenupanel["CData"][Name .. "_text"]:SizeToContentsX()

end

-- Variable name in the table, slider text title, slider decimeals, description text below slider
function PANEL:AmmoCheckbox(Name, Title, Desc, Tooltip )

	if not acemenupanel["CData"][Name] then

	acemenupanel["CData"][Name] = vgui.Create( "DCheckBoxLabel" )
	acemenupanel["CData"][Name]:SetText( Title or "" )
	acemenupanel["CData"][Name]:SetDark( true )
	acemenupanel["CData"][Name]:SizeToContents()
	acemenupanel["CData"][Name]:SetChecked(acemenupanel.AmmoData[Name] or false)

	acemenupanel["CData"][Name].OnChange = function( _, bval )

		bval = bval and 1 or 0 -- converting to number since booleans sucks in this duty

		acemenupanel.AmmoData[Name] = tonumber(bval) --print(isstring(acemenupanel.AmmoData[Name]))

		self:UpdateAttribs()

	end

	if Tooltip and Tooltip ~= "" then
		acemenupanel["CData"][Name]:SetTooltip( Tooltip )
	end

	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"][Name] )

	end

	acemenupanel["CData"][Name]:SetText( Title )

	if not acemenupanel["CData"][Name .. "_text"] and Desc then

	acemenupanel["CData"][Name .. "_text"] = acemenupanel["CData"][Name .. "_text"]
	acemenupanel["CData"][Name .. "_text"] = vgui.Create( "DLabel" )
	acemenupanel["CData"][Name .. "_text"]:SetText( Desc or "" )
	acemenupanel["CData"][Name .. "_text"]:SetDark( true )
	acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"][Name .. "_text"] )

	end

	acemenupanel["CData"][Name .. "_text"]:SetText( Desc )
	acemenupanel["CData"][Name .. "_text"]:SetSize( acemenupanel.CustomDisplay:GetWide(), 10 )
	acemenupanel["CData"][Name .. "_text"]:SizeToContentsX()

end

--[[-------------------------------------
	PANEL:CPanelText(Name, Desc, Font)

	1-Name: Identifier of this text
	2-Desc: The content of this text
	3-Font: The font to be used in this text. Leave it empty or nil to use the default one
	4-
]]---------------------------------------
function PANEL:CPanelText(Name, Desc, Font, Panel)

	if not acemenupanel["CData"][Name .. "_text"] then

	acemenupanel["CData"][Name .. "_text"] = vgui.Create( "DLabel" )

	acemenupanel["CData"][Name .. "_text"]:SetText( Desc or "" )
	acemenupanel["CData"][Name .. "_text"]:SetDark( true )

	if Font then acemenupanel["CData"][Name .. "_text"]:SetFont( Font ) end

	acemenupanel["CData"][Name .. "_text"]:SetWrap(true)
	acemenupanel["CData"][Name .. "_text"]:SetAutoStretchVertical( true )

	if IsValid(Panel) then
		if Panel.AddItem then
			Panel:AddItem( acemenupanel["CData"][Name .. "_text"] )
		end
	else
		acemenupanel.CustomDisplay:AddItem( acemenupanel["CData"][Name .. "_text"] )
	end
	end

	acemenupanel["CData"][Name .. "_text"]:SetText( Desc )
	acemenupanel["CData"][Name .. "_text"]:SetSize( acemenupanel.CustomDisplay:GetWide(), 10 )
	acemenupanel["CData"][Name .. "_text"]:SizeToContentsY()

end

--[[=========================
	Crew unified menu GUI
	NOTE: Added for the "single Crew menu" workflow:
	- Clicking "Crew" opens this panel
	- Role + Pose are selected here
	- Spawning still uses the 3 existing entities (Driver/Gunner/Loader), so no builds/dupes break.
]]--=========================
function ACE.CrewMenuGUICreate(Table)
	-- Enable scrolling for this page
	if acemenupanel.CustomDisplay and acemenupanel.CustomDisplay.EnableVerticalScrollbar then
		acemenupanel.CustomDisplay:EnableVerticalScrollbar(true)
	end

	local CrewDefs = (ACE and ACE.Weapons and ACE.Weapons.Crewseats) or {}
	if table.IsEmpty(CrewDefs) then
		acemenupanel:CPanelText("CrewMissing", "No crewseat definitions loaded (ACE.Weapons.Crewseats is empty).")
		acemenupanel.CustomDisplay:PerformLayout()
		return
	end

	local RoleToId = {
		Driver = "Crewseat_Driver",
		Gunner = "Crewseat_Gunner",
		Loader = "Crewseat_Loader",
	}

	local function GetRoleFromId(id)
		if id == RoleToId.Gunner then return "Gunner" end
		if id == RoleToId.Loader then return "Loader" end
		return "Driver"
	end

	local function GetDefaultPoseForId(id)
		local def = CrewDefs[id]
		return (def and def.defaultModel) or "Sitting"
	end

	local function GetModelFor(id, pose)
		local def = CrewDefs[id]
		if not def then return nil end

		if ACE and ACE.CrewseatModels and pose and ACE.CrewseatModels[pose] then
			return ACE.CrewseatModels[pose]
		end

		return def.model
	end

	-- Camera presets per pose type
	local CameraPresets = {
		-- Standing poses
		Standing = {
			pos = Vector(207, 207, 98),
			lookat = Vector(0, 0, 40),
			fov = 18
		},
		-- Sitting poses
		Sitting = {
			pos = Vector(138, 138, 58),
			lookat = Vector(0, 0, 20),
			fov = 20
		},
	}

	-- Default fallback
	CameraPresets.Default = CameraPresets.Sitting

	local function GetCameraForPose(poseName)
		-- Check if it's a standing pose
		if ACE.IsStandingPose and ACE.IsStandingPose(poseName) then
			return CameraPresets.Standing
		end

		-- Manual check if function doesn't exist
		if poseName and string.find(string.lower(poseName), "stand") then
			return CameraPresets.Standing
		end

		return CameraPresets.Sitting
	end

	RunConsoleCommand("acemenu_type", "Crewseats")

	local currentId = (Table and Table.id) or RoleToId.Driver
	if not CrewDefs[currentId] then currentId = RoleToId.Driver end

	local currentPose = GetDefaultPoseForId(currentId)

	RunConsoleCommand("acemenu_id", currentId)
	RunConsoleCommand("acemenu_entitydata", currentPose)

	-- Header
	acemenupanel:CPanelText("Crew_Title", "Crew", "DermaDefaultBold")

	-- Role dropdown
	acemenupanel:CPanelText("Crew_RoleLabel", "\nRole:")

	local RoleSelect = vgui.Create("DComboBox", acemenupanel.CustomDisplay)
	RoleSelect:SetSize(acemenupanel.CustomDisplay:GetWide(), 30)
	RoleSelect:AddChoice("Driver")
	RoleSelect:AddChoice("Gunner")
	RoleSelect:AddChoice("Loader")
	RoleSelect:SetValue(GetRoleFromId(currentId))
	acemenupanel.CustomDisplay:AddItem(RoleSelect)

	-- Pose dropdown
	acemenupanel:CPanelText("Crew_PoseLabel", "\nPose Model:")

	local PoseSelect = vgui.Create("DComboBox", acemenupanel.CustomDisplay)
	PoseSelect:SetSize(acemenupanel.CustomDisplay:GetWide(), 30)

	if ACE and ACE.CrewseatModelList then
		for _, modelName in ipairs(ACE.CrewseatModelList) do
			PoseSelect:AddChoice(modelName, modelName)
		end
	end

	PoseSelect:SetValue(currentPose)
	acemenupanel.CustomDisplay:AddItem(PoseSelect)

	-- Model preview
	local DisplayModel = vgui.Create("DModelPanel", acemenupanel.CustomDisplay)
	DisplayModel:SetSize(acemenupanel.CustomDisplay:GetWide(), acemenupanel.CustomDisplay:GetWide() * 0.75)
	DisplayModel.LayoutEntity = function() end
	acemenupanel.CustomDisplay:AddItem(DisplayModel)

	-- Description label
	local DescLabel = vgui.Create("DLabel")
	DescLabel:SetDark(true)
	DescLabel:SetWrap(true)
	DescLabel:SetAutoStretchVertical(true)
	DescLabel:SetText("")
	DescLabel:SetSize(acemenupanel.CustomDisplay:GetWide() - 10, 20)
	DescLabel:SetContentAlignment(7)
	acemenupanel.CustomDisplay:AddItem(DescLabel)

	-- Spacer
	local Spacer = vgui.Create("DPanel")
	Spacer:SetSize(acemenupanel.CustomDisplay:GetWide(), 8)
	Spacer:SetPaintBackground(false)
	acemenupanel.CustomDisplay:AddItem(Spacer)

	-- Weight label
	local WeightLabel = vgui.Create("DLabel")
	WeightLabel:SetDark(true)
	WeightLabel:SetText("")
	WeightLabel:SetSize(acemenupanel.CustomDisplay:GetWide(), 20)
	acemenupanel.CustomDisplay:AddItem(WeightLabel)

	local function Refresh()
		local def = CrewDefs[currentId]
		if not def then return end

		local mdl = GetModelFor(currentId, currentPose) or def.model
		if mdl then
			DisplayModel:SetModel(mdl)

			-- Apply pose-specific camera settings
			local cam = GetCameraForPose(currentPose)
			DisplayModel:SetCamPos(cam.pos)
			DisplayModel:SetLookAt(cam.lookat)
			DisplayModel:SetFOV(cam.fov)
		end

		DescLabel:SetText(def.desc or "")
		DescLabel:SizeToContentsY()

		if def.weight then
			WeightLabel:SetText("Weight: " .. tostring(def.weight) .. " kg")
		else
			WeightLabel:SetText("")
		end
		WeightLabel:SizeToContentsY()
	end

	Refresh()

	RoleSelect.OnSelect = function(_, _, roleName)
		currentId = RoleToId[roleName] or RoleToId.Driver
		if not CrewDefs[currentId] then currentId = RoleToId.Driver end

		currentPose = GetDefaultPoseForId(currentId)

		RunConsoleCommand("acemenu_id", currentId)
		RunConsoleCommand("acemenu_entitydata", currentPose)

		PoseSelect:SetValue(currentPose)
		Refresh()
	end

	PoseSelect.OnSelect = function(_, _, poseName)
		currentPose = poseName or "Sitting"
		RunConsoleCommand("acemenu_entitydata", currentPose)
		Refresh()
	end

	acemenupanel.CustomDisplay:PerformLayout()
end

--[[=========================
	Extras GUI (Wind Sensor, G-Force Meter, etc.)
]]--=========================
function ACE.ExtrasGUICreate(Table)
	acemenupanel:CPanelText("Name", Table.name, "DermaDefaultBold")

	if Table.model then
		acemenupanel.CData.DisplayModel = vgui.Create("DModelPanel", acemenupanel.CustomDisplay)
		acemenupanel.CData.DisplayModel:SetModel(Table.model)

		-- Adjust camera based on entity type
		if Table.ent == "ace_gforce_meter" then
			acemenupanel.CData.DisplayModel:SetCamPos(Vector(25, 25, 15))
			acemenupanel.CData.DisplayModel:SetLookAt(Vector(0, 0, 5))
			acemenupanel.CData.DisplayModel:SetFOV(50)
		elseif Table.ent == "ace_wind_sensor" then
			acemenupanel.CData.DisplayModel:SetCamPos(Vector(50, 50, 25))
			acemenupanel.CData.DisplayModel:SetLookAt(Vector(0, 0, 5))
			acemenupanel.CData.DisplayModel:SetFOV(35)
		else
			acemenupanel.CData.DisplayModel:SetCamPos(Vector(50, 50, 40))
			acemenupanel.CData.DisplayModel:SetLookAt(Vector(0, 0, 10))
			acemenupanel.CData.DisplayModel:SetFOV(35)
		end

		acemenupanel.CData.DisplayModel:SetSize(acemenupanel:GetWide(), acemenupanel:GetWide() * 0.5)
		acemenupanel.CData.DisplayModel.LayoutEntity = function() end
		acemenupanel.CustomDisplay:AddItem(acemenupanel.CData.DisplayModel)
	end

	-- Clear entity data for non-crew entities
	RunConsoleCommand("acemenu_entitydata", "")

	acemenupanel:CPanelText("Desc", "\n" .. Table.desc)

	if Table.weight then
		acemenupanel:CPanelText("Weight", "\nWeight: " .. Table.weight .. " kg")
	end

	acemenupanel.CustomDisplay:PerformLayout()
end

--[[=================================================================
	Scalable ACE-entity GUI (shared)

	Scalable ACE entities (the explosive charge) share the same shape + L/W/H
	size config; only the allowed shapes and the stats readout differ.
	ACE_BuildScalableConfig draws the shared widgets, filters the shape list through
	the definition's AllowedShapes/BlacklistShapes, keeps the chosen size in
	acemenupanel.ScalableCfg[class], writes acemenu_data1 ("L:W:H") +
	acemenu_data2 (shape), and calls statsFn to render the panel.
]]--==================================================================
do
	local function getCfg(Table)
		acemenupanel.ScalableCfg = acemenupanel.ScalableCfg or {}
		local key = Table.ent or Table.id or "scalable"
		local cfg = acemenupanel.ScalableCfg[key]
		if not cfg then
			local d = Table.MenuDefault or {}
			cfg = {
				L = d.L or 30, W = d.W or 30, H = d.H or 30,
				Shape = d.Shape or "Box", Expanded = true,
			}
			acemenupanel.ScalableCfg[key] = cfg
		end
		return cfg
	end

	-- Shapes this definition permits, in ACE.ModelData order.
	local function allowedShapes(Table)
		local out, seen = {}, {}
		for _, v in pairs(ACE.ModelData) do
			if v.volumefunction and v.Shape and not seen[v.Shape]
				and ACE.Scalable.ShapeAllowed(v.Shape, Table) then
				seen[v.Shape] = true
				out[#out + 1] = v.Shape
			end
		end
		table.sort(out)
		return out
	end

	function ACE.BuildScalableConfig(Table, statsFn)
		if not acemenupanel.CustomDisplay then return end
		local MainPanel = acemenupanel.CustomDisplay
		local cfg = getCfg(Table)

		acemenupanel:CPanelText("Name", Table.name, "DermaDefaultBold")
		acemenupanel:CPanelText("Desc", Table.desc)

		local statsKey = (Table.ent or "scalable") .. "Stats"

		local function refresh()
			local md = ACE.ModelData[cfg.Shape]
			if not md then return end
			local vol = md.volumefunction(cfg.L, cfg.W, cfg.H)
			acemenupanel:CPanelText(statsKey, "\n" .. statsFn(cfg, vol))
		end

		local function pushId()
			local Id = math.Round(cfg.L, 1) .. ":" .. math.Round(cfg.W, 1) .. ":" .. math.Round(cfg.H, 1)
			RunConsoleCommand("acemenu_data1", Id)
			RunConsoleCommand("acemenu_data2", cfg.Shape)
			refresh()
		end

		local Cat = vgui.Create("DCollapsibleCategory")
		MainPanel:AddItem(Cat)
		Cat:SetLabel("Size & Shape")
		Cat:SetExpanded(cfg.Expanded)
		function Cat:OnToggle(b) cfg.Expanded = b end

		local List = vgui.Create("DPanelList")
		List:SetSpacing(8)
		List:EnableHorizontal(false)
		List:EnableVerticalScrollbar(true)
		List:SetPaintBackground(false)
		Cat:SetContents(List)

		local shapes = allowedShapes(Table)
		if not ACE.Scalable.ShapeAllowed(cfg.Shape, Table) then
			cfg.Shape = shapes[1] or "Box"
		end

		-- Only show the shape selector when there's a real choice.
		if #shapes > 1 then
			local Combo = vgui.Create("DComboBox")
			Combo:SetSize(100, 30)
			for _, s in ipairs(shapes) do Combo:AddChoice(s) end
			Combo:SetText(cfg.Shape)
			Combo.OnSelect = function(_, _, data) cfg.Shape = data pushId() end
			List:AddItem(Combo)
		end

		local minS = ACE.ScalableMinimumSize or ACE.CrateMinimumSize or 5
		-- A definition may cap its size below the global crate limit (explosive
		-- charges do); the server re-clamps in ParseScale, this just matches the UI.
		local maxS = math.min(Table.MaxSize or math.huge, ACE.CrateMaximumSize or 250)

		local function slider(label, field)
			local S = vgui.Create("DNumSlider")
			S:SetText(label)
			S:SetDark(true)
			S:SetMin(minS)
			S:SetMax(maxS)
			S:SetDecimals(1)
			S:SetValue(cfg[field])
			function S:OnValueChanged(v) cfg[field] = v pushId() end
			List:AddItem(S)
		end

		slider("Length", "L")
		slider("Width", "W")
		-- Some entities are inherently flat slabs - their thickness doesn't change
		-- behaviour, so we lock it to a fixed value and hide the slider instead of
		-- letting the player waste a dimension on it.
		if Table.LockH then
			cfg.H = Table.MenuDefault and Table.MenuDefault.H or minS
		else
			slider("Height/Thickness", "H")
		end

		pushId()
		MainPanel:PerformLayout()
	end
end

--[[=========================  Explosive Charge  ===================]]--
-- Scalable charge: pick a shape and size; the filler is read from the resulting
-- physical volume (same HE maths as shells). Pre-built model charges live in the
-- Q spawnmenu instead.
function ACE.ExplosiveGUICreate(Table)
	ACE.BuildScalableConfig(Table, function(_cfg, vol)
		local CM3 = 16.387
		local f   = Table.FillerFraction or 0.65
		local fillerMass = vol * CM3 * f * (ACE.HEDensity or 1.65) / 1000 * (ACE.ExplosiveHEMul or 0.12)
		local fragMass   = vol * CM3 * (1 - f) * 7.9 / 1000
		local physMass   = fillerMass + fragMass * (ACE.ExplosiveCasingMul or 0.08)
		local radius     = fillerMass ^ 0.33 * 8
		local points = ACE.Points.ChargeCost and math.Round(ACE.Points.ChargeCost(fillerMass), 1) or 0
		return "HE Filler: " .. math.Round(fillerMass, 2) .. " kg"
			.. "\nBlast Radius: " .. math.Round(radius, 1) .. " m"
			.. "\nBlast Energy: " .. math.Round(fillerMass * (ACE.HEPower or 8000), 0) .. " KJ"
			.. "\nMass: " .. math.Round(physMass, 1) .. " kg"
			.. "\nPoints: " .. points .. " (mounted ordnance)"
	end)
end
function ACE.ExplosiveGUIUpdate() end

if not ACE then ACE = {} end
if not ACE.ChatMessageReceiver then
	ACE.ChatMessageReceiver = true
	net.Receive( "ACE_ColorChatMessage", function( _, _ ) --Wooo colored chat
		chat.AddText( net.ReadColor(), net.ReadString() )
	end )
end
