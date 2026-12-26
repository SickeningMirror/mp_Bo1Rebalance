#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

init()
{
	level._effect["cameraspike_enemy_light"] = loadfx( "misc/fx_equip_light_red" );
	level._effect["cameraspike_friendly_light"] = loadfx( "misc/fx_equip_light_green" );

	// Minimap icon for enemies spotted by a camera spike. Must be a compass material that
	// exists in your zone/material list. Set this to your red dot material.
	level.cameraSpikeDotMaterial = "compassping_enemyfiring";
	PrecacheShader( level.cameraSpikeDotMaterial );
}

createCameraSpikeWatcher()
{
	watcher = self maps\mp\gametypes\_weaponobjects::createUseWeaponObjectWatcher( "camera_spike", "camera_spike_mp", self.team );
	watcher.onSpawn = ::onSpawnCameraSpike;
	watcher.detonate = ::cameraSpikeDetonate;
	watcher.stun = maps\mp\gametypes\_weaponobjects::weaponStun;
	watcher.stunTime = 5;
	watcher.reconModel = "t5_weapon_camera_spike_world_detect";
	watcher.hackable = true;
	watcher.onDamage = ::watchCameraSpikeDamage;
}

onSpawnCameraSpike( watcher, player )
{
	self endon( "death" );
	
	self thread maps\mp\gametypes\_weaponobjects::onSpawnUseWeaponObject( watcher, player );
	
	// If just changing owners (camera head is already set up)
	if ( IsDefined( self.cameraHead ) )
	{
		self.cameraHead maps\mp\gametypes\_weaponobjects::attachReconModel( "t5_weapon_camera_head_world_detect", player );
		self changeOwner( self.prevOwner, player );
		return;
	}

	player.cameraSpike = self;
	player.cameraSpikeToggle = false;   // overlay defaults to off
	player toggleCameraSpike( player.cameraSpikeToggle );
	self SetOwner( player );
	self.owner = player;
	self SetTeam( player.team );
	self.prevOwner = player;

	playerAngles = player GetPlayerAngles();
	forward = AnglesToForward( playerAngles );
	eye = player GetEye();
	trace = BulletTrace( eye + vector_scale( forward, 10 ), eye + vector_scale( forward, 10000 ), false, player, false, true );
	
	self.cameraHead = Spawn( "script_model", self GetTagOrigin( "tag_leg_2" ) );
	self.cameraHead SetModel( "t5_weapon_camera_head_world" );
	self.cameraHead.angles = self.angles;
	self.cameraHead linkto( self );
	self.cameraHead maps\mp\gametypes\_weaponobjects::attachReconModel( "t5_weapon_camera_head_world_detect", player );
	self.cameraHead SetOwner( player );
	self.cameraHead.owner = player;
	self.cameraHead SetTeam( player.team );
	self.cameraHead thread watch_camera_head_damage( watcher, self );
	
    player maps\mp\gametypes\_globallogic_score::setWeaponStat( "camera_spike_mp", 1, "used" );

	self thread watchStun();
	// watchToggle intentionally not started: the camera view overlay is disabled
	self thread watchShutdown( player );
	self thread adjustPosition( trace["position"] );
}

adjustPosition( viewTargetPos )
{
	self endon( "death" );
	self waitTillNotMoving();
	if ( IsDefined( self.owner ) )
	{
		if ( self.owner IsOnGround() )
			self.origin = self.owner.origin;
		self thread adjustCameraDirection( viewTargetPos );
	}
}

changeOwner( lastOwner, newOwner )
{
	if ( newOwner == lastOwner )
		return;

	self notify( "owner_changed" );

	lastOwner.cameraSpike = undefined;
	lastOwner.cameraSpikeToggle = false;
	lastOwner toggleCameraSpike( lastOwner.cameraSpikeToggle );

	newOwner.cameraSpike = self;
	newOwner.cameraSpikeToggle = false;
	newOwner toggleCameraSpike( newOwner.cameraSpikeToggle );
	self.prevOwner = newOwner;

	self.cameraHead SetOwner( newOwner );
	self.cameraHead.owner = newOwner;
	self.cameraHead SetTeam( newOwner.team );
	self SetOwner( newOwner );
	self.owner = newOwner;
	self SetTeam( newOwner.team );
}

cameraSpikeDetonate( attacker )
{
	PlayFX( level._equipment_explode_fx, self.origin );
	PlaySoundAtPosition ( "dst_equipment_destroy", self.origin );
	self destroyEnt();
}

destroyEnt()
{
	self delete();
}

adjustCameraDirection( point )
{
	self endon( "death" );
	
	self.cameraHead unlink();
	origin = self GetTagOrigin( "tag_leg_2" );
	direction = point - origin;
	self.cameraHead.origin = origin;
	self.cameraHead.angles = vectortoangles( direction );
	self.cameraHead SetClientFlag( level.const_flag_camera_spike );
	self.cameraHead linkto( self );

	// camera is now aimed: start the always-on enemy scan (independent of the owner's toggle)
	self.cameraViewDir = VectorNormalize( direction );
	self thread cameraSpikeEnemyScan();
}

