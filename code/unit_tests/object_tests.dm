/**
 * Tests whether or not all mapped in machinery appear in the SSmachinery.machinery
 * list after round start.
 *
 * It's not exactly the most robust, but it'll catch basic faults in new machinery
 * design.
 */
/datum/unit_test/machinery_global_test
	name = "OBJECTS: Machinery Global List Test"
	groups = list("map")

/datum/unit_test/machinery_global_test/start_test()
	var/list/all_types = list()
	var/list/unfound_types = list()

	for (var/obj/structure/machinery/M in world)
		if (!LAZYISIN(SSmachinery.machinery, M) && !QDELETED(M))
			if (!unfound_types[M.type])
				unfound_types[M.type] = 1
			else
				unfound_types[M.type]++

		if (!all_types[M.type])
			all_types[M.type] = 1

	if (unfound_types.len)
		for (var/t in unfound_types)
			TEST_FAIL("[unfound_types[t]] instances of [t] not found in SSmachinery.machinery.")

		TEST_FAIL("\[[unfound_types.len] / [all_types.len]\] mapped in machinery types were not found in SSmachinery.machinery.")
	else
		TEST_PASS("All \[[all_types.len]\] mapped in machinery types were found in SSmachinery.machinery.")

	return 1

/**
 * Tests that each floor's construction stack can install exactly that floor.
 */
/datum/unit_test/flooring_build_type_conflicts
	name = "OBJECTS: Flooring construction inputs are unique"
	groups = list("map")

/datum/unit_test/flooring_build_type_conflicts/start_test()
	var/list/buildable_floors = list()
	var/list/decls = GET_SINGLETON_SUBTYPE_MAP(/singleton/flooring)
	for(var/flooring_type in decls)
		var/singleton/flooring/flooring = decls[flooring_type]
		if(flooring.build_type)
			buildable_floors += flooring

	var/turf/test_location = locate(1, 1, 1)
	var/found_conflict = FALSE
	for(var/singleton/flooring/flooring as anything in buildable_floors)
		var/obj/item/stack/stack = flooring.drop_build_stack(test_location)
		if(!flooring.accepts_build_material(stack))
			TEST_FAIL("[flooring.type] does not accept its own construction stack ([stack?.type]).")
			found_conflict = TRUE
			qdel(stack)
			continue
		for(var/singleton/flooring/other as anything in buildable_floors)
			if(other != flooring && other.accepts_build_material(stack))
				TEST_FAIL("[stack.type] can build both [flooring.type] and [other.type].")
				found_conflict = TRUE
		qdel(stack)

	if(!found_conflict)
		TEST_PASS("Each flooring construction stack matches exactly one floor.")

	return TRUE

/// Two compatible slots must have independent sprites, parts and subscriptions.
/datum/unit_test/item_attachments
	name = "OBJECTS: Attachment slots and signal lifetime"
	groups = list("map")

