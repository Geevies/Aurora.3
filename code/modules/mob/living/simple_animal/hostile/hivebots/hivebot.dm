/mob/living/simple_animal/hostile/hivebot
	name = "Hivebot"
	desc = "A primitive in design, hovering robot, with some menacing looking blades jutting out from it. It bears no manufacturer markings of any kind."
	icon = 'icons/mob/npc/hivebot.dmi'
	icon_state = "hivebot"
	blood_type = COLOR_OIL
	blood_overlay_icon = 'icons/mob/npc/blood_overlay_hivebot.dmi'
	health = 15
	maxhealth = 15
	melee_damage_lower = 10
	melee_damage_upper = 10
	armor_penetration = 40
	attack_flags = DAMAGE_FLAG_SHARP|DAMAGE_FLAG_EDGE
	break_stuff_probability = 25
	attacktext = "slashes"
	attack_sound = SFX_HIVEBOT_MELEE
	projectilesound = 'sound/weapons/gunshot/gunshot_suppressed.ogg'
	projectiletype = /obj/projectile/bullet/pistol/hivebotspike
	organ_names = list("head", "core", "side thruster", "bottom thruster")
	faction = "hivebot"
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	speed = 4
	tameable = FALSE
	flying = TRUE
	pass_flags = PASSTABLE|PASSRAILING
	emote_hear = list("emits a harsh noise")
	emote_sounds = list(
		'sound/effects/creatures/hivebot/hivebot-bark-001.ogg',
		'sound/effects/creatures/hivebot/hivebot-bark-003.ogg',
		'sound/effects/creatures/hivebot/hivebot-bark-005.ogg',
	)
	speak_chance = 5
	attack_emote = "focuses on"
	psi_pingable = FALSE
	sample_data = null

	attack_vis_effect = ATTACK_EFFECT_SLASH

	/// Weakref to the beacon that potentially spawned us.
	var/datum/weakref/parent_beacon
	/// Set by the bluespace interdictor on hivebots drawn from the convoy.
	var/salvage_type

/mob/living/simple_animal/hostile/hivebot/Initialize(mapload, mob/living/simple_animal/hostile/hivebotbeacon/beacon)
	. = ..()
	parent_beacon = WEAKREF(beacon)
	if(!mapload)
		spark(get_turf(src), 2, GLOB.alldirs)

/mob/living/simple_animal/hostile/hivebot/Destroy()
	astype(parent_beacon?.resolve(), /mob/living/simple_animal/hostile/hivebotbeacon)?.linked_bots.Remove(src)
	parent_beacon = null
	return ..()

/mob/living/simple_animal/hostile/hivebot/get_bullet_impact_effect_type(var/def_zone)
	return BULLET_IMPACT_METAL

/mob/living/simple_animal/hostile/hivebot/update_icon()
	..()
	if(resting || stat == DEAD)
		blood_overlay_icon = 'icons/mob/npc/blood_overlay.dmi'
	else
		blood_overlay_icon = initial(blood_overlay_icon)
	handle_blood(TRUE)

/mob/living/simple_animal/hostile/hivebot/get_blood_overlay_name()
	if(stance == HOSTILE_STANCE_IDLE)
		return "blood_overlay"
	else
		return "blood_overlay_armed"

/mob/living/simple_animal/hostile/hivebot/bullet_act(obj/projectile/hitting_projectile, def_zone, piercing_hit)
	if(istype(hitting_projectile, /obj/projectile/bullet/pistol/hivebotspike) || istype(hitting_projectile, /obj/projectile/beam/hivebot))
		return BULLET_ACT_BLOCK
	else
		return ..()

/mob/living/simple_animal/hostile/hivebot/death()
	..(null,"blows apart!")

	var/turf/current_turf = get_turf(src)
	if(!current_turf)
		QDEL_IN(src, 0)
		return

	if(salvage_type)
		var/drop_type = salvage_type
		salvage_type = null
		new drop_type(current_turf)

	var/robot_gib_type = /obj/effect/decal/cleanable/blood/gibs/robot
	var/atom/turf_gibs = locate(robot_gib_type) in current_turf
	if(!turf_gibs) // we only want to spawn gibs here if there aren't any already
		var/list/gib_types = typesof(robot_gib_type)
		var/selected_gib_type = pick(gib_types)
		new selected_gib_type(current_turf)

	spark(current_turf, 1, GLOB.alldirs)

	QDEL_IN(src, 0)

