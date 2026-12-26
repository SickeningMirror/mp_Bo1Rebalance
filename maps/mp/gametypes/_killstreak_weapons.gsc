#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

init()
{
	PreCacheShader( "hud_ks_minigun" );
	PreCacheShader( "hud_ks_m202" );

	maps\mp\gametypes\_hardpoints::registerKillstreak("minigun_mp", "minigun_mp", "killstreak_minigun", "minigun_used", ::useCarriedKillstreakWeapon, false, true, "MINIGUN_USED" );
	maps\mp\gametypes\_hardpoints::registerKillstreakStrings("minigun_mp", &"KILLSTREAK_EARNED_MINIGUN", &"KILLSTREAK_MINIGUN_NOT_AVAILABLE", &"KILLSTREAK_MINIGUN_INBOUND" );
	maps\mp\gametypes\_hardpoints::registerKillstreakDialog("minigun_mp", "mpl_killstreak_minigun", "kls_death_used", "","kls_death_enemy", "", "kls_death_ready");
	maps\mp\gametypes\_hardpoints::registerKillstreakDevDvar("minigun_mp", "scr_giveminigun");

	maps\mp\gametypes\_hardpoints::registerKillstreak("m202_flash_mp", "m202_flash_mp", "killstreak_m202_flash", "m202_flash_used", ::useCarriedKillstreakWeapon, false, true, "M202_FLASH_USED" );
	maps\mp\gametypes\_hardpoints::registerKillstreakStrings("m202_flash_mp", &"KILLSTREAK_EARNED_M202_FLASH", &"KILLSTREAK_M202_FLASH_NOT_AVAILABLE", &"KILLSTREAK_M202_FLASH_INBOUND" );
	maps\mp\gametypes\_hardpoints::registerKillstreakDialog("m202_flash_mp", "mpl_killstreak_tvmissile", "kls_grim_used", "","kls_grim_enemy", "", "kls_grim_ready");
	maps\mp\gametypes\_hardpoints::registerKillstreakDevDvar("m202_flash_mp", "scr_givem202flash");

		// tv guided missile 
	// gets dropped in using a care package and the killstreak is in the crate
	maps\mp\gametypes\_hardpoints::registerKillstreak("m220_tow_mp", "m220_tow_mp", "killstreak_m220_tow", "m220_tow_used", ::useCarriedKillstreakWeapon, true, true, "M220_TOW_USED" );
	maps\mp\gametypes\_hardpoints::registerKillstreakStrings("m220_tow_mp", &"KILLSTREAK_EARNED_M220_TOW", &"KILLSTREAK_M220_TOW_NOT_AVAILABLE", &"KILLSTREAK_M220_TOW_INBOUND");
	maps\mp\gametypes\_hardpoints::registerKillstreakDialog("m220_tow_mp", "mpl_killstreak_tvmissile", "kls_tv_used", "","kls_tv_enemy", "", "kls_tv_ready");

	maps\mp\gametypes\_hardpoints::registerKillstreak("m220_tow_drop_mp", "m220_tow_drop_mp", "killstreak_m220_tow_drop", "m220_tow_used", ::useKillstreakWeaponDrop, undefined, true );
	maps\mp\gametypes\_hardpoints::registerKillstreakStrings("m220_tow_drop_mp", &"KILLSTREAK_EARNED_M220_TOW", &"KILLSTREAK_AIRSPACE_FULL", &"KILLSTREAK_M220_TOW_INBOUND");
	maps\mp\gametypes\_hardpoints::registerKillstreakDialog("m220_tow_drop_mp", "mpl_killstreak_tvmissile", "kls_tv_used", "","kls_tv_enemy", "", "kls_tv_ready");
	maps\mp\gametypes\_hardpoints::registerKillstreakDevDvar("m220_tow_mp", "scr_givem220tow");

	//maps\mp\gametypes\_hardpoints::registerKillstreak("mp40_drop_mp", "mp40_drop_mp", "killstreak_mp40_drop", "mp40_used", ::useCarriedKillstreakWeapon, false, false, "MP40_USED" );
	//maps\mp\gametypes\_hardpoints::registerKillstreakAltWeapon( "mp40_drop_mp", "mp40_blinged_mp" );
	//maps\mp\gametypes\_hardpoints::registerKillstreakStrings("mp40_drop_mp", &"KILLSTREAK_EARNED_MP40", &"KILLSTREAK_MP40_NOT_AVAILABLE", &"KILLSTREAK_MP40_INBOUND" );
	//maps\mp\gametypes\_hardpoints::registerKillstreakDialog("mp40_drop_mp", "mpl_killstreak_mp40", "kls_mp40_used", "","kls_mp40_enemy", "", "kls_mp40_ready");
	//maps\mp\gametypes\_hardpoints::registerKillstreakDevDvar("mp40_drop_mp", "scr_givemp40");
		
	level.killStreakIcons["killstreak_minigun"] = "hud_ks_minigun";
	level.killStreakIcons["killstreak_m202_flash_mp"] = "hud_ks_m202";
	level.killStreakIcons["killstreak_m220_tow_drop_mp"] = "hud_ks_tv_guided_marker";
	level.killStreakIcons["killstreak_m220_tow_mp"] = "hud_ks_tv_guided_missile";
	//level.killStreakIcons["killstreak_mp40_mp"] = "hud_mp40";
	level thread onPlayerConnect();
}