// ---------------------------------------------------------------------------
// Camera spike minimap detection
// Enemies inside the camera's view cone with line of sight are shown on the
// owner's team minimap. Runs whether or not the owner has the camera toggled on.
// Ignores specialty_gpsjammer; blocked only by specialty_nottargetedbyai.
// ---------------------------------------------------------------------------
cameraSpikeEnemyScan()
{
	self endon( "death" );

	fovDot   = 0.927;    // cos( half-angle ): 0.5 = 60 deg each side, lower = wider
	maxRange = 600;   // units

	state = SpawnStruct();
	state.seen = [];
	state.team = undefined;
	self thread cameraSpikeScanCleanup( state );

	for ( ;; )
	{
		wait 0.25;

		stunned = IsDefined( self.cameraHead ) && IsDefined( self.cameraHead.stunned ) && self.cameraHead.stunned;

		if ( !level.teamBased || !IsDefined( self.owner ) || !IsDefined( self.owner.team ) || stunned )
		{
			cameraSpikeClearObjs( state );
			continue;
		}

		// owner can change (hacking), so read the team every pass
		team = self.owner.team;
		if ( IsDefined( state.team ) && state.team != team )
			cameraSpikeClearObjs( state );
		state.team = team;

		origin  = self GetTagOrigin( "tag_leg_2" );
		seenNow = [];

		for ( i = 0; i < level.players.size; i++ )
		{
			p = level.players[i];

			if ( !IsDefined( p ) || !IsAlive( p ) || p.sessionstate != "playing" )
				continue;

			if ( p.team == team )
				continue;

			// the only perk that hides you from the camera
			if ( p HasPerk( "specialty_nottargetedbyai" ) )
				continue;

			aimPoint = p.origin + ( 0, 0, 40 );
			toP      = aimPoint - origin;

			if ( Length( toP ) > maxRange )
				continue;

			if ( VectorDot( VectorNormalize( toP ), self.cameraViewDir ) < fovDot )
				continue;

			if ( !SightTracePassed( origin, aimPoint, false, self ) )
				continue;

			id = p GetEntityNumber();
			seenNow[id] = true;

			if ( !IsDefined( state.seen[id] ) )
			{
				if ( cameraSpikeObjAdd( team, id, p ) )
					state.seen[id] = true;
			}
		}

		// drop anything no longer visible (left view, died, hid, disconnected)
		keys = GetArrayKeys( state.seen );
		for ( k = 0; k < keys.size; k++ )
		{
			if ( !IsDefined( seenNow[keys[k]] ) )
			{
				cameraSpikeObjRemove( team, keys[k] );
				state.seen[keys[k]] = undefined;
			}
		}
	}
}

cameraSpikeScanCleanup( state )
{
	self waittill( "death" );
	cameraSpikeClearObjs( state );
}

cameraSpikeClearObjs( state )
{
	if ( !IsDefined( state.team ) )
		return;

	keys = GetArrayKeys( state.seen );
	for ( k = 0; k < keys.size; k++ )
		cameraSpikeObjRemove( state.team, keys[k] );

	state.seen = [];
}

// One objective per (team, enemy), shared by every camera of that team that sees
// the enemy, so multiple cameras don't burn through the objective ID pool.
cameraSpikeObjAdd( team, id, target )
{
	if ( !IsDefined( level.cs_obj ) )
		level.cs_obj = [];
	if ( !IsDefined( level.cs_obj[team] ) )
		level.cs_obj[team] = [];

	if ( IsDefined( level.cs_obj[team][id] ) )
	{
		level.cs_obj[team][id].count = level.cs_obj[team][id].count + 1;
		return true;
	}

	objID = maps\mp\gametypes\_gameobjects::getNextObjID();
	if ( !IsDefined( objID ) || objID < 0 )
		return false;

	Objective_Add( objID, "active", target.origin, level.cameraSpikeDotMaterial );
	Objective_OnEntity( objID, target );
	Objective_Team( objID, team );

	entry = SpawnStruct();
	entry.objID = objID;
	entry.count = 1;
	level.cs_obj[team][id] = entry;
	return true;
}

cameraSpikeObjRemove( team, id )
{
	if ( !IsDefined( level.cs_obj ) || !IsDefined( level.cs_obj[team] ) || !IsDefined( level.cs_obj[team][id] ) )
		return;

	entry = level.cs_obj[team][id];
	entry.count = entry.count - 1;

	if ( entry.count <= 0 )
	{
		Objective_Delete( entry.objID );
		maps\mp\gametypes\_gameobjects::releaseObjID( entry.objID );
		level.cs_obj[team][id] = undefined;
	}
}