/mob/living/simple_animal/hostile/hivebot/think()
	. =..()
	if(stance == HOSTILE_STANCE_IDLE)
		icon_state = "[initial(icon_state)]"
	else
		icon_state = "[initial(icon_state)]_armed"

/mob/living/simple_animal/hostile/hivebot/Allow_Spacemove(var/check_drift = 0)
	return TRUE

/mob/living/simple_animal/hostile/hivebot/AirflowCanMove(n)
	return FALSE

/mob/living/simple_animal/hostile/hivebot/emp_act(severity)
	. = ..()

	LoseTarget()
	change_stance(HOSTILE_STANCE_TIRED)
	addtimer(CALLBACK(src, PROC_REF(wakeup)), 50)
	visible_message(SPAN_DANGER("[src] suffers a teleportation malfunction!"))
	playsound(src.loc, 'sound/effects/teleport.ogg', 25, 1)
	var/turf/random_turf = get_turf(pick(orange(src,7)))
	do_teleport(src, random_turf)

/mob/living/simple_animal/hostile/hivebot/proc/wakeup()
	change_stance(HOSTILE_STANCE_IDLE)


/*############
	SUBTYPES
############*/

/**
 * # Hivebot Guardian
 */
/mob/living/simple_animal/hostile/hivebot/guardian
	health = 80
	maxhealth = 45
	melee_damage_lower = 20
	melee_damage_upper = 20
	wander = 0
	icon_state = "hivebotguardian"
	desc = "A primitive in design, hovering robot, with some menacing looking blades jutting out from it. It bears no manufacturer markings of any kind. This one seems to be of a larger design."
	mob_bump_flag = HEAVY
	mob_swap_flags = ~HEAVY
	mob_push_flags = 0

/mob/living/simple_animal/hostile/hivebot/guardian/Initialize(mapload, mob/living/simple_animal/hostile/hivebotbeacon/beacon)
	. = ..()
	beacon?.guard_amt++

/mob/living/simple_animal/hostile/hivebot/guardian/Destroy()
	astype(parent_beacon?.resolve(), /mob/living/simple_animal/hostile/hivebotbeacon)?.guard_amt--
	return ..()

/mob/living/simple_animal/hostile/hivebot/guardian/think()
	. = ..()
	if(stance != HOSTILE_STANCE_IDLE)
		wander = 1

/**
 * # Hivebot Bomber
 */
/mob/living/simple_animal/hostile/hivebot/bomber
	desc = "A primitive in design, hovering robot, with some menacing looking blades jutting out from it. It bears no manufacturer markings of any kind. This one appears round in design and moves slower than its brethren."
	health = 100
	maxhealth = 100
	icon_state = "hivebotbomber"
	organ_names = list("head", "core", "bottom thruster")
	attacktext = "bumps"
	speed = 8
	var/has_exploded = FALSE

/mob/living/simple_animal/hostile/hivebot/bomber/AttackingTarget()
	..()
	LoseTarget()
	change_stance(HOSTILE_STANCE_TIRED)
	stop_automated_movement = 1
	wander = 0
	if(!has_exploded)
		playsound(src.loc, 'sound/items/countdown.ogg', 125, 1)
		has_exploded = TRUE
		addtimer(CALLBACK(src, PROC_REF(burst)), 20)

/mob/living/simple_animal/hostile/hivebot/bomber/bullet_act(obj/projectile/hitting_projectile, def_zone, piercing_hit)
	if(istype(hitting_projectile, /obj/projectile/bullet/pistol/hivebotspike) || istype(hitting_projectile, /obj/projectile/beam/hivebot))
		return BULLET_ACT_BLOCK
	else if(!has_exploded)
		. = ..()
		if(. != BULLET_ACT_HIT)
			return .

		has_exploded = TRUE
		burst()

/mob/living/simple_animal/hostile/hivebot/bomber/proc/burst()
	fragem(src,10,30,2,3,5,1,FALSE)
	src.gib()

/**
 * # Hivebot Ranged
 */
/mob/living/simple_animal/hostile/hivebot/range
	name = "Hivebot"
	desc = "A primitive in design, hovering robot, with a simple looking launcher sticking out of it. It bears no manufacturer markings of any kind."
	icon_state = "hivebotranged"
	ranged = 1

/mob/living/simple_animal/hostile/hivebot/range/rapid
	projectiletype = /obj/projectile/bullet/pistol/hivebotspike/needle
	rapid = 1

