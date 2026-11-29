const Players = game:GetService( "Players" );
const Workspace = game:GetService( "Workspace" );
const ReplicatedFirst = game:GetService( "ReplicatedFirst" );

const LocalPlayer = Players.LocalPlayer;
const Camera = Workspace.CurrentCamera;
const GetRaycastModule = require( ReplicatedFirst.ClientInitializer.ClientProcesses.MainGameplayFramework.Modules:WaitForChild( "GetRaycast" ) );
const OriginalGetRaycast = GetRaycastModule.GetRaycast;

const FieldOfView = 120;
const MaxDistance = 500;

const Hitboxes = {
	Head = true,
	HeadHitbox = true,
	UpperTorso = true,
	LowerTorso = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true
};

local Cache = { };
local Params = RaycastParams.new( );
Params.FilterType = Enum.RaycastFilterType.Exclude;

const GetCharacterParts = function( Character )
	if ( Cache[ Character ] ) then
		return Cache[ Character ];
	end;

	const Parts = { };
	for _, Part in Character:GetDescendants( ) do
		if ( Part:IsA( "BasePart" ) ) and ( Hitboxes[ Part.Name ] ) then
			table.insert( Parts, Part );
		end;
	end;

	Cache[ Character ] = Parts;
	Character.Destroying:Connect( function( )
		Cache[ Character ] = nil;
	end );

	return Parts;
end;

const IsValidPlayer = function( Player )
	if ( Player == LocalPlayer ) then
		return false;
	end;

	const Character = Player.Character;
	if ( not Character ) then
		return false;
	end;

	const Humanoid = Character:FindFirstChildOfClass( "Humanoid" );
	if ( not Humanoid ) or ( Humanoid.Health <= 0 ) then
		return false;
	end;

	if ( LocalPlayer.Team ) and ( Player.Team == LocalPlayer.Team ) then
		return false;
	end;

	return true;
end;

const GetClosestPointOnPart = function( Part, Origin )
	const Local = Part.CFrame:PointToObjectSpace( Origin );
	const Half = Part.Size * 0.5;
	const Clamped = Vector3.new(
		math.clamp( Local.X, -Half.X, Half.X ),
		math.clamp( Local.Y, -Half.Y, Half.Y ),
		math.clamp( Local.Z, -Half.Z, Half.Z )
	);

	return Part.CFrame:PointToWorldSpace( Clamped );
end;

const IsVisible = function( Origin, TargetPosition, Character )
	Params.FilterDescendantsInstances = { LocalPlayer.Character, Camera };

	const Result = Workspace:Raycast( Origin, TargetPosition - Origin, Params );
	if ( not Result ) then
		return true;
	end;

	return Result.Instance:IsDescendantOf( Character );
end;

const FindTarget = function( )
	const Origin = Camera.CFrame.Position;
	const Viewport = Camera.ViewportSize;
	const Center = Vector2.new( Viewport.X / 2, Viewport.Y / 2 );
	local Best = nil;
	local BestScore = FieldOfView;

	for _, Player in Players:GetPlayers( ) do
		if ( not IsValidPlayer( Player ) ) then
			continue;
		end;

		const Character = Player.Character;
		for _, Part in GetCharacterParts( Character ) do

			const Point = GetClosestPointOnPart( Part, Origin );
			const Screen, OnScreen = Camera:WorldToViewportPoint( Point );
			if ( not OnScreen ) or ( Screen.Z <= 0 ) then
				continue;
			end;

			const Delta = ( Vector2.new( Screen.X, Screen.Y ) - Center ).Magnitude;
			const Distance = ( Origin - Point ).Magnitude;

			if ( Delta < BestScore ) and ( Distance <= MaxDistance ) and ( IsVisible( Origin, Point, Character ) ) then
				BestScore = Delta;
				Best = {
					Part = Part,
					Character = Character,
					Point = Point
				};
			end;
		end;
	end;

	return Best;
end;

GetRaycastModule.GetRaycast = function( EquipmentData, RunsInARow, FireMode, ... )
	const Result = OriginalGetRaycast( EquipmentData, RunsInARow, FireMode, ... );
	const Target = FindTarget( );

	if ( Target ) and ( Result ) and ( Result[ 1 ] ) then
		const Origin = Camera.CFrame.Position;
		const Part = Target.Part;
		const Point = Target.Point;
		const Direction = Point - Origin;

		Result[ 1 ] = {
			{
				PelletIndex = 1,
				Instance = Part,
				Position = Point,
				Normal = ( Origin - Point ).Unit,
				Origin = Origin,
				Distance = Direction.Magnitude,
				Material = Enum.Material.Plastic,
				Penetration = 0,
				HitPlayerCharacter = { Target.Character, 1 },
				IsMelee = ( EquipmentData and EquipmentData.Type == "Melee" ) or false
			}
		};

		Result[ 2 ] = {
			{ Origin, Direction }
		};
	end;

	return Result;
end;
