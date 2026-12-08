//Newly built bots should now start unlocked when built.
/mob/living/basic/bot/Initialize(mapload)
	. = ..()
	if(mapload)
		return
	if(!istype(src, /mob/living/basic/bot/secbot) || istype(src, /mob/living/basic/bot/secbot/honkbot))
		bot_access_flags &= ~BOT_COVER_LOCKED
