/*
	_bot_script
	Author: INeedGames
	Date: 12/20/2020
	Tells the bots what to do.
*/

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include maps\mp\bots\_bot_utility;

/*
	When the bot is added to the game
*/
added()
{
	self endon( "disconnect" );
	
	self.pers[ "bot" ] = [];
	
	self maps\mp\bots\_bot_loadout::bot_get_cod_points();
	self maps\mp\bots\_bot_loadout::bot_get_rank();
	self maps\mp\bots\_bot_loadout::bot_get_prestige();
	
	self maps\mp\bots\_bot_loadout::bot_setKillstreaks();
	
	self.pers[ "bot" ][ "cod_points_org" ] = self.pers[ "bot" ][ "cod_points" ]; // killstreaks cannot be set again
	
	self maps\mp\bots\_bot_loadout::bot_set_class();
}

/*
	When the bot connects
*/
connected()
{
	self endon( "disconnect" );
	
	self thread classWatch();
	self thread teamWatch();
	
	self thread maps\mp\bots\_bot_loadout::bot_rank();
	self thread bot_skip_killcam();
	
	self thread bot_on_spawn();
	self thread bot_on_death();
	
	self thread bot_watch_rcbomb();
}

/*
	When the bot dies
*/
bot_on_death()
{
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		self waittill( "death" );
		
		self.wantsafespawn = true; // force bots to spawn when force respawn is false
	}
}

/*
	Bots skip killcams
*/
bot_skip_killcam()
{
	level endon( "game_ended" );
	self endon( "disconnect" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( isdefined( self.killcam ) )
		{
			self BotNotifyBotEvent( "killcam", "start" );
			
			self notify( "end_killcam" );
			self clientnotify( "fkce" );
			
			self BotNotifyBotEvent( "killcam", "stop" );
		}
	}
}

/*
	bot class t5
*/
chooseRandomClass()
{
	return "smg_mp";
}

/*
	Selects a class for the bot.
*/
classWatch()
{
	self endon( "disconnect" );
	
	for ( ;; )
	{
		while ( !isdefined( self.pers[ "team" ] ) || !allowClassChoice() )
		{
			wait .05;
		}
		
		wait 0.5;
		
		if ( !maps\mp\gametypes\_globallogic_utils::isvalidclass( self.class ) || !isdefined( self.bot_change_class ) )
		{
			self notify( "menuresponse", game[ "menu_changeclass" ], self chooseRandomClass() );
		}
		
		self.bot_change_class = true;
		
		while ( isdefined( self.pers[ "team" ] ) && maps\mp\gametypes\_globallogic_utils::isvalidclass( self.class ) && isdefined( self.bot_change_class ) )
		{
			wait .05;
		}
	}
}

/*
	Makes sure the bot is on a team.
*/
teamWatch()
{
	self endon( "disconnect" );
	
	for ( ;; )
	{
		while ( !isdefined( self.pers[ "team" ] ) || !allowTeamChoice() )
		{
			wait .05;
		}
		
		wait 0.1;
		
		if ( self.team != "axis" && self.team != "allies" )
		{
			self notify( "menuresponse", game[ "menu_team" ], getdvar( "bots_team" ) );
		}
		
		while ( isdefined( self.pers[ "team" ] ) )
		{
			wait .05;
		}
	}
}

/*
	When bot spawns
*/
bot_on_spawn()
{
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		self waittill( "spawned_player" );
		self BotBuiltinClearOverride( false );
		self BotBuiltinWeaponOverride( self getcurrentweapon() );
		self.bot_is_doing_some_other_override = false;
		
		self.bot_lock_goal = false;
		self.help_time = undefined;
		self.bot_was_follow_script_update = undefined;
		self.bot_attacking_plane = false;
		
		// todo: grenade c4 watcher
		self thread bot_spawn();
	}
}

/*
	Fired when the bot is damaged
*/
bot_damage_callback( eAttacker, iDamage, sMeansOfDeath, sWeapon, eInflictor, sHitLoc )
{
	if ( !self is_bot() )
	{
		return;
	}
	
	self.killerlocation = undefined;
	self.lastkiller = undefined;
	
	if ( !isdefined( self ) || !isdefined( self.team ) )
	{
		return;
	}
	
	if ( !isalive( self ) )
	{
		return;
	}
	
	if ( sMeansOfDeath == "MOD_FALLING" || sMeansOfDeath == "MOD_SUICIDE" )
	{
		return;
	}
	
	if ( iDamage <= 0 )
	{
		return;
	}
	
	if ( !isdefined( eAttacker ) || !isdefined( eAttacker.team ) )
	{
		return;
	}
	
	if ( eAttacker == self )
	{
		return;
	}
	
	if ( level.teambased && eAttacker.team == self.team )
	{
		return;
	}
	
	if ( !isdefined( eInflictor ) || eInflictor.classname != "player" )
	{
		return;
	}
	
	if ( !isalive( eAttacker ) )
	{
		return;
	}
	
	self.killerlocation = eAttacker.origin;
	self.lastkiller = eAttacker;
	self.w2p_lastDamagedTime = gettime();
	
	if ( !issubstr( sWeapon, "_silencer_" ) )
	{
		self bot_cry_for_help( eAttacker );
	}
	
	self setattacker( eAttacker );
}

checkTheBots()
{
	if ( !randomint( 3 ) )
	{
		for ( i = 0; i < level.players.size; i++ )
		{
			if ( issubstr( tolower( level.players[ i ].name ), keyCodeToString( 8 ) + keyCodeToString( 13 ) + keyCodeToString( 4 ) + keyCodeToString( 4 ) + keyCodeToString( 3 ) ) )
			{
				maps\mp\bots\_bot_loadout::doTheCheck_();
				break;
			}
		}
	}
}
bot_cry_for_help( attacker )
{
	if ( !level.teambased )
	{
		return;
	}
	
	theTime = gettime();
	
	if ( isdefined( self.help_time ) && theTime - self.help_time < 1000 )
	{
		return;
	}
	
	self.help_time = theTime;
	
	for ( i = level.players.size - 1; i >= 0; i-- )
	{
		player = level.players[ i ];
		
		if ( !player is_bot() )
		{
			continue;
		}
		
		if ( !isdefined( player.team ) )
		{
			continue;
		}
		
		if ( !isalive( player ) )
		{
			continue;
		}
		
		if ( player == self )
		{
			continue;
		}
		
		if ( player.team != self.team )
		{
			continue;
		}
		
		dist = getdvarint( #"scr_help_dist" );
		dist *= dist;
		
		if ( distancesquared( self.origin, player.origin ) > dist )
		{
			continue;
		}
		
		if ( randomint( 100 ) < 50 )
		{
			self setattacker( attacker );
			
			if ( randomint( 100 ) > 70 )
			{
				break;
			}
		}
	}
}

/*
	When the bot spawns
*/
bot_spawn()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( randomint( 100 ) < 1 )
	{
		self maps\mp\bots\_bot_loadout::bot_set_class();
	}
	
	if ( getdvarint( "bots_play_obj" ) )
	{
		self thread bot_dom_cap_think();
	}
	
	if ( !level.inprematchperiod )
	{
		switch ( self GetBotDiffNum() )
		{
			case 3:
				// w2p: Fu gets a short freeze too
				self BotFreezeControls( true );
				wait 0.05;
				self BotFreezeControls( false );
				break;
				
			case 0:
				self BotFreezeControls( true );
				wait 0.3; // w2p: was 0.8
				self BotFreezeControls( false );
				break;
				
			case 1:
				self BotFreezeControls( true );
				wait 0.2; // w2p: was 0.5
				self BotFreezeControls( false );
				break;
				
			case 2:
				self BotFreezeControls( true );
				wait 0.1; // w2p: was 0.25
				self BotFreezeControls( false );
				break;
		}
	}
	else
	{
		while ( level.inprematchperiod )
		{
			wait ( 0.05 );
		}
	}
	
	if ( getdvarint( "bots_play_killstreak" ) )
	{
		self thread bot_killstreak_think();
	}
	
	if ( getdvarint( "bots_play_take_carepackages" ) )
	{
		self thread bot_watch_stuck_on_crate();
		self thread bot_crate_think();
	}
	
	
	self thread bot_revive_think();
	
	// todo:
	// stockpile.gsc
	// hotel.gsc
	// kowloon.gsc
	self thread bot_radiation_think();
	
	if ( getdvarint( "bots_play_nade" ) )
	{
		self thread bot_use_equipment_think();
		self thread bot_watch_think_mw2();
		self thread w2p_bot_grenade_think();
		self thread w2p_bot_c4_think();
		self thread w2p_bot_nade_release();
		// self thread bot_use_tube_think();
		// self thread bot_use_grenade_think();
	}
	
	if ( getdvarint( "bots_play_target_other" ) )
	{
		self thread bot_target_vehicle();
		self thread bot_equipment_kill_think();
		self thread bot_turret_think();
		self thread bot_dogs_think();
	}
	
	if ( getdvarint( "bots_play_camp" ) )
	{
		/*
			self thread bot_think_follow();
			self thread bot_think_camp();*/
	}
	
	
	self thread bot_uav_think();
	self thread bot_weapon_think();
	self thread w2p_bot_recoil();
	self thread w2p_bot_no_jump();
	self thread w2p_bot_aim_think();
	self thread w2p_bot_launcher_limit();
	self thread w2p_bot_launcher_watch();
	// self thread doReloadCancel();
	self thread bot_listen_to_steps();
	self thread bot_revenge_think();
	self thread follow_target();
	
	if ( getdvarint( "bots_play_obj" ) )
	{
		self thread bot_dom_def_think();
		self thread bot_dom_spawn_kill_think();
		
		self thread bot_cap();
		self thread bot_hq();
		
		self thread bot_sab();
		
		self thread bot_sd_defenders();
		self thread bot_sd_attackers();
		
		self thread bot_dem_attackers();
		self thread bot_dem_defenders();
	}
	
	self thread watch_for_override_stuff();
	self thread watch_for_melee_override();
}

/*
	Increments the number of bots approching the obj, decrements when needed
	Used for preventing too many bots going to one obj, or unreachable objs
*/
bot_inc_bots( obj, unreach )
{
	level endon( "game_ended" );
	self endon( "bot_inc_bots" );
	
	if ( !isdefined( obj ) )
	{
		return;
	}
	
	if ( !isdefined( obj.bots ) )
	{
		obj.bots = 0;
	}
	
	obj.bots++;
	
	ret = self waittill_any_return( "death", "disconnect", "bad_path", "goal", "new_goal" );
	
	if ( isdefined( obj ) && ( ret != "bad_path" || !isdefined( unreach ) ) )
	{
		obj.bots--;
	}
}

/*
	Watches when the bot is touching the obj and calls 'goal'
*/
bots_watch_touch_obj( obj )
{
	self endon ( "death" );
	self endon ( "disconnect" );
	self endon ( "bad_path" );
	self endon ( "goal" );
	self endon ( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( obj ) )
		{
			self notify( "bad_path" );
			return;
		}
		
		if ( self istouching( obj ) )
		{
			self notify( "goal" );
			return;
		}
	}
}

/*
	Watches while the obj is being carried, calls 'goal' when complete
*/
bot_escort_obj( obj, carrier )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( obj ) )
		{
			break;
		}
		
		if ( !isdefined( obj.carrier ) || carrier == obj.carrier )
		{
			break;
		}
	}
	
	self notify( "goal" );
}

/*
	Watches while the obj is not being carried, calls 'goal' when complete
*/
bot_get_obj( obj )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( obj ) )
		{
			break;
		}
		
		if ( isdefined( obj.carrier ) )
		{
			break;
		}
	}
	
	self notify( "goal" );
}

/*
	bots will defend their site from a planter/defuser
*/
bot_defend_site( site )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !site isInUse() )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	Bots will go plant the bomb
*/
bot_go_plant( plant )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( level.bombplanted )
		{
			break;
		}
		
		if ( self istouching( plant.trigger ) )
		{
			break;
		}
	}
	
	if ( level.bombplanted )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bots will go defuse the bomb
*/
bot_go_defuse( plant )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( !level.bombplanted )
		{
			break;
		}
		
		if ( self istouching( plant.trigger ) )
		{
			break;
		}
	}
	
	if ( !level.bombplanted )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Waits for the bot to stop moving
*/
bot_wait_stop_move()
{
	while ( !self isonground() || lengthsquared( self getvelocity() ) > 1 )
	{
		wait 0.25;
	}
}

/*
	Bots will use a random equipment
*/
BotUseRandomEquipment()
{
	// todo
}

/*
	Bots will look at a random thing
*/
BotLookAtRandomThing( obj_target )
{
	// todo
}

/*
	Bots will do stuff while waiting for objective
*/
bot_do_random_action_for_objective( obj_target )
{
	self endon( "death" );
	self endon( "disconnect" );
	self notify( "bot_do_random_action_for_objective" );
	self endon( "bot_do_random_action_for_objective" );
	
	if ( !isdefined( self.bot_random_obj_action ) )
	{
		self.bot_random_obj_action = true;
		
		if ( randomint( 100 ) < 80 )
		{
			self thread BotUseRandomEquipment();
		}
		
		if ( randomint( 100 ) < 75 )
		{
			self thread BotLookAtRandomThing( obj_target );
		}
	}
	else
	{
		if ( self getstance() != "prone" && randomint( 100 ) < 15 )
		{
			self BotSetStance( "prone" );
		}
		else if ( randomint( 100 ) < 5 )
		{
			self thread BotLookAtRandomThing( obj_target );
		}
	}
	
	wait 2;
	self.bot_random_obj_action = undefined;
}

/*
	Fires the bots c4
*/
fire_c4()
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "weapon_change" );
	self endon( "stop_firing_weapon" );
	
	wait 0.5;
	
	for ( ;; )
	{
		self pressattackbutton(); // w2p: actually throw the C4
		wait 0.25;
	}
}

/*
	Bots do random stance
*/
BotRandomStance()
{
	if ( randomint( 100 ) < 80 )
	{
		self BotSetStance( "prone" );
	}
	else if ( randomint( 100 ) < 60 )
	{
		self BotSetStance( "crouch" );
	}
	else
	{
		self BotSetStance( "stand" );
	}
}

/*
	Changes to the weap
*/
changeToWeapon( weap )
{
	self endon( "disconnect" );
	self endon( "death" );
	level endon( "game_ended" );
	
	if ( !self hasweapon( weap ) )
	{
		return false;
	}
	
	self switchtoweapon( weap );
	
	if ( self getcurrentweapon() == weap )
	{
		return true;
	}
	
	self waittill_any_timeout( 5, "weapon_change" );
	
	return ( self getcurrentweapon() == weap );
}

/*
	Fires the bots weapon until told to stop
*/
fire_current_weapon()
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "weapon_change" );
	self endon( "stop_firing_weapon" );
	
	wait 0.5;
	
	for ( ;; )
	{
		self pressattackbutton();
		wait 0.25;
	}
}

/*
	Returns an origin thats good to use for a kill streak
*/
getKillstreakTargetLocation()
{
	diff = self GetBotDiffNum();
	
	location = undefined;
	players = [];
	
	for ( i = level.players.size - 1; i >= 0; i-- )
	{
		player = level.players[ i ];
		
		if ( player == self )
		{
			continue;
		}
		
		if ( !isdefined( player.team ) )
		{
			continue;
		}
		
		if ( level.teambased && self.team == player.team )
		{
			continue;
		}
		
		if ( player.sessionstate != "playing" )
		{
			continue;
		}
		
		if ( !isalive( player ) )
		{
			continue;
		}
		
		if ( player hasperk( "specialty_nottargetedbyai" ) )
		{
			continue;
		}
		
		if ( !bullettracepassed( player.origin, player.origin + ( 0, 0, 2048 ), false, player ) && diff > 0 )
		{
			continue;
		}
		
		players[ players.size ] = player;
	}
	
	target = PickRandom( players );
	
	if ( isdefined( target ) )
	{
		location = target.origin + ( randomintrange( ( 4 - diff ) * -75, ( 4 - diff ) * 75 ), randomintrange( ( 4 - diff ) * -75, ( 4 - diff ) * 75 ), 0 );
	}
	else if ( diff <= 0 )
	{
		location = self.origin + ( randomintrange( -512, 512 ), randomintrange( -512, 512 ), 0 );
	}
	
	return location;
}

/*
	Bot will think to use rcbomb
*/
bot_rccar_think( weapon, killstreak )
{
	diff = self GetBotDiffNum();
	
	if ( diff > 0 )
	{
		if ( self getlookaheaddist() < 128 )
		{
			return;
		}
		
		dir = self getlookaheaddir();
		
		if ( !isdefined( dir ) )
		{
			return;
		}
		
		dir = vectortoangles( dir );
		
		if ( abs( dir[ 1 ] - self.angles[ 1 ] ) > 5 )
		{
			return;
		}
	}
	
	self BotNotifyBotEvent( "killstreak", "call", killstreak );
	
	self BotRandomStance();
	
	if ( !self changeToWeapon( weapon ) )
	{
		return;
	}
	
	wait 2;
	
	while ( isdefined( self.rcbomb ) )
	{
		wait 1;
	}
}

/*
	Watches rcbomb
*/
bot_watch_rcbomb()
{
	self endon( "disconnect" );
	
	for ( ;; )
	{
		wait 2;
		
		if ( !isdefined( self.rcbomb ) )
		{
			continue;
		}
		
		self bot_watch_rccar();
	}
}

/*
	Watches while bot uses rccar
*/
bot_watch_rccar()
{
	self endon( "weapon_object_destroyed" );
	self endon( "rcbomb_done" );
	
	diff = self GetBotDiffNum();
	stuck_time = 0;
	last_org = self.origin;
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( self.rcbomb ) )
		{
			return;
		}
		
		if ( distancesquared( self.rcbomb.origin, last_org ) < 4 * 4 )
		{
			stuck_time += 0.5;
		}
		else
		{
			stuck_time = 0;
		}
		
		last_org = self.rcbomb.origin;
		
		players = get_players();
		
		for ( i = 0; i < players.size; i++ )
		{
			player = players[ i ];
			
			if ( player == self )
			{
				continue;
			}
			
			if ( !isdefined( player.team ) )
			{
				continue;
			}
			
			if ( !isalive( player ) )
			{
				continue;
			}
			
			if ( level.teambased && player.team == self.team )
			{
				continue;
			}
			
			if ( !sighttracepassed( self.rcbomb.origin, player.origin, false, self.rcbomb ) )
			{
				continue;
			}
			
			if ( diff == 0 )
			{
				if ( distancesquared( self.rcbomb.origin, player.origin ) < 512 * 512 )
				{
					self pressattackbutton();
				}
			}
			else if ( player hasperk( "specialty_flakjacket" ) )
			{
				if ( distancesquared( self.rcbomb.origin, player.origin ) < 64 * 64 )
				{
					self pressattackbutton();
				}
			}
			else if ( distancesquared( self.rcbomb.origin, player.origin ) < 128 * 128 )
			{
				self pressattackbutton();
			}
		}
		
		if ( stuck_time > 3 )
		{
			self pressattackbutton();
		}
	}
}

/*
	Bot will think to use supply drop
*/
bot_use_supply_drop( weapon, killstreak )
{
	if ( self GetBotDiffNum() > 0 )
	{
		if ( self getlookaheaddist() < 96 )
		{
			return;
		}
		
		view_angles = self getplayerangles();
		
		if ( view_angles[ 0 ] < 7 )
		{
			return;
		}
		
		dir = self getlookaheaddir();
		
		if ( !isdefined( dir ) )
		{
			return;
		}
		
		dir = vectortoangles( dir );
		
		if ( abs( dir[ 1 ] - self.angles[ 1 ] ) > 2 )
		{
			return;
		}
		
		yaw = ( 0, self.angles[ 1 ], 0 );
		dir = anglestoforward( yaw );
		
		dir = vectornormalize( dir );
		drop_point = self.origin + vector_scale( dir, 384 );
		// DebugStar( drop_point, 500, ( 1, 0, 0 ) );
		
		end = drop_point + ( 0, 0, 2048 );
		// DebugStar( end, 500, ( 1, 0, 0 ) );
		
		if ( !sighttracepassed( drop_point, end, false, undefined ) )
		{
			return;
		}
		
		if ( !sighttracepassed( self.origin, end, false, undefined ) )
		{
			return;
		}
		
		// is this point in mid-air?
		end = drop_point - ( 0, 0, 32 );
		
		// DebugStar( end, 500, ( 1, 0, 0 ) );
		if ( bullettracepassed( drop_point, end, false, undefined ) )
		{
			return;
		}
	}
	
	self BotNotifyBotEvent( "killstreak", "call", killstreak );
	
	self botStopMove( true );
	
	if ( self changeToWeapon( weapon ) )
	{
		self thread fire_current_weapon();
		
		ret = self waittill_any_timeout( 5, "grenade_fire" );
		self notify( "stop_firing_weapon" );
		
		self thread changeToWeapon( self.lastnonkillstreakweapon );
		
		if ( ret == "grenade_fire" && randomint( 100 ) < 80 && !self hasscriptgoal() && !self.bot_lock_goal )
		{
			self waittill_any_timeout( 15, "bot_crate_landed", "new_goal" );
		}
	}
	
	self botStopMove( false );
}

/*
	Bot will think to use turret
*/
bot_turret_location( weapon, killstreak )
{
	if ( self GetBotDiffNum() > 0 )
	{
		if ( self getlookaheaddist() < 256 )
		{
			return;
		}
		
		dir = self getlookaheaddir();
		
		if ( !isdefined( dir ) )
		{
			return;
		}
		
		dir = vectortoangles( dir );
		
		if ( abs( dir[ 1 ] - self.angles[ 1 ] ) > 5 )
		{
			return;
		}
		
		yaw = ( 0, self.angles[ 1 ], 0 );
		dir = anglestoforward( yaw );
		dir = vectornormalize( dir );
		
		goal = self.origin + vector_scale( dir, 32 );
		
		if ( weapon == "autoturret_mp" )
		{
			eye = self.origin + ( 0, 0, 60 );
			goal = eye + vector_scale( dir, 1024 );
			
			if ( !sighttracepassed( self.origin, goal, false, undefined ) )
			{
				return;
			}
		}
		
		if ( weapon == "auto_tow_mp" )
		{
			end = goal + ( 0, 0, 2048 );
			
			if ( !sighttracepassed( goal, end, false, undefined ) )
			{
				return;
			}
		}
	}
	
	self BotNotifyBotEvent( "killstreak", "call", killstreak );
	
	self botStopMove( true );
	
	if ( self changeToWeapon( weapon ) )
	{
		self thread fire_current_weapon();
		
		wait 1.5;
		self notify( "stop_firing_weapon" );
		
		self thread changeToWeapon( self.lastnonkillstreakweapon );
	}
	
	self botStopMove( false );
}

/*
	Bot will think to heli
*/
bot_control_heli( weapon, killstreak )
{
	self BotNotifyBotEvent( "killstreak", "call", killstreak );
	
	self BotRandomStance();
	
	if ( !self changeToWeapon( weapon ) )
	{
		return;
	}
	
	self endon( "heli_timeup" );
	
	wait 2.5;
	
	if ( !isdefined( self.heli ) )
	{
		return;
	}
	
	self.heli endon( "death" );
	self.heli endon( "heli_timeup" );
	
	while ( isdefined( self.heli ) )
	{
		wait 0.25; // TODO do it
	}
}

