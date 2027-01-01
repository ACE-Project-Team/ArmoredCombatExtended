-- Guns saved in old dupes must still resolve to a gun, or those tanks paste with the wrong gun.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

-- Ids from before guns became scalable, plus one saved with a custom caliber and length.
local Saved = { "20mmAC", "75mmC", "120mmC", "120mmC@140x55", "120mmAL", "14.5mmATR", "30mmHMG", "40mmGL" }
for Id in pairs(ACE.LegacyGunAliases or {}) do Saved[#Saved + 1] = Id end

local Lost = {}
for _, Id in ipairs(Saved) do
	if not ACE.CheckGun(Id) then Lost[#Lost + 1] = Id end
end
assert(#Lost == 0, "guns from old dupes no longer exist: " .. table.concat(Lost, ", "))

print("old dupe guns self-test passed")
