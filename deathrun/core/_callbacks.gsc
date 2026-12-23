#include sr\sys\_events;
#include sr\utils\_common;

playerConnect()
{
	self endon("connect");
	self endon("disconnect");
	level notify("connected", self);

	self.enable3DWaypoints = true;
	self.enableDeathIcons = true;
	self.classType = undefined;
	self.selectedClass = false;
	self.teamKill = false;
	self.hidden = false;

	self.sr_mode = self deathrun\core\_run::getMode();
	self.sr_way = "normal_0";
	self.run = 0;

	if (game["state"] == "end")
		return;

	if (!self isFirstConnection())
	{
		self.score = self.pers["score"];
		self.kills = self.pers["kills"];
		self.assists = self.pers["assists"];
		self.deaths = self.pers["deaths"];

		self sr\core\_teams::setTeam("allies");
		return;
	}
	self.pers["score"] = 0;
	self.pers["kills"] = 0;
	self.pers["deaths"] = 0;
	self.pers["assists"] = 0;
	self.pers["lifes"] = 0;
	self.pers["headshots"] = 0;
	self.pers["knifes"] = 0;
	self.pers["activator"] = 0;
	self.pers["isDog"] = false;

	self openMenu("main_mp");
	self thread serverDvars();
}

playerDisconnect()
{
	level notify("disconnected", self);
	self cleanUp();
}

playerLastStand(eInflictor, attacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, psOffsetTime, deathAnimDuration)
{
	self suicide();
}

playerDamage(eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime)
{
	if (self.sessionteam == "spectator" || game["state"] == "end")
		return;

	level notify("player_damage", self, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime);

	if (isPlayer(eAttacker) && self sameTeam(eAttacker) && !eAttacker.teamKill)
		return;
	if (isPlayer(eAttacker) && sMeansOfDeath == "MOD_MELEE" && isWallbang(eAttacker, self))
		return;
	if (isPlayer(eAttacker) && sMeansOfDeath == "MOD_PROJECTILE" && isWallbang(eAttacker, self))
		return;
	if (isPlayer(eAttacker) && !self sameTeam(eAttacker) && isDefined(eAttacker.ghost))
		return;
	if (sMeansOfDeath == "MOD_FALLING" && (self isQ3() || self isCS()))
		return;
	if (self isAxis() && sMeansOfDeath == "MOD_FALLING" && !level.finishedMap)
		return;

	if (isPlayer(eAttacker) && eAttacker != self)
	{
		eAttacker maps\mp\gametypes\_weapons::checkHit(sWeapon);
		eAttacker iPrintln("You hit " + self.name + " ^7for ^2" + iDamage + " ^7damage.");
		self iPrintln(eAttacker.name + " ^7hit you for ^2" + iDamage + " ^7damage.");
	}
	iDFlags |= level.iDFLAGS_NO_KNOCKBACK;

	self doPlayerDamage(eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime);
}

playerKilled(eInflictor, attacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, psOffsetTime, deathAnimDuration)
{
	self notify("killed_player");
	self notify("death");

	if (self.sessionteam == "spectator" || game["state"] == "end")
		return;

	level notify("player_killed", self, eInflictor, attacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, psOffsetTime, deathAnimDuration);

	if (sHitLoc == "head" && sMeansOfDeath != "MOD_MELEE")
		sMeansOfDeath = "MOD_HEAD_SHOT";

	if (self isDemo())
	{
		self thread eventSpectateDeath();
		return;
	}

	self cleanUp();
	self thread ragdoll(sHitLoc, vDir, sWeapon, eInflictor, sMeansOfDeath, deathAnimDuration);

	if (level.freeRun)
	{
		self eventSpawn();
		return;
	}
	self thread eventSpectateDeath();

	if (isDefined(level.activ) && level.activ == self)
	{
		level.activatorKilled = true;
		if (isPlayer(attacker) && attacker != self)
		{
			text = attacker.name + " ^7killed Activator";
			thread braxi\_mod::drawInformation(800, 0.8, 1, text);
			thread braxi\_mod::drawInformation(800, 0.8, -1, text);
		}
	}
	if (self isAxis() && !level.activatorKilled)
		return;

	deaths = self maps\mp\gametypes\_persistence::statGet("DEATHS");
	self maps\mp\gametypes\_persistence::statSet("DEATHS", deaths + 1);
	self.deaths++;
	self.pers["deaths"]++;
	obituary(self, attacker, sWeapon, sMeansOfDeath);

	if (game["state"] == "playing" && (level.activatorKilled || getPlayingPlayers().size <= 1))
		self thread sr\core\_killcam::start(4, 8, eInflictor, attacker, sWeapon);
	if (isPlayer(attacker) && attacker isAxis())
		self thread deathrun\core\_game::dropWeapon();
	if (!isPlayer(attacker) || attacker == self)
		return;

	attacker.kills++;
	attacker.pers["kills"]++;
	sr\core\_rank::processXpReward(sMeansOfDeath, attacker, self);

	if (attacker isAllies())
		attacker deathrun\core\_game::giveLife();
}

