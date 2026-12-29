/// Only server-defined keys can be written. Labels can change without renaming saved keys.
/proc/game_settings()
	var/static/list/registry
	if(!registry)
		registry = list()
		for(var/singleton/game_setting/definition as anything in GET_SINGLETON_SUBTYPE_LIST(/singleton/game_setting))
			if(!definition.setting_key || registry[definition.setting_key])
				CRASH("Missing or duplicate setting key for [definition.type]")
			if(!(definition.scopes in list(SETTING_PLAYER, SETTING_CHARACTER, SETTING_PLAYER | SETTING_CHARACTER, SETTING_SESSION)))
				CRASH("Invalid setting scopes for [definition.type]")
			registry[definition.setting_key] = definition
	return registry

ABSTRACT_TYPE(/singleton/game_setting)
	var/setting_key
	var/label
	var/scopes = SETTING_PLAYER
	var/default_value
	var/list/choices
	var/has_legacy = FALSE
	var/section = "Display"
	var/note

/singleton/game_setting/proc/accepts(value)
	return istext(value) && (value in choices)

/singleton/game_setting/proc/legacy_value(datum/preferences/prefs)
	return null

/// Import old saves in memory. Only an explicit change needs a database write.
/singleton/game_setting/proc/restore_legacy(datum/preferences/prefs, datum/setting_values/options)
	if(!has_legacy)
		return
	if(isnull(options.values[setting_key]))
		var/old_value = legacy_value(prefs)
		options.values[setting_key] = accepts(old_value) ? old_value : default_value
	apply_editor(prefs, options.values[setting_key])

/singleton/game_setting/proc/apply_editor(datum/preferences/prefs, value)
	return

/singleton/game_setting/proc/apply_live(mob/body, value)
	return

/singleton/game_setting/magazine
	setting_key = SETTING_MAGAZINE
	label = "Magazine retention"
	scopes = SETTING_PLAYER | SETTING_CHARACTER
	section = "Combat"
	default_value = "Retain"
	choices = list("Retain", "Hold", "Drop", "Toss")
	note = "Applies to trained firearms users on servers with tactical reloads."

// Combat Skills Rework #23495 supplies both the component field and the trained-only verb.
#ifdef MAG_RETENTION_RETAIN
/singleton/game_setting/magazine/apply_live(mob/body, value)
	var/datum/component/skill/firearms/firearms = body.GetComponent(FIREARMS_SKILL_COMPONENT)
	if(firearms && firearms.skill_level >= SKILL_LEVEL_TRAINED)
		firearms.magazine_retention = value

// The component adds a specific /mob/proc path. Register the saving wrapper explicitly
// because calling that path bypasses a subtype override.
/datum/component/skill/firearms/RegisterWithParent()
	. = ..()
	if(ishuman(parent) && skill_level >= SKILL_LEVEL_TRAINED)
		remove_verb(parent, /mob/proc/set_magazine_retention)
		add_verb(parent, /mob/living/carbon/human/proc/choose_magazine_retention)

/datum/component/skill/firearms/UnregisterFromParent()
	if(ishuman(parent))
		remove_verb(parent, /mob/living/carbon/human/proc/choose_magazine_retention)
	return ..()

/mob/living/carbon/human/proc/choose_magazine_retention()
	set name = "Set Magazine Retention"
	set category = "IC"
	set desc = "Choose what to do with old magazines during a tactical reload or weapon unload."

	var/datum/component/skill/firearms/firearms = GetComponent(FIREARMS_SKILL_COMPONENT)
	if(!firearms || firearms.skill_level < SKILL_LEVEL_TRAINED)
		return
	var/before = firearms.magazine_retention
	var/client/owner = client
	call(src, /mob/proc/set_magazine_retention)()
	if(client == owner && !QDELETED(firearms) && firearms == GetComponent(FIREARMS_SKILL_COMPONENT) && firearms.magazine_retention != before)
		set_character_setting(SETTING_MAGAZINE, firearms.magazine_retention)
#endif

/singleton/game_setting/zoom
	setting_key = SETTING_ZOOM
	label = "View zoom"
	default_value = "Default"
	choices = list("Default" = 0, "Low" = 3, "Medium" = 6, "High" = 10, "Extreme" = 15)

