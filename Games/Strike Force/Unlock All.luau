const Players = game:GetService( "Players" );
const ReplicatedFirst = game:GetService( "ReplicatedFirst" );
const ReplicatedStorage = game:GetService( "ReplicatedStorage" );

const LocalPlayer = Players.LocalPlayer;
const UserKey = tostring( LocalPlayer.UserId );

const PlayerData = require( ReplicatedFirst:WaitForChild( "ClientInitializer" ).ClientProcesses:WaitForChild( "GetInitialPlayerData" ) );
const SkinHolder = require( ReplicatedStorage:WaitForChild( "Storage" ).Skins:WaitForChild( "SkinHolder" ) );
const EquipmentModules = ReplicatedStorage.Storage:WaitForChild( "EquipmentAssets" ):WaitForChild( "EquipmentModules" );

const Remotes = ReplicatedStorage:WaitForChild( "Remotes" );
const RemoteEvents = Remotes:WaitForChild( "RemoteEvents" );
const ServerUpdateEvents = Remotes:WaitForChild( "ServerUpdateEvents" );

const InventoryWasUpdated = RemoteEvents:WaitForChild( "InventoryWasUpdated" );
const ChangeLoadoutEquipment = RemoteEvents:WaitForChild( "ChangeLoadoutEquipment" );
const BuyMenuPurchase = RemoteEvents:WaitForChild( "BuyMenuPurchase" );

const LoadoutEquipmentUpdated = ServerUpdateEvents:WaitForChild( "LoadoutEquipmentUpdated" );
const AnyLoadoutEquipmentUpdated = ServerUpdateEvents:WaitForChild( "AnyLoadoutEquipmentUpdated" );
const EquipmentUpdate = ServerUpdateEvents:WaitForChild( "EquipmentUpdate" );

const SetThreadIdentity = setthreadidentity;
const GetThreadIdentity = getthreadidentity;
const GetNameCallMethod = getnamecallmethod;

const HookMetaMethod = hookmetamethod;
const HookFunction = hookfunction;
const NewCClosure = newcclosure;
const FireSignal = firesignal;

const TableUnpack = table.unpack;
const TablePack = table.pack;
const TaskSpawn = task.spawn;
const TaskDefer = task.defer;

const Items = { };
const ItemsByUuid = { };
const Overrides = { };

local Inventory = { };