onPlayerConnect()
{
	for(;;)
	{
		level waittill( "connecting", player );

		player thread onPlayerSpawned();
	}
}

onPlayerSpawned()
{
	self endon( "disconnect" );

	for(;;)
	{
		self waittill( "spawned_player" );
	
		self.firedKillstreakWeapon = false;
		self.usingKillstreakHeldWeapon = undefined;
		self thread watchKillstreakWeaponUsage();
		self thread watchKillstreakWeaponDelay();
	}
}

watchKillstreakWeaponDelay()
{
	self endon( "disconnect" );
	self endon( "death" );

	while(1)
	{
		currentWeapon = self GetCurrentWeapon();
		self waittill( "weapon_change", newWeapon );

		if( !maps\mp\gametypes\_hardpoints::isKillstreakWeapon(newWeapon) )
		{
			wait( 0.5 );
			continue;
		}

		if( level.killstreakRoundDelay >= (maps\mp\gametypes\_globallogic_utils::getTimePassed() / 1000) && 
			maps\mp\gametypes\_hardpoints::isDelayableKillstreak(newWeapon) && isHeldKillstreakWeapon(newWeapon) )
		{
			timeLeft = Int( level.killstreakRoundDelay - (maps\mp\gametypes\_globallogic_utils::getTimePassed() / 1000) );
			
			if( !timeLeft )
				timeLeft = 1;

			self iPrintLnBold( &"MP_UNAVAILABLE_FOR_N", " " + timeLeft + " ", &"EXE_SECONDS" );

			self switchToWeapon( currentWeapon );
			wait(0.5);
		}
	}
}

useKillstreakWeaponDrop(hardpointType)
{
	if( self maps\mp\gametypes\_supplydrop::isSupplyDropGrenadeAllowed(hardpointType) == false )
		return false;

	self thread maps\mp\gametypes\_supplydrop::refCountDecChopperOnDisconnect();
	
	result = self maps\mp\gametypes\_supplydrop::useSupplyDropMarker();
	
	self notify( "supply_drop_marker_done" );

	if ( !IsDefined(result) || !result )
	{
		return false;
	}

	return result;
}

useCarriedKillstreakWeapon( hardpointType )
{
	if ( self maps\mp\_killstreakrules::isKillstreakAllowed( hardpointType, self.team ) == false )
		return false;

	if( !isDefined(hardpointType) )
		return false;

	currentWeapon = self GetCurrentWeapon();

	if( hardpointType == "none" )
		return false;

	level maps\mp\gametypes\_weapons::addLimitedWeapon( hardpointType, self, 3 );

	self.firedKillstreakWeapon = false;
	//This will make it so the player cannot pick up weapons while using this weapon for the first time.
	self setBlockWeaponPickup(hardpointType, true);

	//Monitor weapon switching from the killstreak weapon
	self thread watchKillsteakWeaponSwitch( hardpointType );
	self thread watchHeldKillstreakDeath( hardpointType );
	self thread trackHeldKillstreakAmmo( hardpointType );
	
	//We will monitor when to take the killstreak.
	/*currentKillstreakId = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();
	self thread watchKillstreakWeaponUsage( hardpointType, currentKillstreakId );*/
	self.usingKillstreakHeldWeapon = true;
	return false;
}

