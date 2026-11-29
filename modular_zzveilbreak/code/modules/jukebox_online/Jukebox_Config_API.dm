GLOBAL_LIST_EMPTY(jukebox_library_tracks)
GLOBAL_VAR_INIT(jukebox_library_initialized, FALSE)
GLOBAL_LIST_EMPTY(online_jukeboxes)
GLOBAL_VAR_INIT(jukebox_api_url, "http://localhost:8001")
GLOBAL_VAR_INIT(jukebox_api_status, FALSE)
GLOBAL_VAR_INIT(jukebox_last_check, 0)
GLOBAL_DATUM_INIT(jukebox_api_handler, /datum/jukebox_api_handler, new /datum/jukebox_api_handler)
GLOBAL_LIST_EMPTY(jukebox_sorted_tracks_cache)
GLOBAL_VAR_INIT(jukebox_sorted_cache_valid, FALSE)
GLOBAL_LIST_EMPTY(jukebox_available_channels)

#define JUKEBOX_MUSIC_DIR_NAME "jukebox_music"
#define JUKEBOX_SOUNDS_DIR_NAME "jukebox_music/sounds"
#define JUKEBOX_LIBRARY_FILE_NAME "jukebox_music/music_library.json"
#define JUKEBOX_HTTP_TIMEOUT 300
#define JUKEBOX_DOWNLOAD_COOLDOWN 100
#define JUKEBOX_CHANNEL_MIN 190
#define JUKEBOX_CHANNEL_MAX 1024

/proc/mob_by_key(key_to_find)
	if(!key_to_find)
		return null
	var/client/C = GLOB.directory[key_to_find]
	return C?.mob

/proc/time_to_text(time_in_seconds)
	return time2text(time_in_seconds, "YYYY/MM/DD hh:mm:ss")

/proc/get_jukebox_music_dir()
	var/static/jukebox_dir_cache
	if(jukebox_dir_cache)
		return jukebox_dir_cache
	var/local_path = "data/config/jukebox_music"
	if(fexists(local_path))
		jukebox_dir_cache = local_path
		return local_path
	var/shared_path = "/srv/tgstation_instances/livenew/Configuration/GameStaticFiles/config/jukebox_music"
	if(fexists(shared_path))
		jukebox_dir_cache = shared_path
		return shared_path
	jukebox_dir_cache = "config/jukebox_music"
	return jukebox_dir_cache

/proc/get_jukebox_sounds_dir()
	return "[get_jukebox_music_dir()]/sounds"

/proc/get_jukebox_library_file()
	return "[get_jukebox_music_dir()]/music_library.json"

/proc/initialize_jukebox_library()
	if(GLOB.jukebox_library_initialized)
		return
	GLOB.jukebox_library_initialized = TRUE
	load_jukebox_library()

/proc/update_all_jukebox_uis()
	for(var/datum/online_jukebox/J in GLOB.online_jukeboxes)
		J.ui?.update_ui()

/proc/perform_jukebox_health_check()
	GLOB.jukebox_last_check = world.realtime
	return GLOB.jukebox_api_status

/proc/load_jukebox_library()
	var/library_path = get_jukebox_library_file()
	if(!fexists(library_path))
		return
	var/json_data = file2text(library_path)
	if(!json_data)
		return
	var/list/library_data = json_decode(json_data)
	if(!library_data || !library_data["tracks"])
		return
	GLOB.jukebox_library_tracks.Cut()
	var/list/raw_tracks = library_data["tracks"]
	var/list/play_counts = library_data["play_count"]
	var/list/last_played_times = library_data["last_played"]
	for(var/url_hash in raw_tracks)
		var/list/track_data = raw_tracks[url_hash]
		GLOB.jukebox_library_tracks[url_hash] = list(
			"file_path" = track_data["file_path"],
			"track_name" = track_data["track_name"],
			"duration" = track_data["duration"],
			"url" = track_data["url"],
			"url_hash" = track_data["url_hash"],
			"play_count" = play_counts?[url_hash] || 0,
			"last_played" = last_played_times?[url_hash] || 0
		)
	invalidate_library_cache()
	update_all_jukebox_uis()

/proc/invalidate_library_cache()
	GLOB.jukebox_sorted_cache_valid = FALSE
	GLOB.jukebox_sorted_tracks_cache = null

/proc/get_sorted_library_tracks()
	if(GLOB.jukebox_sorted_cache_valid && GLOB.jukebox_sorted_tracks_cache)
		var/list/cached_return = list()
		for(var/list/L in GLOB.jukebox_sorted_tracks_cache)
			cached_return += list(L.Copy())
		return cached_return
	var/list/tracks = list()
	for(var/url_hash in GLOB.jukebox_library_tracks)
		var/list/track_entry = GLOB.jukebox_library_tracks[url_hash]
		tracks += list(track_entry.Copy())
	sortTim(tracks, GLOBAL_PROC_REF(cmp_jukebox_tracks))
	GLOB.jukebox_sorted_tracks_cache = list()
	for(var/list/L in tracks)
		GLOB.jukebox_sorted_tracks_cache += list(L.Copy())
	GLOB.jukebox_sorted_cache_valid = TRUE
	return tracks