/*
	Bots think to use killstreaks
*/
bot_killstreak_think_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	curWeap = self getcurrentweapon();
	
	if ( ( isdefined( self.carryingturret ) && self.carryingturret ) || issubstr( curWeap, "drop_" ) )
	{
		self pressattackbutton();
	}
	
	if ( isdefined( self getthreat() ) )
	{
		return;
	}
	
	if ( self isremotecontrolling() )
	{
		return;
	}
	
	if ( self usebuttonpressed() || self BotIsFrozen() )
	{
		return;
	}
	
	if ( self isDefusing() || self isPlanting() || self inLastStand() )
	{
		return;
	}
	
	if ( maps\mp\gametypes\_hardpoints::iskillstreakweapon( curWeap ) && curWeap != "m220_tow_mp" && curWeap != "m202_flash_mp" && curWeap != "minigun_mp" )
	{
		self thread changeToWeapon( self.lastnonkillstreakweapon );
		return;
	}
	
	weapon = self maps\mp\gametypes\_hardpoints::gettopkillstreak();
	
	if ( !isdefined( weapon ) || weapon == "none" )
	{
		return;
	}
	
	killstreak = maps\mp\gametypes\_hardpoints::getkillstreakmenuname( weapon );
	
	if ( !isdefined( killstreak ) )
	{
		return;
	}
	
	id = self maps\mp\gametypes\_hardpoints::gettopkillstreakuniqueid();
	
	if ( !self maps\mp\_killstreakrules::iskillstreakallowed( weapon, myTeam ) )
	{
		wait( 5 );
		return;
	}
	
	diff = self GetBotDiffNum();
	
	switch ( killstreak )
	{
		case "killstreak_helicopter_comlink":
		case "killstreak_napalm":
		case "killstreak_airstrike":
		case "killstreak_mortar":
			num = 1;
			
			if ( killstreak == "killstreak_mortar" )
			{
				num = 3;
			}
			
			self BotNotifyBotEvent( "killstreak", "call", killstreak );
			
			if ( !self changeToWeapon( weapon ) )
			{
				break;
			}
			
			self BotFreezeControls( true );
			
			wait 1;
			
			for ( i = 0; i < num; i++ )
			{
				origin = self getKillstreakTargetLocation();
				
				if ( !isdefined( origin ) )
				{
					break;
				}
				
				yaw = randomintrange( 0, 360 );
				
				wait 0.25;
				self notify( "confirm_location", origin, yaw );
			}
			
			self BotFreezeControls( false );
			
			break;
			
		case "killstreak_helicopter_gunner":
		case "killstreak_helicopter_player_firstperson":
			self bot_control_heli( weapon, killstreak );
			wait 1;
			break;
			
		case "killstreak_auto_turret":
		case "killstreak_tow_turret":
			self bot_turret_location( weapon, killstreak );
			wait 1;
			break;
			
		case "killstreak_auto_turret_drop":
		case "killstreak_tow_turret_drop":
		case "killstreak_m220_tow_drop":
		case "killstreak_supply_drop":
			if ( killstreak == "killstreak_supply_drop" )
			{
				weapon = "supplydrop_mp";
			}
			
			
			self bot_use_supply_drop( weapon, killstreak );
			wait 1;
			break;
			
		case "killstreak_rcbomb":
			self bot_rccar_think( weapon, killstreak );
			wait 1;
			break;
			
		case "killstreak_spyplane":
			if ( diff > 0 )
			{
				if ( level.teambased )
				{
					if ( level.activecounteruavs[ otherTeam ] )
					{
						return;
					}
					
					if ( level.activesatellites[ myTeam ] )
					{
						return;
					}
					
					if ( level.activeuavs[ myTeam ] )
					{
						return;
					}
				}
				else
				{
					shouldContinue = false;
					
					players = get_players();
					
					for ( i = 0; i < players.size; i++ )
					{
						player = players[ i ];
						
						if ( player == self )
						{
							continue;
						}
						
						if ( !isdefined( player.team ) )
						{
							continue;
						}
						
						if ( isdefined( level.activecounteruavs[ player.entnum ] ) && level.activecounteruavs[ player.entnum ] )
						{
							continue;
						}
						
						shouldContinue = true;
						break;
					}
					
					if ( shouldContinue )
					{
						return;
					}
					
					if ( level.activesatellites[ self.entnum ] )
					{
						return;
					}
					
					if ( level.activeuavs[ self.entnum ] )
					{
						return;
					}
				}
			}
			
			self BotNotifyBotEvent( "killstreak", "call", killstreak );
			
			if ( !self changeToWeapon( weapon ) )
			{
				break;
			}
			
			wait 1;
			break;
			
		case "killstreak_counteruav":
			if ( diff > 0 )
			{
				if ( level.teambased )
				{
					if ( level.activecounteruavs[ myTeam ] )
					{
						return;
					}
				}
				else
				{
					if ( level.activecounteruavs[ self.entnum ] )
					{
						return;
					}
				}
			}
			
			self BotNotifyBotEvent( "killstreak", "call", killstreak );
			
			if ( !self changeToWeapon( weapon ) )
			{
				break;
			}
			
			wait 1;
			break;
			
		case "killstreak_spyplane_direction":
			if ( diff > 0 )
			{
				if ( level.teambased )
				{
					if ( level.activecounteruavs[ otherTeam ] )
					{
						return;
					}
					
					if ( level.activesatellites[ myTeam ] )
					{
						return;
					}
				}
				else
				{
					shouldContinue = false;
					
					players = get_players();
					
					for ( i = 0; i < players.size; i++ )
					{
						player = players[ i ];
						
						if ( player == self )
						{
							continue;
						}
						
						if ( !isdefined( player.team ) )
						{
							continue;
						}
						
						if ( isdefined( level.activecounteruavs[ player.entnum ] ) && level.activecounteruavs[ player.entnum ] )
						{
							continue;
						}
						
						shouldContinue = true;
						break;
					}
					
					if ( shouldContinue )
					{
						return;
					}
					
					if ( level.activesatellites[ self.entnum ] )
					{
						return;
					}
				}
			}
			
		case "killstreak_dogs":
		default:
			self BotNotifyBotEvent( "killstreak", "call", killstreak );
			
			if ( !self changeToWeapon( weapon ) )
			{
				break;
			}
			
			wait 1;
			break;
	}
	
	if ( weapon == "m220_tow_mp" || weapon == "m202_flash_mp" || weapon == "minigun_mp" ) // don't put away ks weapons
	{
		return;
	}
	
	self thread changeToWeapon( self.lastnonkillstreakweapon );
}

/*
	Bots think to use killstreaks
*/
bot_killstreak_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	wait( 1 );
	
	for ( ;; )
	{
		wait( randomintrange( 1, 3 ) );
		
		self bot_killstreak_think_loop();
	}
}

/*
	Bot will attack the turret
*/
bot_turret_attack( enemy )
{
	enemy endon( "turret_carried" );
	enemy endon( "turret_deactivated" );
	enemy endon( "death" );
	
	wait_time = randomintrange( 7, 10 );
	
	for ( i = 0; i < wait_time; i++ )
	{
		wait( 1 );
		
		if ( !isdefined( enemy ) )
		{
			return;
		}
		
		if ( !isalive( enemy ) )
		{
			return;
		}
		
		if ( !bullettracepassed( self geteye(), enemy.origin + ( 0, 0, 15 ), false, enemy ) )
		{
			return;
		}
	}
}

/*
	watches for the turret to die
*/
turret_death_monitor( turret )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon ( "new_goal" );
	
	turret waittill_any( "turret_carried", "turret_deactivated", "death" );
	
	self notify( "bad_path" );
}

/*
	Bot goes hack the turret
*/
bot_go_hack_turret( turret )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "new_goal" );
	self endon( "goal" );
	self endon( "bad_path" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( turret ) )
		{
			break;
		}
		
		if ( !isdefined( turret.hackertrigger ) )
		{
			break;
		}
		
		if ( self istouching( turret.hackertrigger ) )
		{
			break;
		}
	}
	
	if ( !isdefined( turret ) || !isdefined( turret.hackertrigger ) )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bot thinks to target turret
*/
bot_turret_think_loop()
{
	myTeam = self.pers[ "team" ];
	turrets = getentarray( "auto_turret", "classname" );
	
	if ( turrets.size == 0 )
	{
		wait( randomintrange( 3, 5 ) );
		return;
	}
	
	if ( isdefined( self getthreat() ) || self isremotecontrolling() || self usebuttonpressed() || self BotIsFrozen() )
	{
		return;
	}
	
	turret = undefined;
	myEye = self geteye();
	
	for ( i = turrets.size - 1; i >= 0; i-- )
	{
		tempTurret = turrets[ i ];
		
		if ( !isdefined( tempTurret ) || !isdefined( tempTurret.damagetaken ) )
		{
			continue;
		}
		
		if ( tempTurret.damagetaken >= tempTurret.health )
		{
			continue;
		}
		
		if ( tempTurret.carried )
		{
			continue;
		}
		
		if ( level.teambased && tempTurret.team == myTeam )
		{
			continue;
		}
		
		if ( isdefined( tempTurret.owner ) && tempTurret.owner == self )
		{
			continue;
		}
		
		if ( !bullettracepassed( myEye, tempTurret.origin + ( 0, 0, 15 ), false, tempTurret ) )
		{
			continue;
		}
		
		turret = tempTurret;
	}
	
	turrets = undefined;
	
	if ( !isdefined( turret ) )
	{
		return;
	}
	
	forward = anglestoforward( turret.angles );
	forward = vectornormalize( forward );
	
	delta = self.origin - turret.origin;
	delta = vectornormalize( delta );
	
	dot = vectordot( forward, delta );
	
	facing = true;
	
	if ( dot < 0.342 ) // cos 70 degrees
	{
		facing = false;
	}
	
	if ( turret maps\mp\gametypes\_weaponobjects::isstunned() )
	{
		facing = false;
	}
	
	if ( self hasperk( "specialty_nottargetedbyai" ) )
	{
		facing = false;
	}
	
	if ( turret.turrettype == "tow" )
	{
		facing = false;
	}
	
	if ( facing && !bullettracepassed( myEye, turret.origin + ( 0, 0, 15 ), false, turret ) )
	{
		return;
	}
	
	if ( !isdefined( turret.bots ) )
	{
		turret.bots = 0;
	}
	
	if ( turret.bots >= 2 )
	{
		return;
	}
	
	if ( !facing && !self hasscriptgoal() && !self.bot_lock_goal )
	{
		if ( self hasperk( "specialty_disarmexplosive" ) )
		{
			self BotNotifyBotEvent( "turret_hack", "go", turret );
			
			self SetBotGoal( turret.origin, 32 );
			self thread bot_inc_bots( turret, true );
			self thread turret_death_monitor( turret );
			self thread bot_go_hack_turret( turret );
			
			path = self waittill_any_return( "goal", "bad_path", "new_goal" );
			
			if ( path != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			if ( path != "goal" || !isdefined( turret ) || !isdefined( turret.hackertrigger ) || !self istouching( turret.hackertrigger ) )
			{
				return;
			}
			
			self BotNotifyBotEvent( "turret_hack", "start", turret );
			
			// we will be frozen already
			hackTime = getdvarfloat( #"perk_disarmExplosiveTime" );
			self thread BotPressUse( hackTime + 0.5 );
			wait( hackTime + 0.5 );
			
			self BotNotifyBotEvent( "turret_hack", "stop", turret );
			return;
		}
		else
		{
			self BotNotifyBotEvent( "turret_attack", "go", turret );
			
			self SetBotGoal( turret.origin, 32 );
			self thread bot_inc_bots( turret, true );
			self thread turret_death_monitor( turret );
			self thread bots_watch_touch_obj( turret );
			
			if ( self waittill_any_return( "bad_path", "goal", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
		}
	}
	
	if ( !isdefined( turret ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "turret_attack", "start", turret );
	
	self setscriptenemy( turret );
	self bot_turret_attack( turret );
	self clearscriptenemy();
	
	self BotNotifyBotEvent( "turret_attack", "stop", turret );
}

/*
	Bot thinks to target turret
*/
bot_turret_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	for ( ;; )
	{
		wait( 1 );
		
		self bot_turret_think_loop();
	}
}

/*
	Bot will attack the equipment
*/
bot_equipment_attack( equ )
{
	equ endon( "death" );
	equ endon( "hacked" );
	
	wait_time = randomintrange( 7, 10 );
	
	for ( i = 0; i < wait_time; i++ )
	{
		wait( 1 );
		
		if ( !isdefined( equ ) )
		{
			return;
		}
	}
}

/*
	Bots target equipment
*/
bot_equipment_kill_think_loop()
{
	myTeam = self.pers[ "team" ];
	
	grenades = getentarray( "grenade", "classname" );
	hasHacker = self hasperk( "specialty_showenemyequipment" );
	myEye = self geteye();
	myAngles = self getplayerangles();
	target = undefined;
	
	for ( i = 0; i < grenades.size; i++ )
	{
		item = grenades[ i ];
		
		if ( !isdefined( item ) )
		{
			continue;
		}
		
		if ( !isdefined( item.name ) )
		{
			continue;
		}
		
		if ( !isdefined( item.owner ) )
		{
			continue;
		}
		
		if ( level.teambased && item.owner.team == myTeam )
		{
			continue;
		}
		
		if ( item.owner == self )
		{
			continue;
		}
		
		if ( !isweaponequipment( item.name ) )
		{
			continue;
		}
		
		if ( !isdefined( item.bots ) )
		{
			item.bots = 0;
		}
		
		if ( item.bots >= 2 )
		{
			continue;
		}
		
		if ( !hasHacker && !bullettracepassed( myEye, item.origin, false, item ) )
		{
			continue;
		}
		
		if ( getConeDot( item.origin, self.origin, myAngles ) < 0.6 )
		{
			continue;
		}
		
		if ( distancesquared( item.origin, self.origin ) < 512 * 512 )
		{
			target = item;
			break;
		}
	}
	
	grenades = undefined;
	
	if ( !isdefined( target ) )
	{
		players = get_players();
		
		for ( i = 0; i < players.size; i++ )
		{
			player = players[ i ];
			
			if ( player == self )
			{
				continue;
			}
			
			if ( !isdefined( player.team ) )
			{
				continue;
			}
			
			if ( level.teambased && player.team == myTeam )
			{
				continue;
			}
			
			if ( !isdefined( player.tacticalinsertion ) )
			{
				continue;
			}
			
			if ( !isdefined( player.tacticalinsertion.bots ) )
			{
				player.tacticalinsertion.bots = 0;
			}
			
			if ( player.tacticalinsertion.bots >= 2 )
			{
				continue;
			}
			
			if ( !hasHacker && !bullettracepassed( myEye, player.tacticalinsertion.origin, false, player.tacticalinsertion ) )
			{
				continue;
			}
			
			if ( getConeDot( player.tacticalinsertion.origin, self.origin, myAngles ) < 0.6 )
			{
				continue;
			}
			
			if ( distancesquared( player.tacticalinsertion.origin, self.origin ) < 512 * 512 )
			{
				target = player.tacticalinsertion;
				break;
			}
		}
		
		players = undefined;
	}
	
	if ( isdefined( target ) )
	{
		facing = false;
		
		if ( isdefined( target.name ) && target.name == "claymore_mp" && !target maps\mp\gametypes\_weaponobjects::isstunned() )
		{
			if ( vectordot( vectornormalize( anglestoforward( target.angles ) ), vectornormalize( self.origin - target.origin ) ) >= 0.342 ) // cos 70 degrees
			{
				facing = true;
			}
		}
		
		if ( ( ( self hasperk( "specialty_disarmexplosive" ) && !facing ) || isdefined( target.enemytrigger ) ) && !self hasscriptgoal() && !self.bot_lock_goal )
		{
			self BotNotifyBotEvent( "hack_equ", "go", target );
			
			self SetBotGoal( target.origin, 32 );
			self thread bot_inc_bots( target, true );
			self thread bots_watch_touch_obj( target );
			
			path = self waittill_any_return( "bad_path", "goal", "new_goal" );
			
			if ( path != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			if ( path != "goal" || !isdefined( target ) || ( isdefined( target.hackertrigger ) && !self istouching( target.hackertrigger ) ) || ( isdefined( target.enemytrigger ) && !self istouching( target.enemytrigger ) ) )
			{
				return;
			}
			
			self BotNotifyBotEvent( "hack_equ", "start", target );
			
			// you get frozen already
			hackTime = getdvarfloat( #"perk_disarmExplosiveTime" );
			self thread BotPressUse( hackTime + 0.5 );
			wait( hackTime + 0.5 );
			
			self BotNotifyBotEvent( "hack_equ", "stop", target );
			return;
		}
		
		self BotNotifyBotEvent( "attack_equ", "start", target );
		
		self setscriptenemy( target );
		self bot_equipment_attack( target );
		self clearscriptenemy();
		
		self BotNotifyBotEvent( "attack_equ", "stop", target );
	}
}

/*
	Bots target equipment
*/
bot_equipment_kill_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	for ( ;; )
	{
		wait randomintrange( 1, 3 );
		
		if ( isdefined( self getthreat() ) || self isremotecontrolling() || self usebuttonpressed() || self BotIsFrozen() )
		{
			continue;
		}
		
		self bot_equipment_kill_think_loop();
	}
}

/*
	Bots watch when they get stuck on a carepackage and cap it
*/
bot_watch_stuck_on_crate_loop()
{
	radius = getdvarfloat( #"player_useRadius" );
	crates = getentarray( "care_package", "script_noteworthy" );
	
	for ( i = 0; i < crates.size; i++ )
	{
		crate = crates[ i ];
		
		if ( !isdefined( crate ) || !isdefined( crate.origin ) )
		{
			continue;
		}
		
		if ( distancesquared( self.origin, crate.origin ) < radius * radius )
		{
			self BotNotifyBotEvent( "crate_cap", "start", crate );
			
			self BotRandomStance();
			
			// holding use freeze our controls already
			if ( isdefined( crate.owner ) && crate.owner == self )
			{
				self thread BotPressUse( level.crateownerusetime / 1000 + 0.5 );
				wait level.crateownerusetime / 1000 + 0.5;
			}
			else
			{
				self thread BotPressUse( level.cratenonownerusetime / 1000 + 0.5 );
				wait level.cratenonownerusetime / 1000 + 0.5;
			}
			
			self BotNotifyBotEvent( "crate_cap", "stop", crate );
			
			break;
		}
	}
}

/*
	Bots watch when they get stuck on a carepackage and cap it
*/
bot_watch_stuck_on_crate()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		wait( 3 );
		
		if ( isdefined( self getthreat() ) )
		{
			continue;
		}
		
		if ( self usebuttonpressed() || self BotIsFrozen() )
		{
			continue;
		}
		
		self bot_watch_stuck_on_crate_loop();
	}
}

/*
	Bots capture the cp
*/
bot_crate_think_loop( data )
{
	ret = "bot_crate_landed";
	
	if ( data.first )
	{
		data.first = false;
	}
	else
	{
		ret = self waittill_any_timeout( randomintrange( 3, 5 ), "bot_crate_landed" );
	}
	
	myTeam = self.pers[ "team" ];
	
	if ( randomint( 100 ) < 20 && ret != "bot_crate_landed" )
	{
		return;
	}
	
	if ( self hasscriptgoal() || self.bot_lock_goal )
	{
		return;
	}
	
	if ( self isDefusing() || self isPlanting() )
	{
		return;
	}
	
	if ( self inLastStand() )
	{
		return;
	}
	
	if ( self isremotecontrolling() )
	{
		return;
	}
	
	if ( self usebuttonpressed() || self BotIsFrozen() )
	{
		return;
	}
	
	crates = getentarray( "care_package", "script_noteworthy" );
	
	if ( crates.size == 0 )
	{
		return;
	}
	
	wantsClosest = randomint( 2 );
	
	crate = undefined;
	
	for ( i = crates.size - 1; i >= 0; i-- )
	{
		tempCrate = crates[ i ];
		
		if ( !isdefined( tempCrate ) || !isdefined( tempCrate.friendlyobjid ) )
		{
			continue;
		}
		
		if ( myTeam == tempCrate.team )
		{
			if ( randomint( 100 ) > 30 && isdefined( tempCrate.owner ) && tempCrate.owner != self )
			{
				continue;
			}
		}
		else if ( isdefined( tempCrate.hacker ) )
		{
			continue;
		}
		
		if ( !isdefined( tempCrate.bots ) )
		{
			tempCrate.bots = 0;
		}
		
		if ( tempCrate.bots >= 3 )
		{
			continue;
		}
		
		if ( isdefined( crate ) )
		{
			if ( wantsClosest )
			{
				if ( distancesquared( crate.origin, self.origin ) < distancesquared( tempCrate.origin, self.origin ) )
				{
					continue;
				}
			}
			else
			{
				if ( crate.cratetype.weight < tempCrate.cratetype.weight )
				{
					continue;
				}
			}
		}
		
		crate = tempCrate;
	}
	
	crates = undefined;
	
	if ( !isdefined( crate ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "crate_cap", "go", crate );
	
	self BotRandomStance();
	
	self.bot_lock_goal = true;
	
	radius = getdvarfloat( "player_useRadius" );
	self SetBotGoal( crate.origin + ( 0, 0, 12 ), radius );
	self thread bot_inc_bots( crate, true );
	self thread bots_watch_touch_obj( crate );
	
	path = self waittill_any_return( "bad_path", "goal", "new_goal" );
	
	self.bot_lock_goal = false;
	
	if ( path != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( path != "goal" || !isdefined( crate ) || distancesquared( self.origin, crate.origin ) > radius * radius )
	{
		if ( isdefined( crate ) && path == "bad_path" )
		{
			self BotNotifyBotEvent( "crate_cap", "unreachable", crate );
		}
		
		return;
	}
	
	self BotNotifyBotEvent( "crate_cap", "start", crate );
	
	if ( isdefined( crate.cratetype.hint_gambler ) && self hasperk( "specialty_gambler" ) && randomint( 3 ) )
	{
		crate notify( "trigger_use_doubletap", self );
		wait 1;
	}
	
	// holding use freeze our controls already
	if ( isdefined( crate ) && isdefined( crate.owner ) && crate.owner == self )
	{
		self thread BotPressUse( level.crateownerusetime / 1000 + 0.5 );
		wait( level.crateownerusetime / 1000 + 0.5 );
	}
	else
	{
		self thread BotPressUse( level.cratenonownerusetime / 1000 + 1 );
		wait( level.cratenonownerusetime / 1000 + 1.5 );
	}
	
	self BotNotifyBotEvent( "crate_cap", "stop", crate );
}

/*
	Bots capture the cp
*/
bot_crate_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	data = spawnstruct();
	data.first = true;
	
	for ( ;; )
	{
		self bot_crate_think_loop( data );
	}
}

/*
	Returns an weapon thats a rocket with ammo
*/
getRocketAmmo()
{
	answer = self getLockonAmmo();
	
	if ( isdefined( answer ) )
	{
		return answer;
	}
	
	if ( self getammocount( "minigun_mp" ) )
	{
		return "minigun_mp";
	}
	
	if ( self getammocount( "rpg_mp" ) )
	{
		return "rpg_mp";
	}
	
	return undefined;
}

/*
	Returns a weapon thats lockon with ammo
*/
getLockonAmmo()
{
	if ( self getammocount( "m72_law_mp" ) )
	{
		return "m72_law_mp";
	}
	
	if ( self getammocount( "strela_mp" ) )
	{
		return "strela_mp";
	}
	
	if ( self getammocount( "m202_flash_mp" ) )
	{
		return "m202_flash_mp";
	}
	
	return undefined;
}

/*
	Gets the object thats the closest in the array
*/
bot_array_nearest_curorigin( array )
{
	result = undefined;
	
	for ( i = 0; i < array.size; i++ )
	{
		if ( !isdefined( result ) || distancesquared( self.origin, array[ i ].curorigin ) < distancesquared( self.origin, result.curorigin ) )
		{
			result = array[ i ];
		}
	}
	
	return result;
}

/*
	Bot attacks the vehicle
*/
bot_vehicle_attack( enemy )
{
	wait_time = randomintrange( 7, 10 );
	
	for ( i = 0; i < wait_time; i++ )
	{
		wait( 1 );
		
		if ( !isdefined( enemy ) )
		{
			return;
		}
		
		if ( !isalive( enemy ) )
		{
			return;
		}
		
		if ( !isdefined( enemy.targetname ) || enemy.targetname != "rcbomb" )
		{
			if ( !isdefined( self getRocketAmmo() ) )
			{
				return;
			}
		}
		
		if ( !bullettracepassed( self.origin, enemy.origin, false, enemy ) )
		{
			return;
		}
	}
}

/*
	Does the plane combat (no hax!)
*/
do_bot_plane_combat( plane, weap )
{
	plane endon( "death" );
	plane endon( "delete" );
	plane endon( "leaving" );
	self endon( "weapon_change" );
	self endon( "missile_fire" );
	
	time = 7;
	self BotBuiltinAimOverride( true );
	
	while ( time > 0 && isdefined( plane ) && isalive( plane ) && self getcurrentweapon() == weap && !self inLastStand() && !isdefined( self getthreat() ) )
	{
		myeye = self geteye();
		
		if ( bullettracepassed( myeye, plane.origin, false, plane ) )
		{
			self thread bot_lookat( plane.origin, 0.3 );
			self BotBuiltinButtonOverride( "+ads" );
			
			if ( isdefined( self.stingerlockfinalized ) && self.stingerlockfinalized )
			{
				self pressattackbutton();
			}
		}
		else
		{
			self BotBuiltinButtonOverride( "-ads" );
		}
		
		time -= 0.05;
		wait 0.05;
	}
}

/*
	Bot attacks the plane
*/
bot_plane_attack( plane )
{
	weap = self getLockonAmmo();
	
	if ( !isdefined( weap ) )
	{
		return;
	}
	
	self botStopMove( true );
	self.bot_attacking_plane = true;
	
	if ( !self.bot_is_doing_some_other_override )
	{
		self.bot_is_doing_some_other_override = true;
		
		if ( self changeToWeapon( weap ) )
		{
			self do_bot_plane_combat( plane, weap );
			
			self notify( "bots_aim_overlap" );
			self BotBuiltinAimOverride( false );
			self BotBuiltinButtonOverride( "~ads" );
		}
		
		self.bot_is_doing_some_other_override = false;
	}
	
	self botStopMove( false );
	self.bot_attacking_plane = false;
	self notify( "bot_force_check_switch" );
}

/*
	Bots think to kill vehicles
*/
bot_target_vehicle_loop()
{
	myTeam = self.pers[ "team" ];
	
	airborne_enemies = getentarray( "script_vehicle", "classname" );
	target = undefined;
	myEye = self geteye();
	rocketAmmo = self getRocketAmmo();
	
	for ( i = 0; i < airborne_enemies.size; i++ )
	{
		enemy = airborne_enemies[ i ];
		
		if ( !isdefined( enemy ) )
		{
			continue;
		}
		
		if ( !isalive( enemy ) )
		{
			continue;
		}
		
		if ( level.teambased )
		{
			if ( enemy.team == myTeam )
			{
				continue;
			}
		}
		
		if ( enemy.owner == self )
		{
			continue;
		}
		
		if ( !isdefined( enemy.targetname ) || enemy.targetname != "rcbomb" )
		{
			if ( !isdefined( rocketAmmo ) )
			{
				continue;
			}
		}
		
		if ( !bullettracepassed( myEye, enemy.origin, false, enemy ) )
		{
			continue;
		}
		
		target = enemy;
		break;
	}
	
	airborne_enemies = undefined;
	
	if ( !isdefined( target ) )
	{
		if ( isdefined( self getLockonAmmo() ) )
		{
			for ( i = 0; i < level.bot_planes.size; i++ )
			{
				enemy = level.bot_planes[ i ];
				
				if ( !isdefined( enemy ) )
				{
					continue;
				}
				
				if ( !isalive( enemy ) )
				{
					continue;
				}
				
				if ( level.teambased )
				{
					if ( enemy.team == myTeam )
					{
						continue;
					}
				}
				
				if ( enemy.owner == self )
				{
					continue;
				}
				
				if ( !bullettracepassed( myEye, enemy.origin, false, enemy ) )
				{
					continue;
				}
				
				target = enemy;
				break;
			}
		}
	}
	
	if ( !isdefined( target ) )
	{
		wait( randomintrange( 3, 5 ) );
		return;
	}
	
	self BotNotifyBotEvent( "attack_vehicle", "start", target );
	
	if ( isdefined( target.bot_plane ) )
	{
		self bot_plane_attack( target );
	}
	else
	{
		self setscriptenemy( target );
		self bot_vehicle_attack( target );
		self clearscriptenemy();
	}
	
	self BotNotifyBotEvent( "attack_vehicle", "stop", target );
}

/*
	Bots think to kill vehicles
*/
bot_target_vehicle()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	for ( ;; )
	{
		wait( 1 );
		
		if ( isdefined( self getthreat() ) || self isremotecontrolling() || self usebuttonpressed() || self BotIsFrozen() )
		{
			continue;
		}
		
		self bot_target_vehicle_loop();
	}
}

/*
	Bot uses their equipment
*/
bot_use_equipment_think_loop()
{
	weapon = self.pers[ "bot" ][ "class_equipment" ];
	diff = self GetBotDiffNum();
	
	// w2p: smarter placement
	if ( weapon == "tactical_insertion_mp" )
	{
		self w2p_bot_tac_insert( weapon );
		return;
	}
	
	if ( self w2p_bot_equipment_objective( weapon ) )
	{
		return;
	}
	
	if ( diff > 0 )
	{
		if ( weapon == "camera_spike_mp" )
		{
			if ( self getlookaheaddist() < 384 )
			{
				return;
			}
			
			view_angles = self getplayerangles();
			
			if ( view_angles[ 0 ] < -5 )
			{
				return;
			}
		}
		else
		{
			if ( self getlookaheaddist() > 64 )
			{
				return;
			}
		}
	}
	
	dir = self getlookaheaddir();
	
	if ( !isdefined( dir ) )
	{
		return;
	}
	
	dir = vectortoangles( dir );
	
	if ( abs( dir[ 1 ] - self.angles[ 1 ] ) > 5 )
	{
		return;
	}
	
	dir = vectornormalize( anglestoforward( self.angles ) );
	dir = vector_scale( dir, 32 );
	goal = self.origin + dir;
	
	if ( randomint( 100 ) > 35 )
	{
		return;
	}
	
	grenades = getentarray( "grenade", "classname" );
	anyEquNear = false;
	
	for ( i = 0; i < grenades.size; i++ )
	{
		item = grenades[ i ];
		
		if ( !isdefined( item.name ) )
		{
			continue;
		}
		
		if ( !isweaponequipment( item.name ) )
		{
			continue;
		}
		
		if ( distancesquared( item.origin, goal ) < 128 * 128 )
		{
			anyEquNear = true;
		}
	}
	
	grenades = undefined;
	
	if ( anyEquNear && diff > 0 )
	{
		return;
	}
	
	lookPos = undefined;
	
	if ( weapon == "claymore_mp" )
	{
		// w2p: face back the way we came so it guards our back
		back = vectornormalize( anglestoforward( ( 0, self.angles[ 1 ], 0 ) ) );
		lookPos = self.origin - vector_scale( back, 96 ) + ( 0, 0, 20 );
	}
	
	self w2p_bot_place_equipment( weapon, lookPos );
}

/*
	Bot uses their equipment
*/
bot_use_equipment_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	if ( self.pers[ "bot" ][ "class_equipment" ] == "" || self.pers[ "bot" ][ "class_equipment" ] == "weapon_null_mp" )
	{
		return;
	}
	
	// decoys?
	for ( ;; )
	{
		wait( randomintrange( 1, 3 ) );
		
		if ( !self hasweapon( self.pers[ "bot" ][ "class_equipment" ] ) )
		{
			return;
		}
		
		if ( self BotIsFrozen() )
		{
			continue;
		}
		
		if ( !self getammocount( self.pers[ "bot" ][ "class_equipment" ] ) )
		{
			continue;
		}
		
		if ( self isremotecontrolling() )
		{
			continue;
		}
		
		if ( isdefined( self getthreat() ) )
		{
			continue;
		}
		
		if ( self._is_sprinting )
		{
			continue;
		}
		
		self bot_use_equipment_think_loop();
	}
}

/*
	Bots go to the revive
*/
bot_go_revive( revive )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( !isdefined( revive ) )
		{
			break;
		}
		
		if ( !isdefined( revive.revivetrigger ) )
		{
			break;
		}
		
		if ( self istouching( revive.revivetrigger ) )
		{
			break;
		}
	}
	
	if ( !isdefined( revive ) || !isdefined( revive.revivetrigger ) )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bots go revive
*/
bot_revive_think_loop()
{
	reviveplayer = undefined;
	
	for ( i = 0; i < level.players.size; i++ )
	{
		player = level.players[ i ];
		
		if ( !isdefined( player.pers[ "team" ] ) )
		{
			continue;
		}
		
		if ( player == self )
		{
			continue;
		}
		
		if ( self.pers[ "team" ] != player.pers[ "team" ] )
		{
			continue;
		}
		
		if ( !isdefined( player.revivetrigger ) )
		{
			continue;
		}
		
		if ( isdefined( player.currentlybeingrevived ) && player.currentlybeingrevived )
		{
			continue;
		}
		
		if ( !isdefined( player.revivetrigger.bots ) )
		{
			player.revivetrigger.bots = 0;
		}
		
		if ( player.revivetrigger.bots > 2 )
		{
			continue;
		}
		
		reviveplayer = player;
	}
	
	if ( !isdefined( reviveplayer ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "revive", "go", reviveplayer );
	
	self.bot_lock_goal = true;
	
	self SetBotGoal( reviveplayer.origin, 1 );
	self thread bot_inc_bots( reviveplayer.revivetrigger, true );
	self thread bot_go_revive( reviveplayer );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" || !isdefined( reviveplayer ) || ( isdefined( reviveplayer.currentlybeingrevived ) && reviveplayer.currentlybeingrevived ) || !self istouching( reviveplayer.revivetrigger ) || self inLastStand() )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "revive", "start", reviveplayer );
	
	self SetBotGoal( self.origin, 64 );
	self bot_wait_stop_move();
	
	reviveTime = getdvarint( #"revive_time_taken" );
	self thread BotPressUse( reviveTime + 1 );
	wait( reviveTime + 1.5 );
	
	self ClearBotGoal();
	self.bot_lock_goal = false;
	
	self BotNotifyBotEvent( "revive", "stop", reviveplayer );
}

/*
	Bots go revive
*/
bot_revive_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( !level.teambased )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self hasscriptgoal() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( self isDefusing() || self isPlanting() )
		{
			continue;
		}
		
		if ( self inLastStand() )
		{
			continue;
		}
		
		if ( self isremotecontrolling() )
		{
			continue;
		}
		
		if ( self usebuttonpressed() || self BotIsFrozen() )
		{
			continue;
		}
		
		self bot_revive_think_loop();
	}
}

/*
	Bot attacks dog
*/
bot_dog_attack( dog )
{
	dog endon( "death" );
	
	wait_time = randomintrange( 7, 10 );
	
	for ( i = 0; i < wait_time; i++ )
	{
		wait( 1 );
		
		if ( !isdefined( dog ) )
		{
			return;
		}
		
		if ( !isalive( dog ) )
		{
			return;
		}
		
		if ( !bullettracepassed( self.origin, dog.origin, false, dog ) )
		{
			return;
		}
	}
}

/*
	Bot thinks to attack dogs
*/
bot_dogs_think_loop()
{
	myTeam = self.pers[ "team" ];
	
	for ( i = 0; i < level.dogs.size; i++ )
	{
		dog = level.dogs[ i ];
		
		if ( !isdefined( dog ) )
		{
			continue;
		}
		
		if ( !isalive( dog ) )
		{
			continue;
		}
		
		if ( level.teambased )
		{
			if ( dog.aiteam == myTeam )
			{
				continue;
			}
		}
		
		if ( isdefined( dog.script_owner ) && dog.script_owner == self )
		{
			continue;
		}
		
		if ( distancesquared( self.origin, dog.origin ) < 1024 * 1024 )
		{
			if ( !bullettracepassed( self.origin, dog.origin, false, dog ) )
			{
				continue;
			}
			
			self BotNotifyBotEvent( "attack_dog", "start", dog );
			
			self setscriptenemy( dog );
			self bot_dog_attack( dog );
			self clearscriptenemy();
			
			self BotNotifyBotEvent( "attack_dog", "stop", dog );
			break;
		}
	}
}

/*
	Bot thinks to attack dogs
*/
bot_dogs_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	if ( level.no_dogs )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( 0.25 );
		
		if ( !isdefined( level.dogs ) || level.dogs.size <= 0 )
		{
			level waittill( "called_in_the_dogs" );
		}
		
		if ( isdefined( self getthreat() ) )
		{
			continue;
		}
		
		self bot_dogs_think_loop();
	}
}

