/// Client lifetime is deliberate. The preferences datum survives disconnects in GLOB.preferences_datums.
/client/var/datum/setting_values/session_options = new(null, SETTING_SESSION)

/// One settings scope. A body keeps its own character reference while the editor changes slots.
/datum/setting_values
	var/owner_ckey
	var/scope
	var/slot
	var/list/values = list()
	/// A null entry in a JSON merge patch removes an override.
	var/list/changes = list()

/datum/setting_values/New(owner_ckey, scope, slot)
	..()
	src.owner_ckey = owner_ckey
	src.scope = scope
	src.slot = slot

/datum/setting_values/proc/restore(raw)
	if(scope == SETTING_SESSION)
		return
	var/list/decoded = list()
	if(istext(raw))
		try
			decoded = json_decode(raw)
		catch(var/exception/error)
			log_debug("Could not decode saved settings: [error]")
			decoded = list()
	else if(islist(raw))
		decoded = raw
	values = list()
	if(islist(decoded))
		for(var/setting_key in decoded)
			if(!istext(setting_key))
				continue
			var/singleton/game_setting/definition = game_settings()[setting_key]
			if(definition && (definition.scopes & scope) && definition.accepts(decoded[setting_key]))
				values[setting_key] = decoded[setting_key]
	// Reloading after a failed write must preserve newer local choices, including resets.
	for(var/setting_key in changes)
		values[setting_key] = changes[setting_key]

/datum/setting_values/proc/change(setting_key, value)
	var/singleton/game_setting/definition = game_settings()[setting_key]
	if(!definition || !(definition.scopes & scope))
		return FALSE
	if(!isnull(value) && !definition.accepts(value))
		return FALSE
	if(values[setting_key] == value)
		return FALSE
	values[setting_key] = value
	if(scope != SETTING_SESSION)
		changes[setting_key] = value
	return TRUE

