-- Hidden materials, unknown materials and materials newer than the server's year are refused.
local Env = dofile(arg[1] .. "/tests/lua/gmod_env.lua")(arg[1])

Env.boot()

assert(ACE.IsMaterialAllowed("RHA"), "RHA is refused")
assert(not ACE.IsMaterialAllowed("__no_such_material__"), "an unknown material is allowed")
assert(not ACE.IsMaterialAllowed(nil), "a missing material is allowed")

ACE.Year = ACE.Year or 2023
ACE.ArmorTypes.__TestHidden = { id = "__TestHidden", hidden = true }
ACE.ArmorTypes.__TestFuture = { id = "__TestFuture", year = ACE.Year + 100 }
ACE.ArmorTypes.__TestPast = { id = "__TestPast", year = ACE.Year - 100 }
assert(not ACE.IsMaterialAllowed("__TestHidden"), "a hidden material is allowed")
assert(not ACE.IsMaterialAllowed("__TestFuture"), "a material newer than the server's year is allowed")
assert(ACE.IsMaterialAllowed("__TestPast"), "a material older than the server's year is refused")

print("ACE.IsMaterialAllowed self-test passed")
