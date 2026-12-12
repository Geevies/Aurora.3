GLOBAL_VAR_INIT(bluespace_interdiction_used, FALSE)

/obj/structure/machinery/bluespace_interdictor
	name = "bluespace interdictor"
	desc = "A modified telepad with a suspended bluespace crystal that pulls hivebots out of bluespace so their components can be salvaged."
	icon = 'icons/obj/telescience.dmi'
	icon_state = "pad-idle"
	anchored = TRUE
	density = TRUE
	init_flags = 0
	use_power = POWER_USE_IDLE
	idle_power_usage = 200
	active_power_usage = 5000
	parts_power_mgmt = FALSE
	req_access = list(/datum/access/horizon/tox::id)
	component_types = list(
		/obj/item/circuitboard/bluespace_interdictor,
		/obj/item/bluespace_crystal/artificial = 2,
		/obj/item/stock_parts/capacitor = 2,
		/obj/item/stock_parts/micro_laser,
		/obj/item/stack/cable_coil{amount = 5}
	)

	var/static/list/waves = list(
		list(
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot/range
		),
		list(
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot/range,
			/mob/living/simple_animal/hostile/hivebot/range,
			/mob/living/simple_animal/hostile/hivebot/guardian
		),
		list(
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot,
			/mob/living/simple_animal/hostile/hivebot/range,
			/mob/living/simple_animal/hostile/hivebot/range,
			/mob/living/simple_animal/hostile/hivebot/range/rapid,
			/mob/living/simple_animal/hostile/hivebot/guardian,
			/mob/living/simple_animal/hostile/hivebot/convoy_hauler
		)
	)
	var/static/list/convoy_salvage = list(
		/mob/living/simple_animal/hostile/hivebot = /obj/item/hivebot_salvage,
		/mob/living/simple_animal/hostile/hivebot/range = /obj/item/hivebot_salvage/targeting_assembly,
		/mob/living/simple_animal/hostile/hivebot/range/rapid = /obj/item/hivebot_salvage/rapid_fire_assembly,
		/mob/living/simple_animal/hostile/hivebot/guardian = /obj/item/hivebot_salvage/armored_core,
		/mob/living/simple_animal/hostile/hivebot/convoy_hauler = /obj/item/hivebot_salvage/armored_core/convoy
	)

	/// The original deployment turf. Set only while a trial is in progress.
	var/turf/deployment_turf
	var/list/mob/living/simple_animal/hostile/hivebot/remaining_bots = list()
	var/list/obj/effect/temp_visual/phase/rift/hivebot_breach/breach_markers = list()
	var/hauler_escaped = FALSE
	var/wave_number = 0
	var/next_wave_at = 0
	var/trial_expires_at = 0
	var/waiting_for_space = FALSE
	var/atom/movable/flick_visual/field_core
	var/atom/movable/flick_visual/field_halo
	var/datum/interdiction_effects/arena_effects
	var/turf/planned_hauler_exit
	var/arrival_timer

/obj/structure/machinery/bluespace_interdictor/mechanics_hints(mob/user, distance, is_adjacent)
	. += ..()
	. += "With the maintenance hatch closed, use a free hand and Research access to start a trial. Leave at least eight open floor tiles within five tiles of the interdictor in the same area."
	. += "Only one trial can be launched per round. The machine needs power throughout all three waves. Opening its maintenance hatch aborts the trial, leaving any surviving hivebots behind."
	. += "Blue breach markers show where hivebots will arrive. Stop the final wave's cargo hauler before it jumps through its orange rift."
	. += "The crystal pulses blue while building a breach, violet while a wave is active, and amber if the machine needs more clear floor space."
	. += "Defeated hivebots drop components that can be pried apart with a crowbar."

/obj/structure/machinery/bluespace_interdictor/proc/number_in_words(number)
	var/list/number_words = list("one", "two", "three", "four", "five", "six", "seven", "eight")
	return number_words[number]

