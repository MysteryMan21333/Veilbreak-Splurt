/obj/machinery/void_infuser
	name = "void infuser"
	desc = "A strange, pulsing machine that infuses items with void shards."
	icon = 'modular_zzveilbreak/icons/obj/machines/void_infuser.dmi'
	icon_state = "v_infuser"
	density = TRUE
	anchored = TRUE
	use_power = IDLE_POWER_USE
	idle_power_usage = 5000
	active_power_usage = 50000
	circuit = /obj/item/circuitboard/machine/void_infuser
	var/is_infusing = FALSE
	var/infusion_start_time = 0
	var/infusion_duration = 5 SECONDS
	var/list/cached_item_icons

/obj/machinery/void_infuser/Destroy()
	cached_item_icons = null
	return ..()

/obj/machinery/void_infuser/update_icon_state()
	. = ..()
	if(machine_stat & (NOPOWER|BROKEN))
		icon_state = "v_infuser_t"
		return
	icon_state = is_infusing ? "v_infuser_process" : "v_infuser"

/obj/machinery/void_infuser/RefreshParts()
	. = ..()
	var/cap_rating = 0
	for(var/datum/stock_part/capacitor/C in component_parts)
		cap_rating += C.tier
	// 2 basic caps = 2. High tier = 8.
	idle_power_usage = max(100, 6000 - (1000 * cap_rating))
	active_power_usage = max(1000, 600000 - (50000 * cap_rating))

/obj/machinery/void_infuser/attackby(obj/item/W, mob/living/user, params)
	// Let tool interactions (screwdriver, crowbar, etc.) pass through to normal machinery handling,
	// unless inserting an infusable tool-weapon (such as a plasma cutter) into a closed, intact infuser.
	if(length(W.get_all_tool_behaviours()) && (!istype(W, /obj/item/gun/energy/plasmacutter) || panel_open || (machine_stat & BROKEN)))
		return ..()

	if(istype(W, /obj/item/voidshard) || W.w_class <= WEIGHT_CLASS_BULKY)
		var/loaded_count = 0
		for(var/obj/item/I in contents)
			if(I == circuit || (component_parts && (I in component_parts))) continue
			loaded_count++
		if(loaded_count >= 2)
			to_chat(user, "<span class='warning'>\\The [src] is full!</span>")
			return TRUE
		if(is_infusing)
			to_chat(user, "<span class='warning'>\The [src] is busy infusing!</span>")
			return TRUE
		if(!user.transferItemToLoc(W, src))
			return TRUE
		to_chat(user, "<span class='notice'>You insert \the [W] into \the [src].</span>")
		return TRUE
	return ..()

/obj/machinery/void_infuser/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "VoidInfuser")
		ui.open()

/obj/machinery/void_infuser/ui_data(mob/user)
	var/list/data = list()
	data["is_infusing"] = is_infusing
	data["infusion_progress"] = is_infusing ? clamp((world.time - infusion_start_time) / infusion_duration, 0, 1) : 0

	var/list/items = list()
	var/has_shard = FALSE
	var/has_target = FALSE

	for(var/obj/item/I in contents)
		if(I == circuit || (component_parts && (I in component_parts))) continue
		var/list/item_data = list()
		var/item_ref = REF(I)
		var/cache_key = "[item_ref]:[I.icon]:[I.icon_state]"
		var/cached_b64 = cached_item_icons?[cache_key]
		if(!cached_b64)
			cached_b64 = icon2base64(getFlatIcon(image(icon = I.icon, icon_state = I.icon_state), no_anim = TRUE))
			LAZYSET(cached_item_icons, cache_key, cached_b64)
		item_data["name"] = I.name
		item_data["ref"] = item_ref
		item_data["icon"] = cached_b64
		item_data["is_shard"] = istype(I, /obj/item/voidshard)

		if(istype(I, /obj/item/voidshard))
			has_shard = TRUE
		else
			has_target = TRUE

		items += list(item_data)

	data["items"] = items
	data["can_infuse"] = (has_shard && has_target)

	var/static/list/cached_recipe_names
	if(!cached_recipe_names)
		cached_recipe_names = list()
		for(var/datum/void_infusion_recipe/recipe_path as anything in subtypesof(/datum/void_infusion_recipe))
			if(!initial(recipe_path.show_in_ui))
				continue
			var/recipe_label = initial(recipe_path.display_name)
			if(!recipe_label)
				var/obj/item/target_path = initial(recipe_path.target_type)
				if(target_path)
					recipe_label = format_text(initial(target_path.name))
			if(recipe_label)
				cached_recipe_names |= recipe_label
	data["recipes"] = cached_recipe_names

	return data