/singleton/game_setting/zoom/apply_live(mob/body, value)
	apply_zoom(body?.client, value)

/singleton/game_setting/zoom/proc/apply_zoom(client/target, value)
	if(target && accepts(value))
		winset(target, "mapwindow.map", "zoom=[choices[value]]")

/singleton/game_setting/hiss
	setting_key = SETTING_HISS
	label = "Auto-hiss"
	section = "Speech"
	scopes = SETTING_CHARACTER
	default_value = "Disabled"
	choices = list("Disabled" = AUTOHISS_OFF, "Basic" = AUTOHISS_BASIC, "Full" = AUTOHISS_FULL)
	has_legacy = TRUE

/singleton/game_setting/hiss/legacy_value(datum/preferences/prefs)
	return choices[clamp(prefs.autohiss_setting, AUTOHISS_OFF, AUTOHISS_NUM - 1) + 1]

/singleton/game_setting/hiss/apply_editor(datum/preferences/prefs, value)
	prefs.autohiss_setting = choices[value]

/singleton/game_setting/hiss/apply_live(mob/body, value)
	if(body.client)
		body.client.autohiss_mode = choices[value]

/singleton/game_setting/language
	setting_key = SETTING_LANGUAGE
	label = "Spoken language"
	section = "Speech"
	scopes = SETTING_CHARACTER
	note = "Use Set Default Language in game to remember a language your character speaks."

/singleton/game_setting/language/accepts(value)
	return istext(value) && !!GLOB.all_languages[value]

/singleton/game_setting/language/apply_live(mob/body, value)
	var/mob/living/carbon/human/human = body
	if(!istype(human))
		return
	if(isnull(value))
		human.set_default_language(null)
		return
	var/datum/language/language = GLOB.all_languages[value]
	if(language && (language in human.languages) && human.can_speak(language))
		human.set_default_language(language)

/singleton/game_setting/radio_slot
	setting_key = SETTING_RADIO_SLOT
	label = "Primary radio slot"
	section = "Equipment"
	scopes = SETTING_CHARACTER
	default_value = "Left Ear"
	has_legacy = TRUE

/singleton/game_setting/radio_slot/Initialize()
	. = ..()
	choices = GLOB.primary_radio_slot_choice

/singleton/game_setting/radio_slot/legacy_value(datum/preferences/prefs)
	return prefs.primary_radio_slot

/singleton/game_setting/radio_slot/apply_editor(datum/preferences/prefs, value)
	prefs.primary_radio_slot = value

/singleton/game_setting/sensors
	setting_key = SETTING_SENSORS
	label = "Suit sensors at spawn"
	section = "Equipment"
	scopes = SETTING_CHARACTER
	choices = SUIT_SENSOR_MODES
	default_value = "Off"
	has_legacy = TRUE

/singleton/game_setting/sensors/legacy_value(datum/preferences/prefs)
	return prefs.sensor_setting

/singleton/game_setting/sensors/apply_editor(datum/preferences/prefs, value)
	prefs.sensor_setting = value

/// An example of a setting that is never part of a saved player or character.
/singleton/game_setting/sfx_tab
	setting_key = SETTING_SFX_TAB
	label = "SFX verb tab"
	section = "Sound"
	scopes = SETTING_SESSION
	choices = list("On", "Off")
	default_value = "Off"

/singleton/game_setting/sfx_tab/apply_live(mob/body, value)
	if(!body.client)
		return
	if(value == "On")
		add_verb(body.client, GLOB.sfx_toggles)
	else
		remove_verb(body.client, GLOB.sfx_toggles)

/// Keep frequent checks on their existing bitfields. The field and mask come only from code.
ABSTRACT_TYPE(/singleton/game_setting/flag)
	choices = list("On", "Off")
	default_value = "On"
	has_legacy = TRUE
	var/field = "toggles_secondary"
	var/mask

/singleton/game_setting/flag/legacy_value(datum/preferences/prefs)
	return (prefs.vars[field] & mask) ? "On" : "Off"

/singleton/game_setting/flag/apply_editor(datum/preferences/prefs, value)
	if(value == "On")
		prefs.vars[field] |= mask
	else
		prefs.vars[field] &= ~mask