/obj/structure/machinery/bluespace_interdictor/feedback_hints(mob/user, distance, is_adjacent)
	. = ..()
	if(deployment_turf)
		if(length(remaining_bots))
			var/bot_count = length(remaining_bots)
			. += SPAN_WARNING("Wave [number_in_words(wave_number)] of [number_in_words(length(waves))]. [capitalize(number_in_words(bot_count))] hivebot[bot_count == 1 ? "" : "s"] remaining.")
		else if(wave_number == length(waves))
			. += SPAN_NOTICE("The last wave is over. Collect the components dropped by the hivebots.")
		else if(waiting_for_space)
			. += SPAN_WARNING("Waiting for clear floor space for wave [number_in_words(wave_number + 1)].")
		else
			. += SPAN_NOTICE("Preparing wave [number_in_words(wave_number + 1)] of [number_in_words(length(waves))].")
	else if(GLOB.bluespace_interdiction_used)
		. += SPAN_NOTICE("The hivebot convoy signal has been spent.")

/obj/structure/machinery/bluespace_interdictor/LateInitialize()
	. = ..()
	update_icon()

/obj/structure/machinery/bluespace_interdictor/update_icon()
	icon_state = panel_open ? "pad-idle-o" : "pad-idle"
	if(panel_open || !isturf(loc))
		clear_field_visuals()
		return

	if(QDELETED(field_core))
		field_core = new /atom/movable/flick_visual(null, list(src))
		field_core.icon = 'icons/obj/telescience.dmi'
		field_core.icon_state = "bluespace_crystal"
		field_core.layer = layer + 0.2
		field_core.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		add_vis_contents(field_core)

	// The crystal sits in its mount when the field is unavailable or spent.
	animate(field_core)
	if(!operable() || !powered() || (!deployment_turf && GLOB.bluespace_interdiction_used))
		field_core.plane = plane
		field_core.pixel_y = 4
		field_core.alpha = 155
		QDEL_NULL(field_halo)
		set_light(0)
		return

	field_core.plane = ABOVE_LIGHTING_PLANE
	field_core.alpha = 255
	if(!deployment_turf)
		field_core.pixel_y = 8
		animate(field_core, pixel_y = 10, time = 16, loop = -1, easing = SINE_EASING)
		animate(pixel_y = 8, time = 16, easing = SINE_EASING)
		QDEL_NULL(field_halo)
		set_light(0)
		return

	var/field_color = LIGHT_COLOR_CYAN
	var/field_radius = 2
	var/field_power = 0.5
	var/pulse_time = 10
	if(waiting_for_space)
		field_color = LIGHT_COLOR_ORANGE
		field_power = 0.35
	else if(length(breach_markers))
		field_radius = 3
		field_power = 0.65
		pulse_time = 4
	else if(length(remaining_bots))
		field_color = LIGHT_COLOR_PURPLE
		field_power = 0.4
		pulse_time = 16

	if(QDELETED(field_halo))
		field_halo = new /atom/movable/flick_visual(null, list(src))
		field_halo.icon = 'icons/obj/rig_modules.dmi'
		field_halo.icon_state = "rift"
		field_halo.plane = ABOVE_LIGHTING_PLANE
		field_halo.layer = layer + 0.1
		field_halo.pixel_y = 13
		field_halo.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		field_halo.blend_mode = BLEND_ADD
		add_vis_contents(field_halo)

	field_core.pixel_y = 12
	animate(field_core, pixel_y = 16, time = pulse_time, loop = -1, easing = SINE_EASING)
	animate(pixel_y = 12, time = pulse_time, easing = SINE_EASING)

	animate(field_halo)
	field_halo.color = field_color
	field_halo.alpha = 90
	animate(field_halo, alpha = 205, time = pulse_time, loop = -1, easing = SINE_EASING)
	animate(alpha = 90, time = pulse_time, easing = SINE_EASING)
	set_light(field_radius, field_power, field_color)

/obj/structure/machinery/bluespace_interdictor/proc/clear_field_visuals()
	QDEL_NULL(field_core)
	QDEL_NULL(field_halo)
	set_light(0)

/obj/structure/machinery/bluespace_interdictor/attackby(obj/item/attacking_item, mob/user, params)
	if(default_deconstruction_screwdriver(user, attacking_item))
		if(deployment_turf && panel_open)
			end_trial("Maintenance hatch open. Interdiction aborted.")
		return TRUE
	if(default_deconstruction_crowbar(user, attacking_item))
		return TRUE
	return ..()

