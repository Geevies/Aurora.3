//Compute how to fire.....
//Return TRUE if a target was found, FALSE otherwise.
/obj/item/gun/proc/PreFire(atom/A, mob/living/user, params)
	. = istype(user) && user.aim_at(A, src)
	if(.)
		SEND_SIGNAL(src, COMSIG_GUN_AIM, user, A)
