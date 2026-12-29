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

/datum/unit_test/attachment_actions
	name = "OBJECTS: Mounted controls and handling"
	groups = list("map")

/datum/unit_test/attachment_actions/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	var/mob/living/carbon/human/dummy/user = new(location)
	var/obj/item/gun/projectile/automatic/rifle/sts35/rifle = new(location)
	TEST_ASSERT(user.put_in_active_hand(rifle), "Could not hold the test rifle.")
	var/datum/attachment_slot/rail = rifle.get_attachment_slot("rail")
	var/datum/attachment_slot/stock = rifle.get_attachment_slot("stock")
	var/datum/attachment_slot/grip = rifle.get_attachment_slot("underbarrel")
	var/obj/item/attachment/gun/light/lamp = new(rifle)
	var/overlay_count = length(rifle.atom_protected_overlay_cache)
	TEST_ASSERT(rail.install(lamp), "Could not mount the light.")
	TEST_ASSERT(rail.sprite?.icon_state == "flashlight_a" && lamp.icon_state == "flashlight", "Mounted art replaced the loose icon.")
	var/atom/movable/screen/gun_action/button = new
	button.action_type = "rail"
	button.master = rifle
	button.installation_id = rail.installation_id
	button.update_icon()
	TEST_ASSERT(findtext(button.name, lamp.action_label), "The action did not identify the mounted light.")
	button.use_attachment(rifle, user)
	TEST_ASSERT(rail.sprite?.icon_state == "flashlight_a-on", "Using the HUD did not switch the mounted light sprite.")
	rail.refresh_overlay()
	rifle.update_icon()
	TEST_ASSERT(rail.sprite.pixel_x == -1 && rail.sprite.pixel_y == 5, "Refreshing drifted the mounted light.")
	TEST_ASSERT(length(rifle.atom_protected_overlay_cache) == overlay_count + 1, "Refreshing duplicated the mounted light.")
	var/datum/component/overlay_lighting/lighting = lamp.GetComponent(/datum/component/overlay_lighting)
	TEST_ASSERT(lamp.light_on && lighting?.current_holder == user, "The nested weapon light did not illuminate the holder.")
	lamp.forceMove(location)
	TEST_ASSERT(!lamp.light_on && !rail.sprite && length(rifle.atom_protected_overlay_cache) == overlay_count, "Removal left the light or its sprite active.")
	qdel(lamp)

	var/obj/item/attachment/gun/scope/variable/scope = new(rifle)
	TEST_ASSERT(rail.install(scope) && scope.can_configure_attachment(rail, user), "The variable scope did not offer configuration.")
	scope.configure_attachment(rail, user)
	TEST_ASSERT(scope.magnification == 2 && rail.part == scope, "Changing magnification removed the scope or left it unchanged.")
	qdel(scope)
	var/obj/item/attachment/gun/stock/folding/folding = new(rifle)
	var/weight = rifle.w_class
	TEST_ASSERT(stock.install(folding), "Could not install the folding stock.")
	TEST_ASSERT(stock.sprite?.icon_state == "m41_folding_a", "Folding stock did not start folded.")
	button.action_type = "stock"
	button.installation_id = stock.installation_id
	button.use_attachment(rifle, user)
	TEST_ASSERT(stock.sprite?.icon_state == "m41_folding_a_on", "The extended stock kept its folded sprite.")
	button.action_type = "rail"
	TEST_ASSERT(rifle.w_class == weight + 1, "The extended stock did not add bulk.")
	qdel(folding)
	TEST_ASSERT(rifle.w_class == weight, "Removing an extended stock failed to restore bulk.")
	var/obj/item/attachment/gun/angled/angled = new(rifle)
	var/original_delay = rifle.get_appropriate_delay()
	TEST_ASSERT(grip.install(angled), "Could not install the angled grip.")
	user.next_move = 0
	rifle.finish_fire(user)
	TEST_ASSERT(user.next_move == world.time + original_delay - 1, "The final click delay overrode the grip.")
	qdel(angled)

	var/obj/item/attachment/gun/harness/harness = new(rifle)
	TEST_ASSERT(rail.install(harness), "Could not install the harness.")
	button.use_attachment(rifle, user)
	TEST_ASSERT(harness.enabled, "A stale light button toggled the replacement harness.")
	TEST_ASSERT((SEND_SIGNAL(rifle, COMSIG_ITEM_PRE_DROP, user) & COMPONENT_BLOCK_ITEM_DROP) && user.back == rifle && !user.is_holding(rifle), "Voluntary drop did not sling the rifle.")
	qdel(button)
	qdel(rifle)
	qdel(user)
	TEST_PASS("Mounted controls respect installation identity and equipment state.")
	return TRUE