watchKillsteakWeaponSwitch( killstreakWeapon )
{
	self endon( "disconnect" );
	self endon( "death" );
	//self endon( "killstreak_weapon_taken" );
	KillstreakId = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();

	while(1)
	{
		currentWeapon = self GetCurrentWeapon();
		self waittill( "weapon_change", newWeapon );

		if( newWeapon == "none" )
			continue;

		if( !self checkIfSwitchableWeapon( currentWeapon, newWeapon, killstreakWeapon, KillstreakId ) )
			continue;

		// a real switch away from the held killstreak weapon: save what is left (BO2 style)
		// a zero reading only counts as "empty" while the player is alive and still holds the weapon
		remaining = self saveHeldKillstreakAmmo( killstreakWeapon, KillstreakId, isAlive( self ) );
		ksAmmoDebug( "KS switch: " + killstreakWeapon + " remaining=" + remaining );

		self.usingKillstreakHeldWeapon = undefined;
		self notify( "killstreak_weapon_switch" ); // ends the death/ammo watchers for this selection

		if ( remaining == 0 )
		{
			// empty: the killstreak is used up
			self TakeWeapon( killstreakWeapon );
			self.firedKillstreakWeapon = true;

			waittillframeend;
			maps\mp\gametypes\_hardpoints::removeUsedKillstreak( killstreakWeapon, KillstreakId );
			self maps\mp\gametypes\_hardpoints::activateNextKillstreak();
		}
		else
		{
			// ammo left: the killstreak stays on the stack and the weapon stays in the inventory
			self.firedKillstreakWeapon = false;
		}

		break;

	}
}

checkIfSwitchableWeapon( currentWeapon, newWeapon, killstreakWeapon, currentKillstreakId )
{
	switchableWeapon = true;
	topKillstreak = maps\mp\gametypes\_hardpoints::getTopKillstreak();
	killstreakId = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();

	if( !isDefined(killstreakId) )
		killstreakId = -1;

	if ( self HasWeapon( killstreakWeapon ) && !self GetAmmoCount( killstreakWeapon ) )//Safty check that we're holding an empty killstreak weapon
		switchableWeapon = true;
	else if( self.firedKillstreakWeapon && newWeapon == killstreakWeapon && isHeldKillstreakWeapon( currentWeapon ) )//We have a new version of the killstreak weapon and we've already shot the equipped one
		switchableWeapon = true;
	else if( IsWeaponEquipment(newWeapon) )
		switchableWeapon = true;
	else if( isdefined( level.grenade_array[newWeapon] ) )
		switchableWeapon = false;
	else if( isHeldKillstreakWeapon( newWeapon ) && isHeldKillstreakWeapon( currentWeapon ) && currentKillstreakId != killstreakId )//new held killstreak weapon
		switchableWeapon = true;
	else if( maps\mp\gametypes\_hardpoints::isKillstreakWeapon( newWeapon ) )//allow killstreaks to be called in
		switchableWeapon = false;
	else if( isGameplayWeapon( newWeapon ) )//check for briefcase bomb, syrette, etc.
		switchableWeapon = false;
	else if( self.firedKillstreakWeapon )
		switchableWeapon = true;
	else if( self.lastNonKillstreakWeapon == killstreakWeapon )
		switchableWeapon = true;
	else if( isDefined(topKillstreak) && topKillstreak == killstreakWeapon && currentKillstreakId == killstreakId )//putting the killstreak away
		switchableWeapon = true;


	return switchableWeapon;

}

watchKillstreakWeaponUsage()
{
		self endon( "disconnect" );
		self endon( "death" );

		while( 1 )
		{
			self waittill( "weapon_fired", killstreakWeapon );

			if( !isHeldKillstreakWeapon(killstreakWeapon) )
			{
				wait(0.1);
				continue;
			}

			if( self.firedKillstreakWeapon )
				continue;

			self.firedKillstreakWeapon = true;

			// the killstreak now stays on the stack until its ammo is gone, so the use is announced
			// and counted only the first time it is fired, not every time it is re-equipped
			id = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();
			if( !IsDefined( id ) )
				continue;

			if( !IsDefined( self.pers["killstreak_announced"] ) )
				self.pers["killstreak_announced"] = [];

			if( IsDefined( self.pers["killstreak_announced"][id] ) )
				continue;

			self.pers["killstreak_announced"][id] = true;

			level thread maps\mp\_popups::DisplayTeamMessageToAll( level.killstreaks[killstreakWeapon].inboundText, self );

			self maps\mp\gametypes\_globallogic_score::setWeaponStat( killstreakWeapon, 1, "used" );
			self maps\mp\gametypes\_hardpoints::playKillstreakStartDialog( killstreakWeapon, self.team );
		}
}

