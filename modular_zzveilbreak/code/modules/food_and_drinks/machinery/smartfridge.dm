// override the stupid smart fridges constant desire for power
/obj/machinery/smartfridge/drying/rack
	active_power_usage = 0

/obj/machinery/smartfridge/drying/rack/powered()
	return anchored

/obj/machinery/smartfridge/drying/rack/toggle_drying(forceoff, mob/user)
	. = ..()
	update_use_power(NO_POWER_USE)

