-- Compile-checks every repo Lua file handed to it on stdin, one relative
-- path per line. Only parseability is verified, never semantics: files are
-- loadstring-compiled, not executed.
--
-- GMod's own Lua syntax (continue, !=, &&) is accepted, because it runs fine in game;
-- style is glualint's job.
--
-- Exit code is the failure count, capped at 100.

local Env = dofile("tests/lua/gmod_env.lua")(".")

local function parseable(src, name)
	local text = src:gsub("\r\n", "\n")
	return loadstring(Env.translate(text), name)
end

local failures = 0
local total = 0

for path in io.stdin:lines() do
	path = path:gsub("%s+$", "")
	if #path > 0 then
		total = total + 1
		local fh = io.open(path, "rb")
		if not fh then
			failures = failures + 1
			print("UNREADABLE: " .. path)
		else
			local src = fh:read("*a")
			fh:close()
			local ok, err = parseable(src, path)
			if not ok then
				failures = failures + 1
				print("SYNTAX-FAIL: " .. path .. "  ->  " .. tostring(err))
			end
		end
	end
end

print(string.format("syntax gate: checked %d files, %d failures", total, failures))
os.exit(math.min(failures, 100))
