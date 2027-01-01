-- Hits hurt things, bad input doesn't error, and legality neither blocks normal builds nor lets
-- known exploits through. Legality runs with the server's default settings (ace_legalcheck on).

local Lib = include("tests/ace/lib/dupe.lua")

local BIG_HIT = { Kinetic = 100000, Momentum = 0, Penetration = 100000 }

local function isLegal(Ent)
	local Legal = ACE.CheckLegal(Ent)
	if istable(Legal) then return Legal.Legal end
	return Legal
end

return {
	groupName = "ACE damage and legality",
	beforeEach = Lib.setUp,
	afterEach = Lib.tearDown,
	cases = {
		{
			name = "a penetrating hit damages a prop",
			func = function(State)
				local Prop = Lib.prop(State, Vector(0, 0, 200))
				local Mark = Lib.errorMark()
				local Result = ACE.Damage(Prop, table.Copy(BIG_HIT), 3, 0, nil, nil, nil, "AP")
				expect(Result.Damage).to.beGreaterThan(0)
				expect(Lib.errorsSince(Mark)).to.equal("")
			end,
		},
		{
			name = "a hit hurts an NPC",
			func = function(State)
				local Npc = ents.Create("npc_citizen")
				Npc:SetPos(Vector(0, 0, 200))
				Npc:Spawn()
				State.Entities[#State.Entities + 1] = Npc
				local Before = Npc:Health()

				ACE.Damage(Npc, table.Copy(BIG_HIT), 3, 0, nil, 0, nil, "AP", Npc:WorldSpaceCenter(), Vector(1, 0, 0))

				expect(not IsValid(Npc) or Npc:Health() < Before).to.beTrue()
			end,
		},
		{
			name = "hitting nothing doesn't error",
			func = function()
				local Ok = pcall(ACE.Damage, NULL, table.Copy(BIG_HIT), 3, 0, nil, nil, nil, "AP")
				expect(Ok).to.beTrue()
			end,
		},
		{
			name = "a normal prop is legal",
			func = function(State)
				local Prop = Lib.prop(State, Vector(0, 0, 200))
				ACE.Activate(Prop)
				expect(isLegal(Prop)).to.equal(true)
			end,
		},
		{
			name = "non-solid and visclipped props are not legal",
			func = function(State)
				local Ghost = Lib.prop(State, Vector(0, 0, 200))
				Ghost:SetNotSolid(true)
				expect(isLegal(Ghost)).to.equal(false)

				local Clipped = Lib.prop(State, Vector(100, 0, 200))
				Clipped.ClipData = { { type = "visual" } }
				expect(isLegal(Clipped)).to.equal(false)
			end,
		},
	},
}