/datum/unit_test/attachment_stats
	name = "OBJECTS: Stacked firearm modifiers"
	groups = list("map")

/datum/unit_test/attachment_stats/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	var/obj/item/gun/projectile/automatic/rifle/sts35/rifle = new(location)
	var/datum/attachment_slot/rail = rifle.get_attachment_slot("rail")
	var/datum/attachment_slot/grip = rifle.get_attachment_slot("underbarrel")
	var/datum/attachment_slot/stock = rifle.get_attachment_slot("stock")
	var/datum/attachment_slot/muzzle = rifle.get_attachment_slot("muzzle")
	var/obj/item/attachment/gun/reflex/sight = new(rifle)
	var/obj/item/attachment/gun/barrel/barrel = new(rifle)
	var/obj/item/attachment/gun/stock/marksman/butt = new(rifle)
	var/obj/item/attachment/gun/grip/handle = new(rifle)
	var/delay = rifle.get_appropriate_delay()
	TEST_ASSERT(rail.install(sight) && grip.install(handle) && stock.install(butt) && muzzle.install(barrel), "Could not fit four separate slots.")
	TEST_ASSERT_EQUAL(rifle.get_appropriate_delay(), delay + 2, "Marksman stock did not slow firing.")
	var/obj/projectile/bullet/pistol/shot = new(location)
	rifle.process_accuracy(shot, null, location, 0, 2)
	TEST_ASSERT_EQUAL(shot.accuracy, rifle.accuracy + 4, "An unwielded grip contributed, or other modifiers failed to stack.")
	TEST_ASSERT(!shot.spread && shot.pixel_speed_multiplier > 1, "Barrel or dispersion adjustment failed.")
	qdel(shot)
	rifle.switch_firemodes()
	rifle.wield()
	shot = new(location)
	rifle.process_accuracy(shot, null, location, 0, 5)
	TEST_ASSERT(shot.accuracy == rifle.accuracy + 5 && shot.spread == 2, "Wielding or mode switch lost modifiers.")
	qdel(shot)
	rifle.unwield()
	qdel(sight)
	qdel(butt)
	qdel(barrel)
	qdel(handle)
	shot = new(location)
	rifle.process_accuracy(shot, null, location, 0, 5)
	TEST_ASSERT(shot.accuracy == rifle.accuracy && shot.spread == 5 && shot.pixel_speed_multiplier == 1, "Modifiers leaked past removal.")
	qdel(shot)
	qdel(rifle)
	TEST_PASS("Modifiers stack per shot across wielding and selector changes and disappear on removal.")
	return TRUE

/datum/unit_test/attachment_secondary
	name = "OBJECTS: Secondary weapon selector and feeds"
	groups = list("map")

