#define INTERDICTION_PROJECTION_ALPHA 140
#define INTERDICTION_AFTERIMAGE_ALPHA 48
#define INTERDICTION_AFTERIMAGE_OFFSET 20
#define INTERDICTION_PASS_FADE_IN (0.7 SECONDS)
#define INTERDICTION_PASS_GLIDE (4.8 SECONDS)
#define INTERDICTION_PASS_FADE_OUT (0.7 SECONDS)

/datum/client_color/interdiction
	client_color = list(0.62, 0.06, 0.16, 0.02, 0.83, 0.13, 0.01, 0.06, 1.04)

/datum/interdiction_effects
	/// The room and origin are fixed for the duration of an interdiction trial.
	var/area/room
	var/turf/origin
	var/list/mob/living/carbon/human/viewers = list()
	var/list/blurred_planes = list()
	var/list/obj/effect/temp_visual/interdiction_projection/arrival_projections = list()
	var/list/obj/effect/temp_visual/interdiction_projection/arrival_echoes = list()
	var/list/obj/effect/temp_visual/interdiction_projection/passing_projections = list()
	var/obj/effect/temp_visual/phase/rift/hivebot_breach/escape/escape_projection
	var/turf/hauler_approach
	var/datum/beam/hauler_tether
	var/datum/sound_token/field_sound
	var/datum/sound_token/trial_music
	var/datum/sound_token/charge_sound
	var/transit_active = FALSE
	var/landing_started = FALSE
	var/next_passing_convoy_at
	var/static/list/passing_sprites = list("hivebot", "hivebotranged", "hivebotguardian", "hivebotmarksman", "hivebotdestroyer")

/datum/interdiction_effects/New(turf/deployment_turf)
	. = ..()
	origin = deployment_turf
	room = get_area(origin)
	RegisterSignal(room, COMSIG_AREA_ENTERED, PROC_REF(on_entered))
	RegisterSignal(room, COMSIG_AREA_EXITED, PROC_REF(on_exited))
	next_passing_convoy_at = world.time + 3 SECONDS
	update_viewers()

/datum/interdiction_effects/Destroy()
	UnregisterSignal(room, list(COMSIG_AREA_ENTERED, COMSIG_AREA_EXITED))
	QDEL_NULL(field_sound)
	QDEL_NULL(trial_music)
	stop_charging_sound()
	clear_arrival()
	QDEL_LIST(passing_projections)
	for(var/mob/living/carbon/human/viewer as anything in viewers.Copy())
		remove_viewer(viewer)
	room = null
	origin = null
	return ..()

/datum/interdiction_effects/proc/on_entered(datum/source, atom/movable/arrived)
	SIGNAL_HANDLER
	if(ishuman(arrived))
		add_viewer(arrived)

/datum/interdiction_effects/proc/on_exited(datum/source, atom/movable/departed)
	SIGNAL_HANDLER
	if(departed in viewers)
		remove_viewer(departed)

/datum/interdiction_effects/proc/on_viewer_logout(mob/living/carbon/human/viewer)
	SIGNAL_HANDLER
	remove_viewer(viewer, fade = FALSE)

/datum/interdiction_effects/proc/update_viewers()
	for(var/mob/living/carbon/human/viewer as anything in viewers.Copy())
		if(QDELETED(viewer) || !viewer.client || get_area(viewer) != room)
			remove_viewer(viewer)
	for(var/client/player in GLOB.clients)
		var/mob/living/carbon/human/viewer = player.mob
		if(istype(viewer) && get_area(viewer) == room)
			add_viewer(viewer)

/datum/interdiction_effects/proc/add_viewer(mob/living/carbon/human/viewer)
	if(!viewer.client)
		return
	if(!(viewer in viewers))
		viewers += viewer
		viewer.add_client_color(/datum/client_color/interdiction)
		RegisterSignal(viewer, COMSIG_MOB_LOGOUT, PROC_REF(on_viewer_logout))
	update_viewer_blur(viewer)

