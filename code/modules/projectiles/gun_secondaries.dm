/// A secondary owns its ammunition. The rifle owns the selector and authorizes each shot.
/obj/item/gun
	/// Only these guns may provide a secondary fire mode. They have no trigger when detached.
	var/secondary_only = FALSE

/obj/item/gun/projectile
	var/obj/item/gun/secondary_weapon
	var/datum/firemode/secondary_mode
	var/use_secondary = FALSE

/obj/item/gun/launcher/grenade/underslung/attachment_overlay()
	return image(icon, icon_state = "grenade_a", pixel_x = -19, pixel_y = -17)

/obj/item/gun/on_attachment_installed(obj/item/gun/projectile/host)
	if(!secondary_only)
		return ..()
	host.secondary_weapon = src
	host.secondary_mode = new(host, list(
		mode_name = name,
		use_secondary = TRUE,
		can_autofire = FALSE,
		burst = 1,
		fire_delay = fire_delay,
		button_icon_state = istype(src, /obj/item/gun/launcher/grenade) ? "mode_grenade" : "mode_semi",
	))
	host.firemodes += host.secondary_mode
	host.update_gun_actions()

/obj/item/gun/on_attachment_removed(obj/item/gun/projectile/host)
	if(!secondary_only || host.secondary_weapon != src)
		return ..()
	// The added mode is always last. Unapply it before invalidating the selection.
	if(host.use_secondary)
		host.switch_firemodes()
	host.firemodes -= host.secondary_mode
	QDEL_NULL(host.secondary_mode)
	host.secondary_weapon = null
	host.update_gun_actions()

/obj/item/gun/projectile/process_fire(atom/target, mob/living/user, clickparams, pointblank = FALSE, reflex = FALSE, accuracy_decrease = 0, is_offhand = FALSE, atom/controller)
	if(!use_secondary)
		return ..()
	var/obj/item/gun/weapon = secondary_weapon
	if(QDELETED(weapon) || weapon.loc != src || !user?.is_holding(src))
		return FALSE
	// fire_gun has already checked the host's pin, safety, delay and operator.
	. = weapon.process_fire(target, user, clickparams, pointblank, reflex, accuracy_decrease, is_offhand = TRUE)
	if(!QDELETED(src) && !QDELETED(weapon) && weapon == secondary_weapon && use_secondary && !weapon.get_ammo())
		switch_firemodes()

/obj/item/gun/proc/accepts_secondary_ammo(obj/item/round)
	return FALSE

/obj/item/gun/launcher/grenade/underslung/accepts_secondary_ammo(obj/item/round)
	return istype(round, /obj/item/grenade)

/obj/item/gun/projectile/underslung
	name = "underbarrel shotgun"
	desc = "A three-shot secondary barrel. Load individual 12-gauge shells and select the shotgun with the rifle's fire selector."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "masterkey"
	contained_sprite = FALSE
	item_state = "shotgun"
	secondary_only = TRUE
	can_ammo_display = FALSE
	has_safety = FALSE
	needspin = FALSE
	load_method = SINGLE_CASING
	caliber = "shotgun"
	max_shells = 3
	fire_delay = 10
	fire_sound = 'sound/weapons/gunshot/gunshot_shotgun2.ogg'

/obj/item/gun/projectile/underslung/attachment_overlay()
	return image(icon, icon_state = "masterkey_a", pixel_x = -19, pixel_y = -18)

/obj/item/gun/projectile/underslung/flare/attachment_overlay()
	return image(icon, icon_state = "flare_a", pixel_x = -19, pixel_y = -17)

/obj/item/gun/projectile/underslung/accepts_secondary_ammo(obj/item/round)
	return istype(round, /obj/item/ammo_casing/shotgun)

/obj/item/gun/projectile/underslung/flare
	name = "underbarrel flare launcher"
	desc = "A single-shot signal launcher for 12-gauge illumination shells. Use the rifle's fire selector to launch a flare."
	icon_state = "flare"
	item_state = "grenadelauncher"
	max_shells = 1

/obj/item/gun/projectile/underslung/flare/accepts_secondary_ammo(obj/item/round)
	return istype(round, /obj/item/ammo_casing/shotgun/flash)

/obj/item/gun/projectile/underslung/load_ammo(obj/item/round, mob/user)
	if(!accepts_secondary_ammo(round) || !user.is_holding(round) || !user.canUnEquip(round))
		return
	return ..()
