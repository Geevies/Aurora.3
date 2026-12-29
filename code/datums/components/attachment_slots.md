# Item attachments

To try the examples, spawn a baseball bat and `/obj/item/attachment/shock_coil`, or a Pattern 5 pistol and `/obj/item/attachment/ammo_alarm`. Hold the part in your active hand and use it on the host in another hand or on the ground. Examine the item up close and expand **Attachments** to see the fitted parts. The heading shows the number of installed parts and disappears when all slots are empty. While holding the item, click **Remove** next to the part you want to detach. The part goes into a free hand or falls at your feet if your hands are full. The **Upgrades** section lists compatible parts.

Examine a loose attachment to see which slot it uses. Expand **Compatible items** below the slot name to see the models that accept it. The list includes models with a removable factory part. It shows each model name once, even if several variants share that name. Lists of more than 30 names are grouped by first letter. Extended examine opens the main list automatically.

## Declare slots

Call `add_attachment_slot` from the host's `Initialize` after its parent has initialized. Each name is unique on that host. List every allowed concrete type explicitly. A listed base type does not implicitly allow its subtypes.

```dm
/obj/item/material/twohanded/baseballbat/Initialize(newloc, material_key)
	. = ..()
	add_attachment_slot("barrel", list(/obj/item/attachment/shock_coil), offset_x = -3, offset_y = -3)
```

The compatibility list reads the same slot rules as host initialization. It uses model defaults so it works before any hosts have spawned. When adding a new host family, share its slot declarations with `attachment_compatible_items()` in [the component](attachment_slots.dm). Instance-only slots and temporary modifications do not change the model list.

Offsets shift the mounted sprite in pixels relative to the host's item icon. Positive X moves right and positive Y moves up. Override the part's `attachment_overlay()` to return a fresh image for a smaller mounted sprite, or null for an invisible part. The protected overlay survives normal icon refreshes. Worn and in-hand mob sprites use separate rendering paths.

Gun accessories and helmet optics can declare `mounted_state` and `mounted_active_state` on a separate `mounted_icon` sheet. If the sheet is omitted, these states use the part's own icon. Leave both states unset to hide the mounted item sprite. A HUD toggle, visor flip or exhausted optic cell refreshes just that slot. For other state changes, call `slot.refresh_overlay()` after updating the part. The slot reapplies offsets to a fresh image and keeps its installation ID and listeners.

The [gun mounting table](../../modules/projectiles/gun_attachments.dm) groups positions by the gun's initial icon state. Each X and Y pair marks a connection point on the base weapon. The part subtracts its own `mount_x` and `mount_y` from that point. This keeps the same sight aligned on both a 32-pixel pistol and a wider rifle. An empty magazine or cycling animation keeps the same mount.

Helmet attachments use directional head overlays. Use `pixel_z` to lift a raised optic or visor. In Aurora's `SIDE_MAP` renderer, a positive `pixel_y` sorts the lens behind the helmet. The helmet's inventory icon applies a vertical offset to the same artwork. Raising a small optic moves its lens upward. The goggles have separate raised and powered sprites. The flight helmet uses its empty frame to avoid displaying two visors.

The helper returns the slot. For a factory-installed part, create the item inside the host and call `slot.install(part)`. Moving the part out or deleting it clears its slot, overlay and event subscriptions. Deleting the host also deletes its contents. Hosts with custom `attackby()` logic must let the parent handle attachment items and respect a handled result.

## Apply persistent effects

Override `on_attachment_installed(host)` and `on_attachment_removed(host)` on the part for changes that last while it is fitted. Installation runs after the slot registers the signals and adds the overlay. Removal runs after the slot clears, including when the part moves or is deleted. Keep both hooks synchronous. Removal is skipped when the host itself is being deleted.

The [holographic ammo display](../../modules/projectiles/ammo_display.dm) uses the gun's display slot. It adds its weight and turns on the existing HUD readout immediately. It has no mounted sprite. A Pattern 5 can also carry an ammunition alarm in its slide slot. Each part has its own **Remove** link.

## Offer configuration

Parts have no settings by default. To show **Remove - Configure**, override `can_configure_attachment(slot, user)` to return true when settings are available and implement `configure_attachment(slot, user)` on the part. The first hook runs synchronously both when examining and when following the link. The second may open a prompt.

