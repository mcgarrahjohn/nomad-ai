import Foundation

// Navigation, signalling and food. Food sits last deliberately: you have weeks
// without it and days without water, so it is almost never the priority people
// assume it is.
extension GuideContent {

    static let navigation: [Guide] = [

        Guide(id: "lost",
              title: "If You Are Lost",
              summary: "The first few minutes decide how bad this gets. Almost every serious outcome starts with walking faster while panicking.",
              steps: [
                "Stop walking. Sit down. Do not take another step until you have a plan — this is the single most valuable thing on this page.",
                "Drink some water and eat something. Dehydration and low blood sugar make poor decisions feel reasonable.",
                "Think back: when were you last certain of your position? How long ago, and in what direction have you moved since?",
                "Look around for anything you recognise, and listen for roads, water, machinery or voices.",
                "Mark where you are now with something obvious so you can return to it.",
                "If you have any idea of your position, stay put and make yourself findable. Being found is usually faster than walking out.",
                "If you must move, pick one bearing and hold it, leaving markers behind you. Downhill or downstream leads to people more reliably than any guess.",
                "Set a turnaround rule before you start: if you have not reached something recognisable within a set time, stop and make camp while you still have light and energy."
              ],
              warnings: [
                "Never walk in the dark when lost. Most injuries happen then.",
                "Do not split the group up to search. Two lost parties is far worse than one.",
                "Do not keep moving because stopping feels like giving up. Stopping is the correct action.",
                "Make camp while you still have daylight and energy, not when you have run out of both."
              ],
              keywords: ["lost", "panic", "stop", "disoriented", "turned around", "found", "plan", "stay put"]),

        Guide(id: "finding-direction",
              title: "Direction Without a Compass",
              summary: "The sun and stars give you direction anywhere on earth, with nothing in your hands.",
              steps: [
                "Shadow stick: push a stick upright into level ground and mark the shadow tip. Wait 15–20 minutes and mark the new tip. The line from first mark to second runs roughly west to east.",
                "At local noon the sun sits due south in the northern hemisphere and due north in the southern. Your shadow is shortest then and points away from it.",
                "Northern hemisphere at night: find the two stars at the end of the Big Dipper's bowl and extend that line about five times its length to reach Polaris. Polaris is true north and barely moves.",
                "Southern hemisphere: extend the long axis of the Southern Cross about four and a half times its length to find the south celestial pole.",
                "A crescent moon: join the horns with a line and extend it to the horizon for a rough south in the northern hemisphere.",
                "An analogue watch set to true local time: in the northern hemisphere point the hour hand at the sun, and south is halfway between the hour hand and twelve.",
                "Pick a distant landmark on your chosen bearing, walk to it, then pick another. Without this you will walk in circles.",
                "Check your bearing every few minutes. People drift strongly towards their dominant side."
              ],
              warnings: [
                "Moss on trees and wind-shaped branches are unreliable folklore. Use the sun and the stars.",
                "Magnetic north is not true north, and the difference compounds over distance.",
                "Watch methods fail badly near the equator and during daylight saving.",
                "Walking downhill or following water finds people more reliably than holding any bearing."
              ],
              keywords: ["compass", "north", "polaris", "north star", "southern cross", "bearing", "shadow stick", "sun", "watch method"]),

        Guide(id: "map-compass",
              title: "Map & Compass",
              summary: "A compass tells you which way you are facing. A map tells you what is there. Together they tell you where you are.",
              steps: [
                "Orient the map: lay the compass on it, turn the map until its north lines align with the needle, and the map now matches the ground.",
                "Set a bearing to travel: draw your route line on the map, line the compass edge along it, rotate the housing until its north lines match the map's, then read the bearing.",
                "Walk it by turning your body until the needle sits in the housing's arrow, then pick a landmark ahead and walk to it.",
                "Locate yourself by resection: take bearings to two or three identifiable features, convert each to its reverse, draw them on the map, and you are where the lines cross.",
                "Correct for magnetic declination — the difference between magnetic and true north — which varies by place and slowly by year. The map margin usually states it.",
                "Handrail features: follow a stream, ridge, fence or track that runs your way. Far easier than holding a bearing.",
                "Aim off deliberately when heading for something on a line feature: aim clearly to one side so you know which way to turn when you hit it.",
                "Keep the map in a bag and your thumb on your current position, moving it as you go."
              ],
              warnings: [
                "Keep the compass away from phones, radios, steel and vehicles. All deflect the needle, sometimes badly.",
                "A compass needle can reverse its polarity if stored against a magnet. Check it points north against a known direction.",
                "Declination errors of a few degrees become hundreds of metres over a day's walk.",
                "Trust the compass over your instinct. Your instinct is frequently and confidently wrong."
              ],
              keywords: ["compass", "map", "bearing", "declination", "resection", "orienting", "handrail", "navigation", "grid"]),

        Guide(id: "pacing",
              title: "Dead Reckoning & Pacing",
              summary: "Knowing roughly how far you have gone is half of knowing where you are. It needs no instruments.",
              steps: [
                "Learn your pace count: measure 100 m on flat ground and count double-paces — every time your right foot lands. Most adults take 60–70.",
                "Count as you walk and keep a tally with pebbles moved pocket to pocket, or knots in a cord. You will lose count otherwise.",
                "Adjust for terrain: uphill, deep snow, sand and thick brush all shorten your pace considerably — sometimes by half.",
                "Track time as a cross-check. Most people cover 4–5 km an hour on good flat ground, 2–3 km on rough ground, and far less climbing.",
                "Add roughly an hour for every 600 m of ascent on top of your distance estimate.",
                "Record each leg: the bearing you walked, the distance and the time. A few lines in a notebook, or scratched on a stick.",
                "Note every feature you cross — stream, ridge, track, fence. These are the fixes that keep your estimate honest.",
                "Re-anchor your position whenever you pass something certain, and start the count again from there."
              ],
              warnings: [
                "Errors accumulate relentlessly. Re-anchor on known features as often as you can.",
                "Nobody walks a straight line without aiming at landmarks. Expect drift and correct for it.",
                "Fatigue shortens your pace without you noticing, so late estimates read long.",
                "Do not trust distance estimates over broken ground or in poor visibility."
              ],
              keywords: ["pace count", "dead reckoning", "distance", "naismith", "timing", "paces", "estimate", "legs"]),

        Guide(id: "river-crossing",
              title: "Crossing Rivers",
              summary: "River crossings kill experienced people regularly. The right answer is usually not to cross.",
              steps: [
                "Walk the bank first. A crossing an hour upstream may be a fraction of the risk, and a bridge may be closer than you think.",
                "Cross where the river is wide, shallow and even — not at a narrow point, where it is deep and fast.",
                "Look downstream before committing. If being swept down would take you into rapids, strainers, logjams or a drop, do not cross here.",
                "Undo your pack's waist belt and chest strap so you can shed it instantly. A pack full of water will hold you under.",
                "Keep boots on for grip and protection. Remove socks if you want them dry on the far side.",
                "Face upstream and move sideways, shuffling, with a stout stick upstream as a third point of contact. Never cross your feet.",
                "In a group, link arms and move as one unit with the strongest person upstream, or form a line parallel to the flow.",
                "If swept off your feet, get on your back, feet downstream, and swim aggressively for the bank at an angle — do not try to stand in moving water."
              ],
              warnings: [
                "Water above knee depth with any real speed can take you off your feet. Fast knee-deep water is more dangerous than slow thigh-deep.",
                "Never cross roped together without proper training. People have drowned held under by their own rope.",
                "Glacial and snowmelt rivers rise through the day and drop overnight. Cross early.",
                "Cold water saps strength within minutes. Treat for hypothermia on the far side."
              ],
              keywords: ["river", "ford", "crossing", "stream", "current", "swept away", "wading", "water hazard"]),

        Guide(id: "knots",
              title: "Knots Worth Knowing",
              summary: "Four knots cover almost everything. Learn them with your eyes shut, because you'll tie them cold and in the dark.",
              steps: [
                "Bowline — a loop that won't slip or tighten under load, and unties afterwards. Make a small loop, bring the end up through it, around the standing line, and back down through the loop. For rescue, hauling, and tying off to anything.",
                "Taut-line hitch — a loop you can slide to tension and that grips when loaded. For guy lines and shelter ridge lines you need to tighten after the fabric stretches.",
                "Clove hitch — fast to tie around a pole or branch, adjustable, good for starting a lashing. It can slip under a changing load, so back it up.",
                "Square (reef) knot — joins two ropes of the SAME thickness, and only under steady load. Right over left, then left over right.",
                "Sheet bend — joins two ropes of DIFFERENT thickness, which the square knot does badly. Bight in the thick rope, thin rope up through, around, and tucked under itself.",
                "Figure-eight — a stopper that won't jam, and the basis of a strong fixed loop when tied on a bight.",
                "Always leave a tail of at least ten centimetres past any knot.",
                "Practise them on a cord at home until your hands do it without you watching. That's the only form of this knowledge that survives stress."
              ],
              warnings: [
                "Never use a square knot to join ropes of different thickness, or to take a shock load — it can capsize and release.",
                "Knots weaken rope, some by nearly half. Account for that before trusting one with weight.",
                "Wet, icy or muddy rope holds knots differently. Check them after they've been loaded."
              ],
              keywords: ["knot", "bowline", "hitch", "rope", "cord", "lashing", "sheet bend", "figure eight", "tie"]),

        Guide(id: "cordage",
              title: "Cordage & Improvised Tools",
              summary: "Rope is the thing you always run out of. It can be made from plants, bark and clothing.",
              steps: [
                "Strip the lining out of paracord: one metre gives seven thinner inner strands, each strong enough for snares, fishing and lashing.",
                "Cut a spiral strip from a plastic bottle, bag or tarp for instant tough cordage.",
                "Cut clothing into strips and braid or twist three together. A jacket lining makes metres of usable cord.",
                "Plant fibre: use the inner bark of willow, lime, cedar or nettle stems. Dry it, soften it by rolling, then twist.",
                "Reverse-wrap to twist: hold a bundle, twist one half away from you, cross it over the other, repeat. Add new fibre by overlapping before the old runs out.",
                "Test everything before trusting it with weight. Improvised cord fails suddenly and usually at the splice.",
                "A digging stick with a fire-hardened point does most of what a trowel does — hold the tip near embers until it darkens, don't char it.",
                "Sharp edges: struck flint, a broken bottle base, or a tin lid folded over for a handle. Wrap anything you hold."
              ],
              warnings: [
                "Never use improvised cordage for anything where a fall would injure you.",
                "Nettle and some barks irritate skin — handle with cloth and wash afterwards.",
                "A cutting edge you improvised will cut you first. Cut away from your body, always."
              ],
              keywords: ["cordage", "rope", "paracord", "bark", "fibre", "twist", "improvise", "tools", "digging stick"]),

        Guide(id: "ice-travel",
              title: "Ice & Snow Travel",
              summary: "Frozen water is never a certainty. If you go through, you have minutes of useful strength.",
              steps: [
                "Avoid ice over moving water, near inlets and outlets, around rocks and reeds, and anywhere it looks dark, grey or slushy.",
                "Clear hard blue or black ice is strongest; white opaque ice is roughly half as strong; grey ice means water in it.",
                "If you must cross, go one at a time, spread out, with packs unbuckled so they can be shed.",
                "Carry two sharp points — screwdrivers, tent pegs, improvised ice picks — on a cord round your neck where you can reach them instantly.",
                "If you go in: don't thrash. Turn back the way you came, where the ice held. Get your arms on the surface and kick your legs up behind you to go horizontal.",
                "Pull and kick yourself out onto your stomach, then ROLL away from the hole — don't stand up until well clear.",
                "Strip wet clothing and get into dry insulation immediately. Treat for hypothermia; you will have far less time and strength than you expect.",
                "On snow slopes, avoid traversing below cornices and anything steeper than about 30 degrees after fresh snow."
              ],
              warnings: [
                "Never go onto ice to rescue someone. Reach, throw, or push something that floats.",
                "Cold water takes your breath and your grip within a minute. Everything you do must be done in the first few.",
                "Snow bridges over streams and crevasses are invisible from above. Probe ahead where you suspect them."
              ],
              keywords: ["ice", "frozen", "lake", "fell through", "snow", "crossing", "cold water", "self rescue"]),
    ]

