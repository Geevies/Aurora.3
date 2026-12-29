/datum/unit_test/sql_preferences_columns
	name = "SQL: Preferences Columns"
	groups = list("generic")

/datum/unit_test/sql_preferences_columns/start_test()
	if(!GLOB.config.sql_enabled)
		TEST_WARN("--------------- Database not Configured - Skipping Preference Column UT")
		return UNIT_TEST_PASSED

	TEST_DEBUG("--------------- Database Configured - Running SQL Preference UTs")

	if(!establish_db_connection(GLOB.dbcon))
		TEST_FAIL("Database connection could not be established.")
		return UNIT_TEST_FAILED

	var/faults = 0
	var/valid_columns = list()

	// this is the worst unit test in the history of unit tests - geeves
	// At least the credentials are no longer hardcoded - arrow768
	var/list/table_names = list(
		"ss13_characters",
		"ss13_characters_flavour",
		"ss13_player",
		"ss13_player_preferences",
		"ss13_player_pai",
		"ss13_characters_ipc_tags"
	)
	for (var/T in table_names)
		var/DBQuery/get_cs = GLOB.dbcon.NewQuery("SELECT `COLUMN_NAME` FROM `INFORMATION_SCHEMA`.`COLUMNS` WHERE `TABLE_NAME` = :table:")
		get_cs.Execute(list("table" = T))

		if (get_cs.ErrorMsg())
			TEST_FAIL("SQL error encountered: [get_cs.ErrorMsg()]")
			return UNIT_TEST_FAILED

		valid_columns[T] = list()

		while (get_cs.NextRow())
			valid_columns[T][get_cs.item[1]] = TRUE

	var/datum/preferences/P = new(null)

	for (var/datum/category_group/player_setup_category/G in P.player_setup.categories)
		for (var/datum/category_item/player_setup_item/A in G.items)
			var/list/test_columns = list()
			var/list/temp

			temp = A.gather_load_query()
			for (var/B in temp)
				if (!test_columns[B])
					test_columns[B] = list()

				test_columns[B] |= temp[B]["vars"]
				test_columns[B] |= temp[B]["args"]
			temp.Cut()

			temp = A.gather_load_parameters()
			var/list/unfound = temp.Copy()
			for (var/C in temp)
				for (var/B in test_columns)
					if (C in test_columns[B])
						unfound -= C
						break

			if (unfound.len)
				for (var/C in unfound)
					TEST_FAIL("load parameter '[C]' not found in any queries for '[A.name]':[A.type].")
					faults++
			temp.Cut()

			temp = A.gather_save_query()
			for (var/B in temp)
				if (!test_columns[B])
					test_columns[B] = list()

				test_columns[B] |= temp[B]
			temp.Cut()

			for (var/B in test_columns)
				var/list/valids = valid_columns[B]
				if (!valids || !valids.len)
					TEST_FAIL("table '[B]' referenced but not found for '[A.name]':[A.type].")
					faults++
					continue

				for (var/C in test_columns[B])
					if (!(C in valids))
						TEST_FAIL("column '[C]' referenced but not in table '[B]' for item '[A.name]':[A.type].")
						faults++

	if (faults)
		TEST_FAIL("\[[faults]\] faults found in the SQL preferences setup.")
		return UNIT_TEST_FAILED
	else
		TEST_PASS("No faults found in the SQL preferences setup.")
		return UNIT_TEST_PASSED

/datum/unit_test/sql_preferences_vars
	name = "SQL: Preferences Variables"
	groups = list("generic")

/datum/unit_test/sql_preferences_vars/start_test()
	var/faults = 0
	var/total = 0
	var/datum/preferences/P = new(null)

	for (var/datum/category_group/player_setup_category/G in P.player_setup.categories)
		for (var/datum/category_item/player_setup_item/A in G.items)
			var/list/test = list()
			var/list/temp = A.gather_load_query()

			for (var/B in temp)
				var/list/some_vars = temp[B]["vars"]
				for (var/C in some_vars)
					if (some_vars[C])
						C = some_vars[C]
						var/list/layers = splittext(C, "/")
						if (layers.len == 1)
							test |= C
						else
							test |= layers[1]
					else
						test |= C

			total += test.len
			for (var/V in test)
				if (!(V in P.vars))
					TEST_FAIL("variable '[V]' referenced by, but not found in preferences class variables, '[A.name]':[A.type].")
					faults++

	if (faults)
		TEST_FAIL("\[[faults] / [total]\] variable references found invalid in the SQL preferences setup.")
		return UNIT_TEST_FAILED
	else
		TEST_PASS("All \[[total]\] variable references found valid in the SQL preferences setup.")
		return UNIT_TEST_PASSED

/datum/unit_test/scoped_preferences
	name = "Preferences: Scopes, inheritance and patch handling"
	groups = list("generic")

