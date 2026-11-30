/mob/living/silicon/grippedby(mob/living/user, instant = FALSE) //allows silicons (including borgs) to be aggro grabbed, but not neck/kill grabbed
	if(user.grab_state < GRAB_AGGRESSIVE)
		return ..()
	return
