#define MUTE_DEAF (1<<0)
#define MUTE_PREF (1<<1)
#define MUTE_RANGE (1<<2)

/datum/online_jukebox
	var/online_track_url
	var/online_track_name
	var/online_track_duration = 0
	var/online_track_hash
	var/playing_online = FALSE
	var/track_start_time = 0
	var/volume = 50
	var/sound_loops = FALSE
	var/sound/active_song_sound
	var/online_error_message = ""
	var/datum/online_jukebox_ui/ui
	var/atom/parent_atom
	var/last_ui_update = 0
	var/ui_update_cooldown = 10
	var/list/listeners = list()
	var/sound_range
	var/x_cutoff
	var/z_cutoff
	var/online_channel
	var/downloading = FALSE

/datum/online_jukebox/New(atom/new_parent)
	parent_atom = new_parent
	online_channel = allocate_jukebox_channel()

	if(isnull(sound_range))
		sound_range = world.view
		var/list/worldviewsize = getviewsize(sound_range)
		x_cutoff = ceil(worldviewsize[1] * 1.25 / 2)
		z_cutoff = ceil(worldviewsize[2] * 1.25 / 2)

	var/static/list/connections = list(COMSIG_ATOM_ENTERED = PROC_REF(check_new_listener))
	AddComponent(/datum/component/connect_range, parent_atom, connections, max(x_cutoff, z_cutoff))
	if(parent_atom)
		RegisterSignal(parent_atom, COMSIG_MOVABLE_MOVED, PROC_REF(on_parent_moved))
		RegisterSignal(parent_atom, COMSIG_ENTER_AREA, PROC_REF(on_parent_enter_area))
		RegisterSignal(parent_atom, COMSIG_QDELETING, PROC_REF(on_parent_deleted))

	ui = new /datum/online_jukebox_ui(src)
	GLOB.online_jukeboxes += src

	if(!GLOB.jukebox_library_initialized)
		initialize_jukebox_library()

/datum/online_jukebox/Destroy()
	GLOB.online_jukeboxes -= src
	stop_music()
	if(parent_atom)
		UnregisterSignal(parent_atom, list(COMSIG_MOVABLE_MOVED, COMSIG_ENTER_AREA, COMSIG_QDELETING))
	if(online_channel)
		free_jukebox_channel(online_channel)
	QDEL_NULL(ui)
	parent_atom = null
	return ..()

/datum/online_jukebox/proc/on_parent_moved(datum/source)
	SIGNAL_HANDLER
	if(active_song_sound)
		update_all()

/datum/online_jukebox/proc/on_parent_enter_area(datum/source, area/entered_area)
	SIGNAL_HANDLER
	if(active_song_sound)
		active_song_sound.environment = entered_area?.sound_environment || SOUND_ENVIRONMENT_NONE
		update_all()

