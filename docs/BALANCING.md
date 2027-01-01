[Exploration and five-night balance](STAGE_10_11.md) • [Dedicated multiplayer](COOP.md)

# Night encounters

Nights 1–2 use the ordinary roster. Specialist costs come out of the wave strength, including a cost of three for a regional Axolotl pack. Specialists do not roll random night modifiers. Eligible surface players take turns as the focus of a wave. The next warning can be delayed while attackers are mid-attack. Dawn discards the pending queue.

| First night | Enemy | HP | Cost | Threat and counter |
|---|---|---:|---:|---|
| 3 | Rootbreaker | 100 | 3 | Marks a nearby planted ally for 2 s. Draw it off with a hit for 3 s. Front takes 50%, rear 175%. A rear hit cancels the 1.2 s bite for 14 damage. Plant hits deal damage without knockback or hit pause. Player knockback and dedicated stuns still apply. |
| 5 | Lantern Moth | 40 | 2 | Predicts movement, glows for 1 s and leaves pollen for 3 s. Movement slows by 25% inside a radius of 65. |
| 7 | Hollow Piper | 60 | 3 | Calls an existing escort onto a 4 s flank. Hit the caller or break line of sight during the 1.5 s call. |
| 9 | Night Gardener | 220 | 5 | Rake deals 18 damage. Cut or shoot buds in the first 1.4 s to prevent a 4 s hedge. Stays in the world at dawn. |

Night 6 pairs the hunter and moth in the last wave. The Gardener arrives in the last wave every third night starting on night 9. A surviving hunt retains its HP and replaces the next Gardener with a Piper and Rootbreaker. A reachable discovered camp or grove is preferred, with a fallback near the previous fight.

Each target has two close positions for Briars, leeches and boars. Different attackers start at least 0.35 s apart while the previous attacker lives. Only one heavy windup at a time can target the same victim. Each wall section permits one simultaneous breach windup.

From day 3, visiting a scouting marker within 100 units previews the enemy portraits for 5.5 seconds and removes one escort from the first wave. Each Night Seed trophy can be spent at a workbench on either item.

- Dusk Bell requires one Night Seed, one cord and two wood. Carry it to see the forecast during the last 60 seconds of daylight.
- Hollow Lure requires one Night Seed, two plant fiber and two berries. Use it outdoors at night to draw ordinary wave attackers within 380 units for 10 seconds. Recently provoked raiders, those focused on another target and raiders within 70 units of the player stay engaged.

# Enemy size and encounter mix

| Species | Size vs prior sprite | HP | Base damage |
|---|---:|---:|---:|
| Mottle | 140% | 120 | 20 |
| Skipper | 120% | 52 | 10 |
| Frost Maw | 115% | 96 | 25 |
| Boar | 110% | 64 | 16 |
| Briar | 100% | 48 | 16 |
| Quillback | 95% | 36 | 10 |
| Burning Axolotl | 90% | 24 | 9 |
| Leech | 85% | 28 | 5 per tick |

Size scales the body and collider. Oversized creatures retain the doorway squeeze. Giants use 1.55 times the species size, double HP and double damage. Cursed size is 1.5 times base on ordinary units. Giant size takes precedence. Existing saves with stored maximum HP preserve the fraction of remaining health.

Before regional replacements, wild rolls give 43% Briar, 28% Quillback, 16% Skipper and 13% Mottle. Common night wave weights start at 7, 1, 1, 0 in that order and reach 5, 2, 2.4, 1.6. Mottle and Skipper dens send one defender and two additional reinforcements on provocation. Other dens retain their original counts. Treasure groups still have five, six and seven guards. Daily giant selection remains uniform.

Mottle cracks the soil before launching violet spikes. The wave moves 96 units at 300 units per second. Each unit can be hit once, with a 17-unit half-width. The fading crystals behind the front are harmless. A closed wall takes the impact. Skipper crouches, flashes, then dashes up to 158 units at 535 units per second. Its afterimages last 0.19 seconds and do no damage. Existing normal attack damage and cooldowns are unchanged.

# Current field tuning

Each 600-second cycle starts with daylight. Day 1 has seven minutes of daylight and three minutes of night. Each new day shifts 12 seconds from daylight to night through day 11, when both last five minutes. Nights 1–5 have two waves. From night 6 there are three. The final early wave can flank the player.