isHeldKillstreakWeapon( killstreakType )
{
	switch( killstreakType )
	{
	case "minigun_mp":
	case "m202_flash_mp":
	case "m220_tow_mp":
	case "mp40_drop_mp":
		return true;
	}

	return false;
}

isGameplayWeapon( weapon )
{
	switch( weapon )
	{
	case "syrette_mp":
	case "briefcase_bomb_mp":
	case "briefcase_bomb_defuse_mp":
		return true;
	default:
		return false;
	}

	return false;
}

// HELD KILLSTREAK AMMO (BO2 style)
// The ammo left in a held killstreak weapon is stored per killstreak stack entry (its unique id) so it
// survives switching weapons and dying. _hardpoints::giveKillstreakWeapon applies it when the weapon is given.

// Returns the ammo left, or -1 if it can't be known.
// A zero reading only counts when allowZero is set: the engine can clear or strip the weapon around death,
// and that must not look like an empty weapon.
saveHeldKillstreakAmmo( weapon, id, allowZero ) // self == player
{
	// the weapon is already gone (dropped or stripped): trust the last value saved while it was in hand
	if ( !self HasWeapon( weapon ) )
		return self savedKillstreakAmmoTotal( id );

	total = self GetAmmoCount( weapon );

	if ( total <= 0 && !allowZero )
		return self savedKillstreakAmmoTotal( id );

	if ( total < 0 )
		total = 0;

	if ( !IsDefined( id ) )
		return total;

	clip = self GetWeaponAmmoClip( weapon );
	if ( clip > total )
		clip = total;

	if ( !IsDefined( self.pers["killstreak_saved_clip"] ) )
	{
		self.pers["killstreak_saved_clip"] = [];
		self.pers["killstreak_saved_stock"] = [];
	}

	self.pers["killstreak_saved_clip"][id] = clip;
	self.pers["killstreak_saved_stock"][id] = total - clip;

	return total;
}

// -1 if nothing has been saved for this stack entry
savedKillstreakAmmoTotal( id ) // self == player
{
	if ( !IsDefined( id ) || !IsDefined( self.pers["killstreak_saved_clip"] ) || !IsDefined( self.pers["killstreak_saved_clip"][id] ) )
		return -1;

	return self.pers["killstreak_saved_clip"][id] + self.pers["killstreak_saved_stock"][id];
}

// keep the saved ammo current while the weapon is in hand, so it is right even if the engine clears it on death
trackHeldKillstreakAmmo( weapon ) // self == player
{
	self notify( "ks_held_track_restart" );
	self endon( "ks_held_track_restart" );
	self endon( "disconnect" );
	self endon( "death" );
	self endon( "killstreak_weapon_switch" );

	id = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();

	for ( ;; )
	{
		wait( 0.05 );

		if ( self GetCurrentWeapon() == weapon )
			self saveHeldKillstreakAmmo( weapon, id, true );
	}
}

watchHeldKillstreakDeath( weapon ) // self == player
{
	self notify( "ks_held_death_restart" );
	self endon( "ks_held_death_restart" );
	self endon( "disconnect" );
	self endon( "killstreak_weapon_switch" );

	id = maps\mp\gametypes\_hardpoints::getTopKillstreakUniqueId();

	self waittill( "death" );

	// zero readings are ignored here, so the last value saved while alive is what counts
	remaining = self saveHeldKillstreakAmmo( weapon, id, false );

	ksAmmoDebug( "KS death: " + weapon + " remaining=" + remaining );

	// ammo left, or unknown: the killstreak stays on the stack and is back on the next spawn
	if ( remaining != 0 )
		return;

	// the weapon was seen empty while alive: the killstreak is used up
	maps\mp\gametypes\_hardpoints::removeUsedKillstreak( weapon, id );
}

// set scr_ks_ammo_debug 1 to print what the carry-over is doing
ksAmmoDebug( msg )
{
	if ( !GetDvarInt( "scr_ks_ammo_debug" ) )
		return;

	iPrintLn( msg );
	println( msg );
}