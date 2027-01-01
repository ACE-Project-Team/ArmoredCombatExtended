-- A small stand-in for the GMod server so LuaJIT tests can load real ACE files whole.
-- Anything ACE uses that isn't defined here becomes a harmless placeholder, so new
-- features and other addons' APIs don't break these tests.
local Env = {}

local Placeholder
local PlaceholderMeta = {
	__index = function() return Placeholder end,
	__newindex = function() end,
	__call = function() return Placeholder end,
	__add = function() return 0 end,
	__sub = function() return 0 end,
	__mul = function() return 0 end,
	__div = function() return 0 end,
	__mod = function() return 0 end,
	__pow = function() return 0 end,
	__unm = function() return 0 end,
	__concat = function(a, b) return tostring(a) .. tostring(b) end,
	__len = function() return 0 end,
	__tostring = function() return "placeholder" end,
}
Placeholder = setmetatable({}, PlaceholderMeta)
Env.Placeholder = Placeholder

-- Unknown globals: ACE's own names (ACE, ACF, ACE_*, ACF_*) stay nil so "ACE = ACE or {}"
-- builds a real table. ALL_CAPS names with an underscore are GMod enums and get a stable
-- number each.
-- Everything else is a GMod or other-addon API and reads as a placeholder.
local Enums = {}
setmetatable(_G, { __index = function(_, name)
	if type(name) ~= "string" or name:match("^AC[EF]$") or name:match("^AC[EF]_") then return nil end
	if name:match("^[A-Z][A-Z0-9]*_[A-Z0-9_]*$") then
		if not Enums[name] then
			local value = 0
			for index = 1, #name do value = (value * 31 + name:byte(index)) % 1000003 end
			Enums[name] = value + 1000
		end
		return Enums[name]
	end
	return Placeholder
end })

SERVER = true
CLIENT = false
NULL = { valid = false }

hook = { Stored = {} }
function hook.Add(event, name, callback)
	hook.Stored[event] = hook.Stored[event] or {}
	hook.Stored[event][name] = callback
end
function hook.Remove(event, name)
	if hook.Stored[event] then hook.Stored[event][name] = nil end
end
function hook.Run(event, ...)
	for _, callback in pairs(hook.Stored[event] or {}) do
		local a, b, c, d = callback(...)
		if a ~= nil then return a, b, c, d end
	end
end
hook.Call = function(event, _, ...) return hook.Run(event, ...) end
function hook.GetTable() return hook.Stored end

--- Runs every callback on an event, whatever its identifier.
function Env.fire(event, ...)
	for _, callback in pairs(hook.Stored[event] or {}) do callback(...) end
end

IsValid = function(value)
	if type(value) ~= "table" then return false end
	if value.valid == false then return false end
	if type(value.IsValid) == "function" then return value:IsValid() end
	return true
end
isnumber = function(value) return type(value) == "number" end
isstring = function(value) return type(value) == "string" end
istable = function(value) return type(value) == "table" end
isfunction = function(value) return type(value) == "function" end
isbool = function(value) return type(value) == "boolean" end
isentity = function(value) return type(value) == "table" end
tobool = function(value) return value ~= nil and value ~= false and value ~= 0 and value ~= "0" end
Sound = function(path) return path end
Color = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
FindMetaTable = function() return {} end
AddCSLuaFile = function() end
CreateConVar = function(_, default) return Env.convar(default) end
GetConVar = function() return Env.convar(0) end
function Env.convar(default)
	local value = tonumber(default) or 0
	return {
		GetInt = function() return math.floor(value) end,
		GetFloat = function() return value end,
		GetBool = function() return value ~= 0 end,
		GetString = function() return tostring(default or "") end,
	}
end

function math.Clamp(value, minimum, maximum) return math.max(minimum, math.min(maximum, value)) end
function math.Round(value, decimals)
	local scale = 10 ^ (decimals or 0)
	return math.floor(value * scale + 0.5) / scale
end
function math.Rand(low, high) return low + (high - low) * math.random() end