/datum/interdiction_effects/proc/remove_viewer(mob/living/carbon/human/viewer, fade = TRUE)
	var/atom/movable/screen/plane_master/old_plate = blurred_planes[viewer]
	old_plate?.remove_filter("interdiction_transit")
	blurred_planes -= viewer
	viewers -= viewer
	if(!QDELETED(viewer))
		UnregisterSignal(viewer, COMSIG_MOB_LOGOUT)
		viewer.remove_client_color(/datum/client_color/interdiction, fade_to_default = fade)

/datum/interdiction_effects/proc/update_viewer_blur(mob/living/carbon/human/viewer)
	var/atom/movable/screen/plane_master/old_plate = blurred_planes[viewer]
	var/atom/movable/screen/plane_master/new_plate
	if(transit_active)
		new_plate = viewer.hud_used?.plane_masters["[RENDER_PLANE_GAME]"]
	if(old_plate == new_plate)
		return
	old_plate?.remove_filter("interdiction_transit")
	blurred_planes -= viewer
	if(new_plate)
		new_plate.add_filter("interdiction_transit", 13, gauss_blur_filter(0.65))
		blurred_planes[viewer] = new_plate

/datum/interdiction_effects/proc/update()
	update_viewers()
	if(!field_sound)
		field_sound = GLOB.sound_player.PlayLoopingSound(origin, src, 'sound/effects/interdiction/cc0/spacecraft_hum.ogg', volume = 24, range = 8, falloff = 0.8)
	for(var/obj/effect/temp_visual/interdiction_projection/projection as anything in passing_projections.Copy())
		if(QDELETED(projection))
			passing_projections -= projection
	if(world.time >= next_passing_convoy_at)
		var/horizontal = prob(65)
		var/ship_count = rand(3, 5)
		show_passing_convoy(horizontal, ship_count)
		show_passing_convoy(!horizontal, ship_count, rand(8, 14))
		next_passing_convoy_at = world.time + rand(34, 51)

/datum/interdiction_effects/proc/start_trial_music()
	trial_music = GLOB.sound_player.PlayLoopingSound(origin, "[REF(src)]-music", 'sound/effects/interdiction/enter_darkness.ogg', volume = 50, range = 16, falloff = 14, sound_type = ASFX_MUSIC)

/// Sustain the field while it waits for a valid capture, then raise the hum as the pull approaches.
/datum/interdiction_effects/proc/charge_for_capture(capture_at)
	var/build_up = clamp(1 - (capture_at - world.time) / (10 SECONDS), 0, 1)
	var/volume = 12 + round(18 * build_up)
	if(!charge_sound)
		charge_sound = GLOB.sound_player.PlayLoopingSound(origin, "[REF(src)]-charge", 'sound/effects/interdiction/field_charge_loop.ogg', volume = volume, range = 8, falloff = 0.8)
	else if(charge_sound.sound.volume != volume)
		charge_sound.sound.volume = volume
		charge_sound.process()

/datum/interdiction_effects/proc/stop_charging_sound()
	QDEL_NULL(charge_sound)

/datum/interdiction_effects/proc/show_passing_convoy(horizontal, ship_count, start_delay = 0)
	var/travel_sign = pick(-1, 1)
	var/lane = pick(-4, -3, 3, 4) * world.icon_size
	for(var/index in 1 to ship_count)
		var/offset = (index - 1) * 20
		var/cross_offset = lane + (index % 2) * 15
		var/start_offset = -travel_sign * (260 + offset)
		var/end_offset = travel_sign * (260 - offset)
		var/appearance_state = pick(passing_sprites)
		show_passing_ship(appearance_state, horizontal, cross_offset, start_offset, end_offset, travel_sign, INTERDICTION_PROJECTION_ALPHA, start_delay, lead_ship = (index == 1))
		if(index % 2)
			var/trail_offset = INTERDICTION_AFTERIMAGE_OFFSET * travel_sign
			show_passing_ship(appearance_state, horizontal, cross_offset, start_offset - trail_offset, end_offset - trail_offset, travel_sign, INTERDICTION_AFTERIMAGE_ALPHA, start_delay)

