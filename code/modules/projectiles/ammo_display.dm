/obj/item/ammo_display
	name = "holographic ammo display"
	desc = "A device that can be attached to most firearms, providing a holographic display of the remaining ammunition to the user."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "ammo_display"
	origin_tech = list(TECH_BLUESPACE = 3, TECH_MATERIAL = 4, TECH_DATA = 4)
	w_class = WEIGHT_CLASS_TINY

/obj/item/ammo_display/mechanics_hints(mob/user, distance, is_adjacent)
	. += ..()
	. += "Use the display on a compatible gun in your other hand or on the ground to show its remaining ammo on your HUD."
	. += "Examine the gun while holding it, expand Attachments and click Remove next to the display."

/obj/item/ammo_display/attachment_overlay()
	return null

/obj/item/ammo_display/on_attachment_installed(obj/item/gun/host)
	host.w_class += w_class
	host.displays_maptext = TRUE
	host.update_maptext()

/obj/item/ammo_display/on_attachment_removed(obj/item/gun/host)
	host.w_class -= w_class
	host.displays_maptext = FALSE
	host.maptext = ""
