// override the stupid smart fridges constant desire for power
/obj/machinery/smartfridge/drying/rack
	active_power_usage = 0

/obj/machinery/smartfridge/drying/rack/powered()
	return anchored

/obj/machinery/smartfridge/drying/rack/toggle_drying(forceoff, mob/user)
	. = ..()
	update_use_power(NO_POWER_USE)

/obj/machinery/smartfridge/drying/rack/wrench_act(mob/living/user, obj/item/tool)
	if(anchored)
		to_chat(user, span_notice("You begin unsecuring [src]..."))
	else
		to_chat(user, span_notice("You begin securing [src]..."))
	if(!tool.use_tool(src, user, 2 SECONDS, volume = 50))
		return ITEM_INTERACT_BLOCKING
	set_anchored(!anchored)
	power_change()
	to_chat(user, span_notice("You [anchored ? "secure" : "unsecure"] [src]."))
	return ITEM_INTERACT_SUCCESS
