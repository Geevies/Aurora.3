/obj/item/suppressor
	name = "suppressor"
	desc = "A suppressor"
	icon = 'icons/obj/guns/attachments/cm/barrel.dmi'
	icon_state = "suppressor"
	origin_tech = list(TECH_MATERIAL = 2, TECH_COMBAT = 3)
	w_class = WEIGHT_CLASS_SMALL

/obj/item/suppressor/mechanics_hints(mob/user, distance, is_adjacent)
	. += ..()
	. += "Suppressors can be attached to weapons to reduce their sound."
	. += "Examine the weapon while holding it to remove the suppressor."

/obj/item/suppressor/compact
	name = "compact suppressor"
	desc = "A short suppressor for compatible pistols and submachine guns."
	icon_state = "suppressor_sleek"
	w_class = WEIGHT_CLASS_TINY

/obj/item/suppressor/attachment_overlay()
	return image(icon, icon_state = "[icon_state]_a", pixel_x = -15, pixel_y = -14)

/obj/item/suppressor/compact/attachment_overlay()
	return image(icon, icon_state = "[icon_state]_a", pixel_x = -15, pixel_y = -15)

/obj/item/suppressor/on_attachment_installed(obj/item/gun/host)
	host.suppressed = TRUE
	host.w_class += w_class
	host.update_icon()

/obj/item/suppressor/on_attachment_removed(obj/item/gun/host)
	host.suppressed = FALSE
	host.w_class -= w_class
	host.update_icon()

/obj/item/material/knife/bayonet/attachment_overlay()
	return image(icon, icon_state = "bayonet_a", pixel_x = -10, pixel_y = -15)

/obj/item/material/knife/bayonet/on_attachment_installed(obj/item/gun/host)
	host.bayonet = src
	host.w_class += w_class
	host.update_icon()

/obj/item/material/knife/bayonet/on_attachment_removed(obj/item/gun/host)
	host.bayonet = null
	host.w_class -= w_class
	host.update_icon()
