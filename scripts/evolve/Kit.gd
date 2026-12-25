class_name Kit
## Everything the Evolve mode can build a ship from: words, colours, levels and
## prices. The numbers behind each ability are in Arsenal.gd.
##
## Twelve abilities sit on a wheel. Any ability can fuse with either of its two
## neighbours once both are at FUSE_AT, and each ability fuses only once, so
## every fusion closes the door on another.

const ABILITY_SLOTS := 4
const CORE_SLOTS := 3
const ABILITY_MAX := 5
const FUSE_AT := 3

## In wheel order. The screen shows what these do (Demo.gd) and does not say it.
## The words are for screen readers: `line` is the first level and `up` what each
## one after it changes. The numbers are Arsenal's.
const ABILITIES := {
	"fan": {"name": "Fan", "icon": "fan", "color": Color("5fd4ff"), "line": "Fire 2 shots at once instead of 1",
		"up": ["Fire 3 shots at once, up from 2", "Fire 4 shots at once, up from 3", "Fire 5 shots at once, up from 4", "Fire 6 shots at once, up from 5"]},
	"lance": {"name": "Lance", "icon": "lance", "color": Color("63f5e6"), "line": "Your shots go through an enemy and hit the one behind it",
		"up": ["Your shots go through 2 enemies", "Your shots go through 3 enemies", "Your shots go through 4 enemies", "Your shots go through 5 enemies"]},
	"seekers": {"name": "Seekers", "icon": "seekers", "color": Color("ff8fd6"), "line": "Darts fly out of your ship and chase enemies, 2 at a time",
		"up": ["3 chasing darts at a time, up from 2", "4 chasing darts at a time, up from 3", "6 chasing darts at a time, up from 4", "8 chasing darts at a time, up from 6"]},
	"drones": {"name": "Drones", "icon": "drone", "color": Color("b58cff"), "line": "A small helper ship flies with you and shoots",
		"up": ["2 helper ships, up from 1", "3 helper ships, up from 2", "4 helper ships, up from 3", "5 helper ships, up from 4"]},
	"halo": {"name": "Halo", "icon": "halo", "color": Color("ff62c8"), "line": "2 blades circle your ship and cut enemies that get close",
		"up": ["3 blades around you, up from 2", "4 blades around you, up from 3", "5 blades around you, up from 4", "6 blades around you, up from 5"]},
	"comet": {"name": "Comet", "icon": "comet", "color": Color("ffb443"), "line": "Fly at full speed to catch fire, then crash into enemies safely",
		"up": ["Your fire lasts longer and hits harder", "You catch fire sooner and hit harder", "Your fire lasts longer and hits harder", "You catch fire sooner and hit harder"]},
	"wake": {"name": "Wake", "icon": "wake", "color": Color("ff8f5c"), "line": "The glowing trail behind your ship burns enemies",
		"up": ["Your trail burns 30% hotter and lasts longer", "Your trail burns 25% hotter and lasts longer", "Your trail burns 20% hotter and lasts longer", "Your trail burns 15% hotter and lasts longer"]},
	"frost": {"name": "Frost", "icon": "frost", "color": Color("a9ecff"), "line": "Enemies near your ship move a third slower and get hurt",
		"up": ["Enemies near you move 44% slower, in a wider circle", "Enemies near you move at half speed, in a wider circle", "Enemies near you move 60% slower, in a wider circle", "Enemies near you move 68% slower, in a wider circle"]},
	"well": {"name": "Well", "icon": "well", "color": Color("8f8bff"), "line": "Every 5 seconds, a whirlpool pulls enemies together and hurts them",
		"up": ["The whirlpool is wider and hits 50% harder", "A whirlpool every 4 seconds, up from every 5", "The whirlpool is wider and hits 40% harder", "2 whirlpools at a time, up from 1"]},
	"nova": {"name": "Nova", "icon": "nova", "color": Color("d49bff"), "line": "Every 3 seconds, a shockwave hits enemies around you and pushes them back",
		"up": ["The shockwave is wider and hits 60% harder", "Shockwaves come a little sooner", "The shockwave is wider and hits 50% harder", "Shockwaves come sooner still"]},
	"twin": {"name": "Echo Twin", "icon": "echo", "color": Color("ff7ab8"), "line": "A copy of your ship mirrors your moves and shoots too",
		"up": ["Your copy's shots hit 25% harder", "If your copy is destroyed, it returns in 4 seconds, not 6", "Your copy's shots hit 25% harder", "If your copy is destroyed, it returns in 2.5 seconds, not 4"]},
	"arc": {"name": "Arc", "icon": "arc", "color": Color("8fb4ff"), "line": "When a shot hits, lightning jumps to another enemy close by",
		"up": ["Lightning jumps to 2 more enemies, up from 1", "Lightning jumps to 3 more enemies, up from 2", "Lightning jumps to 4 more enemies, up from 3", "Lightning jumps to 5 more enemies, up from 4"]},
}