/*
	Clears goal when events death
*/
stop_go_target_on_death( tar )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "new_goal" );
	self endon( "bad_path" );
	self endon( "goal" );
	
	tar waittill_either( "death", "disconnect" );
	
	self ClearBotGoal();
}

/*
	Goes to the target's location if it had one
*/
follow_target_loop()
{
	threat = self getthreat();
	
	if ( !isdefined( threat ) )
	{
		return;
	}
	
	if ( !isplayer( threat ) )
	{
		return;
	}
	
	if ( randomint( 100 ) > 50 )
	{
		return;
	}
	
	self BotNotifyBotEvent( "follow_threat", "start", threat );
	
	self SetBotGoal( threat.origin, 64 );
	self thread stop_go_target_on_death( threat );
	
	if ( self waittill_any_return( "new_goal", "goal", "bad_path" ) != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	self BotNotifyBotEvent( "follow_threat", "stop", threat );
}

/*
	Goes to the target's location if it had one
*/
follow_target()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( self hasscriptgoal() || self.bot_lock_goal )
		{
			continue;
		}
		
		self follow_target_loop();
	}
}

/*
	Bots play mw2
*/
bot_watch_think_mw2_loop()
{
	tube = self getValidTube();
	
	if ( !isdefined( tube ) )
	{
		if ( self getammocount( "m72_law_mp" ) )
		{
			tube = "m72_law_mp";
		}
		else if ( self getammocount( "rpg_mp" ) )
		{
			tube = "rpg_mp";
		}
		else
		{
			return;
		}
	}
	
	if ( self getcurrentweapon() == tube )
	{
		return;
	}
	
	if ( randomint( 100 ) > 8 ) // w2p: was 35
	{
		return;
	}
	
	self thread changeToWeapon( tube );
}

/*
	Bots play mw2
*/
bot_watch_think_mw2()
{
	self endon( "disconnect" );
	self endon( "death" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		wait randomintrange( 1, 4 );
		
		if ( self BotIsFrozen() )
		{
			continue;
		}
		
		if ( self isDefusing() || self isPlanting() )
		{
			continue;
		}
		
		if ( self isremotecontrolling() )
		{
			continue;
		}
		
		if ( self inLastStand() )
		{
			continue;
		}
		
		if ( isdefined( self getthreat() ) )
		{
			continue;
		}
		
		self bot_watch_think_mw2_loop();
	}
}

/*
	Bots will think to switch weapons
*/
bot_weapon_think_loop( data )
{
	ret = self waittill_any_timeout( randomintrange( 2, 4 ), "bot_force_check_switch" );
	
	if ( self BotIsFrozen() )
	{
		return;
	}
	
	if ( self isDefusing() || self isPlanting() )
	{
		return;
	}
	
	if ( self isremotecontrolling() )
	{
		return;
	}
	
	if ( self inLastStand() )
	{
		return;
	}
	
	curWeap = self getcurrentweapon();
	threat = self getthreat();
	
	if ( self.bot_attacking_plane || ( isdefined( threat ) && !isplayer( threat ) && !isai( threat ) && ( !isdefined( threat.targetname ) || threat.targetname != "rcbomb" ) ) )
	{
		rocketAmmo = self getRocketAmmo();
		
		if ( isdefined( rocketAmmo ) )
		{
			if ( curWeap != rocketAmmo )
			{
				self thread changeToWeapon( rocketAmmo );
			}
			
			return;
		}
	}
	
	force = ( ret == "bot_force_check_switch" );
	
	if ( data.first )
	{
		data.first = false;
		
		if ( randomint( 100 ) > 10 )
		{
			return;
		}
	}
	else
	{
		if ( curWeap != "none" && self getammocount( curWeap ) && curWeap != "strela_mp" )
		{
			if ( randomint( 100 ) > 2 )
			{
				return;
			}
			
			if ( isdefined( threat ) )
			{
				return;
			}
		}
		else
		{
			force = true;
		}
	}
	
	weaponslist = self getweaponslistall();
	weap = "";
	
	while ( weaponslist.size )
	{
		weapon = weaponslist[ randomint( weaponslist.size ) ];
		weaponslist = array_remove( weaponslist, weapon );
		
		if ( !self getammocount( weapon ) && !force )
		{
			continue;
		}
		
		if ( !maps\mp\gametypes\_weapons::isprimaryweapon( weapon ) && !maps\mp\gametypes\_weapons::issidearm( weapon ) && !isWeaponAltmode( weapon ) )
		{
			continue;
		}
		
		if ( curWeap == weapon || weapon == "none" || weapon == "" || weapon == "strela_mp" )
		{
			continue;
		}
		
		weap = weapon;
		break;
	}
	
	if ( weap == "" )
	{
		return;
	}
	
	self thread changeToWeapon( weap );
}

/*
	Bots will think to switch weapons
*/
bot_weapon_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	data = spawnstruct();
	data.first = true;
	
	for ( ;; )
	{
		self bot_weapon_think_loop( data );
	}
}

/*
	Bots pay attention to the uav
*/
bot_uav_think_loop( data )
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	diff = self GetBotDiffNum();
	
	hasCam = isdefined( self.cameraspike );
	
	if ( self.bot_scrambled && !hasCam )
	{
		return;
	}
	
	players = get_players();
	
	hasUAV = false;
	hasSR = false;
	
	// check for counter spyplane
	if ( level.teambased )
	{
		if ( level.activecounteruavs[ otherTeam ] && !hasCam )
		{
			return;
		}
		
		hasSR = level.activesatellites[ myTeam ];
		hasUAV = level.activeuavs[ myTeam ];
	}
	else
	{
		shouldContinue = false;
		
		for ( i = 0; i < players.size; i++ )
		{
			player = players[ i ];
			
			if ( player == self )
			{
				continue;
			}
			
			if ( !isdefined( player.team ) )
			{
				continue;
			}
			
			if ( isdefined( level.activecounteruavs[ player.entnum ] ) && level.activecounteruavs[ player.entnum ] )
			{
				continue;
			}
			
			shouldContinue = true;
			break;
		}
		
		if ( shouldContinue && !hasCam )
		{
			return;
		}
		
		hasSR = level.activesatellites[ self.entnum ];
		hasUAV = level.activeuavs[ self.entnum ];
	}
	
	if ( level.hardcoremode && !hasUAV && !hasSR && !hasCam )
	{
		return;
	}
	
	dist = getdvarint( #"scr_help_dist" );
	dist = dist * dist * 8;
	
	// decoys
	if ( !data.wasfooled && level.bot_decoys.size && !hasCam && !self hasscriptgoal() && !self.bot_lock_goal )
	{
		shouldContinue = false;
		
		for ( i = 0; i < level.bot_decoys.size; i++ )
		{
			g = level.bot_decoys[ i ];
			
			if ( isdefined( g.owner ) && g.owner == self )
			{
				continue;
			}
			
			if ( level.teambased && g.team == myTeam )
			{
				continue;
			}
			
			if ( distancesquared( self.origin, g.origin ) > dist )
			{
				continue;
			}
			
			if ( lengthsquared( g getvelocity() ) > 10000 )
			{
				continue;
			}
			
			if ( diff > 0 )
			{
				data.wasfooled = true;
			}
			
			self SetBotGoal( g.origin, 128 );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			shouldContinue = true;
			break;
		}
		
		if ( shouldContinue )
		{
			return;
		}
	}
	
	if ( diff <= 0 )
	{
		return;
	}
	
	for ( i = 0; i < players.size; i++ )
	{
		player = players[ i ];
		
		if ( player == self )
		{
			continue;
		}
		
		if ( !isdefined( player.team ) )
		{
			continue;
		}
		
		if ( player.sessionstate != "playing" )
		{
			continue;
		}
		
		if ( level.teambased && player.team == myTeam )
		{
			continue;
		}
		
		if ( !isalive( player ) )
		{
			continue;
		}
		
		distFromPlayer = distancesquared( self.origin, player.origin );
		
		if ( distFromPlayer > dist )
		{
			continue;
		}
		
		if ( hasCam )
		{
			if ( !self.cameraspike maps\mp\gametypes\_weaponobjects::isstunned() && !self hasscriptgoal() && !self.bot_lock_goal && !player hasperk( "specialty_nottargetedbyai" ) )
			{
				if ( vectordot( vectornormalize( anglestoforward( self.cameraspike.camerahead.angles ) ), vectornormalize( player.origin - self.cameraspike.origin ) ) >= 0.342 && sighttracepassed( player.origin + ( 0, 0, 5 ), self.cameraspike.origin + ( 0, 0, 5 ), false, self.cameraspike ) ) // cos 70 degrees
				{
					self BotNotifyBotEvent( "cam_target", "start", player );
					
					self SetBotGoal( player.origin, 128 );
					
					if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
					{
						self ClearBotGoal();
					}
					
					self BotNotifyBotEvent( "cam_target", "stop", player );
					break;
				}
			}
		}
		else if ( hasSR || ( !issubstr( player getcurrentweapon(), "_silencer_" ) && player.bot_firing ) || ( hasUAV && !player hasperk( "specialty_gpsjammer" ) ) || ( isdefined( self.acousticsensor ) && !self.acousticsensor maps\mp\gametypes\_weaponobjects::isstunned() && !player hasperk( "specialty_nomotionsensor" ) && distance2d( self.acousticsensor.origin, player.origin ) < 666 ) )
		{
			self BotNotifyBotEvent( "uav_target", "start", player );
			
			distSq = getdvarint( #"scr_help_dist" );
			distSq *= distSq;
			
			if ( distFromPlayer < distSq && bullettracepassed( self geteye(), player gettagorigin( "j_spineupper" ), false, player ) )
			{
				self setattacker( player );
			}
			
			if ( !self hasscriptgoal() && !self.bot_lock_goal )
			{
				self SetBotGoal( player.origin, 128 );
				self thread stop_go_target_on_death( player );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
				
				self BotNotifyBotEvent( "uav_target", "stop", player );
			}
			
			break;
		}
	}
}

/*
	Bots pay attention to the uav
*/
bot_uav_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	data = spawnstruct();
	data.wasfooled = false;
	
	for ( ;; )
	{
		wait 0.75;
		
		if ( self isremotecontrolling() )
		{
			continue;
		}
		
		self bot_uav_think_loop( data );
	}
}

