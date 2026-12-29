# Changes

## Boss Attack Telegraph Locking

Changed boss attack windup tracking so that all boss attack telegraphs stay locked to their initial target/direction when the attack begins, except for **Swamp Puppy's `gurgle`** and **Rimefang's `screech`**, which track the player until **0.50 seconds** before releasing.

### Files Modified

- **`scripts/guardian.gd`**
  - Added `TRACKED_MOVES := ["gurgle","screech"]` and `TRACKED_LOCK_SECONDS := 0.50`.
  - Updated `aim_locked(species: String) -> bool` to return `true` immediately for all moves not in `TRACKED_MOVES`, and to lock `gurgle` and `screech` when `-elapsed <= TRACKED_LOCK_SECONDS * cast_rate(species) + 0.000001`.
  - Moved the `appetite` arena clamp (`actor.home + (aim - actor.home).limit_length(214)`) from the windup tracking block in `advance()` into `start()` so Cinder Maw's Ferocious Appetite still clamps its ambush destination inside the arena even though it no longer tracks during windup.
  - Note: Active post-windup steering for Rimefang's rolling `furball` and Cinder Maw's `breach` movement remain unchanged; only telegraph tracking during windup (`elapsed < 0`) was changed.
- **`scripts/guardian_view.gd`**
  - Updated the telegraph lock-outline condition in `paint_cast()` so non-tracked phase-2 secondary casts retain their orange outline (`Color("ff9961")`), while primary locked casts and tracked secondary casts (`gurgle` / `screech` once locked) show the gold locked outline (`Color("ffe28c")`).
- **`tests/guardians.gd`**
  - Updated `gurgle` and `screech` assertions to verify tracking until 0.50 s before release and lock for the final 0.50 s (previously 0.30 s).
  - Updated `appetite` assertions to verify the ambush telegraph does not follow player movement.
  - Added assertions for all other boss moves (`smack`, `bite`, `claw`, `ravage`, `tail`, `furball`, `breach`, `rift`, `meteor`) verifying `aim_locked(id)` is `true` at cast start and that `aim` and `direction` do not change when the player moves during windup.
- **`docs/ATLAS.md`** and **`docs/BALANCING.md`**
  - Updated the boss telegraph/aim-lock descriptions to match the new behavior.

### Affected Moves by Boss

| Boss | Species ID | Locked at Cast Start | Tracks Until 0.50 s Before Release |
| --- | --- | --- | --- |
| Swamp Puppy | `stag` | `smack`, `bite` | `gurgle` |
| Rimefang | `queen` | `claw`, `ravage`, `tail`, `furball` | `screech` |
| Cinder Maw | `maw` | `breach`, `rift`, `meteor`, `appetite` | — |

### Timing Notes

- `gurgle` (Swamp Puppy): `cast_rate = 1.25`, total windup `1.45 / 1.25 = 1.16 s` — tracks for `0.66 s`, locks for the final `0.50 s`.
- `screech` (Rimefang): `cast_rate = 0.5 * 2.0 * 1.2 = 1.2`, total windup `1.15 / 1.2 ≈ 0.958 s` — tracks for `~0.458 s`, locks for the final `0.50 s`.

## Tool Durability, Pike Thrust & Melee Ally AI

### 1. Doubled Tool & Weapon Durability
- **`data/axe.tres`** & **`data/pick.tres`**: Increased `durability` from `54` to `108` (`2×`).
- **`scripts/pack.gd`**: Added `"pike"` to `WEARING_BLADES` so `sword`, `thorn`, and `pike` all inherit `roundi(CATALOG.axe.durability * 1.25)` = `135` uses (`sword` & `thorn` doubled from `67.5`→`135`, `pike` changed from infinite `0`→`135`).
- **`scripts/save_slots.gd`**: Bumped save `VERSION` from `6` to `7` and added `migrate_v6()` so existing saves double saved `axe`/`pick`/`sword`/`thorn` durability (capped at max) and initialize legacy `0`-durability `pike` items to `135`.
- Note: `ice_sabre` remains `0` (infinite) and `pumpkin_armor` remains `120`.

### 2. Pike Spear Thrust & Longer Range
- **`scripts/pack.gd`**: Increased `pike` reach from `119` to `170` (`arc_degrees` set to `0`) and added it to `WEARING_BLADES` (`135` durability).
- **`scripts/combat.gd`**:
  - Added `PIKE_HALF_WIDTH := 10.0` and `in_melee(target, pad, close_fallback)` so `pike` checks a narrow straight corridor (`along >= 0`, `along <= reach + pad`, `perp <= PIKE_HALF_WIDTH + pad`) instead of a slash cone.
  - Updated `_draw()` so `blade == "pike"` renders a straight forward spear thrust (shaft + white spearhead) instead of a curved slash arc.
- **`scripts/avatar.gd`**: Increased held `pike` length from `42.0` to `58.0` and changed its attack animation to thrust straight forward along `combat.angle` instead of sweeping across an arc.

