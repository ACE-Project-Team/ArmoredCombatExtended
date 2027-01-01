-- Two checks over the whole native run, so green always means the game held up:
-- every ACE test file ran (GLuaTest passes when it finds nothing to run), and no server Lua
-- error happened while the tests were running, whichever test or addon it came from.

local Running = false
local Errors = {}

hook.Add("GLuaTest_StartedTestRun", "ACE_NativeSuiteGuard", function()
	Running = true
end)

hook.Add("OnLuaError", "ACE_NativeSuiteGuard", function(Message)
	if Running then Errors[#Errors + 1] = tostring(Message) end
end)

hook.Add("GLuaTest_Finished", "ACE_NativeSuiteGuard", function(_, results)
	Running = false
	local ran = {}
	for _, result in ipairs(results or {}) do
		local group = result.testGroup
		if group and group.project == "ace" then
			ran[group.fileName] = true
		end
	end

	local failures = {}
	for _, fileName in ipairs(file.Find("tests/ace/*.lua", "LUA")) do
		if not ran[fileName] then
			failures[#failures + 1] = { reason = "ACE test file never ran: " .. fileName }
		end
	end

	if #failures == 0 and not next(ran) then
		failures[1] = { reason = "no ACE test files were found" }
	end

	for _, message in ipairs(Errors) do
		failures[#failures + 1] = { reason = "Lua error during the ACE tests: " .. message }
	end

	if #failures > 0 then
		local existing = util.JSONToTable(file.Read("gluatest_failures.json", "DATA") or "") or {}
		for _, failure in ipairs(failures) do
			existing[#existing + 1] = failure
		end
		file.Write("gluatest_failures.json", util.TableToJSON(existing))
	end
end)