    static let signalling: [Guide] = [

        Guide(id: "signalling-rescue",
              title: "Signalling for Rescue",
              summary: "Being found is usually faster than walking out. Make yourself big, bright and regular — nature is none of those.",
              steps: [
                "Three of anything means distress: three fires in a triangle, three whistle blasts, three flashes. Repeat in sets with pauses between.",
                "Move to open, high ground where you can be seen from the air, if it is safe to get there.",
                "A whistle carries vastly further than your voice and costs almost no energy. Use it in threes, regularly.",
                "Lay out ground markers that contrast with the surroundings — bright fabric, foil, gear, trampled snow.",
                "Smoke by day: green vegetation for white smoke, rubber or oil for black. Pick whichever contrasts with your background.",
                "Fire by night. Three fires in a triangle is the recognised distress pattern, but one fire is far better than none.",
                "Keep a signal ready to go at a moment's notice — a prepared fire you can light instantly matters more than one you must build when you hear the aircraft.",
                "Stay put once you have signalled, and keep signalling periodically. Searchers work in patterns and may pass more than once."
              ],
              warnings: [
                "Do not leave a signal fire unattended in dry country.",
                "Stay with a vehicle or aircraft if you have one — far easier to spot than a person.",
                "Conserve your voice, your battery and your energy. Rescue can take days.",
                "If you decide to walk out, leave a clear written note of your direction and the time you left."
              ],
              keywords: ["rescue", "sos", "whistle", "smoke", "signal fire", "help", "found", "distress", "three"]),

        Guide(id: "signal-mirror",
              title: "Using a Signal Mirror",
              summary: "The most effective daytime signal there is. A flash can be seen for tens of kilometres, far beyond shouting or smoke.",
              steps: [
                "Anything reflective works: a proper signal mirror, a phone screen, a watch face, foil, a polished tin lid, a CD.",
                "Hold the mirror near your face and catch the sun on it.",
                "Find the bright spot: hold your free hand out at arm's length and sweep the reflected light onto your palm so you can see where it is going.",
                "Keeping the spot on your hand, line your hand up with your target — aircraft, vehicle, distant ridge, boat.",
                "Then slide the mirror's reflection off your hand and onto the target, and hold it there.",
                "Sweep slowly back and forth across the target rather than holding perfectly still. Movement catches the eye.",
                "Flash at anything and everything during daylight: aircraft, vehicles, buildings, ridgelines, even if you see no one.",
                "A mirror with a sighting hole is aimed by looking through it at the target and moving the mirror until the light spot sits on the hole."
              ],
              warnings: [
                "Do not flash a pilot continuously once they have clearly seen you — it can dazzle them at the worst moment.",
                "It needs direct sun. Have smoke, fire and whistle as your alternatives.",
                "Do not put the mirror down somewhere you will lose it. Tie it to you.",
                "Practise the hand-sighting method before you need it. It is unintuitive the first time."
              ],
              keywords: ["mirror", "heliograph", "flash", "reflection", "sun", "aircraft", "signal", "foil"]),

        Guide(id: "ground-signals",
              title: "Ground-to-Air Signals",
              summary: "Symbols a pilot can read from altitude. They have to be enormous and high in contrast.",
              steps: [
                "Make each stroke at least 3 m long and 0.5 m wide. Bigger is better — 10 m strokes are readable far higher.",
                "Use whatever contrasts: trampled snow, dug earth, branches, rocks, bright gear, foil, clothing.",
                "V means assistance required. X means need medical help. An arrow means proceeding in this direction. Two parallel lines, II, mean serious injury.",
                "Place signals in the open, on flat ground, where there is nothing overhanging.",
                "Build up relief as well as colour — a raised edge or a dug trench casts a shadow and reads better in low sun than flat colour does.",
                "Add a nearby arrow pointing to your shelter if you are not sitting on the signal.",
                "Keep signals clear of fresh snow and drifting sand. Refresh them daily.",
                "Stand near your signal and wave both arms when aircraft approach. A single raised arm can mean 'all is well' — use both."
              ],
              warnings: [
                "A signal too small to read from 300 m is a waste of effort. Make them huge.",
                "Do not scatter many different symbols. One clear message beats several confusing ones.",
                "Never place a signal where you cannot safely be collected from.",
                "Snow signals vanish. Check and rebuild them every morning."
              ],
              keywords: ["ground signals", "air", "aircraft", "symbols", "sos", "pilot", "search", "visibility"])
    ]

