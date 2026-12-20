/*
Exercise Verbs
*/

/mob/living/carbon/human/verb/bench_press_person()
	set name = "Bench Press Carried Person"
	set desc = "Bench press someone you are carrying over your shoulders."
	set category = "IC.Maneuver"

	for(var/obj/item/grab/grab in get_active_grabs())
		if(grab.has_grab_flags(GRAB_WIELDED) && grab.grabbed?.buckled_to == src)
			grab.bench_press_carried_person(src)
			return
	to_chat(src, SPAN_WARNING("You need to be fireman carrying someone before you can bench press them."))

/mob/living/carbon/human/verb/pushup()
	set name = "Do Pushup"
	set desc = "Makes you do a pushup."
	set category = "IC.Maneuver"

	do_pushups()

/mob/living/carbon/human/proc/do_pushups()
	if(pushup_pose || !can_do_pushup())
		return

	visible_message(SPAN_NOTICE("[src] gets down and prepares to do some pushups."), SPAN_NOTICE("You get down for some pushups."), SPAN_NOTICE("You hear rustling."))

	switch(tgui_alert(src, "Regular pushups or on your knees?", "Pushups", list("Regular", "On Knees")))
		if("Regular")
			visible_message(SPAN_NOTICE("[src] shifts [get_pronoun("his")] weight onto [get_pronoun("his")] hands and feet."), SPAN_NOTICE("You move your weight onto your hands and feet."), SPAN_NOTICE("You hear rustling."))
			execute_pushups(on_knees = FALSE)
		if("On Knees")
			visible_message(SPAN_NOTICE("[src] shifts [get_pronoun("his")] weight onto [get_pronoun("his")] knees."), SPAN_NOTICE("You move your weight onto your knees."), SPAN_NOTICE("You hear rustling."))
			execute_pushups(on_knees = TRUE)

/mob/living/carbon/human/proc/stop_pushups()
	pushup_pose = NONE
	if(facing_dir == WEST || facing_dir == EAST)
		set_face_dir(null)
	update_body_pose_signals()

/// Distance from the centre of the sprite to the supporting knees or toes.
/mob/living/carbon/human/proc/pushup_pivot()
	return pushup_pose == BODY_POSE_KNEE_PUSHUP ? 10 : 13

/// Rotate about a fixed floor contact instead of translating the entire mob off the floor.
/mob/living/carbon/human/proc/pushup_transform(raised)
	var/on_knees = pushup_pose == BODY_POSE_KNEE_PUSHUP
	var/pivot = pushup_pivot() * size_multiplier
	var/matrix/pose = matrix()
	pose.Scale(size_multiplier)
	pose.Translate(0, pivot)
	var/side = dir == EAST ? 1 : -1
	var/lift = on_knees ? 16 : 12
	pose.Turn(side * (90 - (raised ? lift : 0)))
	pose.Translate(1 - side * pivot, -6)
	return pose

/mob/living/carbon/human/proc/execute_pushups(var/on_knees = FALSE)
	if(pushup_pose || !can_do_pushup() || !lying)
		return
	if(facing_dir)
		set_face_dir(null)
	set_face_dir(dir == EAST ? EAST : WEST)
	pushup_pose = on_knees ? BODY_POSE_KNEE_PUSHUP : BODY_POSE_PUSHUP
	update_body_pose_signals()
	var/pushups_in_a_row
	var/matrix/raised = pushup_transform(TRUE)
	var/list/positions = list(pushup_transform(FALSE), raised)
	transform = raised

	while(species.has_stamina_for_pushup(src))
		if(!can_do_pushup())
			stop_pushups()
			return
		for(var/matrix/position in positions)
			animate(src, transform = position, time = 0.6 SECONDS, easing = QUAD_EASING)
			if(!do_after(src, 0.6 SECONDS, do_flags = DO_EXERCISE, incapacitation_flags = (INCAPACITATION_RESTRAINED|INCAPACITATION_BUCKLED_PARTIALLY|INCAPACITATION_BUCKLED_FULLY|INCAPACITATION_KNOCKOUT)) || body_pose != pushup_pose)
				visible_message(SPAN_NOTICE("[src] stops doing pushups."), SPAN_NOTICE("You stop doing pushups."), SPAN_NOTICE("You hear movements."))
				stop_pushups()
				return
		pushups_in_a_row++
		visible_message(SPAN_NOTICE("[src] does a pushup - [pushups_in_a_row] done so far!"), SPAN_NOTICE("You do a pushup - [pushups_in_a_row] done so far!"), SPAN_NOTICE("You hear rustling."))
		species.drain_stamina(src, calculate_stamina_loss_per_pushup(on_knees))
	to_chat(src, SPAN_WARNING("You slump down to the floor, too tired to keep going."))
	stop_pushups()

/mob/living/carbon/human/proc/can_do_pushup()
	if(incapacitated(INCAPACITATION_RESTRAINED|INCAPACITATION_STUNNED|INCAPACITATION_KNOCKOUT))
		return FALSE

	if(!resting)
		to_chat(src, SPAN_WARNING("You need to lie on the floor to do a pushup."))
		return FALSE

	if(buckled_to)
		to_chat(src, SPAN_WARNING("You need to lie on the floor to do a pushup."))
		return FALSE

	var/list/extremities = list(BP_L_HAND, BP_R_HAND, BP_L_FOOT, BP_R_FOOT, BP_L_ARM, BP_R_ARM, BP_L_LEG, BP_R_LEG)
	for(var/zone in extremities)
		if(!get_organ(zone))
			to_chat(src, SPAN_WARNING("You can't do pushups with missing limbs."))
			return FALSE

	if(!species.has_stamina_for_pushup(src))
		to_chat(src, SPAN_WARNING("You feel far too weak to do a pushup!"))
		return FALSE

	if(!isturf(loc))
		to_chat(src, SPAN_WARNING("You cannot do that here!"))
		return FALSE

	return TRUE

/mob/living/carbon/human/proc/calculate_stamina_loss_per_pushup(var/on_knees = FALSE)
	var/stamina_loss = 6 + (4 * sprint_cost_factor)
	if(wear_suit)
		stamina_loss += 2
	if(back)
		stamina_loss += 2
	if(get_shock() > 10)
		stamina_loss += 3
	var/nut_factor = max_nutrition ? clamp(nutrition / max_nutrition, 0, 1) : 1
	if(nut_factor <= CREW_NUTRITION_HUNGRY)
		stamina_loss += 2
	if(on_knees)
		stamina_loss -= 2
	if(health <= ((maxhealth / 10) * 9))
		stamina_loss += 2
	var/conditioning_multiplier = 1 + (0.25 * (get_conditioning_skill_level() - SKILL_LEVEL_UNFAMILIAR))
	return max(stamina_loss / conditioning_multiplier, 1)
