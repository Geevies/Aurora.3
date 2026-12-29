/// The catalogue reads type defaults. Live guns also respect instance overrides
/// such as an integrated display, an existing scope verb or a different caliber.
/proc/gun_attachment_types(obj/item/gun/model, obj/item/gun/instance)
	var/static/list/rifles = list(
		/obj/item/gun/projectile/automatic/rifle/sts35,
		/obj/item/gun/projectile/automatic/rifle/z8,
	)
	var/static/list/smgs = list(
		/obj/item/gun/projectile/automatic/mini_uzi,
		/obj/item/gun/projectile/automatic/c20r,
		/obj/item/gun/projectile/automatic/wt550,
	)
	var/static/list/pistols = list(
		/obj/item/gun/projectile/pistol,
		/obj/item/gun/projectile/colt,
		/obj/item/gun/projectile/sec,
		/obj/item/gun/bang/pistol,
		/obj/item/gun/bang/colt,
		/obj/item/gun/bang/sec,
	)
	var/rifle = is_path_in_list(model, rifles)
	var/smg = is_path_in_list(model, smgs)
	var/pistol = is_path_in_list(model, pistols)
	var/obj/item/gun/projectile/shotgun/pump/pump = instance || model
	var/shotgun = ispath(model, /obj/item/gun/projectile/shotgun/pump) && (instance ? pump.caliber : initial(pump.caliber)) == "shotgun"
	var/revolver = model == /obj/item/gun/projectile/revolver || model == /obj/item/gun/bang/revolver
	var/longarm = rifle || smg || shotgun
	var/silenced = instance ? instance.suppressed : initial(model.suppressed)
	var/can_fit_suppressor = instance ? (instance.can_suppress && instance.can_unsuppress) : (initial(model.can_suppress) && initial(model.can_unsuppress))

	. = list()
	if(instance ? (instance.can_ammo_display && !instance.displays_maptext) : (initial(model.can_ammo_display) && !initial(model.displays_maptext)))
		.["display"] = list(/obj/item/ammo_display)
	if(ispath(model, /obj/item/gun/projectile/colt))
		.["slide"] = list(/obj/item/attachment/ammo_alarm)

	var/list/muzzle = list()
	if(can_fit_suppressor && !silenced)
		muzzle += /obj/item/suppressor
		if(pistol || smg)
			muzzle += /obj/item/suppressor/compact
	if(instance ? instance.can_bayonet : initial(model.can_bayonet))
		muzzle += list(/obj/item/material/knife/bayonet, /obj/item/material/knife/bayonet/silver)
	if(!silenced && (longarm || pistol || revolver))
		muzzle += list(/obj/item/attachment/gun/compensator, /obj/item/attachment/gun/barrel)
		if(shotgun)
			muzzle += /obj/item/attachment/gun/choke
	if(length(muzzle))
		.["muzzle"] = muzzle

	if(!longarm && !pistol && !revolver)
		return

	var/list/rail = list(/obj/item/attachment/gun/light)
	var/list/underbarrel = list(/obj/item/attachment/gun/laser, /obj/item/attachment/gun/gyro)
	if(longarm)
		var/wieldable = instance ? instance.is_wieldable : initial(model.is_wieldable)
		rail += list(/obj/item/attachment/gun/red_dot, /obj/item/attachment/gun/reflex)
		if((instance ? instance.slot_flags : initial(model.slot_flags)) & SLOT_BACK)
			rail += /obj/item/attachment/gun/harness
		if(!instance?.get_scope_action())
			rail += list(/obj/item/attachment/gun/scope, /obj/item/attachment/gun/scope/variable, /obj/item/attachment/gun/scope/telescopic)
		if(rifle)
			underbarrel += list(
				/obj/item/gun/launcher/grenade/underslung,
				/obj/item/gun/projectile/underslung,
				/obj/item/gun/projectile/underslung/flare,
			)
		underbarrel += /obj/item/attachment/gun/angled
		if(wieldable)
			underbarrel += list(/obj/item/attachment/gun/grip, /obj/item/attachment/gun/light/grip)
		var/list/stocks = list(
			/obj/item/attachment/gun/stock/folding,
			/obj/item/attachment/gun/stock/padded,
			/obj/item/attachment/gun/stock/marksman,
			/obj/item/attachment/gun/stock/brace,
		)
		if(wieldable)
			stocks += /obj/item/attachment/gun/stock/solid
		.["stock"] = stocks
	else
		rail += /obj/item/attachment/gun/red_dot/micro
		if(revolver)
			.["stock"] = list(/obj/item/attachment/gun/stock/revolver)
	.["rail"] = rail
	.["underbarrel"] = underbarrel
	.["cosmetic"] = list(/obj/item/attachment/gun/wrap)

