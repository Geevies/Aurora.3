/// Convenience parent only. Existing item types can implement attachment_signals() directly.
ABSTRACT_TYPE(/obj/item/attachment)
	w_class = WEIGHT_CLASS_SMALL
	drop_sound = 'sound/items/drop/component.ogg'
	pickup_sound = 'sound/items/pickup/component.ogg'
	/// Optional mounted art, independent of the loose item's icon and HUD button.
	var/mounted_icon
	var/mounted_state
	var/mounted_active_state

/obj/item/attachment/proc/mounted_sprite(active)
	var/state = (active && mounted_active_state) ? mounted_active_state : mounted_state
	if(state)
		return image(icon = mounted_icon || icon, icon_state = state)

/obj/item/attachment/shock_coil
	name = "shock coil"
	desc = "A capacitor and a coil of exposed wire. It discharges on contact and needs a moment to recharge."
	icon = 'icons/obj/items.dmi'
	icon_state = "shock_kit"
	var/shock_damage = 10
	var/recharge_time = 4 SECONDS
	var/ready_at = 0

/obj/item/attachment/shock_coil/attachment_overlay()
	var/image/coil = image(icon = 'icons/obj/weapons.dmi', icon_state = "wiredrod_cable")
	coil.appearance_flags |= RESET_COLOR
	coil.color = "#67DFFF"
	return coil

/obj/item/attachment/shock_coil/attachment_signals()
	return list(COMSIG_ITEM_MELEE_HIT = PROC_REF(discharge))

/obj/item/attachment/shock_coil/proc/discharge(obj/item/source, mob/living/victim, mob/living/user, hit_zone)
	SIGNAL_HANDLER
	if(loc != source || world.time < ready_at || !iscarbon(victim))
		return
	ready_at = world.time + recharge_time
	var/mob/living/carbon/target = victim
	target.electrocute_act(shock_damage, source, def_zone = hit_zone)

/obj/item/attachment/ammo_alarm
	name = "ammunition alarm"
	desc = "A slide-mounted sensor. It beeps after the last shot and replaces the empty trigger click with a warning tone."
	icon = 'icons/obj/assemblies.dmi'
	icon_state = "device"

/obj/item/attachment/ammo_alarm/attachment_signals()
	return list(
		COMSIG_GUN_EMPTY = PROC_REF(on_empty),
		COMSIG_GUN_DRY_FIRE = PROC_REF(on_dry_fire),
		COMSIG_GUN_RELOADED = PROC_REF(on_reload),
	)

/obj/item/attachment/ammo_alarm/proc/on_empty(obj/item/gun/source, mob/user, atom/controller)
	SIGNAL_HANDLER
	playsound(source, 'sound/machines/twobeep.ogg', 30, FALSE)
	if(user)
		source.balloon_alert(user, "out of ammo!")

/obj/item/attachment/ammo_alarm/proc/on_dry_fire(obj/item/gun/projectile/source, mob/user, reason)
	SIGNAL_HANDLER
	if(reason || source.jam_num || source.has_live_ammo())
		return NONE
	playsound(source, 'sound/machines/softbeep.ogg', 30, FALSE)
	return COMPONENT_REPLACE_DRY_FIRE

/obj/item/attachment/ammo_alarm/proc/on_reload(obj/item/gun/source, mob/user, obj/item/ammunition)
	SIGNAL_HANDLER
	if(user)
		source.balloon_alert(user, "[source.get_ammo()] rounds")
