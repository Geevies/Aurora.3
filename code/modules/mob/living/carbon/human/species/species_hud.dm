/datum/hud_data
	/// If set, overrides ui_style.
	var/icon
	/// Set to draw intent box.
	var/has_a_intent = TRUE
	/// Set to draw move intent box.
	var/has_m_intent = TRUE
	/// Set to draw environment warnings.
	var/has_warnings = TRUE
	/// Draw the pressure indicator.
	var/has_pressure = TRUE
	/// Draw the nutrition indicator.
	var/has_nutrition = TRUE
	/// Draw the hydration indicator.
	var/has_hydration = TRUE
	/// Draw the bodytemp indicator.
	var/has_bodytemp = TRUE
	/// Set to draw hands.
	var/has_hands = TRUE
	/// Set to draw drop button.
	var/has_drop = TRUE
	/// Set to draw throw button.
	var/has_throw = TRUE
	/// Set to draw resist button.
	var/has_resist = TRUE
	/// Set to draw the internals toggle button.
	var/has_internals = TRUE
	/// Set to draw the "look-up" hint icon.
	var/has_up_hint = TRUE
	/// Set if the species has a cell.
	var/has_cell = FALSE
	/// If the mob in question uses robot pain textures.
	var/has_robot_pain = FALSE
	var/list/equip_slots = list() // Checked by mob_can_equip().

	/// Wearable slots need only a name, slot and layer. Carried slots may also define a HUD shortcut.
	var/list/gear = list(
		"i_clothing" = list("name" = "uniform", "slot" = slot_w_uniform, "layer" = "Base layer"),
		"pants" = list("name" = "pants", "slot" = slot_pants, "layer" = "Base layer"),
		"mask" = list("name" = "mask", "slot" = slot_wear_mask, "layer" = "Personal gear"),
		"gloves" = list("name" = "gloves", "slot" = slot_gloves, "layer" = "Personal gear"),
		"eyes" = list("name" = "glasses", "slot" = slot_glasses, "layer" = "Personal gear"),
		"l_ear" = list("name" = "left ear", "slot" = slot_l_ear, "layer" = "Personal gear"),
		"r_ear" = list("name" = "right ear", "slot" = slot_r_ear, "layer" = "Personal gear"),
		"shoes" = list("name" = "shoes", "slot" = slot_shoes, "layer" = "Personal gear"),
		"wrists" = list("name" = "wrists", "slot" = slot_wrists, "layer" = "Personal gear"),
		"o_clothing" = list("name" = "suit", "slot" = slot_wear_suit, "layer" = "Outer layer"),
		"head" = list("name" = "hat", "slot" = slot_head, "layer" = "Outer layer"),
		"suit storage" = list("loc" = ui_sstore1,   "name" = "suit storage", "slot" = slot_s_store,   "state" = "suitstore"),
		"back" =         list("loc" = ui_back,      "name" = "back",         "slot" = slot_back,      "state" = "back", "slot_type" = /atom/movable/screen/inventory/back),
		"id" =           list("loc" = ui_id,        "name" = "id",           "slot" = slot_wear_id,   "state" = "id"),
		"storage1" =     list("loc" = ui_storage1,  "name" = "left pocket",  "slot" = slot_l_store,   "state" = "pocket"),
		"storage2" =     list("loc" = ui_storage2,  "name" = "right pocket", "slot" = slot_r_store,   "state" = "pocket"),
		"belt" =         list("loc" = ui_belt,      "name" = "belt",         "slot" = slot_belt,      "state" = "belt")
		)

/datum/hud_data/New()
	..()
	for(var/slot in gear)
		equip_slots |= gear[slot]["slot"]

	if(has_hands)
		equip_slots |= slot_l_hand
		equip_slots |= slot_r_hand
		equip_slots |= slot_handcuffed

	if(slot_back in equip_slots)
		equip_slots |= slot_in_backpack

	if(slot_w_uniform in equip_slots)
		equip_slots |= slot_tie

	if(slot_belt in equip_slots)
		equip_slots |= slot_in_belt

	equip_slots |= slot_legcuffed