## Named after the two neighbours on the wheel that make them.
const FUSIONS := {
	"prism": {"of": ["fan", "lance"], "name": "Prism", "color": Color("8ff0ff"), "line": "Each shot splits into 3 more when it hits an enemy"},
	"threader": {"of": ["lance", "seekers"], "name": "Threader", "color": Color("b6ffe9"), "line": "Each dart goes through its enemy and chases the next, up to 5"},
	"hive": {"of": ["seekers", "drones"], "name": "Hive", "color": Color("e39bff"), "line": "Your helper ships fire chasing darts without a pause"},
	"sawmoons": {"of": ["drones", "halo"], "name": "Sawmoons", "color": Color("ff7ee6"), "line": "Your helper ships grow blades and swing out wide"},
	"pinwheel": {"of": ["halo", "comet"], "name": "Pinwheel", "color": Color("ff9a7a"), "line": "While you are on fire, your blades circle twice as wide"},
	"sunstreak": {"of": ["comet", "wake"], "name": "Sunstreak", "color": Color("ffc04d"), "line": "Your trail burns 70% hotter, and wider while you are on fire"},
	"black_ice": {"of": ["wake", "frost"], "name": "Black Ice", "color": Color("8fd8ff"), "line": "Your trail freezes enemies. Frozen ones explode when destroyed"},
	"cold_star": {"of": ["frost", "well"], "name": "Cold Star", "color": Color("bcd6ff"), "line": "Whirlpools freeze enemies. Frozen ones explode when destroyed"},
	"collapse": {"of": ["well", "nova"], "name": "Collapse", "color": Color("b48bff"), "line": "Every whirlpool ends in a giant explosion"},
	"duet": {"of": ["nova", "twin"], "name": "Duet", "color": Color("ff9be8"), "line": "For each of your shockwaves, your copy sends out 2"},
	"tether": {"of": ["twin", "arc"], "name": "Tether", "color": Color("ff8ad0"), "line": "Lightning joins you and your copy, and hurts whatever it touches"},
	"stormfront": {"of": ["arc", "fan"], "name": "Stormfront", "color": Color("9fc4ff"), "line": "Lightning joins your shots into a wall that sweeps enemies away"},
}

## Boosts: plain help for the whole ship. The last two give more than the others
## and take something back.
const CORES := {
	"overcharge": {"name": "Overcharge", "icon": "overcharge", "color": Color("ffd15c"), "max": 3, "line": "All your guns fire 18% faster"},
	"amplify": {"name": "Amplifier", "icon": "amplify", "color": Color("ffb443"), "max": 3, "line": "Everything you have does 18% more damage"},
	"reach": {"name": "Reach", "icon": "reach", "color": Color("9be7ff"), "max": 3, "line": "Everything that works around your ship reaches 15% further"},
	"haste": {"name": "Haste", "icon": "haste", "color": Color("c7b3ff"), "max": 3, "line": "Everything with a wait between uses is ready 16% faster"},
	"magnet": {"name": "Magnet", "icon": "magnet", "color": Color("ff9ad5"), "max": 3, "line": "Level up 10% faster, and collect glowing bits from further away"},
	"plating": {"name": "Plating", "icon": "plating", "color": Color("9dffc6"), "max": 2, "line": "Your ship can take one more hit"},
	"glass": {"name": "Glass Heart", "icon": "glass", "color": Color("ff6f7d"), "max": 1, "line": "45% more damage, but your ship can't be repaired for the rest of the run"},
	"beacon": {"name": "Beacon", "icon": "beacon", "color": Color("ff9a4d"), "max": 1, "line": "Level up 35% faster, but 22% more enemies come"},
}

