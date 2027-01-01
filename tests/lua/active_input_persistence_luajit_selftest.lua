-- Turning a part off (engine, radar...) sticks until it's turned back on, wire wins while
-- wired, and illegal parts can't be active.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

local function check(actual, expected, label)
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end

local ent = { Legal = true, Inputs = { Active = {} }, IsValid = function() return true end }
local input = ent.Inputs.Active

check(ACE.GetDefaultActiveInputState(ent), true, "an unwired part starts on")
ACE.SetDefaultActiveInputState(ent, 0)
check(ACE.GetDefaultActiveInputState(ent), false, "turning an unwired part off sticks")
ACE.SetDefaultActiveInputState(ent, 1)
check(ACE.GetDefaultActiveInputState(ent), true, "turning it back on sticks")

input.Src = {}
input.Value = 0
ACE.SetDefaultActiveInputState(ent, 1)
check(ACE.GetDefaultActiveInputState(ent), false, "a wired part follows its wire")
input.Src = nil
check(ACE.GetDefaultActiveInputState(ent), true, "unwiring brings back the stored state")

ent.Legal = false
check(ACE.GetDefaultActiveInputState(ent), false, "an illegal part is off")
ent.Legal = true
check(ACE.GetDefaultActiveInputState(ent), true, "a part that becomes legal again comes back on")

print("ACF Active persistence self-test: PASS")
