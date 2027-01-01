-- Saved and old Primitive dupes must come back with the armor they were saved with.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

-- Stands in for ACE.Activate, which needs real physics: a recalculation sets Area to 100.
function ACE.Activate(ent)
	local state = ACE.GetEntityState(ent, true)
	state.Area, state.Armour, state.MaxArmour, state.Health, state.MaxHealth = 100, 50, 50, 20, 20
	state.PhysObj = ent.Phys
	state.Mass = ent.Phys:GetMass()
end

local function newPrimitive()
	local phys = { Mass = 100 }
	function phys:GetMass() return self.Mass end
	function phys:IsValid() return true end

	local ent = { IsPrimitive = true, Phys = phys }
	function ent:IsValid() return true end
	function ent:GetPhysicsObject() return self.Phys end
	function ent:GetCollisionGroup() return 0 end
	function ent:SetCollisionGroup() end
	function ent:CFW_GetContraption() return nil end
	return ent
end

local function paste(index, ent, saved)
	Env.fire("AdvDupe_FinishPasting", { {
		CreatedEntities = { [index] = ent },
		EntityList = { [index] = saved },
	} })
end

local function rebuild(ent)
	Env.fire("Primitive_PreRebuildPhysics", ent)
	Env.fire("Primitive_PostRebuildPhysics", ent, { mass = 100 })
	ACE.PrimitivePropertiesApplied(ent)
end

-- An old dupe that only saved material settings
local legacy = newPrimitive()
paste(1, legacy, { EntityMods = { acfsettings = { Material = "Alum", Ductility = 80 } } })
assert(legacy.ACE and legacy.ACE.Material == "Alum", "old dupe lost its material")
assert(legacy.ACE.Ductility == 0.8, "old dupe lost its ductility")

-- A current dupe that saved its full armor state
local modern = newPrimitive()
local saved = { Area = 200, Armour = 60, MaxArmour = 80, Health = 25, MaxHealth = 40, Material = "Ti", Ductility = 0.2 }
paste(2, modern, { ACF = saved })
assert(modern.ACE and modern.ACE.Armour == saved.Armour, "dupe lost its armor")
assert(modern.ACE.Area == saved.Area, "dupe lost its armor area")
assert(modern.ACE.Material == saved.Material, "dupe lost its material")
assert(modern.ACE.Ductility == saved.Ductility, "dupe lost its ductility")

-- Reshaping a Primitive recalculates its armor instead of keeping the old shape's
local reshaped = newPrimitive()
reshaped.ACE = { Area = 5, Armour = 2, MaxArmour = 2, Health = 1, MaxHealth = 1 }
rebuild(reshaped)
assert(reshaped.ACE.Area == 100, "reshaped Primitive kept stale armor")

-- AdvDupe can finish after Primitive has already rebuilt; the old dupe's settings still apply
local late = newPrimitive()
rebuild(late)
paste(3, late, { EntityMods = { acfsettings = { Material = "RHA", Ductility = -40 } } })
assert(late.ACE.Material == "RHA", "late paste lost its material")
assert(late.ACE.Ductility == -0.4, "late paste lost its ductility")

print("ACE Primitive armor LuaJIT self-test: PASS")
