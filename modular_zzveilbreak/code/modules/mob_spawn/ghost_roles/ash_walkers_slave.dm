/obj/effect/mob_spawn/ghost_role/human/ash_walkers_slave/post_transfer_prefs(mob/living/new_spawn)
	. = ..()

	if(!HAS_TRAIT(new_spawn, TRAIT_ROBOTIC_DNA_ORGANS))
		var/obj/item/organ/lungs/lavaland/lungs = new /obj/item/organ/lungs/lavaland()
		lungs.replace_into(new_spawn)
		var/obj/item/organ/tongue/lizard/tongue = new /obj/item/organ/tongue/lizard()
		tongue.replace_into(new_spawn)
		var/obj/item/organ/brain/primitive/brain = new /obj/item/organ/brain/primitive()
		brain.replace_into(new_spawn)
	else
		new_spawn.put_in_hands(new /obj/item/stock_parts/power_store/cell/infinite/abductor(new_spawn))

	new_spawn.grant_language(/datum/language/draconic, source = LANGUAGE_SPAWNER)
	new_spawn.grant_language(/datum/language/ashtongue, source = LANGUAGE_SPAWNER)
	new_spawn.remove_language(/datum/language/common)