    static let food: [Guide] = [

        Guide(id: "food-priority",
              title: "Food Is Not the Priority",
              summary: "You can live weeks without food. Hunger feels urgent and almost never is — spending energy on it early is a classic mistake.",
              steps: [
                "Get the order right: shelter, water, fire, signalling, then food. In nearly every short-term survival situation, food never becomes relevant.",
                "A healthy adult survives three weeks or more without eating. You will be hungry, weak and miserable, but alive.",
                "Hunting, trapping and foraging all burn calories. Done badly they cost more than they return.",
                "If rescue is likely within days, do not forage at all. Rest, stay warm, stay found.",
                "Drink water even when not eating. Dehydration does the damage people blame on hunger.",
                "If you do have food, eat it — do not hoard it while growing weak. Calories in you are worth more than calories in the pack.",
                "Eat carbohydrates and fats first if rationing; protein without enough water is a burden on the kidneys.",
                "Keep warm instead of eating. Shivering burns an enormous number of calories, so insulation is effectively food."
              ],
              warnings: [
                "Never eat an unidentified plant, fungus or berry to 'try it'. A single mistake can kill or disable you far faster than hunger.",
                "Do not eat snow or ice for water while hungry and cold — it costs heat you cannot spare.",
                "Weakness from hunger impairs judgement. Prioritise rest over effort.",
                "Protein-only eating without fat or carbohydrate causes serious illness over weeks."
              ],
              keywords: ["hunger", "food", "priority", "rationing", "calories", "starving", "eat", "fasting"]),

        Guide(id: "plants-avoid",
              title: "Plants: What to Avoid",
              summary: "The safe approach to wild plants is a short list of things you know, and refusing everything else.",
              steps: [
                "The only safe rule is positive identification. If you cannot name it with certainty, do not eat it.",
                "Avoid all fungi unless you are an expert. Several deadly species closely resemble edible ones, and there is no field test that distinguishes them.",
                "Avoid anything with milky or coloured sap, a bitter or soapy taste, fine hairs or spines, a three-leaved pattern, or an almond smell in the leaves.",
                "Avoid white and yellow berries almost without exception. Most are toxic.",
                "Avoid plants growing in or near contaminated water, roadsides or industrial ground, even if the species is edible.",
                "Learn a handful of unmistakable local edibles before you travel, and rely only on those.",
                "Cooking destroys some toxins but by no means all. It is not a safety net.",
                "Watching animals eat something proves nothing. Many animals tolerate what poisons people."
              ],
              warnings: [
                "The universal edibility test is slow, unreliable and will not protect you from the plants most likely to kill you. Do not depend on it.",
                "Some fatal plant poisonings cause no symptoms for many hours, by which time organ damage is done.",
                "Never eat a plant to test it while you are alone.",
                "Food is not worth this risk. You have weeks without it."
              ],
              keywords: ["plants", "berries", "poisonous", "toxic", "fungi", "mushrooms", "foraging", "edible", "identification"]),

        Guide(id: "trapping-fishing",
              title: "Trapping & Fishing",
              summary: "Passive methods work while you rest. Active hunting almost always costs more energy than it returns.",
              steps: [
                "Let traps and lines do the work. Set many, check them twice a day, and spend the rest of your energy on shelter and water.",
                "Set traps where animals already travel: runs through grass, gaps under fences, the edges of water, narrow points between cover.",
                "Look for sign first — droppings, tracks, flattened runs, chewed vegetation. Setting traps where nothing passes achieves nothing.",
                "Simple snare: a loop of wire or cord set at head height on a run, anchored firmly, sized to the animal's head.",
                "Fish traps: a funnel of sticks or stones in a stream narrowing into a chamber. Fish swim in and cannot find the way out.",
                "Set lines with baited hooks in deeper, shaded water, tied off and left. Improvise hooks from wire, pins, thorns or bone.",
                "Water's edge at dawn and dusk is where most opportunities are. Shellfish, crayfish and insects are easier than anything you must chase.",
                "Cook everything thoroughly. Wild animals carry parasites, and raw freshwater fish are a common source."
              ],
              warnings: [
                "Trapping and snaring are illegal in many places outside a genuine emergency. Know the law where you are.",
                "Avoid carrion, and any animal found dead of unknown cause.",
                "Handle and butcher carefully. A cut that becomes infected is a far bigger problem than hunger.",
                "Avoid brightly coloured, strong-smelling or sluggish creatures, and skip amphibians — many have toxic skin."
              ],
              keywords: ["snare", "trap", "fishing", "hooks", "hunting", "bait", "animals", "shellfish", "insects"]),

        Guide(id: "cooking-safety",
              title: "Cooking & Food Safety",
              summary: "Days from help, food poisoning is a severe problem — vomiting and diarrhoea dehydrate you fast.",
              steps: [
                "Cook all wild meat and fish right through until there is no pink and the juices run clear.",
                "Boiling is the most efficient method with limited fuel, and you get to drink the broth with the nutrients in it.",
                "Cook in small pieces. Thin pieces cook through faster and use less fuel.",
                "Keep raw and cooked food apart, and wash hands and knives between them with treated water.",
                "Eat it when it is cooked. Without refrigeration, cooked food spoils within hours in warm weather.",
                "Preserve surplus by drying thin strips in sun and wind or over a smoky fire, or by freezing in genuinely cold conditions.",
                "Discard anything that smells wrong, is slimy, or has been warm for hours. The risk outweighs the calories.",
                "Boil water used for washing food if you intend to eat it raw."
              ],
              warnings: [
                "Never eat raw freshwater fish. Parasites are common and the consequences are serious.",
                "Do not eat the liver of unfamiliar animals. Some, including polar bear and seal, hold toxic levels of vitamin A.",
                "Avoid reheating repeatedly, and do not store food inside your shelter where it attracts animals.",
                "Diarrhoea is an emergency when water is scarce. Treat food safety as water conservation."
              ],
              keywords: ["cooking", "food poisoning", "boiling", "drying", "preserve", "raw", "parasites", "hygiene", "spoilage"])
    ]
}
