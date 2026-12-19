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