Ordinary hits cause 0.2 seconds of stun and a 320-unit/s initial shove. Bosses ignore both knockback and stun. Taking a hit never pauses their projectiles. Chickens have 16 HP. Mottle and Skipper lock their direction for the final 0.20 seconds of the normal 0.78-second windup. Frenzied halves both times. With all moves available, Swamp Puppy weights bite, smack and gurgle at 48, 28 and 24. Its 10% double uses a 0.3-second second windup.

The Rose Sprite heals the party for 5 HP every two seconds within 148 units. The Lantern Imp provides light only. Wild Rosebalm, Loomfern, Glass Reed, Stormbell, Honeyhazel and Sunspire regrow after three dawns. Other wild plants return after one. Regrowth chooses a new location in the same region beyond two chunks of every player and their structures.

Axe and pickaxe now start with 108 uses (doubled from 54). Sword, Thorn Blade and Pike each start with 135 uses (25% more than the axe). Pike thrusts in a straight narrow line (170 reach, 10-unit half-width plus target radius) instead of a slash arc. Each attack costs one use regardless of how many targets it hits. Ice sabre durability is unchanged. Save version 7 migrates older saves by doubling saved tool durability (capped at max) and initializing zero-durability Pikes to 135. Direct player hits within the enemy's pursuit range restart its four-second chase, including during a return home. Den limits still apply. The Lantern Imp lights a 144-unit radius without attacking or providing healing.

The normal sword has a 1.25 s interval. Thorn blade and ice sabre retain 0.75 s. All three deal 60% damage to each creature when a swing connects with multiple creatures. Walking speed drops to 70% during the active swing or shot (up to 0.24 s). Dash and recoil are independent. Map generation checks for a wild Rosebalm in the starting basin, placing one if missing. Older saves run that check once on migration.

Bosses recover 5% of maximum HP per second when no living player remains in the arena. See [the field guide](ATLAS.md) for attack-specific damage and timing.

Hunger drains by 2 per 30 seconds at rest or 4 while moving. No automatic player regeneration. Five consecutive seconds of darkness deal 50 damage, repeating every five seconds until sheltered. The warning resets in light. Healing companions still work.

The wildlife caps are 22 chickens and 12 boars. Chickens share roaming centers in flocks of two or three. Missing chickens return at dawn and dusk, boars at dawn. New animals appear away from the player. Dens wake at 285 units. Residents turn around beyond 460 units from home or when the player leaves the 510-unit area. A continuous four-second chase ends pursuit. Wave attackers pause and resume the raid. Attached leeches remain until killed. Bosses retain arena behavior.

Swamp Puppy starts with 2,970 HP, Rimefang with 3,510 and Pyretusk with 5,670. Each extra player adds 75% of solo HP.

# Historical stage tuning

# Balance targets

Stage 1 uses data/motion.tres. Edit this resource in the Inspector. Introduce typed tuning Resources with each owning system. Keep development overrides separate.

| Stage | Target | Purpose |
|---|---|---|
| 1 | 170 px/s walk, 600 px/s dash for 0.15 s, 1.2 s between starts | 90 px unobstructed burst |
| 2 | 600 seconds per full cycle | Night grows from 180 to 300 seconds |
| 2 | Tentative 1% idle or 2% moving per 30 seconds | Food pressure |
| 2 | 3 s darkness grace, starvation 2 HP/s, regen 1 HP/s above 70% hunger | Fair recovery opportunities |
| 3 | 15 slots including 8 hotbar | Carrying and access limits |
| 7 | TBD capped day and boss scaling | Escalation independent of structure count |
| 9 | Tentative 2 / 4 / 6 / 8 allies | Progression and AI budget |
| 10 | Initially 3 upgrade levels and 1 active weapon mutation | Separate power from behavior |

Stage 2 uses data/survival.tres. The cycle_seconds setting controls the full cycle. Fade lasts 20 seconds on each side of a boundary. Health and hunger start at 100. The fire burns continuously for 720 seconds initially, up to 1200 seconds. Each of six temporary logs adds up to 120 seconds within 88 px. Safe radius is 170 px. Test acceleration defaults to 20x. Values are provisional. Keep percentages between 0 and 100.

## Stage 3 defaults

