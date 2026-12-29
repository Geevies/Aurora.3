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

/// An item may listen to any host signal. The slot owns these registrations until removal.
/obj/item/proc/attachment_signals()
	return list()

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
	RegisterSignal(parent, COMSIG_CLICK_ALT_SECONDARY, PROC_REF(on_alt_right_click))
	RegisterSignal(parent, COMSIG_ATOM_UPGRADE_HINTS, PROC_REF(on_examine))

/datum/component/attachment_slots/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_ATOM_ATTACKBY, COMSIG_CLICK_ALT_SECONDARY, COMSIG_ATOM_UPGRADE_HINTS))
	return ..()

/datum/component/attachment_slots/Destroy(force = FALSE)
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		qdel(slot)
	slots = null
	return ..()

/datum/component/attachment_slots/proc/on_examine(obj/item/source, mob/user, distance, is_adjacent, list/hints)
	SIGNAL_HANDLER
	if(!is_adjacent)
		return
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		var/list/names = list()
		for(var/obj/item/part_type as anything in slot.allowed_types)
			names += initial(part_type.name)
		hints += "The [slot_name] slot [slot.part ? "holds [slot.part]" : "is empty"]. It accepts [english_list(names)]."
	hints += "Use an attachment on this item to fit it. Alt-right-click the item in your hand to remove one."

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

/datum/component/attachment_slots/proc/on_alt_right_click(obj/item/source, mob/user)
	SIGNAL_HANDLER
	if(!user.is_holding(source))
		return NONE
	var/list/occupied = list()
	for(var/slot_name in slots)
		var/datum/attachment_slot/slot = slots[slot_name]
		if(slot.part)
			occupied[slot_name] = slot.part
	if(!length(occupied))
		return NONE
	INVOKE_ASYNC(src, PROC_REF(remove_part), user, occupied)
	return COMPONENT_CANCEL_CLICK_ALT_SECONDARY

/datum/component/attachment_slots/proc/remove_part(mob/user, list/occupied)
	var/choice = length(occupied) == 1 ? occupied[1] : tgui_input_list(user, "Choose a slot to empty.", "Remove attachment", occupied)
	if(!choice || QDELETED(src) || QDELETED(parent) || QDELETED(user))
		return
	var/obj/item/host = parent
	if(!user.is_holding(host) || !user.can_use_held_item(host) || user.incapacitated() || user.restrained())
		return
	var/datum/attachment_slot/slot = slots[choice]
	var/obj/item/part = occupied[choice]
	if(QDELETED(part) || slot?.part != part || !get_turf(user))
		return
	part.forceMove(get_turf(user))
	if(!QDELETED(part) && part.loc == get_turf(user))
		user.put_in_hands(part)
		host.balloon_alert(user, "[part.name] detached")

/datum/attachment_slot
	var/obj/item/host
	var/list/allowed_types
	var/offset_x
	var/offset_y
	var/obj/item/part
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
	RegisterSignals(part, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(on_part_changed))
	bindings = part.attachment_signals()
	for(var/event in bindings)
		part.RegisterSignal(host, event, bindings[event])
	sprite = part.attachment_overlay()
	if(sprite)
		sprite.pixel_x += offset_x
		sprite.pixel_y += offset_y
		host.AddOverlays(sprite, ATOM_ICON_CACHE_PROTECTED)
	return TRUE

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
	bindings = null
	sprite = null
	part = null
