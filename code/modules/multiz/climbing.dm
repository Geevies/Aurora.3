// Adapted from Azure Peak's closed and open turf climbing and climbing_lfwb status effect.
// https://github.com/Azure-Peak/Azure-Peak/tree/e0223b1/code/game/turfs

#define CLIMB_VERTICAL_COST 15
#define CLIMB_SIDEWAYS_COST 8
#define CLIMB_HOLD_COST_PER_SECOND 4

/mob/living/carbon/human
	/// The hand supporting us over a drop or anchoring us in zero gravity.
	var/obj/item/wall_grip/wall_grip

/turf/proc/is_climbable_wall()
	return density && (istype(src, /turf/simulated/wall) || istype(src, /turf/simulated/mineral))

/// Space can share a gravity-enabled area with the hull. Indoors, check gravity on the actual tile.
/turf/proc/is_weightless_for_climbing(mob/living/carbon/human/climber)
	return isspaceturf(src) || ((isopenturf(src) || istype(src, /turf/simulated/floor)) && !climber.has_gravity(src))

/// A vertical climb onto a solid deck or catwalk ends the grip even when the deck is weightless.
/turf/proc/needs_wall_grip(mob/living/carbon/human/climber)
	return (isopenturf(src) || isspaceturf(src)) && is_hole && !has_footing(climber)

/turf/proc/can_hold_wall_grip(mob/living/carbon/human/climber)
	return is_weightless_for_climbing(climber) || needs_wall_grip(climber)

/turf/mouse_drop_receive(atom/dropped, mob/user, params)
	. = ..()
	if(dropped == user && ishuman(user))
		var/mob/living/carbon/human/climber = user
		if(can_hold_wall_grip(climber))
			climber.climb(NONE, src)

/// A climb crosses the opening and the landing. Only climbable edge barriers can be vaulted.
/turf/proc/clear_for_climb(mob/living/carbon/human/climber)
	if(density)
		return FALSE
	for(var/mob/living/occupant in src)
		if(occupant != climber && !occupant.CanPass(climber, climber.loc, 1, 0))
			return FALSE
	for(var/obj/obstacle in src)
		if(!obstacle.density)
			continue
		var/obj/structure/border = obstacle
		if(istype(border) && border.climbable && (border.atom_flags & ATOM_FLAG_CHECKS_BORDER))
			continue
		return FALSE
	return TRUE

/// NONE targets a sideways step, or the wall itself to take hold in place in zero gravity.
/mob/living/carbon/human/proc/get_climb_destination(direction, turf/target)
	var/turf/start = loc
	if(!isturf(start) || !target || !target.Adjacent(src))
		return
	if(target != start && !(get_dir(start, target) in GLOB.cardinals))
		return

	if(direction == NONE)
		if(!wall_grip && target.is_climbable_wall() && start.is_weightless_for_climbing(src))
			return start
		if(target != start && target.can_hold_wall_grip(src) && target.clear_for_climb(src))
			return target
		return

	var/turf/opening
	var/turf/destination
	if(direction == UP)
		if(target == start || !target.is_climbable_wall() || !start.CanZPass(src, UP, climbing = TRUE))
			return
		opening = GET_TURF_ABOVE(start)
		if(!opening?.CanZPass(src, UP, climbing = TRUE) || !opening.clear_for_climb(src))
			return
		destination = GET_TURF_ABOVE(target)
		// Stay on the near side of a continuing wall until we reach the lip.
		if(destination?.is_climbable_wall())
			return opening
	else if(direction == DOWN)
		if(!(isopenturf(target) || (wall_grip && isspaceturf(target))) || (wall_grip && target != start))
			return
		opening = target
		destination = GET_TURF_BELOW(opening)
		if(!opening.CanZPass(src, DOWN, climbing = TRUE) || !destination?.CanZPass(src, DOWN, climbing = TRUE))
			return
		if(start != opening && !opening.clear_for_climb(src))
			return
	else
		return

	if(destination?.clear_for_climb(src))
		return destination

/// Vertical transfers must follow the wall we clicked or the edge we stepped off.
/mob/living/carbon/human/proc/find_climb_support(turf/opening, direction, turf/target)
	var/wall_direction
	if(direction == UP || (direction == NONE && target != opening))
		wall_direction = get_dir(src, target)
	else if(direction == DOWN)
		wall_direction = wall_grip ? wall_grip.dir : get_dir(target, src)
	for(var/side in GLOB.cardinals)
		if(wall_direction && side != wall_direction)
			continue
		var/turf/wall = get_step(opening, side)
		if(!wall?.is_climbable_wall() || !wall.Adjacent(opening))
			continue
		if(direction == NONE && !opening.is_weightless_for_climbing(src) && istype(wall, /turf/simulated/wall))
			var/turf/simulated/wall/finished_wall = wall
			if(finished_wall.reinf_material && !species.natural_climbing && get_conditioning_skill_level() < SKILL_LEVEL_FAMILIAR)
				continue
		return wall

