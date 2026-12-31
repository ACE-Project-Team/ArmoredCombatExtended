include("shared.lua")

local FlightSound = "acf_other/fly/cracks/missile/flight.wav"
local UnitsPerMeter = 39.3701
local SoundSpeed = 343 * UnitsPerMeter
local BaseRange = 250 * UnitsPerMeter
local BaseCaliber = 16 -- cm
local MinSpeed = 40 * UnitsPerMeter
local FullSpeed = 250 * UnitsPerMeter
local SampleInterval = 1 / 30
local SmoothingTime = 0.06
local HistoryTime = 2 -- seconds, longer than sound needs to cross the largest range

function ENT:Initialize()

	--self.LightUpdate = CurTime() + 0.05
	self.LightSize = math.Clamp(self:BoundingRadius() * 20, 300, 2000)

end

-- Sounds live outside the missile so they can finish arriving after it is gone.
ACE.MissileSounds = ACE.MissileSounds or {}
local Tracks = ACE.MissileSounds

local function StopPatch(Track)
	if Track.Patch then
		Track.Patch:Stop()
		Track.Patch = nil
	end
end

local function RemoveTrack(Index)
	local Track = Tracks[Index]
	StopPatch(Track)
	if IsValid(Track.Emitter) then Track.Emitter:Remove() end
	table.remove(Tracks, Index)
end

-- The motor effect can stop before the missile does. Track the moving sound
-- source independently, including while it is behind the camera.
function ENT:Think()
	if self.FlightTrack or not self:GetNWBool("ACE_InFlight") or self:IsDormant() or self:WaterLevel() > 0 then return end

	local Caliber = self:GetNWFloat("ACE_Caliber")
	local Size = (Caliber > 0 and Caliber or BaseCaliber) / BaseCaliber

	self.FlightTrack = {
		Missile = self,
		Range = BaseRange * math.Clamp(Size ^ 0.5, 0.6, 1.8),
		Volume = math.Clamp(0.75 * Size ^ 0.35, 0.45, 1),
		Samples = {}
	}

	table.insert(Tracks, self.FlightTrack)
end

local function Record(Track, Now)
	local Missile = Track.Missile
	if not Missile then return end

	if not IsValid(Missile) or not Missile:GetNWBool("ACE_InFlight") or Missile:IsDormant() or Missile:WaterLevel() > 0 then
		if IsValid(Missile) then Missile.FlightTrack = nil end
		Track.Missile = nil
		return
	end

	local Pos = Missile:GetPos()
	local Dt = Now - (Track.Time or Now)

	if Dt > 0.5 then
		Track.Samples = {}
		Track.Velocity = nil
	elseif Dt > 0 then
		-- MOVETYPE_NONE missiles advance via SetPos. Average over snapshots rather
		-- than treating a single repeated render frame as a complete stop.
		local Velocity = (Pos - Track.Pos) / Dt
		local Alpha = 1 - math.exp(-Dt / SmoothingTime)
		Track.Velocity = LerpVector(Alpha, Track.Velocity or Velocity, Velocity)
		table.insert(Track.Samples, { Time = Now, Pos = Pos, Velocity = Track.Velocity })
	end

	Track.Time = Now
	Track.Pos = Pos

	while Track.Samples[1] and Now - Track.Samples[1].Time > HistoryTime do
		table.remove(Track.Samples, 1)
	end
end

local function ArrivalTime(Sample, Ear)
	return Sample.Time + Sample.Pos:Distance(Ear) / SoundSpeed
end

-- Returns where the missile was, and how fast it moved, when it made the sound
-- arriving now. A supersonic missile can match twice; the newest match is used.
local function Heard(Samples, Ear, Now)
	for i = #Samples, 1, -1 do
		local Sample = Samples[i]
		local Arrival = ArrivalTime(Sample, Ear)

		if Arrival <= Now then
			local Next = Samples[i + 1]
			if not Next then return Sample.Pos, Sample.Velocity end

			local Frac = (Now - Arrival) / (ArrivalTime(Next, Ear) - Arrival)
			return LerpVector(Frac, Sample.Pos, Next.Pos), LerpVector(Frac, Sample.Velocity, Next.Velocity)
		end
	end
end

local function Play(Track, Ear, ListenerVelocity, Now, MasterVolume)
	local Pos, Velocity = Heard(Track.Samples, Ear, Now)
	if not Pos then return StopPatch(Track) end

	local ToSource = Pos - Ear
	local Distance = ToSource:Length()
	local SpeedGain = math.Clamp((Velocity:Length() - MinSpeed) / (FullSpeed - MinSpeed), 0, 1)
	local Gain = SpeedGain * math.max(1 - Distance / Track.Range, 0) * Track.Volume * MasterVolume
	if Gain <= 0 then return StopPatch(Track) end

	local Dir = ToSource:GetNormalized()
	local Listener = ListenerVelocity:Dot(Dir)
	local Receding = Velocity:Dot(Dir)
	local Shift = (SoundSpeed + Listener) / math.max(SoundSpeed + Receding, SoundSpeed * 0.1)
	local Pitch = math.Round(100 * math.Clamp(Shift, 0.5, 2))

	if not IsValid(Track.Emitter) then
		StopPatch(Track)
		Track.Emitter = ClientsideModel("models/hunter/plates/plate.mdl")
		if not IsValid(Track.Emitter) then return end
		Track.Emitter:SetNoDraw(true)
	end

	Track.Emitter:SetPos(Pos)

	if not Track.Patch then
		local Patch = CreateSound(Track.Emitter, FlightSound)
		if not Patch then return end

		Track.Patch = Patch
		Patch:SetSoundLevel(100)
		Patch:PlayEx(Gain, Pitch)
	else
		Track.Patch:ChangePitch(Pitch, SampleInterval)
		Track.Patch:ChangeVolume(Gain, SampleInterval)
	end
end

local LastTime, LastEar

hook.Add("Think", "ACE_MissileFlightSound", function()
	if not Tracks[1] then
		LastTime = nil
		return
	end

	local Now = CurTime()
	if LastTime and Now - LastTime < SampleInterval then return end

	local Ear = EyePos()
	local Dt = LastTime and Now - LastTime
	local ListenerVelocity = Dt and Dt <= 0.5 and (Ear - LastEar) / Dt or Vector()
	local MasterVolume = GetConVar("ace_sound_volume"):GetInt() / 100
	LastTime, LastEar = Now, Ear

	for i = #Tracks, 1, -1 do
		local Track = Tracks[i]
		Record(Track, Now)
		Play(Track, Ear, ListenerVelocity, Now, MasterVolume)

		-- Done once the last sound the missile made has reached the listener
		local Last = Track.Samples[#Track.Samples]
		if not Track.Missile and (not Last or Now >= ArrivalTime(Last, Ear) or Now - Last.Time > HistoryTime) then
			RemoveTrack(i)
		end
	end
end)

hook.Add("PostCleanupMap", "ACE_MissileFlightSound", function()
	for i = #Tracks, 1, -1 do
		RemoveTrack(i)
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