/obj/structure/machinery/bluespace_interdictor/attack_hand(mob/user)
	if(..())
		return TRUE
	if(!allowed(user))
		to_chat(user, SPAN_WARNING("Research access is required to operate \the [src]."))
		return TRUE
	if(!can_start_trial(user))
		return TRUE

	var/choice = tgui_alert(user, "The interdictor will draw three waves of hostile hivebots into this room, starting in twenty seconds. Only one trial may be launched this round.", "Bluespace interdictor", list("Begin trial", "Cancel"))
	if(choice != "Begin trial" || QDELETED(src) || !user.Adjacent(src) || user.lying || user.incapacitated() || !allowed(user) || !can_start_trial(user))
		return TRUE

	start_trial(user)
	return TRUE

/obj/structure/machinery/bluespace_interdictor/proc/start_trial(mob/user)
	GLOB.bluespace_interdiction_used = TRUE
	deployment_turf = loc
	arena_effects = new /datum/interdiction_effects(deployment_turf)
	next_wave_at = world.time + 20 SECONDS
	trial_expires_at = world.time + 12 MINUTES
	update_use_power(POWER_USE_ACTIVE)
	START_PROCESSING_MACHINE(src, MACHINERY_PROCESS_SELF)
	update_icon()
	new /obj/effect/shockwave(deployment_turf, 4, 7, SINE_EASING)
	log_and_message_admins("started a bluespace interdictor trial", user, deployment_turf)
	say("Hivebot convoy acquired. First contact in twenty seconds.")
	arena_effects.start_trial_music()
	arena_effects.charge_for_capture(next_wave_at)

/obj/structure/machinery/bluespace_interdictor/proc/can_start_trial(mob/user)
	if(GLOB.bluespace_interdiction_used)
		to_chat(user, SPAN_WARNING("A hivebot interdiction trial has already been launched this round."))
		return FALSE
	if(panel_open || !anchored || !istype(loc, /turf/simulated/floor) || !operable() || !powered())
		to_chat(user, SPAN_WARNING("\The [src] needs to be secured to a powered floor with its maintenance hatch closed."))
		return FALSE
	var/list/final_wave = waves[length(waves)]
	if(length(get_arrival_turfs()) < length(final_wave))
		to_chat(user, SPAN_WARNING("\The [src] needs [number_in_words(length(final_wave))] clear floor tiles within five tiles in this area."))
		return FALSE
	return TRUE

/obj/structure/machinery/bluespace_interdictor/proc/get_arrival_turfs()
	var/list/arrival_turfs = list()
	var/area/deployment_area = get_area(src)
	for(var/turf/simulated/floor/arrival_turf in oview(5, src))
		if(get_area(arrival_turf) == deployment_area && turf_clear(arrival_turf))
			arrival_turfs += arrival_turf
	return arrival_turfs