## Lasting upgrades, bought with Sparks in the Hangar. Few and capped: they give
## a head start, and the difficulty climbs faster than they do. `at` is how many
## of OPENS a player has met before one is put on the shelf.
const HANGAR := {
	"guns": {"at": 0, "name": "Hotter guns", "icon": "amplify", "color": Color("ffb443"), "line": "Do 5% more damage", "cost": [30, 70, 130, 210, 320]},
	"hull": {"at": 0, "name": "Thicker hull", "icon": "plating", "color": Color("9dffc6"), "line": "Take one more hit before a run ends", "cost": [90, 350]},
	"magnet": {"at": 0, "name": "Long arms", "icon": "magnet", "color": Color("ff9ad5"), "line": "Collect glowing bits from 20% further away", "cost": [25, 55, 110]},
	"learn": {"at": 3, "name": "Fast learner", "icon": "up", "color": Color("c7b3ff"), "line": "Level up 6% faster", "cost": [45, 95, 160, 250]},
	"start": {"at": 5, "name": "Head start", "icon": "next", "color": Color("ff62c8"), "line": "Start each run with one more upgrade", "cost": [120, 380]},
	"look": {"at": 6, "name": "Second look", "icon": "restart", "color": Color("9be7ff"), "line": "See other cards one more time each run", "cost": [30, 80, 170]},
	"reach": {"at": 7, "name": "Wide fields", "icon": "reach", "color": Color("9be7ff"), "line": "What works around your ship reaches 4% further", "cost": [40, 85, 150, 240]},
	"haste": {"at": 8, "name": "Quick coils", "icon": "haste", "color": Color("c7b3ff"), "line": "What has a wait between uses is ready 4% faster", "cost": [40, 85, 150, 240]},
	"choice": {"at": 10, "name": "Wide choice", "icon": "dice", "color": Color("5fd4ff"), "line": "Choose from 4 cards instead of 3", "cost": [280]},
	"wind": {"at": 12, "name": "Second wind", "icon": "heart", "color": Color("ff6f7d"), "line": "Once a run, come back when your ship is destroyed", "cost": [450]},
}

## What a first run can be built from. The simplest three, and nothing else.
const FIRST: Array[String] = ["fan", "drones", "halo"]
## Everything after that opens in this order, one step for each sector cleared
## and at most OPENS_A_RUN in a run, so there is only ever one new thing to take
## in, and time to play with it. A run that clears none still opens one at its end. An entry with only `ids` is announced in the words
## of its ability.
const OPENS := [
	{"ids": ["seekers"]},
	{"ids": ["overcharge", "plating"], "name": "Boosts", "scene": "boosts", "icon": "overcharge", "line": "Simple cards that help your whole ship"},
	{"ids": ["nova"]},
	{"ids": [], "name": "Fusions", "scene": "fusions", "icon": "fusion", "line": "Some pairs of abilities can now combine"},
	{"ids": ["lance"]},
	{"ids": [], "name": "Other cards", "scene": "other_cards", "icon": "dice", "line": "Once a run, you can ask for different cards"},
	{"ids": ["frost"]},
	{"ids": ["wake"]},
	{"ids": ["amplify", "reach", "magnet"], "name": "More boosts", "scene": "more_boosts", "icon": "amplify", "line": "Damage, reach and faster levels"},
	{"ids": ["arc"]},
	{"ids": ["comet"]},
	{"ids": ["well"]},
	{"ids": ["twin"]},
	{"ids": ["haste", "glass", "beacon"], "name": "Risky boosts", "scene": "risky_boosts", "icon": "glass", "line": "Some give a lot and take something back"},
]
const OPENS_A_RUN := 2
## How many steps have to be behind a player before these two come up at all.
const FUSE_STEP := 4
const SWAP_STEP := 6

## What each difficulty adds to the ones before it. They are called Depths in the
## code, and difficulty on the screen.
const DEPTHS := [
	"The normal game",
	"Enemies take more to destroy",
	"Golden enemies come in pairs",
	"Enemies are faster",
	"Sowers come from the first sector",
	"Shorter breaks between sectors",
	"Two Wardens instead of one",
	"Free repairs only after a boss",
]
const DEEPEST := 20

static func depth_line(depth: int) -> String:
	return DEPTHS[depth - 1] if depth <= DEPTHS.size() else "Tougher, faster and more enemies"

static func neighbours(id: String) -> Array:
	var ring := ABILITIES.keys()
	var i := ring.find(id)
	return [ring[(i - 1 + ring.size()) % ring.size()], ring[(i + 1) % ring.size()]]

static func fusion_of(a: String, b: String) -> String:
	for f: String in FUSIONS:
		if a in FUSIONS[f].of and b in FUSIONS[f].of:
			return f
	return ""

## The entry for an ability, a fusion or a core.
static func info(id: String) -> Dictionary:
	if ABILITIES.has(id):
		return ABILITIES[id]
	return FUSIONS[id] if FUSIONS.has(id) else CORES[id]

## An entry of OPENS as it is announced: its name and what it does.
static func opening(step: int) -> Dictionary:
	var o: Dictionary = OPENS[step]
	return o if o.has("name") else info(o.ids[0])

## What the next level of `id` does, for its card.
static func says(id: String, next: int) -> String:
	if ABILITIES.has(id) and next > 1:
		return ABILITIES[id].up[next - 2]
	return info(id).line