/obj/item/gun/proc/setup_attachment_slots()
	var/list/slots = gun_attachment_types(type, src)
	for(var/slot_name in slots)
		switch(slot_name)
			if("display")
				add_attachment_slot(slot_name, slots[slot_name])
			if("slide")
				add_attachment_slot(slot_name, slots[slot_name], offset_x = -6, offset_y = 10)
			else
				add_gun_attachment_slot(slot_name, slots[slot_name])

/// Pixel coordinates on the base weapon, measured from its lower left. Each pair
/// locates the muzzle, rail, underbarrel, stock and sling, in that order. Empty
/// magazine and cycling states share the same mounting points as the loaded gun.
/obj/item/gun/proc/add_gun_attachment_slot(slot_name, list/allowed_types)
	var/static/list/positions = list(
		"muzzle" = 1,
		"rail" = 3,
		"underbarrel" = 5,
		"stock" = 7,
		"cosmetic" = 9,
	)
	var/static/list/mounts = list(
		"arifle" = list(36, 18, 17, 20, 27, 16, 9, 19, 16, 17),
		"carbine" = list(32, 18, 16, 20, 27, 12, 9, 20, 16, 16),
		"mini-uzi" = list(29, 18, 9, 21, 22, 16, 10, 20, 15, 17),
		"c20r" = list(31, 17, 15, 21, 25, 15, 10, 21, 15, 18),
		"vityaz" = list(39, 19, 17, 21, 29, 16, 10, 19, 17, 17),
		"vityaz-siib" = list(39, 19, 17, 21, 29, 16, 10, 19, 17, 17),
		"wt550" = list(29, 17, 13, 20, 23, 13, 11, 20, 16, 16),
		"shotgun" = list(35, 18, 18, 19, 25, 15, 10, 16, 16, 15),
		"leveraction" = list(40, 17, 20, 18, 29, 14, 10, 15, 17, 15),
		"cshotgun" = list(34, 18, 16, 20, 26, 13, 10, 18, 17, 16),
		"malella" = list(34, 18, 18, 20, 25, 13, 10, 19, 16, 16),
		"colt" = list(28, 20, 13, 22, 23, 17, 0, 0, 16, 18),
		"coltsuper" = list(26, 22, 13, 24, 22, 19, 0, 0, 16, 20),
		"secgun" = list(25, 20, 13, 22, 22, 16, 0, 0, 16, 18),
		"secgunwood" = list(25, 20, 13, 22, 22, 16, 0, 0, 16, 18),
		"pistol" = list(27, 21, 13, 23, 21, 17, 0, 0, 16, 19),
		"detgun" = list(25, 19, 14, 21, 22, 16, 0, 0, 16, 17),
		"m8" = list(28, 21, 14, 23, 23, 17, 0, 0, 16, 19),
		"m8-siib" = list(28, 21, 14, 23, 23, 17, 0, 0, 16, 19),
		"k8" = list(28, 21, 14, 24, 23, 16, 0, 0, 16, 19),
		"adhomian_pistol" = list(27, 21, 14, 23, 23, 16, 0, 0, 16, 19),
		"k2557-loaded" = list(31, 20, 16, 22, 25, 15, 0, 0, 16, 18),
		"dom_pistol" = list(28, 20, 12, 22, 23, 16, 0, 0, 16, 18),
		"spitterpistol" = list(26, 19, 13, 22, 22, 14, 0, 0, 16, 17),
		"revolver" = list(27, 19, 14, 21, 22, 14, 10, 15, 16, 17),
		// Platforms with only a muzzle mount.
		"icelance" = list(36, 18),
		"blaster_rifle" = list(34, 18),
		"blaster_ar" = list(32, 19),
		"saber" = list(25, 19),
		"xanu_smg" = list(28, 20),
		"pirate_smg" = list(30, 21),
		"shorty" = list(30, 18),
		"bcarbine" = list(36, 17),
		"tsarrayut" = list(44, 18),
		"mrrazhak" = list(43, 19),
		"tommygun" = list(30, 20),
		"owen" = list(29, 17),
		"assassin_smg" = list(30, 22),
		"k45carbine" = list(32, 17),
		"tempestsmg" = list(28, 18),
		"ismg" = list(26, 21),
		"coltauto" = list(29, 21),
		"secgunauto" = list(31, 22),
		"moistnugget" = list(37, 17),
		"pipegun" = list(31, 17),
		"crackrifle" = list(39, 15),
		"dom_bolt_action" = list(38, 17),
		"springfield" = list(31, 18),
		"xanu_pistol" = list(29, 20),
		"gauss_thumper" = list(31, 21),
		"gauss_carbine" = list(40, 18),
	)
	var/list/points = mounts[initial(icon_state)]
	var/index = positions[slot_name]
	if(length(points) < index + 1)
		points = mounts[is_wieldable ? "arifle" : "pistol"]
	return add_attachment_slot(slot_name, allowed_types, points[index], points[index + 1])

