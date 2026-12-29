/obj/item/clothing/head/helmet/pilot
	name = "flight helmet"
	desc = "A helmet with a toggleable pilot visor attached. The visor feeds its wearer in-flight information via an integrated heads-up display."
	icon = 'icons/obj/item/clothing/head/pilot_helmets.dmi'
	icon_state = "pilot_helmet"
	item_state = "pilot_helmet"
	contained_sprite = TRUE
	flags_inv = BLOCKHEADHAIR
	body_parts_covered = HEAD|EYES
	armor = list(
		MELEE = ARMOR_MELEE_KNIVES,
		BULLET = ARMOR_BALLISTIC_SMALL,
		LASER = ARMOR_LASER_SMALL,
		ENERGY = ARMOR_ENERGY_MINOR,
		BOMB = ARMOR_BOMB_PADDED
	)
	siemens_coefficient = 0.35
	action_button_name = "Toggle Visor"
	var/visor_toggled = FALSE
	var/obj/structure/machinery/computer/shuttle_control/linked_console
	var/obj/structure/machinery/computer/ship/helm/linked_helm

	var/obj/pilot_overlay_holder/hud_overlay
	var/obj/pilot_overlay_holder/ship_hud/ship_overlay

	has_storage = FALSE

/obj/item/clothing/head/helmet/pilot/Initialize()
	. = ..()
	hud_overlay = new(src)
	ship_overlay = new(src)
	set_console(null)
	var/datum/attachment_slot/visor = get_attachment_slot("visor")
	visor.install(new /obj/item/attachment/flight_visor(src))

/obj/item/clothing/head/helmet/pilot/Destroy()
	if(linked_console)
		linked_console.linked_helmets -= src
		linked_console = null
	if(linked_helm)
		linked_helm.linked_helmets -= src
		linked_helm = null
	return ..()

/obj/item/clothing/head/helmet/pilot/proc/set_console(var/obj/structure/machinery/computer/C)
	if(linked_console)
		linked_console.linked_helmets -= src
		linked_console = null
	if(linked_helm)
		linked_helm.linked_helmets -= src
		linked_helm = null

	if(!isnull(C))
		if(istype(C, /obj/structure/machinery/computer/shuttle_control))
			linked_console = C
			linked_console.linked_helmets += src
			hud_overlay.maptext_height = initial(hud_overlay.maptext_height)
			hud_overlay.maptext_y = initial(hud_overlay.maptext_y)
		else if(istype(C, /obj/structure/machinery/computer/ship/helm))
			linked_helm = C
			linked_helm.linked_helmets += src
			hud_overlay.maptext_height = 64
			hud_overlay.maptext_y = -12
			check_ship_overlay(loc, linked_helm.linked)
	else
		set_hud_maptext("Vessel Status: No Vessel Linked.")

/obj/item/clothing/head/helmet/pilot/attack_self(mob/user)
	toggle_flight_visor(user)

/obj/item/clothing/head/helmet/pilot/verb/visor_toggled()
	set name = "Toggle Visor"
	set category = "Object.Equipped"
	set src in usr

	toggle_flight_visor(usr)

/obj/item/clothing/head/helmet/pilot/proc/toggle_flight_visor(mob/living/carbon/human/user)
	var/datum/attachment_slot/visor = get_attachment_slot("visor")
	if(!istype(user) || loc != user || user.incapacitated() || user.restrained() || !visor?.part)
		return
	set_visor_state(!visor_toggled)
	to_chat(user, SPAN_NOTICE("You [visor_toggled ? "deactivate" : "activate"] the pilot visor."))
	if(!visor_toggled)
		sound_to(user, 'sound/items/goggles_charge.ogg')

