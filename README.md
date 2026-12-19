# BattleRacer

A complete multiplayer racing system for Arma 3. Place gates in the Eden Editor, start the mission — the race runs itself.

![BattleRacer](media/hero.webp)

## What's in the box

- **Race system** — auto-detected gates, configurable lap count, ready-system, countdown, leaderboard, lap times, finish screen, sounds, live HUD per player
- **Three gate types** — standard archway, circle (for aircraft), buoy pair (for boats)
- **AI hunters** — non-player units attack the current leader, with optional lap-gated escalation groups
- **Vehicle respawn** — a race vehicle that is destroyed, left empty or can no longer move (3 s) explodes and a fresh one spawns in front of the player; this also applies to vehicles a player starts driving during the race (e.g. snowmobiles after a ski stage)
- **Action cameras** — static and chase modes, scoped to specific laps, optional dolly motion
- **Heli Airlift** — sling-load ground vehicles between map locations
- **Explode** and **Let It Fall** modules — trigger-based, lap-gated environmental drama
- **No dependencies** — Arma 3 2.02 or later

## Quick start

1. Enable BattleRacer in the launcher
2. Open the Eden Editor
3. Place a vehicle as a player slot
4. Drop the **BattleRacer Config** module from Systems → Modules → BattleRacer
5. Drop a few **Race Gate** compositions along your route — they auto-number themselves as `gate_01`, `gate_02`, …
6. Press play

That's a working race.

## Modules

### BattleRacer Config

Place once per mission. Reads gate names, sets lap count, applies view distance. The presence of this module is what turns your scene into a race.

| Setting | Default | What it does |
|---|---|---|
| Number of Laps | 3 | How many laps to win |
| Reverse Gate Order | off | Drives gates in reverse (`gate_XX` down to `gate_01`) |
| Mark next gate with light | on | White light beam over the next gate |
| Show track on map before start | on | Off = gate and arrow markers stay hidden until the race starts (surprise race) |
| Hide race UI until Zeus enables it | off | On = HUD and "Ready to Race" stay hidden until `BR_ShowUI` is set to true, then the HUD fades in for all players |
| Sync time of day to server | on | Sets in-game time to the server's system clock at start |
| Lock vehicles before race start | on | No fuel and engine off until countdown ends |
| Invulnerable Vehicles | on | Permanent invulnerability. Off = grace time after spawn |
| Grace Time | 20 | Seconds of protection after a vehicle respawn or a shot-down on foot: no damage, no hunters, no red smoke |
| Refill ammunition | off | Refills each player's magazines and grenades to the race-start amount, 10s after firing or throwing |
| Mark hunted racer with red smoke | off | The racer the hunters attack trails red smoke while moving (not during grace time) |
| Powder snow dust behind racers | off | All other racers trail white dust while moving, denser at higher speed |
| View Distance | 4000 | Server and client view distance in meters |
| Object View Distance | 3000 | Object view distance in meters |

To enable the hidden UI, run `BR_ShowUI = true` in the debug console as Zeus. Any exec button works (local, server or global); players who join later get the UI too. Typical use: the start is up a mountain, and the players first drive and take a cable car there without HUD and without a stray "Ready to Race".

### BattleRacer Hunter Group

Optional. Without it, every non-player unit on the map becomes a hunter and attacks whoever is currently leading the race. With it, you can group units and set per-group activation laps.

Hunters attack the leader's vehicle. A leader on foot (e.g. a ski race) is attacked directly: players are otherwise invulnerable, but the hunted leader on foot can be hit. Hits are counted instead of taken as damage: after 20 hits the player is shot down, not killed — they are healed, lose all speed, blink, and are protected and left alone for the grace time (default 20 seconds), just like a respawned vehicle. Ski carriers of the *RIP - Skis* mod count as on foot (with the weapon raised, the AI aims at the mod's invisible carrier above the skier; an invisible hit proxy there counts the hits); ACE Medical is bypassed for players.