/datum/unit_test/attachment_secondary/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	var/mob/living/carbon/human/dummy/user = new(location)
	var/obj/item/gun/projectile/automatic/rifle/z8/rifle = new(location)
	var/datum/attachment_slot/mount = rifle.get_attachment_slot("underbarrel")
	var/obj/item/gun/launcher/grenade/underslung/launcher = mount.part
	TEST_ASSERT(istype(launcher) && rifle.secondary_weapon == launcher && length(rifle.firemodes) == 3, "Z8 lost its factory launcher.")
	TEST_ASSERT(mount.sprite?.icon_state == "grenade_a", "The factory launcher had no mounted sprite.")
	var/primary_ammo = rifle.get_ammo()
	var/obj/item/ammo_casing/original_chamber = rifle.chambered
	TEST_ASSERT(user.put_in_inactive_hand(rifle), "Could not hold the rifle.")
	var/obj/item/grenade/beanbag/round = new(location)
	TEST_ASSERT(user.put_in_active_hand(round), "Could not hold the launcher round.")
	rifle.attackby(round, user)
	TEST_ASSERT(launcher.chambered == round && round.loc == launcher, "Rifle did not load the mounted launcher.")
	rifle.switch_firemodes()
	rifle.switch_firemodes()
	TEST_ASSERT(rifle.use_secondary, "Launcher mode was not selected.")
	rifle.eject(user)
	TEST_ASSERT(!launcher.chambered && round.loc == location && rifle.get_ammo() == primary_ammo, "Eject targeted the wrong feed.")
	qdel(round)
	qdel(launcher)
	TEST_ASSERT(!rifle.use_secondary && !rifle.secondary_weapon && rifle.sel_mode == 1 && length(rifle.firemodes) == 2, "Removing the selected launcher stranded the selector.")

	var/obj/item/gun/projectile/underslung/flare/flare = new(location)
	TEST_ASSERT(user.put_in_active_hand(flare), "Could not hold the flare launcher.")
	rifle.attackby(flare, user)
	TEST_ASSERT(mount.sprite?.icon_state == "flare_a", "The flare launcher did not replace the grenade launcher sprite.")
	TEST_ASSERT(mount.part == flare && rifle.secondary_weapon == flare, "Could not swap secondary weapons.")
	var/obj/item/ammo_casing/shotgun/beanbag/shell = new(location)
	TEST_ASSERT(user.put_in_active_hand(shell), "Could not hold the test shell.")
	rifle.attackby(shell, user)
	TEST_ASSERT(user.is_holding(shell) && !flare.get_ammo(), "A flare launcher accepted ordinary shotgun shells.")
	qdel(shell)
	var/obj/item/ammo_casing/shotgun/flash/signal = new(location)
	TEST_ASSERT(user.put_in_active_hand(signal), "Could not hold the illumination shell.")
	rifle.attackby(signal, user)
	TEST_ASSERT(flare.get_ammo() == 1 && signal.loc == flare && rifle.chambered == original_chamber, "Flare reload disturbed the primary chamber.")
	flare.forceMove(location)
	TEST_ASSERT(!rifle.secondary_weapon && !flare.fire_gun(location, user) && flare.get_ammo() == 1, "A detached secondary fired or lost its ammunition.")
	qdel(flare)
	var/obj/item/gun/projectile/underslung/shotgun = new(rifle)
	TEST_ASSERT(mount.install(shotgun) && mount.sprite?.icon_state == "masterkey_a", "The replacement shotgun did not fit or render.")
	qdel(rifle)
	TEST_ASSERT(QDELETED(shotgun) && !rifle.secondary_weapon && !rifle.secondary_mode, "Deleting a rifle retained its secondary or mode.")
	qdel(user)
	TEST_PASS("The Z8 changes secondary weapons without changing its primary feed.")
	return TRUE

/datum/unit_test/attachment_optics
	name = "OBJECTS: Helmet optics and removable flight visor"
	groups = list("map")