/obj/structure/machinery/bluespace_interdictor/process(seconds_per_tick)
	if(!deployment_turf)
		return PROCESS_KILL
	if(loc != deployment_turf || !anchored || panel_open || !operable() || !powered())
		end_trial("Field containment lost. Interdiction aborted.")
		return PROCESS_KILL
	if(world.time >= trial_expires_at)
		end_trial("Convoy signal lost. Interdiction aborted.")
		return PROCESS_KILL

	arena_effects.update()
	for(var/mob/living/simple_animal/hostile/hivebot/bot as anything in remaining_bots)
		if(QDELETED(bot))
			end_trial("Contact lost without a confirmed kill. Interdiction aborted.")
			return PROCESS_KILL
	if(length(remaining_bots))
		return

	if(wave_number == length(waves))
		if(hauler_escaped)
			end_trial("All escorts neutralized. Recover the salvage left behind.")
		else
			end_trial("All contacts neutralized. Recover the hivebot chassis for salvage.")
		return PROCESS_KILL

	if(!arena_effects.landing_started)
		arena_effects.charge_for_capture(next_wave_at)
	if(world.time + 5 SECONDS < next_wave_at)
		return
	if(length(breach_markers) && world.time < next_wave_at)
		return

	var/list/next_wave = waves[wave_number + 1]
	var/list/arrival_turfs = get_arrival_turfs()
	var/list/marked_turfs = list()
	for(var/obj/effect/temp_visual/phase/rift/hivebot_breach/marker in breach_markers)
		if(!QDELETED(marker) && (marker.loc in arrival_turfs))
			marked_turfs += marker.loc

	if(length(marked_turfs) != length(next_wave) || (planned_hauler_exit && !(planned_hauler_exit in arrival_turfs)))
		mark_breaches(arrival_turfs, next_wave)
		return

	if(!arena_effects.landing_started)
		if(arrival_timer)
			deltimer(arrival_timer)
		arena_effects.pull_in_convoy(marked_turfs)
		new /obj/effect/shockwave(deployment_turf, 7, 4, QUAD_EASING | EASE_OUT)
		next_wave_at = world.time + 0.6 SECONDS
		arrival_timer = addtimer(CALLBACK(src, PROC_REF(advance_convoy_arrival)), 0.6 SECONDS, TIMER_STOPPABLE)
		return

	var/turf/hauler_exit = planned_hauler_exit
	arena_effects.stop_charging_sound()
	clear_breach_markers()
	wave_number++
	say("Contact group [number_in_words(wave_number)] of [number_in_words(length(waves))] has materialized.")
	playsound(marked_turfs[1], 'sound/effects/teleport.ogg', 34, FALSE, ignore_walls = FALSE)

	for(var/index in 1 to length(next_wave))
		var/bot_type = next_wave[index]
		var/turf/arrival_turf = marked_turfs[index]
		new /obj/effect/temp_visual/interdiction_particles(arrival_turf)
		var/mob/living/simple_animal/hostile/hivebot/bot = new bot_type(arrival_turf)
		bot.salvage_type = convoy_salvage[bot_type]
		remaining_bots += bot
		RegisterSignal(bot, COMSIG_LIVING_DEATH, PROC_REF(on_hivebot_death))
		if(istype(bot, /mob/living/simple_animal/hostile/hivebot/convoy_hauler))
			var/mob/living/simple_animal/hostile/hivebot/convoy_hauler/hauler = bot
			RegisterSignal(hauler, COMSIG_QDELETING, PROC_REF(on_hauler_removed))
			hauler.begin_escape(hauler_exit)
			say("Cargo hauler heading for the orange rift. Jump drive ready in twenty-five seconds.")
	update_icon()
	flick("pad-beam", src)

/obj/structure/machinery/bluespace_interdictor/proc/advance_convoy_arrival()
	arrival_timer = null
	process(0)

/obj/structure/machinery/bluespace_interdictor/proc/find_hauler_exit(list/unmarked_turfs, list/marked_turfs)
	var/turf/landing_turf = marked_turfs[length(marked_turfs)]
	var/list/candidates = length(unmarked_turfs) ? unmarked_turfs : marked_turfs
	var/turf/exit_turf
	for(var/turf/candidate in candidates)
		if(candidate != landing_turf && (!exit_turf || get_dist(landing_turf, candidate) > get_dist(landing_turf, exit_turf)))
			exit_turf = candidate
	return exit_turf

/obj/structure/machinery/bluespace_interdictor/proc/mark_breaches(list/arrival_turfs, list/next_wave)
	clear_breach_markers()
	var/required_tiles = length(next_wave)
	if(length(arrival_turfs) < required_tiles)
		if(!waiting_for_space)
			waiting_for_space = TRUE
			update_icon()
			say("No safe breach points. Clear the floor around the interdictor.")
		return

	waiting_for_space = FALSE
	next_wave_at = max(next_wave_at, world.time + 5 SECONDS)
	var/list/marked_turfs = list()
	for(var/index in 1 to required_tiles)
		var/turf/arrival_turf = pick_n_take(arrival_turfs)
		marked_turfs += arrival_turf
		var/obj/effect/temp_visual/phase/rift/hivebot_breach/marker = new /obj/effect/temp_visual/phase/rift/hivebot_breach(arrival_turf)
		breach_markers += marker
		marker.flare_open()
	if(next_wave[required_tiles] == /mob/living/simple_animal/hostile/hivebot/convoy_hauler)
		planned_hauler_exit = find_hauler_exit(arrival_turfs, marked_turfs)
	var/time_until_capture = next_wave_at - world.time
	arena_effects.begin_arrival(next_wave, planned_hauler_exit, time_until_capture)
	arrival_timer = addtimer(CALLBACK(src, PROC_REF(advance_convoy_arrival)), time_until_capture, TIMER_STOPPABLE)
	update_icon()
	say("Breach points open. Brace for materialization.")
	playsound(src, 'sound/effects/phasein.ogg', 25, FALSE, ignore_walls = FALSE)