Links apply only to the installation shown in the examine message. If a prompt waits for input, save `slot.installation_id` before opening it. Before applying the result, check that the slot still exists, its installation ID is unchanged, `slot.part == src` and `slot.can_manage(user, configuring = TRUE)` still hold. This also checks `can_configure_attachment(slot, user)`.

## Firearms

[Gun slots and modifiers](../../modules/projectiles/gun_attachments.dm) are opt-in. The STS35 and Bulldog accept all three secondary weapons. The Mini-Uzi, C20r, WT550, 12-gauge pump shotguns, selected handguns and their matching replicas have smaller selections. Check **Upgrades** on a specific gun for its exact list. Legacy suppressor and bayonet compatibility flags still apply. An integral suppressor stays fixed.

* **Muzzle** takes one suppressor, compact suppressor, bayonet, compensator, barrel extension or choke. The silver bayonet is explicitly listed. A compensator trades damage for recoil control. A choke only affects pellets.
* **Rail** takes a light, red-dot, micro red-dot, reflex sight, scope or magnetic harness. Scopes use the normal zoom code. Use **Configure** on the variable scope to switch magnification. The harness only intercepts a voluntary drop when the gun can go on your back.
* **Underbarrel** takes a vertical or angled foregrip, gyroscopic stabilizer, laser, flashlight grip or secondary weapon.
* **Stock** takes a folding, solid, padded or marksman stock, an arm brace or the revolver conversion stock. A folded stock adds no bulk. **Cosmetic** takes a decorative sling.

To add an active control, give a gun part an `action_label` and override `activate(host, user)`. The [gun HUD](../../modules/projectiles/gun_hud_actions.dm) reserves a control for each of the rail, stock and underbarrel slots. It rechecks the current installation and hand before use. This is independent of the examine configuration hook.

Use the per-shot signals below for stackable adjustments. Wielding, the fire selector and zoom recalculate base gun stats. An attachment that changes base values directly can lose its bonus or leave it behind on removal. Adjust the individual projectile or the supplied reference instead.

### Secondary weapons

The [secondary weapon](../../modules/projectiles/gun_secondaries.dm) is a separate gun inside the rifle. It adds one fire mode and retains its ammunition when detached. The Bulldog starts with its grenade launcher fitted. Use a suitable round on the rifle to load the secondary, then cycle the fire selector to its name. **Eject Ammo** and the empty-hand unload interaction use the selected feed. Firing the last round or removing the selected module returns to the first rifle mode.

The three-shot shotgun takes individual 12-gauge shells. The one-shot flare launcher takes only `/obj/item/ammo_casing/shotgun/flash`. The one-shot grenade launcher uses Aurora's existing grenade restrictions. A detached module has no independent trigger. Safety, pin authorization and cooldown belong to the rifle. Secondary shots do not deplete the primary display or trigger its alarm.

## Helmets

Fit [helmet optics](../../modules/clothing/head/helmet_attachments.dm) to the standard security, tactical or ballistic helmet. A keepsake headband occupies a separate decoration slot and leaves helmet storage available. Wear the helmet and click the optic on your action bar to lower or raise it. The button shows the fitted optic and disappears when you take off the helmet. You can also select **Configure** under **Attachments** when examining a held or worn helmet. Hold the helmet to **Remove** a part. Only lowered optics on a worn helmet contribute to vision, records access or welding protection.

Medical and security optics start lowered. Welding visors, flip-up night vision goggles and the powered night vision optic start raised. The flip-up goggles need no cell. The powered optic consumes a device cell while lowered and worn. Detach it and click it in your inactive hand with an empty hand to remove the cell. Flight helmets start with a removable flight visor. They keep their existing ship link and visor control.

## Sprite credits