/datum/unit_test/item_attachments/start_test()
	var/turf/location = locate(1, 1, 1)
	var/obj/item/material/twohanded/baseballbat/bat = new(location)
	var/datum/component/attachment_slots/mounts = bat.GetComponent(/datum/component/attachment_slots)
	var/datum/attachment_slot/barrel = mounts.slots["barrel"]
	var/datum/attachment_slot/grip = bat.add_attachment_slot("grip", list(/obj/item/attachment/shock_coil), offset_x = -8, offset_y = -7)
	var/datum/attachment_slot/exact = bat.add_attachment_slot("exact", list(/obj/item/attachment))
	var/obj/item/attachment/shock_coil/first = new(bat)
	var/obj/item/attachment/shock_coil/second = new(bat)
	TEST_ASSERT(!exact.install(first), "A parent path must not accept an unlisted subtype.")
	TEST_ASSERT(barrel.install(first), "The bat rejected its coil.")
	TEST_ASSERT(!barrel.install(second), "An occupied slot accepted another part.")
	TEST_ASSERT(!grip.install(first), "One part occupied two slots.")
	TEST_ASSERT(grip.install(second), "A second slot could not hold a separate coil.")
	TEST_ASSERT(grip.sprite.pixel_x == -8 && grip.sprite.pixel_y == -7, "The slot did not apply both offsets.")
	var/overlay_count = length(bat.atom_protected_overlay_cache)
	bat.update_icon()
	TEST_ASSERT(length(bat.atom_protected_overlay_cache) == overlay_count, "Refreshing the bat changed its attachment overlays.")
	TEST_ASSERT(length(bat._listen_lookup[COMSIG_ITEM_MELEE_HIT]) == 2, "Both coils must receive hits.")
	first.forceMove(location)
	TEST_ASSERT(!barrel.part && bat._listen_lookup[COMSIG_ITEM_MELEE_HIT] == second, "Moving one part removed the wrong listener.")
	TEST_ASSERT(length(bat.atom_protected_overlay_cache) == overlay_count - 1, "Moving a part left a stale overlay.")
	qdel(second)
	TEST_ASSERT(!grip.part && !bat._listen_lookup?[COMSIG_ITEM_MELEE_HIT], "Deleting a part left a stale listener.")
	first.forceMove(bat)
	TEST_ASSERT(barrel.install(first), "Reattaching a removed part failed.")
	qdel(bat)
	TEST_ASSERT(QDELETED(first) && QDELETED(barrel), "Deleting the host left a part or slot alive.")
	TEST_PASS("Slots enforce exact paths, independent overlays and listener lifetimes.")
	return TRUE

/datum/unit_test/attachment_ammo
	name = "OBJECTS: Gun attachment events"
	groups = list("map")
	var/shots = 0
	var/depletions = 0

/datum/unit_test/attachment_ammo/proc/on_shot(obj/item/gun/source, mob/user, atom/target, atom/controller)
	SIGNAL_HANDLER
	shots++

/datum/unit_test/attachment_ammo/proc/on_empty(obj/item/gun/source, mob/user, atom/controller)
	SIGNAL_HANDLER
	depletions++

/datum/unit_test/attachment_ammo/start_test()
	var/turf/location = locate(1, 1, 1)
	var/obj/item/gun/projectile/colt/pistol = new(location)
	var/datum/component/attachment_slots/mounts = pistol.GetComponent(/datum/component/attachment_slots)
	var/datum/attachment_slot/slide = mounts.slots["slide"]
	var/obj/item/attachment/ammo_alarm/alarm = new(pistol)
	TEST_ASSERT(slide.install(alarm), "Cannot mount the slide alarm.")
	RegisterSignal(pistol, COMSIG_GUN_SHOT, PROC_REF(on_shot))
	RegisterSignal(pistol, COMSIG_GUN_EMPTY, PROC_REF(on_empty))
	QDEL_NULL(pistol.ammo_magazine)
	TEST_ASSERT(pistol.has_live_ammo(), "The live chamber was ignored after magazine removal.")
	pistol.notify_shot(null, location)
	TEST_ASSERT(shots == 1 && !depletions, "A live chamber reported an empty gun.")
	TEST_ASSERT(!SEND_SIGNAL(pistol, COMSIG_GUN_DRY_FIRE, null, null), "The alarm suppressed a non-empty click.")
	QDEL_NULL(pistol.chambered.BB)
	pistol.notify_shot(null, location)
	TEST_ASSERT(shots == 2 && depletions == 1, "A spent chamber masked the last shot.")
	TEST_ASSERT(SEND_SIGNAL(pistol, COMSIG_GUN_DRY_FIRE, null, null) & COMPONENT_REPLACE_DRY_FIRE, "The alarm did not replace the empty click.")
	pistol.handle_click_empty(null, null, TRUE)
	TEST_ASSERT(shots == 2 && depletions == 1, "Dry fire was counted as a shot or another depletion.")
	alarm.forceMove(location)
	TEST_ASSERT(!SEND_SIGNAL(pistol, COMSIG_GUN_DRY_FIRE, null, null), "A detached alarm still overrode dry fire.")
	qdel(alarm)
	qdel(pistol)
	TEST_PASS("Last-shot and dry-fire events remain distinct and overrides detach.")
	return TRUE