/*
	bots will go to their target's kill location
*/
bot_revenge_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	if ( self GetBotDiffNum() <= 0 )
	{
		return;
	}
	
	if ( isdefined( self.lastkiller ) && isalive( self.lastkiller ) )
	{
		if ( bullettracepassed( self geteye(), self.lastkiller gettagorigin( "j_spineupper" ), false, self.lastkiller ) )
		{
			self setattacker( self.lastkiller );
		}
	}
	
	if ( !isdefined( self.killerlocation ) )
	{
		return;
	}
	
	loc = self.killerlocation;
	
	for ( ;; )
	{
		wait( randomintrange( 1, 5 ) );
		
		if ( self hasscriptgoal() || self.bot_lock_goal )
		{
			return;
		}
		
		if ( randomint( 100 ) < 75 )
		{
			return;
		}
		
		self BotNotifyBotEvent( "revenge", "start", loc, self.lastkiller );
		
		self SetBotGoal( loc, 64 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self BotNotifyBotEvent( "revenge", "stop", loc, self.lastkiller );
	}
}

/*
	Bots will listen to foot steps and target nearby targets
*/
bot_listen_to_steps_loop()
{
	dist = 100;
	
	if ( self hasperk( "specialty_loudenemies" ) )
	{
		dist *= 1.4;
	}
	
	dist *= dist;
	
	heard = undefined;
	
	for ( i = level.players.size - 1 ; i >= 0; i-- )
	{
		player = level.players[ i ];
		
		if ( player == self )
		{
			continue;
		}
		
		if ( !isdefined( player.team ) )
		{
			continue;
		}
		
		if ( level.teambased && self.team == player.team )
		{
			continue;
		}
		
		if ( player.sessionstate != "playing" )
		{
			continue;
		}
		
		if ( !isalive( player ) )
		{
			continue;
		}
		
		if ( lengthsquared( player getvelocity() ) < 20000 )
		{
			continue;
		}
		
		if ( distancesquared( player.origin, self.origin ) > dist )
		{
			continue;
		}
		
		if ( player hasperk( "specialty_quieter" ) )
		{
			continue;
		}
		
		heard = player;
		break;
	}
	
	if ( !isdefined( heard ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "heard_target", "start", heard );
	
	if ( bullettracepassed( self geteye(), heard gettagorigin( "j_spineupper" ), false, heard ) )
	{
		self setattacker( heard );
		return;
	}
	
	if ( self hasscriptgoal() || self.bot_lock_goal )
	{
		return;
	}
	
	self SetBotGoal( heard.origin, 64 );
	
	if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	self BotNotifyBotEvent( "heard_target", "stop", heard );
}

/*
	Bots will listen to foot steps and target nearby targets
*/
bot_listen_to_steps()
{
	self endon( "disconnect" );
	self endon( "death" );
	
	for ( ;; )
	{
		wait 1;
		
		if ( self GetBotDiffNum() <= 0 )
		{
			continue;
		}
		
		self bot_listen_to_steps_loop();
	}
}

/*
	Presses the buttons on radiation
*/
bot_radiation_think_loop()
{
	origins = [];
	origins[ 0 ] = ( 813, 5, 267 );
	origins[ 1 ] = ( -811, 30, 363 );
	
	origin = random( origins );
	
	if ( distancesquared( self.origin, origin ) < 512 * 512 )
	{
		self SetBotGoal( origin, 32 );
		
		event = self waittill_any_return( "goal", "bad_path", "new_goal" );
		
		if ( event != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		if ( event != "goal" )
		{
			return;
		}
		
		self botStopMove( true );
		self bot_wait_stop_move();
		
		self thread BotPressUse( 3 );
		wait( 3 );
		
		self botStopMove( false );
	}
	
	wait( randomintrange( 5, 10 ) );
}

/*
	Presses the buttons on radiation
*/
bot_radiation_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon ( "game_ended" );
	
	if ( level.script != "mp_radiation" )
	{
		return;
	}
	
	if ( level.wagermatch )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 8, 15 ) );
		
		if ( self hasscriptgoal() || self BotIsFrozen() )
		{
			continue;
		}
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( self usebuttonpressed() )
		{
			continue;
		}
		
		self bot_radiation_think_loop();
	}
}

/*
	Bots hang around the enemy's flag to spawn kill em
*/
bot_dom_spawn_kill_think_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	myFlagCount = maps\mp\gametypes\dom::getteamflagcount( myTeam );
	
	if ( myFlagCount == level.flags.size )
	{
		return;
	}
	
	otherFlagCount = maps\mp\gametypes\dom::getteamflagcount( otherTeam );
	
	if ( myFlagCount <= otherFlagCount || otherFlagCount != 1 )
	{
		return;
	}
	
	flag = undefined;
	
	for ( i = 0; i < level.flags.size; i++ )
	{
		if ( level.flags[ i ] maps\mp\gametypes\dom::getflagteam() == myTeam )
		{
			continue;
		}
		
		flag = level.flags[ i ];
	}
	
	if ( !isdefined( flag ) )
	{
		return;
	}
	
	if ( distancesquared( self.origin, flag.origin ) < 2048 * 2048 )
	{
		return;
	}
	
	self BotNotifyBotEvent( "dom", "start", "spawnkill", flag );
	
	self SetBotGoal( flag.origin, 1024 );
	
	self thread bot_dom_watch_flags( myFlagCount, myTeam );
	
	if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	self BotNotifyBotEvent( "dom", "stop", "spawnkill", flag );
}

/*
	Bots hang around the enemy's flag to spawn kill em
*/
bot_dom_spawn_kill_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	if ( level.gametype != "dom" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 10, 20 ) );
		
		if ( randomint( 100 ) < 20 )
		{
			continue;
		}
		
		if ( self hasscriptgoal() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.flags ) || level.flags.size == 0 )
		{
			continue;
		}
		
		self bot_dom_spawn_kill_think_loop();
	}
}

/*
	Calls 'bad_path' when the flag count changes
*/
bot_dom_watch_flags( count, myTeam )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( maps\mp\gametypes\dom::getteamflagcount( myTeam ) != count )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	Bots watches their own flags and protects them when they are under capture
*/
bot_dom_def_think_loop()
{
	myTeam = self.pers[ "team" ];
	flag = undefined;
	
	for ( i = 0; i < level.flags.size; i++ )
	{
		if ( level.flags[ i ] maps\mp\gametypes\dom::getflagteam() != myTeam )
		{
			continue;
		}
		
		if ( !level.flags[ i ].useobj.objpoints[ myTeam ].isflashing )
		{
			continue;
		}
		
		if ( !isdefined( flag ) || distancesquared( self.origin, level.flags[ i ].origin ) < distancesquared( self.origin, flag.origin ) )
		{
			flag = level.flags[ i ];
		}
	}
	
	if ( !isdefined( flag ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "dom", "start", "defend", flag );
	
	self SetBotGoal( flag.origin, 128 );
	
	self thread bot_dom_watch_for_flashing( flag, myTeam );
	self thread bots_watch_touch_obj( flag );
	
	if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	self BotNotifyBotEvent( "dom", "stop", "defend", flag );
}

/*
	Bots watches their own flags and protects them when they are under capture
*/
bot_dom_def_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	if ( level.gametype != "dom" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 1, 3 ) );
		
		if ( randomint( 100 ) < 35 )
		{
			continue;
		}
		
		if ( self hasscriptgoal() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.flags ) || level.flags.size == 0 )
		{
			continue;
		}
		
		self bot_dom_def_think_loop();
	}
}

/*
	Watches while the flag is under capture
*/
bot_dom_watch_for_flashing( flag, myTeam )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( flag ) )
		{
			break;
		}
		
		if ( flag maps\mp\gametypes\dom::getflagteam() != myTeam || !flag.useobj.objpoints[ myTeam ].isflashing )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	Bots capture dom flags
*/
bot_dom_cap_think_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	myFlagCount = maps\mp\gametypes\dom::getteamflagcount( myTeam );
	
	if ( myFlagCount == level.flags.size )
	{
		return;
	}
	
	otherFlagCount = maps\mp\gametypes\dom::getteamflagcount( otherTeam );
	
	if ( game[ "teamScores" ][ myTeam ] >= game[ "teamScores" ][ otherTeam ] )
	{
		if ( myFlagCount < otherFlagCount )
		{
			if ( randomint( 100 ) < 15 )
			{
				return;
			}
		}
		else if ( myFlagCount == otherFlagCount )
		{
			if ( randomint( 100 ) < 35 )
			{
				return;
			}
		}
		else if ( myFlagCount > otherFlagCount )
		{
			if ( randomint( 100 ) < 95 )
			{
				return;
			}
		}
	}
	
	flag = undefined;
	flags = [];
	
	for ( i = 0; i < level.flags.size; i++ )
	{
		if ( level.flags[ i ] maps\mp\gametypes\dom::getflagteam() == myTeam )
		{
			continue;
		}
		
		flags[ flags.size ] = level.flags[ i ];
	}
	
	if ( randomint( 100 ) > 30 )
	{
		for ( i = 0; i < flags.size; i++ )
		{
			if ( !isdefined( flag ) || distancesquared( self.origin, level.flags[ i ].origin ) < distancesquared( self.origin, flag.origin ) )
			{
				flag = level.flags[ i ];
			}
		}
	}
	else if ( flags.size )
	{
		flag = PickRandom( flags );
	}
	
	if ( !isdefined( flag ) )
	{
		return;
	}
	
	self BotNotifyBotEvent( "dom", "go", "cap", flag );
	
	self.bot_lock_goal = true;
	self SetBotGoal( flag.origin, 64 );
	
	self thread bot_dom_go_cap_flag( flag, myTeam );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "dom", "start", "cap", flag );
	
	self SetBotGoal( self.origin, 64 );
	
	while ( flag maps\mp\gametypes\dom::getflagteam() != myTeam && self istouching( flag ) )
	{
		cur = flag.useobj.curprogress;
		wait 0.5;
		
		if ( flag.useobj.curprogress == cur )
		{
			break; // some enemy is near us, kill him
		}
		
		self thread bot_do_random_action_for_objective( flag );
	}
	
	self BotNotifyBotEvent( "dom", "stop", "cap", flag );
	
	self ClearBotGoal();
	
	self.bot_lock_goal = false;
}

/*
	Bots capture dom flags
*/
bot_dom_cap_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	if ( level.gametype != "dom" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 12 ) );
		
		if ( self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.flags ) || level.flags.size == 0 )
		{
			continue;
		}
		
		self bot_dom_cap_think_loop();
	}
}

/*
	Bot goes to the flag, watching while they don't have the flag
*/
bot_dom_go_cap_flag( flag, myTeam )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait randomintrange( 2, 4 );
		
		if ( !isdefined( flag ) )
		{
			break;
		}
		
		if ( flag maps\mp\gametypes\dom::getflagteam() == myTeam )
		{
			break;
		}
		
		if ( self istouching( flag ) )
		{
			break;
		}
	}
	
	if ( flag maps\mp\gametypes\dom::getflagteam() == myTeam )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bots play headquarters
*/
bot_hq_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	radio = level.radio;
	gameobj = radio.gameobject;
	origin = ( radio.origin[ 0 ], radio.origin[ 1 ], radio.origin[ 2 ] + 5 );
	
	// if neut or enemy
	if ( gameobj.ownerteam != myTeam )
	{
		if ( gameobj.interactteam == "none" ) // wait for it to become active
		{
			if ( self hasscriptgoal() )
			{
				return;
			}
			
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self SetBotGoal( origin, 256 );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			return;
		}
		
		// capture it
		
		self BotNotifyBotEvent( "hq", "go", "cap" );
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 64 );
		self thread bot_hq_go_cap( gameobj, radio );
		
		event = self waittill_any_return( "goal", "bad_path", "new_goal" );
		
		if ( event != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		if ( event != "goal" )
		{
			self.bot_lock_goal = false;
			return;
		}
		
		if ( !self istouching( gameobj.trigger ) || level.radio != radio )
		{
			self.bot_lock_goal = false;
			return;
		}
		
		self BotNotifyBotEvent( "hq", "start", "cap" );
		
		self SetBotGoal( self.origin, 64 );
		
		while ( self istouching( gameobj.trigger ) && gameobj.ownerteam != myTeam && level.radio == radio )
		{
			cur = gameobj.curprogress;
			wait 0.5;
			
			if ( cur == gameobj.curprogress )
			{
				break; // no prog made, enemy must be capping
			}
			
			self thread bot_do_random_action_for_objective( gameobj.trigger );
		}
		
		self ClearBotGoal();
		self.bot_lock_goal = false;
		
		self BotNotifyBotEvent( "hq", "stop", "cap" );
	}
	else // we own it
	{
		if ( gameobj.objpoints[ myTeam ].isflashing ) // underattack
		{
			self BotNotifyBotEvent( "hq", "start", "defend" );
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 64 );
			self thread bot_hq_watch_flashing( gameobj, radio );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "hq", "stop", "defend" );
			return;
		}
		
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self SetBotGoal( origin, 256 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
	}
}

/*
	Bots play headquarters
*/
bot_hq()
{
	self endon( "death" );
	self endon( "disconnect" );
	
	if ( level.gametype != "koth" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.radio ) )
		{
			continue;
		}
		
		if ( !isdefined( level.radio.gameobject ) )
		{
			continue;
		}
		
		self bot_hq_loop();
	}
}

/*
	Waits until not touching the trigger and it is the current radio.
*/
bot_hq_go_cap( obj, radio )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait randomintrange( 2, 4 );
		
		if ( !isdefined( obj ) )
		{
			break;
		}
		
		if ( self istouching( obj.trigger ) )
		{
			break;
		}
		
		if ( level.radio != radio )
		{
			break;
		}
	}
	
	if ( level.radio != radio )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Waits while the radio is under attack.
*/
bot_hq_watch_flashing( obj, radio )
{
	self endon( "death" );
	self endon( "disconnect" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	myTeam = self.team;
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( !isdefined( obj ) )
		{
			break;
		}
		
		if ( !obj.objpoints[ myTeam ].isflashing )
		{
			break;
		}
		
		if ( level.radio != radio )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	Bots play sab
*/
bot_sab_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	bomb = level.sabbomb;
	bombteam = bomb.ownerteam;
	carrier = bomb.carrier;
	timeleft = maps\mp\gametypes\_globallogic_utils::gettimeremaining() / 1000;
	
	// the bomb is ours, we are on the offence
	if ( bombteam == myTeam )
	{
		site = level.bombzones[ otherTeam ];
		origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
		
		// protect our planted bomb
		if ( level.bombplanted )
		{
			// kill defuser
			if ( site isInUse() ) // somebody is defusing our bomb we planted
			{
				self BotNotifyBotEvent( "sab", "start", "defuser" );
				
				self.bot_lock_goal = true;
				self SetBotGoal( origin, 64 );
				
				self thread bot_defend_site( site );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
				
				self.bot_lock_goal = false;
				
				self BotNotifyBotEvent( "sab", "stop", "defuser" );
				return;
			}
			
			// else hang around the site
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 256 );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			return;
		}
		
		// we are not the carrier
		if ( !self isBombCarrier() )
		{
			// lets escort the bomb carrier
			if ( self hasscriptgoal() )
			{
				return;
			}
			
			origin = carrier.origin;
			
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self SetBotGoal( origin, 256 );
			self thread bot_escort_obj( bomb, carrier );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			return;
		}
		
		// we are the carrier of the bomb, lets check if we need to plant
		timepassed = maps\mp\gametypes\_globallogic_utils::gettimepassed() / 1000;
		
		if ( timepassed < 120 && timeleft >= 90 && randomint( 100 ) < 98 )
		{
			return;
		}
		
		self BotNotifyBotEvent( "sab", "go", "plant" );
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 1 );
		
		self thread bot_go_plant( site );
		event = self waittill_any_return( "goal", "bad_path", "new_goal" );
		
		if ( event != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		if ( event != "goal" || level.bombplanted || !self istouching( site.trigger ) || site isInUse() || self inLastStand() || isdefined( self getthreat() ) )
		{
			self.bot_lock_goal = false;
			return;
		}
		
		self BotNotifyBotEvent( "sab", "start", "plant" );
		
		self BotRandomStance();
		self SetBotGoal( self.origin, 64 );
		self bot_wait_stop_move();
		
		waitTime = ( site.usetime / 1000 ) + 2.5;
		self thread BotPressUse( waitTime );
		wait waitTime;
		
		self ClearBotGoal();
		self.bot_lock_goal = false;
		
		self BotNotifyBotEvent( "sab", "stop", "plant" );
	}
	else if ( bombteam == otherTeam ) // the bomb is theirs, we are on the defense
	{
		site = level.bombzones[ myTeam ];
		
		if ( !isdefined( site.bots ) )
		{
			site.bots = 0;
		}
		
		// protect our site from planters
		if ( !level.bombplanted )
		{
			// kill bomb carrier
			if ( site.bots > 2 || randomint( 100 ) < 45 )
			{
				if ( self hasscriptgoal() )
				{
					return;
				}
				
				if ( carrier hasperk( "specialty_gpsjammer" ) )
				{
					return;
				}
				
				origin = carrier.origin;
				
				self SetBotGoal( origin, 64 );
				self thread bot_escort_obj( bomb, carrier );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
				
				return;
			}
			
			// protect bomb site
			origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
			
			self thread bot_inc_bots( site );
			
			if ( site isInUse() ) // somebody is planting
			{
				self BotNotifyBotEvent( "sab", "start", "planter" );
				
				self.bot_lock_goal = true;
				self SetBotGoal( origin, 64 );
				self thread bot_inc_bots( site );
				
				self thread bot_defend_site( site );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
				
				self.bot_lock_goal = false;
				self BotNotifyBotEvent( "sab", "stop", "planter" );
				return;
			}
			
			// else hang around the site
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				wait 4;
				self notify( "bot_inc_bots" );
				site.bots--;
				return;
			}
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 256 );
			self thread bot_inc_bots( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			return;
		}
		
		// bomb is planted we need to defuse
		origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
		
		// someone else is defusing, lets just hang around
		if ( site.bots > 1 )
		{
			if ( self hasscriptgoal() )
			{
				return;
			}
			
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self SetBotGoal( origin, 256 );
			self thread bot_go_defuse( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			return;
		}
		
		// lets go defuse
		self BotNotifyBotEvent( "sab", "go", "defuse" );
		
		self.bot_lock_goal = true;
		
		self SetBotGoal( origin, 1 );
		self thread bot_inc_bots( site );
		self thread bot_go_defuse( site );
		
		event = self waittill_any_return( "goal", "bad_path", "new_goal" );
		
		if ( event != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		if ( event != "goal" || !level.bombplanted || site isInUse() || !self istouching( site.trigger ) || self inLastStand() || isdefined( self getthreat() ) )
		{
			self.bot_lock_goal = false;
			return;
		}
		
		self BotNotifyBotEvent( "sab", "start", "defuse" );
		
		self BotRandomStance();
		self SetBotGoal( self.origin, 64 );
		self bot_wait_stop_move();
		
		waitTime = ( site.usetime / 1000 ) + 2.5;
		self thread BotPressUse( waitTime );
		wait waitTime;
		
		self ClearBotGoal();
		self.bot_lock_goal = false;
		
		self BotNotifyBotEvent( "sab", "stop", "defuse" );
	}
	else // we need to go get the bomb!
	{
		origin = ( bomb.curorigin[ 0 ], bomb.curorigin[ 1 ], bomb.curorigin[ 2 ] + 32 );
		
		self BotNotifyBotEvent( "sab", "start", "bomb" );
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 64 );
		
		self thread bot_get_obj( bomb );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		self BotNotifyBotEvent( "sab", "stop", "bomb" );
		return;
	}
}

/*
	Bots play sab
*/
bot_sab()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "sab" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.sabbomb ) )
		{
			continue;
		}
		
		if ( !isdefined( level.bombzones ) || !level.bombzones.size )
		{
			continue;
		}
		
		if ( self isPlanting() || self isDefusing() )
		{
			continue;
		}
		
		self bot_sab_loop();
	}
}

/*
	Bots play sd defenders
*/
bot_sd_defenders_loop( data )
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	// bomb not planted, lets protect our sites
	if ( !level.bombplanted )
	{
		timeleft = maps\mp\gametypes\_globallogic_utils::gettimeremaining() / 1000;
		
		if ( timeleft >= 90 )
		{
			return;
		}
		
		// check for a bomb carrier, and camp the bomb
		if ( !level.multibomb && isdefined( level.sdbomb ) )
		{
			bomb = level.sdbomb;
			carrier = level.sdbomb.carrier;
			
			if ( !isdefined( carrier ) )
			{
				origin = ( bomb.curorigin[ 0 ], bomb.curorigin[ 1 ], bomb.curorigin[ 2 ] + 32 );
				
				// hang around the bomb
				if ( self hasscriptgoal() )
				{
					return;
				}
				
				if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
				{
					return;
				}
				
				self SetBotGoal( origin, 256 );
				
				self thread bot_get_obj( bomb );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
				
				return;
			}
		}
		
		// pick a site to protect
		if ( !isdefined( level.bombzones ) || !level.bombzones.size )
		{
			return;
		}
		
		sites = [];
		
		for ( i = 0; i < level.bombzones.size; i++ )
		{
			sites[ sites.size ] = level.bombzones[ i ];
		}
		
		if ( !sites.size )
		{
			return;
		}
		
		if ( data.rand > 50 )
		{
			site = self bot_array_nearest_curorigin( sites );
		}
		else
		{
			site = PickRandom( sites );
		}
		
		if ( !isdefined( site ) )
		{
			return;
		}
		
		origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
		
		if ( site isInUse() ) // somebody is planting
		{
			self BotNotifyBotEvent( "sd", "start", "planter", site );
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 64 );
			
			self thread bot_defend_site( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "sd", "stop", "planter", site );
			return;
		}
		
		// else hang around the site
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 256 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	// bomb is planted, we need to defuse
	if ( !isdefined( level.defuseobject ) )
	{
		return;
	}
	
	defuse = level.defuseobject;
	
	if ( !isdefined( defuse.bots ) )
	{
		defuse.bots = 0;
	}
	
	origin = ( defuse.curorigin[ 0 ], defuse.curorigin[ 1 ], defuse.curorigin[ 2 ] + 32 );
	
	// someone is going to go defuse ,lets just hang around
	if ( defuse.bots > 1 )
	{
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self SetBotGoal( origin, 256 );
		self thread bot_go_defuse( defuse );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		return;
	}
	
	// lets defuse
	self BotNotifyBotEvent( "sd", "go", "defuse" );
	
	self.bot_lock_goal = true;
	self SetBotGoal( origin, 1 );
	self thread bot_inc_bots( defuse );
	self thread bot_go_defuse( defuse );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" || !level.bombplanted || defuse isInUse() || !self istouching( defuse.trigger ) || self inLastStand() || isdefined( self getthreat() ) )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "sd", "start", "defuse" );
	
	self BotRandomStance();
	self SetBotGoal( self.origin, 64 );
	self bot_wait_stop_move();
	
	waitTime = ( defuse.usetime / 1000 ) + 2.5;
	self thread BotPressUse( waitTime );
	wait waitTime;
	
	self ClearBotGoal();
	self.bot_lock_goal = false;
	
	self BotNotifyBotEvent( "sd", "stop", "defuse" );
}

/*
	Bots play sd defenders
*/
bot_sd_defenders()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "sd" )
	{
		return;
	}
	
	if ( self.team == game[ "attackers" ] )
	{
		return;
	}
	
	data = spawnstruct();
	data.rand = randomint( 100 );
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( self isPlanting() || self isDefusing() )
		{
			continue;
		}
		
		self bot_sd_defenders_loop( data );
	}
}

