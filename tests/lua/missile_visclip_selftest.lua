-- A missile tracing through visclipped parts always stops, even facing an endless wall of them.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

local calls = 0
util.TraceLine = function(data)
	calls = calls + 1
	assert(calls < 100000, "the missile trace never stopped")
	-- Every trace hits another clipped part
	return { Entity = { clip = calls }, HitPos = data.endpos }
end
ACE.CheckClips = function() return true end

Env.load("ace/shared/sh_ace_missiletrace.lua")(Vector(), Vector(1000, 0, 0), { "missile" })

print("Missile visclip trace self-test: PASS")
