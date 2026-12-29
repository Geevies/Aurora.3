/// Cache the text by exact attachment type, never by spawned items or a player's inventory.
/proc/attachment_compatible_items(part_type, show_extended)
	var/static/list/entries
	if(!entries)
		entries = build_attachment_catalogue()
	var/list/entry = entries[part_type]
	if(entry)
		return "It uses the <b>[entry["slots"]]</b> slot.<details class='examine_foldout'[show_extended ? " open" : ""]>[entry["models"]]</details>"

/// A model belongs here even when it comes with a removable factory part.
/proc/build_attachment_catalogue()
	var/list/catalogue = list()
	var/list/slot_names = list()
	var/list/families = list(/obj/item/gun, /obj/item/clothing/head/helmet, /obj/item/material/twohanded/baseballbat)
	for(var/obj/item/model as anything in nonabstract_typesof(families))
		var/list/slots
		if(ispath(model, /obj/item/gun))
			slots = gun_attachment_types(model)
		else if(ispath(model, /obj/item/clothing/head/helmet))
			slots = helmet_attachment_types(model)
		else if(ispath(model, /obj/item/material/twohanded/baseballbat))
			slots = baseball_bat_attachment_types()
		if(!length(slots))
			continue
		var/model_name = html_encode(capitalize(strip_improper(initial(model.name))))
		for(var/slot_name in slots)
			var/slot_label = html_encode(slot_name)
			for(var/allowed_type in slots[slot_name])
				LAZYORASSOCLIST(catalogue, allowed_type, model_name)
				LAZYORASSOCLIST(slot_names, allowed_type, slot_label)

	for(var/allowed_type in catalogue)
		var/list/names = sort_list(catalogue[allowed_type])
		catalogue[allowed_type] = list(
			"slots" = english_list(sort_list(slot_names[allowed_type]), and_text = " or "),
			"models" = "<summary><b>Compatible items ([length(names)])</b></summary><div class='examine_foldout__content'>[attachment_host_names(names)]</div>",
		)
	return catalogue

/// Only the broadest parts, such as the HUD display, need a second level.
/proc/attachment_host_names(list/names)
	if(length(names) <= 30)
		return names.Join("<br>")

	var/list/groups = list()
	for(var/model_name in names)
		var/letter = uppertext(copytext_char(model_name, 1, 2))
		if(!findtext("ABCDEFGHIJKLMNOPQRSTUVWXYZ", letter))
			letter = "0-9"
		LAZYORASSOCLIST(groups, letter, model_name)
	var/list/sections = list()
	for(var/letter in groups)
		var/list/models = groups[letter]
		sections += "<details class='examine_foldout'><summary>[letter] ([length(models)])</summary><div class='examine_foldout__content'>[models.Join("<br>")]</div></details>"
	return sections.Join()

/// Declare each slot in the host's Initialize(). Paths are exact, including for subtypes.
/obj/item/proc/add_attachment_slot(slot_name, list/allowed_types, offset_x = 0, offset_y = 0)
	var/datum/component/attachment_slots/mounts = LoadComponent(/datum/component/attachment_slots)
	if(!istext(slot_name) || !length(slot_name) || !length(allowed_types) || mounts.slots[slot_name])
		CRASH("Invalid or duplicate attachment slot '[slot_name]' on [type].")
	for(var/allowed_type in allowed_types)
		if(!ispath(allowed_type, /obj/item))
			CRASH("Invalid attachment [allowed_type] in slot '[slot_name]' on [type].")
	var/datum/attachment_slot/slot = new(src, allowed_types, offset_x, offset_y)
	mounts.slots[slot_name] = slot
	return slot

/// Look up a declared slot without adding a component to unsupported items.
/obj/item/proc/get_attachment_slot(slot_name)
	RETURN_TYPE(/datum/attachment_slot)
	var/datum/component/attachment_slots/mounts = GetComponent(/datum/component/attachment_slots)
	return mounts?.slots[slot_name]

/// An item may listen to any host signal. The slot owns these registrations until removal.
/obj/item/proc/attachment_signals()
	return list()

/// Apply persistent effects after installation, including factory-fitted parts.
/obj/item/proc/on_attachment_installed(obj/item/host)
	SHOULD_NOT_SLEEP(TRUE)
	return

/// Undo persistent effects when a part leaves a surviving host, even on deletion.
/obj/item/proc/on_attachment_removed(obj/item/host)
	SHOULD_NOT_SLEEP(TRUE)
	return

/// Opt in to Configure for this installation and user. Checked on examine and click.
/obj/item/proc/can_configure_attachment(datum/attachment_slot/slot, mob/user)
	SHOULD_NOT_SLEEP(TRUE)
	return FALSE

