-- Compile-checks every repo Lua file handed to it on stdin, one relative
-- path per line. Only parseability is verified, never semantics: files are
-- loadstring-compiled, not executed.
--
-- GLua's `continue` keyword is normalized to a no-op because it is pervasive
-- in existing ACE code and luajit cannot parse it. Every other GLua-ism
-- (!=, &&, unary !) is left alone on purpose: the CFC style guide forbids
-- them, so a file that needs more than `continue` to parse deserves to fail.
--
-- Exit code is the failure count, capped at 100.

local function parseable(src, name)
	src = src:gsub("\r\n", "\n")
	src = src:gsub("(%f[%a]continue%f[%A])", "_ = nil")
	return loadstring(src, name)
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
