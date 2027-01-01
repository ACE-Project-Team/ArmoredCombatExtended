-- Spawning parts, building with them, and saving and pasting a vehicle as a dupe.
--
-- Parts are made the way the spawn menu and dupe pastes make them: through each class's dupe
-- registration, from the fields saved dupes contain. Content is picked from the live
-- registries, so adding, renaming or removing one gun or engine doesn't fail the suite.

local Lib = include("tests/ace/lib/dupe.lua")

local GEARS = { Gear1 = 0.1, Gear2 = 0.2, Gear3 = 0.3, Gear4 = 0.4, Gear5 = 0.5,
	Gear6 = 0.6, Gear7 = 0.7, Gear8 = 0.8, Gear9 = 0.9, Gear0 = 0.5 }

-- Saved fields for a spawn menu entry: its Id, plus defaults for anything else the class asks for.
local function fieldsFor(Id)
	local Fields = { Id = Id, SizeId = ACE.Weapons.FuelTanksSize[Id] and Id or Lib.fuelTankSize(),
		FuelType = "Petrol", Shape = "Box" }
	for Key, Value in pairs(GEARS) do Fields[Key] = Value end
	return Fields
end

local function findClass(Ents, Class)
	for _, Ent in pairs(Ents) do
		if IsValid(Ent) and Ent:GetClass() == Class then return Ent end
	end
end

return {
	groupName = "ACE spawning, dupes and running parts",
	beforeEach = Lib.setUp,
	afterEach = Lib.tearDown,
	cases = {
		{
			name = "everything in the spawn menu spawns without errors",
			func = function(State)
				local Mark = Lib.errorMark()
				local Seen, Failed, Spawned = {}, {}, {}

				for _, Registry in pairs(ACE.Weapons) do
					for Id, Def in pairs(Registry) do
						local Class = istable(Def) and Def.ent
						local Registered = Class and duplicator.FindEntityClass(Class)
						local Key = tostring(Class) .. ":" .. tostring(Id)
						if Registered and Lib.contains(Registered.Args, "Id") and not Seen[Key] then
							Seen[Key] = true
							local Ok, Ent = pcall(Lib.paste, State, Class, fieldsFor(Id))
							if Ok and IsValid(Ent) then
								Spawned[Class] = true
								Ent:Remove()
							else
								Failed[#Failed + 1] = Key .. (Ok and "" or (" (" .. tostring(Ent) .. ")"))
							end
						end
					end
				end

				expect(table.concat(Failed, ", ")).to.equal("")
				expect(Lib.errorsSince(Mark)).to.equal("")
				-- So an empty spawn menu can't pass by spawning nothing
				for _, Class in ipairs({ "acf_gun", "acf_ammo", "acf_rack", "acf_engine", "acf_gearbox", "acf_fueltank" }) do
					expect(Spawned[Class]).to.beTrue()
				end
			end,
		},
		{
			name = "an engine linked to fuel turns on",
			func = function(State)
				local Tank = Lib.tank(State, Vector(0, 0, 200))
				Tank.Fuel:TriggerInput("Active", 1)
				Tank.Engine:TriggerInput("Active", 1)
				expect(Tank.Engine.Active).to.beTrue()
			end,
		},
		{
			name = "a rack loads a missile from linked ammo",
			func = function(State)
				local Tank = Lib.tank(State, Vector(0, 0, 200))
				expect(Tank.Rack).to.exist()
				Tank.Rack:Reload()
				expect(Tank.Rack.Outputs["Shots Left"].Value).to.beGreaterThan(0)
			end,
		},
		{
			name = "a resized gun takes matching ammo and keeps its size through a dupe",
			func = function(State)
				local Gun = Lib.paste(State, "acf_gun", {
					Id = "120mmC", CaliberMM = 140, BoreLength = 55, Pos = Vector(0, 0, 200),
				})
				local Ammo = Lib.paste(State, "acf_ammo", {
					Id = "125:25:25", RoundId = "120mmC@140", RoundType = "AP",
					RoundPropellant = 40, RoundProjectile = 60, Pos = Vector(0, 100, 200),
				})
				expect(IsValid(Gun) and IsValid(Ammo)).to.beTrue()
				local Linked = Gun:Link(Ammo)
				expect(Linked).to.beTrue()

				local Dupe = duplicator.Copy(Gun)
				local Pasted = duplicator.Paste(State.Owner, Dupe.Entities, Dupe.Constraints)
				for _, Ent in pairs(Pasted) do State.Entities[#State.Entities + 1] = Ent end

				local Copy = findClass(Pasted, "acf_gun")
				expect(IsValid(Copy)).to.beTrue()
				expect(Copy.CaliberMM).to.equal(Gun.CaliberMM)
				expect(Copy.BoreLength).to.equal(Gun.BoreLength)
			end,
		},
		{
			name = "a tank saved and pasted as a dupe still drives, reloads and fires",
			async = true,
			timeout = 60,
			func = function(State)
				local Origin = Lib.openSpace(400) or Vector(0, 0, 200)
				local Tank = Lib.tank(State, Origin)
				local Mark = Lib.errorMark()

				local Dupe = duplicator.Copy(Tank.Hull)
				for _, Ent in pairs(Tank) do Ent:Remove() end

				local Pasted = duplicator.Paste(State.Owner, Dupe.Entities, Dupe.Constraints)
				for _, Ent in pairs(Pasted) do
					State.Entities[#State.Entities + 1] = Ent
					Lib.freeze(Ent)
				end

				local Engine, Fuel = findClass(Pasted, "acf_engine"), findClass(Pasted, "acf_fueltank")
				local Gun, Rack = findClass(Pasted, "acf_gun"), findClass(Pasted, "acf_rack")
				expect(IsValid(Engine) and IsValid(Fuel) and IsValid(Gun) and IsValid(Rack)).to.beTrue()

				Fuel:TriggerInput("Active", 1)
				Engine:TriggerInput("Active", 1)
				expect(Engine.Active).to.beTrue()

				Rack:Reload()
				expect(Rack.Outputs["Shots Left"].Value).to.beGreaterThan(0)

				-- The pasted gun still has its ammo: it loads and fires a shell
				local Fired, Finished = false, false
				local Deadline = CurTime() + 50
				Lib.hook(State, "ACE_OnBulletCreation", function() Fired = true end)
				Lib.hook(State, "Think", function()
					if Finished then return end
					if Fired or CurTime() > Deadline then
						Finished = true
						if IsValid(Gun) then Gun:TriggerInput("Fire", 0) end
						if not Fired then return fail("the pasted gun never fired") end
						expect(Lib.errorsSince(Mark)).to.equal("")
						return done()
					end
					if IsValid(Gun) then Gun:TriggerInput("Fire", 1) end
				end)
			end,
		},
	},
}