/datum/unit_test/attachment_optics/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	var/mob/living/carbon/human/dummy/user = new(location)
	var/obj/item/clothing/head/helmet/helmet = new(location)
	TEST_ASSERT(helmet.hold?.storage_slots == 1 && helmet.hold.max_storage_space == WEIGHT_CLASS_SMALL, "Attachment slots interfered with helmet storage.")
	var/datum/attachment_slot/slot = helmet.get_attachment_slot("optic")
	var/obj/item/attachment/optic/medical/medical = new(helmet)
	TEST_ASSERT(slot.install(medical) && !hasHUD(user, MED_HUDTYPE), "An unworn helmet granted medical HUD access.")
	TEST_ASSERT(user.equip_to_slot_if_possible(helmet, slot_head_str), "Could not wear the helmet.")
	TEST_ASSERT(hasHUD(user, MED_HUDTYPE) && !hasHUD(user, SEC_HUDTYPE), "Medical optic granted incorrect access.")
	TEST_ASSERT(medical.action?.owner == user && (medical.action in user.actions), "Wearing the helmet did not grant its optic button.")
	medical.action.Trigger()
	TEST_ASSERT(!hasHUD(user, MED_HUDTYPE), "A raised optic retained HUD access.")
	qdel(medical)
	var/obj/item/attachment/optic/security/security = new(helmet)
	TEST_ASSERT(slot.install(security) && hasHUD(user, SEC_HUDTYPE) && !hasHUD(user, MED_HUDTYPE), "Security optic granted incorrect access.")
	qdel(security)
	TEST_ASSERT(!hasHUD(user, SEC_HUDTYPE), "Removed optic retained security access.")
	var/obj/item/attachment/optic/welding/visor = new(helmet)
	var/datum/attachment_slot/decoration = helmet.get_attachment_slot("decoration")
	TEST_ASSERT(decoration.install(new /obj/item/attachment/helmet_band(helmet)), "Could not mount a helmet decoration.")
	var/image/band = decoration.sprite
	var/protection = user.get_equipment_flash_protection()
	TEST_ASSERT(slot.install(visor) && user.get_equipment_flash_protection() == protection, "Raised welding visor protected eyes.")
	TEST_ASSERT(slot.sprite?.icon_state == "weld_visor" && slot.sprite.pixel_y == -10 && slot.sprite.pixel_z == 4, "The raised welding visor must lift without changing draw depth.")
	visor.flip(helmet, user)
	var/image/worn = visor.attachment_overlay()
	TEST_ASSERT(slot.sprite?.icon_state == "weld_visor" && slot.sprite.pixel_y == -10 && !slot.sprite.pixel_z && !worn.pixel_y && !worn.pixel_z, "Lowering did not update both visor appearances.")
	TEST_ASSERT(decoration.sprite == band, "Switching the visor rebuilt the unrelated decoration.")
	TEST_ASSERT(user.get_equipment_flash_protection() == protection + FLASH_PROTECTION_MAJOR, "Lowered welding visor did not protect eyes.")
	qdel(visor)

	var/obj/item/attachment/optic/goggles/nvg = new(helmet)
	TEST_ASSERT(slot.install(nvg) && nvg.action?.owner == user && !nvg.lens.active, "Mounted goggles should start raised with an action button.")
	var/datum/action/item_action/toggle = nvg.action
	TEST_ASSERT(toggle.target == nvg && toggle.name == "Lower [nvg.name]" && slot.sprite?.icon_state == "helmet_nvg", "Wrong icon or label for raised goggles.")
	var/examine_text = jointext(helmet.get_examine_text(user, 0, TRUE), "\n")
	var/regex/link = regex(@"<a href='byond://\?([^']+attachment_action=configure)'>Configure</a>")
	TEST_ASSERT(link.Find(examine_text) && !findtext(examine_text, "attachment_action=remove"), "The wearer should be able to adjust but not detach parts.")
	var/list/configure = params2list(link.group[1])
	var/mob/living/carbon/human/dummy/observer = new(location)
	SEND_SIGNAL(helmet, COMSIG_ATOM_EXAMINE_TOPIC, link.match, configure, observer)
	TEST_ASSERT(!nvg.lens.active && !(toggle in observer.actions), "An observer could control another wearer's goggles.")
	qdel(observer)
	var/list/remove = configure.Copy()
	remove["attachment_action"] = "remove"
	SEND_SIGNAL(helmet, COMSIG_ATOM_EXAMINE_TOPIC, link.match, remove, user)
	TEST_ASSERT(slot.part == nvg, "A forged Remove link detached the worn goggles.")
	toggle.Trigger()
	TEST_ASSERT(user.get_helmet_optic() == nvg.lens && (nvg.lens.overlay in user.equipment_overlays), "The action did not immediately activate night vision.")
	TEST_ASSERT(toggle.name == "Raise [nvg.name]" && slot.sprite?.icon_state == "helmet_nvg_down_powered", "Lowering did not refresh the goggles and button.")
	SEND_SIGNAL(helmet, COMSIG_ATOM_EXAMINE_TOPIC, link.match, configure, user)
	TEST_ASSERT(!nvg.lens.active && !(nvg.lens.overlay in user.equipment_overlays), "Configure did not raise the goggles and clear night vision.")
	user.drop_from_inventory(helmet, location)
	toggle.Trigger()
	TEST_ASSERT(!toggle.owner && !(toggle in user.actions) && !nvg.lens.active, "An unworn helmet left a usable button.")
	TEST_ASSERT(user.equip_to_slot_if_possible(helmet, slot_head_str) && toggle.owner == user, "Re-equipping the helmet did not restore its button.")
	qdel(nvg)
	TEST_ASSERT(!(toggle in user.actions), "Removing the optic left its button behind.")

	var/obj/item/attachment/optic/night/night = new(helmet)
	TEST_ASSERT(slot.install(night), "Could not install a powered optic.")
	var/image/headgear = user.overlays_raw[HEAD_LAYER]
	var/image/worn_optic
	for(var/image/part as anything in headgear.overlays)
		if(part.icon == night.mounted_icon && part.icon_state == night.mounted_state)
			worn_optic = part
			break
	TEST_ASSERT(worn_optic && !worn_optic.pixel_y && worn_optic.pixel_z == night.raise_height, "The raised optic must sit in front of the helmet at its raised height.")
	SEND_SIGNAL(helmet, COMSIG_ATOM_EXAMINE_TOPIC, link.match, configure, user)
	TEST_ASSERT(!night.lens.active, "A stale Configure link toggled a replacement optic.")
	night.action.Trigger()
	var/charge = night.cell.charge
	night.process(1)
	TEST_ASSERT(night.cell.charge < charge && user.get_helmet_optic() == night.lens, "Active night vision did not consume power.")
	night.cell.charge = 0
	night.process(1)
	TEST_ASSERT(!user.get_helmet_optic() && night.action.name == "Lower [night.name]", "Depletion did not reset night vision and its action.")
	var/obj/item/storage/internal/helmet/garb = helmet.hold
	qdel(helmet)
	TEST_ASSERT(QDELETED(garb) && !helmet.hold && QDELETED(night), "Helmet deletion retained its storage or mounted optic.")
	qdel(user)

	var/obj/item/clothing/head/helmet/pilot/pilot = new(location)
	var/datum/attachment_slot/flight = pilot.get_attachment_slot("visor")
	TEST_ASSERT(istype(flight.part, /obj/item/attachment/flight_visor) && !pilot.visor_toggled, "Flight helmet lost its factory visor.")
	TEST_ASSERT(flight.sprite?.icon_state == "po_visor_lightblue" && flight.sprite.pixel_y == -10, "The fitted visor is missing its overlay.")
	pilot.set_visor_state(TRUE)
	TEST_ASSERT(flight.sprite.pixel_y == -10 && flight.sprite.pixel_z == 4, "The flight visor must lift without changing draw depth.")
	qdel(flight.part)
	TEST_ASSERT(!flight.sprite && pilot.visor_toggled && !pilot.action_button_name, "Removing the flight visor left it enabled.")
	qdel(pilot)
	TEST_PASS("Only worn and lowered optics confer their own HUD, protection and vision effects.")
	return TRUE