do
	const Seen = { };
	const Skins = SkinHolder.RNG_Any or { };

	for _, Source in { SkinHolder, Skins.RNG_Knife, Skins.RNG_Glove } do
		for _, Skin in Source do
			if ( type( Skin ) ~= "table" ) or ( not Skin.WeaponName ) or ( not Skin.SkinName ) or ( Skin.SkinName == "Stock" ) then
				continue;
			end

			const Key = `{ Skin.WeaponName }|{ Skin.SkinName }`;

			if ( Seen[ Key ] ) or ( not EquipmentModules:FindFirstChild( Skin.WeaponName ) ) then
				continue;
			end

			Seen[ Key ] = true;

			const Item = {
				UUID = `UNLOCK-{ #Items + 1 }`,
				WeaponName = Skin.WeaponName,
				SkinName = Skin.SkinName,
				Rarity = Skin.SkinRarity or "Common",
				BaseValue = Skin.SkinBaseValue or 0,
				Tradeable = false,
				PatternNumber = "1",
				IsStatTrack = false
			};

			Items[ #Items + 1 ] = Item;
			ItemsByUuid[ Item.UUID ] = Item;
		end
	end
end

const Takeover = function( Signal, Transform )
	const Callbacks = { };

	for _, Connection in getconnections( Signal ) do
		if ( Connection.Function ) then
			Callbacks[ #Callbacks + 1 ] = Connection.Function;

			Connection:Disable( );
		end
	end

	Signal:Connect( function( ... )
		const Arguments = TablePack( Transform( ... ) );
		const Identity = GetThreadIdentity( );

		SetThreadIdentity( 2 );

		for _, Callback in Callbacks do
			TaskSpawn( Callback, TableUnpack( Arguments, 1, Arguments.n ) );
		end

		SetThreadIdentity( Identity );
	end );
end

const ApplyOverrides = function( Loadout )
	if ( type( Loadout ) ~= "table" ) then
		return Loadout;
	end

	for Team, Sections in Overrides do
		const TeamLoadout = Loadout[ Team ];

		if ( type( TeamLoadout ) ~= "table" ) then
			continue;
		end

		for Section, Slots in Sections do
			const Container = ( ( Section == "Other" or Section == "Equipped" ) and TeamLoadout.Equipped ) or ( TeamLoadout.BuyMenu and TeamLoadout.BuyMenu[ Section ] );

			if ( type( Container ) ~= "table" ) then
				continue;
			end

			for Slot, Item in Slots do
				Container[ Slot ] = { Item.UUID };
			end
		end
	end

	return Loadout;
end

const FindOverride = function( Name )
	const Team = ( Name == "CTKnife" and "CT" ) or ( Name == "TKnife" and "T" );

	if ( Team ) then
		return Overrides[ Team ] and Overrides[ Team ].Other and Overrides[ Team ].Other.Knife;
	end

	for _, Sections in Overrides do
		for _, Slots in Sections do
			for _, Item in Slots do
				if ( Item.WeaponName == Name ) then
					return Item;
				end
			end
		end
	end
end

Takeover( InventoryWasUpdated.OnClientEvent, function( ServerInventory )
	const Seen = { };

	Inventory = { };

	for _, Item in { ServerInventory or { }, Items } do
		for _, Entry in Item do
			const Key = `{ Entry.WeaponName }|{ Entry.SkinName }`;

			if ( not Seen[ Key ] ) then
				Seen[ Key ] = true;

				Inventory[ #Inventory + 1 ] = Entry;
			end
		end
	end

	PlayerData.GetInventory = Inventory;
	PlayerData.GetAllInventory[ UserKey ] = Inventory;

	return Inventory;
end );

Takeover( LoadoutEquipmentUpdated.OnClientEvent, function( Loadout )
	PlayerData.GetLoadout = ApplyOverrides( Loadout );
	PlayerData.GetAllLoadout[ UserKey ] = PlayerData.GetLoadout;

	return PlayerData.GetLoadout;
end );

Takeover( AnyLoadoutEquipmentUpdated.OnClientEvent, function( Player, Loadout )
	return Player, ( Player == LocalPlayer and ApplyOverrides( Loadout ) ) or Loadout;
end );

Takeover( EquipmentUpdate.OnClientEvent, function( Player, Data, ... )
	if ( Player ~= LocalPlayer ) or ( type( Data ) ~= "table" ) or ( type( Data.Equipment ) ~= "table" ) then
		return Player, Data, ...;
	end

	for _, Entry in Data.Equipment do
		const Item = type( Entry ) == "table" and Entry.Name and FindOverride( Entry.Name );

		if ( Item ) then
			Entry.Name = Item.WeaponName;
			Entry.Skin = Item.SkinName;
			Entry.PatternNumber = Item.PatternNumber;
		end
	end

	return Player, Data, ...;
end );

const Refresh = function( )
	const Identity = GetThreadIdentity( );

	SetThreadIdentity( 2 );

	FireSignal( InventoryWasUpdated.OnClientEvent, { } );
	FireSignal( InventoryWasUpdated.OnClientEvent, PlayerData.GetInventory );

	FireSignal( LoadoutEquipmentUpdated.OnClientEvent, PlayerData.GetLoadout );
	FireSignal( AnyLoadoutEquipmentUpdated.OnClientEvent, LocalPlayer, PlayerData.GetLoadout );

	SetThreadIdentity( Identity );
end

const Intercept = function( Remote, ... )
	const Team, Section, Slot, Item = ...;

	if ( Remote == ChangeLoadoutEquipment ) and ( type( Item ) == "table" ) and ( ItemsByUuid[ Item.UUID ] ) then
		Overrides[ Team ] = Overrides[ Team ] or { };
		Overrides[ Team ][ Section ] = Overrides[ Team ][ Section ] or { };
		Overrides[ Team ][ Section ][ Slot ] = Item;

		TaskDefer( Refresh );

		return true;
	end

	if ( Remote == BuyMenuPurchase ) and ( type( Team ) == "table" ) and ( ItemsByUuid[ Team[ 1 ] ] ) then
		const Arguments = TablePack( ... );

		Arguments[ 1 ] = ItemsByUuid[ Team[ 1 ] ].WeaponName;

		return false, Arguments;
	end
end

local OldFireServer; OldFireServer = HookFunction( ChangeLoadoutEquipment.FireServer, NewCClosure( function( Remote, ... )
	const Block, Arguments = Intercept( Remote, ... );

	if ( Block ) then
		return;
	end

	if ( Arguments ) then
		return OldFireServer( Remote, TableUnpack( Arguments, 1, Arguments.n ) );
	end

	return OldFireServer( Remote, ... );
end ) );

local OldNamecall; OldNamecall = HookMetaMethod( game, "__namecall", NewCClosure( function( Remote, ... )
	if ( GetNameCallMethod( ) == "FireServer" ) then
		const Block, Arguments = Intercept( Remote, ... );

		if ( Block ) then
			return;
		end

		if ( Arguments ) then
			return OldNamecall( Remote, TableUnpack( Arguments, 1, Arguments.n ) );
		end
	end

	return OldNamecall( Remote, ... );
end ) );

Refresh( );

print( `{ #Items } skins unlocked` );
