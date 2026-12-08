//Say bye bye to the packing penuts, can set stuff to true if you want them back or just purge the file I guess?
/obj/structure/closet
	packable = FALSE
	start_packed = FALSE

/obj/structure/closet/crate
	packable = FALSE

/obj/structure/closet/crate/cardboard
	packable = FALSE

/obj/structure/closet/crate/mail
	packable = FALSE

/obj/structure/closet/proc/get_packed()
	return FALSE