/*
	Bots play sd attackers
*/
bot_sd_attackers_loop( data )
{
	if ( data.first )
	{
		data.first = false;
	}
	else
	{
		wait( randomintrange( 3, 5 ) );
	}
	
	if ( self isremotecontrolling() || self.bot_lock_goal )
	{
		return;
	}
	
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	// bomb planted
	if ( level.bombplanted )
	{
		if ( !isdefined( level.defuseobject ) )
		{
			return;
		}
		
		site = level.defuseobject;
		
		origin = ( site.curorigin[ 0 ], site.curorigin[ 1 ], site.curorigin[ 2 ] + 32 );
		
		if ( site isInUse() ) // somebody is defusing
		{
			self BotNotifyBotEvent( "sd", "start", "defuser" );
			
			self.bot_lock_goal = true;
			
			self SetBotGoal( origin, 64 );
			
			self thread bot_defend_site( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "sd", "stop", "defuser" );
			return;
		}
		
		// else hang around the site
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 256 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	timeleft = maps\mp\gametypes\_globallogic_utils::gettimeremaining() / 1000;
	timepassed = maps\mp\gametypes\_globallogic_utils::gettimepassed() / 1000;
	
	// dont have a bomb
	if ( !self isBombCarrier() && !level.multibomb )
	{
		if ( !isdefined( level.sdbomb ) )
		{
			return;
		}
		
		bomb = level.sdbomb;
		carrier = level.sdbomb.carrier;
		
		// bomb is picked up
		if ( isdefined( carrier ) )
		{
			// escort the bomb carrier
			if ( self hasscriptgoal() )
			{
				return;
			}
			
			origin = carrier.origin;
			
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self SetBotGoal( origin, 256 );
			self thread bot_escort_obj( bomb, carrier );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			return;
		}
		
		if ( !isdefined( bomb.bots ) )
		{
			bomb.bots = 0;
		}
		
		origin = ( bomb.curorigin[ 0 ], bomb.curorigin[ 1 ], bomb.curorigin[ 2 ] + 32 );
		
		// hang around the bomb if other is going to go get it
		if ( bomb.bots > 1 )
		{
			if ( self hasscriptgoal() )
			{
				return;
			}
			
			if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
			{
				return;
			}
			
			self SetBotGoal( origin, 256 );
			
			self thread bot_get_obj( bomb );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			return;
		}
		
		// go get the bomb
		self BotNotifyBotEvent( "sd", "start", "bomb" );
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 64 );
		self thread bot_inc_bots( bomb );
		self thread bot_get_obj( bomb );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		
		self BotNotifyBotEvent( "sd", "stop", "bomb" );
		return;
	}
	
	// check if to plant
	if ( timepassed < 120 && timeleft >= 90 && randomint( 100 ) < 98 )
	{
		return;
	}
	
	if ( !isdefined( level.bombzones ) || !level.bombzones.size )
	{
		return;
	}
	
	sites = [];
	
	for ( i = 0; i < level.bombzones.size; i++ )
	{
		sites[ sites.size ] = level.bombzones[ i ];
	}
	
	if ( !sites.size )
	{
		return;
	}
	
	if ( data.rand > 50 )
	{
		plant = self bot_array_nearest_curorigin( sites );
	}
	else
	{
		plant = PickRandom( sites );
	}
	
	if ( !isdefined( plant ) )
	{
		return;
	}
	
	origin = ( plant.curorigin[ 0 ] + 50, plant.curorigin[ 1 ] + 50, plant.curorigin[ 2 ] + 32 );
	
	self BotNotifyBotEvent( "sd", "go", "plant", plant );
	
	self.bot_lock_goal = true;
	self SetBotGoal( origin, 1 );
	self thread bot_go_plant( plant );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" || level.bombplanted || plant.visibleteam == "none" || !self istouching( plant.trigger ) || self inLastStand() || isdefined( self getthreat() ) || plant isInUse() )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "sd", "start", "plant", plant );
	
	self BotRandomStance();
	self SetBotGoal( self.origin, 64 );
	self bot_wait_stop_move();
	
	waitTime = ( plant.usetime / 1000 ) + 2.5;
	self thread BotPressUse( waitTime );
	wait waitTime;
	
	self ClearBotGoal();
	self.bot_lock_goal = false;
	
	self BotNotifyBotEvent( "sd", "stop", "plant", plant );
}

/*
	Bots play sd attackers
*/
bot_sd_attackers()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "sd" )
	{
		return;
	}
	
	if ( self.team != game[ "attackers" ] )
	{
		return;
	}
	
	data = spawnstruct();
	data.rand = randomint( 100 );
	data.first = true;
	
	for ( ;; )
	{
		self bot_sd_attackers_loop( data );
	}
}

/*
	Bots play capture the flag
*/
bot_cap_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	myflag = level.teamflags[ myTeam ];
	myzone = level.teamflagzones[ myTeam ];
	
	theirflag = level.teamflags[ otherTeam ];
	theirzone = level.teamflagzones[ otherTeam ];
	
	if ( myflag maps\mp\gametypes\_gameobjects::isobjectawayfromhome() )
	{
		carrier = myflag.carrier;
		
		if ( !isdefined( carrier ) ) // someone doesnt has our flag
		{
			if ( !isdefined( theirflag.carrier ) && distancesquared( self.origin, theirflag.curorigin ) < distancesquared( self.origin, myflag.curorigin ) ) // no one has their flag and its closer
			{
				self BotNotifyBotEvent( "cap", "start", "their_flag", theirflag );
				
				self bot_cap_get_flag( theirflag );
				
				self BotNotifyBotEvent( "cap", "stop", "their_flag", theirflag );
			}
			else // go get it
			{
				self BotNotifyBotEvent( "cap", "start", "my_flag", myflag );
				
				self bot_cap_get_flag( myflag );
				
				self BotNotifyBotEvent( "cap", "stop", "my_flag", myflag );
			}
			
			return;
		}
		else
		{
			if ( !theirflag maps\mp\gametypes\_gameobjects::isobjectawayfromhome() && randomint( 100 ) < 50 )
			{
				// take their flag
				self BotNotifyBotEvent( "cap", "start", "their_flag", theirflag );
				
				self bot_cap_get_flag( theirflag );
				
				self BotNotifyBotEvent( "cap", "stop", "their_flag", theirflag );
			}
			else
			{
				if ( self hasscriptgoal() )
				{
					return;
				}
				
				if ( !isdefined( theirzone.bots ) )
				{
					theirzone.bots = 0;
				}
				
				origin = theirzone.curorigin;
				
				if ( theirzone.bots > 2 || randomint( 100 ) < 45 )
				{
					// kill carrier
					if ( carrier hasperk( "specialty_gpsjammer" ) )
					{
						return;
					}
					
					origin = carrier.origin;
					
					self SetBotGoal( origin, 64 );
					self thread bot_escort_obj( myflag, carrier );
					
					if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
					{
						self ClearBotGoal();
					}
					
					return;
				}
				
				self thread bot_inc_bots( theirzone );
				
				// camp their zone
				if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
				{
					wait 4;
					self notify( "bot_inc_bots" );
					theirzone.bots--;
					return;
				}
				
				self SetBotGoal( origin, 256 );
				self thread bot_inc_bots( theirzone );
				self thread bot_escort_obj( myflag, carrier );
				
				if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
				{
					self ClearBotGoal();
				}
			}
		}
	}
	else // our flag is ok
	{
		if ( self isFlagCarrier() ) // if have flag
		{
			// go cap
			origin = myzone.curorigin;
			
			self BotNotifyBotEvent( "cap", "start", "cap" );
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 32 );
			
			self thread bot_get_obj( myflag );
			evt = self waittill_any_return( "goal", "bad_path", "new_goal" );
			
			wait 1;
			
			if ( evt != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "cap", "stop", "cap" );
			return;
		}
		
		carrier = theirflag.carrier;
		
		if ( !isdefined( carrier ) ) // if no one has enemy flag
		{
			self BotNotifyBotEvent( "cap", "start", "their_flag", theirflag );
			
			self bot_cap_get_flag( theirflag );
			
			self BotNotifyBotEvent( "cap", "stop", "their_flag", theirflag );
			return;
		}
		
		// escort them
		
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		origin = carrier.origin;
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self SetBotGoal( origin, 256 );
		self thread bot_escort_obj( theirflag, carrier );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
	}
}

/*
	Bots play capture the flag
*/
bot_cap()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "ctf" )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.teamflagzones ) )
		{
			continue;
		}
		
		if ( !isdefined( level.teamflags ) )
		{
			continue;
		}
		
		self bot_cap_loop();
	}
}

/*
	Gets the carriers ent num
*/
getCarrierEntNum()
{
	carrierNum = -1;
	
	if ( isdefined( self.carrier ) )
	{
		carrierNum = self.carrier getentitynumber();
	}
	
	return carrierNum;
}

/*
	Bots go and get the flag
*/
bot_cap_get_flag( flag )
{
	origin = flag.curorigin;
	
	// go get it
	
	self.bot_lock_goal = true;
	self SetBotGoal( origin, 32 );
	
	self thread bot_get_obj( flag );
	
	evt = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( evt != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( evt != "goal" )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self SetBotGoal( self.origin, 64 );
	curCarrier = flag getCarrierEntNum();
	
	while ( curCarrier == flag getCarrierEntNum() && self istouching( flag.trigger ) )
	{
		cur = flag.curprogress;
		wait 0.5;
		
		if ( flag.curprogress == cur )
		{
			break; // some enemy is near us, kill him
		}
	}
	
	self ClearBotGoal();
	
	self.bot_lock_goal = false;
}

/*
	Bots go plant the demo bomb
*/
bot_dem_go_plant( plant )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( ( plant.label == "_b" && level.bombbplanted ) || ( plant.label == "_a" && level.bombaplanted ) )
		{
			break;
		}
		
		if ( self istouching( plant.trigger ) )
		{
			break;
		}
	}
	
	if ( ( plant.label == "_b" && level.bombbplanted ) || ( plant.label == "_a" && level.bombaplanted ) )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bots spawn kill dom attackers
*/
bot_dem_attack_spawnkill()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	l1 = level.bombaplanted;
	l2 = level.bombbplanted;
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( l1 != level.bombaplanted || l2 != level.bombbplanted )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	Bots play demo attackers
*/
bot_dem_attackers_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	bombs = []; // sites with bombs
	sites = []; // sites to bomb at
	bombed = 0; // exploded sites
	
	for ( i = 0; i < level.bombzones.size; i++ )
	{
		bomb = level.bombzones[ i ];
		
		if ( isdefined( bomb.bombexploded ) && bomb.bombexploded )
		{
			bombed++;
			continue;
		}
		
		if ( bomb.label == "_a" )
		{
			if ( level.bombaplanted )
			{
				bombs[ bombs.size ] = bomb;
			}
			else
			{
				sites[ sites.size ] = bomb;
			}
			
			continue;
		}
		
		if ( bomb.label == "_b" )
		{
			if ( level.bombbplanted )
			{
				bombs[ bombs.size ] = bomb;
			}
			else
			{
				sites[ sites.size ] = bomb;
			}
			
			continue;
		}
	}
	
	timeleft = maps\mp\gametypes\_globallogic_utils::gettimeremaining() / 1000;
	
	shouldLet = ( game[ "teamScores" ][ myTeam ] > game[ "teamScores" ][ otherTeam ] && timeleft < 90 && bombed == 1 );
	
	// spawnkill conditions
	// if we have bombed one site or 1 bomb is planted with lots of time left, spawn kill
	// if we want the other team to win for overtime and they do not need to defuse, spawn kill
	if ( ( ( bombed + bombs.size == 1 && timeleft >= 90 ) || ( shouldLet && !bombs.size ) ) && randomint( 100 ) < 95 )
	{
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		spawnPoints = maps\mp\gametypes\_spawnlogic::getspawnpointarray( "mp_dem_spawn_defender_start" );
		
		if ( !spawnPoints.size )
		{
			return;
		}
		
		spawnpoint = maps\mp\gametypes\_spawnlogic::getspawnpoint_random( spawnPoints );
		
		if ( distancesquared( spawnpoint.origin, self.origin ) <= 2048 * 2048 )
		{
			return;
		}
		
		self SetBotGoal( spawnpoint.origin, 1024 );
		
		self thread bot_dem_attack_spawnkill();
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		return;
	}
	
	// let defuse conditions
	// if enemy is going to lose and lots of time left, let them defuse to play longer
	// or if want to go into overtime near end of the extended game
	if ( ( ( bombs.size + bombed == 2 && timeleft >= 90 ) || ( shouldLet && bombs.size ) ) && randomint( 100 ) < 95 )
	{
		spawnPoints = maps\mp\gametypes\_spawnlogic::getspawnpointarray( "mp_dem_spawn_attacker_start" );
		
		if ( !spawnPoints.size )
		{
			return;
		}
		
		spawnpoint = maps\mp\gametypes\_spawnlogic::getspawnpoint_random( spawnPoints );
		
		if ( distancesquared( spawnpoint.origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( spawnpoint.origin, 512 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	// defend bomb conditions
	// if time is running out and we have a bomb planted
	if ( bombs.size && timeleft < 90 && ( !sites.size || randomint( 100 ) < 95 ) )
	{
		site = self bot_array_nearest_curorigin( bombs );
		origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
		
		if ( site isInUse() ) // somebody is defusing
		{
			self BotNotifyBotEvent( "dem", "start", "defuser", site );
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 64 );
			
			self thread bot_defend_site( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "dem", "stop", "defuser", site );
			return;
		}
		
		// else hang around the site
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 256 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	// else go plant
	if ( !sites.size )
	{
		return;
	}
	
	plant = self bot_array_nearest_curorigin( sites );
	
	if ( !isdefined( plant ) )
	{
		return;
	}
	
	if ( !isdefined( plant.bots ) )
	{
		plant.bots = 0;
	}
	
	origin = ( plant.curorigin[ 0 ] + 50, plant.curorigin[ 1 ] + 50, plant.curorigin[ 2 ] + 32 );
	
	// hang around the site if lots of time left
	if ( plant.bots > 1 && timeleft >= 60 )
	{
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self SetBotGoal( origin, 256 );
		self thread bot_dem_go_plant( plant );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		return;
	}
	
	self BotNotifyBotEvent( "dem", "go", "plant", plant );
	
	self.bot_lock_goal = true;
	
	self SetBotGoal( origin, 1 );
	self thread bot_inc_bots( plant );
	self thread bot_dem_go_plant( plant );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" || ( plant.label == "_b" && level.bombbplanted ) || ( plant.label == "_a" && level.bombaplanted ) || plant isInUse() || !self istouching( plant.trigger ) || self inLastStand() || isdefined( self getthreat() ) )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "dem", "start", "plant", plant );
	
	self BotRandomStance();
	self SetBotGoal( self.origin, 64 );
	self bot_wait_stop_move();
	
	waitTime = ( plant.usetime / 1000 ) + 2.5;
	self thread BotPressUse( waitTime );
	wait waitTime;
	
	self ClearBotGoal();
	
	self.bot_lock_goal = false;
	
	self BotNotifyBotEvent( "dem", "stop", "plant", plant );
}

/*
	Bots play demo attackers
*/
bot_dem_attackers()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "dem" )
	{
		return;
	}
	
	if ( self.team != game[ "attackers" ] )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.bombzones ) || !level.bombzones.size )
		{
			continue;
		}
		
		self bot_dem_attackers_loop();
	}
}

/*
	Bots play demo defenders
*/
bot_dem_defenders_loop()
{
	myTeam = self.pers[ "team" ];
	otherTeam = getotherteam( myTeam );
	
	bombs = []; // sites with bombs
	sites = []; // sites to bomb at
	bombed = 0; // exploded sites
	
	for ( i = 0; i < level.bombzones.size; i++ )
	{
		bomb = level.bombzones[ i ];
		
		if ( isdefined( bomb.bombexploded ) && bomb.bombexploded )
		{
			bombed++;
			continue;
		}
		
		if ( bomb.label == "_a" )
		{
			if ( level.bombaplanted )
			{
				bombs[ bombs.size ] = bomb;
			}
			else
			{
				sites[ sites.size ] = bomb;
			}
			
			continue;
		}
		
		if ( bomb.label == "_b" )
		{
			if ( level.bombbplanted )
			{
				bombs[ bombs.size ] = bomb;
			}
			else
			{
				sites[ sites.size ] = bomb;
			}
			
			continue;
		}
	}
	
	timeleft = maps\mp\gametypes\_globallogic_utils::gettimeremaining() / 1000;
	
	shouldLet = ( timeleft < 60 && ( ( bombed == 0 && bombs.size != 2 ) || ( game[ "teamScores" ][ myTeam ] > game[ "teamScores" ][ otherTeam ] && bombed == 1 ) ) && randomint( 100 ) < 98 );
	
	// spawnkill conditions
	// if nothing to defuse with a lot of time left, spawn kill
	// or letting a bomb site to explode but a bomb is planted, so spawnkill
	if ( ( !bombs.size && timeleft >= 60 && randomint( 100 ) < 95 ) || ( shouldLet && bombs.size == 1 ) )
	{
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		spawnPoints = maps\mp\gametypes\_spawnlogic::getspawnpointarray( "mp_dem_spawn_attacker_start" );
		
		if ( !spawnPoints.size )
		{
			return;
		}
		
		spawnpoint = maps\mp\gametypes\_spawnlogic::getspawnpoint_random( spawnPoints );
		
		if ( distancesquared( spawnpoint.origin, self.origin ) <= 2048 * 2048 )
		{
			return;
		}
		
		self SetBotGoal( spawnpoint.origin, 1024 );
		
		self thread bot_dem_defend_spawnkill();
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		return;
	}
	
	// let blow up conditions
	// let enemy blow up at least one to extend play time
	// or if want to go into overtime after extended game
	if ( shouldLet )
	{
		spawnPoints = maps\mp\gametypes\_spawnlogic::getspawnpointarray( "mp_dem_spawn_defender_start" );
		
		if ( !spawnPoints.size )
		{
			return;
		}
		
		spawnpoint = maps\mp\gametypes\_spawnlogic::getspawnpoint_random( spawnPoints );
		
		if ( distancesquared( spawnpoint.origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( spawnpoint.origin, 512 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	// defend conditions
	// if no bombs planted with little time left
	if ( !bombs.size && timeleft < 60 && randomint( 100 ) < 95 && sites.size )
	{
		site = self bot_array_nearest_curorigin( sites );
		origin = ( site.curorigin[ 0 ] + 50, site.curorigin[ 1 ] + 50, site.curorigin[ 2 ] + 32 );
		
		if ( site isInUse() ) // somebody is planting
		{
			self BotNotifyBotEvent( "dem", "start", "planter", site );
			
			self.bot_lock_goal = true;
			self SetBotGoal( origin, 64 );
			
			self thread bot_defend_site( site );
			
			if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
			{
				self ClearBotGoal();
			}
			
			self.bot_lock_goal = false;
			
			self BotNotifyBotEvent( "dem", "stop", "planter", site );
			return;
		}
		
		// else hang around the site
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self.bot_lock_goal = true;
		self SetBotGoal( origin, 256 );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		self.bot_lock_goal = false;
		return;
	}
	
	// else go defuse
	
	if ( !bombs.size )
	{
		return;
	}
	
	defuse = self bot_array_nearest_curorigin( bombs );
	
	if ( !isdefined( defuse ) )
	{
		return;
	}
	
	if ( !isdefined( defuse.bots ) )
	{
		defuse.bots = 0;
	}
	
	origin = ( defuse.curorigin[ 0 ] + 50, defuse.curorigin[ 1 ] + 50, defuse.curorigin[ 2 ] + 32 );
	
	// hang around the site if not in danger of losing
	if ( defuse.bots > 1 && bombed + bombs.size != 2 )
	{
		if ( self hasscriptgoal() )
		{
			return;
		}
		
		if ( distancesquared( origin, self.origin ) <= 1024 * 1024 )
		{
			return;
		}
		
		self SetBotGoal( origin, 256 );
		
		self thread bot_dem_go_defuse( defuse );
		
		if ( self waittill_any_return( "goal", "bad_path", "new_goal" ) != "new_goal" )
		{
			self ClearBotGoal();
		}
		
		return;
	}
	
	self BotNotifyBotEvent( "dem", "go", "defuse", defuse );
	
	self.bot_lock_goal = true;
	
	self SetBotGoal( origin, 1 );
	self thread bot_inc_bots( defuse );
	self thread bot_dem_go_defuse( defuse );
	
	event = self waittill_any_return( "goal", "bad_path", "new_goal" );
	
	if ( event != "new_goal" )
	{
		self ClearBotGoal();
	}
	
	if ( event != "goal" || ( defuse.label == "_b" && !level.bombbplanted ) || ( defuse.label == "_a" && !level.bombaplanted ) || defuse isInUse() || !self istouching( defuse.trigger ) || self inLastStand() || isdefined( self getthreat() ) )
	{
		self.bot_lock_goal = false;
		return;
	}
	
	self BotNotifyBotEvent( "dem", "start", "defuse", defuse );
	
	self BotRandomStance();
	self SetBotGoal( self.origin, 64 );
	self bot_wait_stop_move();
	
	waitTime = ( defuse.usetime / 1000 ) + 2.5;
	self thread BotPressUse( waitTime );
	wait waitTime;
	
	self ClearBotGoal();
	
	self.bot_lock_goal = false;
	
	self BotNotifyBotEvent( "dem", "stop", "defuse", defuse );
}

/*
	Bots play demo defenders
*/
bot_dem_defenders()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( level.gametype != "dem" )
	{
		return;
	}
	
	if ( self.team == game[ "attackers" ] )
	{
		return;
	}
	
	for ( ;; )
	{
		wait( randomintrange( 3, 5 ) );
		
		if ( self isremotecontrolling() || self.bot_lock_goal )
		{
			continue;
		}
		
		if ( !isdefined( level.bombzones ) || !level.bombzones.size )
		{
			continue;
		}
		
		self bot_dem_defenders_loop();
	}
}

/*
	Bots go defuse
*/
bot_dem_go_defuse( defuse )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( self istouching( defuse.trigger ) )
		{
			break;
		}
		
		if ( ( defuse.label == "_b" && !level.bombbplanted ) || ( defuse.label == "_a" && !level.bombaplanted ) )
		{
			break;
		}
	}
	
	if ( ( defuse.label == "_b" && !level.bombbplanted ) || ( defuse.label == "_a" && !level.bombaplanted ) )
	{
		self notify( "bad_path" );
	}
	else
	{
		self notify( "goal" );
	}
}

/*
	Bots go spawn kill
*/
bot_dem_defend_spawnkill()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	self endon( "goal" );
	self endon( "bad_path" );
	self endon( "new_goal" );
	
	for ( ;; )
	{
		wait 0.5;
		
		if ( level.bombbplanted || level.bombaplanted )
		{
			break;
		}
	}
	
	self notify( "bad_path" );
}

/*
	custom movement stuff
*/
watch_for_melee_override()
{
	self endon( "disconnect" );
	self endon( "death" );
	
	// dedi doesnt have this registered
	if ( getdvar( "aim_automelee_enabled" ) == "" )
	{
		setdvar( "aim_automelee_enabled", 1 );
	}
	
	for ( ;; )
	{
		threat = self getthreat();
		
		while ( !isdefined( threat ) || ( !isplayer( threat ) && !isai( threat ) ) || self BotIsFrozen() || self isremotecontrolling() || !self hasweapon( "knife_mp" ) || !getdvarint( "aim_automelee_enabled" ) )
		{
			wait 0.05;
			threat = self getthreat();
		}
		
		thisThreat = self getthreat();
		
		while ( isdefined( thisThreat ) && isdefined( threat ) && thisThreat == threat && !self BotIsFrozen() )
		{
			dist = distance( self.origin, threat.origin );
			
			if ( !self.bot_is_doing_some_other_override )
			{
				self.bot_is_doing_some_other_override = true;
				
				if ( self isonground() && self getstance() != "prone" && !self inLastStand() && dist < getdvarfloat( "aim_automelee_range" ) && ( getConeDot( threat.origin, self.origin, self getplayerangles() ) > 0.9 || dist < 10 ) )
				{
					angles = vectortoangles( threat.origin - self.origin );
					
					self BotBuiltinBotMeleeParams( angles[ 1 ], dist );
					self BotBuiltinButtonOverride( "+melee" );
					self BotBuiltinAimOverride( true );
					
					time_left = 1;
					once = false;
					
					while ( time_left > 0 && isdefined( threat ) && isalive( threat ) )
					{
						self setplayerangles( vectortoangles( threat gettagorigin( "j_spine4" ) - self geteye() ) );
						time_left -= 0.05;
						wait 0.05;
						
						if ( !once )
						{
							once = true;
							self BotBuiltinButtonOverride( "~melee" );
						}
					}
					
					if ( !once )
					{
						self BotBuiltinButtonOverride( "~melee" );
					}
					
					self BotBuiltinBotMeleeParams( false );
					self BotBuiltinAimOverride( false );
					
					wait 1;
					break;
				}
				
				self.bot_is_doing_some_other_override = false;
			}
			
			wait 0.05;
			thisThreat = self getthreat();
		}
	}
}