watchStun()
{
	self endon( "death" );
	self.cameraHead endon( "death" );
	
	for ( ;; )
	{
		self waittill( "stunned" );
		if ( IsDefined( self.cameraHead ) )
		{
			self.cameraHead.stunned = true;
			self.cameraHead SetClientFlag( level.const_flag_stunned );
		}
		
		self waittill( "not_stunned" );
		if ( IsDefined( self.cameraHead ) )
		{
			self.cameraHead.stunned = false;
			self.cameraHead ClearClientFlag( level.const_flag_stunned );
		}
	}
}

watchShutdown( player )
{	
	cameraHead = self.cameraHead;
	self waittill( "death" );
	
	if ( isDefined( cameraHead ) )
		cameraHead delete();
		
	if ( isDefined( player ) && ( !isdefined( player.cameraSpike ) || player.cameraSpike == self ) )
	{
		player.cameraSpikeToggle = false;
		player.cameraSpike = undefined;
		player toggleCameraSpike( player.cameraSpikeToggle );
	}
}

watchToggle( player )
{
	self endon( "death" );
	self endon( "owner_changed" );
	player endon( "disconnect" );
	
	while ( true )
	{
		if ( player ActionSlotOneButtonPressed() && !player IsRemoteControlling() )
		{
			player.cameraSpikeToggle = !player.cameraSpikeToggle;
			player toggleCameraSpike( player.cameraSpikeToggle );
			while ( player ActionSlotOneButtonPressed() )
				wait 0.05;
		}
		wait 0.05;
	}
}

watchCameraSpikeDamage( watcher ) // self == camera spike
{
	self endon( "death" );
	self endon( "hacked" );

	self SetCanDamage( true );
	damageMax = 100;

	if ( !self maps\mp\gametypes\_weaponobjects::isHacked() )
	{
		self.damageTaken = 0;
	}
	
	while( true )
	{
		self.maxhealth = 100000;
		self.health = self.maxhealth;

		self waittill( "damage", damage, attacker, direction, point, type, tagName, modelName, partname, weaponName, iDFlags );

		if( !isdefined( attacker ) || !isplayer( attacker ) )
			continue;		

		if ( level.teamBased && attacker.team == self.owner.team && attacker != self.owner )
			continue;

		// most equipment should be flash/concussion-able, so it'll disable for a short period of time
		// check to see if the equipment has been flashed/concussed and disable it (checking damage < 5 is a bad idea, so check the weapon name)
		// we're currently allowing the owner/teammate to flash their own
		if ( IsDefined( weaponName ) )
		{
			// do damage feedback
			switch( weaponName )
			{
			case "concussion_grenade_mp":
			case "flash_grenade_mp":
				if( watcher.stunTime > 0 )
				{
					self thread maps\mp\gametypes\_weaponobjects::stunStart( watcher, watcher.stunTime ); 
				}

				// if we're not on the same team then show damage feedback
				if( level.teambased && self.owner.team != attacker.team )
				{
					if( maps\mp\gametypes\_globallogic_player::doDamageFeedback( weaponName, attacker ) )
						attacker maps\mp\gametypes\_damagefeedback::updateDamageFeedback( false );
				}
				// for ffa just make sure the owner isn't the same
				else if( !level.teambased && self.owner != attacker )
				{
					if( maps\mp\gametypes\_globallogic_player::doDamageFeedback( weaponName, attacker ) )
						attacker maps\mp\gametypes\_damagefeedback::updateDamageFeedback( false );
				}
				continue;

			default:
				if( maps\mp\gametypes\_globallogic_player::doDamageFeedback( weaponName, attacker ) )
					attacker maps\mp\gametypes\_damagefeedback::updateDamageFeedback( false );
				break;
			}
		}

		if( isPlayer( attacker ) && level.teambased && isDefined( attacker.team ) && self.owner.team == attacker.team && attacker != self.owner )
			continue;

		if( ( type == "MOD_MELEE" ) )
		{
			self.damageTaken = damageMax;
		}
		else
		{
			self.damageTaken += damage;
		}

		if( self.damageTaken >= damageMax )
		{
			attacker maps\mp\_properks::shotEquipment( self.owner, iDFlags );
			watcher thread maps\mp\gametypes\_weaponobjects::waitAndDetonate( self, 0.0, attacker );
		}
	}
}

watch_camera_head_damage( watcher, body ) // self == camera spike head
{
	self endon( "death" );
	body endon( "death" );

	self SetCanDamage( true );

	while( true )
	{
		self.maxhealth = 100000;
		self.health = self.maxhealth;

		self waittill( "damage", damage, attacker, direction, point, type, tagName, modelName, partname, weapon, iDFlags );
		body notify( "damage", damage, attacker, direction, point, type, tagName, modelName, partname, weapon, iDFlags );
	}
}

toggleCameraSpike( enable )
{
	self endon( "disconnect" );

	// Overlay is never allowed on: always force it off, whatever was requested.
	// Called on spawn, owner change and shutdown, so it is explicitly cleared each time.
	self SetCameraSpikeActive( false );
}
