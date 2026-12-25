
local ClassName = "GPS_TerrainAvoidant"


ACE = ACE or {}
ACE.Guidance = ACE.Guidance or {}

local this = ACE.Guidance[ClassName] or inherit.NewSubOf(ACE.Guidance.Wire)
ACE.Guidance[ClassName] = this

this.Name = ClassName

-- An entity with a Position wire-output
this.InputSource = nil

this.desc = "A form of guidance that guides directly towards a target point. Programmed at the time of launch and cannot be adjusted after. Will head straight towards the target position regardless of line of sight or seeker cone. Fire and forget.\n This form of GPS Guidance is capable of avoiding terrain. And will try to fly as low as possible towards a target."

-- Disables guidance when true
this.FirstGuidance = true

this.TPos = Vector(0,0,0)

-- Seconds of flight ahead scanned for terrain. Scales with missile speed automatically.
this.LookaheadTime = 8

-- Altitude in source units the missile tries to keep above the highest terrain ahead.
this.Clearance = 50 * 39.3701

-- Number of terrain sample points spread over the lookahead window.
this.SampleCount = 5

-- Terrain scan interval in seconds; control runs every tick but traces are throttled.
this.ScanInterval = 0.25

-- Steer distance in seconds of flight; the target point is placed this far ahead.
this.SteerTime = 5

-- Climb and descent angle caps in degrees.
this.MaxClimbAngle = 45
this.MaxDescendAngle = 12

-- Seconds of flight remaining where the missile commits to a direct path.
this.TerminalTime = 4

-- Seconds of flight the terminal carrot point is placed ahead along the collision line.
this.TerminalLeadTime = 2

function this:Init()

end




function this:Configure(missile)

	self:super().Configure(self, missile)

	self.FirstGuidance = true
	self.SmoothAngle = nil
	self.LineDir = nil
	self.NextScan = 0
	self.DirectPath = false

	local UnitsPerMeter = 39.3701

	local clearance = ACE.GetGunValue(missile.BulletData, "terrainclearance")
	self.Clearance = (clearance or 50) * UnitsPerMeter

	local lookaheadTime = ACE.GetGunValue(missile.BulletData, "terrainlookaheadtime")
	self.LookaheadTime = lookaheadTime or 8

	-- Legacy fixed-distance override in metres; when set it replaces the time-based window.
	local lookahead = ACE.GetGunValue(missile.BulletData, "terrainlookahead")
	self.LookaheadDist = lookahead and lookahead * UnitsPerMeter or nil

end

-- World-only trace filter
local function WorldOnly(ent)
	if ent:GetClass() ~= "worldspawn" then return false end
	return true
end

-- Returns the terrain (or water) height at the given XY, scanning downward from above the missile.
local function ScanTerrainHeight(pos, skyZ)
	local trace = {}
	trace.start = Vector(pos.x, pos.y, skyZ)
	trace.endpos = Vector(pos.x, pos.y, skyZ - 40000)
	trace.filter = WorldOnly
	trace.mask = bit.bor(MASK_WATER, CONTENTS_SOLID)
	local res = util.TraceLine(trace)
	if res.Hit then
		return res.HitPos.z
	end
	return nil
end