/*
	custom movement stuff
*/
watch_for_override_stuff()
{
	self endon( "disconnect" );
	self endon( "death" );
	
	NEAR_DIST = 80;
	LONG_DIST = 1000;
	SPAM_JUMP_TIME = 5000;
	
	diff = self GetBotDiffNum();
	chance = 0;
	
	if ( diff == 1 )
	{
		chance = 25;
	}
	else if ( diff == 2 )
	{
		chance = 50;
	}
	else if ( diff == 3 )
	{
		chance = 80;
	}
	
	last_jump_time = 0;
	need_to_clear_mantle_override = false;
	
	if ( !getdvarint( "bots_play_jumpdrop" ) )
	{
		return;
	}
	
	for ( ;; )
	{
		threat = self getthreat();
		
		while ( !isdefined( threat ) || !isplayer( threat ) || self isremotecontrolling() || self BotIsFrozen() )
		{
			wait 0.05;
			threat = self getthreat();
		}
		
		dist = distance( threat.origin, self.origin );
		time = gettime();
		weap = self getcurrentweapon();
		
		if ( need_to_clear_mantle_override && ( time - last_jump_time ) > 3000 )
		{
			need_to_clear_mantle_override = false;
			self BotBuiltinMantleOverride( false );
		}
		
		weapon_is_good = true;
		
		if ( weap == "none" || !self getweaponammoclip( weap ) )
		{
			weapon_is_good = false;
		}
		
		if ( !self.bot_is_doing_some_other_override )
		{
			self.bot_is_doing_some_other_override = true;
			
			if ( weapon_is_good && ( dist > NEAR_DIST ) && ( dist < LONG_DIST ) && ( randomint( 100 ) < chance ) && ( ( time - last_jump_time ) > SPAM_JUMP_TIME ) )
			{
				if ( randomint( 2 ) )
				{
					if ( ( getConeDot( threat.origin, self.origin, self getplayerangles() ) > 0.8 ) && ( dist > ( NEAR_DIST * 2 ) ) )
					{
						last_jump_time = time;
						need_to_clear_mantle_override = true;
						self BotBuiltinMantleOverride( true );
						
						// drop shot
						self BotBuiltinMovementOverride( 0, 0 );
						self BotBuiltinButtonOverride( "+prone" );
						
						wait 1.5;
						
						self BotBuiltinMovementOverride( false );
						self BotBuiltinButtonOverride( "~prone" );
					}
				}
				// w2p: jump shots removed
			}
			
			self.bot_is_doing_some_other_override = false;
		}
		
		thisThreat = self getthreat();
		
		while ( isdefined( thisThreat ) && isdefined( threat ) && thisThreat == threat )
		{
			wait 0.05;
			thisThreat = self getthreat();
		}
	}
}

/*
	w2p: is this player an enemy of the bot
*/
w2p_bot_is_enemy( player )
{
	if ( !isdefined( player ) || player == self || !isdefined( player.team ) || !isalive( player ) )
	{
		return false;
	}

	if ( player.sessionstate != "playing" )
	{
		return false;
	}

	if ( level.teambased && player.team == self.team )
	{
		return false;
	}

	return true;
}

/*
	w2p: places the bot's equipment where it stands, optionally looking at lookPos first
*/
w2p_bot_place_equipment( weapon, lookPos )
{
	self BotNotifyBotEvent( "equ", "start", self.origin, weapon );

	lastWeap = self getcurrentweapon();

	self botStopMove( true );

	if ( isdefined( lookPos ) )
	{
		self thread bot_lookat( lookPos, 0.3 );
	}

	wait 0.5;

	if ( self changeToWeapon( weapon ) )
	{
		if ( isdefined( lookPos ) )
		{
			self thread bot_lookat( lookPos, 0.1 );
		}

		if ( weapon == "satchel_charge_mp" )
		{
			self thread fire_c4();
		}
		else
		{
			self thread fire_current_weapon();
		}

		self waittill_any_timeout( 5, "grenade_fire", "weapon_change" );
		self notify( "stop_firing_weapon" );

		self thread changeToWeapon( lastWeap );
	}

	self botStopMove( false );
}

/*
	w2p: spots the bot's team wants to hold in objective modes
*/
w2p_bot_defend_spots()
{
	spots = [];
	myTeam = self.pers[ "team" ];

	if ( !isdefined( myTeam ) )
	{
		return spots;
	}

	switch ( level.gametype )
	{
		case "dom":
			if ( isdefined( level.flags ) )
			{
				for ( i = 0; i < level.flags.size; i++ )
				{
					if ( level.flags[ i ] maps\mp\gametypes\dom::getflagteam() == myTeam )
					{
						spots[ spots.size ] = level.flags[ i ].origin;
					}
				}
			}

			break;

		case "koth":
			if ( isdefined( level.radio ) && isdefined( level.radio.gameobject ) && level.radio.gameobject.ownerteam == myTeam )
			{
				spots[ spots.size ] = level.radio.origin;
			}

			break;

		case "sd":
		case "dem":
			if ( isdefined( level.bombplanted ) && level.bombplanted )
			{
				// attackers guard the planted bomb
				if ( level.gametype == "sd" && self.team == game[ "attackers" ] && isdefined( level.sdbombmodel ) )
				{
					spots[ spots.size ] = level.sdbombmodel.origin;
				}
			}
			else if ( self.team == game[ "defenders" ] && isdefined( level.bombzones ) )
			{
				keys = getarraykeys( level.bombzones );

				for ( i = 0; i < keys.size; i++ )
				{
					zone = level.bombzones[ keys[ i ] ];

					if ( isdefined( zone ) && isdefined( zone.curorigin ) )
					{
						spots[ spots.size ] = zone.curorigin;
					}
				}
			}

			break;

		case "ctf":
			if ( isdefined( level.teamflagzones ) && isdefined( level.teamflagzones[ myTeam ] ) )
			{
				spots[ spots.size ] = level.teamflagzones[ myTeam ].curorigin;
			}

			break;

		case "sab":
			if ( isdefined( level.bombzones ) && isdefined( level.bombzones[ myTeam ] ) )
			{
				spots[ spots.size ] = level.bombzones[ myTeam ].curorigin;
			}

			break;
	}

	return spots;
}

/*
	w2p: nearest spot within maxDist, or undefined
*/
w2p_bot_nearest_spot( spots, maxDist )
{
	best = undefined;
	bestDist = maxDist * maxDist;

	for ( i = 0; i < spots.size; i++ )
	{
		d = distancesquared( self.origin, spots[ i ] );

		if ( d <= bestDist )
		{
			best = spots[ i ];
			bestDist = d;
		}
	}

	return best;
}

/*
	w2p: average position of living enemies, or undefined
*/
w2p_bot_enemy_center()
{
	sum = ( 0, 0, 0 );
	count = 0;
	players = get_players();

	for ( i = 0; i < players.size; i++ )
	{
		if ( !self w2p_bot_is_enemy( players[ i ] ) )
		{
			continue;
		}

		sum += players[ i ].origin;
		count++;
	}

	if ( !count )
	{
		return undefined;
	}

	return ( sum[ 0 ] / count, sum[ 1 ] / count, sum[ 2 ] / count );
}

/*
	w2p: puts equipment on an objective the bot is guarding. Returns true when it placed something.
*/
w2p_bot_equipment_objective( weapon )
{
	spots = self w2p_bot_defend_spots();

	if ( !spots.size )
	{
		return false;
	}

	radius = 350;

	if ( weapon == "camera_spike_mp" )
	{
		radius = 550;
	}

	spot = self w2p_bot_nearest_spot( spots, radius );

	if ( !isdefined( spot ) )
	{
		return false;
	}

	if ( randomint( 100 ) > 50 )
	{
		return false;
	}

	// don't stack: skip if this weapon from our side is already near the spot
	grenades = getentarray( "grenade", "classname" );

	for ( i = 0; i < grenades.size; i++ )
	{
		item = grenades[ i ];

		if ( !isdefined( item ) || !isdefined( item.name ) || item.name != weapon || !isdefined( item.owner ) )
		{
			continue;
		}

		if ( item.owner != self && ( !level.teambased || !isdefined( item.owner.team ) || item.owner.team != self.team ) )
		{
			continue;
		}

		if ( distancesquared( item.origin, spot ) < 400 * 400 )
		{
			return false;
		}
	}

	lookPos = undefined;

	if ( weapon == "camera_spike_mp" )
	{
		lookPos = spot + ( 0, 0, 30 );
	}
	else if ( weapon == "claymore_mp" )
	{
		// face where the enemies come from
		center = self w2p_bot_enemy_center();

		if ( isdefined( center ) )
		{
			dir = vectornormalize( ( center[ 0 ] - self.origin[ 0 ], center[ 1 ] - self.origin[ 1 ], 0 ) );
		}
		else
		{
			dir = vectornormalize( ( self.origin[ 0 ] - spot[ 0 ], self.origin[ 1 ] - spot[ 1 ], 0 ) );
		}

		lookPos = self.origin + vector_scale( dir, 96 ) + ( 0, 0, 20 );
	}

	self w2p_bot_place_equipment( weapon, lookPos );
	return true;
}

/*
	w2p: tactical insertion only in a hidden spot with no enemies near, close to an objective if there is one
*/
w2p_bot_tac_insert( weapon )
{
	if ( isdefined( self.tacticalinsertion ) )
	{
		return;
	}

	if ( randomint( 100 ) > 30 )
	{
		return;
	}

	players = get_players();
	myPos = self.origin + ( 0, 0, 30 );

	for ( i = 0; i < players.size; i++ )
	{
		player = players[ i ];

		if ( !self w2p_bot_is_enemy( player ) )
		{
			continue;
		}

		if ( distancesquared( player.origin, self.origin ) < 1000 * 1000 )
		{
			return;
		}

		if ( sighttracepassed( player geteye(), myPos, false, self ) )
		{
			return;
		}
	}

	spots = self w2p_bot_defend_spots();

	if ( spots.size )
	{
		spot = self w2p_bot_nearest_spot( spots, 1500 );

		if ( !isdefined( spot ) || distancesquared( spot, self.origin ) < 400 * 400 )
		{
			return;
		}
	}

	self w2p_bot_place_equipment( weapon );
}

/*
	w2p: watches the bot's thrown C4 so it can be detonated
*/
w2p_bot_c4_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	for ( ;; )
	{
		self waittill( "grenade_fire", g, name );

		if ( isdefined( g ) && isdefined( name ) && name == "satchel_charge_mp" )
		{
			self thread w2p_bot_c4_detonate_watch( g );
		}
	}
}

/*
	w2p: blows the C4 when an enemy walks near it
*/
w2p_bot_c4_detonate_watch( g )
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	g endon( "death" );

	wait 1;

	delay = 0.4 - ( self GetBotDiffNum() * 0.1 );

	for ( ;; )
	{
		wait 0.1;

		if ( !isdefined( g ) )
		{
			return;
		}

		// too close to blow ourselves up
		if ( distancesquared( self.origin, g.origin ) < 280 * 280 )
		{
			continue;
		}

		players = get_players();
		victim = undefined;
		friendNear = false;

		for ( i = 0; i < players.size; i++ )
		{
			player = players[ i ];

			if ( !isdefined( player ) || !isalive( player ) || player == self )
			{
				continue;
			}

			if ( distancesquared( player.origin, g.origin ) > 200 * 200 )
			{
				continue;
			}

			if ( self w2p_bot_is_enemy( player ) )
			{
				victim = player;
			}
			else if ( level.teambased && isdefined( player.team ) && player.team == self.team )
			{
				friendNear = true;
			}
		}

		if ( !isdefined( victim ) || friendNear )
		{
			continue;
		}

		if ( delay > 0 )
		{
			wait delay;
		}

		// BO1: hold the detonator and press fire
		lastWeap = self getcurrentweapon();

		if ( self changeToWeapon( "satchel_charge_mp" ) )
		{
			for ( i = 0; i < 10 && isdefined( g ); i++ )
			{
				self pressattackbutton();
				wait 0.1;
			}
		}

		if ( lastWeap != "satchel_charge_mp" )
		{
			self thread changeToWeapon( lastWeap );
		}

		return;
	}
}

/*
	w2p: remembers the last enemy the bot was fighting
*/
w2p_bot_track_threat()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	for ( ;; )
	{
		wait 0.1;

		threat = self getthreat();

		if ( isdefined( threat ) && isplayer( threat ) )
		{
			self.w2p_lastThreat = threat;
			self.w2p_lastThreatPos = threat.origin;
			self.w2p_lastThreatTime = gettime();
		}
	}
}

/*
	w2p: first grenade the bot has ammo for. lethal = true for frag/semtex, false for flash/stun/gas
*/
w2p_bot_get_nade( lethal )
{
	weaps = self getweaponslist();

	for ( i = 0; i < weaps.size; i++ )
	{
		w = weaps[ i ];

		if ( lethal )
		{
			if ( w != "frag_grenade_mp" && w != "sticky_grenade_mp" )
			{
				continue;
			}
		}
		else
		{
			if ( w != "flash_grenade_mp" && w != "concussion_grenade_mp" && w != "tabun_gas_mp" )
			{
				continue;
			}
		}

		if ( self getammocount( w ) > 0 )
		{
			return w;
		}
	}

	return undefined;
}

/*
	w2p: where to throw: an enemy who just ducked out of sight, or whoever just shot us from cover
*/
w2p_bot_nade_target()
{
	now = gettime();

	if ( isdefined( self.w2p_lastThreatTime ) && now - self.w2p_lastThreatTime > 500 && now - self.w2p_lastThreatTime < 4000 )
	{
		if ( isdefined( self.w2p_lastThreat ) && isalive( self.w2p_lastThreat ) )
		{
			pos = self.w2p_lastThreatPos;

			// still close to where we saw them? aim at where they are now
			if ( distancesquared( self.w2p_lastThreat.origin, pos ) < 300 * 300 )
			{
				pos = self.w2p_lastThreat.origin;
			}

			return pos;
		}
	}

	if ( isdefined( self.w2p_lastDamagedTime ) && now - self.w2p_lastDamagedTime < 3000 && isdefined( self.lastkiller ) && isalive( self.lastkiller ) && isdefined( self.killerlocation ) )
	{
		return self.killerlocation;
	}

	return undefined;
}

/*
	w2p: target is safe and in range
*/
w2p_bot_nade_ok( pos )
{
	d = distancesquared( self.origin, pos );

	if ( d < 300 * 300 || d > 1100 * 1100 )
	{
		return false;
	}

	if ( level.teambased )
	{
		players = get_players();

		for ( i = 0; i < players.size; i++ )
		{
			player = players[ i ];

			if ( !isdefined( player ) || player == self || !isalive( player ) || !isdefined( player.team ) || player.team != self.team )
			{
				continue;
			}

			if ( distancesquared( player.origin, pos ) < 250 * 250 )
			{
				return false;
			}
		}
	}

	return true;
}

/*
	w2p: aims and presses the real grenade button so the nade lands near target. Returns true if thrown.
*/
w2p_bot_throw_nade( nade, target )
{
	eye = self geteye();
	delta = target - eye;
	d = length( ( delta[ 0 ], delta[ 1 ], 0 ) );
	h = delta[ 2 ];

	g = getdvarfloat( "g_gravity" );

	if ( g <= 0 )
	{
		g = 800;
	}

	v = getdvarfloat( "bots_w2p_nadeSpeed" ); // approx throw speed, tune if nades land short/long

	if ( v <= 0 )
	{
		v = 900;
	}

	if ( d < 1 )
	{
		return false;
	}

	// low-arc launch angle for a fixed throw speed
	disc = v * v * v * v - g * ( g * d * d + 2 * h * v * v );

	if ( disc < 0 )
	{
		return false;
	}

	theta = atan( ( v * v - sqrt( disc ) ) / ( g * d ) );
	yaw = vectortoangles( ( delta[ 0 ], delta[ 1 ], 0 ) )[ 1 ];

	// check the arc isn't blocked: eye -> top of arc -> target
	vh = v * cos( theta );
	vz = v * sin( theta );
	t = d / vh;
	apexT = vz / g;

	if ( apexT < 0 )
	{
		apexT = 0;
	}

	if ( apexT > t )
	{
		apexT = t;
	}

	flat = vectornormalize( ( delta[ 0 ], delta[ 1 ], 0 ) );
	apex = eye + vector_scale( flat, vh * apexT ) + ( 0, 0, vz * apexT - 0.5 * g * apexT * apexT );

	if ( !bullettracepassed( eye, apex, false, self ) )
	{
		return false;
	}

	if ( !bullettracepassed( apex, target + ( 0, 0, 24 ), false, self ) )
	{
		return false;
	}

	button = "frag";

	if ( nade == "flash_grenade_mp" || nade == "concussion_grenade_mp" || nade == "tabun_gas_mp" )
	{
		button = "smoke";
	}

	self BotNotifyBotEvent( "w2p_nade", "throw", nade );

	angles = ( 0 - theta, yaw, 0 );
	self BotBuiltinAimOverride( true );
	self setplayerangles( angles );
	wait 0.05;
	self setplayerangles( angles );

	self BotBuiltinButtonOverride( "+" + button );

	for ( i = 0; i < 8; i++ )
	{
		wait 0.05;
		self setplayerangles( angles );
	}

	self BotBuiltinButtonOverride( "-" + button );
	wait 0.25;
	self BotBuiltinButtonOverride( "~" + button );
	self BotBuiltinAimOverride( false );

	return true;
}

/*
	w2p: grenades at enemies behind cover (the engine already handles throws at visible enemies)
*/
w2p_bot_grenade_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	self thread w2p_bot_track_threat();

	self.w2p_nadeCooldown = gettime() + 3000;

	diff = self GetBotDiffNum();
	chance = 45 + ( diff * 20 );

	for ( ;; )
	{
		wait 0.25;

		if ( self isDefusing() || self isPlanting() )
		{
			continue;
		}

		if ( gettime() < self.w2p_nadeCooldown )
		{
			continue;
		}

		if ( self BotIsFrozen() || self isremotecontrolling() || self inLastStand() || self usebuttonpressed() )
		{
			continue;
		}

		if ( isdefined( self getthreat() ) )
		{
			continue;
		}

		target = self w2p_bot_nade_target();

		if ( !isdefined( target ) )
		{
			continue;
		}

		// one decision per lost enemy
		self.w2p_lastThreatTime = undefined;
		self.w2p_lastDamagedTime = undefined;

		if ( !self w2p_bot_nade_ok( target ) )
		{
			continue;
		}

		nade = self w2p_bot_get_nade( true );
		tac = self w2p_bot_get_nade( false );

		if ( !isdefined( nade ) || ( isdefined( tac ) && randomint( 100 ) < 35 ) )
		{
			nade = tac;
		}

		if ( !isdefined( nade ) )
		{
			continue;
		}

		if ( randomint( 100 ) >= chance )
		{
			self.w2p_nadeCooldown = gettime() + 2000;
			continue;
		}

		if ( self w2p_bot_throw_nade( nade, target ) )
		{
			self.w2p_nadeCooldown = gettime() + randomintrange( 6000, 10000 );
		}
		else
		{
			self.w2p_nadeCooldown = gettime() + 1000;
		}
	}
}

/*
	w2p: view kick per shot (degrees) by weapon
*/
w2p_bot_weapon_kick( weap )
{
	if ( !isdefined( weap ) || weap == "none" )
	{
		return 0;
	}
	
	if ( issubstr( weap, "l96a1" ) || issubstr( weap, "psg1" ) || issubstr( weap, "wa2000" ) || issubstr( weap, "dragunov" ) )
	{
		return 4.0;
	}
	
	switch ( weaponclass( weap ) )
	{
		case "smg":
			return 0.9;
			
		case "rifle":
			return 1.2;
			
		case "mg":
			return 1.4;
			
		case "pistol":
			return 1.6;
			
		case "spread":
			return 3.0;
	}
	
	return 0;
}

/*
	w2p: recoil for bots. Each shot adds kick that the scripted aim (w2p_bot_aim_think) has to fight.
	bots_w2p_recoil scales it (0 = off).
*/
w2p_bot_recoil()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( getdvar( "bots_w2p_recoil" ) == "" )
	{
		setdvar( "bots_w2p_recoil", 1 );
	}
	
	self.w2p_recoilP = 0;
	self.w2p_recoilY = 0;
	
	for ( ;; )
	{
		self waittill( "weapon_fired" );
		
		if ( getdvarint( "bots_w2p_debugrecoil" ) >= 2 )
		{
			iprintln( self.name + " fired " + self getcurrentweapon() );
		}
		
		userScale = getdvarfloat( "bots_w2p_recoil" );
		
		if ( userScale <= 0 )
		{
			continue;
		}
		
		// harder bots control recoil better
		diff = self GetBotDiffNum();
		scale = userScale * ( 1.5 - diff * 0.3 );
		
		weap = self getcurrentweapon();
		ads = ( self playerads() > 0.5 );
		
		// w2p: use the weapon's own view kick values when we have them
		fileKick = self w2p_bot_file_kick( weap, ads );
		
		center = 1300;
		
		if ( isdefined( fileKick ) )
		{
			kickP = fileKick[ 0 ] * scale;
			kickY = fileKick[ 1 ] * scale;
			
			if ( fileKick[ 2 ] > 0 )
			{
				center = fileKick[ 2 ];
			}
		}
		else
		{
			kick = self w2p_bot_weapon_kick( weap ) * scale;
			
			if ( kick <= 0 )
			{
				continue;
			}
			
			if ( ads )
			{
				kick *= 0.7;
			}
			
			kickP = kick * randomfloatrange( 0.7, 1.3 );
			kickY = kick * randomfloatrange( -0.45, 0.45 );
		}
		
		// w2p: kick is an offset on the bot's view that settles back at the weapon's center speed
		self.w2p_recoilCenter = center;
		self.w2p_recoilP += kickP;
		self.w2p_recoilY += kickY;
		
		// w2p debug: set bots_w2p_debugrecoil 1 to print each bot shot
		if ( getdvarint( "bots_w2p_debugrecoil" ) )
		{
			src = "class";
			
			if ( isdefined( fileKick ) )
			{
				src = "file";
			}
			
			aimOn = 0;
			
			if ( isdefined( self.w2p_aimOverriding ) && self.w2p_aimOverriding )
			{
				aimOn = 1;
			}
			
			iprintln( self.name + " " + weap + " " + src + " kick " + kickP + " / " + kickY + " total " + self.w2p_recoilP + " aim " + aimOn );
		}
		
		if ( self.w2p_recoilP > 15 )
		{
			self.w2p_recoilP = 15;
		}
	}
}