/// Stack changes on the shot, not on the base stats that wielding and fire modes replace.
ABSTRACT_TYPE(/obj/item/attachment/gun)
	/// The point on the CM attachment sprite that touches the gun.
	var/mount_x = 0
	var/mount_y = 0
	var/accuracy_bonus = 0
	var/wielded_bonus = 0
	var/unwielded_bonus = 0
	var/recoil_reduction = 0
	var/wielded_recoil_reduction = 0
	var/dispersion_reduction = 0
	var/delay_change = 0
	var/extra_weight = 0
	/// A non-null label opts into a contextual HUD control.
	var/action_label
	var/enabled = TRUE

/obj/item/attachment/gun/attachment_overlay()
	var/image/sprite = mounted_sprite(enabled)
	if(sprite)
		sprite.pixel_x = -mount_x
		sprite.pixel_y = -mount_y
	return sprite

/obj/item/attachment/gun/on_attachment_installed(obj/item/gun/host)
	host.w_class += extra_weight
	host.update_gun_actions()

/obj/item/attachment/gun/on_attachment_removed(obj/item/gun/host)
	host.w_class -= extra_weight
	host.update_gun_actions()

/obj/item/attachment/gun/attachment_signals()
	. = list(COMSIG_GUN_MODIFY_PROJECTILE = PROC_REF(modify_projectile))
	if(recoil_reduction || wielded_recoil_reduction)
		.[COMSIG_GUN_RECOIL] = PROC_REF(adjust_recoil)
	if(delay_change)
		.[COMSIG_GUN_FIRE_DELAY] = PROC_REF(adjust_delay)

/obj/item/attachment/gun/proc/modify_projectile(obj/item/gun/source, obj/projectile/shot, dispersion)
	SIGNAL_HANDLER
	if(enabled)
		shot.accuracy += accuracy_bonus + (source.wielded ? wielded_bonus : unwielded_bonus)
		*dispersion -= dispersion_reduction

/obj/item/attachment/gun/proc/adjust_recoil(obj/item/gun/source, shot_recoil)
	SIGNAL_HANDLER
	if(enabled)
		*shot_recoil -= recoil_reduction + (source.wielded ? wielded_recoil_reduction : 0)

/obj/item/attachment/gun/proc/adjust_delay(obj/item/gun/source, delay)
	SIGNAL_HANDLER
	if(enabled)
		*delay = max(world.tick_lag, *delay + delay_change)

/obj/item/attachment/gun/proc/activate(obj/item/gun/host, mob/user)
	enabled = !enabled
	host.balloon_alert(user, "[name] [enabled ? "on" : "off"]")

