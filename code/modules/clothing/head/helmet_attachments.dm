/// Helmet optics share the glasses vision pipeline and its existing HUD access checks.
/obj/item/clothing/head/helmet
	var/obj/item/attachment/optic/mounted_optic

/obj/item/clothing/head/helmet/feedback_hints(mob/user, distance, is_adjacent)
	. = ..()
	if(mounted_optic && loc == user)
		. += "The optic is [mounted_optic.lens.active ? "lowered" : "raised"]. Click its action bar icon while wearing the helmet to flip it."

/// The button targets the optic for its icon. Check the containing helmet for ownership.
/datum/action/item_action/helmet_optic/CheckRemoval(mob/living/carbon/human/user)
	var/obj/item/attachment/optic/optic = target
	var/obj/item/clothing/head/helmet/helmet = optic?.loc
	if(!istype(user) || QDELETED(user) || QDELETED(optic) || !istype(helmet) || QDELETED(helmet))
		return TRUE
	return helmet.mounted_optic != optic || helmet.loc != user || user.head != helmet

/datum/action/item_action/helmet_optic/Checks()
	return !CheckRemoval(owner) && !owner.incapacitated() && !owner.restrained()

/datum/action/item_action/helmet_optic/Trigger()
	if(!Checks())
		return
	var/obj/item/attachment/optic/optic = target
	optic.flip(optic.loc, owner)

/obj/item/clothing/head/helmet/get_equipped_flash_protection(mob/living/carbon/human/wearer)
	. = ..()
	if(wearer.head == src && mounted_optic)
		. += mounted_optic.lens.get_equipped_flash_protection(wearer)

/mob/living/carbon/human/proc/get_helmet_optic()
	var/obj/item/clothing/head/helmet/helmet = head
	if(istype(helmet) && helmet.mounted_optic?.lens.active)
		return helmet.mounted_optic.lens

ABSTRACT_TYPE(/obj/item/attachment/optic)
	var/obj/item/clothing/glasses/lens
	var/start_lowered = FALSE
	icon = 'icons/obj/item/clothing/head/cm/helmet_visors.dmi'
	mounted_icon = 'icons/obj/item/clothing/head/cm/worn_huds.dmi'
	/// CM supplies separate raised goggles. The smaller optical sights hinge up.
	var/raise_height = 4

/obj/item/attachment/optic/Initialize()
	. = ..()
	lens = new lens(src)
	lens.active = start_lowered

/obj/item/attachment/optic/Destroy()
	QDEL_NULL(lens)
	return ..()

/obj/item/attachment/optic/attachment_overlay()
	var/image/overlay = mounted_sprite(lens.active)
	if(overlay && !lens.active)
		// SIDE_MAP sorts positive pixel_y behind the helmet. Lift the lens without changing its depth.
		overlay.pixel_z = raise_height
	return overlay

/obj/item/attachment/optic/proc/update_mount(obj/item/clothing/head/helmet/host)
	var/datum/attachment_slot/slot = host.get_attachment_slot("optic")
	if(slot?.part != src)
		return
	slot.refresh_overlay()
	host.update_clothing_icon()
	update_wearer(host)

/obj/item/attachment/optic/attachment_signals()
	return list(
		COMSIG_ITEM_EQUIPPED = PROC_REF(update_wearer),
		COMSIG_ITEM_REMOVE = PROC_REF(update_wearer),
		COMSIG_ITEM_DROPPED = PROC_REF(update_wearer),
	)

/obj/item/attachment/optic/proc/update_wearer(obj/item/clothing/head/helmet/host)
	SIGNAL_HANDLER
	var/mob/living/carbon/human/wearer = host.loc
	if(!istype(wearer) || wearer.head != host || host.mounted_optic != src)
		wearer = null
	var/mob/living/carbon/human/previous = action?.owner
	if(previous && previous != wearer)
		action.Remove(previous)
		if(!QDELETED(previous))
			previous.handle_vision()
	if(!wearer)
		return
	if(!action)
		action = new /datum/action/item_action/helmet_optic(src)
	action.name = "[lens.active ? "Raise" : "Lower"] [name]"
	action.Grant(wearer)
	if(action.button)
		action.button.name = action.name
	wearer.handle_vision()

/obj/item/attachment/optic/on_attachment_installed(obj/item/clothing/head/helmet/host)
	host.mounted_optic = src
	host.update_clothing_icon()
	update_wearer(host)

/obj/item/attachment/optic/on_attachment_removed(obj/item/clothing/head/helmet/host)
	host.mounted_optic = null
	host.update_clothing_icon()
	update_wearer(host)
	lens.active = start_lowered

/obj/item/attachment/optic/can_configure_attachment(datum/attachment_slot/slot, mob/user)
	return TRUE

/obj/item/attachment/optic/configure_attachment(datum/attachment_slot/slot, mob/user)
	if(slot.part == src && slot.can_manage(user, configuring = TRUE))
		flip(slot.host, user)

/obj/item/attachment/optic/proc/flip(obj/item/clothing/head/helmet/host, mob/user)
	lens.active = !lens.active
	update_mount(host)
	host.balloon_alert(user, "[name] [lens.active ? "lowered" : "raised"]")

/obj/item/attachment/optic/medical
	name = "medical optic"
	desc = "A helmet-mounted diagnostic display. Click its action bar icon to flip it up or down."
	icon_state = "med_sight"
	mounted_state = "med_sight_right"
	lens = /obj/item/clothing/glasses/hud/health
	start_lowered = TRUE

