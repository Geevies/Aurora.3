// Included by the historical Auto-Wiki gun generator for its text export.
/datum/autowiki/guns/proc/describe_projectiles(obj/item/gun/gun)
	var/list/entries = list()
	if(istype(gun, /obj/item/gun/bang))
		return include_template("Autowiki/ProjectileStats", list("loadout" = "Flag prop", "name" = "Flag", "damage" = 0))
	else if(istype(gun, /obj/item/gun/custom_ka))
		var/obj/item/gun/custom_ka/kinetic = gun
		var/obj/projectile/shot = kinetic.installed_barrel?.projectile_type
		if(ispath(shot, /obj/projectile/kinetic))
			return include_template("Autowiki/ProjectileStats", list(
				"loadout" = "Installed parts at low pressure",
				"name" = escape_value(initial(shot.name)),
				"damage" = kinetic.damage_increase,
				"damage_type" = escape_value(initial(shot.damage_type)),
			))
		if(ispath(shot, /obj/projectile/beam))
			return projectile_stats(shot, "Installed parts", FALSE, kinetic.damage_increase)
		return include_template("Autowiki/ProjectileStats", list("loadout" = "Barrel-dependent", "name" = "Fitted barrel", "damage" = "Variable"))
	else if(istype(gun, /obj/item/gun/launcher))
		return include_template("Autowiki/ProjectileStats", list("loadout" = "Payload-dependent", "name" = "Loaded payload", "damage" = "Variable"))
	else if(istype(gun, /obj/item/gun/energy))
		var/obj/item/gun/energy/energy = gun
		var/mutable_damage = istype(gun, /obj/item/gun/energy/laser/prototype)
		var/has_projectile_modes = FALSE
		for(var/datum/firemode/mode in gun.firemodes)
			if("projectile_type" in mode.settings)
				has_projectile_modes = TRUE
				break
		if(has_projectile_modes)
			for(var/datum/firemode/mode in gun.firemodes)
				var/obj/projectile/shot = mode.settings["projectile_type"] || energy.projectile_type
				var/prefix = "Mode"
				if(shot == energy.projectile_type)
					prefix = "Default mode"
				entries += projectile_stats(shot, "[prefix]: [mode.name]", mutable_damage)
		else
			entries += projectile_stats(energy.projectile_type, "Default projectile", mutable_damage)
	else if(istype(gun, /obj/item/gun/projectile))
		var/obj/item/gun/projectile/ballistic = gun
		var/obj/item/ammo_casing/loaded_round = ballistic.chambered
		if(!loaded_round && length(ballistic.loaded))
			loaded_round = ballistic.loaded[1]
		if(!loaded_round && length(ballistic.ammo_magazine?.stored_ammo))
			loaded_round = ballistic.ammo_magazine.stored_ammo[1]
		if(loaded_round?.BB)
			entries += projectile_stats(loaded_round.BB.type, "Default load")
		var/list/magazines = ballistic.allowed_magazines || list()
		for(var/obj/item/ammo_magazine/magazine_type as anything in magazines)
			if(initial(magazine_type.autowiki_skip) || !(ballistic.load_method & initial(magazine_type.mag_type)) || ballistic.caliber != initial(magazine_type.caliber))
				continue
			var/obj/item/ammo_casing/mag_round = initial(magazine_type.ammo_type)
			if(!mag_round)
				continue
			entries += projectile_stats(initial(mag_round.projectile_type), "Magazine: [initial(magazine_type.name)]")
		if(ballistic.load_method & SINGLE_CASING)
			for(var/obj/item/ammo_casing/casing as anything in subtypesof(/obj/item/ammo_casing))
				if(initial(casing.autowiki_skip) || initial(casing.caliber) != ballistic.caliber)
					continue
				entries += projectile_stats(initial(casing.projectile_type), "Casing: [initial(casing.name)]")
	return entries.Join("")

/datum/autowiki/guns/proc/projectile_stats(obj/projectile/shot, label, mutable_damage = FALSE, damage_override = null)
	if(!ispath(shot, /obj/projectile))
		return ""
	var/damage = initial(shot.nodamage) ? 0 : initial(shot.damage)
	if(!isnull(damage_override))
		damage = damage_override
	return include_template("Autowiki/ProjectileStats", list(
		"loadout" = escape_value(label),
		"name" = escape_value(initial(shot.name)),
		"damage" = mutable_damage ? "Variable" : damage,
		"damage_type" = escape_value(initial(shot.damage_type)),
		"ap" = initial(shot.armor_penetration),
	))
