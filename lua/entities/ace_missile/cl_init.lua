include("shared.lua")

local FlightSound = "acf_other/fly/cracks/missile/flight.wav"
local UnitsPerMeter = 39.3701
local SoundSpeed = 343 * UnitsPerMeter
local AudibleRange = 250 * UnitsPerMeter
local MinSpeed = 40 * UnitsPerMeter
local FullSpeed = 250 * UnitsPerMeter
local SampleInterval = 1 / 30
local SmoothingTime = 0.06

function ENT:Initialize()

	--self.LightUpdate = CurTime() + 0.05
	self.LightSize = math.Clamp(self:BoundingRadius() * 20, 300, 2000)

end

local function StopFlightSound(Missile)
	if Missile.FlightPatch then
		Missile.FlightPatch:Stop()
		Missile.FlightPatch = nil
	end

	Missile.SoundTime = nil
	Missile.SoundVelocity = nil
end

-- The motor effect can stop before the missile does. Track the moving sound
-- source independently, including while it is behind the camera.
function ENT:Think()
	if not self:GetNWBool("ACE_InFlight") or self:IsDormant() or self:WaterLevel() > 0 then
		if self.SoundTime then StopFlightSound(self) end
		return
	end

	local Now = RealTime()
	local Dt = Now - (self.SoundTime or Now)
	if self.SoundTime and Dt < SampleInterval then return end

	local Volume = GetConVar("ace_sound_volume"):GetInt() / 100
	local Ear = EyePos()
	local Pos = self:GetPos()
	local ToSource = Pos - Ear
	local Distance = ToSource:Length()
	if Distance >= AudibleRange or Volume == 0 then
		StopFlightSound(self)
		return
	end

	local LastPos, LastEar = self.SoundPos, self.SoundEar
	if Dt > 0.5 then StopFlightSound(self) end
	self.SoundTime = Now
	self.SoundPos = Pos
	self.SoundEar = Ear
	if Dt == 0 or Dt > 0.5 then return end

	-- MOVETYPE_NONE missiles advance via SetPos. Average over snapshots rather
	-- than treating a single repeated render frame as a complete stop.
	local Velocity = (Pos - LastPos) / Dt
	local Alpha = 1 - math.exp(-Dt / SmoothingTime)
	self.SoundVelocity = LerpVector(Alpha, self.SoundVelocity or Velocity, Velocity)
	local SpeedGain = math.Clamp((self.SoundVelocity:Length() - MinSpeed) / (FullSpeed - MinSpeed), 0, 1)
	local Gain = SpeedGain * (1 - Distance / AudibleRange) * Volume
	if Gain <= 0 then
		StopFlightSound(self)
		return
	end

	local Dir = ToSource:GetNormalized()
	local Listener = (Ear - LastEar):Dot(Dir) / Dt
	local Receding = self.SoundVelocity:Dot(Dir)
	local Shift = (SoundSpeed + Listener) / math.max(SoundSpeed + Receding, SoundSpeed * 0.1)
	local Pitch = math.Round(100 * math.Clamp(Shift, 0.5, 2))

	if not self.FlightPatch then
		local Patch = CreateSound(self, FlightSound)
		if not Patch then return end

		self.FlightPatch = Patch
		Patch:SetSoundLevel(100)
		Patch:PlayEx(Gain, Pitch)
	else
		self.FlightPatch:ChangePitch(Pitch, SampleInterval)
		self.FlightPatch:ChangeVolume(Gain, SampleInterval)
	end
end

function ENT:OnRemove()
	StopFlightSound(self)
end

hook.Add("NotifyShouldTransmit", "ACE_MissileFlightSound", function(Ent, Transmitting)
	if not Transmitting and Ent:GetClass() == "ace_missile" then
		StopFlightSound(Ent)
	end
end)

function ENT:Draw()

	self:DrawModel()

	local MotorActive = self:GetNW2Bool( "MissileActive" );
	--if CurTime() > self.LightUpdate then
	--	self.LightUpdate = CurTime() + 0.05
	if MotorActive then
		self:RenderMotorLight()
	end
	--end
end

function ENT:RenderMotorLight()

	local idx = self:EntIndex()
	local colour = Color(255, 128, 48)
	local pos = self:GetPos() - self:GetForward() * 64

	ACE.RenderLight(idx, self.LightSize, colour, pos, 1)
	--ACE_RenderLight(self:EntIndex(), 5000, Color(255, 196, 0), self:GetPos(), 0.1)
end