/proc/cmp_jukebox_tracks(list/a, list/b)
	if(a["play_count"] != b["play_count"])
		return a["play_count"] - b["play_count"]
	return a["last_played"] - b["last_played"]

/proc/validate_jukebox_url(url)
	if(!url || !istext(url))
		return list("valid" = FALSE, "error" = "Invalid URL")
	var/static/regex/valid_jukebox_url_regex = regex(@"^https?://([a-zA-Z0-9-]+\.)*(soundcloud|bandcamp)\.com(/|$)", "i")
	if(valid_jukebox_url_regex.Find(url))
		return list("valid" = TRUE)
	return list("valid" = FALSE, "error" = "Unsupported platform. Supported: SoundCloud, Bandcamp")

/proc/get_library_tracks_ui_data()
	var/list/ui_tracks = list()
	var/list/sorted = get_sorted_library_tracks()
	for(var/list/track in sorted)
		ui_tracks += list(list(
			"name" = track["track_name"],
			"duration" = DisplayTimeText(track["duration"] * 10),
			"url_hash" = track["url_hash"],
			"play_count" = track["play_count"],
			"last_played" = track["last_played"] ? time_to_text(track["last_played"]) : "Never"
		))
	return ui_tracks

/proc/get_jukebox_library_stats()
	var/list/sorted = get_sorted_library_tracks()
	var/list/most_played = list()
	var/total_len = length(sorted)
	if(total_len)
		var/count = 0
		for(var/i = total_len; i >= 1; i--)
			var/list/track = sorted[i]
			most_played += list(list("name" = track["track_name"], "plays" = track["play_count"]))
			count++
			if(count >= 3)
				break
	return list("total_tracks" = length(GLOB.jukebox_library_tracks), "max_tracks" = 50, "most_played" = most_played)

/proc/record_jukebox_play(url_hash)
	if(!url_hash)
		return
	var/list/track = GLOB.jukebox_library_tracks[url_hash]
	if(!track)
		return
	track["play_count"]++
	track["last_played"] = world.realtime
	invalidate_library_cache()
	var/datum/http_request/request = new()
	request.prepare(RUSTG_HTTP_METHOD_POST, "[GLOB.jukebox_api_url]/record_play/[url_hash]", "", "")
	request.begin_async()
	check_and_prune_library()

/proc/check_and_prune_library()
	if(length(GLOB.jukebox_library_tracks) < 50)
		return TRUE
	var/list/sorted = get_sorted_library_tracks()
	if(!length(sorted))
		return FALSE
	var/list/to_remove = sorted[1]
	var/remove_hash = to_remove["url_hash"]
	GLOB.jukebox_library_tracks -= remove_hash
	invalidate_library_cache()
	var/sound_path = "[get_jukebox_sounds_dir()]/[remove_hash].ogg"
	if(fexists(sound_path))
		fdel(sound_path)
	var/datum/http_request/request = new()
	request.prepare(RUSTG_HTTP_METHOD_DELETE, "[GLOB.jukebox_api_url]/remove_track/[remove_hash]", "", "")
	request.begin_async()
	return TRUE

/proc/jukebox_api_healthy()
	return GLOB.jukebox_api_status

/proc/populate_jukebox_channels()
	GLOB.jukebox_available_channels = list()
	for(var/i in JUKEBOX_CHANNEL_MIN to JUKEBOX_CHANNEL_MAX)
		GLOB.jukebox_available_channels += i

/proc/allocate_jukebox_channel()
	if(!GLOB.jukebox_available_channels || !length(GLOB.jukebox_available_channels))
		populate_jukebox_channels()
	var/allocated_channel = GLOB.jukebox_available_channels[length(GLOB.jukebox_available_channels)]
	GLOB.jukebox_available_channels.Cut(length(GLOB.jukebox_available_channels))
	return allocated_channel

/proc/free_jukebox_channel(channel)
	if(!channel || channel < JUKEBOX_CHANNEL_MIN || channel > JUKEBOX_CHANNEL_MAX)
		return
	if(!GLOB.jukebox_available_channels)
		GLOB.jukebox_available_channels = list()
	if(!(channel in GLOB.jukebox_available_channels))
		GLOB.jukebox_available_channels += channel

/datum/jukebox_api_handler
	var/list/active_requests = list()
	var/current_request_id = 0
	var/list/last_download_time_by_ckey = list()

/datum/jukebox_api_handler/proc/check_health_async()
	var/request_id = ++current_request_id
	var/datum/http_request/request = new()
	if(!request)
		GLOB.jukebox_api_status = FALSE
		return
	active_requests["[request_id]"] = list("type" = "health", "request" = request)
	request.prepare(RUSTG_HTTP_METHOD_GET, "[GLOB.jukebox_api_url]/health", "", "")
	request.begin_async()
	addtimer(CALLBACK(src, PROC_REF(poll_health), request_id), 10)

