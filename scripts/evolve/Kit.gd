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

## In wheel order. `up` says what each level after the first adds.
const ABILITIES := {
	"fan": {"name": "Fan", "icon": "fan", "color": Color("5fd4ff"), "line": "Fire more shots, spread wide",
		"up": ["Three shots at once", "Four shots at once", "Five shots at once", "Six shots at once"]},
	"lance": {"name": "Lance", "icon": "lance", "color": Color("63f5e6"), "line": "Shots become beams that punch through",
		"up": ["Beams pass through 2 enemies", "Beams pass through 3 enemies", "Beams pass through 4 enemies", "Beams pass through 5 enemies"]},
	"seekers": {"name": "Seekers", "icon": "seekers", "color": Color("ff8fd6"), "line": "Darts curl out and hunt enemies down",
		"up": ["Three darts at a time", "Four darts at a time", "Six darts at a time", "Eight darts at a time"]},
	"drones": {"name": "Drones", "icon": "drone", "color": Color("b58cff"), "line": "A small ship orbits you and shoots",
		"up": ["Two drones", "Three drones", "Four drones", "Five drones"]},
	"halo": {"name": "Halo", "icon": "halo", "color": Color("ff62c8"), "line": "Spinning blades cut what comes close",
		"up": ["Three blades, a wider ring", "Four blades, a wider ring", "Five blades, a wider ring", "Six blades, a wider ring"]},
	"comet": {"name": "Comet", "icon": "comet", "color": Color("ffb443"), "line": "Fly flat out to catch fire and ram",
		"up": ["Burn longer, hit harder", "Catch fire sooner", "Burn longer, hit harder", "Catch fire sooner, bigger blast"]},
	"wake": {"name": "Wake", "icon": "wake", "color": Color("ff8f5c"), "line": "The color you paint burns enemies",
		"up": ["Hotter, and it lasts longer", "Wider and hotter", "Hotter, and it lasts longer", "Wider and hotter"]},
	"frost": {"name": "Frost", "icon": "frost", "color": Color("a9ecff"), "line": "Enemies near you slow down and crack",
		"up": ["Colder and wider", "Colder and wider", "Colder and wider", "Colder and wider"]},
	"well": {"name": "Well", "icon": "well", "color": Color("8f8bff"), "line": "Gravity wells drag crowds together",
		"up": ["Wider pull, more damage", "Wells come sooner", "Wider pull, more damage", "Two wells at a time"]},
	"nova": {"name": "Nova", "icon": "nova", "color": Color("d49bff"), "line": "Shockwaves burst out and shove enemies back",
		"up": ["A bigger, stronger wave", "Waves come sooner", "A bigger, stronger wave", "Waves come sooner still"]},
	"twin": {"name": "Echo Twin", "icon": "echo", "color": Color("ff7ab8"), "line": "A mirror ship fights across the field",
		"up": ["Your twin hits harder", "Your twin returns faster", "Your twin hits harder", "Your twin returns faster"]},
	"arc": {"name": "Arc", "icon": "arc", "color": Color("8fb4ff"), "line": "Hits jump to nearby enemies as lightning",
		"up": ["Jumps to 2 enemies", "Jumps to 3 enemies", "Jumps to 4 enemies", "Jumps to 5 enemies"]},
}

## Named after the two neighbours on the wheel that make them.
const FUSIONS := {
	"prism": {"of": ["fan", "lance"], "name": "Prism", "color": Color("8ff0ff"), "line": "Every beam breaks into colors when it hits"},
	"threader": {"of": ["lance", "seekers"], "name": "Threader", "color": Color("b6ffe9"), "line": "Darts punch through and stitch from enemy to enemy"},
	"hive": {"of": ["seekers", "drones"], "name": "Hive", "color": Color("e39bff"), "line": "Your drones let out darts without a pause"},
	"sawmoons": {"of": ["drones", "halo"], "name": "Sawmoons", "color": Color("ff7ee6"), "line": "Drones grow blades and swing out wide"},
	"pinwheel": {"of": ["halo", "comet"], "name": "Pinwheel", "color": Color("ff9a7a"), "line": "Catching fire throws your blades out to twice the size"},
	"sunstreak": {"of": ["comet", "wake"], "name": "Sunstreak", "color": Color("ffc04d"), "line": "While you burn, you lay down a road of fire"},
	"black_ice": {"of": ["wake", "frost"], "name": "Black Ice", "color": Color("8fd8ff"), "line": "Your trail freezes enemies, and they shatter"},
	"cold_star": {"of": ["frost", "well"], "name": "Cold Star", "color": Color("bcd6ff"), "line": "Wells freeze what they catch, and it all shatters"},
	"collapse": {"of": ["well", "nova"], "name": "Collapse", "color": Color("b48bff"), "line": "Every well ends in a giant blast"},
	"duet": {"of": ["nova", "twin"], "name": "Duet", "color": Color("ff9be8"), "line": "Your twin answers every wave with two of its own"},
	"tether": {"of": ["twin", "arc"], "name": "Tether", "color": Color("ff8ad0"), "line": "A live wire joins you and your twin. Sweep it across them"},
	"stormfront": {"of": ["arc", "fan"], "name": "Stormfront", "color": Color("9fc4ff"), "line": "Lightning links your shots into a moving wall"},
}