/obj/item/attachment/gun/red_dot
	name = "red-dot sight"
	desc = "A non-magnifying sight that improves accuracy."
	icon = 'icons/obj/guns/attachments/cm/rail.dmi'
	icon_state = "reddot"
	mounted_state = "reddot_a"
	mount_x = 18
	mount_y = 15
	accuracy_bonus = 2

/obj/item/attachment/gun/red_dot/micro
	name = "micro red-dot sight"
	desc = "A compact, non-magnifying handgun sight."
	icon_state = "reddot_small"
	mounted_state = "reddot_small_a"
	mount_x = 18
	mount_y = 15
	accuracy_bonus = 1

/obj/item/attachment/gun/reflex
	name = "reflex sight"
	desc = "An open sight that improves accuracy and limits burst dispersion."
	icon = 'icons/obj/guns/attachments/cm/rail.dmi'
	icon_state = "reflex"
	mounted_state = "reflex_a"
	mount_x = 18
	mount_y = 15
	accuracy_bonus = 1
	dispersion_reduction = 3

/obj/item/attachment/gun/compensator
	name = "recoil compensator"
	desc = "A vented muzzle device that reduces recoil at the cost of some stopping power."
	icon = 'icons/obj/guns/attachments/cm/barrel.dmi'
	icon_state = "comp"
	mounted_state = "comp_a"
	mount_x = 15
	mount_y = 15
	recoil_reduction = 1

/obj/item/attachment/gun/compensator/modify_projectile(obj/item/gun/source, obj/projectile/shot, dispersion)
	shot.damage *= 0.9

/obj/item/attachment/gun/barrel
	name = "extended barrel"
	desc = "A barrel extension that improves accuracy and muzzle velocity."
	icon = 'icons/obj/guns/attachments/cm/barrel.dmi'
	icon_state = "ebarrel"
	mounted_state = "ebarrel_a"
	mount_x = 15
	mount_y = 15
	accuracy_bonus = 1

/obj/item/attachment/gun/barrel/modify_projectile(obj/item/gun/source, obj/projectile/shot, dispersion)
	..()
	shot.pixel_speed_multiplier *= 1.2

/obj/item/attachment/gun/choke
	name = "shotgun choke"
	desc = "A tapered muzzle insert that keeps shot together over longer distances."
	icon = 'icons/obj/guns/attachments/cm/barrel.dmi'
	icon_state = "choke"
	mounted_state = "choke_a"
	mount_x = 13
	mount_y = 15

/obj/item/attachment/gun/choke/modify_projectile(obj/item/gun/source, obj/projectile/shot, dispersion)
	var/obj/projectile/bullet/pellet/pellets = shot
	if(istype(pellets))
		pellets.spread_step *= 0.7

/obj/item/attachment/gun/grip
	name = "vertical foregrip"
	desc = "A vertical grip that steadies the weapon when wielded in both hands."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "verticalgrip"
	mounted_state = "verticalgrip_a"
	mount_x = 20
	mount_y = 16
	wielded_bonus = 1
	wielded_recoil_reduction = 1

/obj/item/attachment/gun/angled
	name = "angled foregrip"
	desc = "A slanted grip for faster follow-up shots."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "angledgrip"
	mounted_state = "angledgrip_a"
	mount_x = 20
	mount_y = 16
	delay_change = -1

/obj/item/attachment/gun/gyro
	name = "gyroscopic stabilizer"
	desc = "A spinning counterweight that steadies one-handed shots but slows firing."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "gyro"
	mounted_state = "gyro_a"
	mount_x = 16
	mount_y = 15
	unwielded_bonus = 2
	delay_change = 2

ABSTRACT_TYPE(/obj/item/attachment/gun/stock)
	icon = 'icons/obj/guns/attachments/cm/stock.dmi'

/obj/item/attachment/gun/stock/solid
	name = "solid stock"
	desc = "A heavy stock for steady two-handed shooting."
	icon_state = "riflestock"
	mounted_state = "riflestock_a"
	mount_x = 20
	mount_y = 15
	wielded_bonus = 2
	wielded_recoil_reduction = 1
	extra_weight = 1

