-- Dupes saved with content that has since been removed must paste without errors.

local Lib = include("tests/ace/lib/dupe.lua")

local MISSING = "__removed_content__"

return {
	groupName = "ACE dupes with missing content",
	beforeEach = Lib.setUp,
	afterEach = Lib.tearDown,
	cases = {
		{
			name = "pasting a removed gun, engine, gearbox, rack or ammo type doesn't error",
			func = function(State)
				local Saved = {
					{ "acf_gun", { Id = MISSING } },
					{ "acf_engine", { Id = MISSING } },
					{ "acf_gearbox", { Id = MISSING } },
					{ "acf_rack", { Id = MISSING } },
					{ "acf_ammo", { Id = "Shell75mm", RoundId = MISSING, RoundType = MISSING } },
				}
				for _, Entry in ipairs(Saved) do
					local Ok, Err = pcall(Lib.paste, State, Entry[1], Entry[2])
					expect(Ok).to.beTrue()
					if not Ok then print(Entry[1], Err) end
				end
			end,
		},
		{
			name = "a prop with a removed armor material still gets armor",
			func = function(State)
				local Prop = ents.Create("prop_physics")
				Prop:SetModel("models/props_junk/wood_crate001a.mdl")
				Prop:Spawn()
				State.Entities[#State.Entities + 1] = Prop
				Prop.ACE = { Material = MISSING }

				expect(ACE.Check(Prop)).to.equal("Prop")
				expect(Prop.ACE.Armour).to.beGreaterThan(0)
			end,
		},
	},
}
