const Players = game:GetService( "Players" );
const Workspace = game:GetService( "Workspace" );
const ReplicatedFirst = game:GetService( "ReplicatedFirst" );

const LocalPlayer = Players.LocalPlayer;
const Camera = Workspace.CurrentCamera;
const GetRaycastModule = require( ReplicatedFirst.ClientInitializer.ClientProcesses.MainGameplayFramework.Modules:WaitForChild( "GetRaycast" ) );
const OriginalGetRaycast = GetRaycastModule.GetRaycast;

const FieldOfView = 120;
const MaxDistance = 500;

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

const GetHeadHitbox = function( Character )
	const Head = Character:FindFirstChild( "Head" );
	if ( not Head ) then
		return nil;
	end;

	return Head:FindFirstChild( "HeadHitbox" ) or Head;
end;

const FindTarget = function( )
	const Viewport = Camera.ViewportSize;
	const Center = Vector2.new( Viewport.X / 2, Viewport.Y / 2 );
	local Best = nil;
	local BestScore = FieldOfView;

	for _, Player in ipairs( Players:GetPlayers( ) ) do
		if ( not IsValidPlayer( Player ) ) then
			continue;
		end;

		const Hitbox = GetHeadHitbox( Player.Character );
		if ( not Hitbox ) then
			continue;
		end;

		const Screen, OnScreen = Camera:WorldToViewportPoint( Hitbox.Position );
		if ( not OnScreen ) or ( Screen.Z <= 0 ) then
			continue;
		end;

		const Delta = ( Vector2.new( Screen.X, Screen.Y ) - Center ).Magnitude;
		const Distance = ( Camera.CFrame.Position - Hitbox.Position ).Magnitude;

		if ( Delta < BestScore ) and ( Distance <= MaxDistance ) then
			BestScore = Delta;
			Best = {
				Part = Hitbox,
				Character = Player.Character
			};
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
		const Direction = Part.Position - Origin;

		Result[ 1 ] = {
			{
				PelletIndex = 1,
				Instance = Part,
				Position = Part.Position,
				Normal = ( Origin - Part.Position ).Unit,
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
