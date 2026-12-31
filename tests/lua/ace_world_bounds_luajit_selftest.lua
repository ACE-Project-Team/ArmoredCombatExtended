local root = assert(arg[1], "usage: ace_world_bounds_luajit_selftest.lua <ACE repo>")
root = root:gsub("\\\\", "/"):gsub("/$", "")

local source = assert(io.open(root .. "/lua/ace/shared/sh_ace_functions.lua", "r")):read("*a")
local start = assert(source:find("function ACE.GetWorldBounds", 1, true))
local finish = assert(source:find("hook.Add( \"InitPostEntity\", \"ACE.CacheWorldBounds\"", start, true))
local chunk = assert(loadstring(source:sub(start, finish - 1)))

ACE = {}

function Vector(x, y, z)
	return {x = x, y = y, z = z}
end

local GMXCoordinateLimit = 8589934592
MIN_COORD_FLOAT = -GMXCoordinateLimit
MAX_COORD_FLOAT = GMXCoordinateLimit

chunk()

local bounds = ACE.GetWorldBounds()
assert(bounds.min.x == MIN_COORD_FLOAT)
assert(bounds.min.y == MIN_COORD_FLOAT)
assert(bounds.min.z == MIN_COORD_FLOAT)
assert(bounds.max.x == MAX_COORD_FLOAT)
assert(bounds.max.y == MAX_COORD_FLOAT)
assert(bounds.max.z == MAX_COORD_FLOAT)
assert(ACE.GetWorldBounds() == bounds)

MIN_COORD_FLOAT = nil
MAX_COORD_FLOAT = nil
ACE.WorldBounds = nil

local modelMin = {x = -12000, y = -11000, z = -10000}
local modelMax = {x = 12000, y = 11000, z = 10000}
game = {
	GetWorld = function()
		return {
			GetModelBounds = function()
				return modelMin, modelMax
			end,
		}
	end,
}

bounds = ACE.GetWorldBounds()
assert(bounds.min == modelMin)
assert(bounds.max == modelMax)

print("ACE world bounds LuaJIT self-test: PASS")