/datum/unit_test/scoped_preferences/start_test()
	var/list/registry = game_settings()
	var/list/definitions = GET_SINGLETON_SUBTYPE_LIST(/singleton/game_setting)
	TEST_ASSERT_EQUAL(length(registry), length(definitions), "Setting keys must be unique.")
	for(var/singleton/game_setting/definition as anything in definitions)
		TEST_ASSERT(definition.scopes & (SETTING_CHARACTER | SETTING_PLAYER | SETTING_SESSION), "Setting has no valid scope.")
		if(!isnull(definition.default_value))
			TEST_ASSERT(definition.accepts(definition.default_value), "Invalid default for [definition.setting_key].")

	var/datum/preferences/prefs = new(null)
	prefs.account_options = new(null, SETTING_PLAYER)
	var/datum/setting_values/first = new(null, SETTING_CHARACTER, 1)
	var/datum/setting_values/second = new(null, SETTING_CHARACTER, 2)
	prefs.character_options = second
	prefs.setting_slots["1"] = first
	prefs.setting_slots["2"] = second

	TEST_ASSERT_EQUAL(prefs.get_setting(SETTING_MAGAZINE, first), "Retain", "Use the built-in fallback.")
	TEST_ASSERT(prefs.set_setting(SETTING_MAGAZINE, "Hold", prefs.account_options), "Save an account default.")
	TEST_ASSERT_EQUAL(prefs.get_setting(SETTING_MAGAZINE, first), "Hold", "An unconfigured character inherits.")
	TEST_ASSERT(prefs.set_setting(SETTING_MAGAZINE, "Drop", first), "Save to the spawning slot even when editing another.")
	TEST_ASSERT_EQUAL(prefs.get_setting(SETTING_MAGAZINE, second), "Hold", "The editor slot must be unaffected.")
	TEST_ASSERT_EQUAL(prefs.get_setting(SETTING_MAGAZINE, first), "Drop", "Character override wins.")
	TEST_ASSERT(!first.change(SETTING_MAGAZINE, "invalid"), "Reject unknown choices.")
	TEST_ASSERT(!first.change(SETTING_ZOOM, "High"), "Reject settings in the wrong scope.")
	TEST_ASSERT(!first.change("unknown", "On"), "Reject unknown keys.")
	TEST_ASSERT(!first.change(SETTING_MAGAZINE, "Drop"), "Skip unchanged values.")
	var/datum/setting_values/foreign = new("differentowner", SETTING_CHARACTER, 1)
	TEST_ASSERT(!prefs.set_setting(SETTING_MAGAZINE, "Toss", foreign), "Prevent cross-account writes.")

	first.change(SETTING_MAGAZINE, "Toss")
	TEST_ASSERT_EQUAL(length(first.changes), 1, "Coalesce edits to the same key.")
	var/datum/setting_values/restored = new(null, SETTING_CHARACTER, 1)
	restored.restore(json_encode(first.changes))
	TEST_ASSERT_EQUAL(restored.values[SETTING_MAGAZINE], "Toss", "Round-trip a JSON patch.")
	first.change(SETTING_MAGAZINE, null)
	TEST_ASSERT_EQUAL(json_encode(first.changes), "{\"magazine_retention\":null}", "A reset must remove the key, even as the only edit.")
	TEST_ASSERT(!first.write_patch(null), "A missing owner cannot save.")
	first.restore(restored.values)
	TEST_ASSERT_EQUAL(prefs.get_setting(SETTING_MAGAZINE, first), "Hold", "Keep pending resets across reloads.")
	TEST_ASSERT_EQUAL(length(first.changes), 1, "Failed writes must remain queued.")

	second.restore(list(SETTING_MAGAZINE = "Drop", SETTING_ZOOM = "High", SETTING_HISS = 42))
	TEST_ASSERT_EQUAL(length(second.values), 1, "Filter invalid values and scope mismatches.")
	var/datum/setting_values/session = new(null, SETTING_SESSION)
	TEST_ASSERT(session.change(SETTING_SFX_TAB, "On"), "Allow a session setting to change in memory.")
	TEST_ASSERT_EQUAL(session.values[SETTING_SFX_TAB], "On", "A session setting takes effect immediately.")
	TEST_ASSERT_EQUAL(length(session.changes), 0, "Session changes must never become dirty.")
	TEST_ASSERT(!session.write_patch(null), "A session cannot write to SQL or savefiles.")
	TEST_ASSERT(!first.change(SETTING_SFX_TAB, "On"), "Session settings cannot be saved to a character.")
	TEST_ASSERT(!prefs.account_options.change(SETTING_SFX_TAB, "On"), "Session settings cannot be saved to an account.")
	TEST_ASSERT(!session.change(SETTING_MAGAZINE, "Drop"), "A session cannot override a saved setting.")
	session.restore(list(SETTING_SFX_TAB = "Off"))
	TEST_ASSERT_EQUAL(session.values[SETTING_SFX_TAB], "On", "Never load session values from storage.")
	second.restore(json_encode(list()))
	TEST_ASSERT_EQUAL(length(second.values), 0, "Never retain the previous slot's choices.")
	prefs.toggles_secondary &= ~SEE_ITEM_OUTLINES
	prefs.load_account_settings()
	TEST_ASSERT_EQUAL(prefs.get_setting("item_outlines"), "Off", "Respect legacy off values.")
	var/previous = prefs.toggles_secondary
	prefs.toggle_setting("item_outlines")
	TEST_ASSERT_EQUAL(prefs.toggles_secondary, previous | SEE_ITEM_OUTLINES, "Preserve unrelated legacy flags.")
	TEST_ASSERT_EQUAL(length(prefs.pending_settings), 0, "A guest cannot persist to a player record.")
	qdel(prefs)
	TEST_PASS("Scoped settings resolve independently and only changed keys are queued.")
	return UNIT_TEST_PASSED
