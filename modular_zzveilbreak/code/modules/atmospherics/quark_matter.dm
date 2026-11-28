// Placeholder for quark matter gas
/datum/gas/quark_matter
	id = "quark_matter"
	name = "Quark-Gluon Plasma"
	specific_heat = 10
	fusion_power = 1
	rarity = 1
	desc = "A state of matter where quarks and gluons are deconfined. It is extremely unstable under normal conditions."
	primary_color = "#ff00ff"
	gas_overlay = "freon_old" // Placeholder, maybe a new overlay is needed
	moles_visible = MOLES_GAS_VISIBLE

#ifndef SET_REACTION_RESULTS
#define SET_REACTION_RESULTS(amount) air.reaction_results[type] = amount
#endif
#define QUARK_DECAY_MOLE_THRESHOLD 5
#define QUARK_DECAY_COOLDOWN_DS (1 SECONDS)
#define QUARK_DECAY_SCIENCE_PER_MOLE 0.1 // science points granted per mole of quark matter decayed

/datum/gas_reaction/quark_matter_decay
	name = "Quark Matter Decay"
	id = "quark_matter_decay"
	desc = "Rapid decay of unstable quark-gluon plasma, generating research data as it hadronizes."
	priority_group = PRIORITY_PRE_FORMATION
	var/static/list/last_decay_times = list()
	/// Fractional research points accumulated across decay ticks so small amounts aren't lost to 0.1 rounding.
	var/static/pending_science_points = 0

/datum/gas_reaction/quark_matter_decay/init_factors()
	factor = list(
		/datum/gas/quark_matter = "Half of the remaining quark-gluon plasma decays every second (all of it below [QUARK_DECAY_MOLE_THRESHOLD] moles), generating [QUARK_DECAY_SCIENCE_PER_MOLE] research points per mole.",
	)

/datum/gas_reaction/quark_matter_decay/init_reqs()
	requirements = list(
		/datum/gas/quark_matter = MINIMUM_MOLE_COUNT
	)

/datum/gas_reaction/quark_matter_decay/react(datum/gas_mixture/air, datum/holder)
	var/moles = air.moles[/datum/gas/quark_matter]
	if(moles < MINIMUM_MOLE_COUNT)
		last_decay_times -= air
		return NO_REACTION

	var/last = last_decay_times[air]
	if(last && (world.time - last) < QUARK_DECAY_COOLDOWN_DS)
		// Keep the turf/pipenet/canister/tank active between decay ticks (SSair fires every 0.5s);
		// returning NO_REACTION here would put the holder to sleep permanently after a single tick.
		return REACTING | VOLATILE_REACTION

	// Cleanup old entries to avoid unbounded growth (drop entries older than 30 seconds)
	if(length(last_decay_times) > 500)
		for(var/datum/gas_mixture/key as anything in last_decay_times)
			if(QDELETED(key) || (world.time - last_decay_times[key]) > 30 SECONDS)
				last_decay_times -= key

	var/removed
	if(moles < QUARK_DECAY_MOLE_THRESHOLD)
		removed = moles
		air.moles[/datum/gas/quark_matter] = 0
		last_decay_times -= air
	else
		removed = moles * 0.5
		air.moles[/datum/gas/quark_matter] -= removed
		last_decay_times[air] = world.time

	// Grant science points per mole while quark matter is active and decaying
	if(removed > 0)
		pending_science_points += removed * QUARK_DECAY_SCIENCE_PER_MOLE
		if(pending_science_points >= 0.1)
			var/datum/techweb/station_web = locate(/datum/techweb/science) in SSresearch?.techwebs
			if(station_web)
				var/points_to_grant = round(pending_science_points, 0.1)
				if(points_to_grant > pending_science_points)
					points_to_grant = round(pending_science_points - 0.05, 0.1)
				if(points_to_grant >= 0.1)
					pending_science_points = max(0, pending_science_points - points_to_grant)
					station_web.add_point_list(list(TECHWEB_POINT_TYPE_GENERIC = points_to_grant))

	SET_REACTION_RESULTS(removed)
	return REACTING | VOLATILE_REACTION

#undef SET_REACTION_RESULTS

