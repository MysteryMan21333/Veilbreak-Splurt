/// Unit tests for the modular vore system's NPC support (see modular_zubbers/code/datums/components/vore/).
/// Each test sets its relevant config flags explicitly so it behaves deterministically regardless of the
/// loaded config file (the flags are enabled by default in config/bubbers/vore_config.txt).

/datum/unit_test/vore_npc_component

/datum/unit_test/vore_npc_component/Run()
	CONFIG_SET(flag/vore_npc_vore, TRUE)

	var/mob/living/basic/pig/pig = allocate(/mob/living/basic/pig)
	TEST_ASSERT_NULL(pig.GetComponent(/datum/component/vore), "A basic mob should not start with a vore component.")

	ensure_npc_vore_component(pig)
	TEST_ASSERT_NOTNULL(pig.GetComponent(/datum/component/vore), "ensure_npc_vore_component() should grant a basic mob a vore component when VORE_NPC_VORE is enabled.")

	CONFIG_SET(flag/vore_npc_vore, FALSE)
	var/mob/living/basic/pig/other_pig = allocate(/mob/living/basic/pig)
	ensure_npc_vore_component(other_pig)
	TEST_ASSERT_NULL(other_pig.GetComponent(/datum/component/vore), "ensure_npc_vore_component() should not grant a vore component when VORE_NPC_VORE is disabled.")

/datum/unit_test/vore_npc_blacklist

/datum/unit_test/vore_npc_blacklist/Run()
	TEST_ASSERT(is_type_in_typecache(/mob/living/basic/shade, GLOB.vore_npc_blacklist), "The shade type should be in the NPC vore blacklist.")
	TEST_ASSERT(!is_type_in_typecache(/mob/living/basic/pig, GLOB.vore_npc_blacklist), "The pig type should not be in the NPC vore blacklist.")

/datum/unit_test/vore_npc_negative_affect

/datum/unit_test/vore_npc_negative_affect/Run()
	CONFIG_SET(flag/vore_npc_vore, TRUE)
	CONFIG_SET(flag/vore_npc_digest, TRUE)

	// A freshly-allocated basic mob has no mind and no client.
	var/mob/living/basic/pig/pig = allocate(/mob/living/basic/pig)
	TEST_ASSERT(pig.vore_can_negatively_affect(), "A mindless NPC should be negatively affectable when VORE_NPC_VORE and VORE_NPC_DIGEST are both enabled.")

	CONFIG_SET(flag/vore_npc_digest, FALSE)
	TEST_ASSERT(!pig.vore_can_negatively_affect(), "A mindless NPC should not be negatively affectable when VORE_NPC_DIGEST is disabled.")

	CONFIG_SET(flag/vore_npc_digest, TRUE)
	CONFIG_SET(flag/vore_npc_vore, FALSE)
	TEST_ASSERT(!pig.vore_can_negatively_affect(), "A mindless NPC should not be negatively affectable when VORE_NPC_VORE is disabled.")
