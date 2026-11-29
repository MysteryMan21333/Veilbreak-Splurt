/mob/living/simple_animal/hostile/megafauna/melos_vecare
	name = "Melos Vecare"
	desc = "A siren corrupted by the void, her song now weaves destruction and chaos."
	achievement_type = /datum/award/achievement/veilbreak/melos_vecare_kill
	icon = 'modular_zzveilbreak/icons/bosses/melos.dmi'
	icon_state = "idle"
	icon_living = "idle"
	pixel_x = -16
	pixel_y = -16
	bound_width = 32
	bound_height = 32
	speak_chance = 0
	maxHealth = 3000
	health = 3000
	harm_intent_damage = 10
	melee_damage_lower = 7
	melee_damage_upper = 13
	attack_verb_continuous = "blasts"
	attack_verb_simple = "blast"
	attack_sound = 'modular_zzveilbreak/sound/weapons/voidling_attack.ogg'
	faction = list("void")
	environment_smash = ENVIRONMENT_SMASH_NONE
	stat_attack = CONSCIOUS
	robust_searching = TRUE
	del_on_death = TRUE
	dodging = FALSE
	var/ability_cooldown = 0
	var/spell_range = 12
	var/ability_uses_counter = 0
	var/lyric_index = 1
	anchored = TRUE

	var/list/death_messages = list(
		"Death will not accept me...",
		"The void will cast me out, forevermore.",
		"I will find my lover, not even death will stop me.")

	death(gibbed)
		var/dropped_loot = pick_loot_from_table(melos_vecare_drops)
		if(dropped_loot)
			new dropped_loot(loc)
		new /obj/item/paper/lore/melos_story(loc)
		var/msg = pick(death_messages)
		visible_message("<span style='color:#8a2be2; font-style:italic; '>[msg]</span>")
		veilbreak_void_creature_scaling_on_void_boss_death()
		return ..(gibbed)


/mob/living/simple_animal/hostile/megafauna/melos_vecare/Life(seconds_per_tick = SSMOBS_DT, times_fired)
	. = ..()
	if(stat == DEAD || QDELETED(src))
		return
	if(world.time > ability_cooldown)
		var/has_target = FALSE
		for(var/mob/living/L in range(spell_range, src))
			if(L != src && !L.stat)
				if(!length(L.faction & faction)) // Check if the mob is not in the void faction
					has_target = TRUE
					break

		if(!has_target)
			return

		ability_uses_counter++
		if(ability_uses_counter % 3 == 0)
			if(lyric_index <= length(GLOB.melos_lyrics))
				var/lyric = GLOB.melos_lyrics[lyric_index]
				// Using a similar style to other void entities for consistency.
				visible_message("<span style='color:#8a2be2; font-style:italic;'>[src] sings, \"[lyric]\"</span>")
				flick("singing", src)
				lyric_index++

		ability_cooldown = world.time + 6 SECONDS
		var/ability = pick("push", "pull")
		for(var/mob/living/L in range(spell_range, src))
			if(L == src || (FACTION_VOID in L.faction))
				continue
			if(ability == "push")
				var/dir = get_dir(src, L)
				L.throw_at(get_edge_target_turf(L, dir), 5, 1)
				new /obj/effect/temp_visual/voidout(get_turf(L))
			else
				L.throw_at(src.loc, 5, 1)
				new /obj/effect/temp_visual/voidin(get_turf(L))
		// Mark tiles immediately after push/pull
		melos_vecare_mark_tiles()

/mob/living/simple_animal/hostile/megafauna/melos_vecare/proc/melos_vecare_mark_tiles()
	var/list/tiles = list()
	for(var/turf/T in range(spell_range, src))
		if(isopenturf(T))
			tiles += T
	var/num_to_mark = round(length(tiles) * 0.4)
	if(num_to_mark <= 0)
		return
	shuffle_inplace(tiles)
	var/list/marked_turfs = list()
	for(var/i in 1 to num_to_mark)
		var/turf/T = tiles[i]
		var/effect_type = pick("water", "void")
		marked_turfs[T] = effect_type
		new /obj/effect/temp_visual/melos_mark(T)
	addtimer(CALLBACK(src, PROC_REF(melos_vecare_apply_effects), marked_turfs), 1 SECONDS)

/mob/living/simple_animal/hostile/megafauna/melos_vecare/proc/melos_vecare_apply_effects(list/marked_turfs)
	if(QDELETED(src))
		return
	for(var/turf/T as anything in marked_turfs)
		if(!T)
			continue
		melos_vecare_apply_effect(T, marked_turfs[T])

/mob/living/simple_animal/hostile/megafauna/melos_vecare/proc/melos_vecare_apply_effect(turf/T, effect_type)
	for(var/mob/living/L in T)
		if(L == src || (FACTION_VOID in L.faction))
			continue
		if(effect_type == "water")
			L.adjust_brute_loss(25)
			new /obj/effect/temp_visual/water_torrent(T)
		else
			L.adjust_fire_loss(25)
			new /obj/effect/temp_visual/void_torrent(T)

/obj/effect/temp_visual/melos_mark
	icon = 'modular_zzveilbreak/icons/bosses/melos_vecare.dmi'
	icon_state = "mark"
	duration = 1 SECONDS

/obj/effect/temp_visual/water_torrent
	icon = 'modular_zzveilbreak/icons/bosses/melos_vecare.dmi'
	icon_state = "water"
	duration = 1.5 SECONDS

/obj/effect/temp_visual/void_torrent
	icon = 'modular_zzveilbreak/icons/bosses/melos_vecare.dmi'
	icon_state = "void"
	duration = 1.5 SECONDS