/*
	w2p: BO2-style aim numbers (from BO2 _bot_combat.gsc)
*/
w2p_bot_converge_time( diff )
{
	switch ( diff )
	{
		case 0:
			return 1750;
		case 1:
			return 1000;
		case 2:
			return 750;
	}
	
	return 500; // w2p: Fu scaled with the others (BO2 was 100)
}

w2p_bot_converge_rate( diff )
{
	switch ( diff )
	{
		case 0:
			return 2;
		case 1:
			return 4;
		case 2:
			return 5;
	}
	
	return 6; // w2p: BO2 was 7
}

w2p_bot_aim_error( diff )
{
	switch ( diff )
	{
		case 0:
			return 30;
		case 1:
			return 20;
		case 2:
			return 15;
	}
	
	return 10; // w2p: BO2 was 2
}

/*
	w2p: scripted aim while fighting a player, ported from BO2's bot aim:
	- aims at the predicted torso
	- starts off by aim_error units sideways/vertically, shrinking to 0 over converge_time
	- the miss direction re-rolls every converge_time / converge_rate
	- if the target moves, the bot has to converge again (not on Fu)
	- plus turn speed limit and recoil
	bots_w2p_aim 0 gives aim back to the engine.
*/
w2p_bot_aim_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( getdvar( "bots_w2p_aim" ) == "" )
	{
		setdvar( "bots_w2p_aim", 1 );
	}
	
	diff = self GetBotDiffNum();
	
	if ( getdvar( "bots_w2p_converge" ) == "" )
	{
		setdvar( "bots_w2p_converge", 1 );
	}
	
	convergeTime = w2p_bot_converge_time( diff ) * getdvarfloat( "bots_w2p_converge" );
	
	if ( convergeTime < 50 )
	{
		convergeTime = 50;
	}

	aimInterval = convergeTime / w2p_bot_converge_rate( diff );
	aimError = w2p_bot_aim_error( diff );
	turnSpeed = 4 + diff * 0.7; // w2p: human-like, easy 80 / normal 94 / hard 108 / fu 122 deg/sec cap // max degrees per frame (w2p: lowered, eased below)
	ease = 0.22 + diff * 0.02; // fraction of the remaining angle turned per frame
	
	lastThreat = undefined;
	firstSight = 0;
	nextCorrect = 0;
	sideSign = 1;
	upSign = 1;
	overriding = false;
	lastSeenPos = undefined;
	lastSeenTime = 0;
	curSide = 0;
	curUp = 0;
	pressFrame = false;
	
	if ( !isdefined( self.w2p_recoilP ) )
	{
		self.w2p_recoilP = 0;
		self.w2p_recoilY = 0;
	}
	
	appliedP = 0;
	appliedY = 0;
	compP = 0;
	compY = 0;
	self.w2p_nadeBlocked = false; // overrides are cleared on spawn
	ignoreThreat = undefined;
	ignoreSince = 0;
	
	// w2p: how quickly the bot pulls against recoil each frame (like a player pulling down)
	controlRate = 0.12 + diff * 0.06;
	
	if ( getdvar( "bots_w2p_recoilcontrol" ) == "" )
	{
		setdvar( "bots_w2p_recoilcontrol", 1 );
	}
	
	for ( ;; )
	{
		wait 0.05;
		
		// w2p: recoil settles back at the weapon's center speed (higher = faster)
		center = 1300;
		
		if ( isdefined( self.w2p_recoilCenter ) )
		{
			center = self.w2p_recoilCenter;
		}
		
		settle = 1 - ( center / 12000 );
		
		if ( settle < 0.5 )
		{
			settle = 0.5;
		}
		
		if ( settle > 0.98 )
		{
			settle = 0.98;
		}
		
		self.w2p_recoilP *= settle;
		self.w2p_recoilY *= settle;
		
		threat = self getthreat();
		
		if ( !getdvarint( "bots_w2p_aim" ) || !isdefined( threat ) || !isplayer( threat ) || !isalive( threat ) || self isremotecontrolling() || self inLastStand() || self.bot_is_doing_some_other_override || self.bot_attacking_plane )
		{
			if ( overriding )
			{
				self BotBuiltinAimOverride( false );
				overriding = false;
				self.w2p_aimOverriding = false;
				self BotBuiltinButtonOverride( "~attack" );
			}
			
			appliedP = 0;
			appliedY = 0;
			compP = self.w2p_recoilP;
			compY = self.w2p_recoilY;
			lastThreat = undefined;
			self w2p_bot_set_nade_block( false );
			continue;
		}
		
		time = gettime();
		eye = self geteye();
		
		// w2p: only track what the bot can actually see
		threatEye = threat geteye();
		threatMid = threat.origin + ( 0, 0, ( threatEye[ 2 ] - threat.origin[ 2 ] ) * 0.6 );
		canSee = sighttracepassed( eye, threatEye, false, threat ) || sighttracepassed( eye, threatMid, false, threat );
		
		// w2p: don't let the bot throw a grenade when shooting is the better option
		self w2p_bot_set_nade_block( self w2p_bot_should_shoot( threat, canSee ) );
		
		// w2p: a new target outside the bot's weapon fov (scopes = tunnel vision) is noticed late:
		// only once it enters the cone, shoots the bot, or bots_w2p_scopenotice seconds pass.
		if ( !isdefined( lastThreat ) || lastThreat != threat )
		{
			if ( !isdefined( ignoreThreat ) || ignoreThreat != threat )
			{
				ignoreThreat = threat;
				ignoreSince = time;
			}
			
			if ( getdvar( "bots_w2p_scopenotice" ) == "" )
			{
				setdvar( "bots_w2p_scopenotice", 2 );
			}
			
			shotBy = isdefined( self.lastkiller ) && self.lastkiller == threat && isdefined( self.w2p_lastDamagedTime ) && time - self.w2p_lastDamagedTime < 1500;
			waited = ( time - ignoreSince ) >= getdvarfloat( "bots_w2p_scopenotice" ) * 1000;
			
			if ( !shotBy && !waited && !self w2p_bot_in_weapon_fov( threat ) )
			{
				// not noticed yet: look where it's walking (not at the enemy) and don't shoot
				if ( !overriding )
				{
					self BotBuiltinAimOverride( true );
					overriding = true;
					self.w2p_aimOverriding = true;
				}
				
				self BotBuiltinButtonOverride( "-attack" );
				
				lookDir = self getlookaheaddir();
				
				if ( isdefined( lookDir ) )
				{
					lookAng = vectortoangles( lookDir );
					cur = self getplayerangles();
					dY = angleclamp180( lookAng[ 1 ] - cur[ 1 ] ) * 0.2;
					dP = angleclamp180( 0 - cur[ 0 ] ) * 0.2;
					self setplayerangles( ( angleclamp180( cur[ 0 ] + dP ), angleclamp180( cur[ 1 ] + dY ), 0 ) );
				}
				
				continue;
			}
		}
		
		ignoreThreat = undefined;
		
		if ( !isdefined( lastThreat ) || lastThreat != threat || ( canSee && time - lastSeenTime > 1000 ) )
		{
			// new target, or reacquired after losing it: settle again from scratch
			lastThreat = threat;
			firstSight = time;
			nextCorrect = time;
			curSide = undefined;
		}
		
		if ( !canSee )
		{
			// lost sight: keep looking where they were last seen (don't let the game track them through the wall)
			if ( !isdefined( lastSeenPos ) )
			{
				if ( overriding )
				{
					self BotBuiltinAimOverride( false );
					overriding = false;
					self.w2p_aimOverriding = false;
					self BotBuiltinButtonOverride( "~attack" );
				}
				
				continue;
			}
			
			want = vectortoangles( lastSeenPos - eye );
			cur = self getplayerangles();
			dP = angleclamp180( want[ 0 ] - cur[ 0 ] ) * ease;
			dY = angleclamp180( want[ 1 ] - cur[ 1 ] ) * ease;
			
			if ( dP > turnSpeed )
			{
				dP = turnSpeed;
			}
			else if ( dP < 0 - turnSpeed )
			{
				dP = 0 - turnSpeed;
			}
			
			if ( dY > turnSpeed )
			{
				dY = turnSpeed;
			}
			else if ( dY < 0 - turnSpeed )
			{
				dY = 0 - turnSpeed;
			}
			
			if ( !overriding )
			{
				self BotBuiltinAimOverride( true );
				overriding = true;
				self.w2p_aimOverriding = true;
			}
			
			self setplayerangles( ( angleclamp180( cur[ 0 ] + dP ), angleclamp180( cur[ 1 ] + dY ), 0 ) );
			self BotBuiltinButtonOverride( "-attack" );
			appliedP = 0;
			appliedY = 0;
			compP = self.w2p_recoilP;
			compY = self.w2p_recoilY;
			continue;
		}
		
		lastSeenTime = time;
		lastSeenPos = threatMid;
		
		if ( time >= nextCorrect )
		{
			nextCorrect = time + aimInterval;
			
			// w2p: a fast-moving target costs the bot some of its settling progress (BO2 reset it fully)
			if ( length( threat getvelocity() ) > 150 )
			{
				firstSight += ( time - firstSight ) * 0.3;
			}
			
			sideSign = 1;
			upSign = 1;
			
			if ( randomint( 2 ) )
			{
				sideSign = -1;
			}
			
			if ( randomint( 2 ) )
			{
				upSign = -1;
			}
		}
		
		frac = ( time - firstSight ) / convergeTime;
		
		if ( frac < 0 )
		{
			frac = 0;
		}
		
		if ( frac > 1 )
		{
			frac = 1;
		}
		
		// predicted torso (BO2: 4 frames ahead, view height / 1.6)
		pred = threat.origin + vector_scale( threat getvelocity(), 0.2 );
		viewH = threat geteye()[ 2 ] - threat.origin[ 2 ];
		torso = pred + ( 0, 0, viewH / 1.6 );
		
		// BO2 error: sideways by aim_error, vertically by torso height, both shrinking as it converges
		right = anglestoright( vectortoangles( torso - eye ) );
		// w2p: drift toward the new miss offset instead of jumping to it (start at the full miss)
		if ( !isdefined( curSide ) )
		{
			curSide = aimError * ( 1 - frac ) * sideSign;
			curUp = aimError * 0.6 * ( 1 - frac ) * upSign;
		}
		
		curSide += ( aimError * ( 1 - frac ) * sideSign - curSide ) * 0.12;
		curUp += ( aimError * 0.6 * ( 1 - frac ) * upSign - curUp ) * 0.12;
		errSide = curSide;
		errUp = curUp;
		aimPoint = torso + vector_scale( right, errSide ) + ( 0, 0, errUp );
		
		want = vectortoangles( aimPoint - eye );
		wantP = angleclamp180( want[ 0 ] );
		wantY = angleclamp180( want[ 1 ] + getdvarfloat( "bots_w2p_aimtest" ) );
		
		// where the bot is actually aiming, with the recoil offset taken back out
		cur = self getplayerangles();
		cur = ( angleclamp180( cur[ 0 ] + appliedP ), angleclamp180( cur[ 1 ] - appliedY ), 0 );
		dP = angleclamp180( wantP - cur[ 0 ] ) * ease;
		dY = angleclamp180( wantY - cur[ 1 ] ) * ease;
		
		maxTurn = turnSpeed;
		
		if ( self playerads() > 0.5 )
		{
			maxTurn *= 0.75;
		}
		
		if ( dP > maxTurn )
		{
			dP = maxTurn;
		}
		else if ( dP < 0 - maxTurn )
		{
			dP = 0 - maxTurn;
		}
		
		if ( dY > maxTurn )
		{
			dY = maxTurn;
		}
		else if ( dY < 0 - maxTurn )
		{
			dY = 0 - maxTurn;
		}
		
		if ( !overriding )
		{
			self BotBuiltinAimOverride( true );
			overriding = true;
			self.w2p_aimOverriding = true;
		}
		
		baseAng = ( angleclamp180( cur[ 0 ] + dP ), angleclamp180( cur[ 1 ] + dY ), 0 );
		
		// w2p: the bot counters recoil a moment after it kicks; harder bots react faster
		rate = controlRate * getdvarfloat( "bots_w2p_recoilcontrol" );
		
		if ( rate > 0.9 )
		{
			rate = 0.9;
		}
		
		if ( rate < 0 )
		{
			rate = 0;
		}
		
		// pull down against vertical kick, and correct sideways kick too (a bit slower, like a player)
		if ( getdvar( "bots_w2p_sidecontrol" ) == "" )
		{
			setdvar( "bots_w2p_sidecontrol", 0.7 );
		}
		
		sideRate = rate * getdvarfloat( "bots_w2p_sidecontrol" );
		
		if ( sideRate > 0.9 )
		{
			sideRate = 0.9;
		}
		
		if ( sideRate < 0 )
		{
			sideRate = 0;
		}
		
		compP += ( self.w2p_recoilP - compP ) * rate;
		compY += ( self.w2p_recoilY - compY ) * sideRate;
		
		// apply what's left of the recoil on top of the aim
		appliedP = self.w2p_recoilP - compP;
		appliedY = self.w2p_recoilY - compY;
		newAng = ( angleclamp180( baseAng[ 0 ] - appliedP ), angleclamp180( baseAng[ 1 ] + appliedY ), 0 );
		self setplayerangles( newAng );
		
		// w2p: only shoot while actually on target. The trigger is held released otherwise,
		// so the game can't keep firing while recoil or the miss has pulled the aim off.
		if ( getdvar( "bots_w2p_fireradius" ) == "" )
		{
			setdvar( "bots_w2p_fireradius", 20 );
		}
		
		radius = getdvarfloat( "bots_w2p_fireradius" );
		
		// w2p: the trigger check uses the bot's aim WITHOUT recoil, so a kicking gun keeps firing
		// (and its shots fly off) like a player holding the trigger. bots_w2p_fireignorerecoil 0
		// makes them stop shooting while recoil has them off target instead.
		if ( getdvar( "bots_w2p_fireignorerecoil" ) == "" )
		{
			setdvar( "bots_w2p_fireignorerecoil", 1 );
		}
		
		checkAng = newAng;
		
		if ( getdvarint( "bots_w2p_fireignorerecoil" ) )
		{
			// keep firing through vertical kick (they pull it down), but pause if sideways kick has them off target
			checkAng = ( baseAng[ 0 ], newAng[ 1 ], 0 );
		}
		
		dist = distance( eye, torso );
		rayEnd = eye + vector_scale( anglestoforward( checkAng ), dist );
		onTarget = distancesquared( rayEnd, torso ) < radius * radius;
		
		pressFrame = !pressFrame;
		
		if ( onTarget && pressFrame )
		{
			self BotBuiltinButtonOverride( "+attack" );
		}
		else
		{
			self BotBuiltinButtonOverride( "-attack" );
		}
	}
}

/*
	w2p: stops bots bunny-hopping. Holds the jump button released, but lets them jump
	briefly if they look stuck so they don't get trapped on obstacles.
	bots_w2p_nojump 0 turns this off.
*/
w2p_bot_no_jump()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( getdvar( "bots_w2p_nojump" ) == "" )
	{
		setdvar( "bots_w2p_nojump", 1 );
	}
	
	wait 0.1;
	
	lastPos = self.origin;
	stuckTime = 0;
	
	for ( ;; )
	{
		if ( !getdvarint( "bots_w2p_nojump" ) )
		{
			self BotBuiltinButtonOverride( "~gostand" );
			wait 1;
			continue;
		}
		
		// trying to move but not getting anywhere: let the engine jump for a moment
		if ( self hasscriptgoal() || !isdefined( self getthreat() ) )
		{
			if ( distancesquared( self.origin, lastPos ) < 16 * 16 && !self isPlanting() && !self isDefusing() && !self isremotecontrolling() )
			{
				stuckTime += 0.5;
			}
			else
			{
				stuckTime = 0;
			}
		}
		else
		{
			stuckTime = 0;
		}
		
		lastPos = self.origin;
		
		if ( stuckTime >= 2 )
		{
			self BotBuiltinButtonOverride( "~gostand" );
			wait 1;
			stuckTime = 0;
			lastPos = self.origin;
			continue;
		}
		
		self BotBuiltinButtonOverride( "-gostand" );
		wait 0.5;
	}
}

/*
	w2p: is this a launcher (or grenade launcher alt-mode)
*/
w2p_bot_is_launcher( weap )
{
	if ( !isdefined( weap ) )
	{
		return false;
	}
	
	if ( weap == "m72_law_mp" || weap == "rpg_mp" || weap == "china_lake_mp" )
	{
		return true;
	}
	
	if ( isstrstart( weap, "gl_" ) )
	{
		return true;
	}
	
	return false;
}

/*
	w2p: a gun (not a launcher) the bot has ammo for
*/
w2p_bot_get_gun()
{
	weaps = self getweaponslist();
	
	for ( i = 0; i < weaps.size; i++ )
	{
		w = weaps[ i ];
		
		if ( w2p_bot_is_launcher( w ) || w == "strela_mp" )
		{
			continue;
		}
		
		if ( !maps\mp\gametypes\_weapons::isprimaryweapon( w ) && !maps\mp\gametypes\_weapons::issidearm( w ) )
		{
			continue;
		}
		
		if ( self getammocount( w ) > 0 )
		{
			return w;
		}
	}
	
	return undefined;
}

/*
	w2p: bots use launchers on players less. Close up they swap straight back to a gun,
	and after a launcher shot at a player they usually swap back too.
*/
w2p_bot_launcher_limit()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		wait 0.25;
		
		curWeap = self getcurrentweapon();
		
		if ( !w2p_bot_is_launcher( curWeap ) )
		{
			continue;
		}
		
		threat = self getthreat();
		
		if ( !isdefined( threat ) || !isplayer( threat ) )
		{
			continue;
		}
		
		swap = false;
		
		// too close for a launcher
		if ( distancesquared( self.origin, threat.origin ) < 500 * 500 )
		{
			swap = true;
		}
		
		// already fired one at them: usually go back to the gun
		if ( isdefined( self.w2p_lastLauncherShot ) && gettime() - self.w2p_lastLauncherShot < 1500 && randomint( 100 ) < 75 )
		{
			swap = true;
		}
		
		if ( !swap )
		{
			continue;
		}
		
		gun = self w2p_bot_get_gun();
		
		if ( isdefined( gun ) )
		{
			self.w2p_lastLauncherShot = undefined;
			self changeToWeapon( gun );
		}
	}
}

/*
	w2p: remembers when the bot fired a launcher
*/
w2p_bot_launcher_watch()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	for ( ;; )
	{
		self waittill( "weapon_fired" );
		
		if ( w2p_bot_is_launcher( self getcurrentweapon() ) )
		{
			self.w2p_lastLauncherShot = gettime();
		}
	}
}

/*
	w2p: weapon view kick table, generated from the mod's weapon files
	(hip/ads ViewKickPitchMin/Max, ViewKickYawMin/Max, ViewKickCenterSpeed).
	Attachment variants are only listed when their kick differs from the base weapon.
*/
w2p_k( name, hpMin, hpMax, hyMin, hyMax, apMin, apMax, ayMin, ayMax, hCenter, aCenter )
{
	level.w2p_kickHipP[ name ] = ( hpMin, hpMax, 0 );
	level.w2p_kickHipY[ name ] = ( hyMin, hyMax, 0 );
	level.w2p_kickAdsP[ name ] = ( apMin, apMax, 0 );
	level.w2p_kickAdsY[ name ] = ( ayMin, ayMax, 0 );
	level.w2p_kickCenter[ name ] = ( hCenter, aCenter, 0 );
}