/datum/online_jukebox/proc/on_parent_deleted(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/datum/online_jukebox/proc/check_new_listener(datum/source, atom/movable/entered)
	SIGNAL_HANDLER
	if(!active_song_sound || !ismob(entered) || (entered in listeners))
		return
	register_listener(entered)

/datum/online_jukebox/proc/process_tick()
	if(!playing_online || QDELETED(src))
		return

	if(ui && (world.time >= last_ui_update + ui_update_cooldown))
		ui.update_ui()
		last_ui_update = world.time

	if(world.time - track_start_time >= online_track_duration)
		if(!sound_loops)
			stop_music()
		else
			if(online_track_hash)
				play_library_track_internal(online_track_hash, null)
			else
				stop_music()

/datum/online_jukebox/proc/get_ui_handler()
	return ui

/datum/online_jukebox/proc/get_online_ui_data()
	var/list/data = list()
	data["online_track_url"] = online_track_url
	data["online_track_name"] = online_track_name
	data["online_track_duration"] = online_track_duration
	data["playing_online"] = playing_online
	data["track_progress"] = get_track_progress()
	data["online_error_message"] = online_error_message
	data["volume"] = volume
	data["sound_loops"] = sound_loops
	data["api_healthy"] = jukebox_api_healthy()
	data["active_song_sound"] = !!active_song_sound
	data["library_tracks"] = get_library_tracks_ui_data()
	data["library_stats"] = get_jukebox_library_stats()
	data["update_timestamp"] = world.time
	data["downloading"] = downloading
	return data

/datum/online_jukebox/proc/get_track_progress()
	if(!playing_online || !online_track_duration || !track_start_time)
		return 0
	var/progress = world.time - track_start_time
	if(progress >= online_track_duration)
		if(sound_loops)
			return 0
		else
			return online_track_duration
	return progress

/datum/online_jukebox/proc/play_library_track_on_success(url_hash, mob/user)
	var/list/track_data = GLOB.jukebox_library_tracks[url_hash]
	if(!track_data)
		online_error_message = "Track downloaded but not found in library"
		ui?.update_ui()
		return FALSE
	online_error_message = ""
	return play_library_track(url_hash, user)

/datum/online_jukebox/proc/play_library_track(url_hash, mob/user)
	var/list/track_data = GLOB.jukebox_library_tracks[url_hash]
	if(!track_data)
		online_error_message = "Track not found in library"
		ui?.update_ui()
		return FALSE
	var/sounds_dir = get_jukebox_sounds_dir()
	var/sound_path = "[sounds_dir]/[url_hash].ogg"
	if(fexists(sound_path))
		return play_library_track_internal(url_hash, user)

	online_error_message = "Waiting for sound file..."
	ui?.update_ui()

	addtimer(CALLBACK(src, PROC_REF(poll_for_file), url_hash, user, sound_path, 10), 30)

/datum/online_jukebox/proc/poll_for_file(url_hash, mob/user, sound_path, attempts)
	if(QDELETED(src))
		return
	if(fexists(sound_path))
		play_library_track_internal(url_hash, user)
		return
	if(attempts > 0)
		addtimer(CALLBACK(src, PROC_REF(poll_for_file), url_hash, user, sound_path, attempts - 1), 10)
	else
		online_error_message = "Sound file missing; try refreshing the library."
		ui?.update_ui()

/datum/online_jukebox/proc/play_library_track_internal(url_hash, mob/user)
	var/list/track_data = GLOB.jukebox_library_tracks[url_hash]
	if(!track_data)
		return FALSE

	var/obj/machinery/jukebox/online/parent_obj = parent_atom
	if(istype(parent_obj) && !parent_obj.anchored)
		online_error_message = "The jukebox must be secured to the floor to play music!"
		ui?.update_ui()
		return FALSE

	if(parent_obj?.music_player && parent_obj.music_player.active_song_sound)
		var/legacy_channel = parent_obj.music_player.active_song_sound.channel || CHANNEL_JUKEBOX
		parent_obj.music_player.active_song_sound = null
		for(var/mob/M in GLOB.player_list)
			if(M?.client)
				M.stop_sound_channel(legacy_channel)

	stop_music()

	online_track_name = track_data["track_name"]
	online_track_duration = track_data["duration"] * 10
	online_track_hash = url_hash
	playing_online = TRUE
	track_start_time = world.time
	online_error_message = ""

	var/sound_path = "[get_jukebox_sounds_dir()]/[url_hash].ogg"
	var/area/juke_area = get_area(parent_atom)

	var/sound/S = sound(file(sound_path))
	S.channel = online_channel
	S.priority = 255
	S.falloff = 2
	S.volume = volume
	if(juke_area)
		S.environment = juke_area.sound_environment
	else
		S.environment = SOUND_ENVIRONMENT_NONE
	S.repeat = sound_loops
	S.status = SOUND_STREAM

	active_song_sound = S

	for(var/mob/nearby in hearers(sound_range, parent_atom))
		if(nearby.client)
			register_listener(nearby)

	record_jukebox_play(url_hash)
	ui?.update_ui()
	return TRUE

/datum/online_jukebox/proc/stop_music()
	if(!playing_online && !active_song_sound)
		return

	playing_online = FALSE
	active_song_sound = null
	online_error_message = ""

	var/list/current_listeners = listeners.Copy()
	for(var/mob/M in current_listeners)
		deregister_listener(M)

	online_track_url = null
	online_track_name = null
	online_track_duration = 0
	online_track_hash = null
	track_start_time = 0

	var/obj/machinery/jukebox/online/parent = parent_atom
	if(istype(parent))
		if(parent.music_player)
			parent.music_player.unlisten_all()
			parent.music_player.active_song_sound = null
		parent.update_appearance()

	ui?.update_ui()

/datum/online_jukebox/proc/set_new_volume(new_volume)
	volume = clamp(new_volume, 0, 100)
	if(active_song_sound)
		active_song_sound.volume = volume
		update_all()
	ui?.update_ui()

/datum/online_jukebox/proc/unlisten_all()
	for(var/mob/M in listeners)
		deregister_listener(M)
	listeners.Cut()

/datum/online_jukebox/proc/update_all()
	for(var/mob/listening in listeners)
		update_listener(listening)

/datum/online_jukebox/proc/register_listener(mob/new_listener)
	if(!new_listener.client || (new_listener in listeners))
		return

	listeners[new_listener] = NONE
	RegisterSignal(new_listener, COMSIG_QDELETING, PROC_REF(listener_deleted))
	RegisterSignals(new_listener, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_JUKEBOX_PREFERENCE_APPLIED), PROC_REF(listener_moved))
	RegisterSignals(new_listener, list(SIGNAL_ADDTRAIT(TRAIT_DEAF), SIGNAL_REMOVETRAIT(TRAIT_DEAF)), PROC_REF(listener_deaf))

	update_listener(new_listener)
	listeners[new_listener] |= SOUND_UPDATE