/obj/machinery/void_infuser/ui_act(action, params, datum/tgui/ui)
	. = ..()
	if(.)
		return

	if(is_infusing)
		return TRUE

	var/mob/user = usr
	switch(action)
		if("eject")
			var/obj/item/target = locate(params["ref"]) in contents
			if(!target || target == circuit || (component_parts && (target in component_parts)))
				return TRUE
			cached_item_icons = null
			target.forceMove(drop_location())
			to_chat(user, "<span class='notice'>You eject \the [target] from \the [src].</span>")
			return TRUE

		if("infuse")
			var/obj/item/voidshard/shard = locate(/obj/item/voidshard) in contents
			var/obj/item/target_item
			for(var/obj/item/I in contents)
				if(I == circuit || (component_parts && (I in component_parts))) continue
				if(I != shard)
					target_item = I
					break

			if(!shard || !target_item)
				return TRUE

			is_infusing = TRUE
			infusion_start_time = world.time
			update_appearance()
			to_chat(user, "<span class='notice'>\The [src] starts humming as it prepares the infusion...</span>")

			// Force UI update so it shows as infusing
			SStgui.update_uis(src)

			INVOKE_ASYNC(src, PROC_REF(do_infuse), user, shard, target_item)
			return TRUE

/obj/machinery/void_infuser/proc/do_infuse(mob/user, obj/item/voidshard/shard, obj/item/target_item)
	var/loops = round(infusion_duration / (0.5 SECONDS))
	use_power = ACTIVE_POWER_USE
	for(var/i in 1 to loops)
		sleep(0.5 SECONDS)
		if(QDELETED(src))
			return
		if(!(shard in contents) || !(target_item in contents) || (machine_stat & (NOPOWER|BROKEN)))
			break
		SStgui.update_uis(src)

	if(QDELETED(src))
		return

	use_power = IDLE_POWER_USE

	if(!(shard in contents) || !(target_item in contents) || (machine_stat & (NOPOWER|BROKEN)))
		is_infusing = FALSE
		infusion_start_time = 0
		update_appearance()
		SStgui.update_uis(src)
		return

	var/static/list/cached_recipes
	if(!cached_recipes)
		cached_recipes = list()
		for(var/T in subtypesof(/datum/void_infusion_recipe))
			cached_recipes += new T()

	var/success = FALSE
	var/datum/void_infusion_recipe/recipe
	for(var/datum/void_infusion_recipe/R as anything in cached_recipes)
		if(R.matches(target_item))
			recipe = R
			break

	if(recipe)
		success = recipe.apply(target_item)
		if(success)
			playsound(loc, 'modular_zzveilbreak/sound/effects/shard-infusion.mp3', 50, 1)
			qdel(shard)

	if(user)
		if(success)
			to_chat(user, "<span class='notice'>\The [src] dings successfully! The infusion is complete.</span>")
		else
			to_chat(user, "<span class='warning'>\The [src] buzzes angrily. The infusion failed. \The [target_item] might not be compatible or is already infused.</span>")

	cached_item_icons = null
	for(var/obj/item/I in contents)
		if(I == circuit || (component_parts && (I in component_parts))) continue
		I.forceMove(drop_location())

	is_infusing = FALSE
	infusion_start_time = 0
	update_appearance()
	SStgui.update_uis(src)

/obj/item/circuitboard/machine/void_infuser
	name = "Void Infuser"
	desc = "The circuit board for a void infuser."
	greyscale_colors = CIRCUIT_COLOR_GENERIC
	build_path = /obj/machinery/void_infuser
	req_components = list(
		/datum/stock_part/servo = 2,
		/datum/stock_part/micro_laser = 2,
		/datum/stock_part/capacitor = 2,
	)
	needs_anchored = TRUE

/datum/design/board/void_infuser
	name = "Machine Design (Void Infuser)"
	desc = "Allows for the construction of circuit boards used to build a void infuser."
	id = "void_infuser_board"
	build_path = /obj/item/circuitboard/machine/void_infuser
	category = list(
		RND_CATEGORY_MACHINE + RND_SUBCATEGORY_MACHINE_ENGINEERING
	)
	departmental_flags = DEPARTMENT_BITFLAG_SCIENCE | DEPARTMENT_BITFLAG_CARGO | DEPARTMENT_BITFLAG_ENGINEERING
