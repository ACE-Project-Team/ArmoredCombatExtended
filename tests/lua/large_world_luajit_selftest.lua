-- Large-map settings must be usable: a value of the wrong kind errors when the part is used,
-- and only on large maps, where the native tests don't run.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

local Broken, Checked = {}, 0

local function check(Id, Def)
	for Key, Value in pairs(istable(Def.largeworld) and Def.largeworld or {}) do
		local Normal = Def[Key]
		Checked = Checked + 1
		if Value ~= Value or (Normal ~= nil and type(Value) ~= type(Normal)) then
			Broken[#Broken + 1] = tostring(Id) .. "." .. tostring(Key)
		end
	end
end

for _, Group in ipairs({ ACE.Weapons, ACE.Classes }) do
	for _, Registry in pairs(Group) do
		for Id, Def in pairs(istable(Registry) and Registry or {}) do
			if istable(Def) then
				check(Id, Def)
				if istable(Def.round) then check(Id, Def.round) end
			end
		end
	end
end

assert(#Broken == 0, "unusable large-map values: " .. table.concat(Broken, ", "))

print("large-map settings self-test passed (" .. Checked .. " values)")