Before the race start all AI is frozen (no simulation), except starting shot tanks and airlift helis. Hunters sleep (dynamic simulation) until a player comes within 500 m; AI units never wake them. Ground hunters stay in place anyway and fall asleep again when all players are gone. Aircraft stay awake once woken and chase the leader. So a heli placed away from the track joins the race only when a player first comes near it. Place it landed: asleep it does not move, also not in the air.

Sync units to the module. Settings:

- **Activate from Lap** — hunters in this group only attack from this lap onward (default: 2)
- **Hide until active** — hunters are invisible until their activation lap. Hint: This works with objects as well! For example: hide a ramp until lap 3.

Typical use: lap 1 is exploration, lap 2 sends soldiers, lap 3 unleashes tanks.

### BattleRacer Action Camera

Cinematic camera shots that activate during specific laps. Sync a trigger to the module to define the activation zone.

- **Camera Mode** — Static (fixed position, tracks vehicle) or Chase (follows from behind with banking)
- **From Lap / To Lap** — restrict to a lap range. 0 = no restriction.
- **Dolly Speed** — Static mode only. Sync any object as an end-point and the camera dollies toward it at this speed. Note: Disable simulation of the dolly object, otherwise it will fall to the ground and the camera dollies to the ground!

### BattleRacer Heli Airlift

Sling-loads ground vehicles between map locations. Sync three things to the module: a helicopter, a helipad (pickup zone), and a target object (drop zone). The helicopter waits above the helipad, picks up any car that drives onto it, flies to the drop zone, and returns.

- **Hover Height Pickup** — altitude above the helipad while waiting (default: 300m)
- **Hover Height Dropoff** — altitude on arrival before cargo release (default: 100m)

![Heli Airlift sync in Eden](media/heli-airlift.jpg)

### BattleRacer Explode

Sync a trigger (activation zone) and a set of objects to destroy. When a player on the configured lap enters the trigger, the objects explode.

- **From Lap** — minimum lap for activation (default: 1)
- **Delay** — seconds between each explosion. 0 = all at once. Negative = reverse order.

![Explode module trigger sync in Eden](media/explode-module.jpg)

![Explode delay modes: sync, left-to-right, right-to-left](media/explode-modes.webp)

### BattleRacer Let It Fall

Same trigger-and-objects pattern as Explode, but objects topple over with an animated tilt.

- **From Lap** — minimum lap for activation (default: 1)
- **Duration** — animation duration in seconds, ease-in (default: 6)
- **Fall Direction** — degrees relative to object heading. 0 = forward, 90 = right, 180 = back, 270 = left.

## Compositions

Drop these from the **Compositions** browser under the **BattleRacer** category:

- **Race Car** — pre-configured race vehicle
- **Race Gate** — standard archway. First one auto-named `gate_01`, subsequent copies auto-number.
- **Race Gate (Circle)** — hoop for aircraft
- **Race Gate (Buoys)** — paired buoys for boats. Use `gate_01` and `gate_partner_01`.
- **Startschuss** — starting signal

## Naming convention

Gates are detected automatically by name:

- `gate_01`, `gate_02`, `gate_03`, … for regular gates. You can also replace the last gate with "Finish Gate", as long as you keep the name.
- `gate_partner_01`, `gate_partner_02`, … for paired gates (buoys, etc.)

The compositions handle this for you — Arma auto-numbers copies.

## Included missions

- **Bandit Town** (Altis) — race through a village full of armed bandits
- **Big Jump** (Tanoa) — features the Heli Airlift module
- **Training** (VR) — a place for new players to get a feel for how a race plays

The mission sources live in [addons/main/mpmissions/](addons/main/mpmissions/) — open them in the Eden Editor to see how everything is wired up.

## License

See LICENSE.

## Support

If you enjoy BattleRacer and want to say thanks: [Buy me a coffee](https://buymeacoffee.com/claudehohl)