/obj/item/attachment/gun/stock/marksman
	name = "marksman stock"
	desc = "An adjustable cheek rest improves accuracy at the cost of firing speed."
	icon_state = "l42stock"
	mounted_state = "l42stock_a"
	mount_x = 19
	mount_y = 16
	accuracy_bonus = 2
	delay_change = 2

/obj/item/attachment/gun/stock/padded
	name = "padded stock"
	desc = "A padded shoulder rest that absorbs recoil."
	icon_state = "smgstock"
	mounted_state = "smgstock_a"
	mount_x = 20
	mount_y = 15
	recoil_reduction = 1

/obj/item/attachment/gun/stock/brace
	name = "arm brace"
	desc = "A forearm brace for one-handed shooting. It gets in the way of a two-handed grip."
	icon_state = "smg_brace"
	mounted_state = "smg_brace_a"
	mount_x = 22
	mount_y = 15
	unwielded_bonus = 2
	wielded_bonus = -1

/obj/item/attachment/gun/stock/folding
	name = "folding stock"
	desc = "Extend for stability or fold flat for storage."
	icon_state = "m41_folding"
	mounted_state = "m41_folding_a"
	mounted_active_state = "m41_folding_a_on"
	mount_x = 17
	mount_y = 18
	action_label = "Toggle folding stock"
	enabled = FALSE
	accuracy_bonus = 1
	recoil_reduction = 1

/obj/item/attachment/gun/stock/folding/activate(obj/item/gun/host, mob/user)
	enabled = !enabled
	icon_state = enabled ? "m41_folding_on" : initial(icon_state)
	extra_weight = enabled ? 1 : 0
	host.w_class += enabled ? 1 : -1
	host.balloon_alert(user, "stock [enabled ? "extended" : "folded"]")

/obj/item/attachment/gun/stock/revolver
	name = "revolver stock"
	desc = "A detachable shoulder stock that converts a revolver into a compact carbine."
	icon_state = "44stock"
	mounted_state = "44stock"
	mount_x = 25
	mount_y = 14
	wielded_bonus = 2
	wielded_recoil_reduction = 1
	extra_weight = 1
	var/was_wieldable

/obj/item/attachment/gun/stock/revolver/on_attachment_installed(obj/item/gun/host)
	was_wieldable = host.is_wieldable
	host.is_wieldable = TRUE
	..()

/obj/item/attachment/gun/stock/revolver/on_attachment_removed(obj/item/gun/host)
	if(!was_wieldable && host.wielded)
		host.unwield()
	host.is_wieldable = was_wieldable
	..()

/obj/item/attachment/gun/wrap
	name = "decorative weapon sling"
	desc = "A decorative fabric sling for marking a personal weapon."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "r4t-sling"
	mounted_state = "r4t-sling_a"
	mount_x = 16
	mount_y = 17

/obj/item/attachment/gun/scope
	name = "mini-scope"
	desc = "A short-range optic with fixed magnification."
	icon = 'icons/obj/guns/attachments/cm/rail.dmi'
	icon_state = "miniscope"
	mounted_state = "miniscope_a"
	mount_x = 16
	mount_y = 15
	action_label = "Use scope"
	var/magnification = 1

/obj/item/attachment/gun/scope/activate(obj/item/gun/host, mob/user)
	if(user.client && user.hud_used)
		host.toggle_scope(magnification, user)

/obj/item/attachment/gun/scope/on_attachment_removed(obj/item/gun/host)
	if(host.zoom && ismob(host.loc))
		host.zoom(host.loc)
	..()

/obj/item/attachment/gun/scope/telescopic
	name = "telescopic scope"
	desc = "A fixed long-range optic."
	icon_state = "huntingscope"
	mounted_state = "huntingscope"
	mount_x = 17
	mount_y = 15
	magnification = 2

/obj/item/attachment/gun/scope/variable
	name = "variable zoom scope"
	desc = "A dual-range optic. Configure the mounted scope to switch magnification."
	icon_state = "sniperscope"
	mounted_state = "sniperscope_a"
	mount_x = 18
	mount_y = 15

/obj/item/attachment/gun/scope/variable/can_configure_attachment(datum/attachment_slot/slot, mob/user)
	return TRUE