/// Patch only this owner's changed keys. Bulk character saves never write these columns.
/datum/setting_values/proc/write_patch(save_path)
	if(scope == SETTING_SESSION)
		return FALSE
	if(!length(changes))
		return TRUE
	if(!owner_ckey || (scope == SETTING_CHARACTER && !slot))
		return FALSE
	if(!GLOB.config.sql_saves)
		if(!save_path)
			return FALSE
		var/savefile/settings_file = new /savefile(save_path)
		if(!settings_file)
			return FALSE
		settings_file.cd = scope == SETTING_PLAYER ? "/" : "/character[slot]"
		var/field = scope == SETTING_PLAYER ? "player_settings" : "character_settings"
		var/list/stored
		settings_file[field] >> stored
		if(!islist(stored))
			stored = list()
		for(var/setting_key in changes)
			if(isnull(changes[setting_key]))
				stored -= setting_key
			else
				stored[setting_key] = changes[setting_key]
		settings_file[field] << stored
		changes.Cut()
		return TRUE

	if(!establish_db_connection(GLOB.dbcon))
		return FALSE
	var/list/params = list("owner" = owner_ckey, "patch" = json_encode(changes))
	var/DBQuery/query
	if(scope == SETTING_PLAYER)
		query = GLOB.dbcon.NewQuery({"INSERT INTO ss13_player_preferences (ckey, player_settings)
			VALUES (:owner:, JSON_MERGE_PATCH('{}', :patch:))
			ON DUPLICATE KEY UPDATE player_settings = JSON_MERGE_PATCH(COALESCE(player_settings, '{}'), :patch:)"})
	else
		params["slot"] = slot
		query = GLOB.dbcon.NewQuery({"UPDATE ss13_characters
			SET character_settings = JSON_MERGE_PATCH(COALESCE(character_settings, '{}'), :patch:)
			WHERE id = :slot: AND ckey = :owner: AND deleted_at IS NULL"})
	if(!query.Execute(params) || query.ErrorMsg())
		return FALSE
	// A deleted or unowned slot must never be reinserted by the preference queue.
	changes.Cut()
	return TRUE

/datum/preferences
	/// Transient columns populated by the existing category loaders.
	var/player_settings
	var/character_settings
	var/datum/setting_values/account_options
	var/datum/setting_values/character_options
	/// Slot identity is stable even when a player opens another character in Setup.
	var/list/setting_slots = list()
	var/list/pending_settings = list()
	var/settings_timer

/mob
	/// Bound during copy_to. Temporary bodies and previews cannot choose an arbitrary SQL target.
	var/datum/setting_values/spawn_settings

/datum/preferences/proc/load_account_settings()
	if(!account_options || account_options.owner_ckey != client?.ckey)
		account_options = new(client?.ckey, SETTING_PLAYER)
	account_options.restore(player_settings)
	player_settings = null
	for(var/singleton/game_setting/definition as anything in GET_SINGLETON_SUBTYPE_LIST(/singleton/game_setting))
		if(definition.scopes & SETTING_PLAYER)
			definition.restore_legacy(src, account_options)

/datum/preferences/proc/load_character_settings()
	var/slot = GLOB.config.sql_saves ? current_character : default_slot
	character_options = setting_slots["[slot]"]
	if(!character_options)
		character_options = new(client?.ckey, SETTING_CHARACTER, slot)
		if(slot)
			setting_slots["[slot]"] = character_options
	character_options.restore(character_settings)
	character_settings = null
	for(var/singleton/game_setting/definition as anything in GET_SINGLETON_SUBTYPE_LIST(/singleton/game_setting))
		if(definition.scopes & SETTING_CHARACTER)
			definition.restore_legacy(src, character_options)

/// A newly created character cannot receive a DB write until the regular insert returns its ID.
/datum/preferences/proc/bind_character_settings()
	if(!character_options || character_options.slot)
		return
	var/slot = GLOB.config.sql_saves ? current_character : default_slot
	if(!slot)
		return
	character_options.slot = slot
	setting_slots["[slot]"] = character_options
	queue_settings(character_options)

/datum/preferences/proc/queue_settings(datum/setting_values/options)
	if(options.scope == SETTING_SESSION || !length(options.changes) || !options.owner_ckey || !path)
		return
	if(options.scope == SETTING_CHARACTER && !options.slot)
		return
	pending_settings |= options
	if(!settings_timer)
		settings_timer = addtimer(CALLBACK(src, PROC_REF(on_settings_timer)), 5 SECONDS, TIMER_STOPPABLE)

/datum/preferences/proc/on_settings_timer()
	settings_timer = null
	flush_settings()

/datum/preferences/proc/flush_settings()
	if(settings_timer)
		deltimer(settings_timer)
		settings_timer = null
	for(var/datum/setting_values/options as anything in pending_settings.Copy())
		if(options.write_patch(path))
			pending_settings -= options
	if(length(pending_settings))
		settings_timer = addtimer(CALLBACK(src, PROC_REF(on_settings_timer)), 1 MINUTE, TIMER_STOPPABLE)

/datum/preferences/proc/get_setting(setting_key, datum/setting_values/character)
	var/singleton/game_setting/definition = game_settings()[setting_key]
	if(!definition)
		return
	if(definition.scopes == SETTING_SESSION)
		var/datum/setting_values/session = client?.session_options
		return session && !isnull(session.values[setting_key]) ? session.values[setting_key] : definition.default_value
	if((definition.scopes & SETTING_CHARACTER) && character && !isnull(character.values[setting_key]))
		return character.values[setting_key]
	if((definition.scopes & SETTING_PLAYER) && account_options && !isnull(account_options.values[setting_key]))
		return account_options.values[setting_key]
	return definition.default_value

/datum/preferences/proc/set_setting(setting_key, value, datum/setting_values/options)
	var/singleton/game_setting/definition = game_settings()[setting_key]
	if(!definition || !options)
		return FALSE
	if(definition.scopes == SETTING_SESSION)
		if(options != client?.session_options || !options.change(setting_key, value))
			return FALSE
		if(client.mob)
			definition.apply_live(client.mob, get_setting(setting_key))
		return TRUE
	if(options.owner_ckey != client?.ckey)
		return FALSE
	if(options != account_options && options != character_options && options != setting_slots["[options.slot]"])
		return FALSE
	// An explicit reset must also shadow a non-default value in a legacy column.
	if(isnull(value) && definition.has_legacy)
		value = definition.default_value
	if(!options.change(setting_key, value))
		return FALSE
	queue_settings(options)
	if(options == account_options || options == character_options)
		definition.apply_editor(src, get_setting(setting_key, options))
	var/mob/body = client?.mob
	if(body && (options == account_options || body.owns_spawn_settings(options)))
		definition.apply_live(body, body.get_setting(setting_key))
	return TRUE

/mob/proc/owns_spawn_settings(datum/setting_values/options)
	if(!options || options != spawn_settings || !client?.prefs || options.owner_ckey != client.ckey)
		return FALSE
	if(!options.slot || (GLOB.config.sql_saves && options.slot != character_id))
		return FALSE
	return client.prefs.setting_slots["[options.slot]"] == options

/mob/proc/get_setting(setting_key)
	if(client?.prefs)
		return client.prefs.get_setting(setting_key, owns_spawn_settings(spawn_settings) ? spawn_settings : null)
	var/singleton/game_setting/definition = game_settings()[setting_key]
	return definition?.default_value

/// Character verbs never fall back to writing whichever slot the editor happens to show.
/mob/proc/set_character_setting(setting_key, value)
	if(!owns_spawn_settings(spawn_settings))
		return FALSE
	return client.prefs.set_setting(setting_key, value, spawn_settings)