Item resources in data set maximum stacks, strikes, yields, regrowth in game days, nutrition and tool wear capacity. Axes and pickaxes start with 108 uses. Axe and pickaxe repairs use one stick, one cord and one or two flint respectively. Berries restore 10 hunger and Plant Fiber restores 5. The player starts empty. The chest holds 30 stacks. Foraging exports 74 px reach, 0.32 s strike interval and 180 simulated seconds before drop expiry.

## Stage 4 defaults

data/caster.tres gives 30 charges, 16 damage every 0.32 s and 360 px range. data/thorn.tres gives 12 damage every 0.48 s across 110 degrees and 64 px. data/briar.tres sets 48 HP, 76 px/s, 180 px detection, 420 px pursuit limit and 145 px alert radius. A 0.78 s warning precedes 16 damage within 32 px of the marked point. Recovery lasts 1.15 s.

## Stage 5 provisional defaults

Crafting uses resource recipes and definitions from scripts/crafting.gd. Station reach is 88 px and chest supply reach is 145 px. One plant yields three matching matter. A caster costs four Spittermelon matter, one Briar husk and one cord. A refill uses one matter for up to 15 charges. A Thorn Blade costs two pumpkin matter and one husk. Old enemy components convert one for one to raw drops.

Foraging building_clearance defaults to 200 world pixels from the centers of campfire, chest, workbench and deconstructor. Fixed trees are exempt. Non-tree sites use a 76 px minimum separation. layout_seed zero randomizes a run. Ambience exposes a -27 dB bird ceiling with up to 7 dB of random attenuation and 2.5 to 7.5 seconds between calls.

Briar defaults use 65 px home radius, 29 px/s wander speed and 1.8 to 4.5 s pauses. A chase may leave the home radius. Footsteps use 48 px of ordinary movement per step. Moving briars chitter at 2.4 to 5.5 s intervals with distance attenuation. Spore and blade sounds follow accepted attacks.

Regrowth counts complete day/night cycles from harvest. Trees, boulders and flint outcrops wait three cycles. Fiber grass, berry bushes and loose repair supplies wait one. These intervals are 1,800 and 600 simulation seconds. Occupied tree sites and unavailable random positions defer spawning until clear.

## Stage 6
Hit recoil starts at 180 units/s and loses 1600 units/s². The thump sits 10 dB below ordinary actions. Plants heal 1 HP/s in light. Each repair costs one matching matter for up to 40 HP. Salvage returns one matter or one wood for a post. Light radius is 144, turret range 220, and placement reach 200. One glow adds 60 night seconds, with a 120-second cap. Individual refuelling may become a chore for large bases. Test upkeep before increasing post counts.


## Stage 9 party defaults

Two active allies. All recover 1 HP/s in light. A healer adds 2 HP/s within 148 units and a protector reduces incoming combat damage by 25% within the same radius. Each aura applies once. Armor grants 80 HP and 40% personal mitigation. Other roles have 48 HP. Reach is 50 for melee, 135 for support and 235 for ranged. Attack intervals are 1.1 seconds for melee and support and 0.9 seconds for ranged attacks. Review these values with human players.


## Orchard Hart

A living deployed Hart protects the player regardless of distance or order. The first incoming hit grants five seconds of immunity and starts a 20-second shared cooldown. The player is vulnerable for the remaining 15 seconds. Hunger and fire fuel still drain. The Hart and other allies remain vulnerable.


## Movement and HUD

At 170 units per second for the player, the minimum enemy walking and roaming speed is 144.5. The floor applies to regular enemies and bosses. Attack timing, dashes, stuns and idle pauses keep their individual rules.

Companions choose points within 118 units of the player, 68 for armored allies, or 74 around a guard position. Attacks and navigation around obstacles can take them outside these bounds temporarily. Ranged and support companions try to maintain about three quarters of their attack range. Health and hunger are capped at 100 and the gauges round remaining points up.


## Ranged warnings

Hostile instant ranged hits lock their target 0.30 seconds before release. This includes wild plant beams and hexes. Frost Maw locks its heading 0.30 seconds before firing. Swamp Puppy's Gurgle and Rimefang's Screech lock 0.50 seconds before release. Pyretusk's Charge tracks for 0.55 seconds and locks for the last 0.10 seconds. Other boss telegraphs stay locked where they started. Each parallel cast uses its own attack speed. Coalroot locks its opening direction and can steer slowly again during the stream. Quillback commits for the last 0.36 of its 0.88 seconds. Seeds and petals commit when their flight starts, after 26% of the cast duration. Gurgle alternates five and four moving bubbles per pulse. Each fan can damage the same unit once.