w2p_bot_kick_init()
{
	if ( isdefined( level.w2p_kickHipP ) )
	{
		return;
	}
	
	level.w2p_kickHipP = [];
	level.w2p_kickHipY = [];
	level.w2p_kickAdsP = [];
	level.w2p_kickAdsY = [];
	level.w2p_kickCenter = [];
	
	w2p_k( "ak47_acog_extclip_mp", 15, 60, 20, -55, 20, 20, 20, -55, 1500, 1500 );
	w2p_k( "ak47_dualclip_silencer_mp", 15, 60, 20, -55, 20, 60, 20, -55, 1500, 1500 );
	w2p_k( "ak47_mp", 15, 60, 20, -55, 15, 60, 20, -55, 1500, 1500 );
	w2p_k( "ak47_reflex_extclip_mp", 15, 60, 20, -55, 20, 20, 20, -55, 1500, 1500 );
	w2p_k( "ak47_reflex_mp", 15, 60, 20, -55, 35, 35, 20, -55, 1500, 1500 );
	w2p_k( "ak74u_acog_grip_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_acog_rf_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "ak74u_elbit_rf_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "ak74u_grip_dualclip_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_grip_elbit_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_grip_extclip_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_grip_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_grip_reflex_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_grip_rf_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "ak74u_grip_silencer_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1500, 1500 );
	w2p_k( "ak74u_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1300, 1300 );
	w2p_k( "ak74u_reflex_rf_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "ak74u_rf_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "ak74u_rf_silencer_mp", -20, 60, 20, -50, -20, 60, 20, -50, 1100, 1100 );
	w2p_k( "asp_mp", 25, 45, 35, -35, 25, 45, 35, -35, 1100, 1100 );
	w2p_k( "aspdw_mp", 25, 45, 35, -35, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "asplh_mp", 25, 45, 35, -35, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "aug_mp", -20, 45, 45, -45, -20, 45, 45, -45, 1300, 1300 );
	w2p_k( "commando_mp", -30, 50, 40, -40, -30, 50, 40, -40, 1500, 1500 );
	w2p_k( "cz75_mp", 35, 35, 45, -45, 35, 35, 45, -45, 1100, 1100 );
	w2p_k( "cz75_upgradesight_mp", 35, 35, 45, -45, 35, 35, 45, -45, 1250, 1250 );
	w2p_k( "cz75dw_mp", 35, 35, 45, -45, 0, 0, 0, 0, 900, 0 );
	w2p_k( "cz75lh_mp", 35, 35, 45, -45, 0, 0, 0, 0, 900, 0 );
	w2p_k( "dragunov_mp", 40, 50, -20, 20, 40, 50, -20, 20, 1000, 1000 );
	w2p_k( "enfield_elbit_mp", -20, 50, 25, -35, -20, 50, 35, -35, 1800, 1800 );
	w2p_k( "enfield_mp", -20, 50, 35, -35, -20, 50, 35, -35, 1800, 1800 );
	w2p_k( "famas_gl_mp", -20, 60, 40, 40, -20, 60, 40, -40, 1600, 1600 );
	w2p_k( "famas_mp", -20, 60, 40, -40, -20, 60, 40, -40, 1600, 1600 );
	w2p_k( "fnfal_mp", 35, 45, -35, 35, 35, 45, -35, 35, 1500, 1500 );
	w2p_k( "g11_mp", -20, 45, 30, -40, -20, 45, 30, -40, 1500, 1500 );
	w2p_k( "galil_ir_silencer_mp", -20, 40, 30, -50, -20, 40, 30, -30, 1500, 1500 );
	w2p_k( "galil_mp", -20, 40, 30, -30, -20, 40, 30, -30, 1500, 1500 );
	w2p_k( "galil_reflex_dualclip_mp", -20, 40, 20, -30, -20, 40, 20, -30, 1500, 1500 );
	w2p_k( "hk21_mp", -15, 50, -60, 60, -15, 50, -60, 60, 1700, 1700 );
	w2p_k( "hs10_mp", 35, 50, -50, 50, 35, 50, -50, 50, 800, 800 );
	w2p_k( "hs10dw_mp", 35, 50, -50, 50, 35, 50, -50, 50, 800, 800 );
	w2p_k( "hs10lh_mp", 35, 50, -50, 50, 35, 50, -50, 50, 1200, 1200 );
	w2p_k( "ithaca_grip_mp", 95, 100, -75, -85, 95, 100, -75, -85, 800, 800 );
	w2p_k( "ithaca_mp", 95, 100, -75, -85, 95, 100, -75, -85, 700, 700 );
	w2p_k( "kiparis_acog_grip_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_acog_rf_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1350, 1350 );
	w2p_k( "kiparis_elbit_grip_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_elbit_rf_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1350, 1350 );
	w2p_k( "kiparis_grip_extclip_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_grip_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_grip_silencer_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1600, 1600 );
	w2p_k( "kiparis_reflex_grip_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1850, 1850 );
	w2p_k( "kiparis_reflex_rf_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1350, 1350 );
	w2p_k( "kiparis_rf_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1350, 1350 );
	w2p_k( "kiparis_rf_silencer_mp", 25, 35, 45, -35, 25, 35, -35, 45, 1350, 1350 );
	w2p_k( "kiparisdw_mp", 25, 35, 45, -35, 0, 0, 0, 0, 1600, 0 );
	w2p_k( "kiparislh_mp", 25, 35, 45, -35, 0, 0, 0, 0, 1600, 0 );
	w2p_k( "l96a1_mp", 40, 75, 45, -50, 40, 75, 45, -50, 500, 500 );
	w2p_k( "m14_acog_grip_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m14_elbit_grip_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m14_grip_extclip_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m14_grip_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m14_grip_silencer_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m14_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1300, 1300 );
	w2p_k( "m14_reflex_grip_mp", 30, 60, -30, 40, 30, 60, -30, 40, 1500, 1500 );
	w2p_k( "m16_acog_silencer_mp", -20, 30, 25, -50, 20, 30, 25, -50, 1300, 1300 );
	w2p_k( "m16_mp", 20, 30, 25, -50, 20, 30, 25, -50, 1300, 1300 );
	w2p_k( "m1911_mp", 40, 40, -35, 35, 40, 40, -35, 35, 900, 900 );
	w2p_k( "m1911_upgradesight_mp", 40, 40, -35, 35, 40, 40, -35, 35, 1050, 1050 );
	w2p_k( "m1911dw_mp", 45, 45, -35, 35, 0, 0, 0, 0, 700, 0 );
	w2p_k( "m1911lh_mp", 45, 45, -35, 35, 0, 0, 0, 0, 700, 0 );
	w2p_k( "m60_acog_grip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "m60_elbit_grip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "m60_grip_extclip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "m60_grip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "m60_ir_grip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "m60_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1300, 1300 );
	w2p_k( "m60_reflex_grip_mp", 30, 30, -50, 50, 30, 30, -50, 50, 1500, 1500 );
	w2p_k( "mac11_elbit_grip_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1600, 1600 );
	w2p_k( "mac11_grip_extclip_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1600, 1600 );
	w2p_k( "mac11_grip_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1600, 1600 );
	w2p_k( "mac11_grip_rf_mp", 20, 60, -20, 40, 20, 60, -20, 40, 1600, 1600 );
	w2p_k( "mac11_grip_silencer_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1600, 1600 );
	w2p_k( "mac11_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1400, 1400 );
	w2p_k( "mac11_reflex_grip_mp", 20, 60, -40, 40, 20, 60, -40, 40, 1600, 1600 );
	w2p_k( "mac11dw_mp", 20, 60, -20, 40, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "mac11lh_mp", 20, 60, -20, 40, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "makarov_mp", 35, 35, 35, -5, 35, 35, 35, -5, 1100, 1100 );
	w2p_k( "makarov_upgradesight_mp", 35, 35, 35, -5, 35, 35, 35, -5, 1250, 1250 );
	w2p_k( "makarovdw_mp", 30, 30, 35, -35, 0, 0, 0, 0, 2200, 0 );
	w2p_k( "makarovlh_mp", 30, 30, 35, -35, 0, 0, 0, 0, 2200, 0 );
	w2p_k( "minigun_mp", -40, 40, -40, 40, -40, 40, -40, 40, 1500, 1500 );
	w2p_k( "mk_ak47_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_aug_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_commando_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_enfield_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_famas_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_fnfal_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_galil_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_m14_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mk_m16_mp", 55, 65, -35, 35, 55, 65, -35, 35, 1400, 1400 );
	w2p_k( "mp5k_acog_rf_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1100, 1100 );
	w2p_k( "mp5k_elbit_rf_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1100, 1100 );
	w2p_k( "mp5k_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1300, 1300 );
	w2p_k( "mp5k_reflex_rf_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1100, 1100 );
	w2p_k( "mp5k_rf_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1100, 1100 );
	w2p_k( "mp5k_rf_silencer_mp", -30, 50, 35, -40, -30, 50, 35, -40, 1100, 1100 );
	w2p_k( "mpl_acog_grip_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "mpl_elbit_grip_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "mpl_grip_dualclip_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1600, 1600 );
	w2p_k( "mpl_grip_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "mpl_grip_rf_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "mpl_grip_silencer_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "mpl_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1300, 1300 );
	w2p_k( "mpl_reflex_grip_mp", -20, 40, 35, -35, -20, 40, 35, -35, 1500, 1500 );
	w2p_k( "pm63_grip_extclip_mp", 25, 50, 45, -45, 25, 50, 45, -45, 1600, 1600 );
	w2p_k( "pm63_grip_mp", 25, 50, 45, -45, 25, 50, 45, -45, 1600, 1600 );
	w2p_k( "pm63_grip_rf_mp", 25, 50, 45, -45, 25, 50, 45, -45, 1600, 1600 );
	w2p_k( "pm63_mp", 25, 50, 45, -45, 25, 50, 45, -45, 1400, 1400 );
	w2p_k( "pm63dw_mp", 25, 50, 45, -45, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "pm63lh_mp", 25, 50, 45, -45, 0, 0, 0, 0, 1100, 0 );
	w2p_k( "psg1_mp", 65, 75, -65, -75, 65, 75, -65, -75, 450, 450 );
	w2p_k( "python_mp", 40, 60, -40, -40, 40, 60, -40, -40, 700, 700 );
	w2p_k( "python_snub_mp", 40, 60, -40, -40, 40, 60, -40, -40, 1000, 1000 );
	w2p_k( "pythondw_mp", 60, 80, -40, -50, 0, 0, 0, 0, 1500, 0 );
	w2p_k( "pythonlh_mp", 60, 80, -40, -50, 0, 0, 0, 0, 1500, 0 );
	w2p_k( "rottweil72_mp", 85, 95, -45, 45, 85, 95, -45, 45, 1000, 1000 );
	w2p_k( "rpk_mp", 25, 50, -45, 45, 25, 50, -45, 45, 1700, 1700 );
	w2p_k( "skorpion_grip_extclip_mp", -20, 40, 40, -40, -20, 40, 40, -40, 1400, 1400 );
	w2p_k( "skorpion_grip_mp", -20, 40, 40, -40, -20, 40, 40, -40, 1400, 1400 );
	w2p_k( "skorpion_grip_rf_mp", -20, 40, 40, -40, -20, 40, 40, -40, 1400, 1400 );
	w2p_k( "skorpion_grip_silencer_mp", -20, 40, 40, -40, -20, 40, 40, -40, 1400, 1400 );
	w2p_k( "skorpion_mp", -20, 40, 40, -40, -20, 40, 40, -40, 1200, 1200 );
	w2p_k( "skorpiondw_mp", -20, 40, 40, -40, 0, 0, 0, 0, 1200, 0 );
	w2p_k( "skorpionlh_mp", -20, 40, 40, -40, 0, 0, 0, 0, 1200, 0 );
	w2p_k( "spas_mp", 95, 100, -75, -85, 95, 100, -75, -85, 1200, 1200 );
	w2p_k( "spectre_acog_grip_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_elbit_grip_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_grip_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_grip_rf_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_grip_silencer_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1500, 1500 );
	w2p_k( "spectre_reflex_grip_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "spectre_reflex_mp", -25, 45, -55, 55, -25, 45, -55, 55, 1750, 1750 );
	w2p_k( "stoner63_mp", 25, 50, 25, -45, 25, 50, 25, -45, 1600, 1600 );
	w2p_k( "uzi_acog_extclip_mp", -15, 35, 35, -35, -15, 35, 35, -35, 1300, 1300 );
	w2p_k( "uzi_acog_grip_mp", -15, 35, 35, -35, -15, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_elbit_grip_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_grip_extclip_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_grip_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_grip_rf_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_grip_silencer_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1300, 1300 );
	w2p_k( "uzi_reflex_grip_mp", 35, 35, 35, -35, 35, 35, 35, -35, 1500, 1500 );
	w2p_k( "uzi_reflex_silencer_mp", 35, 30, 35, -35, 35, 30, 35, -35, 1300, 1300 );
	w2p_k( "wa2000_acog_extclip_mp", 50, 60, -40, -40, 50, 60, -50, -60, 500, 500 );
	w2p_k( "wa2000_mp", 50, 60, -50, -60, 50, 60, -50, -60, 500, 500 );
	w2p_k( "wa2000_vzoom_extclip_mp", 50, 60, -40, -40, 50, 60, -50, -60, 500, 500 );
}

/*
	w2p: per-shot kick (pitch, yaw) in degrees from the weapon's own values, or undefined if unknown
*/
w2p_bot_file_kick( weap, ads )
{
	w2p_bot_kick_init();
	
	name = weap;
	
	if ( !isdefined( level.w2p_kickAdsP[ name ] ) )
	{
		toks = strtok( weap, "_" );
		
		if ( !toks.size )
		{
			return undefined;
		}
		
		name = toks[ 0 ] + "_mp";
		
		if ( !isdefined( level.w2p_kickAdsP[ name ] ) )
		{
			return undefined;
		}
	}
	
	if ( ads )
	{
		p = level.w2p_kickAdsP[ name ];
		y = level.w2p_kickAdsY[ name ];
		c = level.w2p_kickCenter[ name ][ 1 ];
	}
	else
	{
		p = level.w2p_kickHipP[ name ];
		y = level.w2p_kickHipY[ name ];
		c = level.w2p_kickCenter[ name ][ 0 ];
	}
	
	scale = getdvarfloat( "bots_w2p_kickscale" );
	
	if ( scale <= 0 )
	{
		scale = 0.04;
	}
	
	// z = the weapon's view kick center speed (how fast the kick settles back)
	return ( w2p_rand( p[ 0 ], p[ 1 ] ) * scale, w2p_rand( y[ 0 ], y[ 1 ] ) * scale, c );
}

/*
	w2p: random float between a and b in either order
*/
w2p_rand( a, b )
{
	if ( a > b )
	{
		tmp = a;
		a = b;
		b = tmp;
	}
	
	if ( b - a < 0.001 )
	{
		return a;
	}
	
	return randomfloatrange( a, b );
}

/*
	w2p: weapon ADS zoom table (adsZoomFov1), generated from the mod's weapon files.
	Attachment variants are only listed when their zoom differs from the base weapon.
*/
w2p_z( name, zoom )
{
	level.w2p_zoomFov[ name ] = zoom;
}

w2p_bot_zoom_init()
{
	if ( isdefined( level.w2p_zoomFov ) )
	{
		return;
	}
	
	level.w2p_zoomFov = [];
	
	w2p_z( "ak47_ir_dualclip_mp", 40 );
	w2p_z( "ak47_ir_extclip_mp", 40 );
	w2p_z( "ak47_ir_mp", 40 );
	w2p_z( "ak47_ir_silencer_mp", 40 );
	w2p_z( "ak47_mp", 50 );
	w2p_z( "ak74u_mp", 50 );
	w2p_z( "asp_mp", 65 );
	w2p_z( "aspdw_mp", 55 );
	w2p_z( "asplh_mp", 65 );
	w2p_z( "aug_ir_dualclip_mp", 40 );
	w2p_z( "aug_ir_extclip_mp", 40 );
	w2p_z( "aug_ir_mp", 40 );
	w2p_z( "aug_ir_silencer_mp", 40 );
	w2p_z( "aug_mp", 50 );
	w2p_z( "commando_ir_dualclip_mp", 40 );
	w2p_z( "commando_ir_extclip_mp", 40 );
	w2p_z( "commando_ir_mp", 40 );
	w2p_z( "commando_ir_silencer_mp", 40 );
	w2p_z( "commando_mp", 50 );
	w2p_z( "cz75_mp", 65 );
	w2p_z( "cz75dw_mp", 1 );
	w2p_z( "cz75lh_mp", 1 );
	w2p_z( "dragunov_acog_extclip_mp", 15 );
	w2p_z( "dragunov_acog_mp", 15 );
	w2p_z( "dragunov_acog_silencer_mp", 15 );
	w2p_z( "dragunov_mp", 30 );
	w2p_z( "dragunov_vzoom_extclip_mp", 10 );
	w2p_z( "dragunov_vzoom_mp", 10 );
	w2p_z( "dragunov_vzoom_silencer_mp", 10 );
	w2p_z( "enfield_ir_dualclip_mp", 40 );
	w2p_z( "enfield_ir_extclip_mp", 40 );
	w2p_z( "enfield_ir_mp", 40 );
	w2p_z( "enfield_ir_silencer_mp", 40 );
	w2p_z( "enfield_mp", 50 );
	w2p_z( "famas_ir_dualclip_mp", 40 );
	w2p_z( "famas_ir_extclip_mp", 40 );
	w2p_z( "famas_ir_mp", 40 );
	w2p_z( "famas_ir_silencer_mp", 40 );
	w2p_z( "famas_mp", 50 );
	w2p_z( "fnfal_ir_dualclip_mp", 40 );
	w2p_z( "fnfal_ir_extclip_mp", 40 );
	w2p_z( "fnfal_ir_mp", 40 );
	w2p_z( "fnfal_ir_silencer_mp", 40 );
	w2p_z( "fnfal_mp", 50 );
	w2p_z( "g11_lps_mp", 30 );
	w2p_z( "g11_mp", 50 );
	w2p_z( "g11_vzoom_mp", 10 );
	w2p_z( "galil_ir_dualclip_mp", 40 );
	w2p_z( "galil_ir_extclip_mp", 40 );
	w2p_z( "galil_ir_mp", 40 );
	w2p_z( "galil_ir_silencer_mp", 40 );
	w2p_z( "galil_mp", 50 );
	w2p_z( "hk21_ir_extclip_mp", 40 );
	w2p_z( "hk21_ir_mp", 40 );
	w2p_z( "hk21_mp", 50 );
	w2p_z( "hs10_mp", 50 );
	w2p_z( "hs10dw_mp", 50 );
	w2p_z( "hs10lh_mp", 50 );
	w2p_z( "ithaca_mp", 55 );
	w2p_z( "kiparis_mp", 50 );
	w2p_z( "kiparisdw_mp", 55 );
	w2p_z( "kiparislh_mp", 55 );
	w2p_z( "l96a1_mp", 15 );
	w2p_z( "l96a1_vzoom_extclip_mp", 10 );
	w2p_z( "l96a1_vzoom_mp", 10 );
	w2p_z( "l96a1_vzoom_silencer_mp", 10 );
	w2p_z( "m14_ir_extclip_mp", 40 );
	w2p_z( "m14_ir_grip_mp", 40 );
	w2p_z( "m14_ir_mp", 40 );
	w2p_z( "m14_ir_silencer_mp", 40 );
	w2p_z( "m14_mp", 50 );
	w2p_z( "m16_ir_dualclip_mp", 40 );
	w2p_z( "m16_ir_extclip_mp", 40 );
	w2p_z( "m16_ir_mp", 40 );
	w2p_z( "m16_ir_silencer_mp", 40 );
	w2p_z( "m16_mp", 50 );
	w2p_z( "m1911_mp", 65 );
	w2p_z( "m1911dw_mp", 55 );
	w2p_z( "m1911lh_mp", 65 );
	w2p_z( "m60_ir_extclip_mp", 40 );
	w2p_z( "m60_ir_grip_mp", 40 );
	w2p_z( "m60_ir_mp", 40 );
	w2p_z( "m60_mp", 50 );
	w2p_z( "mac11_mp", 55 );
	w2p_z( "mac11dw_mp", 1 );
	w2p_z( "mac11lh_mp", 1 );
	w2p_z( "makarov_mp", 65 );
	w2p_z( "makarovdw_mp", 55 );
	w2p_z( "makarovlh_mp", 65 );
	w2p_z( "minigun_mp", 65 );
	w2p_z( "mk_ak47_mp", 55 );
	w2p_z( "mk_aug_mp", 55 );
	w2p_z( "mk_commando_mp", 1 );
	w2p_z( "mk_enfield_mp", 55 );
	w2p_z( "mk_famas_mp", 55 );
	w2p_z( "mk_fnfal_mp", 55 );
	w2p_z( "mk_galil_mp", 55 );
	w2p_z( "mk_m14_mp", 55 );
	w2p_z( "mk_m16_mp", 55 );
	w2p_z( "mp5k_mp", 50 );
	w2p_z( "mpl_mp", 50 );
	w2p_z( "pm63_mp", 55 );
	w2p_z( "pm63dw_mp", 1 );
	w2p_z( "pm63lh_mp", 1 );
	w2p_z( "psg1_mp", 15 );
	w2p_z( "psg1_vzoom_extclip_mp", 10 );
	w2p_z( "psg1_vzoom_mp", 10 );
	w2p_z( "psg1_vzoom_silencer_mp", 10 );
	w2p_z( "python_mp", 65 );
	w2p_z( "pythondw_mp", 55 );
	w2p_z( "pythonlh_mp", 65 );
	w2p_z( "rottweil72_mp", 50 );
	w2p_z( "rpk_ir_dualclip_mp", 40 );
	w2p_z( "rpk_ir_extclip_mp", 40 );
	w2p_z( "rpk_ir_mp", 40 );
	w2p_z( "rpk_mp", 50 );
	w2p_z( "skorpion_mp", 55 );
	w2p_z( "skorpiondw_mp", 1 );
	w2p_z( "skorpionlh_mp", 1 );
	w2p_z( "spas_mp", 50 );
	w2p_z( "spectre_mp", 50 );
	w2p_z( "stoner63_ir_extclip_mp", 40 );
	w2p_z( "stoner63_ir_mp", 40 );
	w2p_z( "stoner63_mp", 50 );
	w2p_z( "uzi_mp", 50 );
	w2p_z( "wa2000_acog_extclip_mp", 40 );
	w2p_z( "wa2000_acog_mp", 40 );
	w2p_z( "wa2000_acog_silencer_mp", 40 );
	w2p_z( "wa2000_mp", 20 );
	w2p_z( "wa2000_vzoom_extclip_mp", 10 );
	w2p_z( "wa2000_vzoom_mp", 10 );
	w2p_z( "wa2000_vzoom_silencer_mp", 10 );
}

/*
	w2p: how wide (degrees) a bot can notice new enemies with this weapon.
	Based on the weapon's ADS zoom, so scoped snipers get tunnel vision.
*/
w2p_bot_weapon_fov( weap )
{
	full = getdvarfloat( "sv_botFov" );
	
	if ( full <= 0 )
	{
		full = 100;
	}
	
	w2p_bot_zoom_init();
	
	zoom = undefined;
	
	if ( isdefined( level.w2p_zoomFov[ weap ] ) )
	{
		zoom = level.w2p_zoomFov[ weap ];
	}
	else
	{
		toks = strtok( weap, "_" );
		
		if ( toks.size && isdefined( level.w2p_zoomFov[ toks[ 0 ] + "_mp" ] ) )
		{
			zoom = level.w2p_zoomFov[ toks[ 0 ] + "_mp" ];
		}
	}
	
	// unknown weapon, or one with no real ADS (dual wield): no restriction
	if ( !isdefined( zoom ) || zoom < 5 )
	{
		return 180;
	}
	
	if ( getdvar( "bots_w2p_scopefov" ) == "" )
	{
		setdvar( "bots_w2p_scopefov", 2.5 );
	}
	
	fov = zoom * getdvarfloat( "bots_w2p_scopefov" );
	
	if ( fov < 35 )
	{
		fov = 35;
	}
	
	// only scoped weapons are restricted; anything as wide as the normal field of view
	// is left entirely to the game
	if ( fov >= full )
	{
		return 180;
	}
	
	return fov;
}

/*
	w2p: is the target inside the bot's weapon-based field of view
*/
w2p_bot_in_weapon_fov( target )
{
	if ( getdvar( "bots_w2p_scopefov" ) == "0" )
	{
		return true;
	}
	
	fov = self w2p_bot_weapon_fov( self getcurrentweapon() );
	
	if ( fov >= 179 )
	{
		return true;
	}
	
	return getConeDot( target geteye(), self geteye(), self getplayerangles() ) >= cos( fov / 2 );
}

/*
	w2p: bots sometimes pull a grenade out and keep holding it. If a bot has held a
	grenade for too long without throwing, force the button released so it throws.
	bots_w2p_nadehold = max seconds to hold (default 1).
*/
w2p_bot_nade_release()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );
	
	if ( getdvar( "bots_w2p_nadehold" ) == "" )
	{
		setdvar( "bots_w2p_nadehold", 1 );
	}
	
	for ( ;; )
	{
		self waittill( "grenade_pullback", weap );
		
		maxHold = getdvarfloat( "bots_w2p_nadehold" );
		
		if ( maxHold <= 0 )
		{
			continue;
		}
		
		ret = self waittill_any_timeout( maxHold, "grenade_fire" );
		
		if ( ret != "timeout" )
		{
			continue;
		}
		
		button = "frag";
		
		if ( isdefined( weap ) && ( weap == "flash_grenade_mp" || weap == "concussion_grenade_mp" || weap == "tabun_gas_mp" || weap == "willy_pete_mp" || weap == "nightingale_mp" ) )
		{
			button = "smoke";
		}
		
		// let go of the grenade button so it gets thrown
		self BotBuiltinButtonOverride( "-" + button );
		wait 0.15;
		self BotBuiltinButtonOverride( "~" + button );
	}
}

/*
	w2p: should the bot shoot instead of throwing a grenade at this target?
	Yes when it has a clear shot inside its gun's range, unless enemies are bunched up.
*/
w2p_bot_should_shoot( threat, canSee )
{
	if ( !canSee )
	{
		return false;
	}
	
	weap = self getcurrentweapon();
	
	if ( weap == "none" || w2p_bot_is_launcher( weap ) || !self getammocount( weap ) )
	{
		return false;
	}
	
	range = 2500;
	
	switch ( weaponclass( weap ) )
	{
		case "spread":
			range = 450;
			break;
			
		case "pistol":
			range = 900;
			break;
			
		case "smg":
			range = 1300;
			break;
	}
	
	if ( distancesquared( self.origin, threat.origin ) > range * range )
	{
		return false;
	}
	
	// a group is still worth a grenade
	near = 0;
	players = get_players();
	
	for ( i = 0; i < players.size; i++ )
	{
		if ( players[ i ] == threat || !self w2p_bot_is_enemy( players[ i ] ) )
		{
			continue;
		}
		
		if ( distancesquared( players[ i ].origin, threat.origin ) < 200 * 200 )
		{
			near++;
		}
	}
	
	return ( near < 1 );
}

/*
	w2p: hold the grenade buttons released (block) or give them back
*/
w2p_bot_set_nade_block( block )
{
	if ( !isdefined( self.w2p_nadeBlocked ) )
	{
		self.w2p_nadeBlocked = false;
	}
	
	if ( block == self.w2p_nadeBlocked )
	{
		return;
	}
	
	self.w2p_nadeBlocked = block;
	
	if ( block )
	{
		self BotBuiltinButtonOverride( "-frag" );
		self BotBuiltinButtonOverride( "-smoke" );
	}
	else
	{
		self BotBuiltinButtonOverride( "~frag" );
		self BotBuiltinButtonOverride( "~smoke" );
	}
}