/mob/living/simple_animal/hostile/hivebot/playable
	name = "Hivebot destroyer"
	desc = "A primitive-yet-sturdy hovering robot, with some menacing looking blades jutting out from it. This one seems unusually aware of its surroundings."
	icon_state = "hivebotdestroyer"
	health = 350
	maxhealth = 350
	emote_sounds = list(
		'sound/effects/creatures/hivebot/hivebot-bark-001.ogg',
		'sound/effects/creatures/hivebot/hivebot-bark-003.ogg',
		'sound/effects/creatures/hivebot/hivebot-bark-005.ogg',
	)
	melee_damage_lower = 20
	melee_damage_upper = 30
	armor_penetration = 20
	attacktext = "eviscerates"
	projectiletype = null
	var/playable = TRUE
	speed = -2

/mob/living/simple_animal/hostile/hivebot/playable/Initialize(mapload)
	. = ..()
	add_language(LANGUAGE_HIVEBOT)
	var/number = rand(1000,9999)
	name = initial(name) + " ([number])"
	real_name = name
	if(playable && !ckey && !client)
		SSghostroles.add_spawn_atom("hivebotdestroyer", src)
	default_language = GLOB.all_languages[LANGUAGE_HIVEBOT]

/mob/living/simple_animal/hostile/hivebot/playable/Destroy()
	SSghostroles.remove_spawn_atom("hivebotdestroyer", src)
	return ..()

/mob/living/simple_animal/hostile/hivebot/playable/ranged
	name = "Hivebot marksman"
	desc = "A primitive-yet-sturdy hovering robot, with some menacing looking blades jutting out from it. This one seems to be carefully surveying all activity."
	icon_state = "hivebotmarksman"
	health = 250
	maxhealth = 250
	melee_damage_lower = 10
	melee_damage_upper = 20
	armor_penetration = 20
	attacktext = "stabs"
	ranged = 1
	projectiletype = /obj/projectile/bullet/pistol/medium
	speed = -3

/mob/living/simple_animal/hostile/hivebot/playable/ranged/Initialize(mapload)
	. = ..()
	add_language(LANGUAGE_HIVEBOT)
	var/number = rand(1000,9999)
	name = initial(name) + " ([number])"
	real_name = name
	if(playable && !ckey && !client)
		SSghostroles.add_spawn_atom("hivebotmarksman", src)
	default_language = GLOB.all_languages[LANGUAGE_HIVEBOT]

/mob/living/simple_animal/hostile/hivebot/playable/ranged/Destroy()
	SSghostroles.remove_spawn_atom("hivebotmarksman", src)
	return ..()

/mob/living/simple_animal/hostile/hivebot/playable/overseer
	name = "Hivebot overseer"
	desc = "A primitive-yet-sturdy hovering robot, with some menacing looking blades jutting out from it. This one seems to be buzzing with unseen activity from within."
	icon_state = "hivebotoverseer"
	health = 300
	maxhealth = 300
	melee_damage_lower = 10
	melee_damage_upper = 10
	armor_penetration = 10
	attacktext = "slashes"
	ranged = -1
	projectiletype = /obj/projectile/bullet/pistol/

/mob/living/simple_animal/hostile/hivebot/playable/overseer/Initialize(mapload)
	. = ..()
	add_language(LANGUAGE_HIVEBOT)
	var/number = rand(1000,9999)
	name = initial(name) + " ([number])"
	real_name = name
	if(playable && !ckey && !client)
		SSghostroles.add_spawn_atom("hivebotoverseer", src)
	default_language = GLOB.all_languages[LANGUAGE_HIVEBOT]

/mob/living/simple_animal/hostile/hivebot/playable/overseer/Destroy()
	SSghostroles.remove_spawn_atom("hivebotoverseer", src)
	return ..()

/mob/living/simple_animal/hostile/hivebot/playable/overseer/verb/build_bot()
	set name = "Assemble hivebot"
	set desc = "Assemble a hivebot."
	set category = "Hivebot"

	src.visible_message("\The [src] begins to construct a hivebot.", "You begin to construct a hivebot.", "You hear the sounds of fabrication...")
	if(!do_after(src, 12 SECONDS))
		return
	src.visible_message("\The [src] constructs a hivebot!", "You construct a hivebot!")
	new /mob/living/simple_animal/hostile/hivebot(get_turf(src))

/mob/living/simple_animal/hostile/hivebot/convoy_hauler
	name = "hivebot convoy hauler"
	desc = "A heavily plated cargo drone with a bluespace drive. Its armored hold is loaded with refined materials."
	icon_state = "hivebotharvester"
	health = 90
	maxhealth = 90
	speed = 6
	wander = FALSE
	destroy_surroundings = FALSE
	var/obj/effect/temp_visual/phase/rift/hivebot_breach/escape/escape_rift
	var/jump_ready_at
	var/escaped = FALSE

