# Gameplay settings

Character Setup builds the Gameplay tab from concrete `/singleton/game_setting` definitions in `preferences_registry.dm`. Use a stable, unique key and declare the lifetime in code. Players can change values. Only the definition determines where a value lives.

| Definition | Lifetime |
| --- | --- |
| `scopes = SETTING_PLAYER` | Account |
| `scopes = SETTING_CHARACTER` | Saved character |
| `scopes = SETTING_PLAYER \| SETTING_CHARACTER` | Character choice, then account default, then code default |
| `scopes = SETTING_SESSION` | Current client connection only. Reconnecting restores the code default. |

## Adding a session setting

```dm
/singleton/game_setting/example
	setting_key = "example"
	label = "Example"
	section = "Display"
	scopes = SETTING_SESSION
	default_value = "Off"
	choices = list("On", "Off")
```

Read the effective value with `user.get_setting("example")`. For a live side effect, override `apply_live(mob/body, value)`. See `/singleton/game_setting/sfx_tab` for an example that also has an existing verb. Session settings live on the client and cannot be combined with either saved scope.

For a character verb, use `user.set_character_setting(key, value)`. It targets the slot bound to the spawned body. For a character that inherits an account default, pass `null` to clear its override. Check skill and language eligibility in gameplay code before applying any preference. A saved choice never grants an ability.

## Persistence and testing

Apply Flyway migration V034 before running with SQL saves. The two settings columns join the existing load queries. Only the settings queue writes them. It coalesces changes for five seconds, flushes during slot changes, disconnect and round end, and retries failed writes after one minute. New characters wait for an ID. File saves use the corresponding root or character directory. Existing flags and equipment fields supply defaults for legacy saves.

Run the generic preferences tests with SQL enabled and disabled. Verify that editing slot B while playing slot A and changing a spoken language only changes A. Toggle the SFX verb tab, reconnect, and confirm the tab resets while saved sound choices remain. Test magazine retention with Combat Skills Rework #23495 included. The preference can be configured independently, and the component integration compiles when the rework defines `MAG_RETENTION_RETAIN`.