/datum/online_jukebox/proc/listener_deleted(mob/source)
	SIGNAL_HANDLER
	deregister_listener(source)

/datum/online_jukebox/proc/listener_moved(mob/source)
	SIGNAL_HANDLER
	update_listener(source)

/datum/online_jukebox/proc/listener_deaf(mob/source)
	SIGNAL_HANDLER
	update_listener(source)

/datum/online_jukebox/proc/deregister_listener(mob/no_longer_listening)
	if(!no_longer_listening)
		return

	listeners -= no_longer_listening

	var/sound/stop_cmd = sound(null)
	stop_cmd.channel = online_channel
	stop_cmd.priority = 255
	SEND_SOUND(no_longer_listening, stop_cmd)

	UnregisterSignal(no_longer_listening, list(
		COMSIG_MOB_LOGIN,
		COMSIG_QDELETING,
		COMSIG_MOVABLE_MOVED,
		COMSIG_MOB_JUKEBOX_PREFERENCE_APPLIED,
		SIGNAL_ADDTRAIT(TRAIT_DEAF),
		SIGNAL_REMOVETRAIT(TRAIT_DEAF),
	))

/datum/online_jukebox/proc/update_listener(mob/listener)
	if(!active_song_sound || !listener.client || QDELETED(src))
		return

	var/turf/sound_turf = get_turf(parent_atom)
	var/turf/listener_turf = get_turf(listener)

	var/too_far = FALSE
	if(!sound_turf || !listener_turf || sound_turf.z != listener_turf.z)
		too_far = TRUE
	else
		var/dist_x = abs(sound_turf.x - listener_turf.x)
		var/dist_y = abs(sound_turf.y - listener_turf.y)
		if(dist_x > x_cutoff || dist_y > z_cutoff)
			too_far = TRUE

	var/pref_volume = listener.client.prefs.read_preference(/datum/preference/numeric/volume/sound_jukebox)

	if(too_far || !pref_volume || HAS_TRAIT(listener, TRAIT_DEAF))
		deregister_listener(listener)
		return

	var/sound/sending = sound(active_song_sound)
	sending.channel = online_channel
	sending.x = sound_turf.x - listener_turf.x
	sending.y = sound_turf.y - listener_turf.y
	sending.z = 0
	sending.volume = volume * (pref_volume / 100)

	var/is_updating = (listeners[listener] & SOUND_UPDATE)
	if(!is_updating && track_start_time)
		var/elapsed_ticks = world.time - track_start_time
		if(elapsed_ticks > 0)
			sending.offset = elapsed_ticks / 10

	sending.status = active_song_sound.status | is_updating

	SEND_SOUND(listener, sending)
