// VEILBREAK ADDITION - Unit test: map mode win statistics are mode-separated
// Gated and using Fail() directly because the TEST_ASSERT macros are #undef'd after _unit_tests.dm.

#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)

/datum/unit_test/veilbreak_map_mode_wins

/datum/unit_test/veilbreak_map_mode_wins/Run()
	var/previous_stats = veilbreak_map_mode_stats
	veilbreak_suppress_stats_disk_write = TRUE
	veilbreak_map_mode_stats = list("history" = list(), "wins" = list())

	veilbreak_record_map_win("Veilbreak", MAP_MODE_STANDARD)
	veilbreak_record_map_win("Veilbreak", MAP_MODE_STANDARD)
	veilbreak_record_map_win("Veilbreak", MAP_MODE_BROAD)
	veilbreak_record_map_win("DeltaStation", MAP_MODE_BROAD)

	var/list/wins = veilbreak_get_map_mode_wins()
	var/fail_reason
	if(wins[MAP_MODE_STANDARD]["Veilbreak"] != 2)
		fail_reason = "Veilbreak should have two STANDARD wins."
	else if(wins[MAP_MODE_BROAD]["Veilbreak"] != 1)
		fail_reason = "Veilbreak should have one BROAD win."
	else if(wins[MAP_MODE_BROAD]["DeltaStation"] != 1)
		fail_reason = "DeltaStation should have one BROAD win."
	else if(wins[MAP_MODE_STANDARD]["DeltaStation"])
		fail_reason = "DeltaStation should have no STANDARD wins."

	veilbreak_map_mode_stats = previous_stats
	veilbreak_suppress_stats_disk_write = FALSE
	veilbreak_cached_json_export = null
	veilbreak_cached_csv_export = null

	if(fail_reason)
		return Fail(fail_reason, __FILE__, __LINE__)

#endif