## Plain boosts. The last two give more than the others and take something back.
const CORES := {
	"overcharge": {"name": "Overcharge", "icon": "overcharge", "color": Color("ffd15c"), "max": 3, "line": "Everything that shoots fires 18% faster"},
	"amplify": {"name": "Amplifier", "icon": "amplify", "color": Color("ffb443"), "max": 3, "line": "All your damage goes up 18%"},
	"reach": {"name": "Reach", "icon": "reach", "color": Color("9be7ff"), "max": 3, "line": "Blades, waves, wells and frost grow 15% wider"},
	"haste": {"name": "Haste", "icon": "haste", "color": Color("c7b3ff"), "max": 3, "line": "Darts, waves, wells and fire are ready 16% sooner"},
	"magnet": {"name": "Magnet", "icon": "magnet", "color": Color("ff9ad5"), "max": 3, "line": "Pull bits in from further, and learn 10% faster"},
	"plating": {"name": "Plating", "icon": "plating", "color": Color("9dffc6"), "max": 2, "line": "One more hull, filled right away"},
	"glass": {"name": "Glass Heart", "icon": "glass", "color": Color("ff6f7d"), "max": 1, "line": "45% more damage, but your hull never repairs"},
	"beacon": {"name": "Beacon", "icon": "beacon", "color": Color("ff9a4d"), "max": 1, "line": "Learn 35% faster, but more enemies come"},
}

## Lasting upgrades, bought with Sparks in the Hangar. Few and capped: they give
## a head start, and the Depths climb faster than they do.
const HANGAR := {
	"guns": {"name": "Hotter guns", "icon": "amplify", "color": Color("ffb443"), "line": "5% more damage", "cost": [30, 70, 130, 210, 320]},
	"hull": {"name": "Thicker hull", "icon": "plating", "color": Color("9dffc6"), "line": "Start with one more hull", "cost": [90, 350]},
	"look": {"name": "Second look", "icon": "restart", "color": Color("9be7ff"), "line": "Swap the cards once more each run", "cost": [30, 80, 170]},
	"learn": {"name": "Fast learner", "icon": "up", "color": Color("c7b3ff"), "line": "Level up 6% faster", "cost": [45, 95, 160, 250]},
	"reach": {"name": "Wide fields", "icon": "reach", "color": Color("9be7ff"), "line": "Everything reaches 4% further", "cost": [40, 85, 150, 240]},
	"haste": {"name": "Quick coils", "icon": "haste", "color": Color("c7b3ff"), "line": "Abilities are ready 4% sooner", "cost": [40, 85, 150, 240]},
	"magnet": {"name": "Long arms", "icon": "magnet", "color": Color("ff9ad5"), "line": "Pull bits in from 20% further", "cost": [25, 55, 110]},
	"start": {"name": "Head start", "icon": "next", "color": Color("ff62c8"), "line": "Begin with one more upgrade", "cost": [120, 380]},
	"choice": {"name": "Wide choice", "icon": "dice", "color": Color("5fd4ff"), "line": "Pick from four cards, not three", "cost": [280]},
	"wind": {"name": "Second wind", "icon": "heart", "color": Color("ff6f7d"), "line": "Once a run, come back with a full hull", "cost": [450]},
}

## What each Depth adds to the ones before it.
const DEPTHS := [
	"Where every ship begins",
	"Enemies are tougher",
	"Golden enemies hunt in pairs",
	"Enemies are faster",
	"Sowers arrive from the first sector",
	"Shorter breathers",
	"The Warden brings a second",
	"Hulls repair only after a boss",
]
const DEEPEST := 20

static func depth_line(depth: int) -> String:
	return DEPTHS[depth - 1] if depth <= DEPTHS.size() else "Tougher, faster and more of them"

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

## What the next level of `id` does, for its card.
static func says(id: String, next: int) -> String:
	if ABILITIES.has(id) and next > 1:
		return ABILITIES[id].up[next - 2]
	return info(id).line