/// Recheck slot.can_manage(user, configuring = TRUE) and the installation after any prompt.
/obj/item/proc/configure_attachment(datum/attachment_slot/slot, mob/user)
	return

/// Override to supply a different mounted sprite. The slot applies the host's offsets.
/obj/item/proc/attachment_overlay()
	var/image/sprite = image(icon = icon, icon_state = icon_state)
	sprite.color = color
	sprite.appearance_flags |= RESET_COLOR
	return sprite

/// Per-instance state. The host owns the component, which owns its named slots.
/datum/component/attachment_slots
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/list/slots = list()

/datum/component/attachment_slots/Initialize()
	if(!isitem(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/attachment_slots/RegisterWithParent()
	. = ..()
	RegisterSignal(parent, COMSIG_ATOM_ATTACKBY, PROC_REF(on_attackby))
	RegisterSignal(parent, COMSIG_ATOM_UPGRADE_HINTS, PROC_REF(on_upgrade_hints))
	RegisterSignal(parent, COMSIG_ATOM_GET_EXAMINE_TEXT, PROC_REF(on_examine))
	RegisterSignal(parent, COMSIG_ATOM_EXAMINE_TOPIC, PROC_REF(on_examine_topic))

/datum/component/attachment_slots/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_ATOM_ATTACKBY, COMSIG_ATOM_UPGRADE_HINTS, COMSIG_ATOM_GET_EXAMINE_TEXT, COMSIG_ATOM_EXAMINE_TOPIC))
	return ..()

/datum/component/attachment_slots/Destroy(force = FALSE)
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		qdel(slot)
	slots = null
	return ..()

/datum/component/attachment_slots/proc/on_upgrade_hints(obj/item/source, mob/user, distance, is_adjacent, list/hints)
	SIGNAL_HANDLER
	if(!is_adjacent)
		return
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		var/list/names = list()
		for(var/obj/item/part_type as anything in slot.allowed_types)
			names += initial(part_type.name)
		hints += "The [html_encode(slot_name)] slot accepts [english_list(names)]."
	hints += "Use an attachment on this item to fit it. To remove a part, hold the item and expand Attachments when examining it."

/datum/component/attachment_slots/proc/on_examine(obj/item/source, mob/user, distance, is_adjacent, list/examine_text, infix, suffix, show_extended)
	SIGNAL_HANDLER
	if(!is_adjacent)
		return
	var/list/attachments = list()
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		if(!slot.part)
			continue
		var/line = "[capitalize(html_encode(slot.part.name))] ([html_encode(slot_name)])"
		var/can_remove = slot.can_manage(user)
		var/can_configure = slot.can_manage(user, configuring = TRUE)
		if(can_remove || can_configure)
			var/link = "byond://?src=[REF(source)];attachment_slot=[url_encode(slot_name)];attachment_id=[slot.installation_id]"
			if(can_remove)
				line += " - <a href='[link];attachment_action=remove'>Remove</a>"
			if(can_configure)
				line += " - <a href='[link];attachment_action=configure'>Configure</a>"
		attachments += line
	if(length(attachments))
		var/summary = "<b>Attachments ([length(attachments)])</b>"
		var/content = attachments.Join("<br>")
		examine_text += "<details class='examine_foldout'[show_extended ? " open" : ""]><summary>[summary]</summary><div class='examine_foldout__content'>[content]</div></details>"

/datum/component/attachment_slots/proc/on_examine_topic(obj/item/source, href, list/href_list, mob/user)
	SIGNAL_HANDLER
	var/action = href_list["attachment_action"]
	if(!action)
		return NONE
	var/slot_name = href_list["attachment_slot"]
	var/datum/attachment_slot/slot = istext(slot_name) ? slots[slot_name] : null
	if(!slot || href_list["attachment_id"] != "[slot.installation_id]" || !slot.can_manage(user, configuring = (action == "configure")))
		return COMPONENT_HANDLED_EXAMINE_TOPIC
	var/obj/item/part = slot.part
	switch(action)
		if("remove")
			part.forceMove(get_turf(user))
			if(!QDELETED(part) && part.loc == get_turf(user))
				user.put_in_hands(part)
				source.balloon_alert(user, "[part.name] detached")
		if("configure")
			INVOKE_ASYNC(part, TYPE_PROC_REF(/obj/item, configure_attachment), slot, user)
	return COMPONENT_HANDLED_EXAMINE_TOPIC

/datum/component/attachment_slots/proc/on_attackby(obj/item/source, obj/item/part, mob/user, params)
	SIGNAL_HANDLER
	var/list/available = list()
	var/compatible = FALSE
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		if(!(part.type in slot.allowed_types))
			continue
		compatible = TRUE
		if(!slot.part)
			available += slot_name
	if(!compatible)
		return NONE
	if(!length(available))
		source.balloon_alert(user, "slot occupied!")
		return COMPONENT_NO_AFTERATTACK
	INVOKE_ASYNC(src, PROC_REF(fit_part), user, part, available)
	return COMPONENT_NO_AFTERATTACK

