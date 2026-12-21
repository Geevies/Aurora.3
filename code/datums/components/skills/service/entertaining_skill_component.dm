// Adapted from Azure Peak's bardic inspiration and melody (code/modules/spells/spell_types/bardic).
#define MUSIC_MORALE_PER_RANK 3
#define MUSIC_ENSEMBLE_BONUS 3
#define MUSIC_LISTENERS_PER_LEVEL 2
#define MUSIC_REST_LIMIT (5 SECONDS)

/datum/moodlet/live_music
	moodlet_descriptor = SPAN_GOOD("Listening to live music")
	initial_descriptor = SPAN_GOOD("The live music lifts your spirits.")
	duration = MUSIC_REST_LIMIT

/datum/component/skill/entertaining
	/// A performer can maintain one audience, even when several instruments are within reach.
	var/datum/synthesized_song/song
	/// Shared by the entertainers started together by the instrument synchronizer.
	var/list/datum/component/skill/entertaining/ensemble
	/// Maps each participating mob to its own live music moodlet.
	var/list/audience = list()
	/// Snapshot of the actual sound token's recipients, including their instrument sound preferences.
	var/list/mob/listeners
	/// World time of the last sampled note. Brief rests do not interrupt the performance.
	var/last_note_at

/datum/component/skill/entertaining/Destroy(force)
	end_performance()
	return ..()

/// Only manual playback by an active musician counts. Ordinary playback can continue independently.
/datum/component/skill/entertaining/proc/can_perform(datum/synthesized_song/performance)
	var/mob/living/performer = parent
	if (!istype(performer) || !performer.is_client_active() || performer.incapacitated() || skill_level < SKILL_LEVEL_FAMILIAR)
		return FALSE
	if (!performance?.playing || performance.autorepeat || performance.player.volume <= 0)
		return FALSE

	var/obj/instrument = performance.player.actual_instrument
	if (istype(instrument, /obj/item/synthesized_instrument))
		return performer.is_holding(instrument)
	return istype(instrument, /obj/structure/synthesized_instrument) && instrument.anchored && performer.Adjacent(instrument)

/datum/component/skill/entertaining/proc/start_performance(datum/synthesized_song/song, list/ensemble)
	if (src.song || !can_perform(song))
		return

	src.song = song
	song.entertainer = src
	src.ensemble = ensemble
	ensemble += src
	START_PROCESSING(SSprocessing, src)

/datum/component/skill/entertaining/proc/end_performance()
	if (!song)
		return

	STOP_PROCESSING(SSprocessing, src)
	song.entertainer = null
	song = null
	ensemble -= src
	ensemble = null
	listeners = null
	last_note_at = null
	QDEL_LIST_ASSOC_VAL(audience)

/// Sample at most once a second, regardless of tempo or the number of notes in a chord.
/datum/component/skill/entertaining/proc/note_played(list/recipients)
	if (!isnull(last_note_at) && world.time < last_note_at + 1 SECOND)
		return

	var/first_note = isnull(last_note_at)
	last_note_at = world.time
	// Instrument sound can carry through walls. Only invite people in the local audience.
	var/mob/living/performer = parent
	listeners = recipients & hearers(DEFAULT_MESSAGE_RANGE, performer)
	if (!first_note)
		return

	for (var/mob/living/listener in listeners)
		var/link = audience_link(listener)
		if (link)
			listener.notify_message(link, 30 SECONDS, key = "live_music_[REF(src)]")

/datum/component/skill/entertaining/proc/can_listen(mob/living/listener)
	if (!istype(listener) || listener == parent || listener.incapacitated(INCAPACITATION_KNOCKOUT) || !listener.can_hear())
		return FALSE
	if (!(listener in listeners) || world.time > last_note_at + MUSIC_REST_LIMIT)
		return FALSE

	var/mob/living/performer = parent
	return can_perform(song) && listener.z == performer.z && get_dist(listener, performer) <= DEFAULT_MESSAGE_RANGE

/// Used for both the initial invitation and late arrivals examining the musician.
/datum/component/skill/entertaining/proc/audience_link(mob/user)
	if (!song || !can_listen(user) || !user.GetComponent(MORALE_COMPONENT))
		return

	var/joining = !(user in audience)
	var/action = joining ? "Join" : "Leave"
	return SPAN_NOTICE("[parent] is playing \the [song.player.actual_instrument]. <a href='byond://?src=[REF(src)];performance=[song.playback_id];join=[joining]'>[action] audience</a>")

/datum/component/skill/entertaining/Topic(href, href_list)
	. = ..()
	if (. || !isliving(usr))
		return
	if (!song || href_list["performance"] != "[song.playback_id]")
		to_chat(usr, SPAN_NOTICE("That performance has ended."))
		return
	if (href_list["join"] == "1")
		join_audience(usr)
	else if (href_list["join"] == "0" && (usr in audience))
		leave_audience(usr)
		to_chat(usr, SPAN_NOTICE("You leave [parent]'s audience."))

/datum/component/skill/entertaining/proc/join_audience(mob/living/listener)
	if (!can_listen(listener))
		to_chat(listener, SPAN_WARNING("You can no longer hear that performance."))
		return

	var/datum/component/morale/morale = listener.GetComponent(MORALE_COMPONENT)
	if (!morale || (listener in audience))
		return
	if (locate(/datum/moodlet/live_music) in morale.moodlets)
		to_chat(listener, SPAN_NOTICE("Leave your current audience first."))
		return
	if (length(audience) >= MUSIC_LISTENERS_PER_LEVEL * skill_level)
		to_chat(listener, SPAN_NOTICE("[parent]'s audience is full."))
		return

	audience[listener] = morale.load_moodlet(/datum/moodlet/live_music, morale_bonus(listener))
	to_chat(listener, audience_link(listener))

/datum/component/skill/entertaining/proc/leave_audience(mob/living/listener)
	var/datum/moodlet/live_music/music = audience[listener]
	audience -= listener
	qdel(music)

/// Count a second audible performer once, regardless of the size of the ensemble.
/datum/component/skill/entertaining/proc/morale_bonus(mob/living/listener)
	var/bonus = (skill_level - SKILL_LEVEL_UNFAMILIAR) * MUSIC_MORALE_PER_RANK
	for (var/datum/component/skill/entertaining/partner as anything in ensemble)
		if (partner != src && partner.can_listen(listener))
			return bonus + MUSIC_ENSEMBLE_BONUS
	return bonus

/datum/component/skill/entertaining/process(seconds_per_tick)
	if (!can_perform(song))
		end_performance()
		return

	if (length(listeners) && world.time > last_note_at + MUSIC_REST_LIMIT)
		listeners.Cut()

	for (var/mob/living/listener as anything in audience)
		var/datum/moodlet/live_music/music = audience[listener]
		if (QDELETED(listener) || QDELETED(music) || !can_listen(listener))
			leave_audience(listener)
			continue

		var/bonus = morale_bonus(listener)
		if (bonus != music.get_morale_modifier())
			music.set_moodlet(bonus)
		music.refresh_moodlet()

#undef MUSIC_MORALE_PER_RANK
#undef MUSIC_ENSEMBLE_BONUS
#undef MUSIC_LISTENERS_PER_LEVEL
#undef MUSIC_REST_LIMIT
