# NPC / Object Vore — Testing Checklist

This covers the feature set added for "Enable Mechanical Vore for NPCs":
- NPCs (simple animals / basic mobs) can be vored as prey and act as preds.
- Objects (`/obj/item`) can be swallowed and held (object vore).
- Three config flags gate the behaviour (all enabled by default in `config/bubbers/vore_config.txt`):
  - `VORE_NPC_VORE`
  - `VORE_NPC_DIGEST`
  - `VORE_OBJECT_VORE`

## 0. Compile

The code must compile before any of this is meaningful.

```bat
BUILD.cmd
```

`BUILD.cmd` uses the bun/OpenDream toolchain. Plain `dm.exe` is **not** a supported build
path for this codebase (it emits `#warn "Building with Dream Maker is no longer supported"`).

## 1. Unit tests

Run the unit test suite (or focus the vore tests) and confirm:

- `vore_npc_component` — `ensure_npc_vore_component()` grants a component when `VORE_NPC_VORE` is on, and not when it is off.
- `vore_npc_blacklist` — the blacklist typecache contains the expected types.
- `vore_npc_negative_affect` — a mindless NPC is digestible only when both `VORE_NPC_VORE` and `VORE_NPC_DIGEST` are on.

## 2. Manual in-game scenarios

Set up: enable the vore preference on a test character, then spawn a simple animal
(e.g. `/mob/living/basic/mouse`, `/mob/living/basic/pig`).

| # | Scenario | Steps | Expected |
|---|----------|-------|----------|
| 1 | NPC as prey (safe) | Aggressively grab NPC, activate Vore Mode, click yourself | NPC enters belly, can be ejected, takes no damage |
| 2 | NPC as prey (digest) | Set belly mode to Digest (brute/burn > 0), repeat #1 | NPC takes damage, eventually melts, pred gains nutrition; `qdel` path (not cryopod) |
| 3 | NPC as pred | Aggressively grab a player, click the NPC | Player ends up inside the NPC's belly |
| 4 | Object vore | In Vore Mode, click an item on the ground | Item enters belly, appears in panel, eject via panel → Eject |
| 5 | Object blacklist | Try to vore a nuke disk | Rejected ("You can't vore ...") |
| 6 | Logged-off player protection | Have a player log out leaving a body, try to vore it | Rejected ("isn't logged on") |
| 7 | Possessed NPC digest protection | Ghost-possess a critter, vore it, set Digest | Held but not digested (has a `mind`) |
| 8 | NPC blacklist | Try to vore a boss / construct / tree / shade | Rejected, no component granted |
| 9 | NPC belly theming | Make a pig an NPC pred | Its belly is named "pig stomach" |

## 3. Config flag gating

Comment out each flag in `config/bubbers/vore_config.txt` (restart between changes) and re-test:

- `VORE_NPC_VORE` off → #1/#3 fail.
- `VORE_NPC_DIGEST` off → #2 no longer digests.
- `VORE_OBJECT_VORE` off → #4 fails ("You can't vore objects.").

## 4. Logging

After voring an NPC or object, check the attack/victim logs (admin "Show Player Logs" or
`data/logs/`). Expect `"vored <target>"` (LOG_ATTACK) and `"was vored by <player>"` (LOG_VICTIM).