## Augment update

Base stamina refills at 40% of the original rate. Wind multiplies refill by 1.25 per card. Endurance increases capacity by three segments without changing refill per segment. Dashes still cost three. Card pools and effect values live in scripts/trials.gd. HP upgrades raise current and maximum HP by the same amount.

## Weapon implants and rewards

Chance modifiers add percentage points to the base probability. Briar adds 3 points and Leech adds 5. Sunspire marks and lights a target for up to two seconds, then heals 18 HP within 148 units without damaging enemies. Potency multiplies the effect strength. Cooldown reductions add before scaling the base duration. The weapon panel lists the supported materials. Honeyhazel, Burr Crown, Glass Reed and Coalroot recharge in 25, 50, 50 and 25 seconds respectively while carried.

Common Edge gives +1 per strike or shot, up to two ranks. Spread shots divide this bonus across projectiles. Legendary Thorns gives +10% of base damage once. Removed Fangs picks convert to available Edge ranks. Excess saved ranks grant replacement choices at their original rarity. Shared pickups filter choices for each recipient.

Tempo adds 5% weapon speed and Frenzy adds 10%, capped at 20% together. Spikes, Briars, Wildfire and Overgrowth add 5%, 10%, 15% and 15% respectively to eligible ally damage, capped at 30% together. Overgrowth also increases passive ally regeneration by 10% and can be taken once. Harvest heals 1 HP per hostile kill per stack.

## Homestead and gourmet balance

Meals take 5 seconds to cook and 1.35 seconds to eat. Healing stays below a Healing Patch (25 HP) and tonic (45 HP).

| Meal | Hunger | HP |
|---|---:|---:|
| Fiberry Mash | 40 | 8 |
| Chicken Afritada | 50 | 12 |
| Berry Glazed Boar | 55 | 14 |
| Crab Patties | 55 | 18 |
| Meaty Stew | 75 | 20 |
| Janzel Special | 100 | 20 |
| Seafood Gumbo | 55 | 22 |
| Friendslee Special | 100 | 22 |

Stone walls have 150 HP, timber walls have 80 HP and doors have 60 HP. A planted Hardened Pumpkin starts with 192 HP. Repairs cost one wood for a timber wall or door, or one stone for a stone wall. Each restores up to 40 HP. Floors are walkable and enemies ignore them. Night pursuit overrides the normal four-second chase limit for roaming and den giants on the surface. The existing daytime spawning schedule and den creation remain unchanged.

## Night modifiers

Each wave attacker rolls independently for up to three distinct modifiers. This includes all four regular species and each individual in the unlocked regional groups. The first wave on night 1 is plain. Random choices have equal weights within the unlocked pool and cannot repeat on one enemy. Enemy numbers and timing still follow encounter rules.

- At least one starts at 15% plus 4 percentage points per previous night and 5 per previous wave this night, capped at 70%.
- At least two starts on night 4 at 3% plus 3 points per later night and 1.5 per previous wave, capped at 28%.
- Three starts on night 9 at 1% plus 1 point per later night and 0.5 per previous wave, capped at 10%.
- One draw determines the count. At the caps 30% are ordinary, 42% have one modifier, 18% have two and 10% have three.

- Night 1 wave 2 adds Swift (30% faster pursuit only), Regenerating (4% max HP per second while not flashing or transformed), Frenzied (double attack speed, including windup, recovery and attached leech ticks), and Electric (8 damage in a 24 px radius after a 0.36 s warning at the player's position on release).

Planted allies last six full cycles. Packing pauses their timer. Stormbell and Thunder Finch deal 7 per target, including both bounces. Burr Crown and Spine Hound each hit for 15. Enemies focus their first attacker until disengagement or target loss. Direct player hits and players within 90 px take priority, with Shellback taunts overriding both.
- Night 2 wave 2 adds Ember (three 6-damage sparks) and Volatile (eight 9-damage shards on death). Each volley can hit each target once.
- Night 3 wave 2 adds Cursed (triple health, double damage, 1.5× sprite and collision size in the open, normal collision near wall panels to fit doors). Each subsequent night starts with the previous final wave's pool.