/obj/item/clothing/head/helmet/pilot/proc/set_visor_state(raised)
	visor_toggled = raised
	// Use the empty frame in both positions so the built-in glass isn't drawn twice.
	icon_state = "[initial(icon_state)]_off"
	item_state = "[initial(item_state)]_off"
	var/datum/attachment_slot/visor = get_attachment_slot("visor")
	visor?.refresh_overlay()
	if(ismob(loc))
		var/mob/wearer = loc
		check_hud_overlay(wearer)
		update_clothing_icon()
		wearer.update_action_buttons()

/obj/item/clothing/head/helmet/pilot/dropped(mob/user)
	. = ..()
	check_hud_overlay(user)

/obj/item/clothing/head/helmet/pilot/equipped(mob/user, slot, assisted_equip)
	. = ..()
	check_hud_overlay(user, slot)

/obj/item/clothing/head/helmet/pilot/proc/check_hud_overlay(var/mob/user, var/equip_slot)
	if(!istype(user) || !user.client)
		return
	if(!equip_slot)
		equip_slot = get_equip_slot()
	if(!visor_toggled && (equip_slot == slot_head_str))
		user.client.screen |= hud_overlay
	else
		user.client.screen -= hud_overlay
	check_ship_overlay(user, null, equip_slot)

/obj/item/clothing/head/helmet/pilot/proc/check_ship_overlay(var/mob/user, var/obj/effect/overmap/visitable/V, var/equip_slot)
	if(!istype(user) || !user.client)
		return
	if(!equip_slot)
		equip_slot = get_equip_slot()

	if(!V && linked_helm)
		V = linked_helm.linked
	if(!V)
		user.client.screen -= ship_overlay
		return

	if(V)
		ship_overlay.appearance = V.appearance
		ship_overlay.dir = V.dir
		ship_overlay.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	else
		ship_overlay.icon = null
		ship_overlay.icon_state = null

	if(!visor_toggled && (equip_slot == slot_head_str))
		user.client.screen |= ship_overlay
	else
		user.client.screen -= ship_overlay

/obj/item/clothing/head/helmet/pilot/proc/set_hud_maptext(var/text)
	if(length(text) > 26)
		hud_overlay.screen_loc = "CENTER:-80,NORTH:-6" // text longer than 26 usually breaks into two lines, we need to shift the screen_loc else it looks weird
	else
		hud_overlay.screen_loc = initial(screen_loc)
	hud_overlay.maptext = MAPTEXT_SPESSFONT("<center>[text]</center>")

/obj/item/clothing/head/helmet/pilot/scc
	name = "conglomerate flight helmet"
	desc = "A pilot helmet with the deep colors of the Stellar Corporate Conglomerate. The highlight is a navy blue, and the mounted visor a striking, opaque cyan. The visor feeds its wearer in-flight information via an integrated heads-up display."
	sprite_sheets = null // Can be filled in with unique species-specific sprites for races with snouts, see parent type. Keep null until sprites are implemented.
	icon_state = "scc_pilot"
	item_state = "scc_pilot"

/obj/item/clothing/head/helmet/pilot/tcaf
	name = "\improper TCAF flight helmet"
	desc = "A pilot's helmet marked all over with the imagery of the Republic of Biesel, worn by the pilots of the Tau Ceti Armed Forces. It looks a little scuffed."
	sprite_sheets = null // Can be filled in with unique species-specific sprites for races with snouts, see parent type. Keep null until sprites are implemented.
	icon_state = "tcaf_pilot"
	item_state = "tcaf_pilot"

/obj/item/clothing/head/helmet/pilot/himeo
	name = "himean naval flight helmet"
	desc = "A helmet with a pilots visor attached, painted in the drab tan colours of the Himean navy uniform. The visor feeds its wearer in-flight information via an integrated heads-up display."
	icon_state = "pilot_helmet_himeo"
	item_state = "pilot_helmet_himeo"

/obj/pilot_overlay_holder
	name = null
	icon = null
	icon_state = null
	screen_loc = "CENTER:-80,NORTH"
	maptext_width = 192

/obj/pilot_overlay_holder/ship_hud
	screen_loc = "CENTER:90,NORTH:-10"