The [CM-SS13 development team](https://github.com/cmss13-devs/cmss13#licenses) provides the following sheets under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). These are unchanged copies from the supplied CM-SS13 master icons archive. Original paths below are relative to CM's `icons/` directory. Some sheets contain additional states that Aurora does not use.

| CM source | Aurora destination |
| --- | --- |
| `obj/items/weapons/guns/attachments/{barrel,rail,stock,under}.dmi` | [Gun parts](../../../icons/obj/guns/attachments/cm/) with original filenames |
| `obj/items/clothing/{helmet_garb,helmet_visors}.dmi`, `obj/items/clothing/glasses/goggles.dmi`, `obj/items/clothing/hats/headbands.dmi` | [Helmet parts](../../../icons/obj/item/clothing/head/cm/) with original filenames |
| `mob/humans/onmob/clothing/helmet_garb/{goggles,headbands,huds}.dmi` | [Helmet overlays](../../../icons/obj/item/clothing/head/cm/) with the prefix `worn_` |

## Respond to actions

Any item can supply an `attachment_signals()` map. The slot registers those handlers on the host for the lifetime of the installation. The handler's first argument is the host. The remaining arguments come from the signal declaration. For example, this optional interlock prevents a manual drop while a gun is loaded.

```dm
/obj/item/attachment/interlock/attachment_signals()
	return list(COMSIG_ITEM_PRE_DROP = PROC_REF(check_drop))

/obj/item/attachment/interlock/proc/check_drop(obj/item/gun/source, mob/user)
	SIGNAL_HANDLER
	if(!source.has_live_ammo())
		return NONE
	source.balloon_alert(user, "unload first!")
	return COMPONENT_BLOCK_ITEM_DROP
```

Only allow that example on guns. Return `NONE` to leave normal handling in place. DCS invokes all listeners and combines their flags. Two handlers that both replace an effect will both run, so avoid allowing competing replacements together. Keep handlers synchronous and use `INVOKE_ASYNC` for prompts. Revalidate the user and part after a prompt.

| Host signal | When it runs | Optional return flag |
| --- | --- | --- |
| `COMSIG_ITEM_ATTACK` | Before normal melee attack checks | `COMPONENT_CANCEL_ATTACK_CHAIN` or `COMPONENT_SKIP_ATTACK` |
| `COMSIG_ITEM_MELEE_HIT` | After hit resolution, with the actual victim and zone | `COMPONENT_REPLACE_MELEE_HIT` skips the normal hit effect |
| `COMSIG_ITEM_PRE_DROP` | Player requests a drop through the HUD or hotkey | `COMPONENT_BLOCK_ITEM_DROP` |
| `COMSIG_ITEM_EQUIPPED` | Item equipped, including in a hand | Notification |
| `COMSIG_ITEM_REMOVE` | Item leaving a slot during a move within inventory | Notification |
| `COMSIG_ITEM_DROPPED` | Inventory removal, including forced removal | Notification |
| `COMSIG_GUN_AIM` | Aiming acquired a target | Notification |
| `COMSIG_GUN_MODIFY_PROJECTILE` | Per projectile before applying dispersion | Adjust the shot and dispersion reference |
| `COMSIG_GUN_RECOIL` | Before applying camera shake | Adjust the recoil reference |
| `COMSIG_GUN_FIRE_DELAY` | Calculating trigger or click cooldown | Adjust the delay reference |
| `COMSIG_GUN_FIRE_CHECK` | Trigger admission and again before each shot | `COMPONENT_BLOCK_GUN_FIRE` |
| `COMSIG_GUN_SHOT` | Once per successful projectile launch through the shared firing loop, after cycling | Notification |
| `COMSIG_GUN_EMPTY` | The shot leaves no live ammunition or usable charge | Notification |
| `COMSIG_GUN_DRY_FIRE` | Trigger could not produce a projectile | `COMPONENT_REPLACE_DRY_FIRE` replaces click feedback |
| `COMSIG_GUN_PRE_RELOAD` | Before a compatible ballistic reload, which can still fail | `COMPONENT_BLOCK_GUN_RELOAD` |
| `COMSIG_GUN_RELOADED` | Magazine seated, or at least one casing transferred | Notification |

Use the successful shot signal for effects that consume charges. Fire checks may repeat within one trigger pull. A mounted gun may have a null user. The shared ballistic loader handles magazines, speedloaders and single rounds. Custom loaders that bypass it need to send their own signals. Custom feeds must report usable ammunition through `get_ammo()` or override `has_live_ammo()`.

See the [signal declarations](../../__DEFINES/dcs/signals/signals_object/signals_object.dm) and [working attachments](../../game/objects/items/attachments.dm).