/datum/unit_test/attachment_muzzles
	name = "OBJECTS: Interchangeable muzzle attachments"
	groups = list("map")

/datum/unit_test/attachment_muzzles/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	for(var/gun_type in list(/obj/item/gun/projectile/pistol, /obj/item/gun/bang/pistol))
		var/obj/item/gun/pistol = new gun_type(location)
		var/weight = pistol.w_class
		var/datum/attachment_slot/muzzle = pistol.get_attachment_slot("muzzle")
		var/obj/item/suppressor/silencer = new(pistol)
		TEST_ASSERT(muzzle?.install(silencer) && pistol.suppressed, "Failed to suppress [gun_type].")
		TEST_ASSERT(muzzle.sprite?.icon_state == "suppressor_a" && !length(pistol.underlays), "Expected one slot-rendered suppressor on [gun_type].")
		TEST_ASSERT(pistol.w_class == weight + silencer.w_class, "Wrong suppressor weight on [gun_type].")
		silencer.forceMove(location)
		TEST_ASSERT(!pistol.suppressed && pistol.w_class == weight, "Suppressor removal left effects behind.")
		qdel(silencer)
		var/obj/item/suppressor/compact/compact = new(pistol)
		TEST_ASSERT(muzzle.install(compact) && pistol.suppressed, "Failed to fit compact suppressor.")
		TEST_ASSERT(muzzle.sprite?.icon_state == "suppressor_sleek_a", "The compact model reused the standard suppressor overlay.")
		qdel(compact)
		TEST_ASSERT(!pistol.suppressed && pistol.w_class == weight, "Deleting the compact suppressor left effects behind.")
		qdel(pistol)

	var/obj/item/gun/projectile/silenced/integral = new(location)
	TEST_ASSERT(integral.suppressed && !integral.get_attachment_slot("muzzle"), "Integral suppressor is replaceable.")
	qdel(integral)
	var/obj/item/gun/projectile/automatic/rifle/sts35/rifle = new(location)
	var/obj/item/material/knife/bayonet/silver/blade = new(rifle)
	var/datum/attachment_slot/slot = rifle.get_attachment_slot("muzzle")
	TEST_ASSERT(slot?.install(blade) && rifle.bayonet == blade, "Silver bayonet did not become the melee weapon.")
	TEST_ASSERT(slot.sprite?.icon_state == "bayonet_a" && !length(rifle.underlays), "The bayonet was missing or drawn twice.")
	qdel(blade)
	TEST_ASSERT(!rifle.bayonet && rifle.w_class == initial(rifle.w_class), "Bayonet deletion left effects behind.")
	qdel(rifle)
	TEST_PASS("Real and replica suppressors and silver bayonets follow slot lifetime.")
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
	var/datum/attachment_slot/display_slot = mounts.slots["display"]
	var/obj/item/ammo_display/display = new(pistol)
	TEST_ASSERT(display_slot?.install(display), "The display should fit alongside the slide alarm.")
	TEST_ASSERT(!pistol.maptext && !display_slot.sprite, "A display on the ground should not draw a count or a mounted sprite.")
	qdel(display)
	TEST_ASSERT(!display_slot.part && !pistol.displays_maptext && pistol.w_class == initial(pistol.w_class), "Deleting a display did not undo its effects.")
	TEST_ASSERT(slide.part == alarm, "Deleting the display removed the slide alarm.")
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