function table.Copy(source)
	if type(source) ~= "table" then return source end
	local copy = {}
	for key, value in pairs(source) do copy[key] = table.Copy(value) end
	return setmetatable(copy, getmetatable(source))
end
function table.Count(source)
	local count = 0
	for _ in pairs(source) do count = count + 1 end
	return count
end
table.Empty = function(source) for key in pairs(source) do source[key] = nil end end
table.HasValue = function(source, value)
	for _, item in pairs(source) do if item == value then return true end end
	return false
end
string.StartWith = function(text, prefix) return text:sub(1, #prefix) == prefix end
string.EndsWith = function(text, suffix) return suffix == "" or text:sub(-#suffix) == suffix end
string.Split = function(text, separator)
	local parts = {}
	for part in (text .. separator):gmatch("(.-)" .. separator:gsub("%p", "%%%0")) do parts[#parts + 1] = part end
	return parts
end

function table.Merge(dest, source)
	for key, value in pairs(source) do
		if type(value) == "table" and type(dest[key]) == "table" then table.Merge(dest[key], value) else dest[key] = value end
	end
	return dest
end
function table.Inherit(target, base)
	for key, value in pairs(base) do if target[key] == nil then target[key] = value end end
	target.BaseClass = base
	return target
end
table.IsEmpty = function(source) return next(source) == nil end
table.KeyFromValue = function(source, value)
	for key, item in pairs(source) do if item == value then return key end end
end
table.GetKeys = function(source)
	local keys = {}
	for key in pairs(source) do keys[#keys + 1] = key end
	return keys
end
table.Add = function(dest, source)
	for _, value in ipairs(source) do dest[#dest + 1] = value end
	return dest
end
math.Min, math.Max = math.min, math.max
function math.Remap(value, inMin, inMax, outMin, outMax)
	return outMin + (value - inMin) / (inMax - inMin) * (outMax - outMin)
end
function math.NormalizeAngle(angle) return (angle + 180) % 360 - 180 end
string.StartsWith = string.StartWith
string.Explode = function(separator, text) return string.Split(text, separator) end
string.Replace = function(text, find, replace)
	local pattern = find:gsub("%p", "%%%0")
	local replacement = replace:gsub("%%", "%%%%")
	local result = text:gsub(pattern, replacement)
	return result
end
string.Comma = function(number) return tostring(number) end
string.Trim = function(text)
	local result = text:gsub("^%s+", ""):gsub("%s+$", "")
	return result
end

-- Any other GMod extension to the standard libraries reads as a placeholder.
for _, library in ipairs({ table, string, math }) do
	setmetatable(library, { __index = function() return Placeholder end })
end

local VectorMeta = {}
VectorMeta.__index = VectorMeta
function Vector(x, y, z) return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VectorMeta) end
VectorMeta.__unm = function(a) return Vector(-a.x, -a.y, -a.z) end
VectorMeta.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
VectorMeta.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
VectorMeta.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	return Vector(a.x * b, a.y * b, a.z * b)
end
VectorMeta.__div = function(a, b) return Vector(a.x / b, a.y / b, a.z / b) end
VectorMeta.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
function VectorMeta:Dot(b) return self.x * b.x + self.y * b.y + self.z * b.z end
function VectorMeta:LengthSqr() return self:Dot(self) end
function VectorMeta:Length() return math.sqrt(self:LengthSqr()) end
function VectorMeta:GetNormalized()
	local length = self:Length()
	if length == 0 then return Vector() end
	return self / length
end
VectorMeta.GetNormal = VectorMeta.GetNormalized
DMG_GENERIC, DMG_CRUSH, DMG_BULLET, DMG_SLASH, DMG_BURN, DMG_BLAST = 0, 1, 2, 4, 8, 64
DMG_CLUB, DMG_PREVENT_PHYSICS_FORCE = 128, 2048
HITGROUP_GENERIC, HITGROUP_HEAD, HITGROUP_CHEST, HITGROUP_STOMACH = 0, 1, 2, 3
HITGROUP_LEFTARM, HITGROUP_RIGHTARM, HITGROUP_LEFTLEG, HITGROUP_RIGHTLEG, HITGROUP_GEAR = 4, 5, 6, 7, 10

game = setmetatable({
	GetMap = function() return "gm_construct" end,
	SinglePlayer = function() return false end,
	IsDedicated = function() return true end,
}, { __index = function() return Placeholder end })

Angle = function(p, y, r) return { p = p or 0, y = y or 0, r = r or 0 } end

--- Rewrites GMod's Lua extensions (continue, !=, !, &&, ||, // and /* */ comments) as plain Lua.
function Env.translate(source)
	local out, i, n = {}, 1, #source
	local blocks, labels = {}, 0
	local loopDoPending = false
	local lastSymbol = "" -- last character of real code, ignoring comments and spaces

	local function longBracket(at)
		local equals = source:match("^%[(=*)%[", at)
		if not equals then return nil end
		local close = "]" .. equals .. "]"
		local _, finish = source:find(close, at + #equals + 2, true)
		return finish or n
	end

	while i <= n do
		local c = source:sub(i, i)
		local two = source:sub(i, i + 1)
		if two == "--" then
			local finish = longBracket(i + 2) or (source:find("\n", i, true) or n + 1) - 1
			out[#out + 1] = source:sub(i, finish)
			i = finish + 1
		elseif two == "//" then
			local finish = (source:find("\n", i, true) or n + 1) - 1
			i = finish + 1
		elseif two == "/*" then
			local _, finish = source:find("*/", i + 2, true)
			finish = finish or n
			out[#out + 1] = source:sub(i, finish):gsub("[^\n]", " ")
			i = finish + 1
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = source:sub(j, j)
				if d == "\\" then j = j + 1 elseif d == c or d == "\n" then break end
				j = j + 1
			end
			out[#out + 1] = source:sub(i, j)
			lastSymbol = c
			i = j + 1
		elseif c == "[" and longBracket(i) then
			local finish = longBracket(i)
			out[#out + 1] = source:sub(i, finish)
			lastSymbol = "]"
			i = finish + 1
		elseif two == "!=" then
			out[#out + 1] = "~="
			lastSymbol = "="
			i = i + 2
		elseif two == "&&" then
			out[#out + 1] = " and "
			lastSymbol = "d"
			i = i + 2
		elseif two == "||" then
			out[#out + 1] = " or "
			lastSymbol = "r"
			i = i + 2
		elseif c == "!" then
			out[#out + 1] = " not "
			lastSymbol = "t"
			i = i + 1
		elseif c:match("[%a_]") then
			local word = source:match("^[%w_]+", i)
			if lastSymbol == "." or lastSymbol == ":" then
				out[#out + 1] = word
			elseif word == "for" or word == "while" then
				blocks[#blocks + 1] = { kind = "loop" }
				loopDoPending = true
				out[#out + 1] = word
			elseif word == "do" then
				if loopDoPending then
					-- The loop body goes in its own block, so a continue label can follow it
					-- even when the body ends in return.
					loopDoPending = false
					out[#out + 1] = "do do"
				else
					blocks[#blocks + 1] = { kind = "do" }
					out[#out + 1] = word
				end
			elseif word == "repeat" then
				blocks[#blocks + 1] = { kind = "repeat" }
				out[#out + 1] = word
			elseif word == "function" or word == "if" then
				blocks[#blocks + 1] = { kind = word }
				out[#out + 1] = word
			elseif word == "continue" then
				local loop
				for index = #blocks, 1, -1 do
					local kind = blocks[index].kind
					if kind == "loop" or kind == "repeat" then loop = blocks[index] break end
					if kind == "function" then break end
				end
				if loop then
					if not loop.label then
						labels = labels + 1
						loop.label = "__ace_continue" .. labels
					end
					out[#out + 1] = "goto " .. loop.label
				else
					out[#out + 1] = word
				end
			elseif word == "end" or word == "until" then
				local block = table.remove(blocks)
				if block and block.kind == "loop" then
					out[#out + 1] = block.label and ("end ::" .. block.label .. ":: end") or "end end"
				else
					if block and block.label then out[#out + 1] = "::" .. block.label .. ":: " end
					out[#out + 1] = word
				end
			else
				out[#out + 1] = word
			end
			lastSymbol = "a"
			i = i + #word
		else
			out[#out + 1] = c
			if not c:match("%s") then
				-- ".." is concatenation, not a field access
				lastSymbol = (c == "." and source:sub(i - 1, i - 1) == ".") and "o" or c
				if c == "." and source:sub(i + 1, i + 1) == "." then lastSymbol = "o" end
			end
			i = i + 1
		end
	end
	return table.concat(out)
end

local Loading = {} -- stack of files being loaded, for relative include() paths

local function exists(path)
	local file = io.open(Env.repo .. "/lua/" .. path, "rb")
	if file then file:close() return true end
	return false
end

local function listing(directory)
	local entries = {}
	local pipe = io.popen("ls -1Ap \"" .. Env.repo .. "/lua/" .. directory .. "\" 2>/dev/null")
	for name in pipe:lines() do entries[#entries + 1] = name end
	pipe:close()
	table.sort(entries)
	return entries
end

--- Loads a real ACE file whole, by its path under lua/.
function Env.load(path)
	local file = assert(io.open(Env.repo .. "/lua/" .. path, "rb"), "missing ACE file lua/" .. path)
	local source = file:read("*a")
	file:close()
	local chunk = assert(loadstring(Env.translate(source), "@lua/" .. path))
	Loading[#Loading + 1] = path
	local results = { pcall(chunk) }
	table.remove(Loading)
	if not results[1] then error(results[2], 0) end
	return unpack(results, 2)
end

-- include() as GMod does it: next to the including file first, then from lua/. Like GMod,
-- an error in the included file is reported and the including file carries on.
function include(path)
	local current = Loading[#Loading]
	local nearby = current and current:match("^(.*/)") and (current:match("^(.*/)") .. path)
	local target = (nearby and exists(nearby) and nearby) or (exists(path) and path)
	if not target then
		Env.missing[#Env.missing + 1] = path
		return
	end
	local results = { pcall(Env.load, target) }
	if results[1] then return unpack(results, 2) end
	Env.skipped[#Env.skipped + 1] = target .. ": " .. tostring(results[2])
end
Env.missing = {}
Env.skipped = {}

file = setmetatable({
	Exists = function(path) return exists(path) or #listing(path) > 0 end,
	Read = function(path)
		local handle = io.open(Env.repo .. "/lua/" .. path, "rb")
		if not handle then return nil end
		local text = handle:read("*a")
		handle:close()
		return text
	end,
	Find = function(pattern)
		local directory, mask = pattern:match("^(.-)/?([^/]*)$")
		local lua = "^" .. mask:gsub("[%.%-%+]", "%%%0"):gsub("%*", ".*") .. "$"
		local files, folders = {}, {}
		for _, entry in ipairs(listing(directory)) do
			local folder = entry:match("^(.*)/$")
			local name = folder or entry
			if name:match(lua) then
				if folder then folders[#folders + 1] = name else files[#files + 1] = name end
			end
		end
		return files, folders
	end,
}, { __index = function() return Placeholder end })

--- Boots ACE the way a server does: every autorun file, then every server autorun file.
-- A file that can't run here is reported and skipped, as GMod would skip it.
function Env.boot()
	for _, folder in ipairs({ "autorun", "autorun/server" }) do
		local names = file.Find(folder .. "/*.lua")
		for _, name in ipairs(names) do
			local ok, err = pcall(Env.load, folder .. "/" .. name)
			if not ok then Env.skipped[#Env.skipped + 1] = folder .. "/" .. name .. ": " .. tostring(err) end
		end
	end
end

--- Loads every Lua file in a folder under lua/, in name order.
function Env.loadFolder(path)
	local names = file.Find(path .. "/*.lua")
	for _, name in ipairs(names) do Env.load(path .. "/" .. name) end
end

return function(repo)
	Env.repo = assert(repo, "pass the ACE repo path"):gsub("\\", "/"):gsub("/$", "")
	return Env
end