playerSpawn()
{
	if (game["state"] == "end")
		return;

	level notify("jumper", self);
	self cleanUp();

	self sr\core\_teams::setHealth();
	self sr\api\_player::setAntiElevator(false);
	self detachAll();

	knife = self sr\core\_inventory::getEquipped("knife");
	weapon = self sr\core\_inventory::getEquipped("weapon");
	self.pers["weapon"] = weapon["item"];
	self.pers["weapon_skin"] = weapon["finish"];
	self.pers["knife"] = "knife_mp";
	self.pers["knife_skin"] = 0;
	if (isDefined(knife))
	{
		self.pers["knife"] = knife["item"];
		self.pers["knife_skin"] = knife["finish"];
	}
	self.pers["character"] = self sr\core\_inventory::getEquipped("character")["model"];
	self.pers["glove"] = self sr\core\_inventory::getEquipped("glove")["model"];

	self setModel(self.pers["character"]);
	self setViewModel(self.pers["glove"]);

	if (self isAxis())
	{
		self.pers["weapon"] = "tomahawk_mp";
		self.pers["weapon_skin"] = 0;
		self.playerSpawn = level.spawn["activator"];
	}

	self spawnPlayer();
	self.ghost = undefined;

	if (self.settings["player_knife"])
	{
		self giveWeapon(self.pers["knife"], self.pers["knife_skin"]);
		self setSpawnWeapon(self.pers["knife"]);
		self giveMaxAmmo(self.pers["knife"]);
	}
	else
	{
		self giveWeapon(self.pers["knife"], self.pers["knife_skin"]);
		self giveWeapon(self.pers["weapon"], self.pers["weapon_skin"]);
		self setSpawnWeapon(self.pers["weapon"]);
		self giveMaxAmmo(self.pers["weapon"]);
	}
	if (game["state"] == "readyup")
		self linkTo(level.tempEntity);
	if (self getStat(988))
		self setClientDvar("cg_thirdperson", 1);

	self setActionSlot(2, "weapon", "hind_FFAR_mp");
	self setActionSlot(3, "weapon", "claymore_mp");
	self setActionSlot(4, "weapon", "cobra_FFAR_mp");

	self giveWeapon("claymore_mp");
	if (!level.freeRun)
		self giveWeapon("cobra_FFAR_mp");
	if (self deathrun\core\_rtd::canRTD())
		self giveWeapon("hind_FFAR_mp");

	self deathrun\core\_run::start();

	self notify("spawned_player");
	level notify("player_spawn", self);
}

playerSpectator()
{
	self endon("disconnect");
	self cleanUp();
	level notify("player_spectator", self);
}

eventSpectateDeath()
{
	self endon("death");
	self endon("disconnect");

	wait 0.05;
	if (self isPlaying())
		return;

	self eventSpectator();
}

serverDvars()
{
	self endon("disconnect");

	wait 3;
	self setClientDvars(
		"ui_3dwaypointtext", "1",
		"ui_deathicontext", "1",
		"cl_maxpackets", 125,
		"rate", 100000,
		"ip", getDvar("net_ip"),
		"port", getDvar("net_port")
	);
	wait 0.05;
	self setClientDvars(
		"show_hud", "true",
		"hud_enable", 1,
		"cg_drawSpectatorMessages", 1,
		"player_sprintTime", 4,
		"ui_hud_hardcore", 1,
		"ui_uav_client", 0
	);
	wait 0.05;
	self setClientDvars(
		"cef_url", fmt("https://sr-speedrun.com/media/%s", level.dvar["seed"])
	);
}