/datum/preferences/proc/toggle_setting(setting_key)
	var/singleton/game_setting/flag/definition = game_settings()[setting_key]
	if(!istype(definition))
		return FALSE
	return set_setting(setting_key, definition.legacy_value(src) == "On" ? "Off" : "On", account_options)

ABSTRACT_TYPE(/singleton/game_setting/flag/ghost)
	field = "toggles"
	section = "Ghost"

ABSTRACT_TYPE(/singleton/game_setting/flag/sound)
	field = "sfx_toggles"
	section = "Sound"

/singleton/game_setting/flag/sound/apply_live(mob/body, value)
	if(!body.client || value != "Off")
		return
	switch(mask)
		if(ASFX_AMBIENCE)
			body.client << sound(null, repeat = 0, wait = 0, volume = 0, channel = 2)
		if(ASFX_HUM)
			body.client << sound(null, repeat = 0, wait = 0, volume = 0, channel = 3)
			body.client.ambient_hum_playing = FALSE
		if(ASFX_MUSIC)
			body.client << sound(null, repeat = 0, wait = 0, volume = 0, channel = 4)

/singleton/game_setting/flag/item_outlines
	setting_key = "item_outlines"
	label = "Item outlines"
	mask = SEE_ITEM_OUTLINES

/singleton/game_setting/flag/hide_tooltips
	setting_key = "hide_tooltips"
	label = "Hide item tooltips"
	mask = HIDE_ITEM_TOOLTIPS
	default_value = "Off"

/singleton/game_setting/flag/progress_bars
	setting_key = "progress_bars"
	label = "Progress bars"
	mask = PROGRESS_BARS

/singleton/game_setting/flag/floating_messages
	setting_key = "floating_messages"
	label = "Floating messages"
	mask = FLOATING_MESSAGES

/singleton/game_setting/flag/accent_text
	setting_key = "accent_text"
	label = "Accent tags as text"
	mask = ACCENT_TAG_TEXT
	default_value = "Off"

/singleton/game_setting/flag/ghost/ghost_ears
	setting_key = "ghost_ears"
	label = "Ghost ears"
	mask = CHAT_GHOSTEARS

/singleton/game_setting/flag/ghost/ghost_sight
	setting_key = "ghost_sight"
	label = "Ghost sight"
	mask = CHAT_GHOSTSIGHT

/singleton/game_setting/flag/ghost/ghost_radio
	setting_key = "ghost_radio"
	label = "Ghost radio"
	mask = CHAT_GHOSTRADIO

/singleton/game_setting/flag/ghost/ghost_looc
	setting_key = "ghost_looc"
	label = "Observer LOOC"
	mask = CHAT_GHOSTLOOC

/singleton/game_setting/flag/sound/ambience
	setting_key = "ambience"
	label = "Ambience"
	mask = ASFX_AMBIENCE

/singleton/game_setting/flag/sound/ambient_hum
	setting_key = "ambient_hum"
	label = "Ambient hum"
	mask = ASFX_HUM

/singleton/game_setting/flag/sound/music
	setting_key = "music"
	label = "Music"
	mask = ASFX_MUSIC

/singleton/game_setting/flag/sound/console_ambience
	setting_key = "console_ambience"
	label = "Console ambience"
	mask = ASFX_CONSOLE_AMBIENCE

/singleton/game_setting/flag/sound/footsteps
	setting_key = "footsteps"
	label = "Footsteps"
	mask = ASFX_FOOTSTEPS

/singleton/game_setting/flag/sound/vote_alarm
	setting_key = "vote_alarm"
	label = "Vote alarm"
	mask = ASFX_VOTE

/singleton/game_setting/flag/sound/voices
	setting_key = "voices"
	label = "Message sounds"
	mask = ASFX_VOX

/singleton/game_setting/flag/sound/drop_sounds
	setting_key = "drop_sounds"
	label = "Dropping items"
	mask = ASFX_DROPSOUND

/singleton/game_setting/flag/sound/arcade
	setting_key = "arcade"
	label = "Arcade machines"
	mask = ASFX_ARCADE

/singleton/game_setting/flag/sound/radio
	setting_key = "radio"
	label = "Radio sounds"
	mask = ASFX_RADIO

/singleton/game_setting/flag/sound/instruments
	setting_key = "instruments"
	label = "Instruments"
	mask = ASFX_INSTRUMENT
