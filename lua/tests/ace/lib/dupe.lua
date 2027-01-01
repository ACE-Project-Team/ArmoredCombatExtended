-- Helpers shared by the ACE native tests. Not a test file: it has no cases.

local Lib = {}

-- Every server Lua error since the test server started, ACE's or not. Errors caught by pcall
-- aren't counted. Tests note the count before acting and check nothing new appeared.
ACE_TestErrors = ACE_TestErrors or {}
hook.Add("OnLuaError", "ACE_TestErrorWatch", function(Message)
	ACE_TestErrors[#ACE_TestErrors + 1] = tostring(Message)
end)

function Lib.errorMark()
	return #ACE_TestErrors
end

--- The errors logged since Mark, joined into one line ("" if none).
function Lib.errorsSince(Mark)
	local Found = {}
	for Index = Mark + 1, #ACE_TestErrors do Found[#Found + 1] = ACE_TestErrors[Index] end
	return table.concat(Found, " | ")
end

-- The test server has no players or prop protection addon; stand in for the owner methods
-- the factories call, without touching any method that already exists.
Lib.OWNER_SHIMS = {
	CPPISetOwner = function(Ent, Owner) Ent._TestCPPIOwner = Owner end,
	CPPIGetOwner = function(Ent) return Ent._TestCPPIOwner end,
	UniqueID = function(Ent) return "ACE_TEST_" .. Ent:EntIndex() end,
	CheckLimit = function() return true end,
	AddCount = function() end,
	AddCleanup = function() end,
	GetInfo = function() return "0" end,
	GetInfoNum = function(_, _, Default) return Default or 0 end,
	Nick = function() return "ACE test owner" end,
	SteamID64 = function() return "0" end,
}

function Lib.sortedKeys(Registry)
	local Keys = {}
	for Key in pairs(Registry or {}) do Keys[#Keys + 1] = Key end
	table.sort(Keys, function(A, B) return tostring(A) < tostring(B) end)
	return Keys
end

-- The preferred ID if it still exists, else the first ID (by name) that passes Accept.
function Lib.pick(Registry, Preferred, Accept)
	Accept = Accept or function() return true end
	if Registry[Preferred] and Accept(Registry[Preferred], Preferred) then return Preferred end
	for _, Id in ipairs(Lib.sortedKeys(Registry)) do
		if Accept(Registry[Id], Id) then return Id end
	end
end

function Lib.contains(List, Value)
	for _, Item in pairs(List or {}) do
		if Item == Value then return true end
	end
	return false
end

-- Makes an entity from saved dupe fields, the way a paste does.
function Lib.paste(State, Class, Fields)
	local Registered = duplicator.FindEntityClass(Class)
	expect(Registered).to.exist()

	Fields.Pos = Fields.Pos or Vector(#State.Entities * 48, 0, 64)
	Fields.Angle = Fields.Angle or Angle(0, 0, 0)
	local Args = {}
	for Index, Name in ipairs(Registered.Args or {}) do
		-- "Data" means the whole saved entry, as in GMod's duplicator
		if Name == "Data" then Args[Index] = Fields else Args[Index] = Fields[Name] end
	end

	local Ent = Registered.Func(State.Owner, unpack(Args, 1, #(Registered.Args or {})))
	if IsValid(Ent) then State.Entities[#State.Entities + 1] = Ent end
	return Ent
end

function Lib.fuelTankSize()
	return Lib.pick(ACE.Weapons.FuelTanksSize, "Tank_4x4x2")
end

-- A missile with its own rack, an ammo type it can carry, and a guidance and fuse it accepts.
function Lib.missileLoadout()
	local Blacklist = ACE.AmmoBlacklist or {}
	local function roundFor(Gun)
		for _, RoundType in ipairs({ "HEAT", "HE" }) do
			if not Lib.contains(Blacklist[RoundType], Gun.gunclass) and not Lib.contains(Gun.ammoBlacklist, RoundType) then
				return RoundType
			end
		end
	end

	local Id = Lib.pick(ACE.Weapons.Guns, "BGM-71E ASM", function(Gun)
		return Gun.rack and ACE.Weapons.Racks[Gun.rack] and istable(Gun.guidance) and istable(Gun.fuses)
			and roundFor(Gun) ~= nil
	end)
	if not Id then return end

	local Gun = ACE.Weapons.Guns[Id]
	return {
		Missile = Id,
		Rack = Gun.rack,
		RoundType = roundFor(Gun),
		Guidance = Lib.contains(Gun.guidance, "Wire") and "Wire" or Gun.guidance[1],
		Fuse = Lib.contains(Gun.fuses, "Contact") and "Contact" or Gun.fuses[1],
	}
end

--- A cannon (preferring the 75mm) and an id for its ammo crate.
function Lib.cannon()
	local Gun = Lib.pick(ACE.Weapons.Guns, "75mmC", function(Def)
		return Def.ent == "acf_gun" and Def.gunclass == "C"
	end)
	return Gun, Lib.pick(ACE.Weapons.Ammo, "Shell75mm")
end

--- A small working tank at Origin, aimed along +X and welded into one contraption:
-- hull, cannon with AP ammo, engine with fuel, and a missile rack with missile ammo.
function Lib.tank(State, Origin)
	local Parts = {}
	local GunId, CrateId = Lib.cannon()
	local EngineId = Lib.pick(ACE.Weapons.Engines, "0.8L-I2", function(Engine)
		return Engine.fuel == "Petrol" or Engine.fuel == "Diesel" or Engine.fuel == "Multifuel"
	end)
	local FuelType = EngineId and ACE.Weapons.Engines[EngineId].fuel == "Petrol" and "Petrol" or "Diesel"
	local Size = Lib.fuelTankSize()
	local Loadout = Lib.missileLoadout()

	Parts.Hull = Lib.prop(State, Origin - Vector(200, 0, 0))
	Parts.Gun = Lib.paste(State, "acf_gun", { Id = GunId, Pos = Origin })
	Parts.Ammo = Lib.paste(State, "acf_ammo", {
		Id = CrateId, Pos = Origin - Vector(90, 0, 0), RoundId = GunId, RoundType = "AP",
		RoundPropellant = 99, RoundProjectile = 99,
	})
	Parts.Engine = Lib.paste(State, "acf_engine", { Id = EngineId, Pos = Origin - Vector(150, 60, 0) })
	Parts.Fuel = Lib.paste(State, "acf_fueltank", {
		Id = Size, SizeId = Size, FuelType = FuelType, Shape = "Box", Pos = Origin - Vector(150, -60, 0),
	})
	if Loadout then
		Parts.Rack = Lib.paste(State, "acf_rack", { Id = Loadout.Rack, Pos = Origin - Vector(60, 0, 60) })
		Parts.MissileAmmo = Lib.paste(State, "acf_ammo", {
			Id = "125:25:25", Pos = Origin - Vector(150, 0, 60), RoundId = Loadout.Missile,
			RoundType = Loadout.RoundType, RoundPropellant = 10, RoundProjectile = 15,
			RoundData5 = 10, RoundData6 = 60, RoundData7 = Loadout.Guidance, RoundData8 = Loadout.Fuse,
		})
	end

	for Name, Ent in pairs(Parts) do
		expect(IsValid(Ent)).to.beTrue()
		if not IsValid(Ent) then error("tank part " .. Name .. " failed to spawn", 0) end
		Lib.freeze(Ent)
		if Ent ~= Parts.Hull then constraint.Weld(Parts.Hull, Ent, 0, 0, 0, true) end
	end

	Parts.Gun:Link(Parts.Ammo)
	Parts.Engine:Link(Parts.Fuel)
	if Parts.Rack then Parts.Rack:Link(Parts.MissileAmmo) end
	return Parts
end

--- Stops an entity from moving, so physics can't change what a case set up.
function Lib.freeze(Ent)
	local Phys = IsValid(Ent) and Ent:GetPhysicsObject()
	if IsValid(Phys) then Phys:EnableMotion(false) end
	return Ent
end

--- A prop the case owns.
function Lib.prop(State, Pos, Model)
	local Ent = ents.Create("prop_physics")
	Ent:SetModel(Model or "models/props_junk/wood_crate001a.mdl")
	Ent:SetPos(Pos)
	Ent:Spawn()
	State.Entities[#State.Entities + 1] = Ent
	return Lib.freeze(Ent)
end

--- A spot in open air with Length units clear along +X, so map geometry stays out of the way.
function Lib.openSpace(Length)
	local Candidates = {
		Vector(0, 0, 1500), Vector(-2000, 0, 1500), Vector(2000, 2000, 1500),
		Vector(0, -3000, 2500), Vector(0, 0, 4000), Vector(0, 0, 600),
	}
	for _, Origin in ipairs(Candidates) do
		local Clear = util.IsInWorld(Origin)
		for _, Offset in ipairs({ Vector(0, 0, 0), Vector(0, 0, 150), Vector(0, 0, -150) }) do
			local Trace = util.TraceLine({
				start = Origin + Offset - Vector(300, 0, 0),
				endpos = Origin + Offset + Vector(Length, 0, 0),
				mask = MASK_SOLID_BRUSHONLY,
			})
			if Trace.Hit or Trace.StartSolid then Clear = false break end
		end
		if Clear then return Origin end
	end
end

--- Adds a hook that tearDown removes.
function Lib.hook(State, Event, Callback)
	State.Hooks = State.Hooks or {}
	local Name = "ACE_Test_" .. Event .. "_" .. #State.Hooks
	hook.Add(Event, Name, Callback)
	State.Hooks[#State.Hooks + 1] = { Event, Name }
end

-- Sets up an owner for parts and the owner methods the factories call.
function Lib.setUp(State)
	State.Entities = {}
	State.Shimmed = {}
	local Meta = FindMetaTable("Entity")
	for Name, Shim in pairs(Lib.OWNER_SHIMS) do
		if not Meta[Name] then
			Meta[Name] = Shim
			State.Shimmed[#State.Shimmed + 1] = Name
		end
	end

	local Owner = ents.Create("prop_physics")
	Owner:SetModel("models/props_c17/oildrum001.mdl")
	Owner:SetPos(Vector(0, 0, 64))
	Owner:Spawn()
	State.Owner = Owner
	State.Entities[1] = Owner
end

--- Removes everything the case made and the owner methods it added.
function Lib.tearDown(State)
	for _, Hook in ipairs(State.Hooks or {}) do hook.Remove(Hook[1], Hook[2]) end
	for Index = #State.Entities, 1, -1 do
		if IsValid(State.Entities[Index]) then State.Entities[Index]:Remove() end
	end
	local Meta = FindMetaTable("Entity")
	for _, Name in ipairs(State.Shimmed or {}) do Meta[Name] = nil end
end

return Lib
