-- Body armor must stop something and not everything, and bullets must still hurt people.
-- Runs the real armor, damage and flesh code with small arms rounds.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

-- GMod's damage objects, recording what reaches the victim
function DamageInfo()
	local Info = { Damage = 0 }
	function Info:SetDamage(D) self.Damage = D end
	function Info:GetDamage() return self.Damage end
	setmetatable(Info, { __index = function() return function() end end })
	return Info
end

local function Victim()
	local V = { Taken = {} }
	function V:TakeDamageInfo(Info) self.Taken[#self.Taken + 1] = Info.Damage end
	function V:IsValid() return true end
	function V:IsPlayer() return false end
	function V:IsNPC() return false end
	function V:GetPhysicsObject() return nil end
	function V:GetMaxHealth() return 100 end
	function V:WorldSpaceCenter() return Vector() end
	return V
end

-- Small arms rounds as fired at the muzzle: caliber mm, mass g, velocity m/s, penMul
local Rounds = {
	["9x19"]   = { 9, 8, 360, 2.5 },
	[".338LM"] = { 8.6, 16.2, 915, 1.3 },
}

local function round(name)
	local r = Rounds[name]
	local Caliber = r[1] / 10
	local FrArea = math.pi * (Caliber / 2) ^ 2
	return ACE.Kinetic(r[3] * 39.37, r[2] / 1000, 800), FrArea ^ ACE.PenAreaMod * 1.1 / r[4]
end

local Wearer = { EmitSound = function() end, IsValid = function() return true end }

local function wear(Stack)
	hook.Stored.ACE_GetBodyArmor = { Test = function(_, _, Layers)
		for _, Layer in ipairs(Stack) do
			Layers[#Layers + 1] = { Material = Layer[1], Armour = Layer[2] }
		end
	end }
end

-- Share of N shots the armor stops
local function stopRate(name, Stack)
	wear(Stack)
	local Stopped, N = 0, 2000
	for _ = 1, N do
		local Energy, PenArea = round(name)
		if not ACE.ResolveBodyArmor(Wearer, HITGROUP_CHEST, Energy, PenArea, "AP") then
			Stopped = Stopped + 1
		end
	end
	return Stopped / N
end

-- Extremes only, so balance tuning doesn't trip them
local Helmet = { { "Aramid", 10 } }
local Plate = { { "Cer", 3.5 }, { "Aramid", 4 } }
local helmet = stopRate("9x19", Helmet)
local plate = stopRate(".338LM", Plate)
print(("helmet vs 9x19 stopped %.3f, plate vs .338 stopped %.3f"):format(helmet, plate))
assert(helmet > 0.95, "a helmet no longer stops a pistol round")
assert(plate < 0.1, "a .338 no longer goes through a plate")

local Energy, PenArea = round(".338LM")

-- Armor that only makes sense on props doesn't error on a person
assert(ACE.ResolveArmorLayer(nil, "ERA", 5, Energy, PenArea, 0, "AP"), "prop-only armor errored on a person")

-- Bullets hurt unarmored people
wear({})
local V = Victim()
local Round, FrArea = round("9x19")
ACE.FleshDamage(V, Round, FrArea, nil, HITGROUP_CHEST)
assert(#V.Taken == 1 and V.Taken[1] > 0, "a bullet did no damage to an unarmored person")

V = Victim()
ACE.FleshHit(V, 300, 0, 9, HITGROUP_CHEST)
assert(#V.Taken == 1 and V.Taken[1] > 0, "a wound did no damage")

print("body armor self-test passed")
