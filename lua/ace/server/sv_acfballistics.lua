--[[------------------------------------------------------------------------------------------------
	SV_BALLISTICS.LUA
]]--------------------------------------------------------------------------------------------------
-- Reuse trace state; the result table is overwritten by each trace.
local FlightRes = { }
local FlightTr = { output = FlightRes }

local Gravity = -GetConVar("sv_gravity"):GetInt()
local GravityVector = Vector(0, 0, Gravity)
ACE.BallisticsGravity = Gravity
ACE.BallisticsGravityVector = GravityVector
cvars.AddChangeCallback("sv_gravity", function(_, _, Value)
	Gravity = -tonumber(Value)
	GravityVector = Vector(0, 0, Gravity)
	ACE.BallisticsGravity = Gravity
	ACE.BallisticsGravityVector = GravityVector
end, "ACE_BallisticsGravity")
local ActiveBullets = {}
local ActiveCount = 0
local CurrentBallisticsFrame = ACE.BallisticsFrame or 0
local ManagingBullets = false
local CurrentActiveSlot = 0
ACE.BallisticsFrame = CurrentBallisticsFrame

ACE.BallisticsLimits = ACE.BallisticsLimits or {
	VisibilityRetries = 50,
	Impacts = 100,
}

ACE.BallisticsStats = ACE.BallisticsStats or {
	Frames = 0,
	ActivePeak = 0,
	TraceCalls = 0,
	VisibilityRetries = 0,
	Impacts = 0,
}

function ACE.GetBallisticsStats()
	return table.Copy(ACE.BallisticsStats)
end

function ACE.ResetBallisticsStats()
	for Key in pairs(ACE.BallisticsStats) do
		ACE.BallisticsStats[Key] = 0
	end
end

local DebugConVar = GetConVar("ace_ballistics_debug") or CreateConVar(
	"ace_ballistics_debug", "0", FCVAR_ARCHIVE, "Enable server-side ACE ballistics debug overlays."
)

local function BallisticsDebug()
	return DebugConVar:GetBool()
end

local FilterGraceTicks = 1

local function BuildLaunchFilter(Filter, Existing)
	if istable(Existing) and not table.IsEmpty(Existing) then return Existing end
	if not istable(Filter) then return {} end

	local LaunchFilter = {}
	for Index = 1, #Filter do
		if Filter[Index] then LaunchFilter[Filter[Index]] = true end
	end

	for Ent, Included in pairs(Filter) do
		if Included and not isnumber(Ent) then
			LaunchFilter[Ent] = true
		end
	end

	return LaunchFilter
end

local function BulletFilterEntity(Bullet, Ent)
	local Filter = Bullet.Filter
	if not istable(Filter) then return true end

	if Bullet.FilterExpired then
		if Filter[Ent] then return false end
		for Index = 1, #Filter do
			if Filter[Index] == Ent then return false end
		end
		return true
	end

	local IsLaunchEntity = Bullet.LaunchFilter[Ent]
	if IsLaunchEntity then
		Bullet.FilterLastUsedFrame = CurrentBallisticsFrame
		return false
	end

	if Bullet.LiveFilter and Bullet.LiveFilter[Ent] then return false end

	if #Filter ~= Bullet.FilterInitialLength then
		for Index = 1, #Filter do
			if Filter[Index] == Ent then return false end
		end
	end

	return true
end

