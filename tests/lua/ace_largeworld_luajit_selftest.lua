local root = assert(arg[1], "usage: ace_largeworld_luajit_selftest.lua <ACE repo>")
root = root:gsub("\\\\", "/"):gsub("/$", "")

local function loadModeChunk()
	local source = assert(io.open(root .. "/lua/ace/shared/sh_ace_functions.lua", "r")):read("*a")
	local start = assert(source:find("ACE.LargeWorldMode =", 1, true))
	local chunk = assert(loadstring(source:sub(start)))
	chunk()
end

math.Clamp = math.Clamp or function(value, min, max)
	if value < min then return min end
	if value > max then return max end
	return value
end

local convarValue = 1
function GetConVar(name)
	assert(name == "ace_largeworld_mode")
	return {
		GetFloat = function()
			return convarValue
		end,
	}
end

ACE = {}
MAX_COORD_FLOAT = 8589934592
loadModeChunk()

assert(ACE.HasExtendedCoordinateSpace())
assert(ACE.IsLargeWorldActive())

convarValue = 0
assert(not ACE.IsLargeWorldActive())

convarValue = 2
MAX_COORD_FLOAT = math.pow(2, 14)
assert(not ACE.HasExtendedCoordinateSpace())
assert(ACE.IsLargeWorldActive())

convarValue = 1
assert(not ACE.IsLargeWorldActive())

-- Getter override resolution.
function AddCSLuaFile() end

ACE = {
	Weapons = {
		Guns = {
			TestMissile = {
				gunclass = "TestClass",
				weight = 100,
				largeworld = {
					burntime = 8,
					irccm = false,
				},
				round = {
					thrust = 10,
					burntime = 4,
					boostertime = 0.5,
					irccm = true,
					largeworld = {
						thrust = 20,
						boostertime = 0,
					},
				},
			},
		},
		Racks = {
			TestRack = {
				gunclass = "TestRackClass",
				inaccuracy = 1,
				largeworld = {
					inaccuracy = 0.5,
				},
			},
		},
	},
	Classes = {
		GunClass = {
			TestClass = {
				turnrate = 30,
				largeworld = {
					turnrate = 45,
					weight = 200,
				},
			},
		},
		Rack = {
			TestRackClass = {
				reloadtime = 10,
				largeworld = {
					inaccuracy = 2,
				},
			},
		},
	},
}

local largeWorldActive = false
function ACE.IsLargeWorldActive()
	return largeWorldActive
end

assert(loadfile(root .. "/lua/ace/shared/sh_acfm_getters.lua"))()

assert(ACE.GetGunValue("TestMissile", "thrust") == 10)
assert(ACE.GetGunValue("TestMissile", "burntime") == 4)
assert(ACE.GetGunValue("TestMissile", "boostertime") == 0.5)
assert(ACE.GetGunValue("TestMissile", "turnrate") == 30)
assert(ACE.GetGunValue("TestMissile", "weight") == 100)
assert(ACE.GetGunValue("TestMissile", "irccm") == true)
assert(ACE.GetRackValue("TestRack", "inaccuracy") == 1)
assert(ACE.GetRackValue("TestRack", "reloadtime") == 10)
assert(ACE.GetLargeWorldValue({spread = 1, largeworld = {spread = 0.5}}, "spread") == 1)

largeWorldActive = true

assert(ACE.GetGunValue("TestMissile", "thrust") == 20)
assert(ACE.GetGunValue("TestMissile", "burntime") == 8)
assert(ACE.GetGunValue("TestMissile", "boostertime") == 0)
assert(ACE.GetGunValue("TestMissile", "turnrate") == 45)
assert(ACE.GetGunValue("TestMissile", "weight") == 200)
assert(ACE.GetGunValue("TestMissile", "irccm") == false)
assert(ACE.GetRackValue("TestRack", "inaccuracy") == 0.5)
assert(ACE.GetRackValue("TestRack", "reloadtime") == 10)
assert(ACE.GetLargeWorldValue({spread = 1, largeworld = {spread = 0.5}}, "spread") == 0.5)

print("ACE large-world LuaJIT self-test: PASS")