/mob/living/carbon/human/proc/can_wall_climb()
	if(!isturf(loc) || !canmove || incapacitated() || lying || buckled_to || anchored || throwing || length(pinned))
		return FALSE
	if(length(grabbed_by) || length(get_active_grabs()))
		return FALSE
	return species.has_stamina_for_exertion(src)

/// A spacesuit's weight matters only when the hand is bearing it against gravity.
/mob/living/carbon/human/proc/can_hang_from_wall(turf/position = loc)
	if(movement_type & FLYING || status_flags & NOFALL)
		return FALSE
	if(wear_suit?.mass_based_slowdown && !position.is_weightless_for_climbing(src))
		return FALSE
	if(!wall_grip)
		return has_usable_empty_hand()
	var/obj/item/organ/external/hand = get_organ_holding(wall_grip)
	return hand?.is_usable() && !ORGAN_IS_DISLOCATED(hand) && can_fine_manipulate(hand.organ_tag)

/// Natural handholds and stable furniture make the initial ascent easier.
/mob/living/carbon/human/proc/get_wall_climb_delay(direction, turf/target)
	var/base_delay = 3 SECONDS
	if(direction == UP)
		base_delay = istype(target, /turf/simulated/mineral) ? 4 SECONDS : 6 SECONDS
		if(!wall_grip && (locate(/obj/structure/table, loc) || locate(/obj/structure/bed/stool/chair, loc)))
			base_delay -= 1 SECOND
	else if(direction == NONE)
		base_delay = 1.5 SECONDS
	return get_conditioning_action_delay(base_delay * species.climb_coeff)

/mob/living/carbon/human/proc/climb(direction, turf/target)
	if(!can_wall_climb())
		to_chat(src, SPAN_WARNING("You need to be free to move, rested and unencumbered by grabs to climb."))
		return FALSE
	var/turf/destination = get_climb_destination(direction, target)
	if(!destination)
		to_chat(src, SPAN_WARNING("There's no clear path to climb there."))
		return FALSE

	var/hanging = direction == NONE || destination.needs_wall_grip(src)
	var/turf/support
	if(hanging)
		support = find_climb_support(destination, direction, target)
		if(!support || !can_hang_from_wall(destination))
			to_chat(src, SPAN_WARNING("You need a reachable wall and a free hand to cling. Heavy gear prevents hanging under gravity."))
			return FALSE

	var/action = "down"
	if(direction == UP)
		action = "up"
	else if(direction == NONE)
		action = destination == loc ? "onto \the [support]" : "along \the [support]"
	var/delay = get_wall_climb_delay(direction, target)
	var/obj/item/wall_grip/previous_grip = wall_grip
	visible_message(SPAN_NOTICE("\The [src] starts climbing [action]."), SPAN_NOTICE("You start climbing [action]."))
	if(!do_after(src, delay, target, DO_DEFAULT | DO_USER_UNIQUE_ACT))
		return FALSE
	if(!can_wall_climb() || previous_grip != wall_grip || get_climb_destination(direction, target) != destination)
		return FALSE
	if(direction != NONE && hanging != destination.needs_wall_grip(src))
		return FALSE
	if(hanging)
		if(!can_hang_from_wall(destination) || find_climb_support(destination, direction, target) != support)
			return FALSE
		if(!wall_grip)
			var/obj/item/wall_grip/grip = new(src)
			if(!equip_to_slot_if_possible(grip, get_usable_empty_hand_slot()) || !is_holding(grip))
				qdel(grip)
				return FALSE
			grip.attach(src)
		if(!wall_grip.move_along_wall(destination, support, direction))
			if(!previous_grip)
				QDEL_NULL(wall_grip)
			return FALSE
		set_dir(wall_grip.dir)
		reset_offsets()
	else
		if(!forceMove(destination) || loc != destination)
			return FALSE

	var/cost = direction == NONE ? CLIMB_SIDEWAYS_COST : CLIMB_VERTICAL_COST
	if(!exert_for_climb(cost))
		return FALSE
	visible_message(SPAN_NOTICE("\The [src] climbs [action]."), SPAN_NOTICE("You climb [action]."))
	return TRUE

/// Pay for both movement and time spent hanging through the species' stamina or power system.
/mob/living/carbon/human/proc/exert_for_climb(cost)
	species.drain_stamina(src, get_conditioning_action_delay(cost))
	if(!wall_grip || species.has_stamina_for_exertion(src))
		return TRUE
	to_chat(src, SPAN_DANGER("You can't hold on any longer!"))
	qdel(wall_grip)
	return FALSE

