/datum/musical_event
	var/datum/sound_player/source
	var/time = 0
	var/new_volume = 100
	var/datum/sound_token/token
	var/sound_id


/datum/musical_event/New(datum/sound_player/source, datum/sound_token/token, time, volume)
	src.source = source
	src.token = token
	src.time = time
	src.new_volume = volume



/datum/musical_event/Destroy()
	source = null
	token = null
	return ..()


/datum/musical_event/proc/tick()
	if (!(istype(token) && istype(source)))
		return
	if (src.new_volume > 0) src.update_sound()
	else src.destroy_sound()



/datum/musical_event/proc/update_sound()
	src.token.SetVolume(new_volume)


/datum/musical_event/proc/destroy_sound()
	// There may be several volume events for the same note when playback is interrupted.
	if (QDELETED(token))
		return
	source.song.available_channels += 1
	QDEL_NULL(token)


/datum/musical_event_manager
	var/list/datum/musical_event/events = list()
	var/suspended = 0
	var/active = 0

/datum/musical_event_manager/Destroy(force)
	deactivate()
	QDEL_LIST(events)
	return ..()

/datum/musical_event_manager/proc/push_event(datum/sound_player/source, datum/sound_token/token, time, volume)
	if (istype(source) && istype(token) && volume >= 0 && volume <= 100)
		src.events += new /datum/musical_event(source, token, time, volume)
		if (!active)
			active = TRUE
			addtimer(CALLBACK(src, PROC_REF(handle_events)), 0)



/datum/musical_event_manager/proc/handle_events()
	var/list/datum/musical_event/left_events = list()
	// Let the last notes decay after a song finishes. A rapid restart reuses this loop.
	while (length(events))
		left_events.Cut()
		if (!src.suspended)
			for (var/datum/musical_event/event in src.events)
				event.time -= world.tick_lag
				if (event.time <= 0)
					event.tick()
				else left_events += event
			src.events.Cut()
			src.events += left_events
		sleep(world.tick_lag) // High priority
	active = FALSE

/datum/musical_event_manager/proc/deactivate()
	for (var/datum/musical_event/event in src.events)
		event.destroy_sound()
	src.events.Cut()
	src.suspended = 0


/datum/musical_event_manager/proc/is_overloaded()
	return src.events.len > GLOB.musical_config.max_events