/obj/structure/machinery/bluespace_interdictor/proc/clear_breach_markers()
	if(arrival_timer)
		deltimer(arrival_timer)
		arrival_timer = null
	QDEL_LIST(breach_markers)
	planned_hauler_exit = null
	arena_effects?.clear_arrival()

/obj/structure/machinery/bluespace_interdictor/proc/on_hivebot_death(mob/living/simple_animal/hostile/hivebot/bot)
	SIGNAL_HANDLER
	remove_tracked_bot(bot)

/obj/structure/machinery/bluespace_interdictor/proc/on_hauler_removed(mob/living/simple_animal/hostile/hivebot/convoy_hauler/hauler)
	SIGNAL_HANDLER
	if(hauler.escaped)
		hauler_escaped = TRUE
		INVOKE_ASYNC(src, TYPE_PROC_REF(/atom/movable, say), "Cargo hauler has jumped. Its hold is out of reach.")
		remove_tracked_bot(hauler)

/obj/structure/machinery/bluespace_interdictor/proc/remove_tracked_bot(mob/living/simple_animal/hostile/hivebot/bot)
	UnregisterSignal(bot, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING))
	remaining_bots -= bot
	if(length(remaining_bots))
		return

	next_wave_at = world.time
	if(wave_number < length(waves))
		next_wave_at += 15 SECONDS
		update_icon()
		INVOKE_ASYNC(src, TYPE_PROC_REF(/atom/movable, say), "Contact group [number_in_words(wave_number)] neutralized. Next group in fifteen seconds.")

/obj/structure/machinery/bluespace_interdictor/proc/end_trial(message)
	say(message)
	playsound(src, 'sound/machines/rig/rig_shutdown.ogg', 28, FALSE, ignore_walls = FALSE)
	deployment_turf = null
	update_use_power(POWER_USE_IDLE)
	STOP_PROCESSING_MACHINE(src, MACHINERY_PROCESS_SELF)
	clear_breach_markers()
	QDEL_NULL(arena_effects)
	clear_hivebot_tracking()
	update_icon()

/obj/structure/machinery/bluespace_interdictor/proc/clear_hivebot_tracking()
	for(var/mob/living/simple_animal/hostile/hivebot/bot as anything in remaining_bots)
		if(bot)
			UnregisterSignal(bot, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING))
	remaining_bots.Cut()

/obj/structure/machinery/bluespace_interdictor/Destroy()
	clear_field_visuals()
	clear_breach_markers()
	QDEL_NULL(arena_effects)
	clear_hivebot_tracking()
	deployment_turf = null
	return ..()

/obj/effect/temp_visual/phase/rift/hivebot_breach
	name = "hivebot breach"
	desc = "Blue energy marks a tile where a hivebot is about to arrive."
	color = "#65bcff"
	alpha = 225
	duration = 12 MINUTES

/obj/effect/temp_visual/phase/rift/hivebot_breach/proc/flare_open()
	alpha = 140
	animate(src, alpha = 255, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_OUT, flags = ANIMATION_PARALLEL)
	animate(alpha = initial(alpha), time = 0.3 SECONDS, easing = SINE_EASING)

/obj/effect/temp_visual/phase/rift/hivebot_breach/escape
	name = "hivebot escape rift"
	desc = "An orange rift tuned to the convoy hauler's jump drive."
	color = "#ff853b"