/datum/interdiction_effects/proc/show_passing_ship(appearance_state, horizontal, lane, start_offset, end_offset, travel_sign, opacity, start_delay, lead_ship = FALSE)
	var/entry_offset = start_offset + 45 * travel_sign
	var/obj/effect/temp_visual/interdiction_projection/projection = new /obj/effect/temp_visual/interdiction_projection(origin, appearance_state)
	projection.layer = BEAM_PROJECTILE_LAYER - 0.25
	projection.pixel_x = horizontal ? start_offset : lane
	projection.pixel_y = horizontal ? lane : start_offset
	passing_projections += projection
	animate(projection, alpha = 0, time = start_delay)
	animate(pixel_x = horizontal ? entry_offset : lane, pixel_y = horizontal ? lane : entry_offset, alpha = opacity, time = INTERDICTION_PASS_FADE_IN)
	animate(pixel_x = horizontal ? end_offset : lane, pixel_y = horizontal ? lane : end_offset, time = INTERDICTION_PASS_GLIDE, easing = LINEAR_EASING)
	animate(alpha = 0, time = INTERDICTION_PASS_FADE_OUT)
	if(lead_ship)
		projection.start_flight_audio(horizontal, lane, start_offset, entry_offset, end_offset, INTERDICTION_PASS_FADE_IN, INTERDICTION_PASS_GLIDE, start_delay)
	QDEL_IN(projection, start_delay + INTERDICTION_PASS_FADE_IN + INTERDICTION_PASS_GLIDE + INTERDICTION_PASS_FADE_OUT)

/datum/interdiction_effects/proc/begin_arrival(list/wave_types, turf/hauler_exit, time_until_capture)
	transit_active = TRUE
	for(var/mob/living/carbon/human/viewer as anything in viewers)
		update_viewer_blur(viewer)
	var/horizontal = TRUE
	var/travel_sign = pick(-1, 1)
	var/front = travel_sign * 3 * world.icon_size
	var/cross_axis = 2 * world.icon_size
	if(hauler_exit)
		hauler_approach = get_step(hauler_exit, get_dir(hauler_exit, origin)) || hauler_exit
		var/delta_x = hauler_approach.x - origin.x
		var/delta_y = hauler_approach.y - origin.y
		horizontal = abs(hauler_exit.x - origin.x) >= abs(hauler_exit.y - origin.y)
		travel_sign = (horizontal ? hauler_exit.x - origin.x : hauler_exit.y - origin.y) < 0 ? -1 : 1
		front = (horizontal ? delta_x : delta_y) * world.icon_size
		cross_axis = (horizontal ? delta_y : delta_x) * world.icon_size
		escape_projection = new(hauler_exit)
		playsound(hauler_exit, 'sound/effects/phasein.ogg', 25, FALSE, ignore_walls = FALSE)

	var/fade_in_time = 0.8 SECONDS
	var/flight_to_capture = time_until_capture - fade_in_time
	// Leave room for a late server tick so capture always interrupts a moving formation.
	var/glide_time = flight_to_capture + 1 SECOND

	// The last bot in the final wave is the lead hauler in the moving formation.
	for(var/index in 1 to length(wave_types))
		var/mob/living/simple_animal/hostile/hivebot/bot_type = wave_types[index]
		var/order = index - 1
		if(hauler_exit)
			order = index == length(wave_types) ? 0 : index
		var/start_offset = -travel_sign * (160 + order * 22)
		var/end_offset = front - travel_sign * order * 25
		var/lane = cross_axis + (order % 3 == 0 ? 0 : (order % 3 == 1 ? 25 : -25))
		var/obj/effect/temp_visual/interdiction_projection/projection = new(origin, initial(bot_type.icon_state))
		arrival_projections += projection
		projection.pixel_x = horizontal ? start_offset : lane
		projection.pixel_y = horizontal ? lane : start_offset
		var/entry_offset = start_offset + 32 * travel_sign
		var/glide_end = entry_offset + (end_offset - entry_offset) * glide_time / flight_to_capture
		animate(projection, pixel_x = horizontal ? entry_offset : lane, pixel_y = horizontal ? lane : entry_offset, alpha = INTERDICTION_PROJECTION_ALPHA, time = fade_in_time)
		animate(pixel_x = horizontal ? glide_end : lane, pixel_y = horizontal ? lane : glide_end, time = glide_time, easing = LINEAR_EASING)
		if(!order)
			projection.start_flight_audio(horizontal, lane, start_offset, entry_offset, glide_end, fade_in_time, glide_time, volume = 40)
		if(index % 2)
			var/obj/effect/temp_visual/interdiction_projection/echo = new(origin, initial(bot_type.icon_state))
			arrival_echoes += echo
			echo.pixel_x = horizontal ? start_offset - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign : lane
			echo.pixel_y = horizontal ? lane : start_offset - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign
			animate(echo, pixel_x = horizontal ? entry_offset - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign : lane, pixel_y = horizontal ? lane : entry_offset - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign, alpha = INTERDICTION_AFTERIMAGE_ALPHA, time = fade_in_time)
			animate(pixel_x = horizontal ? glide_end - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign : lane, pixel_y = horizontal ? lane : glide_end - INTERDICTION_AFTERIMAGE_OFFSET * travel_sign, time = glide_time, easing = LINEAR_EASING)

