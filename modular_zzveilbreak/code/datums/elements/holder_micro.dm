/datum/element/mob_holder/micro/Attach(datum/target, worn_state, alt_worn, right_hand, left_hand, inv_slots = NONE, proctype, escape_on_find)
	. = ..()
	if(. != ELEMENT_INCOMPATIBLE)
		RegisterSignal(target, COMSIG_MOVABLE_PRE_IMPACT, PROC_REF(on_pre_impact))

/datum/element/mob_holder/micro/Detach(datum/source, force)
	UnregisterSignal(source, COMSIG_MOVABLE_PRE_IMPACT)
	return ..()

/datum/element/mob_holder/micro/proc/on_pre_impact(mob/living/carbon/source, atom/hit_atom, datum/thrownthing/throwingdatum)
	SIGNAL_HANDLER

	if(!ishuman(hit_atom) || hit_atom == source || source.buckled || istype(source.loc, /obj/item/mob_holder))
		return
	var/mob/living/carbon/human/catcher = hit_atom
	if(!catcher.can_catch_item(try_offhand = TRUE))
		return
	if(!HAS_TRAIT(source, TRAIT_CAN_BE_PICKED_UP) && COMPARE_SIZES_WITH_LIMBLOSS(catcher, source) < 2.0)
		return

	var/obj/item/mob_holder/micro/holder = new(get_turf(source), source, worn_state, alt_worn, right_hand, left_hand, inv_slots)
	if(!holder)
		return
	if(!catcher.put_in_hands(holder))
		holder.release(display_messages = FALSE)
		return

	catcher.throw_mode_off(THROW_MODE_TOGGLE)
	catcher.visible_message(
		span_warning("[catcher] catches [source] mid-air!"),
		span_notice("You catch [source] mid-air!"),
	)
	to_chat(source, span_notice("[catcher] catches you mid-air!"))
	return COMPONENT_MOVABLE_IMPACT_NEVERMIND

/datum/element/mob_holder/micro/on_resize(mob/living/micro, new_size, old_size)
	var/obj/item/mob_holder/holder = micro.loc
	if(!istype(holder))
		return
	var/mob/living/living = get_atom_on_turf(micro.loc, /mob/living)
	if(!istype(living))
		holder.release()
		return
	if(!HAS_TRAIT(micro, TRAIT_CAN_BE_PICKED_UP) && COMPARE_SIZES_WITH_LIMBLOSS(living, micro) < 2.0)
		living.visible_message(span_warning("\The [living] drops [micro] as [micro.p_they()] grow\s too big to carry."),
							span_warning("You drop \The [living] as [living.p_they()] grow\s too big to carry."))
		holder.release()

/datum/element/mob_holder/micro/on_examine(mob/living/source, mob/user, list/examine_list)
	if(ishuman(user) && !istype(source.loc, /obj/item/mob_holder) && (HAS_TRAIT(source, TRAIT_CAN_BE_PICKED_UP) || COMPARE_SIZES_WITH_LIMBLOSS(user, source) >= 2.0))
		examine_list += span_notice("Looks like [source.p_they(FALSE)] can be picked up using <b>Alt+Click and grab intent</b>!")

/datum/element/mob_holder/micro/mob_try_pickup_micro(mob/living/carbon/source, mob/living/carbon/user)
	if(!ishuman(user) || !user.Adjacent(source) || user.incapacitated)
		return FALSE
	if(!(resolve_intent_name(user) == "grab"))
		return FALSE
	if(source == user)
		to_chat(user, span_warning("You can't pick yourself up."))
		source.balloon_alert(user, "cannot pick yourself!")
		return FALSE
	if(!HAS_TRAIT(source, TRAIT_CAN_BE_PICKED_UP) && COMPARE_SIZES_WITH_LIMBLOSS(user, source) < 2.0)
		to_chat(user, span_warning("They're too big to pick up!"))
		source.balloon_alert(user, "too big to pick up!")
		return FALSE
	if(user.get_active_held_item())
		to_chat(user, span_warning("Your hands are full!"))
		source.balloon_alert(user, "hands are full!")
		return FALSE
	if(source.buckled)
		to_chat(user, span_warning("[source] is buckled to something!"))
		source.balloon_alert(user, "buckled to something!")
		return FALSE
	source.visible_message(span_warning("[user] starts picking up [source]."), \
					span_userdanger("[user] starts picking you up!"))
	source.balloon_alert(user, "picking up")
	var/time_required = HAS_TRAIT(source, TRAIT_CAN_BE_PICKED_UP) ? 2 SECONDS : (COMPARE_SIZES_WITH_LIMBLOSS(source, user) * 4 SECONDS)
	if(!do_after(user, time_required, source))
		return FALSE

	if(user.get_active_held_item())
		to_chat(user, span_warning("Your hands are full!"))
		source.balloon_alert(user, "hands full!")
		return FALSE
	if(source.buckled)
		to_chat(user, span_warning("[source] is buckled to something!"))
		source.balloon_alert(user, "buckled!")
		return FALSE

	source.visible_message(span_warning("[user] picks up [source]!"),
					span_userdanger("[user] picks you up!"))
	source.drop_all_held_items()
	mob_pickup_micro(source, user)
	return CLICK_ACTION_SUCCESS