/datum/jukebox_api_handler/proc/poll_health(request_id)
	var/list/req_data = active_requests["[request_id]"]
	if(!req_data)
		return
	var/datum/http_request/request = req_data["request"]
	if(!request.is_complete())
		addtimer(CALLBACK(src, PROC_REF(poll_health), request_id), 10)
		return
	var/datum/http_response/response = request.into_response()
	GLOB.jukebox_api_status = (response && response.status_code == 200)
	GLOB.jukebox_last_check = world.realtime
	update_all_jukebox_uis()
	active_requests -= "[request_id]"

/datum/jukebox_api_handler/proc/download_track_async(url, mob/user, datum/online_jukebox/jukebox)
	if(!url || !jukebox || QDELETED(jukebox))
		return
	if(!user?.ckey)
		return
	var/last_time = last_download_time_by_ckey[user.ckey]
	if(last_time && world.time < last_time + JUKEBOX_DOWNLOAD_COOLDOWN)
		jukebox.online_error_message = "Please wait before downloading another track."
		jukebox.ui?.update_ui()
		return
	if(jukebox.downloading)
		jukebox.online_error_message = "Already downloading a track. Please wait."
		jukebox.ui?.update_ui()
		return
	last_download_time_by_ckey[user.ckey] = world.time
	jukebox.downloading = TRUE
	jukebox.online_error_message = "Downloading track... Please wait."
	jukebox.ui?.update_ui()
	var/request_id = ++current_request_id
	var/datum/http_request/request = new()
	if(!request)
		jukebox.online_error_message = "HTTP system not available"
		jukebox.downloading = FALSE
		jukebox.ui?.update_ui()
		return
	active_requests["[request_id]"] = list("request" = request, "jukebox" = WEAKREF(jukebox), "user" = WEAKREF(user), "url" = url, "start" = world.time)
	request.prepare(RUSTG_HTTP_METHOD_GET, "[GLOB.jukebox_api_url]/download?url=[url_encode(url)]", "", "")
	request.begin_async()
	addtimer(CALLBACK(src, PROC_REF(poll_download), request_id), 10)

/datum/jukebox_api_handler/proc/poll_download(request_id)
	var/list/req_data = active_requests["[request_id]"]
	if(!req_data)
		return
	var/datum/http_request/request = req_data["request"]
	var/datum/weakref/juke_ref = req_data["jukebox"]
	var/datum/online_jukebox/jukebox = juke_ref?.resolve()
	if(world.time > req_data["start"] + JUKEBOX_HTTP_TIMEOUT)
		if(jukebox && !QDELETED(jukebox))
			jukebox.online_error_message = "Download timeout"
			jukebox.downloading = FALSE
			jukebox.ui?.update_ui()
		active_requests -= "[request_id]"
		return
	if(!request.is_complete())
		addtimer(CALLBACK(src, PROC_REF(poll_download), request_id), 10)
		return
	var/datum/http_response/response = request.into_response()
	handle_download_completion(req_data, response)
	active_requests -= "[request_id]"

/datum/jukebox_api_handler/proc/handle_download_completion(list/req_data, datum/http_response/response)
	var/datum/weakref/juke_ref = req_data["jukebox"]
	var/datum/online_jukebox/jukebox = juke_ref?.resolve()
	var/datum/weakref/user_ref = req_data["user"]
	var/mob/user = user_ref?.resolve()
	if(!jukebox || QDELETED(jukebox))
		return
	jukebox.downloading = FALSE
	if(response.errored || response.status_code != 200)
		jukebox.online_error_message = "API Error ([response.status_code])"
	else
		var/list/result = json_decode(response.body)
		if(result?["success"])
			check_and_prune_library()
			load_jukebox_library()
			jukebox.play_library_track_on_success(result["url_hash"], user)
			update_all_jukebox_uis()
		else
			jukebox.online_error_message = result?["error"] || "Unknown API error"
	jukebox.ui?.update_ui()

SUBSYSTEM_DEF(jukebox)
	name = "Online Jukebox"
	init_stage = INITSTAGE_MAIN
	priority = FIRE_PRIORITY_ASSETS
	ss_flags = SS_KEEP_TIMING
	wait = 10
	var/next_health_check = 0

/datum/controller/subsystem/jukebox/Initialize()
	populate_jukebox_channels()
	initialize_jukebox_library()
	return SS_INIT_SUCCESS

/datum/controller/subsystem/jukebox/fire()
	if(world.time >= next_health_check)
		if(GLOB.jukebox_api_handler)
			GLOB.jukebox_api_handler.check_health_async()
		next_health_check = world.time + 600
	for(var/datum/online_jukebox/juke in GLOB.online_jukeboxes)
		if(QDELETED(juke))
			GLOB.online_jukeboxes -= juke
			continue
		juke.process_tick()