/datum/hud_data/diona
	has_hydration = FALSE
	has_internals = FALSE
	has_m_intent = TRUE
	gear = list(
		"i_clothing" = list("name" = "uniform", "slot" = slot_w_uniform, "layer" = "Base layer"),
		"pants" = list("name" = "pants", "slot" = slot_pants, "layer" = "Base layer"),
		"mask" = list("name" = "mask", "slot" = slot_wear_mask, "layer" = "Personal gear"),
		"eyes" = list("name" = "glasses", "slot" = slot_glasses, "layer" = "Personal gear"),
		"l_ear" = list("name" = "left ear", "slot" = slot_l_ear, "layer" = "Personal gear"),
		"r_ear" = list("name" = "right ear", "slot" = slot_r_ear, "layer" = "Personal gear"),
		"wrists" = list("name" = "wrists", "slot" = slot_wrists, "layer" = "Personal gear"),
		"o_clothing" = list("name" = "suit", "slot" = slot_wear_suit, "layer" = "Outer layer"),
		"head" = list("name" = "hat", "slot" = slot_head, "layer" = "Outer layer"),
		"suit storage" = list("loc" = ui_sstore1,   "name" = "suit storage", "slot" = slot_s_store,   "state" = "suitstore"),
		"back" =         list("loc" = ui_back,      "name" = "back",         "slot" = slot_back,      "state" = "back"),
		"id" =           list("loc" = ui_id,        "name" = "id",           "slot" = slot_wear_id,   "state" = "id"),
		"storage1" =     list("loc" = ui_storage1,  "name" = "left Pocket",  "slot" = slot_l_store,   "state" = "pocket"),
		"storage2" =     list("loc" = ui_storage2,  "name" = "right Pocket", "slot" = slot_r_store,   "state" = "pocket"),
		"belt" =         list("loc" = ui_belt,      "name" = "belt",         "slot" = slot_belt,      "state" = "belt")
		)

/datum/hud_data/monkey
	gear = list(
		"i_clothing" = list("name" = "uniform", "slot" = slot_w_uniform, "layer" = "Base layer"),
		"mask" = list("name" = "mask", "slot" = slot_wear_mask, "layer" = "Personal gear"),
		"head" = list("name" = "hat", "slot" = slot_head, "layer" = "Outer layer"),
		"back" =         list("loc" = ui_back,      "name" = "back",         "slot" = slot_back,      "state" = "back"),
		"id" =           list("loc" = ui_belt,      "name" = "id",           "slot" = slot_wear_id,   "state" = "id"),
		"storage1" =     list("loc" = ui_storage1,  "name" = "left pocket",  "slot" = slot_l_store,   "state" = "pocket"),
		"storage2" =     list("loc" = ui_storage2,  "name" = "right pocket", "slot" = slot_r_store,   "state" = "pocket")
		)


/datum/hud_data/ipc
	has_hydration = FALSE
	has_nutrition = FALSE
	has_cell = TRUE
	has_robot_pain = TRUE

/datum/hud_data/construct
	has_hydration = FALSE
	has_nutrition = FALSE

/datum/hud_data/technomancer_golem
	has_hydration = FALSE
	has_nutrition = FALSE

	gear = list(
		"l_ear" = list("name" = "left ear", "slot" = slot_l_ear, "layer" = "Personal gear"),
		"back" =         list("loc" = ui_back,      "name" = "back",         "slot" = slot_back,      "state" = "back", "slot_type" = /atom/movable/screen/inventory/back),
		"id" =           list("loc" = ui_id,        "name" = "id",           "slot" = slot_wear_id,   "state" = "id"),
		"storage1" =     list("loc" = ui_storage1,  "name" = "left pocket",  "slot" = slot_l_store,   "state" = "pocket"),
		"storage2" =     list("loc" = ui_storage2,  "name" = "right pocket", "slot" = slot_r_store,   "state" = "pocket")
		)
