# Knox Visitor: player's guide

The Army convoy, the distress beacon and the pilot in detail. The short version is in the [README](../README.md).
*[Version française](guide.fr.md)*

## The Army convoy

At the listening post (size L), parked by the track: the **M1070 Army Tractor**, the Army's 8x8 tank transporter of
1993, hitched to the **M1000 Lowboy Trailer**, which carries the other half of the saucer (it can't be unloaded) and a
load of military crates made like the game's. Each convoy gets one of three paint schemes, the same on both
vehicles: NATO camouflage, Army green or desert sand.

- **On arrival**: no key (hotwire it), 10 to 25 % fuel, parts at 55 to 80 %. On a new site, a gas can with 0 to 5 L
  waits by the fuel drums.
- **Ramps and cargo**: at the back of the trailer, press **V**: **Lower Ramps** or **Raise Ramps**. You search the
  cargo ("Trailer", 200) at the foot of the ramps, with a ramp down: the loot window opens it as soon as they touch the
  ground. Inside: a generator (almost out of fuel), two boxes of .308 and a tool
  case. To load a generator, pick it up and put it in from your hands. Raise the ramps before driving.
- **Winch**: the tractor, unhitched, pulls vehicles off the road, wrecks included. Right next to the vehicle, press
  **V**: **Hook the winch cable** (tractor within 20 squares); then, the tractor's engine running, **V** next to the
  tractor: **Winch: pull the vehicle** (5 squares per pull, until 6 squares from the winch). It draws zombies.
- **Driving**: a heavy truck, about 50 km/h at most, about 20 squares long and 3.3 wide, with a wide turning circle:
  mind the trees and narrow streets.

<details><summary>More on the convoy: driving, hitching, the tractor's equipment, the winch</summary>

- **Wheels**: the tractor has off-road tires with raised lugs, and its rims sit deep inside the tires; the trailer's
  smaller tires have deep-set rims too. Every axle turns, the middle ones too, forward and in reverse, and every
  player sees them turn. The tractor's third axle and the trailer's last one are a part of their own, the **Army
  Axle (convoy)**, which can't be taken off.
- **Equipment**, modeled on photos of the real truck: a louvered grille in relief, a roof hatch and work lights,
  small convex mirrors under the big ones, grab handles, vents, two whip antennas, coiled air hoses behind the cab,
  a toolbox; on the trailer, stake pockets and tie-down rings along the deck, mud flaps, a chain box and air hoses on
  the gooseneck. It is all for show: none of it can be taken.
- **Tight turns, reversing**: like any trailer in the game, the M1000 comes off after a shock in the hitch. A message
  warns you above the tractor: "The trailer is about to come off: straighten up!" from 50°, or "Back up slowly: the
  trailer is jackknifing!". Past 75° going forward (60° in reverse), the brakes come on by themselves; hitched,
  reversing is held to about 10 km/h. If the trailer comes off anyway, hitch it again from the radial menu.
- **Unhitch and hitch**: from the radial menu of either vehicle, like any trailer in the game: your character walks
  up to the fifth wheel. To hitch, back the fifth wheel under the gooseneck. Unhitched, the trailer stays level on its
  wheels. Park the convoy on flat, clear ground: a trailer resting crooked on cluttered ground can come off as soon as
  the driver starts. The site leaves the convoy a way out: trees and the game's burnt-out wrecks are cleared from its
  path (a car that still runs is left where it is).
- **The ramps**: the left one, then the right one, 1.5 s each (raised in the reverse order); every player nearby sees
  them move. They are two body parts of the mechanics window, "Left Ramp" and "Right Ramp" (the **Army Ramp
  (convoy)**), which can't be taken off. A new convoy arrives with its left ramp down. Driving with a ramp down, the
  driver reads "Ramps down: raise them before driving." and, from 3 km/h, "The ramps are scraping the road!", which
  draws zombies within 10 squares.
- **The generator on the deck**: while a generator is in the cargo, you see it on the trailer's deck, red like the
  game's own, between the crates and the ramps (a part of its own, the **Army Generator (convoy)**, only there to show it); once a player
  takes it, it is gone for everyone.
- **The saucer half on the deck** is also a part of its own, the **Saucer Half (convoy)**, with a sharper texture
  than the trailer's; it can't be taken off.
- **The cab**: the two front doors open on a furnished cab (seats, dashboard, Army radios, helmets, a map). The crew
  bench seats **4**: two more seats behind the front ones, each reached by the front door on its side; you can
  sleep there.
- **The hood** opens in two flaps ("Open Hood" in the radial menu, or the mechanics window) over the engine bay; it
  comes off with a wrench (Mechanics 3), like a car's. In multiplayer, everyone sees the hood and doors open and close.
- **Spare tire** on the tractor's right side, the same tire as the wheels: take it off with a lug wrench
  (Mechanics 1). It can't be inflated in place. The **exhaust stack** behind the cab is the muffler part.
- **Ham radio**: the tractor's radio reaches 10 to 500 MHz; tuned to 243.0 MHz, it picks up the
  [distress beacon](#the-distress-beacon-2430-mhz), for the driver and the passengers.
- **Lightbar and siren**: seated in the tractor, radial menu "Lightbar": the orange beacon on the roof flashes and
  lights the ground around, for every player; the siren is the game's, heard from afar by players and zombies. Like a
  police car's, it drains the battery with the engine off.
- **The mechanics window** shows the M1070 from above, each part in the color of its condition.
- **The winch in detail**: 0.8 square per second; the same player can pull again at once, another one waits for the
  pull to end ("The winch is already turning."). The pull stops, and says why, if someone gets into the pulled
  vehicle, if the tractor moves, if the player walks away from the controls or if the vehicle stops moving. Hitched,
  the winch refuses: "Detach the tractor's trailer first.". It follows the server's towing options: "This server does
  not allow towing this vehicle.". The tractor and the trailer can't be pulled, and a cable doesn't stay hooked from
  one session to the next.
- **Fuel**: the convoy uses more fuel than a pickup and arrives nearly empty. The cargo's generator can run a gas
  pump: place it by the pump, fuel it and connect it (Electrical 3 or the magazine, like any generator), then stop the
  tractor with the pump beside its left side, by the driver's door.
- **On a server**: once hotwired, the tractor starts for anyone. To keep it, take its battery out when you leave (a
  screwdriver, from the mechanics window) and put it back to drive off.
- **An older world**: a convoy placed before 0.6.1 keeps both ramps up until a player lowers them, and gets its spare
  tire, its two back seats and the ham radio (instead of its FM radio) once. A tractor from before 0.6.0, swapped for
  the new one, keeps its wear, engine and heater included (0.6.2). A site from before 0.6.5 loses, once, the
  camp's fencing under the lowered ramps (nothing is placed there any more), and a site from before 0.6.6 gets its
  crate piles once; what a player built stays.

<img src="images/rendu_tracteur.png" width="575" alt="The M1070 tractor up close: narrow nose, tall grille, NATO camouflage, amber lights over the windshield, OVERSIZE LOAD plate on the bumper, four axles">

*The M1070 tractor in NATO camouflage: tall grille, amber lights over the windshield, beacon, fifth wheel and deck
behind the cab, four axles (Blender render, not a screenshot).*
</details>

The convoy in detail (in French): [docs/convoi.md](convoi.md#le-convoi-en-jeu).

## The distress beacon (243.0 MHz)

In the woods, 250 to 500 squares from the site, the beacon of a missing Army airman beeps on **243.0 MHz**.

1. **A radio that reaches 243.0 MHz**, turned on: Tactical Walkie Talkie, US Army Walkie Talkie, Premium Tech. Walkie
   Talkie, US ARMY COMM. Manpack Radio, a placed ham radio, or the ham radio of the convoy's tractor (and of police
   cars). Small walkie-talkies, FM radios and TVs can't pick it up.
2. **Tune it**: in its window, "Add preset" at 243.0. The channel is called "Distress beacon".
3. **Hot and cold**: with the radio on you, placed within 3 squares, or in the vehicle you sit in, a beep shows above
   your character, from "...beep..." far away to "BEEP-BEEP-BEEP" up close. **No direction**: walk, and see whether
   it rises or falls.
4. **At the end**: what the airman left behind. Carrying the beacon away stops the signal for everyone.

<details><summary>Spoiler: what the airman left behind</summary>

A canopy (a **Parachute (needs repacking)** with Knox Parachute, a **Sheet** without), a survival kit (first aid kit,
canteen, flashlight, hunting knife, matches, whistle) and the **Distress Beacon** itself.
</details>

The battery dies after 30 in-game days (sandbox option). The six levels and the radios (in French): [docs/ou-trouver.md](ou-trouver.md#la-balise-du-copilote-2430-mhz).

## With Knox Parachute

<details><summary>Spoiler: the details</summary>

Only if Knox Parachute is on too. A single zombie per world, an Army airman (flight suit, flight helmet, dog tag),
spawns not far from the crash site, behind the camp when you come up the track, about 40 to 60 squares from the
center; after that, he wanders like any zombie. His body carries a packed **Parachute**, ready to use (just one, even
if he burns to death). Without Knox Parachute, no pilot; if you add Knox Parachute to the save later, he comes in turn. If
he vanishes (the game sometimes removes zombies far from players), he doesn't come back. Details (in French):
[docs/histoire.md](histoire.md#le-pilote).
</details>