/datum/interdiction_effects/proc/pull_in_convoy(list/marked_turfs)
	landing_started = TRUE
	var/turf/capture_turf = origin
	var/capture_sound = hauler_approach ? 'sound/effects/interdiction/cc-by-4.0/blackhole_inhale.ogg' : 'sound/effects/interdiction/cc-by-4.0/magnetic_implosion.ogg'
	if(hauler_approach)
		hauler_tether = origin.Beam(hauler_approach, "lightning3", 'icons/effects/effects.dmi', time = 8, maxdistance = 8, beam_datum_type = /datum/beam/held)
	for(var/obj/effect/temp_visual/interdiction_projection/echo in arrival_echoes)
		animate(echo, alpha = 0, time = 0.6 SECONDS, flags = ANIMATION_PARALLEL)
	for(var/index in 1 to length(arrival_projections))
		var/obj/effect/temp_visual/interdiction_projection/projection = arrival_projections[index]
		var/turf/destination = marked_turfs[index]
		if(QDELETED(projection) || !destination)
			continue
		if(projection.flight_audio_anchor)
			capture_turf = get_turf(projection.flight_audio_anchor) || origin
			projection.stop_flight_audio()
		animate(projection, pixel_x = (destination.x - origin.x) * world.icon_size, pixel_y = (destination.y - origin.y) * world.icon_size, alpha = 255, time = 0.6 SECONDS, easing = QUAD_EASING | EASE_OUT)
	playsound(capture_turf, capture_sound, 45, FALSE, ignore_walls = FALSE)

/datum/interdiction_effects/proc/clear_arrival()
	QDEL_LIST(arrival_projections)
	QDEL_LIST(arrival_echoes)
	QDEL_NULL(escape_projection)
	QDEL_NULL(hauler_tether)
	hauler_approach = null
	landing_started = FALSE
	if(transit_active)
		transit_active = FALSE
		for(var/mob/living/carbon/human/viewer as anything in viewers)
			update_viewer_blur(viewer)

/obj/effect/temp_visual/interdiction_projection
	name = "hivebot transit image"
	icon = 'icons/mob/npc/hivebot.dmi'
	icon_state = "hivebot"
	plane = ABOVE_LIGHTING_PLANE
	layer = BEAM_PROJECTILE_LAYER
	blend_mode = BLEND_OVERLAY
	alpha = 0
	duration = 12 SECONDS
	randomdir = FALSE

	var/obj/effect/flight_audio_anchor
	var/datum/sound_token/flight_sound
	var/flight_audio_timer
	var/flight_starts_at
	var/flight_horizontal
	var/flight_lane
	var/flight_start_offset
	var/flight_entry_offset
	var/flight_end_offset
	var/flight_entry_time
	var/flight_glide_time
	var/flight_volume

/obj/effect/temp_visual/interdiction_projection/Initialize(mapload, appearance_state)
	icon_state = appearance_state
	return ..(mapload)

