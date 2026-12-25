
local ClassName = "GPS_Lofted"


ACE = ACE or {}
ACE.Guidance = ACE.Guidance or {}

local this = ACE.Guidance[ClassName] or inherit.NewSubOf(ACE.Guidance.Wire)
ACE.Guidance[ClassName] = this

this.Name = ClassName

-- An entity with a Position wire-output
this.InputSource = nil

this.desc = "A form of GPS guidance that flies a lofted profile: climbing steeply after launch, cruising at altitude, then diving onto the target in the terminal phase. Suited to very long range shots where a flat direct path wastes energy or clips terrain. Programmed at the time of launch and cannot be adjusted after. Fire and forget."

-- Disables guidance when true
this.FirstGuidance = true

this.TPos = Vector(0,0,0)

-- Cruise altitude as a fraction of the total horizontal shot distance.
this.LoftFraction = 0.15

-- Cruise altitude clamps in source units.
this.MinAltitude = 600 * 39.3701
this.MaxAltitude = 6000 * 39.3701

-- Climb angle in degrees used while below cruise altitude.
this.ClimbAngle = 35

-- Seconds of flight ahead the steer target point is placed at.
this.SteerTime = 5

function this:Init()

end




function this:Configure(missile)

	self:super().Configure(self, missile)

	self.FirstGuidance = true
	self.InitialDist = nil

	local UnitsPerMeter = 39.3701

	local fraction = ACE.GetGunValue(missile.BulletData, "loftfraction")
	self.LoftFraction = fraction or 0.15

	local minalt = ACE.GetGunValue(missile.BulletData, "loftminalt")
	self.MinAltitude = (minalt or 600) * UnitsPerMeter

	local maxalt = ACE.GetGunValue(missile.BulletData, "loftmaxalt")
	self.MaxAltitude = (maxalt or 6000) * UnitsPerMeter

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

	local Speed = math.max(missile.Flight:Length(), 1) -- metres per second
	local ToTarget = self.TPos - MPos
	local HorizDist = Vector(ToTarget.x, ToTarget.y, 0):Length()

	if not self.InitialDist then
		self.InitialDist = math.max(HorizDist, 1)
	end

	local CruiseAltitude = math.Clamp(self.InitialDist * self.LoftFraction, self.MinAltitude, self.MaxAltitude)

	local HorizDir = Vector(ToTarget.x, ToTarget.y, 0)
	if HorizDir:LengthSqr() < 1 then
		HorizDir = Vector(missile.Flight.x, missile.Flight.y, 0)
	end
	HorizDir:Normalize()

	local SteerDist = Speed * self.SteerTime * 39.3701
	local AltitudeAboveTarget = MPos.z - self.TPos.z

	-- Terminal phase: once the target is close enough that the dive geometry is
	-- reasonable, guide directly onto it.
	if HorizDist < math.max(AltitudeAboveTarget * 2, Speed * 4 * 39.3701) then
		self.TargetPos = self.TPos
	elseif MPos.z < CruiseAltitude and not self.ReachedCruise then
		-- Climb phase: steer up at the climb angle until cruise altitude is reached.
		local ClimbSlope = math.tan(math.rad(self.ClimbAngle))
		self.TargetPos = MPos + HorizDir * SteerDist + Vector(0, 0, SteerDist * ClimbSlope)
	else
		-- Cruise phase: hold cruise altitude while closing horizontally. The descent
		-- correction is capped so overshooting the altitude cannot command a steep dive.
		if MPos.z >= CruiseAltitude then
			self.ReachedCruise = true
		end
		local MaxDrop = SteerDist * math.tan(math.rad(10))
		local ZOffset = math.max(CruiseAltitude - MPos.z, -MaxDrop)
		self.TargetPos = MPos + HorizDir * SteerDist + Vector(0, 0, ZOffset)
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