/obj/item/attachment/gun/scope/variable/configure_attachment(datum/attachment_slot/slot, mob/user)
	if(slot.part != src || !slot.can_manage(user))
		return
	var/obj/item/gun/host = slot.host
	if(host.zoom)
		host.zoom(user)
	magnification = magnification == 1 ? 2 : 1
	host.balloon_alert(user, "[magnification == 1 ? "low" : "high"] magnification")

/obj/item/attachment/gun/light
	name = "rail flashlight"
	desc = "A small switchable weapon light."
	icon = 'icons/obj/guns/attachments/cm/rail.dmi'
	icon_state = "flashlight"
	mounted_state = "flashlight_a"
	mounted_active_state = "flashlight_a-on"
	mount_x = 18
	mount_y = 15
	action_label = "Toggle weapon light"
	enabled = FALSE

/obj/item/attachment/gun/light/on_attachment_installed(obj/item/gun/host)
	..()
	set_light_flags(LIGHT_ATTACHED)

/obj/item/attachment/gun/light/activate(obj/item/gun/host, mob/user)
	..()
	set_light(enabled ? 4 : 0, 0.8, LIGHT_COLOR_HALOGEN)
	icon_state = enabled ? "[initial(icon_state)]-on" : initial(icon_state)

/obj/item/attachment/gun/light/on_attachment_removed(obj/item/gun/host)
	enabled = FALSE
	set_light(0)
	set_light_flags(NONE)
	icon_state = initial(icon_state)
	..()

/obj/item/attachment/gun/light/grip
	name = "flashlight grip"
	desc = "A foregrip with a built-in lamp. The grip steadies two-handed fire even with the light off."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "flashgrip"
	mounted_state = "flashgrip_a"
	mounted_active_state = "flashgrip_a-on"
	mount_x = 18
	mount_y = 18

/obj/item/attachment/gun/light/grip/modify_projectile(obj/item/gun/source, obj/projectile/shot, dispersion)
	if(source.wielded)
		shot.accuracy++

/obj/item/attachment/gun/laser
	name = "laser sight"
	desc = "Projects a visible dot onto the target when aiming or firing."
	icon = 'icons/obj/guns/attachments/cm/under.dmi'
	icon_state = "lasersight"
	mounted_state = "lasersight_a"
	mount_x = 21
	mount_y = 17
	action_label = "Toggle laser sight"
	enabled = FALSE
	accuracy_bonus = 1

/obj/item/attachment/gun/laser/attachment_signals()
	. = ..()
	.[COMSIG_GUN_SHOT] = PROC_REF(show_dot)
	.[COMSIG_GUN_AIM] = PROC_REF(show_dot)

/obj/item/attachment/gun/laser/proc/show_dot(obj/item/gun/source, mob/user, atom/target)
	SIGNAL_HANDLER
	var/turf/spot = get_turf(target)
	if(!enabled || !spot)
		return
	var/list/observers = list()
	for(var/mob/viewer in viewers(spot))
		if(viewer.client)
			observers += viewer.client
	flick_overlay(image('icons/obj/projectiles.dmi', spot, "red_laser", 10), observers, 1 SECOND)

/obj/item/attachment/gun/harness
	name = "magnetic harness"
	desc = "Automatically slings the weapon onto your back when you drop it, if the slot is free."
	icon = 'icons/obj/guns/attachments/cm/rail.dmi'
	icon_state = "magnetic"
	mounted_state = "magnetic_a"
	mount_x = 15
	mount_y = 15
	action_label = "Toggle magnetic harness"

/obj/item/attachment/gun/harness/attachment_signals()
	return list(COMSIG_ITEM_PRE_DROP = PROC_REF(sling))

/obj/item/attachment/gun/harness/proc/sling(obj/item/gun/source, mob/living/carbon/human/user)
	SIGNAL_HANDLER
	if(!enabled || !istype(user) || user.back || !user.is_holding(source) || !user.canUnEquip(source) || user.incapacitated() || user.restrained())
		return
	if(user.equip_to_slot_if_possible(source, slot_back_str, disable_warning = TRUE) && user.back == source)
		return COMPONENT_BLOCK_ITEM_DROP