### 3. Shellback & Melee Ally AI
- **`scripts/companion.gd`**:
  - Removed `or kind == "pumpkin"` from the passive early-return branch so **Shellback** actively pursues and attacks enemies in melee (while keeping its taunt and retaliating `slam()`).
  - Added `"pumpkin": 42` to `reach` and introduced `engage_reach := 42.0 if melee else reach` for all `Armored` (melee) allies (`pumpkin` Shellback, `burr` Spine Hound, `coal` Ash Cub).
  - Updated pursuit logic so melee allies always close to melee contact (`24 px` standoff around the target) and attack instead of circling/hovering around the player when on cooldown. `burr` still initiates its roll stun from up to `180 px` when ready; ranged/support allies keep their existing kiting behavior.

### Tests & Docs Updated
- Updated `tests/inventory.gd`, `tests/mixer.gd` (now verifies all three wearing blades start at `135`, break on final swing, and tests `pike` `170` reach + linear hit vs off-axis miss), `tests/playtest.gd`, `tests/field_update.gd` (added `migrate_v6` check), and `tests/party.gd` (verifies `pumpkin`, `burr`, and `coal` close into melee range instead of kiting, and Shellback attacks in melee).
- Updated `docs/ATLAS.md` and `docs/BALANCING.md`.

## Mobile Plant Ally Boss Arena Check

Prevented mobile plant allies from targeting, focusing, chasing, channeling, or damaging a boss while the player is outside that boss's aggro arena (`distance_to(boss.home) > 335.0 * Atlas.arena_scale(boss.species)`).

- **`scripts/garden.gd`**: Added `boss_engaged(foe: Node2D) -> bool` using the exact boss disengage threshold from `scripts/briar.gd:241` (`335.0 * Atlas.arena_scale(foe.species)`).
- **`scripts/companion.gd`**:
  - Filtered unengaged bosses out of `find_focus()` (clearing focus and stopping active channels like `burr`/`coal`/`flare` if the player steps outside the arena), `_physics_process()` target acquisition, and `follow_point()` threat checks.
  - Guarded Shellback's `slam()` AoE and Thunder Finch's `chain()` bounce targets with `garden.boss_engaged()` so indirect ally damage cannot hit a boss while the player is outside the arena.
- **`tests/party.gd`**: Added checks confirming `melon`, `pumpkin` (including `slam()`), and `bell` (including `chain()` bounce) will not damage or stay locked onto `stag` while the player is outside the arena, and resume attacking once the player steps inside.
- **`docs/ATLAS.md`**: Documented the boss arena restriction for mobile allies.

## Boss Knockback Immunity & Pike Cooldown

- **`scripts/combat.gd`**:
  - Set `enemy.push` to `Vector2.ZERO` when `enemy.boss` is true (previously `150` unit/s shove) so all bosses are immune to knockback.
  - Included `item.id == "pike"` in the `recovery` interval check so `pike` uses its configured `item.interval` instead of the `0.75 s` fallback.
- **`scripts/pack.gd`**:
  - Increased `pike` attack interval from `0.75` to `1.1` seconds in `WEAPONS` and included `"pike"` in `description()`'s interval lookup.
- **`tests/guardians.gd` & `tests/mixer.gd`**: Added assertions verifying bosses receive zero knockback (`push == Vector2.ZERO`) and `pike` sets `recovery` to `1.1` seconds.
- **`docs/ATLAS.md` & `docs/BALANCING.md`**: Updated pike recovery and boss knockback documentation.

## Combat & Ally Balance Tuning

- **Stormbell & Thunder Finch damage (`scripts/atlas.gd`, `tests/hybrids.gd`)**: Buffed `Atlas.BELL_DAMAGE` from `5.0` to `7.0` (applies to both planted Stormbell and Thunder Finch) and updated their tooltip descriptions.
- **Spine Hound cooldown**: Confirmed `burr` roll cooldown is already `10.0` seconds in `scripts/companion.gd`.
- **Enemy knockback (`scripts/combat.gd`)**: Halved non-boss `enemy.push` on hit from `320` to `160` units/s (bosses remain immune).
- **Enemy hit stun (`scripts/combat.gd`, `tests/frontier.gd`)**: Decreased non-boss `enemy.hit_stop` on hit from `0.2` to `0.1` seconds (bosses remain `0.0`).

## First-Attacker Enemy Aggro Priority

- **`scripts/briar.gd`**: Added `PLAYER_CLOSE_AGGRO := 90.0` and `var attacker: Node2D = null`. Enemies now prioritize: active `taunt` → first valid `attacker` (clearing freed/dead entities and switching to `arena.player` if the player moves within `90.0` units) → default `arena.player`.
- **`scripts/combat.gd`**: Added optional `attacker: Node2D = null` to `strike()`. On non-boss hits, `player_hit` switches `enemy.attacker` to `player`; otherwise, the first valid `attacker` claims aggro.
- **`scripts/garden.gd`**: Forwarded optional `attacker: Node2D = null` from `hurt_foe()` to `arena.strike()`.
- **`scripts/companion.gd`**: Passed `self` in `garden.hurt_foe(...)` calls for Thunder Finch (`chain`), Ash Cub (`coal`), and standard ally attacks.
