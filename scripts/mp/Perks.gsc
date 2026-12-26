
#include common_scripts\utility;
#include maps\mp\_utility;

init()
{
    level thread onPlayerConnect();
    level thread PerkTuning();
}

PerkTuning()
{
    // Flak Jacket Pro: fire damage reduced by 75% (was 95%)
    // Hardened Pro: +75% bullet damage to killstreaks (was 40%)
    // _class.gsc reads these at load, so set them now and again once loading is done
    for (i = 0; i < 2; i++)
    {
        setDvar("perk_fireproof", 75);
        setDvar("perk_armorpiercing", 75);
        level.cac_fireproof_data = 75;
        level.cac_armorpiercing_data = 0.75;
        wait 0.05;
    }
}

onPlayerConnect()
{
    for (;;)
    {
        level waittill("connected", player);
		player thread OnPlayerSpawned();
		player thread Scout();
		player thread KiparisBurst();
		player thread Smoke();
		player thread Gas();
		player thread ProneAdsBreak();
	}
}

OnPlayerSpawned()
{
    self endon("disconnect");

	for (;;)
    {
		self waittill("spawned_player");
		wait 0.05;
		
		
		///Perk 1///
		
		//Cold Blooded (Was Ghost)
		if (self hasPerk("specialty_gpsjammer") && self hasPerk("specialty_nottargetedbyai"))
		{
			self unsetPerk("specialty_gpsjammer");
		}
		else if (self hasPerk("specialty_gpsjammer"))
			{
				self unsetPerk("specialty_gpsjammer");
				self setPerk("specialty_nottargetedbyai");
			}	
			
		//Ghost (Was LightWeight)	
		else if (self hasPerk("specialty_movefaster") && self hasPerk("specialty_fallheight"))
			{
				self unsetPerk("specialty_movefaster");
				self setPerk("specialty_gpsjammer");
				self unsetPerk("specialty_fallheight");
				self setPerk("specialty_nomotionsensor");
			}
		else 
		{	
			if (self hasPerk("specialty_movefaster"))
				{
				self unsetPerk("specialty_movefaster");
				self setPerk("specialty_gpsjammer");
				}
		}
		
		///Perk 2///
		
		
		//Scout Pro
		if (self hasPerk("specialty_fastweaponswitch"))
			{
			self setPerk("specialty_delayexplosive");
			self setClientDvar("perk_delayExplosiveTime", "1.5");
			}	
		
		///Perk 3///
		
		//Marathon
		if (self hasPerk("specialty_longersprint"))
		{
			self unsetPerk("specialty_longersprint");
			self setPerk("specialty_movefaster");
		}
		
		//Ninja Pro
		else if (self hasPerk("specialty_loudenemies"))
		{
			self unsetPerk("specialty_loudenemies");
			self setPerk("specialty_fallheight");
		}
		
		//Awareness (Was Last Stand)
		else if (self hasPerk("specialty_pistoldeath") && self hasPerk("specialty_finalstand"))
		{
			self unsetPerk("specialty_pistoldeath");
			self setPerk("specialty_loudenemies");
			self unsetPerk("specialty_finalstand");
			self setPerk("specialty_detectexplosive");		
		}
		else if (self hasPerk("specialty_pistoldeath"))
		{
			self unsetPerk("specialty_pistoldeath");
			self setPerk("specialty_loudenemies");		
		}	
		//Hacker
		else if (self hasPerk("specialty_showenemyequipment") && self hasPerk("specialty_gpsjammer"))
		{
			self unsetPerk("specialty_detectexplosive");
			self unsetPerk("specialty_nomotionsensor");
		}
		else if (self hasPerk("specialty_showenemyequipment") && self hasPerk("specialty_nomotionsensor"))
			{
				self unsetPerk("specialty_detectexplosive");
				self unsetPerk("specialty_nomotionsensor");
			}
		else 
		{
			if (self hasPerk("specialty_showenemyequipment"))
			{
				self unsetPerk("specialty_detectexplosive");
			}
		}			
	}	
}
	
Scout()
{
	self endon("disconnect");

	while(true)
	{
		if (self hasPerk("specialty_holdbreath"))
		{
			currentWeapon = self getCurrentWeapon();
			weaponClass = maps\mp\gametypes\_missions::getWeaponClass( currentWeapon );

			if (self playerADS() == 1.0)
			{
				if (weaponClass == "weapon_sniper" || weaponClass == "weapon_pistol")
				{
					self setMoveSpeedScale( 1 );
				}
				else if (weaponClass == "weapon_smg" || currentWeapon == "ithaca_mp" || currentWeapon == "ithaca_grip_mp")
				{
					self setMoveSpeedScale( 1.25 );
				}
				else
				{
					self setMoveSpeedScale( 2 );
				}
			}
			else
			{
				self setMoveSpeedScale( 1 );
			}
		}

		wait 0.05;
	}
}

KiparisBurst()
{
	self endon("disconnect");
		
	for(;;)
	{
		
	self waittill("weapon_change", newWeapon);
	wait 0.05;	
	CurrentWeapon = self getCurrentWeapon();
	weaponClass = maps\mp\gametypes\_missions::getWeaponClass( CurrentWeapon );

		if (CurrentWeapon == "kiparisdw_mp" && CurrentWeapon == "kiparisdw_mp")	
		{
		self setClientDvar("player_burstFireCooldown", "0.0");
		}
			
		else if (WeaponClass( CurrentWeapon ) == "smg" || WeaponClass( CurrentWeapon ) == "rifle" )	
		{
		self setClientDvar("player_burstFireCooldown", "0.1");
		}
		else
		{
			self setClientDvar("player_burstFireCooldown", "0.2");
		}	
	}
		
}

Smoke()
{
	self endon("disconnect");
	self thread bonusGrenade( "willy_pete_mp" );
}

Gas()
{
	self endon("disconnect");
	self thread bonusGrenade( "tabun_gas_mp" );
}

bonusGrenade( weapon )
{
	self endon("disconnect");
	
	for(;;)
	{
		event = self waittill_any_return( "spawned_player", "changed_class" );
		
		// a class change only re-gives the loadout during prematch;
		// mid-life it just queues the class for the next spawn
		if ( event == "changed_class" && !( IsDefined( level.inPrematchPeriod ) && level.inPrematchPeriod ) )
			continue;
		
		wait 0.05;
		
		if ( !IsAlive( self ) )
			continue;
		
		if ( self hasWeapon( weapon ) )
		{
			current_ammo = self getWeaponAmmoStock( weapon );
			self SetWeaponAmmoStock( weapon, current_ammo + 1 );
		}
	}
}

// Going from crouch to prone knocks you out of ADS
ProneAdsBreak()
{
	self endon("disconnect");

	lastStance = "stand";

	for (;;)
	{
		wait 0.05;

		if (!isAlive(self))
		{
			lastStance = "stand";
			continue;
		}

		stance = self getStance();

		if (stance == "prone" && lastStance == "crouch" && self playerADS() > 0)
			self thread ProneAdsBreakDo();

		lastStance = stance;
	}
}

ProneAdsBreakDo()
{
	self endon("disconnect");
	self notify("prone_ads_break");
	self endon("prone_ads_break");

	self allowAds(false);
	wait 0.5; // roughly the time it takes to finish going prone
	self allowAds(true);
}
