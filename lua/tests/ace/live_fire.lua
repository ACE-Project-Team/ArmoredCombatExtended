-- A real tank fires real shells at layered armor. Nothing here looks at how ballistics, spall
-- or damage work inside; it only checks what a player would notice: the gun fires, every shell
-- and its spall stops, the target is hit, the tank doesn't hit itself, and nothing errors.

local Lib = include("tests/ace/lib/dupe.lua")

-- Layers chosen to make plenty of spall and stop the round inside the stack.
local LAYERS = { "RHA", "Rub", "Texto", "Cer", "Alum", "RHA" }

return {
	groupName = "ACE live fire",
	beforeEach = Lib.setUp,
	afterEach = Lib.tearDown,
	cases = {
		{
			name = "a tank fires into layered armor: every shell and its spall stops, the target is hit, the tank isn't, nothing errors",
			async = true,
			timeout = 90,
			func = function(State)
				local Origin = Lib.openSpace(800)
				expect(Origin).to.exist()
				if not Origin then return fail("no open space on this map for live fire") end

				local Tank = Lib.tank(State, Origin)
				local TankParts = {}
				for _, Ent in pairs(Tank) do TankParts[Ent] = true end

				local Targets = {}
				for Index, Material in ipairs(LAYERS) do
					local Plate = Lib.prop(State, Origin + Vector(150 + Index * 30, 0, 0))
					Plate.ACE = { Material = Material }
					Targets[Plate] = true
				end

				local Mark = Lib.errorMark()
				local InFlight, Fired, TargetHit, SelfHit = 0, 0, false, false
				local Deadline = CurTime() + 75

				Lib.hook(State, "ACE_OnBulletCreation", function()
					Fired = Fired + 1
					InFlight = InFlight + 1
				end)
				Lib.hook(State, "ACE_OnBulletRemoved", function()
					InFlight = InFlight - 1
				end)
				Lib.hook(State, "ACE_OnDamage", function(Ent)
					if Targets[Ent] then TargetHit = true end
					if TankParts[Ent] then SelfHit = true end
				end)

				local Finishing
				Lib.hook(State, "Think", function()
					if Finishing then return end
					if CurTime() > Deadline then
						Finishing = true
						return fail(("gave up: fired %d, still in flight %d"):format(Fired, InFlight))
					end
					if Fired == 0 then
						if IsValid(Tank.Gun) then Tank.Gun:TriggerInput("Fire", 1) end
						return
					end
					if IsValid(Tank.Gun) then Tank.Gun:TriggerInput("Fire", 0) end
					if InFlight > 0 then return end

					-- Every shell is gone; give explosions and spall a moment to settle.
					Finishing = true
					timer.Simple(1, function()
						expect(Lib.errorsSince(Mark)).to.equal("")
						expect(TargetHit).to.beTrue()
						expect(SelfHit).to.beFalse()
						done()
					end)
				end)
			end,
		},
	},
}