/// Exercise the opt-in hooks without giving a production attachment settings.
/obj/item/attachment_config_test
	name = "test module"
	var/configurable = TRUE
	var/configurations = 0

/obj/item/attachment_config_test/can_configure_attachment(datum/attachment_slot/slot, mob/user)
	return configurable

/obj/item/attachment_config_test/configure_attachment(datum/attachment_slot/slot, mob/user)
	configurations++

/datum/unit_test/attachment_examine
	name = "OBJECTS: Attachment examine actions"
	groups = list("map")

/datum/unit_test/attachment_examine/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	var/mob/living/carbon/human/dummy/user = new(location)
	var/obj/item/attachment/gun/stock/marksman/stock = new(location)
	var/stock_text = jointext(stock.get_examine_text(user, 0, TRUE), "\n")
	var/stock_list = findtext(stock_text, "<details class='examine_foldout'><summary><b>Compatible items (")
	TEST_ASSERT(stock_list, "The compatibility list should start collapsed.")
	TEST_ASSERT(findtext(stock_text, "It uses the <b>stock</b> slot.", 1, stock_list), "The slot should be visible without expanding the compatible models.")
	TEST_ASSERT(findtext(stock_text, "STS35 assault rifle") && findtext(stock_text, "Pump shotgun") && !findtext(stock_text, "Mark II revolver"), "Stock compatibility ignored the host's exact slot rules.")
	TEST_ASSERT(findtext(jointext(stock.get_examine_text(user, 0, TRUE, get_extended = TRUE), "\n"), "<details class='examine_foldout' open>"), "Extended examine should open the compatibility list.")
	qdel(stock)
	var/obj/item/attachment/flight_visor/visor = new(location)
	var/visor_text = jointext(visor.get_examine_text(user, 0, TRUE), "\n")
	TEST_ASSERT(findtext(visor_text, "It uses the <b>visor</b> slot."), "The flight visor should identify its dedicated slot.")
	TEST_ASSERT(findtext(visor_text, "TCAF flight helmet") && !findtext(visor_text, "Tactical helmet"), "The visor should list flight helmets, including those with factory-installed visors.")
	qdel(visor)
	var/obj/item/ammo_display/display = new(location)
	var/display_text = jointext(display.get_examine_text(user, 0, TRUE), "\n")
	var/compatible_start = findtext(display_text, "Compatible items")
	TEST_ASSERT(findtext(display_text, "It uses the <b>display</b> slot."), "The ammo display should show its slot outside the list of guns.")
	TEST_ASSERT(compatible_start && findtext(display_text, "Additional examine information", 1, compatible_start), "Compatible items should follow the existing examine dropdown.")
	TEST_ASSERT(findtext(display_text, "<summary>S (") && findtext(display_text, "STS35 assault rifle") && !findtext(display_text, "Underbarrel shotgun"), "The ammo display must group compatible guns and skip incompatible secondaries.")
	qdel(display)
	var/obj/item/material/twohanded/baseballbat/bat = new(location)
	var/datum/attachment_slot/slot = bat.add_attachment_slot("test slot", list(/obj/item/attachment_config_test))
	var/obj/item/attachment_config_test/part = new(bat)
	TEST_ASSERT(slot.install(part) && user.put_in_active_hand(bat), "Could not prepare a configurable attachment.")

	var/examine_text = jointext(bat.get_examine_text(user, 0, TRUE), "\n")
	var/regex/foldout = regex(@"<details class='examine_foldout'><summary><b>Attachments \(1\)</b></summary>(.+?)</details>")
	TEST_ASSERT(!findtext(examine_text, "Compatible items"), "An ordinary host should not have an empty compatibility list.")
	var/attachments_start = foldout.Find(examine_text)
	TEST_ASSERT(attachments_start, "Installed attachments should have their own collapsed list with a count.")
	TEST_ASSERT(findtext(examine_text, "Additional examine information", 1, attachments_start), "Attachments should appear below Additional examine information.")
	var/regex/links = regex(@"Test module \(test slot\) - <a href='byond://\?([^']+)'>Remove</a> - <a href='byond://\?([^']+)'>Configure</a>")
	TEST_ASSERT(links.Find(foldout.group[1]), "The attachment list should offer Remove followed by Configure.")
	var/list/remove = params2list(links.group[1])
	var/list/configure = params2list(links.group[2])
	SEND_SIGNAL(bat, COMSIG_ATOM_EXAMINE_TOPIC, links.match, configure, user)
	TEST_ASSERT(part.configurations == 1 && slot.part == part, "Configure should only invoke the part's configuration hook.")

	part.configurable = FALSE
	SEND_SIGNAL(bat, COMSIG_ATOM_EXAMINE_TOPIC, links.match, configure, user)
	TEST_ASSERT(part.configurations == 1, "Configure ignored the part's current eligibility.")
	part.configurable = TRUE
	TEST_ASSERT(user.drop_item(), "Could not put down the bat.")
	examine_text = jointext(bat.get_examine_text(user, 0, TRUE), "\n")
	TEST_ASSERT(findtext(examine_text, "Test module (test slot)") && !findtext(examine_text, "attachment_action"), "A nearby observer should see the part without actions.")
	SEND_SIGNAL(bat, COMSIG_ATOM_EXAMINE_TOPIC, links.match, configure, user)
	SEND_SIGNAL(bat, COMSIG_ATOM_EXAMINE_TOPIC, links.match, remove, user)
	TEST_ASSERT(part.configurations == 1 && slot.part == part, "The previous holder could still manage the part.")

	qdel(bat)
	qdel(user)
	TEST_PASS("Removing parts requires a held host and Configure requires the part's opt-in.")
	return TRUE

