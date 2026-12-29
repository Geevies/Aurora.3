/// Gameplay uses Character Setup's form renderer. Storage is handled by the settings queue.
/datum/category_group/player_setup_category/gameplay
	name = "Gameplay"
	sort_order = 9
	category_item_type = /datum/category_item/player_setup_item/gameplay
	sql_role = 0

ABSTRACT_TYPE(/datum/category_item/player_setup_item/gameplay)
	var/scope

/datum/category_item/player_setup_item/gameplay/account
	name = "Account defaults"
	sort_order = 1
	scope = SETTING_PLAYER

/datum/category_item/player_setup_item/gameplay/character
	name = "Character settings"
	sort_order = 2
	scope = SETTING_CHARACTER

/datum/category_item/player_setup_item/gameplay/session
	name = "Session settings"
	sort_order = 3
	scope = SETTING_SESSION

/datum/category_item/player_setup_item/gameplay/proc/get_options()
	switch(scope)
		if(SETTING_PLAYER)
			return pref.account_options
		if(SETTING_CHARACTER)
			return pref.character_options
		if(SETTING_SESSION)
			return pref.client?.session_options

/datum/category_item/player_setup_item/gameplay/ui_data(mob/user)
	var/datum/setting_values/options = get_options()
	if(!options)
		return
	var/list/groups = list()
	for(var/singleton/game_setting/definition as anything in GET_SINGLETON_SUBTYPE_LIST(/singleton/game_setting))
		if(!(definition.scopes & scope))
			continue
		var/setting_key = definition.setting_key
		var/value = pref.get_setting(setting_key, options)
		var/inheritable = scope == SETTING_CHARACTER && (definition.scopes & SETTING_PLAYER)
		var/inherited = inheritable && isnull(options.values[setting_key])
		var/list/field = list(
			"label" = definition.label,
			"value" = inherited ? "Use account ([value])" : (value || "Species default"),
			"note" = definition.note,
			"inline_actions" = TRUE
		)
		var/list/actions = list()
		if(length(definition.choices))
			field["topic"] = list("setting" = setting_key, "target" = REF(options))
		if(!isnull(options.values[setting_key]) && (inheritable || value != definition.default_value))
			actions += list(list(
				"label" = inheritable ? "Use account" : "Reset",
				"icon" = "rotate",
				"topic" = list("setting" = setting_key, "target" = REF(options), "reset" = TRUE)
			))
		field["actions"] = actions
		if(!groups[definition.section])
			groups[definition.section] = list()
		groups[definition.section] += list(field)

	var/list/sections = list()
	var/description = "Changes save automatically."
	if(scope == SETTING_SESSION || !pref.path)
		description = "These settings last for this session."
	else if(scope == SETTING_CHARACTER)
		description = options.slot ? "Changes save automatically for [pref.real_name]." : "Save this new character to keep these settings."
	for(var/group in groups)
		sections += list(list("title" = group, "description" = description, "fields" = groups[group]))
		description = null
	return list("kind" = "form", "name" = name, "ref" = REF(src), "sections" = sections)

/datum/category_item/player_setup_item/gameplay/OnTopic(href, list/href_list, mob/user)
	if(!pref || user?.client?.prefs != pref || !istext(href_list["setting"]))
		return TOPIC_NOACTION
	var/singleton/game_setting/definition = game_settings()[href_list["setting"]]
	var/datum/setting_values/options = get_options()
	if(!definition || !(definition.scopes & scope) || !options || href_list["target"] != REF(options))
		return TOPIC_NOACTION
	// Only the server definition and this card determine where a setting lives.
	if(("scope" in href_list) || ("temporary" in href_list))
		return TOPIC_NOACTION
	var/value
	if(!href_list["reset"])
		if(!length(definition.choices))
			return TOPIC_NOACTION
		var/current = pref.get_setting(definition.setting_key, options)
		if(istype(definition, /singleton/game_setting/flag))
			value = current == "On" ? "Off" : "On"
		else
			value = tgui_input_list(user, definition.note || "Choose a default.", definition.label, definition.choices, current)
		if(isnull(value) || !definition.accepts(value))
			return TOPIC_NOACTION
	// A modal can outlive a slot switch, body transfer or new character setup.
	if(QDELETED(src) || !pref || user?.client?.prefs != pref || options != get_options())
		return TOPIC_NOACTION
	return pref.set_setting(definition.setting_key, value, options) ? TOPIC_REFRESH : TOPIC_NOACTION
