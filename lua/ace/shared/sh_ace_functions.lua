AddCSLuaFile()

-- Pricing models must load before their shared callers in both realms.
AddCSLuaFile("ace/shared/sh_ace_points_model.lua")
include("ace/shared/sh_ace_points_model.lua")

AddCSLuaFile("ace/shared/sh_ace_manufacturing.lua")
include("ace/shared/sh_ace_manufacturing.lua")

local floor, Clamp, min = math.floor, math.Clamp, math.min

-- returns last parent in chain, which has physics
function ACE.GetPhysicalParent( obj )
	if not IsValid(obj) then return nil end

	--check for fresh cached parent
	if obj.acfphysparent and ACE.CurTime < obj.acfphysstale then
		return obj.acfphysparent
	end

	local Parent = obj

	while IsValid(Parent:GetParent()) do
		Parent = Parent:GetParent()
	end

	--update cached parent
	obj.acfphysparent = Parent
	obj.acfphysstale = ACE.CurTime + 10 --when cached parent is considered stale and needs updating

	return Parent
end

--Calculates a position along a catmull-rom spline (as defined on https://www.mvps.org/directx/articles/catmull/)
--This is used for calculating engine torque curves
function ACE.CalcCurve(Points, Pos)
	local Count = #Points

	if Count < 3 then return 0 end

	if Pos <= 0 then
		return Points[1]
	elseif Pos >= 1 then
		return Points[Count]
	end

	local T	= (Pos * (Count - 1)) % 1
	local Current = math.floor(Pos * (Count - 1) + 1)
	local P0	= Points[Clamp(Current - 1, 1, Count - 2)]
	local P1	= Points[Clamp(Current, 1, Count - 1)]
	local P2	= Points[Clamp(Current + 1, 2, Count)]
	local P3	= Points[Clamp(Current + 2, 3, Count)]

	return 0.5 * ((2 * P1) +
		(P2 - P0) * T +
		(2 * P0 - 5 * P1 + 4 * P2 - P3) * T ^ 2 +
		(3 * P1 - P0 - 3 * P2 + P3) * T ^ 3)
end

--Calculates the performance characteristics of an engine, given a torque curve, max torque (in nm), idle, and redline rpm
function ACE.CalcEnginePerformanceData(curve, maxTq, idle, redline)
	local peakTq = 0
	local peakTqRPM
	local peakPower = 0
	local powerTable = {} --Power at each point on the curve for use in powerband calc
	local res = 32 --Iterations for use in calculating the curve, higher is more accurate

	--Calculate peak torque/power RPM
	for i = 0, res do
		local rpm = i / res * redline
		local perc = math.Remap(rpm, idle, redline, 0, 1)
		local curTq = ACE.CalcCurve(curve, perc)
		local power = maxTq * curTq * rpm / 9548.8

		powerTable[i] = power

		if power > peakPower then
			peakPower = power
			peakPowerRPM = rpm
		end

		if Clamp(curTq, 0, 1) > peakTq then
			peakTq = curTq
			peakTqRPM = rpm
		end
	end

	--Find the bounds of the powerband (within 10% of its peak)
	local powerbandMinRPM
	local powerbandMaxRPM

	for i = 0, res do
		local powerFrac = powerTable[i] / peakPower
		local rpm = i / res * redline

		if powerFrac > 0.9 and not powerbandMinRPM then
			powerbandMinRPM = rpm
		end

		if (powerbandMinRPM and powerFrac < 0.9 and not powerbandMaxRPM) or (i == res and not powerbandMaxRPM) then
			powerbandMaxRPM = rpm
		end
	end

	return {
		peakTqRPM = peakTqRPM,
		peakPower = peakPower,
		peakPowerRPM = peakPowerRPM,
		powerbandMinRPM = powerbandMinRPM,
		powerbandMaxRPM = powerbandMaxRPM
	}
end

-- A cheap way to check if the distance between 2 points is within a target distance.
function ACE.InDist( Pos1, Pos2, Distance )
	return (Pos2 - Pos1):LengthSqr() < Distance ^ 2
end

	-- Material Enum
	-- 65 ANTLION
	-- 66 BLOODYFLESH
	-- 67 CONCRETE / NODRAW
	-- 68 DIRT
	-- 70 FLESH
	-- 71 GRATE
	-- 72 ALIENFLESH
	-- 73 CLIP
	-- 76 PLASTIC
	-- 77 METAL
	-- 78 SAND
	-- 79 FOLIAGE
	-- 80 COMPUTER
	-- 83 SLOSH
	-- 84 TILE
	-- 86 VENT
	-- 87 WOOD
	-- 89 GLASS

function ACE.GetMaterialName( Mat )
	--concrete
	local GroundMat = "Concrete"

	--print(Mat)
	-- Dirt
	if Mat == 68 or Mat == 79 or Mat == 85 then
		GroundMat = "Dirt"
	--Sand
	elseif Mat == 78 then
	GroundMat = "Sand"
	--Metal
	elseif Mat == 77 or Mat == 86 or Mat == 80 then
	GroundMat = "Metal"
	--Snow
	elseif Mat == 74 then
	GroundMat = "Snow"
	--Glass
	elseif Mat == 89 then
		GroundMat = "Glass"
	elseif Mat == 87 then
		GroundMat = "Wood"
	elseif Mat == 66 or Mat == 70 then
		GroundMat = "Flesh"
	end

	--[[
	if GroundMat != "Concrete" then
	--print("GMat: "..GroundMat)
	else
	print("ID: "..Mat)
	end
	]]--

	return GroundMat
end

local YellowBlooded = {
	[BLOOD_COLOR_YELLOW] = true,
	[BLOOD_COLOR_GREEN] = true,
	[BLOOD_COLOR_ANTLION] = true,
	[BLOOD_COLOR_ANTLION_WORKER] = true,
	[BLOOD_COLOR_ZOMBIE] = true,
}

--- Decal an entity's blood leaves behind, or nil if the hit shouldn't leave one.
-- Blood color isn't networked, so a client only knows it for the local player; other
-- players and NPCs fall back to red blood.
-- @param Entity Entity The entity that was hit
-- @return string|nil Decal material name
function ACE.GetBloodDecal( Entity )
	if not IsValid( Entity ) then return nil end

	local BloodColor = Entity.GetBloodColor and Entity:GetBloodColor()
	local Bleeds = Entity:IsPlayer() or Entity:IsNPC() or Entity:IsRagdoll()

	if YellowBlooded[BloodColor] then return "YellowBlood" end
	if BloodColor == BLOOD_COLOR_MECH then return "Impact.Concrete" end
	if BloodColor == BLOOD_COLOR_DONT_BLEED and ( SERVER or not Bleeds ) then return nil end
	if not Bleeds then return nil end

	return "Blood"
end

-- changes here will be automatically reflected in the armor properties tool
function ACE.CalcArmor( Area, Ductility, Mass )

	return ( Mass * 1000 / Area / 0.78 ) / ( 1 + Ductility ) ^ 0.5 * ACE.ArmorMod

end

--- Prop health from area and ductility.
--- Armor thickness is already represented by penetration and must not multiply prop hit points.
--- Legacy callers may still pass a third argument; Lua ignores extra arguments.
--- Shared by sv_acfbase and the armor tool preview.
---@param Area number Prop surface area in cm2
---@param Ductility number Clamped ductility, -0.8 to 0.8
---@return number health Max health for the prop
function ACE.CalcHealth( Area, Ductility )
	if Area <= 0 then return 0 end -- degenerate props keep the legacy instantly-destroyed behavior

	return ( Area / ACE.Threshold ) * ( 1 + Ductility )

end

function ACE.MuzzleVelocity( Propellant, Mass )

	local PEnergy	= ACE.PBase * ((1 + Propellant) ^ ACE.PScale-1)
	local Speed	= ((PEnergy * 2000 / Mass) ^ ACE.MVScale)
	local Final	= Speed -- - Speed * math.Clamp(Speed/2000,0,0.5)

	return Final
end

function ACE.Kinetic( Speed , Mass, LimitVel )

	LimitVel = LimitVel or 99999
	Speed = Speed / 39.37

	local Energy = {}
		Energy.Kinetic = (Mass * (Speed ^ 2)) / 2000 --Energy in KiloJoules
		Energy.Momentum = Speed * Mass

		local KE = (Mass * (Speed ^ ACE.KinFudgeFactor)) / 2000 + Energy.Momentum
		-- Penetration effectiveness peaks at LimitVel and declines past it: kinetic energy
		-- grows with speed, but excess velocity increasingly shatters and erodes the
		-- penetrator instead of deepening the hole. Since energy scales faster than linear
		-- in speed, the penalty is also what stops maximum propellant from being the
		-- dominant answer to everything; the floor bounds the punishment at a tenth
		-- of the raw energy. Because the curve is non-monotonic, a faster gun can
		-- penetrate less than a slower one firing the same round.
		Energy.Penetration = math.max(KE - (math.max(Speed - LimitVel, 0) ^ 2) / (LimitVel * 5) * (KE / 200) ^ 0.95, KE * 0.1)

	return Energy
end

-- Convert kinetic penetration energy and projectile area to RHA penetration in mm.
function ACE.CalcPenetration(Energy, PenArea, PenMul)
	local EnergyPen = istable(Energy) and tonumber(Energy.Penetration) or tonumber(Energy)
	local Area = tonumber(PenArea)

	if not EnergyPen or not Area or Area <= 0 then return 0 end

	local Pen = (EnergyPen / Area) * (ACE.KEtoRHA or 0)

	if PenMul then
		Pen = Pen * PenMul
	end

	if Pen ~= Pen or Pen == math.huge or Pen == -math.huge then return 0 end

	return math.max(Pen, 0)
end

ACE.KineticDamageTypes = ACE.KineticDamageTypes or {
	AP = true,
	APDS = true,
	APFSDS = true,
	APHE = true,
	CAP = true,
	FL = true,
	HP = true,
	HVAP = true,
}

function ACE.IsKineticDamageType(Type)
	return ACE.KineticDamageTypes[Type] == true
end

do

	--Convert old numeric IDs to the new string IDs
	local BackCompMat = {
		"RHA",
		"CHA",
		"Cer",
		"Rub",
		"ERA",
		"Alum",
		"Texto"
	}

	-- Global Ratio Setting Function
	function ACE.CalcMassRatio( obj, pwr )
		if not IsValid(obj) then return end
		local Mass		= 0
		local PhysMass	= 0
		local power		= 0
		local Compositions  = {}
		local MatSums	= {}
		local PercentMat	= {}

		-- find the physical parent highest up the chain
		local Parent = ACE.GetPhysicalParent(obj)

		-- get the shit that is physically attached to the vehicle
		local PhysEnts = ACE.GetAllPhysicalConstraints( Parent )

		-- add any parented but not constrained props you sneaky bastards
		local AllEnts = table.Copy( PhysEnts )
		for _, v in pairs( AllEnts ) do

			table.Merge( AllEnts, ACE.GetAllChildren( v ) )

		end

		for _, v in pairs( AllEnts ) do

			if IsValid( v ) then

				if v:GetClass() == "acf_engine" then
					local driverBoost = v.HasDriver and ACE.DriverTorqueBoost or 1
					power = power + (v.peakkw * 1.34 * driverBoost)
				end

				local phys = v:GetPhysicsObject()
				if IsValid( phys ) then

					Mass = Mass + phys:GetMass() --print("total mass of contraption: " .. Mass)

					if PhysEnts[ v ] then
						PhysMass = PhysMass + phys:GetMass()
					end

				end

				if pwr then
					local PhysObj = v:GetPhysicsObject()

					if IsValid(PhysObj) then

						local material		= v.ACE and v.ACE.Material or "RHA"

						--ACE doesnt update their material stats actively, so we need to update it manually here.
						if not isstring(material) then
							local Mat_ID = material + 1
							material = BackCompMat[Mat_ID]
						end

						Compositions[material]  = Compositions[material] or {}

						table.insert(Compositions[material], PhysObj:GetMass() )

					end
				end

			end
		end

		--Build the ratios here
		for _, v in pairs( AllEnts ) do
			v.acfphystotal	= PhysMass
			v.acftotal		= Mass
			v.acflastupdatemass = ACE.CurTime
		end

		obj.acfphystotal = obj.acfphystotal or PhysMass
		obj.acftotal = obj.acftotal or Mass
		obj.acflastupdatemass = ACE.CurTime

		if pwr then
			--Get mass Material composition here
			for material, tablemass in pairs(Compositions) do

				MatSums[material] = 0

				for _, mass in pairs(tablemass) do

					MatSums[material] = MatSums[material] + mass

				end

				--Gets the actual material percent of the contraption
				local totalMass = obj.acftotal or Mass
				if totalMass <= 0 then
					PercentMat[material] = 0
				else
					PercentMat[material] = MatSums[material] / totalMass
				end

			end
		end
		if pwr then return { Power = power, MaterialPercent = PercentMat, MaterialMass = MatSums } end
	end

end

--Checks if theres new versions for ACE
function ACE.UpdateChecking( )
	http.Fetch("https://raw.githubusercontent.com/ACE-Project-Team/ArmoredCombatExtended/master/lua/autorun/acf_globals.lua",function(contents)

		--maybe not the best way to get git but well......
		local str = tostring("String:" .. contents)
		local _, versionEnd = string.find( str, "ACE.Version =" )

		if not versionEnd then
			_, versionEnd = string.find( str, "ACF.Version =" )
		end

		if not versionEnd then
			print( "[ACE | ERROR]- Unable to find the latest version! Failed to parse GitHub response." )
			return
		end

		local rev = tonumber( string.sub( str, versionEnd + 2, versionEnd + 4 ) ) or 0

		if rev and ACE.Version == rev  and rev ~= 0 then

			print("[ACE | INFO]- You have the latest version! Current version: " .. rev)

		elseif rev and ACE.Version > rev and rev ~= 0 then

			print("[ACE | INFO]- You have an experimental version! Your version: " .. ACE.Version .. ". Main version: " .. rev)
		elseif rev == 0 then

			print("[ACE | ERROR]- Unable to find the latest version! Failed to connect to GitHub.")

		else

			print("[ACE | INFO]- A new version of ACE is available! Your version: " .. ACE.Version .. ". New version: " .. rev)
			if CLIENT then chat.AddText( Color( 255, 0, 0 ), "A newer version of ACE is available!" ) end

		end
		ACE.CurrentVersion = rev

	end, function()
		print("[ACE | ERROR]- Unable to find the latest version! No internet available.")

		ACE.CurrentVersion = 0
	end)
end


--Creates & updates ACE dupes.
--[[
-- USAGE:
	To Add a dupe, you have to put inside of your_addon_name/scripts/vehicles/>HERE< with the following naming:

	acedupe_[folder name]_[your dupe name].txt

	Note:
	- folder name must be ONE word (acecool, myaddon, tankpack, etc). It cannot have spaces!!!
	- your dupe name can have spaces, however, they must be '_' for the file. The loader will automatically change that symbol to spaces.

	Correct way examples:

	- acedupe_tanks_bmp2.txt
	- acedupe_cars_my_cool_car.txt
	- acedupe_thebest_the_best_of_the_best.txt
]]

do


	if CLIENT then

		concommand.Add( "ace_dupes_remount", function()

			if not AdvDupe2 then
				notification.AddLegacy( "Unable to reload the dupes.", NOTIFY_ERROR, 7)
				return
			end

			if file.Exists("ace/ace_dupespawn.txt", "DATA") then

				notification.AddLegacy( "Dupe files were reloaded!", NOTIFY_GENERIC, 7)
				file.Delete("ace/ace_dupespawn.txt")
				ACE.Dupes_Refresh()
			end
		end )

		function ACE.Dupes_Refresh()

			local files = file.Find("scripts/vehicles/acedupe_*.txt", "GAME")

			if files then

				local file_naming = {}

				local file_name
				local file_directory
				local file_exists
				local cfile_content
				local dupespawned = file.Exists("ace/ace_dupespawn.txt", "DATA")

				for _, txtfile in ipairs(files) do

					file_content   = file.Read("scripts/vehicles/" .. txtfile, "GAME") or ""
					file_naming    = string.Explode("_", txtfile)
					file_name      = table.concat( file_naming, " ", 3) -- Parses the file name
					file_name      = string.Replace( file_name, ".txt", "" )

					file_directory   = "advdupe2/ace " .. file_naming[2]
					file_exists      = file.Exists( file_directory .. "/" .. file_name .. ".txt", "DATA")

					if not file_exists then

						if not dupespawned then
							file.CreateDir(file_directory)
							file.Write(file_directory .. "/" .. file_name .. ".txt", file_content)

							print( "[ACE|INFO]- Creating dupe '" .. file_name .. "'' in " .. file_directory )
						end
					else
						--Idea: bring the analyzer from the internet instead of locally?
						cfile_content = file.Read(file_directory .. "/" .. file_name .. ".txt", "DATA") or ""

						if util.SHA256(cfile_content) ~= util.SHA256(file_content) then

							print("[ACE|INFO]- your dupe " .. file_name .. " is different/outdated! Updating....")

							file.Write(file_directory .. "/" .. file_name .. ".txt", file_content)

						end
					end
				end

				if not dupespawned then
					file.Write("ace/ace_dupespawn.txt", "This means, dupe loader will not populate the dupes if they were removed.")
				end
			end
		end

		timer.Simple(1,function()
			--Why do we need to create useless files if the user has not the advdupe2 in the first place.
			if not AdvDupe2 then
				return
			end

			ACE.Dupes_Refresh()
		end)

	end
end

timer.Simple(1, function()
	ACE.UpdateChecking()
end )


do

	--Used to reconvert old material ids
	ACE.BackCompMat = {
		[0] = "RHA",
		[1] = "CHA",
		[2] = "Cer",
		[3] = "Rub",
		[4] = "ERA",
		[5] = "Alum",
		[6] = "Texto"
	}

	--Dedicated function to get the material due to old numeric ids must be passed to the new string indexing now. Could change in a future.
	function ACE.GetMaterialData( Mat )

		if not ACE.CheckMaterial( Mat ) then

			Mat = not isstring(Mat) and ACE.BackCompMat[Mat] or "RHA"

			if not ACE.CheckMaterial( Mat ) then
				print("[ACE|ERROR]- No Armor material data found! Have the armor folder been renamed or removed? Unexpected results could occur!")
				return nil
			end
		end

		local MatData = ACE.ArmorTypes[Mat]

		return MatData
	end
end

--TODO: Use a universal function
function ACE.CheckMaterial( MatId )

	local matdata = ACE.ArmorTypes[ MatId ]

	if not matdata then return false end

	return true

end

--- Whether players may put this material on a prop: it exists, isn't hidden, and fits ACE.Year.
-- @param Mat string ACE material id
-- @return boolean
function ACE.IsMaterialAllowed( Mat )
	local MatData = ACE.ArmorTypes[Mat]
	return MatData ~= nil and not MatData.hidden and (ACE.Year or 0) >= (MatData.year or 0)
end

function ACE.CheckRound( id )

	local rounddata = ACE.RoundTypes[ id ]

	if not rounddata then return false end

	return true
end

function ACE.CheckGun( gunid )

	local gundata = ACE.Weapons.Guns[ gunid ]
	if not gundata and ACE.GunScale then
		-- Parameterized ids ("120mmC@140x55") resolve through the base def.
		gundata = ACE.GunScale.ResolveDef( gunid )
	end

	if not gundata then return false end

	return true
end

function ACE.CheckRack( rackid )

	local rackdata = ACE.Weapons.Racks[ rackid ]

	if not rackdata then return false end

	return true
end

function ACE.CheckAmmo( ammoid )

	local Ammodata = ACE.Weapons.Ammo[ ammoid ]

	if not Ammodata then return false end

	return true
end

function ACE.CheckEngine( engineid )

	local enginedata = ACE.Weapons.Engines[ engineid ]

	if not enginedata then return false end

	return true
end

function ACE.CheckGearbox( gearid )

	local geardata = ACE.Weapons.Gearboxes[ gearid ]

	if not geardata then return false end

	return true
end

function ACE.CheckFuelTank( fueltankid )

	local fueltankid = ACE.Weapons.FuelTanksSize[ fueltankid ]

	if not fueltankid then return false end

	return true
end

if SERVER then
	function ACE.SendMsg(ply, ...)
		net.Start("ACE_SendMessage")
		net.WriteBool(false)
		net.WriteTable({...})
		net.Send(ply)
	end

	function ACE.SendNotification(ply, hint, duration)
		if isentity(ply) and not ply:IsPlayer() then return end --NPC owners have no client to notify

		net.Start("ACE_SendMessage")
		net.WriteBool(true)
		net.WriteString(hint)
		net.WriteUInt(duration or 7, 8)
		net.Send(ply)
	end

	function ACE.BroadcastMsg(...)
		net.Start("ACE_SendMessage")
		net.WriteBool(false)
		net.WriteTable({...})
		net.Broadcast()
	end
else
	net.Receive("ACE_SendMessage", function()
		local isHint = net.ReadBool()

		if isHint then
			local hint = net.ReadString()
			local duration = net.ReadUInt(8)

			notification.AddLegacy(hint, NOTIFY_GENERIC, duration)
		else
			local msg = net.ReadTable()

			for k, v in pairs(msg) do
				if type(v) == "table" and #v == 4 then -- For some reason, color objects are sometimes converted to tables during networking?
					msg[k] = Color(v[1], v[2], v[3], v[4])
				end
			end

			chat.AddText(unpack(msg))
		end
	end)
end

--[[ IDK if this will take some usage
function ACE_Msg( type, txt )

	if not isstring(type) then
		ErrorNoHaltWithStack(( "bad argument #1 to 'type' (string expected, got " .. type( type ) .. ")" ))
		return
	end

	if not isstring(txt) then
		ErrorNoHaltWithStack(( "bad argument #2 to 'txt' (string expected, got " .. type( type ) .. ")" ))
		return
	end

	local Info

	if type == "warn"
		Info = "WARN"
	elseif type == "error"
		Info = "ERROR"
	elseif type == "info"
		Info = "INFO"
	end

	local prefix = "[ACE | " .. Info .. "]- "

	print( prefix .. txt )

end
]]

-- Helper function to check if a value exists in a table
function ACE.table_contains(table, element)
	for _, value in pairs(table) do
		if value == element then
			return true
		end
	end
	return false
end

local function GetDefaultActiveInput(ent, inputName)
	if not IsValid(ent) then return end

	local inputs = ent.Inputs
	local input = inputs and inputs[inputName or "Active"]

	if input and input.Src == nil then
		input.ACEDefaultValue = input.ACEDefaultValue or 1
		input.Value = input.ACEDefaultValue
	end

	return input
end

function ACE.SetDefaultActiveInputState(ent, value, inputName)
	local input = GetDefaultActiveInput(ent, inputName)

	if input and input.Src == nil then
		input.ACEDefaultValue = value ~= 0 and 1 or 0
		input.Value = input.ACEDefaultValue

		return true
	end

	return false
end

function ACE.HasDefaultActiveInputState(ent, inputName)
	if not IsValid(ent) then return false end

	local inputs = ent.Inputs
	local input = inputs and inputs[inputName or "Active"]

	return input and input.ACEDefaultValue ~= nil or false
end

function ACE.IsDefaultActiveInputWired(ent, inputName)
	local input = GetDefaultActiveInput(ent, inputName)

	return input and input.Src ~= nil
end

function ACE.GetDefaultActiveInputState(ent, value, inputName)
	if not IsValid(ent) then return false end

	local legal = ent.Legal ~= false
	local input = GetDefaultActiveInput(ent, inputName)

	if not input then return legal end
	if input.Src == nil then return input.ACEDefaultValue ~= 0 and legal end

	local wireValue = value
	if wireValue == nil then wireValue = input.Value or 0 end

	return wireValue ~= 0 and legal
end

-- Radar/IRST-specific functions
if SERVER then
	local Indexes = {}
	local IndexCount = 0
	local Unused = {}

	--- Gets a unique ID for a contraption object
	---@param Contraption any
	---@return number ID The contraption's unique ID
	function ACE.GetContraptionIndex(Contraption)
		if Indexes[Contraption] then return Indexes[Contraption] end

		if next(Unused) then
			local Index = next(Unused)

			Indexes[Contraption] = Index
			Unused[Index] = nil
		else
			IndexCount = IndexCount + 1

			Indexes[Contraption] = IndexCount
		end

		local EntID = Indexes[Contraption]

		return EntID
	end

	function ACE.ClearContraptionIndex(Contraption)
		local Index = Indexes[Contraption]

		if Index then
			Indexes[Contraption] = nil
			Unused[Index] = true
		end
	end

	hook.Add("cfw.contraption.removed", "ACE_IndexTracking_ContraptionRemoved", ACE.ClearContraptionIndex)
	hook.Add("cfw.contraption.merged", "ACE_IndexTracking_ContraptionMerged", ACE.ClearContraptionIndex)

	--- Efficiently find the index to insert a value into a sorted table
	---@param Tbl table
	---@param Value number
	---@return number Index The index to insert the value at
	function ACE.GetBinaryInsertIndex(Tbl, Value)
		local Start = 1
		local Finish = #Tbl

		if not Tbl[1] then
			return 1
		end

		while Start < Finish do
			local Mid = floor((Start + Finish) / 2)
			if Value < Tbl[Mid] then
				Finish = Mid
			else
				Start = Mid + 1
			end
		end

		if Value < Tbl[Start] then
			return Start
		else
			return Start + 1
		end
	end

	local ACE_mID_Index = 0

	function ACE.AssignMissileUniqueID(Missile) --Assigns a unique ID to a missile
		Missile.MissileID = ACE_mID_Index

		ACE_mID_Index = ACE_mID_Index + 1

		if ACE_mID_Index > 1000 then
			ACE_mID_Index = 0
		end
	end
end

-- ============================================================
-- ACE points/cost helpers
-- ============================================================

-- Build a consistent description for ACE convars.
function ACE.ConVarHelp(desc)
	return "ACE - " .. desc
end

-- Helper: short IsValid wrapper for entities.
function ACE.IsEnt(ent)
	return IsValid(ent)
end


-- Check whether an entity is a Wiremod class.
function ACE.IsWireEntity(ent)
	if not ACE.IsEnt(ent) then return false end
	local cls = ent:GetClass()
	if not isstring(cls) then return false end
	return cls:sub(1, 10) == "gmod_wire_"
end

-- Check whether an entity is a missile entity.
function ACE.IsMissileEntity(ent)
	if not ACE.IsEnt(ent) then return false end
	local cls = ent:GetClass()
	return cls == "ace_missile" or cls == "acf_missile"
end

ACE.ArmorClasses = ACE.ArmorClasses or {
	prop_physics = true,
	primitive_shape = true,
	primitive_airfoil = true,
	primitive_rail_slider = true,
	primitive_slider = true,
	primitive_ladder = true
}

ACE.ClassToType = ACE.ClassToType or {
	acf_engine = "Engines",
	-- Gearboxes carry no peak power, so they are priced by the legacy ACEPoints lookup and
	-- bucketed with Electronics -- matching the points model, whose Engines category is
	-- engine peak-power only and whose Electronics category is the catch-all ACEPoints sum.
	acf_gearbox = "Electronics",
	acf_fueltank = "Ignore",
	acf_ammo = "Ignore",   -- Ammo is free: crates contribute zero points.
	-- Scalable explosives / bombs: MOUNTED ordnance costs points, stored ammo stays free. A
	-- charge bolted to an airframe is independently droppable, so it prices as one rack tube of
	-- itself (ACE.Points.ChargeEntCost, off its filler mass) rather than being free.
	ace_explosive = "Firepower",
	ace_explosive_prebuilt = "Firepower",
	ace_bomb_satchel = "Firepower",
	ace_bomb_aerial = "Firepower",
	ace_bomb_barrel = "Firepower",

	acf_gun = "Firepower",
	acf_rack = "Firepower",

	ace_crewseat_gunner = "Crew",
	ace_crewseat_loader = "Crew",
	ace_crewseat_driver = "Crew",

	ace_rwr_dir = "Electronics",
	ace_rwr_sphere = "Electronics",
	acf_missileradar = "Electronics",
	acf_opticalcomputer = "Electronics",
	ace_ecm = "Electronics",
	ace_trackingradar = "Electronics",
	ace_searchradar = "Electronics",
	ace_irst = "Electronics",
	ace_sonar = "Electronics",
	ace_gforce_meter = "Electronics",
	ace_vheat_source = "Electronics",
	ace_wind_sensor = "Electronics"
}

ACE.PointSubsystems = ACE.PointSubsystems or {
	"Engines",
	"Firepower",
	"Crew",
	"Electronics"
}

-- Resolve point category for an entity class.
function ACE.GetPtsType(className)
	if ACE.ArmorClasses[className] then return "Armor" end
	return ACE.ClassToType[className] or "Ignore"
end

--- Prices a prop's static protection and relative armor mass efficiency.
-- @param ent Entity Armor prop.
-- @return number Scaled armor points.
function ACE.GetSurvivabilityIndex(ent)
	if not ACE.IsEnt(ent) then return 0 end

	local effMm, maxHealth, massEfficiency = ACE.Points.PropArmor(ent)
	if not effMm or not maxHealth then return 0 end

	return math.max(ACE.Points.ArmorProp(effMm, maxHealth, massEfficiency), 0)
end

function ACE.GetArmorPoints(ent)
	if not ACE.IsEnt(ent) then return 0 end

	local previousACF = ent.ACE
	local previousMaxArmour = previousACF and previousACF.MaxArmour
	local previousMaxHealth = previousACF and previousACF.MaxHealth
	local previousMaterial = previousACF and previousACF.Material
	local previousFallbackMaterial = ent.ACE_Material

	local primitiveArmorPending = ent.IsPrimitive and (
		ent.ACE_PrimitiveRestoreSavedArmor or ent.ACE_PrimitiveArmorPending
	)
	if ACE.Check and not primitiveArmorPending then
		ACE.Check(ent)
	end

	local cacheKey = ent:EntIndex()
	ACE.ArmorPointCache = ACE.ArmorPointCache or {}

	local currentACF = ent.ACE
	if previousMaxArmour ~= (currentACF and currentACF.MaxArmour)
		or previousMaxHealth ~= (currentACF and currentACF.MaxHealth)
		or previousMaterial ~= (currentACF and currentACF.Material)
		or previousFallbackMaterial ~= ent.ACE_Material then
		ACE.ArmorPointCache[cacheKey] = nil
	end

	if ACE.ArmorPointCache[cacheKey] ~= nil then
		return ACE.ArmorPointCache[cacheKey]
	end

	local points = ACE.GetSurvivabilityIndex(ent)
	ACE.ArmorPointCache[cacheKey] = points

	return points
end

function ACE.GetCrewSeatPointCost(ent)
	local isLoader = ACE.IsEnt(ent) and ent:GetClass() == "ace_crewseat_loader"
	return ACE.Points.CrewCost(isLoader)
end

function ACE.ClearArmorPointCache(ent)
	if not ACE.IsEnt(ent) then return end
	if ACE.ArmorPointCache then
		ACE.ArmorPointCache[ent:EntIndex()] = nil
	end
end

hook.Add("EntityRemoved", "ACE_ClearArmorPointCache", function(ent)
	ACE.ClearArmorPointCache(ent)
end)


-- Extract configurable class name from "Name:arg=val" serialized strings.
function ACE.GetConfigurableName(value, fallback)
	if type(value) ~= "string" or value == "" then return fallback end

	local name = string.match(value, "^[^:]+")
	if not name or name == "" then return fallback end

	return name
end

-- Resolve the gun class string for ammo bullet data.
function ACE.GetAmmoGunClass(bdata)
	if not bdata then return nil end

	local gunClass = bdata.GunClass
	if gunClass and gunClass ~= "" then return gunClass end

	local gunData = (bdata.Id and ACE and ACE.Weapons and ACE.Weapons.Guns and ACE.Weapons.Guns[bdata.Id]) or nil
	if not gunData and bdata.Id and ACE.GunScale then
		gunData = ACE.GunScale.ResolveDef( bdata.Id )
	end
	return gunData and gunData.gunclass or nil
end

-- Determine whether an ammo type is a GLATGM family type.
function ACE.IsGLATGMAmmoType(ammoType)
	return ammoType == "GLATGM" or ammoType == "GLATGM-HE"
end

-- Resolve the most authoritative ammo type for an entity/bullet pair.
function ACE.ResolveAmmoType(ent, bdata)
	if ACE.IsEnt(ent) then
		local entType = ent.RoundType
		if isstring(entType) and entType ~= "" then return entType end

		if ent.GetNWString then
			local nwType = ent:GetNWString("AmmoType", "")
			if nwType ~= "" then return nwType end
		end
	end

	if bdata then
		local btype = bdata.Type or bdata.RoundType
		if isstring(btype) and btype ~= "" then return btype end
	end

	return ""
end

-- Resolve missile warhead behavior from ammo type.
function ACE.GetMissileWarheadType(ammoType)
	if ammoType == "GLATGM" then return "HEAT" end
	if ammoType == "GLATGM-HE" then return "HE" end
	return ammoType
end

-- Resolve explosion class used by ammo cookoff logic.
function ACE.GetAmmoCookoffClass(_, isMissile)
	if isMissile then return "MISSILE" end
	return "AMMO"
end

-- Resolve blast filler used by ammo cookoff logic.
function ACE.GetAmmoCookoffBlastMass(_, bdata)
	if not bdata then return 0 end

	local boom = tonumber(bdata.BoomFillerMass)
	if boom and boom > 0 then return boom end

	local filler = tonumber(bdata.FillerMass) or 0
	if filler > 0 then return filler end

	return 0
end

-- Resolve how many rounds are assumed to sympathetically detonate.
function ACE.GetAmmoCookoffAmmoCount(_, ammoCount, isMissile)
	local count = tonumber(ammoCount) or 0
	if count <= 0 then return 0 end

	if isMissile then
		return math.max(1, count * 0.15)
	end

	return count
end

-- Resolve propellant contribution multiplier by cookoff class.
function ACE.GetAmmoCookoffPropScale(cookClass)
	if cookClass == "HEAT" then return 0 end
	if cookClass == "MISSILE" then return 0.08 end
	return 1
end

-- Resolve storage scaling by cookoff class.
function ACE.GetAmmoCookoffStorageScale(cookClass, ammoScale, missileScale)
	local defaultAmmoScale = tonumber(ammoScale) or 0.55
	local defaultMissileScale = tonumber(missileScale) or 0.35

	if cookClass == "MISSILE" then return defaultMissileScale end
	return defaultAmmoScale
end

-- Determine whether bullet data should be treated as missile ammo.
function ACE.IsAmmoMissileType(bdata)
	if not bdata then return false end
	if ACE.IsGLATGMAmmoType(bdata.Type) then return true end

	local gunClass = ACE.GetAmmoGunClass(bdata)
	if not gunClass then return false end

	local classes = ACE and ACE.Classes and ACE.Classes.GunClass
	local classData = classes and classes[gunClass] or nil

	return classData and classData.type == "missile" or false
end

-- Compute a gun's sustained RPS for one explicit ammo configuration.
function ACE.GetGunConfiguredRps(ent, rofLimit, bdata, crate)
	if not ACE.IsEnt(ent) or ent:GetClass() ~= "acf_gun" then return 0 end

	bdata = bdata or {}

	local roundVolume = tonumber(bdata.RoundVolume)
	if not roundVolume or roundVolume <= 0 then
		local length = (tonumber(bdata.ProjLength) or 0) + (tonumber(bdata.PropLength) or 0)
		roundVolume = (tonumber(bdata.FrArea) or 0) * length
	end

	local adj = tonumber(bdata.LengthAdj) or 1
	if adj <= 0 then adj = 1 end

	-- Missing candidate geometry falls back to the gun's definition-derived minimum volume,
	-- never the cadence of whichever round is currently loaded.
	local minRoundVolume = (tonumber(ent.MinLengthBonus) or 0) / adj
	if not roundVolume or roundVolume <= 0 then
		if minRoundVolume <= 0 then return 0 end
		roundVolume = 0
	end

	-- Mirror of the gun entity's reload calibration; the points model evaluates
	-- hypothetical ammo configs here, so both copies must agree (dedup is post-merge).
	local reloadVolumeScale = 500
	local reloadVolumeExponent = 0.60

	local fireRateModifier = (tonumber(ent.ClassRofMul) or 1) * (tonumber(ent.SpecRofMul) or 1)

	if ACE.IsEnt(crate) and crate.RoFMul then
		fireRateModifier = fireRateModifier * (crate.RoFMul + 1)
	end

	local defaultReloadTime = ((math.max(roundVolume, minRoundVolume) / reloadVolumeScale) ^ reloadVolumeExponent) * fireRateModifier
	local lowestReloadTime = defaultReloadTime
	local maxRof = tonumber(ent.maxrof) or 0
	rofLimit = tonumber(rofLimit) or 0

	if rofLimit > 0 and maxRof > 0 then
		maxRof = math.min(maxRof, rofLimit)
	elseif rofLimit > 0 then
		maxRof = rofLimit
	end

	if maxRof > 0 then
		lowestReloadTime = 60 / maxRof
	end

	local reloadTime = math.max(defaultReloadTime, lowestReloadTime)

	if reloadTime <= 0 then return 0 end

	return 1 / reloadTime
end

-- Resolve the reload time attached to a rack ammo candidate, never its live tube state.
function ACE.GetRackConfiguredReloadTime(rack, bdata)
	if not ACE.IsEnt(rack) or rack:GetClass() ~= "acf_rack" then return 1 end

	local reload
	if istable(bdata) then
		reload = ACE.GetRackValue(bdata, "reloadspeed") or ACE.GetGunValue(bdata.Id, "reloadspeed")
	end
	if reload == nil then reload = ACE.GetRackValue(rack.Id, "magreload") end

	reload = tonumber(reload) or 1
	return reload > 0 and reload or 1
	end

-- Select by final gun price so each round retains its own configured cadence.
local function resolveGunPricingCandidate(gun)
	if not ACE.IsEnt(gun) then return end

	local best
	for _, crate in pairs(gun.AmmoLink or {}) do
		if ACE.IsEnt(crate) and istable(crate.BulletData) then
			local round = ACE.Points.RoundFromBullet(crate.BulletData)
			if round then
				local rate = ACE.Points.GunSustainedRps(gun, crate.BulletData, crate)
				local score = ACE.Points.BaseRoundCost(round)
				local candidate = {
					Round = round,
					Rate = rate,
					RoundScore = score,
					FinalScore = ACE.Points.GunCost(rate, score),
					SourceIndex = crate:EntIndex(),
				}
				if ACE.Points.IsBetterCandidate(candidate, best) then best = candidate end
			end
		end
	end
	return best
end

-- Resolve the complete rack configuration with the highest final rack price.
local function resolveRackPricingCandidate(rack)
	if not ACE.IsEnt(rack) then return end

	local best
	for _, crate in pairs(rack.AmmoLink or {}) do
		if ACE.IsEnt(crate) and istable(crate.BulletData) then
			local round = ACE.Points.RoundFromBullet(crate.BulletData)
			if round then
				local reload = ACE.GetRackConfiguredReloadTime(rack, crate.BulletData)
				local rate = ACE.Points.RackRate(reload, rack.MaxMissile)
				local baseRoundCost = ACE.Points.BaseRoundCost(round, true)
				local roundScore = baseRoundCost
				local guidance = ACE.Points.RackGuidanceMul(round)
				local candidate = {
					Round = round,
					Rate = rate,
					RoundScore = roundScore,
					BaseRoundCost = baseRoundCost,
					FinalScore = ACE.Points.RackCostFromRate(rate, roundScore, baseRoundCost, rack.MaxMissile, guidance),
					SourceIndex = crate:EntIndex(),
				}

				if ACE.Points.IsBetterCandidate(candidate, best) then best = candidate end
			end
		end
	end

	return best
end

local function resolveWeaponPricingInputs(ent)
	if not ACE.IsEnt(ent) then return end

	local class = ent:GetClass()
	if class ~= "acf_gun" and class ~= "acf_rack" then return end

	local isRack = class == "acf_rack"
	local candidate
	if isRack then
		candidate = resolveRackPricingCandidate(ent)
	else
		candidate = resolveGunPricingCandidate(ent)
	end
	local round = candidate and candidate.Round
	local rate = candidate and candidate.Rate or 0
	local baseRoundCost = round and ACE.Points.BaseRoundCost(round, isRack) or 0
	-- Cost follows performance: bore length moves penetration through the
	-- muzzle-velocity law, so a gun's rounds are priced at THIS gun's velocity
	-- modifier rather than the crate's shared base data. The modifier is
	-- exactly 1 at pivot length, leaving legacy-spec gun costs unchanged, and
	-- it is per-gun — one crate feeding guns of different lengths prices each
	-- by its own performance. Racks have no scalable bore and stay flat.
	if not isRack then
		baseRoundCost = baseRoundCost * (tonumber(ent.MuzVelMod) or 1)
	end
	local roundScore = baseRoundCost
	local guidance = isRack and ACE.Points.RackGuidanceMul(round) or 1
	local points, baseRoundCostPoints, rackRawPoints
	if isRack then
		points, baseRoundCostPoints, rackRawPoints = ACE.Points.RackCostFromRate(
			rate, roundScore, baseRoundCost, ent.MaxMissile, guidance)
	else
		points, baseRoundCostPoints = ACE.Points.GunCost(rate, baseRoundCost), 0
	end
	local model = ACE.PointsModel or {}
	local firepowerScale = (tonumber(isRack and model.kRack or model.kGun) or 0) * (tonumber(model.Scale) or 0)
	-- BaseRoundCostPoints includes every ready tube; DeliveryPoints is the floored delivery term.
	local rawPoints = rackRawPoints or ACE.Points.FireRateMul(rate) * roundScore * firepowerScale
	local rateFloor = ACE.Points.RateFloor and ACE.Points.RateFloor() or 0
	-- Compare against the FLOORED rate's raw product, not the true rate's -- otherwise every
	-- floor-affected weapon falsely reads as having hit the flat weapon minimum instead.
	local flooredRate = (rateFloor > 0) and math.max(rate, rateFloor) or rate
	local flooredRawPoints = rackRawPoints or ACE.Points.FireRateMul(flooredRate) * roundScore * firepowerScale
	local minimumApplied = points > flooredRawPoints + 0.01

	return {
		Points = points,
		Rate = rate,
		RateMultiplier = not isRack and ACE.Points.FireRateMul(rate) or nil,
		BaseRoundCost = baseRoundCost,
		FirepowerScale = firepowerScale,
		RawPoints = rawPoints,
		BaseRoundCostPoints = baseRoundCostPoints,
		DeliveryPoints = points - baseRoundCostPoints,
		IsRack = isRack,
		GuidanceMultiplier = guidance,
		MinimumApplied = minimumApplied,
		-- Distinct from MinimumApplied: this is the delivery-rate floor, not the flat weapon
		-- minimum, and can engage on builds pricing well above the flat floor. Mutually
		-- exclusive with MinimumApplied so a build shows exactly one accurate notice.
		RateFloorApplied = not minimumApplied and rate > 0 and rate < rateFloor,
		RateFloorSeconds = rateFloor > 0 and (1.0 / rateFloor) or 0,
		RoundType = round and round.Type,
		Round = round
	}
end

function ACE.GetGunFirepowerPointsFor(ent, _)
	local readout = resolveWeaponPricingInputs(ent)
	return readout and readout.Points or 0
end

function ACE.GetGunFirepowerPoints(ent)
	return ACE.GetGunFirepowerPointsFor(ent, nil)
end

function ACE.GetGunFirepowerReadout(ent, _)
	return resolveWeaponPricingInputs(ent)
end

--- Formats the most expensive linked weapon configuration.
-- @param readout table Weapon pricing inputs.
-- @param menuFormat boolean Use the compact menu format.
-- @return string Pricing explanation, or nil for an invalid readout.
function ACE.GetGunFirepowerPricingLine(readout, menuFormat)
	if not istable(readout) then return end
	if not readout.Rate or not readout.BaseRoundCost then return end

	if not menuFormat then
		if readout.IsRack then
			return string.format("Rack delivery: %s pts + %s ready-missile pts = %s pts (includes %.2fx guidance)",
				string.Comma(math.Round(readout.DeliveryPoints)),
				string.Comma(math.Round(readout.BaseRoundCostPoints)),
				string.Comma(math.Round(readout.Points)), readout.GuidanceMultiplier or 1)
		end

		return string.format("%.3f/s (%.2fx rate) x %s base x %.4f scale = %s pts",
			readout.Rate,
			readout.RateMultiplier,
			string.Comma(math.Round(readout.BaseRoundCost)),
			readout.FirepowerScale,
			string.Comma(math.Round(readout.RawPoints)))
	end

	if readout.IsRack then
		return string.format("%.1f rpm / 60; %s delivery pts + %s ready-missile pts (includes %.2fx guidance)",
			readout.Rate * 60,
			string.Comma(math.Round(readout.DeliveryPoints)),
			string.Comma(math.Round(readout.BaseRoundCostPoints)), readout.GuidanceMultiplier or 1)
	end

	return string.format("%.1f rpm (%.2fx rate) x %.1f base x %.1f scale",
		readout.Rate * 60,
		readout.RateMultiplier,
		readout.BaseRoundCost,
		readout.FirepowerScale)
end

-- Tells a player when their weapon priced off the delivery-rate floor instead of its true,
-- slower rate -- distinct from the flat weapon minimum, and can fire well above it.
function ACE.GetRateFloorLine(readout, menuFormat)
	if not istable(readout) or not readout.RateFloorApplied then return end

	if not menuFormat then
		return string.format("Slow-Fire Floor Applied: rate priced at 1 round / %.0fs (true rate %.3f/s)",
			readout.RateFloorSeconds or 0, readout.Rate or 0)
	end

	return string.format("Slow-Fire Floor Applied: rate priced at %.1f rpm (true rate %.1f rpm)",
		(readout.RateFloorSeconds or 0) > 0 and (60 / readout.RateFloorSeconds) or 0,
		(readout.Rate or 0) * 60)
end

--- Formats the dimensions and warhead multiplier used by the points model.
-- @param round table Converted round configuration.
-- @param _ boolean Reserved compact-format argument.
-- @param unguided boolean Omit guidance when it is shown on the rack's total-price line.
-- @return string Shell length and warhead pricing explanation.
function ACE.GetRoundLethalityLine(round, _, unguided)
	if not istable(round) then return nil end

	local line = string.format("%s (%.1f cm projectile + %.1f cm propellant) x %.2f warhead",
		round.Type or "Round", round.ProjLength or 0, round.PropLength or 0, ACE.Points.WarheadMul(round))
	local guid = unguided and 1.0 or ACE.Points.GuidanceMul(round)
	if guid ~= 1.0 then line = line .. string.format(" x %.1f guidance", guid) end

	return line
end

-- Extract HE filler mass from bullet data.
function ACE.GetAmmoBlastMass(bdata)
	if not bdata then return 0 end
	return tonumber(bdata.BoomFillerMass) or tonumber(bdata.FillerMass) or 0
end

-- Resolve maximum penetration from bullet data.
function ACE.GetAmmoMaxPen(bdata)
	if not bdata then return 0 end

	local maxPen = tonumber(bdata.MaxPen) or 0
	if bdata.MaxPen2 then
		maxPen = math.max(maxPen, tonumber(bdata.MaxPen2) or 0)
	end
	if maxPen > 0 then return maxPen end

	local rtype = bdata.Type
	local round = rtype and ACE and ACE.RoundTypes and ACE.RoundTypes[rtype]
	if round and round.getDisplayData then
		local ok, display = pcall(round.getDisplayData, bdata)
		if ok and istable(display) then
			maxPen = math.max(maxPen, display.MaxPen or 0, display.MaxPen2 or 0)
		end
	end
	if maxPen > 0 then return maxPen end

	local filler  = bdata.BoomFillerMass or bdata.FillerMass or 0
	local hePower = ACE and ACE.HEPower or 0
	local blastDiv = ACE and ACE.HEBlastPenetration or 0
	if filler <= 0 or hePower <= 0 or blastDiv <= 0 then return 0 end

	return (filler * hePower) / blastDiv
end

-- Link anchor of a weapon with no CFW contraption of its own: the valid linked crate with the
-- lowest EntIndex that has a contraption. Exactly one contraption adopts (and bills) such a
-- weapon, independently of the order in which crates were linked.
function ACE.GetWeaponAnchorContraption(weapon)
	if not ACE.IsEnt(weapon) then return end

	local anchor
	local anchorIndex

	for _, crate in pairs(weapon.AmmoLink or {}) do
		if ACE.IsEnt(crate) then
			local con = ACE.GetContraptionFromEntity(crate)
			if con then
				local crateIndex = crate:EntIndex()
				if not anchorIndex or crateIndex < anchorIndex then
					anchor = con
					anchorIndex = crateIndex
				end
			end
		end
	end

	return anchor
end

-- Collect entities belonging to a contraption. BILLING RULE: every entity prices in exactly
-- ONE contraption -- its own. The one exception: a gun/rack with no contraption of its own
-- (parent-only builds) is adopted by its link anchor's contraption (above). This keeps
-- link-only weapons priced without double-billing: a weapon reachable from two fragments
-- (its own turret + the hull holding its crates) must bill to exactly one contraption, not both.
-- Do NOT walk the AmmoLink/Master graph outward to gather members -- that reaches such a weapon
-- from both fragments and prices it in each, inflating Firepower and Engine totals.
function ACE.GetContraptionEntities(con, fallbackEnt)
	local ents = {}
	local visited = {}

	local function add(ent)
		if not ACE.IsEnt(ent) then return end
		if visited[ent] then return end

		visited[ent] = true
		ents[#ents + 1] = ent
	end

	if con and con.ents then
		for ent in pairs(con.ents) do
			add(ent)
		end

		local members = #ents
		for i = 1, members do
			local cur = ents[i]
			if cur:GetClass() == "acf_ammo" and istable(cur.Master) then
				for _, weapon in pairs(cur.Master) do
					if ACE.IsEnt(weapon) and not visited[weapon]
						and not ACE.GetContraptionFromEntity(weapon)
						and ACE.GetWeaponAnchorContraption(weapon) == con then
						add(weapon)
					end
				end
			end
		end
	end

	if #ents == 0 and ACE.IsEnt(fallbackEnt) then
		add(fallbackEnt)
	end

	table.sort(ents, function(a, b)
		return a:EntIndex() < b:EntIndex()
	end)

	return ents
end

-- ============================================================
-- ACE parsing/get helpers
-- ============================================================

-- Resolve a contraption wrapper for an entity.
function ACE.GetContraptionFromEntity(ent)
	if not ACE.IsEnt(ent) or not ent.CFW_GetContraption then return end
	local con = ent:CFW_GetContraption()
	if not con or not con.ents or table.IsEmpty(con.ents) then return end
	return con
end

-- Resolve contraption owner for messages.
function ACE.GetContraptionOwner(con)
	if not con then return nil end
	local base = con.GetACEBaseplate and con:GetACEBaseplate()
	if not ACE.IsEnt(base) or not base.CPPIGetOwner then return nil end
	local owner = base:CPPIGetOwner()
	return ACE.IsEnt(owner) and owner or nil
end

-- Safely format an owner name.
function ACE.GetOwnerName(owner)
	return ACE.IsEnt(owner) and owner:Nick() or "Unknown"
end

-- Armor and firepower are priced by their dedicated passes; ammo is free. Remaining
-- component ACEPoints values are treated as electronics tiers and scaled with the model.
function ACE.GetEntPoints(ent)
	if not ACE.IsEnt(ent) then return 0 end

	local class = ent:GetClass()
	if (ACE.ArmorClasses and ACE.ArmorClasses[class])
		or class == "acf_fueltank"
		or class == "acf_ammo"
		or class == "acf_gun"
		or class == "acf_rack" then
		return 0
	end

	if class == "acf_engine" then
		return ACE.Points.EngineCost((tonumber(ent.peakkw) or 0) / 0.7457, ent.FuelType)
	end

	if class == "ace_crewseat_gunner" or class == "ace_crewseat_loader"
		or class == "ace_crewseat_driver" then
		return ACE.GetCrewSeatPointCost(ent)
	end

	if class == "ace_explosive" or class == "ace_explosive_prebuilt"
		or class == "ace_bomb_satchel" or class == "ace_bomb_aerial"
		or class == "ace_bomb_barrel" then
		return ACE.Points.ChargeEntCost(ent)
	end

	local scale = (ACE.PointsModel and ACE.PointsModel.Scale) or 1
	return (tonumber(ent.ACEPoints) or 0) * scale
end

if CLIENT then
	function ACE.ScreenShake(pos, amplitude, frequency, duration, radius, airshake)
		amplitude = min(amplitude, 200)
		frequency = Clamp(frequency, 5, 40)
		duration = min(duration, 5)

		util.ScreenShake(pos, amplitude, frequency, duration, radius, airshake)
	end
end

--- Gets the cached world coordinate bounds.
-- Large-map binaries expose the coordinate space through
-- MIN_COORD_FLOAT/MAX_COORD_FLOAT (the convention ACF-3 reads); on vanilla
-- the map model bounds are the best available answer.
-- @return table World bounds with min and max Vector fields.
function ACE.GetWorldBounds()
	if not ACE.WorldBounds then
		if MIN_COORD_FLOAT and MAX_COORD_FLOAT then
			ACE.WorldBounds = {
				min = Vector( MIN_COORD_FLOAT, MIN_COORD_FLOAT, MIN_COORD_FLOAT ),
				max = Vector( MAX_COORD_FLOAT, MAX_COORD_FLOAT, MAX_COORD_FLOAT )
			}
		else
			local min, max = game.GetWorld():GetModelBounds()
			ACE.WorldBounds = {min = min, max = max}
		end
	end
	return ACE.WorldBounds
end

hook.Add( "InitPostEntity", "ACE.CacheWorldBounds", function()
	ACE.GetWorldBounds()
end )

ACE.LargeWorldMode = ACE.LargeWorldMode or {
	Disabled = 0,
	Auto = 1,
	Forced = 2
}
local StockCoordinateLimit = math.pow(2, 14)


--- Returns whether the current Lua state has extended coordinate bounds.
-- This only reports the coordinate capability; it does not imply that the
-- large-world gameplay profile should be active.
-- @return boolean True when MAX_COORD_FLOAT exceeds the stock coordinate limit.
function ACE.HasExtendedCoordinateSpace()
	return (MAX_COORD_FLOAT or StockCoordinateLimit) > StockCoordinateLimit
end

--- Returns the configured large-world gameplay mode.
-- 0 disables the profile, 1 enables it automatically with extended coordinates,
-- and 2 forces it on for testing.
-- @return number Large-world mode enum value.
function ACE.GetLargeWorldMode()
	if CLIENT then
		return GetGlobal2Int("ACE.LargeWorldMode", ACE.LargeWorldMode.Auto)
	end

	local mode = GetConVar("ace_largeworld_mode")
	if not mode then return ACE.LargeWorldMode.Auto end

	return math.floor(math.Clamp(mode:GetFloat(), ACE.LargeWorldMode.Disabled, ACE.LargeWorldMode.Forced))
end

--- Returns whether large-world gameplay tuning is active.
-- Coordinate compatibility is independent of this gameplay profile.
-- @return boolean True when large-world gameplay tuning should be used.
function ACE.IsLargeWorldActive()
	if CLIENT then
		local mode = ACE.GetLargeWorldMode()
		local automatic = mode ~= ACE.LargeWorldMode.Disabled and ACE.HasExtendedCoordinateSpace()
		return GetGlobal2Bool("ACE.LargeWorldActive", mode == ACE.LargeWorldMode.Forced or automatic)
	end

	if ACE.LargeWorldActive ~= nil then return ACE.LargeWorldActive end

	local mode = ACE.GetLargeWorldMode()
	if mode == ACE.LargeWorldMode.Forced then return true end
	if mode == ACE.LargeWorldMode.Disabled then return false end

	return ACE.HasExtendedCoordinateSpace()
end