local function DeactivateBulletFilter(Bullet)
	local Filter = Bullet.Filter
	local LaunchFilter = Bullet.LaunchFilter
	local DynamicFilter = {}
	local LaunchCounts = {}

	if istable(Filter) then
		for Index = 1, #Filter do
			local Ent = Filter[Index]
			if LaunchFilter[Ent] then
				LaunchCounts[Ent] = (LaunchCounts[Ent] or 0) + 1
			else
				DynamicFilter[#DynamicFilter + 1] = Ent
			end
		end
	end

	for Ent, Count in pairs(LaunchCounts) do
		if Count > 1 then DynamicFilter[#DynamicFilter + 1] = Ent end
	end

	Bullet.Filter = DynamicFilter
	Bullet.FilterActive = false
	Bullet.FilterExpired = true
	Bullet.LaunchFilter = nil
end

local function InitializeBulletFilter(Bullet)
	local Filter = Bullet.Filter
	Bullet.TraceFilter = function(Ent)
		return BulletFilterEntity(Bullet, Ent)
	end

	if Bullet.FilterExpired then
		Bullet.FilterActive = false
		return
	end

	Bullet.FilterActive = istable(Filter) and #Filter > 0
	-- The first trace happens during creation; give one subsequent managed tick
	-- without filter use before deactivating the launch filter.
	Bullet.FilterUnusedTicks = -1
	Bullet.LaunchFilter = BuildLaunchFilter(Filter, Bullet.LaunchFilter)
	Bullet.LiveFilter = Bullet.LiveFilter or Filter
	Bullet.FilterInitialLength = istable(Filter) and #Filter or 0

end

local function UpdateBulletFilter(Bullet)
	if not Bullet.FilterActive then return end
	if Bullet.FilterLastUpdateFrame == CurrentBallisticsFrame then return end
	Bullet.FilterLastUpdateFrame = CurrentBallisticsFrame

	if Bullet.FilterLastUsedFrame == CurrentBallisticsFrame - 1 then
		Bullet.FilterUnusedTicks = 0
	else
		Bullet.FilterUnusedTicks = (Bullet.FilterUnusedTicks or 0) + 1
		if Bullet.FilterUnusedTicks >= FilterGraceTicks then
			DeactivateBulletFilter(Bullet)
		end
	end
end

function ACE.AcquireBullet(BulletData)
	local Filter = BulletData.Filter
	local LaunchFilter = BulletData.LaunchFilter
	local Acquired = {}
	for Key, Value in pairs(BulletData) do
		if Key ~= "Filter" and Key ~= "LaunchFilter" and Key ~= "LiveFilter" then
			Acquired[Key] = istable(Value) and table.Copy(Value) or Value
		end
	end

	Acquired.Filter = istable(Filter) and table.Copy(Filter) or Filter
	Acquired.LaunchFilter = LaunchFilter
	Acquired.LiveFilter = BulletData.LiveFilter or Filter
	return Acquired
end

function ACE.RegisterBullet(Index, Bullet)
	if Bullet.ActiveSlot then return end
	local Existing = ACE.Bullet[Index]
	if Existing and Existing ~= Bullet then ACE.RemoveBullet(Index) end

	ActiveCount = ActiveCount + 1
	ActiveBullets[ActiveCount] = Index
	Bullet.ActiveSlot = ActiveCount
	InitializeBulletFilter(Bullet)
	ACE.Bullet[Index] = Bullet
end

local function RebuildActiveBulletRegistry()
	for Key in pairs(ActiveBullets) do
		ActiveBullets[Key] = nil
	end
	ActiveCount = 0

	for Index, Bullet in pairs(ACE.Bullet) do
		if Bullet then
			InitializeBulletFilter(Bullet)
			ActiveCount = ActiveCount + 1
			ActiveBullets[ActiveCount] = Index
			Bullet.ActiveSlot = ActiveCount
		end
	end
end

local function UnregisterBullet(Bullet)
	local Slot = Bullet and Bullet.ActiveSlot
	if not Slot then return end

	local LastIndex = ActiveBullets[ActiveCount]
	ActiveBullets[Slot] = LastIndex
	ActiveBullets[ActiveCount] = nil
	ActiveCount = ActiveCount - 1
	if ManagingBullets and Slot < CurrentActiveSlot then
		CurrentActiveSlot = Slot
	end

	local LastBullet = ACE.Bullet[LastIndex]
	if LastBullet then LastBullet.ActiveSlot = Slot end
	Bullet.ActiveSlot = nil
end

--[[------------------------------------------------------------------------------------------------
	DEBUG CONFIG
]]--------------------------------------------------------------------------------------------------
local DebugTime = 1

--[[------------------------------------------------------------------------------------------------
	creates a new bullet being fired
]]--------------------------------------------------------------------------------------------------
function ACE.CreateBullet( BulletData )

	-- Increment the index
	ACE.CurBulletIndex = ACE.CurBulletIndex + 1

	if ACE.CurBulletIndex > ACE.BulletIndexLimit then
		ACE.CurBulletIndex = 1
	end

	BulletData = ACE.AcquireBullet(BulletData)

	--Those are BulletData settings that are global and shouldn't change round to round
	BulletData.Gravity       = Gravity
	BulletData.Accel         = GravityVector
	BulletData.LastThink     = ACE.SysTime
	BulletData.FlightTime    = 0
	BulletData.TraceBackComp = 0

	BulletData.FuseLength	= type(BulletData.FuseLength) == "number" and BulletData.FuseLength or 0

	--Check the Gun's velocity and add a modifier to the flighttime so the traceback system doesn't hit the originating contraption if it's moving along the shell path
	local Parent = ACE.GetPhysicalParent(BulletData.Gun)

	if IsValid(Parent) then
		local physObj = Parent:GetPhysicsObject()
		if IsValid(physObj) then
			BulletData.TraceBackComp = math.max(physObj:GetVelocity():Dot(BulletData.Flight:GetNormalized()),0)
		end
	end

	BulletData.Filter = BulletData.Filter or {}

	local Gun = BulletData.Gun
	local HasGun = false
	for Index = 1, #BulletData.Filter do
		if BulletData.Filter[Index] == Gun then
			HasGun = true
			break
		end
	end

	if Gun and not HasGun then
		BulletData.Filter[#BulletData.Filter + 1] = Gun
	end

	BulletData.LaunchFilter = BuildLaunchFilter(BulletData.Filter, BulletData.LaunchFilter)

	BulletData.Index		= ACE.CurBulletIndex
	BulletData.ActiveFrame = CurrentBallisticsFrame
	ACE.RegisterBullet(ACE.CurBulletIndex, BulletData)
	ACE.BulletClient( ACE.CurBulletIndex, ACE.Bullet[ACE.CurBulletIndex], "Init" , 0 )
	ACE.CalcBulletFlight( ACE.CurBulletIndex, ACE.Bullet[ACE.CurBulletIndex] )

	hook.Run("ACE_OnBulletCreation", ACE.CurBulletIndex, ACE.Bullet[ACE.CurBulletIndex] or BulletData)
	hook.Run("ACEOnBulletCreation", ACE.CurBulletIndex, ACE.Bullet[ACE.CurBulletIndex] or BulletData)

	return BulletData.LaunchFilter
end

--[[------------------------------------------------------------------------------------------------
	global update function where acf updates ALL bullets at once.
	this runs once per tick, handling bullet physics for all bullets in table.
]]--------------------------------------------------------------------------------------------------
function ACE.ManageBullets()

	ACE.BallisticsStats.Frames = ACE.BallisticsStats.Frames + 1
	CurrentBallisticsFrame = CurrentBallisticsFrame + 1
	ACE.BallisticsFrame = CurrentBallisticsFrame
	if ActiveCount == 0 then return end
	if ActiveCount > ACE.BallisticsStats.ActivePeak then ACE.BallisticsStats.ActivePeak = ActiveCount end

	local Frame = CurrentBallisticsFrame
	local Slot = 1
	ManagingBullets = true
	while Slot <= ActiveCount do
		CurrentActiveSlot = Slot
		local Index = ActiveBullets[Slot]
		local Bullet = ACE.Bullet[Index]
		if Bullet then
			UpdateBulletFilter(Bullet)
			if Bullet.ActiveFrame ~= Frame then
				Bullet.ActiveFrame = Frame
				if not Bullet.HandlesOwnIteration then
					ACE.CalcBulletFlight(Index, Bullet)
				end
			end
		end
		if CurrentActiveSlot < Slot then
			Slot = CurrentActiveSlot
		elseif ActiveBullets[Slot] == Index then
			Slot = Slot + 1
		end
	end
	ManagingBullets = false
	CurrentActiveSlot = 0
end
hook.Remove( "Tick", "ACE_ManageBullets" )
hook.Add("Tick", "ACE_ManageBullets", ACE.ManageBullets)

--[[------------------------------------------------------------------------------------------------
	removes the bullet from acf
]]--------------------------------------------------------------------------------------------------
function ACE.RemoveBullet( Index )

	local Bullet = ACE.Bullet[Index]
	ACE.Bullet[Index] = nil
	if Bullet then
		UnregisterBullet(Bullet)
		if Bullet.OnRemoved then Bullet:OnRemoved() end
	end

	hook.Run("ACE_OnBulletRemoved", Index, Bullet)
	hook.Run("ACEOnBulletRemoved", Index, Bullet)
end

RebuildActiveBulletRegistry()

--[[------------------------------------------------------------------------------------------------
	checks the visclips of an entity, to determine if round should pass through or not.
	ignores anything that's not a prop (acf components, seats) or with nil volume (makesphere props)
]]--------------------------------------------------------------------------------------------------

local ValidClipEnts = {
	["prop_physics"]             = true,
	["primitive_shape"]          = true,
	["primitive_airfoil"]        = true,
	["primitive_rail_slider"]    = true,
	["primitive_slider"]         = true,
	["primitive_ladder"]         = true
}

function ACE.CheckClips( Ent, HitPos )

	if not IsValid(Ent) or Ent.ClipData == nil then return false end		-- only valid visclipped ents
	if not ValidClipEnts[Ent:GetClass()] then return false end			-- only props
	local phys = Ent:GetPhysicsObject()
	if not IsValid(phys) or phys:GetVolume() == nil then return false end	-- makesphere

	local normal
	local origin

	for i = 1, #Ent.ClipData do

		local ClipData = Ent.ClipData[i]

		normal = Ent:LocalToWorldAngles(ClipData.n):Forward()
		origin = Ent:LocalToWorld(Ent:OBBCenter()) + normal * ClipData.d
		--debugoverlay.BoxAngles( origin, Vector(0,-24,-24), Vector(1,24,24), Ent:LocalToWorldAngles(ClipData["n"]), 15, Color(255,0,0,32) )
		if not ClipData.physics and normal:Dot((origin - HitPos):GetNormalized()) > 0 then return true end  --Since tracehull/traceline transition during impacts, this can be 0 with no issues
	end

	return false
end

do

	local PhysVel = ACE.PhysMaxVel * 0.025

	--[[------------------------------------------------------------------------------------------------
	handles non-terminal ballistics and fusing of bullets
	]]--------------------------------------------------------------------------------------------------
	function ACE.CalcBulletFlight( Index, Bullet, BackTraceOverride )

		-- perf concern: use direct function call stored on bullet over hook system.
		if Bullet.PreCalcFlight then Bullet:PreCalcFlight() end

		if not Bullet.LastThink then ACE.RemoveBullet( Index ) end

		if BackTraceOverride then Bullet.FlightTime = 0 end
		Bullet.DeltaTime = ACE.SysTime - Bullet.LastThink

		local NormFlight = Bullet.Flight:GetNormalized()
		local FlightLength = Bullet.Flight:Length()

		local WaterTr = { }
		WaterTr.start = Bullet.Pos
		WaterTr.endpos = Bullet.Pos + NormFlight * 1
		WaterTr.mask = MASK_WATER
		ACE.BallisticsStats.TraceCalls = ACE.BallisticsStats.TraceCalls + 1
		local Water = util.TraceLine( WaterTr )


		Bullet.UnderWater = false

		if Water.HitWorld and Water.StartSolid then
				Bullet.UnderWater = true
		end

		--actual motion of the bullet
		local Drag		=  (Bullet.DragCoef * FlightLength^2) / ACE.GetDragDiv()
		if Bullet.UnderWater then
			Drag = Drag * 800
		end
		local ClampFlight = FlightLength * 0.9
		Drag = NormFlight * math.min(Drag * Bullet.DeltaTime, ClampFlight)
		Bullet.NextPos	= Bullet.Pos + (Bullet.Flight * ACE.VelScale * Bullet.DeltaTime)																								-- Calculates the next shell position
		Bullet.Flight	= Bullet.Flight + (Bullet.Accel * Bullet.DeltaTime - Drag)

		-- Used for trace
		local Flightnorm  = NormFlight

		Bullet.StartTrace = Bullet.Pos - Flightnorm * math.min( PhysVel, Bullet.FlightTime * FlightLength - Bullet.TraceBackComp * Bullet.DeltaTime )
		Bullet.EndTrace	= Bullet.NextPos + Flightnorm * PhysVel

	if BallisticsDebug() then
		debugoverlay.Cross(Bullet.Pos,5,DebugTime,Color(255,255,255) ) --true start
		debugoverlay.Line(Bullet.Pos, Bullet.NextPos, DebugTime, Color(0,255,0), true ) -- the predicted trayectory.
		debugoverlay.Line(Bullet.StartTrace, Bullet.EndTrace, DebugTime, Color(255, 255, 0)) -- the real trace detection.
	end

		--updating timestep timers
		Bullet.LastThink = ACE.SysTime
		Bullet.FlightTime = Bullet.FlightTime + Bullet.DeltaTime

		ACE.DoBulletsFlight( Index, Bullet )

		-- perf concern: use direct function call stored on bullet over hook system.
		if Bullet.PostCalcFlight then
			Bullet:PostCalcFlight()
		end
	end

end

--[[------------------------------------------------------------------------------------------------
	handles bullet terminal ballistics, fusing, and visclip checking
]]--------------------------------------------------------------------------------------------------
do

	local function PerformTrace( Bullet )

		-- perform the trace for damage
		local RetryTrace = true

		--compensation
		FlightTr.start	= Bullet.StartTrace
		FlightTr.endpos	= Bullet.EndTrace

		-- Disabled since, for some reason, MASK_SHOT caused issues with bullets bypassing things should not (parented props if the tracehull had mins/maxs at 0,0,0). WHY??
		--FlightTr.mask	= Bullet.Caliber <= 3 and MASK_SHOT or MASK_SOLID -- cals 30mm and smaller will pass through things like chain link fences

		--FlightTr.mask = MASK_SHOT -- Enable this to see the weird side

		local TROffset = 0.235 * Bullet.Caliber / 1.14142 --Square circumscribed by circle. 1.14142 is an aproximation of sqrt 2. Radius and divide by 2 for min/max cancel.
		FlightTr.maxs = Vector(TROffset, TROffset, TROffset)
		FlightTr.mins = -FlightTr.maxs

		if BallisticsDebug() then
			debugoverlay.Box( Bullet.Pos, FlightTr.mins, FlightTr.maxs, DebugTime, Color(255,100,0, 100) )
		end
		--debugoverlay.Cross( FlightTr.start, 10, 20, Color(255,0,0), true )
		--debugoverlay.Cross( FlightTr.endpos, 10, 20, Color(0,255,0), true )

		-- Table to hold temporary filter keys that should be removed after the below while loop is completed
		if not Bullet.FilterKeysToRemove then Bullet.FilterKeysToRemove = {} end
		for k, Ent in ipairs(Bullet.FilterKeysToRemove) do
			for Index = #Bullet.Filter, 1, -1 do
				if Bullet.Filter[Index] == Ent then
					table.remove(Bullet.Filter, Index)
					break
				end
			end
			Bullet.FilterKeysToRemove[k] = nil
		end

		FlightTr.filter = Bullet.TraceFilter

		local visCount = 0

		--if trace hits clipped part of prop, add prop to trace filter and retry
		while RetryTrace and visCount < ACE.BallisticsLimits.VisibilityRetries do
			-- Disables so we dont overloop it again
			RetryTrace		= false

			-- Defining tracehull at first instance. If you want serious cases, change this to traceline
			ACE.BallisticsStats.TraceCalls = ACE.BallisticsStats.TraceCalls + 1
			util.TraceHull(FlightTr)
			--util.TraceLine(FlightTr)

			--if our shell hits visclips, convert the tracehull on traceline.
			if ACE.CheckClips( FlightRes.Entity, FlightRes.HitPos ) then

				--print("") -- not wanting linter annoys me.
				-- trace result is stored in supplied output FlightRes (at top of file)
				ACE.BallisticsStats.TraceCalls = ACE.BallisticsStats.TraceCalls + 1
				util.TraceLine(FlightTr)

				-- if our traceline doesnt detect anything after conversion, revert it to tracehull again. This should fix the 1 in 1 billon issue.
				if not FlightRes.HitNonWorld then

					-- The traceline function overrides the mins/maxs. So i must redefine them again here.
					FlightTr.maxs = Vector(TROffset, TROffset, TROffset)
					FlightTr.mins = -FlightTr.maxs
					ACE.BallisticsStats.TraceCalls = ACE.BallisticsStats.TraceCalls + 1
					util.TraceHull(FlightTr)
				end
			end

			--We hit something that's not world, if it's visclipped, filter it out and retry
			if FlightRes.HitNonWorld and ACE.CheckClips( FlightRes.Entity, FlightRes.HitPos ) then	--our shells hit the visclip as traceline, no more double bounds.

				table.insert( Bullet.Filter, FlightRes.Entity )
				RetryTrace = true	--re-enabled for retry trace. Bullet will start as tracehull again unless other visclip is detected!

				-- Counts the amount of passed visclips during this tick. The loop will break if the limit is passed
				visCount = visCount + 1
				ACE.BallisticsStats.VisibilityRetries = ACE.BallisticsStats.VisibilityRetries + 1
			end

			-- If we hit a player or NPC, we need to retry the trace as a TraceLine
			-- TraceHull hits player's physics collision boxes rather than proper hitboxes, causing near miss shots to hit
			local HitEnt = FlightRes.Entity
			if FlightRes.HitNonWorld and (HitEnt:IsPlayer() or HitEnt:IsNPC()) then

				FlightTr.output = nil
				ACE.BallisticsStats.TraceCalls = ACE.BallisticsStats.TraceCalls + 1
				local PlayerHitCheck = util.LegacyTraceLine(FlightTr) --new hit ent after traceline conversion
				FlightTr.output = FlightRes

				if HitEnt ~= PlayerHitCheck.Entity then
					table.insert(Bullet.Filter, HitEnt)
					table.insert(Bullet.FilterKeysToRemove, HitEnt)

					RetryTrace = true

					-- Counts the amount of passed visclips during this tick. The loop will break if the limit is passed
					visCount = visCount + 1
					ACE.BallisticsStats.VisibilityRetries = ACE.BallisticsStats.VisibilityRetries + 1
				end
				FlightRes.HitGroup = PlayerHitCheck.HitGroup
			end
		end

		--print("Count: " .. visCount)
	end

	do

		local Hit_Resolutions = {

------------ Called and performed when the bullet was told to penetrate ------------

			Penetrated = function(Index, Bullet, FlightRes, type)

				hook.Run("ACE_OnBulletPenetrated", Index, Bullet, FlightRes)
				hook.Run("ACEOnBulletPenetrated", Index, Bullet, FlightRes)

				if Bullet.OnPenetrated then
					Bullet.OnPenetrated(Index, Bullet, FlightRes)
				end

				local isProp = (type == "propimpact")

				if isProp then

					Bullet.ImpactCount = (Bullet.ImpactCount or 0) + 1

					--Removes the bullet if it could impact more than the specified
					ACE.BallisticsStats.Impacts = ACE.BallisticsStats.Impacts + 1
					if Bullet.ImpactCount and Bullet.ImpactCount > ACE.BallisticsLimits.Impacts then

						ACE.BulletClient( Index, Bullet, "Update" , 1 , FlightRes.HitPos  )
						ACE.BulletEndFlight = ACE.RoundTypes[Bullet.Type]["endflight"]
						ACE.BulletEndFlight( Index, Bullet, FlightRes.HitPos, FlightRes.HitNormal )
					else

						ACE.BulletClient( Index, Bullet, "Update" , 2 , FlightRes.HitPos  )
						ACE.DoBulletsFlight( Index, Bullet )
					end
				else

					ACE.BulletClient( Index, Bullet, "Update" , 2 , FlightRes.HitPos  )
					--ACE_CalcBulletFlight( Index, Bullet, true )		--The world ain't going to move, so we say True for the backtrace override
					ACE.CalcBulletFlight( Index, Bullet, true )		--Backtrace needed for world penetration effects
				end
			end,

------------ Called and performed when the bullet was told to ricochet ------------

			Ricochet = function(Index, Bullet, FlightRes, type)

				hook.Run("ACE_OnBulletRicochet", Index, Bullet, FlightRes)
				hook.Run("ACEOnBulletRicochet", Index, Bullet, FlightRes)

				if Bullet.OnRicocheted then
					Bullet.OnRicocheted(Index, Bullet, FlightRes)
				end

				local isProp = (type == "propimpact")

				if isProp then
					Bullet.ImpactCount = (Bullet.ImpactCount or 0) + 1
				end

				--Removes the bullet if it could impact more than the specified
				ACE.BallisticsStats.Impacts = ACE.BallisticsStats.Impacts + 1
				if Bullet.ImpactCount and Bullet.ImpactCount > ACE.BallisticsLimits.Impacts then

					ACE.BulletClient( Index, Bullet, "Update" , 1 , FlightRes.HitPos  )
					ACE.BulletEndFlight = ACE.RoundTypes[Bullet.Type]["endflight"]
					ACE.BulletEndFlight( Index, Bullet, FlightRes.HitPos, FlightRes.HitNormal )
				else

					ACE.BulletClient( Index, Bullet, "Update" , 3 , FlightRes.HitPos  )
					ACE.CalcBulletFlight( Index, Bullet, true )
				end
			end,

------------ Called and performed when the bullet was told to stop there. Nothing else ------------

			Hit = function(Index, Bullet, FlightRes, _)

				hook.Run("ACE_OnBulletHit", Index, Bullet, FlightRes)
				hook.Run("ACEOnBulletHit", Index, Bullet, FlightRes)

				if Bullet.OnEndFlight then
					Bullet.OnEndFlight(Index, Bullet, FlightRes)
				end

				ACE.BulletClient( Index, Bullet, "Update" , 1 , FlightRes.HitPos  )
				ACE.BulletEndFlight = ACE.RoundTypes[Bullet.Type]["endflight"]
				ACE.BulletEndFlight( Index, Bullet, FlightRes.HitPos, FlightRes.HitNormal )

			end
		}

		function ACE.PerformHitResolution( Index, Bullet, FlightRes, Retry, Type )
			Hit_Resolutions[Retry or "Hit"](Index, Bullet, FlightRes, Type)
		end
	end

	function ACE.DoBulletsFlight( Index, Bullet )

		local CanDo = hook.Run("ACE_BulletsFlight", Index, Bullet )
		if CanDo == false then return end

		PerformTrace( Bullet )

		--Fuse detonation. Note: Its possible that the bullet prefers to hit the incoming prop instead of detonate. Not a big concern.
		if Bullet.FuseLength and Bullet.FuseLength > 0 and Bullet.FlightTime > Bullet.FuseLength then

			local Diff         = Bullet.FlightTime - Bullet.FuseLength
			local ratio        = 1 - (Diff / Bullet.DeltaTime)
			local ScaledPos    = LerpVector(ratio, Bullet.Pos, Bullet.NextPos)

			if FlightRes.Hit and FlightRes.Fraction < ratio or Bullet.HasPenned then
				ScaledPos = FlightRes.HitPos
			end

			if not util.IsInWorld(ScaledPos) then
				ACE.RemoveBullet( Index )
			else

			if Bullet.OnEndFlight then
				Bullet.OnEndFlight(Index, Bullet, nil)
			end -- nil was flightres, garbage data this early in code

				ACE.BulletClient( Index, Bullet, "Update" , 1 , ScaledPos  ) -- defined at bottom
				ACE.BulletEndFlight = ACE.RoundTypes[Bullet.Type]["endflight"]
				ACE.BulletEndFlight( Index, Bullet, ScaledPos, Bullet.Flight:GetNormalized() )

				if BallisticsDebug() then
					debugoverlay.Sphere(ScaledPos, 10, DebugTime, Color(255,100,0,255) )
					debugoverlay.Text(ScaledPos, "Orange Sphere: Bullet Detonated here!", DebugTime )
				end

			end

			return
		end

		ACE.DoOnBulletFlight = ACE.RoundTypes[Bullet.Type]["onbulletflight"]
		if ACE.DoOnBulletFlight then
			ACE.DoOnBulletFlight( Index, Bullet)
		end

		--if we're out of skybox, keep calculating position.  If we have too long out of skybox, remove bullet
		if Bullet.SkyLvL then

			--We don't want to calculate bullets that will never come back to map
			if (ACE.CurTime - Bullet.LifeTime) > 100 then
				ACE.RemoveBullet( Index )
				return
			end

			--We don't want rounds to hit the skybox top, but to pass through and come back down
			if Bullet.NextPos.z + ACE.SkyboxGraceZone > Bullet.SkyLvL then --add in a bit of grace zone
				Bullet.Pos = Bullet.NextPos
				return

			--We do want rounds outside of the world but not skybox top to be deleted
			elseif not util.IsInWorld(Bullet.NextPos) then
				ACE.RemoveBullet( Index )
				return
			--We fall back to this default
			else
				Bullet.SkyLvL         = nil
				Bullet.LifeTime       = nil
				Bullet.Pos            = Bullet.NextPos
				Bullet.SkipNextHit    = true
				return
			end
		end

		--bullet is told to ignore the next hit, so it does and resets flag
		if Bullet.SkipNextHit then

			if not FlightRes.StartSolid and not FlightRes.HitNoDraw then Bullet.SkipNextHit = nil end
			Bullet.Pos = Bullet.NextPos

		--bullet hit something that isn't world and is allowed to hit
		elseif FlightRes.HitNonWorld then

			--If we hit stuff then send the resolution to the bullets damage function
			ACE.BulletPropImpact = ACE.RoundTypes[Bullet.Type]["propimpact"]

			--Added to calculate change in shell velocity through air gaps. Required for HEAT jet dissipation since a HEAT jet can move through most tanks in 1 tick.
			local DTImpact = ((FlightRes.HitPos - Bullet.Pos):Length() / (Bullet.Flight * ACE.VelScale * engine.TickInterval()):Length()) * engine.TickInterval() --i would rather use tickinterval over deltatime

			--Gets the distance the bullet traveled and divides it by the distance the bullet should have traveled during deltatime. Used to calculate drag time.
			local Drag = Bullet.Flight:GetNormalized() * (Bullet.DragCoef * Bullet.Flight:LengthSqr()) / ACE.GetDragDiv()

			Bullet.Flight = Bullet.Flight - Drag * DTImpact

			local Retry = ACE.BulletPropImpact( Index, Bullet, FlightRes.Entity , FlightRes.HitNormal , FlightRes.HitPos , FlightRes.HitGroup )

			--don't process ACE.TraceFilter ents
			if ACE.TraceFilter[FlightRes.Entity:GetClass()] and Retry == "Penetrated" then
				Retry = false
			end

			--If we should do the same trace again, then do so
			ACE.PerformHitResolution(Index, Bullet, FlightRes, Retry, "propimpact")

		--bullet hit the world
		elseif FlightRes.HitWorld then

			--If we hit the world then try to see if it's thin enough to penetrate
			if not FlightRes.HitSky then

			ACE.BulletWorldImpact = ACE.RoundTypes[Bullet.Type]["worldimpact"]

				local Retry = ACE.BulletWorldImpact( Index, Bullet, FlightRes.HitPos, FlightRes.HitNormal )

				--If we should do the same trace again, then do so
				ACE.PerformHitResolution(Index, Bullet, FlightRes, Retry, "worldimpact")

			--hit skybox
			else
				--We will keep this disabled for infinite maps
				if not InfMap then

					--only if leaving top of skybox
					if Bullet.Caliber >= 5 and FlightRes.HitNormal == Vector(0,0,-1) then
						Bullet.SkyLvL   = FlightRes.HitPos.z				-- Lets save height on which bullet went through skybox. So it will start tracing after falling bellow this level. This will prevent from hitting higher levels of map
						Bullet.LifeTime = ACE.CurTime
						Bullet.Pos      = Bullet.NextPos
					else
						ACE.RemoveBullet( Index )
						return
					end
				end
			end

		--bullet hit nothing, keep flying
		else
			--If its an infinite map. Remove any bullet if it passed 1 source map distance
			if InfMap and Bullet.NextPos.z < (-32760 * 2) then
				ACE.RemoveBullet( Index )
				return
			end

			Bullet.Pos = Bullet.NextPos

		end

		--Vignette: screen darken for players near impact
		if FlightRes.Hit and FlightRes.HitPos then
			local vitDist = math.max(Bullet.Caliber * 110, 110)
			local vitDistSqr = vitDist * vitDist
			local vitStrength

			if Bullet.Caliber >= 1 then
				vitStrength = 1 * Bullet.Caliber
			else
				vitStrength = 1
			end

			local vitGunUser = IsValid(Bullet.Gun) and Bullet.Gun:GetOwner()
			local vitGunUserIsPlayer = IsValid(vitGunUser) and vitGunUser:IsPlayer()

			for _, ply in ipairs(player.GetAll()) do
				if (not vitGunUserIsPlayer or ply ~= vitGunUser) and not ply:HasGodMode() then
					local distSqr = ply:GetPos():DistToSqr(FlightRes.HitPos)

					if distSqr <= vitDistSqr then
						net.Start("ACE_Vignette")
						net.WriteFloat(vitStrength)
						net.Send(ply)

						local PunchStrength = math.max(Bullet.Caliber * 1.5, 1.5)
						ply:ViewPunch(Angle(
							-PunchStrength * math.Rand(1.5, -1.5),
							math.Rand(-PunchStrength * 0.7, PunchStrength * 0.7),
							math.Rand(-PunchStrength * 0.3, PunchStrength * 0.3)
						))
					end
				end
			end
		end

		--Suppression: applies a random viewpunch to players near the bullet's flight path
		if not Bullet.SuppressedPlayers then
			Bullet.SuppressedPlayers = {}
		end

		if not Bullet.IsMissile then
			local SqrtSpeed = Bullet.Flight:LengthSqr()

			if SqrtSpeed >= 2500 then
				local MaxDist = math.max(200, 200)
				local MaxDistSqr = MaxDist * MaxDist

				local GunUser = IsValid(Bullet.Gun) and Bullet.Gun:GetOwner()
				local GunUserIsPlayer = IsValid(GunUser) and GunUser:IsPlayer()

				for _, ply in ipairs(player.GetAll()) do
					local SkipOwner = GunUserIsPlayer and ply == GunUser

					if not SkipOwner and not ply:HasGodMode() and not Bullet.SuppressedPlayers[ply] then
						local DistSqr = ply:GetPos():DistToSqr(Bullet.Pos)

						if DistSqr <= MaxDistSqr then
							local PunchStrength

							if Bullet.Caliber >= 1 then
								PunchStrength = 1 * Bullet.Caliber
							else
								PunchStrength = 1 * Bullet.Caliber
							end

							ply:ViewPunch(Angle(
								-PunchStrength * math.Rand(1.5, -1.5),
								math.Rand(-PunchStrength * 0.7, PunchStrength * 0.7),
								math.Rand(-PunchStrength * 0.3, PunchStrength * 0.3)
							))

							Bullet.SuppressedPlayers[ply] = true
						end
					end
				end
			end
		end
	end

end

--[[------------------------------------------------------------------------------------------------
	Provides the data for the bullet effect
]]--------------------------------------------------------------------------------------------------
function ACE.BulletClient( Index, Bullet, Type, Hit, HitPos )

	--Uncheck this to disable effects
	--if Index then return end
	if Type == "Update" then
	local Effect = EffectData()

		Effect:SetMaterialIndex( Index )	--Bulet Index
		Effect:SetStart( Bullet.Flight / 10 ) --Bullet Direction

		if Hit > 0 then	-- If there is a hit then set the effect pos to the impact pos instead of the retry pos
			Effect:SetOrigin( HitPos )	--Bullet Pos
		else
			Effect:SetOrigin( Bullet.Pos )
		end

		Effect:SetScale( Hit )  --Hit Type
		Effect:SetRadius( math.min( Bullet.PenArmour or 1023, 1023 ) )
		Bullet.PenArmour = nil
		util.Effect( "ACE_BulletEffect", Effect, true, true )

	elseif Type == "Init" then

		local IsMissile

		if not IsValid(Bullet.Gun) or Bullet.Gun:GetClass() == "ace_missile" then
			IsMissile = 1
		end

		local Effect = EffectData()
			Effect:SetMaterialIndex( Index )	--Bullet Index
			Effect:SetStart( Bullet.Flight / 10 )	--Bullet Direction
			Effect:SetOrigin( Bullet.Pos )
			Effect:SetEntity( Entity(Bullet["Crate"]) )
			Effect:SetScale( 0 )
			Effect:SetAttachment( IsMissile or 0 )
		util.Effect( "ACE_BulletEffect", Effect, true, true )

	end
end

--Example Missiledata
--[[
MDat = {
	Owner = nil,
	Launcher = nil,

	Pos = Vector(0,0,0),
	Ang = Angle(0,0,0),

	Mdl = "models/missiles/mgm51.mdl",

	TurnRate = 0,
	FinMul = 0,
	ThrusterTurnRate = 0,

	Thrust = 85,
	BurnTime = 3,
	MotorDelay = 0,
	Drag = 0,

	BoostThrust = 0,
	BoostTime = 0,
	BoostDelay = 0,

	InitialVelocity = 0,
	HasInertial = false,
	HasDatalink = false,

	ArmDelay = 0.3,
	DelayPrediction = 0.5,
	ArmorThickness = 8
}
]]--

function ACE.GenerateMissile(MissileData,Crate,BData) --Shorthand function for generating and launching a missile without a rack.

	if not IsValid(Crate) then return false end

	local ply = MissileData.Owner
	--print(ply)

	local missile = ents.Create("ace_missile")
	missile:CPPISetOwner(ply)
	missile.DamageOwner = ply
	missile.DoNotDuplicate  = true
	missile.Launcher		= MissileData.Launcher

	missile.ContrapId = ACE.Check( MissileData.Launcher ) and MissileData.Launcher.ACE.ContraptionId or 1

	local BulletData = ACE.Missile_CompactBulletData(Crate)
	BulletData.IsShortForm  = true
	BData.Owner		= ply
	BData.irccm = MissileData.ECCM or false
	missile.BulletData = BData
	--missile:SetBulletData(BData)
	--missile.Bulletdata2 = Crate.BulletData --Sets non compacted bulletdata for spawning a shell. I guarantee there's a better way to do this.
	missile.Bulletdata2 = BData

	--BulletDataMath(missile)

	missile:SetModelEasy( MissileData.Mdl )

	missile:SetPos(MissileData.Pos)
	missile:SetAngles(MissileData.Ang)

	ACE.GetEntityState(missile, true)
	missile.ACE.Ductility = -0.8
	missile.ACE.Material = "RHA"
	missile.RoundWeight = ACE.GetGunValue(BulletData, "weight") or 10

	--In large worlds, missiles with a rack equivalent fly with that definition's motor and seeker range.
	local GunId = ACE.IsLargeWorldActive() and MissileData.GunId or nil
	missile.SeekerGunId = GunId

	local function FlightValue(key, default)
		local value = GunId and ACE.GetGunValue(GunId, key)
		return value or default
	end

	missile.Drag = FlightValue("dragcoef", MissileData.Drag)

	missile.Thrust = FlightValue("thrust", MissileData.Thrust)


	missile.BurnTime = FlightValue("burntime", MissileData.BurnTime)
	missile.Burndelay = FlightValue("startdelay", MissileData.MotorDelay)

	missile.BoostAccel = FlightValue("boostacceleration", MissileData.BoostThrust)
	missile.BoostTime = FlightValue("boostertime", MissileData.BoostTime)
	missile.BoostIgnitionDelay = FlightValue("boostdelay", MissileData.BoostDelay)

	missile.BoostKick = FlightValue("launchkick", MissileData.InitialVelocity)

	missile.Lifetime = FlightValue("fusetime", 20)

	missile.TurnRate = MissileData.TurnRate
	missile.FinMul = MissileData.FinMul
	missile.ThrustTurnRate = MissileData.ThrusterTurnRate or 0
	missile.HasInertial = MissileData.HasInertial or false
	missile.HasDatalink = MissileData.HasDatalink or false

	missile.StraightRunning = MissileData.DelayPrediction or 0.5
	missile.MinStartDelay = MissileData.ArmDelay or 0.3
	missile.GhostTime = MissileData.GhostTime or 0

	missile.MissileVelocityMul = MissileData.MissileVelocityMul or MissileData.velmul or ACE.GetGunValue(BData.Id, "velmul") or 3
	missile.MissileCalMul = MissileData.MissileCalMul or MissileData.calmul or ACE.GetGunValue(BData.Id, "calmul") or 1

	missile.UnderwaterThrust = MissileData.UnderwaterThrustType or 1
	missile.Buoyancy = MissileData.Buoyancy or 0.5


	missile.Contraption = missile.Launcher:CFW_GetContraption() or {}

	local guidance  = MissileData.GuidanceName
	local fuse	= MissileData.FuseName

	if guidance then
		guidance = ACE.Missile_CreateConfigurable(guidance, ACE.Guidance, BData, "guidance")
		--if guidance then missile:SetGuidance(guidance) end
		if guidance then
			missile.Guidance = guidance
			guidance:Configure(missile)
		end
	end

	--print(GuidanceTable.guidance)

	if fuse then
		fuse = ACE.Missile_CreateConfigurable(fuse, ACE.Fuse, BData, "fuses")
		if fuse then
			missile.Fuse = fuse
			fuse:Configure(missile, missile.Guidance or missile:SetGuidance(ACE.Guidance.Dumb()))
		end
	end


	local phys = missile:GetPhysicsObject()
	if (IsValid(phys)) then
		--1.8 is 80 ductility
		missile.ACE.Area = (phys:GetSurfaceArea() * 6.45) * 0.52505066107
		phys:SetMass( missile.ACE.Area * 0.2 ^ 0.5 * (MissileData.ArmorThickness or 10) * 0.00078 ) --Sets missile armor thickness.
	end

	missile:Spawn()

	missile.MissileActive = true
	missile.GuidanceActive = true

	missile.GuidanceActivationDelay = 0
	--missile.TargetPos = self.TargPos --Sets target position of missile. Used for inertial navigation.

	missileLastThink = ACE.CurTime
	missile.ActivationTime = ACE.CurTime
	missile.Flight = Vector(0,0,0)

	missile.BoostEffect = MissileData.BoostEffect
	missile.MotorEffect = MissileData.MotorEffect

	missile.MotorSound = MissileData.MotorSound
	missile:EmitSound(missile.MotorSound, 500, 100, 1, CHAN_WEAPON ) --Formerly 107

	--if missile:IsValid() then
		return missile
	--end

end
