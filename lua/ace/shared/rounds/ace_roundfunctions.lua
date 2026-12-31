AddCSLuaFile( "ace/shared/rounds/ace_roundfunctions.lua" )


do

	local Floor = math.floor
	local MaxValue = math.max
	local PI = math.pi

	function ACE.RoundBaseGunpowder( PlayerData, Data, ServerData, GUIData )

		-- Parameterized ammo keys ("120mmC@140") carry the round's effective
		-- caliber in mm; the base def supplies the round template.
		local BaseId, KeyCalMM = ACE.GunScale.ParseKey( PlayerData["Id"] )
		local GunData = ACE.GunScale.ResolveDef( BaseId )
		local BulletMax = GunData["round"]
		local GunClass = ACE.Classes.GunClass[GunData["gunclass"]] or {}
		local IsMissile = GunClass.type == "missile"
		--local Type = PlayerData.Type or ""

		-- Legacy aliased ids carry no key suffix but still imply their authored
		-- caliber: a crate keyed "140mmC" must build 140mm rounds, or old dupes
		-- stop linking. Key suffixes win when both are present.
		local EffCalMM = KeyCalMM
		if not EffCalMM then
			local _, AliasCalMM = ACE.GunScale.ResolveSpec( BaseId )
			EffCalMM = AliasCalMM
		end

		-- CalScale is the ratio between the round's actual caliber and the
		-- caliber the round data was authored at. Every linear round dimension
		-- (length, diameter, frontal area) multiplies by it, so a 140mm round
		-- built from the 120mm cannon pivot gets CalScale 140/120 = 1.1667.
		local CalScale = 1
		if EffCalMM then
			CalScale = ( ACE.GunScale.ClampCalMM( PlayerData["Id"], EffCalMM ) / 10 ) / GunData["caliber"]
		end

		GUIData.MaxTotalLength    = BulletMax.maxlength * CalScale * (Data.LengthAdj or 1)

		Data.BodyCaliber          = GunData["caliber"] * CalScale
		-- Missiles now use real body caliber end-to-end by default.
		-- This removes dependence on per-missile override hacks/fake ballistic calibers.
		Data.WarheadCaliber       = Data.BodyCaliber
		Data.Caliber              = Data.WarheadCaliber
		Data.FrArea               = PI * (Data.Caliber / 2) ^ 2

		Data.Tracer               = PlayerData.Tracer > 0 and math.min(Data.Caliber / 5, 3) or 0 --Tracer space calcs
		Data.TwoPiece             = PlayerData.TwoPiece > 0 and 1 or 0


		local PropMax = (BulletMax.propweight * CalScale ^ 3 * 1000 / ACE.PDensity) / Data.FrArea	--Current casing absolute max propellant capacity
		local CurLength = (PlayerData.ProjLength + math.min(PlayerData.PropLength,PropMax) + Data.Tracer )

		GUIData.MinPropLength = 0.01
		GUIData.MaxPropLength = math.max(math.min(GUIData.MaxTotalLength - CurLength + PlayerData.PropLength, PropMax), GUIData.MinPropLength) --Check if the desired prop lenght fits in the case and doesn't exceed the gun max

		local MinProjLength = BulletMax.minprojlength or GunData.minprojlength
		if MinProjLength == nil then
			local MinProjRatio = BulletMax.minprojratio or GunData.minprojratio
			if MinProjRatio == nil then
				MinProjRatio = IsMissile and 0.5 or 1.5
			end

			local MinProjCaliber = IsMissile and Data.BodyCaliber or Data.Caliber
			MinProjLength = MinProjCaliber * MinProjRatio
		end

		GUIData.MinProjLength = math.max(MinProjLength, 0.01)
		GUIData.MaxProjLength = math.max(GUIData.MaxTotalLength - CurLength + PlayerData.ProjLength, GUIData.MinProjLength ) --Check if the desired proj lenght fits in the case

		--This is to check the current ratio between elements if i need to clamp it
		local Ratio 		= math.min(1, (GUIData.MaxTotalLength - Data.Tracer) / (PlayerData.ProjLength + math.min(PlayerData.PropLength, PropMax)))

		Data.ProjLength		= math.Clamp( PlayerData.ProjLength * Ratio, GUIData.MinProjLength, GUIData.MaxProjLength )
		Data.PropLength		= math.Clamp( PlayerData.PropLength * Ratio, GUIData.MinPropLength, GUIData.MaxPropLength )

		Data.PropMass		= Data.FrArea * (Data.PropLength * ACE.PDensity / 1000) --Volume of the case as a cylinder * Powder density converted from g to kg
		GUIData.ProjVolume	= Data.FrArea * Data.ProjLength
		Data.RoundVolume	= Data.FrArea * (Data.ProjLength + Data.PropLength )

		return PlayerData, Data, ServerData, GUIData
	end

	function ACE.RoundShellCapacity( Momentum, FrArea, Caliber, ProjLength )

		local MinWall = 0.2 + ((Momentum / FrArea) ^ 0.7) / 50 --The minimal shell wall thickness required to survive firing at the current energy level
		local Length = math.max(ProjLength - MinWall, 0)
		local Radius = math.max((Caliber / 2) - MinWall, 0)
		local Volume = PI * Radius ^ 2 * Length

		return  Volume, Length, Radius --Returning the cavity volume and the minimum wall thickness
	end

	function ACE.RicoProbability( Rico, Speed )

		local RicoAngle = math.Round(math.min(Rico -  (( (Speed-800) / 39.37 ) / 5),89))

		local None = math.max(RicoAngle-10,1) --0% chance to ricochet
		local Mean = math.max(RicoAngle,1)	--50% chance to ricochet
		local Max = math.max(RicoAngle + 10,1)  --100% chance to ricochet

		return None, Mean, Max

	end

	--Formula from https://mathscinotes.wordpress.com/2013/10/03/parameter-determination-for-pejsa-velocity-model/
	--not terribly accurate for acf, particularly small caliber (7.62mm off by 120 m/s at 800m), but is good enough for quick indicator
	--range in m, vel is m/s
	function ACE.PenRanging(MuzzleVel, DragCoef, ProjMass, PenArea, LimitVel, Range)
		local V0 = MuzzleVel * 39.37 * ACE.VelScale -- initial velocity
		local D0 = DragCoef * V0 ^ 2 / ACE.GetDragDiv() -- initial drag
		local K1 = (D0 / (V0 ^ (3 / 2))) ^ -1 -- estimated drag coefficient
		local Vel = math.max(math.sqrt(V0) - ((Range * 39.37) / (2 * K1)), 0) ^ 2
		local Pen = ACE.CalcPenetration(ACE.Kinetic(Vel, ProjMass, LimitVel), PenArea)

		return Vel * 0.0254, Pen
	end

	do

		local function VerifyScale( Scale )
			if not isvector( Scale ) then return end

			local MinSize = ACE.CrateMinimumSize
			local MaxSize = ACE.CrateMaximumSize

			Scale.x = math.Clamp(Scale.x,MinSize,MaxSize)
			Scale.y = math.Clamp(Scale.y,MinSize,MaxSize)
			Scale.z = math.Clamp(Scale.z,MinSize,MaxSize)

			return Scale
		end

		local function VerifyVector( vecstring )

			if isvector( vecstring ) then return vecstring end
			if not isstring(vecstring) then return end



			local VecTbl = string.Explode( ":", vecstring )
			local Scale = Vector(VecTbl[1],VecTbl[2],VecTbl[3])

			return Scale
		end

		local function CreateRealScale( Scale )

			Scale = VerifyVector( Scale )
			Scale = VerifyScale( Scale )

			return Scale
		end

		--This function is a direct copy from acf_ammo code. So its expected that the result matches with the ammo count
		--TODO: Use this same function for Existent crates? Weird to have this same code in both places.

		local toInche = 2.54		--Number used for cm -> inche conversion

		function ACE.AmmoCapacity( Data )

			local GunId	= acemenupanel.AmmoData.Data.id
			local AmmoGunData = ACE.GunScale.ResolveDef( GunId )
			local GunClass	= AmmoGunData.gunclass
			local ClassData	= ACE.Classes.GunClass[GunClass]

			local ProjLenght = Data.ProjLength
			local PropLenght = Data.PropLength
			local Caliber	= Data.Caliber

			local width, shellLength

			if ClassData.type == "missile" then
				width = AmmoGunData.modeldiameter or (AmmoGunData.caliber / ACE.AmmoLengthMul / toInche)
				shellLength = AmmoGunData.length / ACE.AmmoLengthMul / toInche
			else
				width = Caliber / ACE.AmmoWidthMul / toInche
				shellLength = ((PropLenght or 0) + (ProjLenght or 0)) / ACE.AmmoLengthMul / toInche
			end

			local Id		= acemenupanel.AmmoData.Id
			local Dimensions = vector_origin

			if not ACE.CheckAmmo( Id ) then
				Dimensions = CreateRealScale(Id)
			else
				local AmmoData	= ACE.Weapons.Ammo[Id]
				Dimensions = Vector(AmmoData.Lenght,AmmoData.Width,AmmoData.Height)
			end

			local cap1 = Floor(Dimensions.x / shellLength) * Floor(Dimensions.y / width) * Floor(Dimensions.z / width)
			local cap2 = Floor(Dimensions.y / shellLength) * Floor(Dimensions.x / width) * Floor(Dimensions.z / width)
			local cap3 = Floor(Dimensions.z / shellLength) * Floor(Dimensions.x / width) * Floor(Dimensions.y / width)

			--Split the shell in 2, leave the other piece next to it.
			local piececap1 = Floor(Dimensions.x / (shellLength / 2)) * Floor(Dimensions.y / (width * 2)) * Floor(Dimensions.z / width)
			local piececap2 = Floor(Dimensions.y / (shellLength / 2)) * Floor(Dimensions.x / (width * 2)) * Floor(Dimensions.z / width)
			local piececap3 = Floor(Dimensions.z / (shellLength / 2)) * Floor(Dimensions.x / (width * 2)) * Floor(Dimensions.y / width)

			local Cap	= MaxValue(cap1,cap2,cap3)
			local FpieceCap = MaxValue(piececap1,piececap2,piececap3)

			local TwoPiece = false

			--Why would you need the 2 piece for rounds below 50mm? Unless you want legos there....
			if Data.Caliber >= 5 and ClassData.type ~= "missile" and FpieceCap > Cap and Data.TwoPiece > 0 then  --only if the 2 piece system is allowed to be used
				Cap	= FpieceCap
				TwoPiece = true
			end

			local RoFNerf = TwoPiece and 30 or nil

			return Cap, RoFNerf, TwoPiece
		end

		--General Ammo Capacity diplay shown on ammo config
		function ACE.AmmoCapacityDisplay(Data)

			local Cap, RoFNerf, TwoPiece = ACE.AmmoCapacity( Data )

			local plur = "" .. Cap .. " " .. (Cap > 1 and "rounds" or "round")

			local bonustxt = "Storage: " .. plur

			if TwoPiece then
				bonustxt = bonustxt .. ". Uses 2 piece ammo. -" .. RoFNerf .. "% RoF"
			end
			acemenupanel:CPanelText("BonusDisplay", bonustxt )
		end

	end

	-- Kinetic penetration is a muzzle-velocity problem, and muzzle velocity is a
	-- bore-length problem: the round data above is the pivot-length book value,
	-- so a bare number misleads whenever the host gun is longer or shorter. For
	-- length-scalable classes plot pen across the whole envelope instead, with
	-- the pivot length marked as the length the text values are true at.
	function ACE.PenLengthGraph( MuzzleVel, ProjMass, PenArea, LimitVel )

		if not acemenupanel then return end

		local Name = "PenLengthGraph"
		local Graph = acemenupanel.CData[Name]

		if not IsValid( Graph ) then
			Graph = vgui.Create( "ACE_Graph" )
			acemenupanel.CData[Name] = Graph
			acemenupanel.CustomDisplay:AddItem( Graph )
		end

		local GunId = acemenupanel.AmmoData and acemenupanel.AmmoData["GunId"]
		local Limits = GunId and ACE.GunScale and ACE.GunScale.Limits( GunId )

		-- Caliber-only classes have no length axis to explore; the graph is
		-- meaningless there, so it collapses instead of showing a flat line.
		if not Limits or Limits.lenmin >= Limits.lenmax then
			Graph:SetVisible( false )
			return
		end

		Graph:SetVisible( true )
		Graph:SetTall( 150 )
		Graph:SetLegendVisible( false )
		Graph:SetXLabel( "Bore length (menu values at pivot)" )
		Graph:SetYLabel( "mm RHA" )
		Graph:SetXFormat( function( L ) return "L/" .. math.Round( L, 1 ) end )

		local BaseLen = Limits.baselen
		local Exp, Min, Max = ACE.GunScale.MVLengthExp, ACE.GunScale.MVMin, ACE.GunScale.MVMax

		local function PenAtLen( Len )
			local Mod = math.Clamp( ( Len / BaseLen ) ^ Exp, Min, Max )
			local Energy = ACE.Kinetic( MuzzleVel * Mod * 39.37, ProjMass, LimitVel )
			return ACE.CalcPenetration( Energy, PenArea )
		end

		Graph:SetXRange( Limits.lenmin, Limits.lenmax )
		Graph:SetYRange( 0, PenAtLen( Limits.lenmax ) * 1.08 )
		Graph:Clear()
		Graph:PlotFunction( "Penetration", Color( 25, 25, 25 ), PenAtLen, function( P ) return math.Round( P ) .. " mm" end )
		Graph:PlotLimitLine( "pivot", true, BaseLen, Color( 230, 0, 0 ) )

	end

	function ACE.AmmoRangeStats( MuzzleVel, DragCoef, ProjMass, PenArea, LimitVel )

		local Range	= {}
		Range.Vel		= {}
		Range.Pen		= {}
		Range.Distance	= {}
		final_text		= {}

		for i = 1, 4 do
			Range.Distance[i] = (2 ^ (i - 1)) * 100
			Range.Vel[i], Range.Pen[i] = ACE.PenRanging(MuzzleVel, DragCoef, ProjMass, PenArea, LimitVel, Range.Distance[i])

			final_text[i] = "At " .. Range.Distance[i] .. "m pen: " .. Floor(Range.Pen[i]) .. "mm @ " .. Floor(Range.Vel[i]) .. "m\\s\n"
		end

		local ftext = table.concat(final_text)

		acemenupanel:CPanelText("PenetrationDisplay", ftext .. "\nThe range data is an approximation and may not be entirely accurate.\n")

		ACE.PenLengthGraph( MuzzleVel, ProjMass, PenArea, LimitVel )

	end

	function ACE.AmmoStats(RoundLenght, MaxTotalLenght, MuzzleVel, MaxPen)
	acemenupanel:CPanelText("BoldAmmoStats", "Round information: ", "DermaDefaultBold")
	acemenupanel:CPanelText("AmmoStats", "Round Length: " .. RoundLenght .. "/" .. MaxTotalLenght .. " cms (" .. math.Round(RoundLenght / 2.54, 2) .. " inches)\nMuzzle Velocity: " .. MuzzleVel .. " m\\s\nMax penetration: " .. MaxPen .. " mm RHA") --Total round length (Name, Desc)

	end

	do

		function ACE.UpperCommonDataDisplay( Data, PlayerData )

			if not acemenupanel then return end

			if not Data or not PlayerData then
				acemenupanel:CPanelText("CrateInfoBold", "Crate information:", "DermaDefaultBold")

				acemenupanel:CPanelText("BonusDisplay", "\n")
				acemenupanel:CPanelText("Desc", "")
				ACE.AmmoStats( 0, 0, 0, 0 )

			else
				acemenupanel:CPanelText("CrateInfoBold", "Crate information:", "DermaDefaultBold")

				ACE.AmmoCapacityDisplay( Data )
				acemenupanel:CPanelText("Desc", ACE.RoundTypes[PlayerData.Type].desc)
				ACE.AmmoStats(Floor((Data.PropLength + Data.ProjLength + (Floor(Data.Tracer * 5) / 10)) * 100) / 100, Floor(Data.MaxTotalLength * 100) / 100, Floor(Data.MuzzleVel * ACE.VelScale), Floor(Data.MaxPen))
			end

		end


		local TPtip = "Attempts to increase the ammo capacity by dividing the round in 2 pieces, at the cost of more reload time.\n\nWorks with rounds above 50mm and does nothing for missiles/bombs or when the cap cannot be increased."
		local Trtip = "Adds a trail to the shell, which will be seen during the flight. \nUseful for cases when you want to correct trayectories.\n\nProTip: Apply a color to the crate to change the tracer color."

		function ACE.CommonDataDisplay( Data )

			if not acemenupanel then return end

			if not Data then

				acemenupanel:AmmoCheckbox("Tracer", "Enable Tracer: ", "", Trtip)							--Tracer checkbox (Name, Title, Desc)
				acemenupanel:AmmoCheckbox("TwoPiece", "Enable Two Piece Storage", "", TPtip )
				acemenupanel:CPanelText("RicoDisplay", "")										--estimated rico chance
				acemenupanel:CPanelText("PenetrationDisplay", "")								--Proj muzzle penetration (Name, Desc)
			else

				acemenupanel:AmmoCheckbox("Tracer", "Enable Tracer: " .. (Floor(Data.Tracer * 5) / 10) .. "cm\n", "", Trtip) --Tracer checkbox (Name, Title, Desc)
				acemenupanel:AmmoCheckbox("TwoPiece", "Enable Two Piece Storage", "", TPtip )

				local None, Mean, Max = ACE.RicoProbability(Data.Ricochet, Data.MuzzleVel * ACE.VelScale)
				acemenupanel:CPanelText("RicoDisplay", "0% chance of ricochet at: " .. None .. "°\n50% chance of ricochet at: " .. Mean .. "°\n100% chance of ricochet at: " .. Max .. "°")

				ACE.AmmoRangeStats( Data.MuzzleVel, Data.DragCoef, Data.ProjMass, Data.PenArea, Data.LimitVel )
			end
		end

		--Because HE/Shaped rounds are different. Intented not to be merged into main function above, as its temporal.
		function ACE.Checkboxes( Data )

			if not acemenupanel then return end

			if not Data then
				acemenupanel:AmmoCheckbox("Tracer", "Enable Tracer: ", "", Trtip)							--Tracer checkbox (Name, Title, Desc)
				acemenupanel:AmmoCheckbox("TwoPiece", "Enable Two Piece Storage", "", TPtip )
			else
				acemenupanel:AmmoCheckbox("Tracer", "Enable Tracer: " .. (Floor(Data.Tracer * 5) / 10) .. "cm\n", "", Trtip)		--Tracer checkbox (Name, Title, Desc)
				acemenupanel:AmmoCheckbox("TwoPiece", "Enable Two Piece Storage", "", TPtip )
			end
		end
	end

	--=====================[ DEPRECATED FUNCTION ]=====================--

	--This function is not used by ACE anymore, but i´ll keep it just for those acf2 custom ammos dont break
	function ACE.CalcCrateStats()
		return 0, 0, 0
	end

end