function this:GetGuidance(missile)

	local MPos = missile:GetPos()

	if self.FirstGuidance then

		local launcher = missile.Launcher

		if not IsValid(launcher) then
			return {}
		end

		local posVec = launcher.TargPos

		if not posVec or type(posVec) ~= "Vector" or posVec == Vector() then
			return {TargetPos = nil}
		else
			self.TPos = posVec
		end

		if missile.MissileActive then
			self.FirstGuidance = false
		end
	end

	if not self.TPos then
		return {TargetPos = nil}
	end

	local CT = CurTime()
	local Speed = missile.Flight:Length() -- metres per second
	local HorizSpeed = math.max(Vector(missile.Flight.x, missile.Flight.y, 0):Length() * 39.3701, 1) -- source units per second

	local ToTarget = self.TPos - MPos
	local HorizDist = Vector(ToTarget.x, ToTarget.y, 0):Length()
	local TimeToGo = HorizDist / HorizSpeed

	-- Commit to a direct path inside the terminal window, or whenever line of sight
	-- to the target is clear. This is what lets the missile engage targets high above
	-- the ground instead of terrain-following all the way in.
	if not self.DirectPath and CT >= (self.NextScan or 0) then

		-- Lookahead window in metres; either the fixed per-missile distance or time-based.
		local ScanAhead = self.LookaheadDist and self.LookaheadDist / 39.3701 or Speed * self.LookaheadTime

		local FlightDir = Vector(missile.Flight.x, missile.Flight.y, 0)
		if FlightDir:LengthSqr() < 1 then
			FlightDir = Vector(ToTarget.x, ToTarget.y, 0)
		end
		FlightDir:Normalize()

		local SkyZ = MPos.z + 20000 -- scan covers terrain up to ~500 m above and below the missile
		local BestAngle = nil

		for i = 1, self.SampleCount do
			local Fraction = i / self.SampleCount
			local SampleDist = ScanAhead * Fraction * 39.3701 -- source units ahead
			local SamplePos = Vector(MPos.x + FlightDir.x * SampleDist, MPos.y + FlightDir.y * SampleDist, MPos.z)

			local TerrainZ = ScanTerrainHeight(SamplePos, SkyZ)

			if TerrainZ then
				local RequiredZ = TerrainZ + self.Clearance
				local Angle = math.deg(math.atan2(RequiredZ - MPos.z, SampleDist))

				if not BestAngle or Angle > BestAngle then
					BestAngle = Angle
				end
			end
		end

		self.ScanAngle = BestAngle
		self.NextScan = CT + self.ScanInterval

		-- Check line of sight to the target; a clear line means terrain no longer matters.
		if TimeToGo < self.LookaheadTime * 2 then
			local LOS = {}
			LOS.start = MPos
			LOS.endpos = self.TPos
			LOS.filter = WorldOnly
			LOS.mask = bit.bor(MASK_WATER, CONTENTS_SOLID)
			local LOSRes = util.TraceLine(LOS)

			if not LOSRes.Hit or LOSRes.HitSky then
				self.DirectPath = true
			end
		end
	end

	if TimeToGo < self.TerminalTime then
		self.DirectPath = true
	end

	if self.DirectPath then
		-- Freeze the line of sight at the moment of commit into a collision line through
		-- the target, then track a carrot point sliding down it. Pure pursuit of the point
		-- needs ever-tighter turns as range closes, so a near miss re-enters the same
		-- geometry and the missile orbits the target at its own turn-radius. Riding a
		-- straight line makes terminal curvature vanish instead, and since the line
		-- continues past the target, a miss ends in a near impact rather than circling.
		if not self.LineDir then
			local LOS = self.TPos - MPos

			if LOS:LengthSqr() > 1 then
				self.LineDir = LOS:GetNormalized()
			end
		end

		if self.LineDir then
			local AlongDist = (self.TPos - MPos):Dot(self.LineDir)
			local Lead = Speed * self.TerminalLeadTime * 39.3701
			-- In a diving capture gravity rotates the flight vector down faster than the
			-- fins realign it, so the missile settles parallel below the line by a fraction
			-- of the lead distance. The droop scales with dive steepness and vanishes in
			-- shallow flight, so the carrot lift does too.
			local SagLift = Lead * 0.2 * math.min(math.abs(self.LineDir.z) / 0.45, 1)
			self.TargetPos = self.TPos - self.LineDir * (AlongDist - Lead) + Vector(0, 0, SagLift)
		else
			self.TargetPos = self.TPos
		end
	else
		local ClimbAngle = self.ScanAngle

		if not ClimbAngle then
			-- No terrain found in the window; hold current altitude towards the target.
			ClimbAngle = 0
		end

		ClimbAngle = math.Clamp(ClimbAngle, -self.MaxDescendAngle, self.MaxClimbAngle)

		-- Low-pass the commanded angle so the discrete terrain samples cannot
		-- bang the flight path back and forth over rough ground.
		if self.SmoothAngle then
			local Alpha = math.min(engine.TickInterval() / 0.4, 1)
			self.SmoothAngle = self.SmoothAngle + (ClimbAngle - self.SmoothAngle) * Alpha
		else
			self.SmoothAngle = ClimbAngle
		end

		local HorizDir = Vector(ToTarget.x, ToTarget.y, 0)
		if HorizDir:LengthSqr() < 1 then
			HorizDir = Vector(missile.Flight.x, missile.Flight.y, 0)
		end
		HorizDir:Normalize()

		local SteerDist = Speed * self.SteerTime * 39.3701
		local ClimbSlope = math.tan(math.rad(self.SmoothAngle))

		self.TargetPos = MPos + HorizDir * SteerDist + Vector(0, 0, SteerDist * ClimbSlope)
	end

	if missile.IsJammed ~= 0 then
		self.TPos = nil
		self.TargetPos = nil
	end

	return {TargetPos = self.TargetPos, ViewCone = self.ViewCone}

end

--Another Stupid Workaround. Since guidance degrees are not loaded when ammo is created
function this:GetDisplayConfig(_)

	return
	{
		["Tracking"] = "Single Position"
	}
end