/mob/living/simple_animal/hostile/hivebot/convoy_hauler/proc/begin_escape(turf/exit_turf)
	escape_rift = new /obj/effect/temp_visual/phase/rift/hivebot_breach/escape(exit_turf)
	jump_ready_at = world.time + 25 SECONDS

/mob/living/simple_animal/hostile/hivebot/convoy_hauler/think()
	// The hauler prioritizes its escape route over pursuing attackers.
	if(QDELETED(escape_rift) || stat == DEAD || stop_thinking || !canmove || incapacitated() || stance == HOSTILE_STANCE_TIRED)
		GLOB.move_manager.stop_looping(src)
		return

	if(loc != escape_rift.loc)
		GLOB.move_manager.jps_move(src, escape_rift, delay = speed, repath_delay = 1 SECOND, max_path_length = 20, minimum_distance = 0, simulated_only = TRUE, skip_first = TRUE, diagonal_handling = DIAGONAL_REMOVE_CLUNKY)
		return

	GLOB.move_manager.stop_looping(src)
	if(world.time < jump_ready_at)
		return

	escaped = TRUE
	new /obj/effect/temp_visual/interdiction_particles(get_turf(src))
	playsound(src, 'sound/effects/teleport.ogg', 34, FALSE, ignore_walls = FALSE)
	qdel(src)

/mob/living/simple_animal/hostile/hivebot/convoy_hauler/Destroy()
	QDEL_NULL(escape_rift)
	return ..()

/obj/item/hivebot_salvage
	name = "hivebot chassis"
	desc = "The battered frame of a hivebot, with steel plates and glass panels still fastened to it."
	icon = 'icons/obj/robot_parts.dmi'
	icon_state = "chest"
	w_class = WEIGHT_CLASS_NORMAL
	var/list/salvage_sheets = list(
		/obj/item/stack/material/steel = 4,
		/obj/item/stack/material/glass = 4
	)

/obj/item/hivebot_salvage/mechanics_hints(mob/user, distance, is_adjacent)
	. = ..()
	. += "Use a crowbar to pry this apart and recover usable material sheets."

/obj/item/hivebot_salvage/attackby(obj/item/attacking_item, mob/user, params)
	if(attacking_item.tool_behaviour != TOOL_CROWBAR)
		return ..()

	to_chat(user, SPAN_NOTICE("You begin prying apart \the [src]."))
	if(!attacking_item.use_tool(src, user, 2 SECONDS, volume = 50) || QDELETED(src))
		return TRUE

	var/turf/drop_turf = get_turf(src)
	if(!drop_turf)
		return TRUE

	for(var/sheet_type in salvage_sheets)
		new sheet_type(drop_turf, salvage_sheets[sheet_type])
	to_chat(user, SPAN_NOTICE("You recover usable materials from \the [src]."))
	qdel(src)
	return TRUE

/obj/item/hivebot_salvage/targeting_assembly
	name = "hivebot targeting assembly"
	desc = "A damaged targeting module in a steel case, with glass optics and silver contacts."
	icon_state = "head"
	salvage_sheets = list(
		/obj/item/stack/material/steel = 2,
		/obj/item/stack/material/glass = 2,
		/obj/item/stack/material/silver = 3
	)

/obj/item/hivebot_salvage/rapid_fire_assembly
	name = "hivebot rapid-fire assembly"
	desc = "A reinforced hivebot weapons assembly with gold circuitry and a sealed phoron reservoir."
	icon_state = "head"
	salvage_sheets = list(
		/obj/item/stack/material/steel = 4,
		/obj/item/stack/material/glass = 4,
		/obj/item/stack/material/plasteel = 4,
		/obj/item/stack/material/gold = 3,
		/obj/item/stack/material/phoron = 4
	)

/obj/item/hivebot_salvage/armored_core
	name = "hivebot armored core"
	desc = "An intact power core encased in plasteel, with gold circuitry and a small phoron reservoir."
	salvage_sheets = list(
		/obj/item/stack/material/plasteel = 7,
		/obj/item/stack/material/gold = 4,
		/obj/item/stack/material/phoron = 2
	)

/obj/item/hivebot_salvage/armored_core/convoy
	name = "hivebot convoy cargo core"
	desc = "An armored cargo module packed with gold circuitry and sealed phoron reserves."
