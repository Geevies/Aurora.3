/obj/item/fuel_assembly
	name = "fuel rod assembly"
	icon = 'icons/obj/machinery/fusion.dmi'
	icon_state = "fuel_assembly"

	var/material_name
	var/percent_depleted = 1
	var/list/rod_quantities = list()
	var/fuel_type
	var/fuel_colour
	var/radioactivity = RAD_LEVEL_NONE
	var/initial_amount
	/// Open passage time at full charge. Zero for incompatible fuels.
	var/stargate_duration = 0
	var/stargate_warning_sent = FALSE

/obj/item/fuel_assembly/New(newloc, _material, _colour)
	if(_material)
		fuel_type = _material
	if(_colour)
		fuel_colour = _colour
	..(newloc)

/obj/item/fuel_assembly/Initialize()
	. = ..()

	if(ispath(fuel_type) && ispath(fuel_type, /singleton/reagent))
		var/singleton/reagent/R = GET_SINGLETON(fuel_type)
		fuel_type = lowertext(initial(R.name))
		fuel_colour = initial(R.color)
		initial_amount = 50000

	var/singleton/material/material = SSmaterials.get_material_by_id(fuel_type, FALSE)
	if(istype(material))
		material_name = material.type
		initial_amount = SHEET_MATERIAL_AMOUNT * 5 // Fuel compressor eats 5 sheets.
		name = "[material.use_name] fuel rod assembly"
		desc = "A fuel rod for a fusion reactor. This one is made from [material.use_name]."
		fuel_colour = material.icon_colour
		fuel_type = material.use_name
		switch(material_name)
			if(MATERIAL_URANIUM)
				stargate_duration = 20 MINUTES
			if(MATERIAL_PHORON)
				stargate_duration = 45 MINUTES
		if(stargate_duration)
			desc = "A [material.use_name] fuel rod that fits INDRA injectors and stargates."
		if(material.radioactivity)
			radioactivity = material.radioactivity
			desc += " It is warm to the touch."
			START_PROCESSING(SSprocessing, src)
		if(material.luminescence)
			set_light(material.luminescence, material.luminescence, material.icon_colour)
	else
		name = "[fuel_type] fuel rod assembly"
		desc = "A fuel rod for a fusion reactor. This one is made from [fuel_type]."

	icon_state = "fuel_assembly"
	var/image/I = image(icon, "fuel_assembly")
	I.color = fuel_colour
	AddOverlays(list(I, image(icon, "fuel_assembly_bracket")))
	rod_quantities[fuel_type] = initial_amount

/obj/item/fuel_assembly/examine(mob/user, distance, is_adjacent, infix, suffix, show_extended)
	. = ..()
	if(!stargate_duration)
		return
	var/remaining = stargate_time_left()
	if(remaining > 0)
		to_chat(user, SPAN_NOTICE("This rod can sustain a stargate for [DisplayTimeText(remaining, 1)]."))
	else
		to_chat(user, SPAN_WARNING("The rod is spent."))

/// Read the injector's fuel supply. Round away floating-point noise between ticks.
/obj/item/fuel_assembly/proc/stargate_time_left()
	if(!stargate_duration || !initial_amount)
		return 0
	return round(stargate_duration * (rod_quantities[fuel_type] / initial_amount), 0.01)

/obj/item/fuel_assembly/proc/use_stargate_fuel(elapsed)
	var/remaining = stargate_time_left()
	if(elapsed <= 0 || !remaining)
		return remaining
	remaining = max(0, remaining - elapsed)
	// Despite its name, the injector console uses this as the fraction remaining.
	percent_depleted = remaining / stargate_duration
	rod_quantities[fuel_type] = initial_amount * percent_depleted
	return remaining

/obj/item/fuel_assembly/process()
	. = ..()
	if(!radioactivity)
		return PROCESS_KILL

	if(isturf(loc))
		SSradiation.radiate(src, max(1,Ceil(radioactivity/15)))

/obj/item/fuel_assembly/Destroy()
	STOP_PROCESSING(SSprocessing, src)
	return ..()

// Mapper shorthand.
/obj/item/fuel_assembly/deuterium/New(newloc)
	..(newloc, MATERIAL_DEUTERIUM)

/obj/item/fuel_assembly/tritium/New(newloc)
	..(newloc, MATERIAL_TRITIUM)

/obj/item/fuel_assembly/phoron/New(newloc)
	..(newloc, MATERIAL_PHORON)

/obj/item/fuel_assembly/supermatter/New(newloc)
	..(newloc, MATERIAL_SUPERMATTER)

/obj/item/fuel_assembly/hydrogen/New(newloc)
	..(newloc, MATERIAL_HYDROGEN_METALLIC)

/obj/item/fuel_assembly/iron/New(newloc)
	..(newloc, MATERIAL_IRON)

/obj/item/fuel_assembly/boron/New(newloc)
	..(newloc, MATERIAL_BORON)
