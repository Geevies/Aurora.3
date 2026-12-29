# Item attachments

To try the examples, spawn a baseball bat and `/obj/item/attachment/shock_coil`, or a Pattern 5 pistol and `/obj/item/attachment/ammo_alarm`. Hold the part in your active hand and use it on the host in another hand or on the ground. Alt-right-click the held host to remove a part. The Upgrades section of examine lists accepted parts and current occupants.

## Declare slots

Call `add_attachment_slot` from the host's `Initialize` after its parent has initialized. Each name is unique on that host. List every allowed concrete type explicitly. A listed base type does not implicitly allow its subtypes.

```dm
/obj/item/material/twohanded/baseballbat/Initialize(newloc, material_key)
	. = ..()
	add_attachment_slot("barrel", list(/obj/item/attachment/shock_coil), offset_x = -3, offset_y = -3)
```

Offsets shift the mounted sprite in pixels relative to the host's item icon. Positive X moves right and positive Y moves up. Override the part's `attachment_overlay()` to return a fresh image for a smaller mounted sprite, or null for an invisible part. The protected overlay survives normal icon refreshes. Worn and in-hand mob sprites use separate rendering paths.

The helper returns the slot. For a factory-installed part, create the item inside the host and call `slot.install(part)`. Moving the part out or deleting it clears its slot, overlay and event subscriptions. Deleting the host also deletes its contents. Hosts with custom `attackby()` logic must let the parent handle attachment items and respect a handled result.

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
| `COMSIG_ITEM_DROPPED` | Inventory removal, including forced removal | Notification |
| `COMSIG_GUN_FIRE_CHECK` | Trigger admission and again before each shot | `COMPONENT_BLOCK_GUN_FIRE` |
| `COMSIG_GUN_SHOT` | Once per successful projectile launch through the shared firing loop, after cycling | Notification |
| `COMSIG_GUN_EMPTY` | The shot leaves no live ammunition or usable charge | Notification |
| `COMSIG_GUN_DRY_FIRE` | Trigger could not produce a projectile | `COMPONENT_REPLACE_DRY_FIRE` replaces click feedback |
| `COMSIG_GUN_PRE_RELOAD` | Before a compatible ballistic reload, which can still fail | `COMPONENT_BLOCK_GUN_RELOAD` |
| `COMSIG_GUN_RELOADED` | Magazine seated, or at least one casing transferred | Notification |

Use the successful shot signal for effects that consume charges. Fire checks may repeat within one trigger pull. A mounted gun may have a null user. The shared ballistic loader handles magazines, speedloaders and single rounds. Custom loaders that bypass it need to send their own signals. Custom feeds must report usable ammunition through `get_ammo()` or override `has_live_ammo()`.

See the [signal declarations](../../__DEFINES/dcs/signals/signals_object/signals_object.dm) and [working attachments](../../game/objects/items/attachments.dm).