/datum/component/attachment_slots/proc/fit_part(mob/user, obj/item/part, list/available)
	var/choice = length(available) == 1 ? available[1] : tgui_input_list(user, "Choose a slot for [part].", "Fit attachment", available)
	if(!choice || QDELETED(src) || QDELETED(parent) || QDELETED(user) || QDELETED(part))
		return
	var/obj/item/host = parent
	if(user.get_active_hand() != part || !user.can_use_held_item(part) || user.incapacitated() || user.restrained())
		return
	if(!user.is_holding(host) && !(isturf(host.loc) && user.Adjacent(host)))
		return
	var/datum/attachment_slot/slot = slots[choice]
	if(slot?.install(part, user))
		host.balloon_alert(user, "[part.name] attached")

/datum/attachment_slot
	var/obj/item/host
	var/list/allowed_types
	var/offset_x
	var/offset_y
	var/obj/item/part
	/// A refitted part must not respond to links from its previous installation.
	var/installation_id = 0
	var/image/sprite
	/// Cache the actual bindings, even if the part's state changes while installed.
	var/list/bindings

/datum/attachment_slot/New(obj/item/host, list/allowed_types, offset_x, offset_y)
	..()
	src.host = host
	src.allowed_types = allowed_types.Copy()
	src.offset_x = offset_x
	src.offset_y = offset_y

/datum/attachment_slot/Destroy(force = FALSE)
	clear_part()
	host = null
	allowed_types = null
	return ..()

/// The wearer can adjust a mounted optic. Detaching a part still requires holding its host.
/datum/attachment_slot/proc/can_manage(mob/user, configuring = FALSE)
	if(QDELETED(user) || QDELETED(host) || QDELETED(part) || part.loc != host || !get_turf(user))
		return FALSE
	if(user.incapacitated() || user.restrained())
		return FALSE
	var/mob/living/carbon/human/wearer = user
	var/worn = configuring && istype(wearer) && wearer.head == host && host.loc == wearer
	if(!worn && (!user.is_holding(host) || !user.can_use_held_item(host)))
		return FALSE
	return !configuring || part.can_configure_attachment(src, user)

/// Without a user, only accept a part already placed inside the host by its creator.
/datum/attachment_slot/proc/install(obj/item/candidate, mob/user)
	if(part || QDELETED(host) || QDELETED(candidate) || candidate == host || !(candidate.type in allowed_types))
		return FALSE
	if(user && (!user.is_holding(candidate) || !user.unEquip(candidate, target = host)))
		return FALSE
	if(QDELETED(host) || QDELETED(candidate) || candidate.loc != host || part)
		return FALSE
	// One physical item must never occupy two compatible slots on the same host.
	var/datum/component/attachment_slots/mounts = host.GetComponent(/datum/component/attachment_slots)
	for(var/slot_name in mounts.slots)
		var/datum/attachment_slot/other = mounts.slots[slot_name]
		if(other.part == candidate)
			return FALSE
	part = candidate
	installation_id++
	RegisterSignals(part, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(on_part_changed))
	bindings = part.attachment_signals()
	for(var/event in bindings)
		part.RegisterSignal(host, event, bindings[event])
	refresh_overlay()
	part.on_attachment_installed(host)
	return TRUE

/// Replace just this slot's sprite. Never shift a cached image or reinstall the part.
/datum/attachment_slot/proc/refresh_overlay()
	if(QDELETED(host) || QDELETED(part) || part.loc != host)
		return
	if(sprite)
		host.CutOverlays(sprite, ATOM_ICON_CACHE_PROTECTED)
	sprite = part.attachment_overlay()
	if(sprite)
		sprite.pixel_x += offset_x
		sprite.pixel_y += offset_y
		host.AddOverlays(sprite, ATOM_ICON_CACHE_PROTECTED)

/datum/attachment_slot/proc/on_part_changed(obj/item/source)
	SIGNAL_HANDLER
	if(source == part && (QDELETED(source) || source.loc != host))
		clear_part()

/// Normal detachment and external moves/deletion all pass through this cleanup.
/datum/attachment_slot/proc/clear_part()
	if(!part)
		return
	UnregisterSignal(part, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	if(host)
		part.UnregisterSignal(host, bindings)
		if(sprite && !QDELETED(host))
			host.CutOverlays(sprite, ATOM_ICON_CACHE_PROTECTED)
	var/obj/item/removed_part = part
	bindings = null
	sprite = null
	part = null
	if(!QDELETED(host))
		removed_part.on_attachment_removed(host)