/datum/unit_test/attachment_ammo_display
	name = "OBJECTS: Holographic ammo display"
	groups = list("map")

/datum/unit_test/attachment_ammo_display/start_test()
	var/turf/location = locate(/turf/simulated/floor)
	TEST_ASSERT(location, "A floor is required for detaching the display.")
	var/mob/living/carbon/human/dummy/user = new(location)
	var/obj/item/gun/projectile/colt/pistol = new(location)
	var/obj/item/ammo_display/display = new(location)
	var/original_weight = pistol.w_class
	var/original_ammo = pistol.get_ammo()
	var/obj/item/ammo_magazine/magazine = pistol.ammo_magazine

	TEST_ASSERT(user.put_in_inactive_hand(pistol) && user.put_in_active_hand(display), "Could not hold the pistol and display.")
	pistol.attackby(display, user)
	TEST_ASSERT(display.loc == pistol && pistol.w_class == original_weight + display.w_class, "Fitting the display failed to add its weight.")
	TEST_ASSERT_EQUAL(pistol.maptext, MAPTEXT_TINY_UNICODE("[original_ammo]"), "The count should appear immediately.")

	pistol.eject(user)
	TEST_ASSERT_EQUAL(pistol.maptext, MAPTEXT_TINY_UNICODE("1"), "Ejecting the magazine should leave the chambered round on the HUD.")
	TEST_ASSERT(user.drop_item() && magazine.loc == location, "Could not set down the ejected magazine.")
	user.AltClickSecondaryOn(pistol)
	TEST_ASSERT(display.loc == pistol, "Alt-right-click should leave the display mounted.")
	var/examine_text = jointext(pistol.get_examine_text(user, 0, TRUE), "\n")
	var/regex/remove_link = regex(@" - <a href='byond://\?([^']+)'>Remove</a>")
	TEST_ASSERT(remove_link.Find(examine_text) && !findtext(examine_text, ">Configure</a>"), "The display should offer only Remove.")
	var/list/action = params2list(remove_link.group[1])
	SEND_SIGNAL(pistol, COMSIG_ATOM_EXAMINE_TOPIC, remove_link.match, action, user)
	TEST_ASSERT(user.is_holding(display), "Remove should return the display.")
	examine_text = jointext(pistol.get_examine_text(user, 0, TRUE), "\n")
	TEST_ASSERT(!findtext(examine_text, "<b>Attachments"), "An empty item should have no attachment list.")
	TEST_ASSERT(!pistol.maptext && pistol.w_class == original_weight, "Removing the display left a count or extra weight.")

	pistol.attackby(display, user)
	TEST_ASSERT_EQUAL(pistol.maptext, MAPTEXT_TINY_UNICODE("1"), "Refitting should show the current count.")
	SEND_SIGNAL(pistol, COMSIG_ATOM_EXAMINE_TOPIC, remove_link.match, action, user)
	TEST_ASSERT(display.loc == pistol, "An old link removed the refitted display.")
	display.forceMove(location)
	pistol.update_maptext()
	TEST_ASSERT(!pistol.maptext && pistol.w_class == original_weight, "Moving the display out left a count or extra weight.")

	qdel(magazine)
	qdel(display)
	qdel(pistol)
	qdel(user)
	TEST_PASS("Fitting, ejection, removal and refitting keep the HUD and weight in sync.")
	return TRUE