/// One physical grip occupies one hand across a series of climbs. It only supports the current opening.
/obj/item/wall_grip
	name = "wall grip"
	desc = "Your hold on the wall. In zero gravity, use the movement keys to follow the wall without slipping. Over a drop, activate it to climb down. Drop it to let go."
	icon = 'icons/mob/screen/grab.dmi'
	icon_state = "grab_base"
	item_state = "nothing"
	item_flags = ITEM_FLAG_NO_BLUDGEON
	w_class = WEIGHT_CLASS_HUGE
	canremove = FALSE
	can_drop_to_retract = TRUE
	drop_sound = null
	pickup_sound = null
	equip_sound = null
	/// Owner, opening and supporting wall for this grip.
	var/mob/living/carbon/human/climber
	var/turf/opening
	var/turf/wall

/obj/item/wall_grip/proc/attach(mob/living/carbon/human/user)
	climber = user
	climber.wall_grip = src
	RegisterSignal(climber, COMSIG_MOVABLE_MOVED, PROC_REF(on_move))
	RegisterSignal(climber, COMSIG_MOVABLE_SPACEMOVE, PROC_REF(stop_drift))
	RegisterSignals(climber, list(COMSIG_MOB_LYING_DOWN, COMSIG_LIVING_DEATH, COMSIG_LIVING_SET_BUCKLED, COMSIG_QDELETING), PROC_REF(release))

/// Only support the tile we actually hold. A shove off the wall must still apply its momentum.
/obj/item/wall_grip/proc/stop_drift()
	SIGNAL_HANDLER
	if(climber.loc == opening)
		return COMSIG_MOVABLE_STOP_SPACEMOVE

/// Reserve support before Entered queues a fall. Keep the old grip if a sideways step is blocked.
/obj/item/wall_grip/proc/move_along_wall(turf/new_opening, turf/new_wall, direction)
	var/turf/simulated/open/hole = new_opening
	if(istype(hole) && !hole.add_climber(climber))
		return FALSE
	var/turf/old_opening = opening
	var/mob/living/carbon/human/user = climber
	opening = new_opening
	if(user.loc != new_opening)
		if(direction == NONE)
			user.Move(new_opening, get_dir(user, new_opening))
		else
			user.forceMove(new_opening)
	if(QDELETED(src) || user.loc != new_opening)
		if(istype(hole))
			hole.remove_climber(user)
		if(!QDELETED(src))
			opening = old_opening
		return FALSE
	if(old_opening)
		UnregisterSignal(old_opening, COMSIG_TURF_CHANGE)
		UnregisterSignal(wall, COMSIG_TURF_CHANGE)
	wall = new_wall
	RegisterSignal(opening, COMSIG_TURF_CHANGE, PROC_REF(release))
	RegisterSignal(wall, COMSIG_TURF_CHANGE, PROC_REF(release))
	set_dir(get_dir(opening, wall))
	user.inertia_dir = NONE
	user.last_move = NONE
	var/datum/component/drift/drift = user.GetComponent(/datum/component/drift)
	if(drift)
		qdel(drift)
	user.set_floating(FALSE)
	return TRUE

/obj/item/wall_grip/proc/on_move()
	SIGNAL_HANDLER
	if(climber.loc != opening)
		qdel(src)

/obj/item/wall_grip/proc/release()
	SIGNAL_HANDLER
	qdel(src)

/obj/item/wall_grip/proc/maintain_grip(seconds_per_tick)
	if(!opening.can_hold_wall_grip(climber))
		qdel(src)
		return
	if(!climber.can_wall_climb() || !climber.can_hang_from_wall() || !wall.is_climbable_wall() || !wall.Adjacent(opening))
		to_chat(climber, SPAN_DANGER("You lose your grip on the wall!"))
		qdel(src)
		return
	climber.exert_for_climb(CLIMB_HOLD_COST_PER_SECOND * seconds_per_tick)

/obj/item/wall_grip/attack_self(mob/user)
	if(user == climber && user.can_use_held_item(src) && (isopenturf(opening) || isspaceturf(opening)))
		climber.climb(DOWN, opening)

/obj/item/wall_grip/resolve_attackby(atom/A, mob/user, click_parameters)
	if(user == climber && user.a_intent == I_GRAB && user.can_use_held_item(src) && isturf(A) && A.Adjacent(user))
		var/turf/target = A
		if(target.is_climbable_wall() || target == opening)
			target.attack_hand(user)
	return TRUE

/obj/item/wall_grip/dropped(mob/user)
	. = ..()
	if(!QDELETED(src))
		qdel(src)

/obj/item/wall_grip/Destroy()
	if(climber)
		climber.wall_grip = null
		var/turf/simulated/open/hole = opening
		if(istype(hole))
			hole.remove_climber(climber)
		if(!QDELETED(climber))
			climber.reset_offsets()
			if(isturf(climber.loc))
				climber.update_floating()
			if(istype(hole) && climber.loc == hole && hole.is_hole)
				ADD_FALLING_ATOM(climber)
	climber = null
	opening = null
	wall = null
	return ..()

#undef CLIMB_VERTICAL_COST
#undef CLIMB_SIDEWAYS_COST
#undef CLIMB_HOLD_COST_PER_SECOND