/obj/item/attachment/optic/security
	name = "security optic"
	desc = "A helmet-mounted identification display. Click its action bar icon to flip it up or down."
	icon_state = "sec_sight"
	mounted_state = "sec_sight_right"
	lens = /obj/item/clothing/glasses/hud/security
	start_lowered = TRUE

/obj/item/attachment/optic/welding
	name = "welding visor"
	desc = "A hinged welding filter. Click its action bar icon to lower it before welding."
	icon = 'icons/obj/item/clothing/head/cm/goggles.dmi'
	icon_state = "welding-g"
	mounted_state = "weld_visor"
	lens = /obj/item/clothing/glasses/welding

/obj/item/attachment/optic/goggles
	name = "helmet-mounted night vision goggles"
	desc = "A pair of low-light goggles on a flip-up mount. Click the goggles on your action bar to lower them and activate night vision."
	icon = 'icons/obj/item/clothing/head/cm/helmet_garb.dmi'
	icon_state = "nvg"
	mounted_icon = 'icons/obj/item/clothing/head/cm/worn_goggles.dmi'
	mounted_state = "helmet_nvg"
	mounted_active_state = "helmet_nvg_down_powered"
	raise_height = 0
	lens = /obj/item/clothing/glasses/night

/obj/item/attachment/optic/night
	name = "night vision optic"
	desc = "A low-light optic powered by a device cell. Click its action bar icon to lower it. Detach it and click it with an empty hand to replace the cell."
	icon_state = "nvg_sight"
	mounted_state = "nvg_sight_right"
	raise_height = 2
	lens = /obj/item/clothing/glasses/night
	var/obj/item/cell/device/cell

/obj/item/attachment/optic/night/Initialize()
	. = ..()
	cell = new(src)

/obj/item/attachment/optic/night/Destroy()
	STOP_PROCESSING(SSprocessing, src)
	QDEL_NULL(cell)
	return ..()

/obj/item/attachment/optic/night/feedback_hints(mob/user, distance, is_adjacent)
	. = ..()
	if(is_adjacent)
		. += cell ? "The cell has [round(cell.percent())]% charge." : "The cell compartment is empty."

/obj/item/attachment/optic/night/attack_hand(mob/user)
	if(!user.is_holding_offhand(src) || !cell)
		return ..()
	cell.update_icon()
	user.put_in_hands(cell)
	cell = null

/obj/item/attachment/optic/night/attackby(obj/item/attacking_item, mob/user)
	if(!istype(attacking_item, /obj/item/cell/device))
		return ..()
	if(!cell && user.is_holding(attacking_item) && user.unEquip(attacking_item, target = src))
		cell = attacking_item
	return TRUE

/obj/item/attachment/optic/night/flip(obj/item/clothing/head/helmet/host, mob/user)
	if(!lens.active && !cell?.check_charge(1))
		host.balloon_alert(user, "needs a charged cell!")
		return
	..()
	if(lens.active)
		START_PROCESSING(SSprocessing, src)
	else
		STOP_PROCESSING(SSprocessing, src)

/obj/item/attachment/optic/night/process(seconds_per_tick)
	var/obj/item/clothing/head/helmet/helmet = loc
	if(!istype(helmet) || !lens.active)
		return PROCESS_KILL
	var/mob/living/carbon/human/wearer = helmet.loc
	if(istype(wearer) && wearer.head == helmet && cell?.use(seconds_per_tick) != seconds_per_tick)
		lens.active = FALSE
		update_mount(helmet)
		helmet.balloon_alert(wearer, "night vision depleted!")
		return PROCESS_KILL

/obj/item/attachment/optic/night/on_attachment_removed(obj/item/clothing/head/helmet/host)
	STOP_PROCESSING(SSprocessing, src)
	..()

/obj/item/attachment/flight_visor
	name = "flight visor"
	desc = "A detachable visor that displays flight data from a linked helm or shuttle console."
	icon = 'icons/obj/item/clothing/head/cm/helmet_visors.dmi'
	icon_state = "po_visor_lightblue"
	mounted_icon = 'icons/obj/item/clothing/head/cm/worn_huds.dmi'
	mounted_state = "po_visor_lightblue"

/obj/item/attachment/flight_visor/attachment_overlay()
	var/obj/item/clothing/head/helmet/pilot/helmet = loc
	var/image/visor = mounted_sprite(FALSE)
	if(istype(helmet) && helmet.visor_toggled)
		visor.pixel_z = 4
	return visor

/obj/item/attachment/flight_visor/on_attachment_installed(obj/item/clothing/head/helmet/pilot/host)
	host.action_button_name = initial(host.action_button_name)
	host.set_visor_state(FALSE)

/obj/item/attachment/flight_visor/on_attachment_removed(obj/item/clothing/head/helmet/pilot/host)
	host.action_button_name = null
	host.set_visor_state(TRUE)

/obj/item/attachment/flight_visor/can_configure_attachment(datum/attachment_slot/slot, mob/user)
	return TRUE

/obj/item/attachment/flight_visor/configure_attachment(datum/attachment_slot/slot, mob/user)
	if(slot.part == src && slot.can_manage(user, configuring = TRUE))
		var/obj/item/clothing/head/helmet/pilot/host = slot.host
		host.toggle_flight_visor(user)

/obj/item/attachment/helmet_band
	name = "keepsake headband"
	desc = "A strip of cloth tied around a helmet as a personal memento."
	icon = 'icons/obj/item/clothing/head/cm/headbands.dmi'
	icon_state = "headbandbrown"
	mounted_icon = 'icons/obj/item/clothing/head/cm/worn_headbands.dmi'
	mounted_state = "helmet_headbandbrown"

/obj/item/attachment/helmet_band/attachment_overlay()
	return mounted_sprite(FALSE)