/obj/effect/temp_visual/interdiction_projection/Destroy()
	stop_flight_audio()
	return ..()

/// Only the lead ship emits audio. Its separate anchor follows the visual tween in world coordinates.
/obj/effect/temp_visual/interdiction_projection/proc/start_flight_audio(horizontal, lane, start_offset, entry_offset, end_offset, entry_time, glide_time, start_delay = 0, volume = 32)
	flight_horizontal = horizontal
	flight_lane = lane
	flight_start_offset = start_offset
	flight_entry_offset = entry_offset
	flight_end_offset = end_offset
	flight_entry_time = entry_time
	flight_glide_time = glide_time
	flight_volume = volume
	flight_starts_at = world.time + start_delay
	update_flight_audio()
	flight_audio_timer = addtimer(CALLBACK(src, PROC_REF(update_flight_audio)), 0.2 SECONDS, TIMER_LOOP | TIMER_STOPPABLE | TIMER_DELETE_ME)

/obj/effect/temp_visual/interdiction_projection/proc/update_flight_audio()
	var/elapsed = world.time - flight_starts_at
	if(elapsed < 0)
		return
	var/offset = flight_entry_offset + (flight_end_offset - flight_entry_offset) * clamp((elapsed - flight_entry_time) / flight_glide_time, 0, 1)
	if(elapsed < flight_entry_time)
		offset = flight_start_offset + (flight_entry_offset - flight_start_offset) * elapsed / flight_entry_time
	var/x_offset = flight_horizontal ? offset : flight_lane
	var/y_offset = flight_horizontal ? flight_lane : offset
	var/turf/origin = get_turf(src)
	var/x = clamp(origin.x + round(x_offset / world.icon_size + 0.5), 1, world.maxx)
	var/y = clamp(origin.y + round(y_offset / world.icon_size + 0.5), 1, world.maxy)
	var/turf/audio_turf = locate(x, y, origin.z)
	if(!flight_audio_anchor)
		flight_audio_anchor = new /obj/effect(audio_turf)
		flight_audio_anchor.invisibility = INVISIBILITY_ABSTRACT
		flight_sound = GLOB.sound_player.PlayLoopingSound(flight_audio_anchor, src, 'sound/effects/interdiction/cc0/alien_fleet_loop.ogg', volume = flight_volume, range = 8, falloff = 0.7, frequency = rand(18500, 22500))
	else if(flight_audio_anchor.loc != audio_turf)
		flight_audio_anchor.forceMove(audio_turf)
		flight_sound.process()

/obj/effect/temp_visual/interdiction_projection/proc/stop_flight_audio()
	if(flight_audio_timer)
		deltimer(flight_audio_timer)
		flight_audio_timer = null
	QDEL_NULL(flight_sound)
	QDEL_NULL(flight_audio_anchor)

/obj/effect/temp_visual/interdiction_particles
	name = "bluespace particles"
	icon = null
	plane = ABOVE_LIGHTING_PLANE
	layer = BEAM_PROJECTILE_LAYER
	duration = 12
	randomdir = FALSE

/obj/effect/temp_visual/interdiction_particles/Initialize()
	. = ..()
	particles = new /particles/interdiction_warp
	addtimer(CALLBACK(src, PROC_REF(stop_emitting)), 2)

/obj/effect/temp_visual/interdiction_particles/proc/stop_emitting()
	particles.spawning = 0

/particles/interdiction_warp
	icon = 'icons/effects/particles.dmi'
	icon_state = "dot"
	width = 96
	height = 96
	count = 27
	spawning = 12
	lifespan = 8
	fade = 5
	scale = 1.4
	friction = 0.15
	position = generator("circle", 0, 3)
	velocity = generator("circle", 1.5, 4)

#undef INTERDICTION_PROJECTION_ALPHA
#undef INTERDICTION_AFTERIMAGE_ALPHA
#undef INTERDICTION_AFTERIMAGE_OFFSET
#undef INTERDICTION_PASS_FADE_IN
#undef INTERDICTION_PASS_GLIDE
#undef INTERDICTION_PASS_FADE_OUT
