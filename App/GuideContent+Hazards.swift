import Foundation

// Weather, animals and the blackout/disaster scenarios — the "grid is down,
// I'm at home" case the app's premise speaks to as much as the wilderness one.
extension GuideContent {

    static let weather: [Guide] = [

        Guide(id: "reading-weather",
              title: "Reading the Weather",
              summary: "Hours of warning is usually enough to get shelter built. The sky tells you most of what you need.",
              steps: [
                "Falling pressure means worsening weather. Without a barometer, watch for smoke that will not rise, and for distant sounds carrying unusually well.",
                "High thin wispy cloud spreading across the sky often precedes a front by 12–24 hours. Thickening and lowering cloud means it is arriving.",
                "Towering cloud with a hard, cauliflower top building through the afternoon means thunderstorms. Get off ridges and out of exposed ground early.",
                "A ring or halo around sun or moon means ice cloud high up, and often rain within a day.",
                "Wind backing anticlockwise in the northern hemisphere usually means deteriorating weather; veering clockwise usually means improvement.",
                "Red sky at sunset often means clear air to the west and a fair night; red at sunrise often means the clear air has passed and weather is coming.",
                "Watch animals and insects — birds flying low, insects biting more, and sudden quiet often precede storms.",
                "In mountains, expect cloud to build by late morning and storms by mid afternoon in summer. Start early and be off the tops by noon."
              ],
              warnings: [
                "Mountain weather changes far faster than lowland weather, and valleys hide what is coming.",
                "A warm, still, humid afternoon in hill country is a thunderstorm warning, not good weather.",
                "Never rely on a single sign. Look for several agreeing.",
                "Build shelter before the weather arrives, not as it hits."
              ],
              keywords: ["weather", "clouds", "storm", "pressure", "forecast", "wind", "rain", "halo", "signs"]),

        Guide(id: "lightning",
              title: "Lightning",
              summary: "If you can hear thunder you are already within range. Distance to safety is measured in minutes.",
              steps: [
                "Count seconds between flash and thunder and divide by three for kilometres. Under 30 seconds means you are in danger now.",
                "Get off summits, ridges, and open exposed ground immediately. Descend if you can.",
                "Get away from water, and out of it. Water conducts and carries the strike outward.",
                "Avoid isolated tall objects — a lone tree, a mast, a fence line, a metal gate. A uniform forest is safer than a single tree in a field.",
                "Avoid shallow caves and overhangs. Current travels across the rock surface and can jump the gap you are sitting in.",
                "If caught in the open with no shelter: crouch on the balls of your feet, heels together, head down, hands off the ground, on insulation such as a pack or sleeping mat.",
                "Spread the group out several metres apart so one strike cannot injure everyone.",
                "Wait 30 minutes after the last thunder before moving back into exposed ground."
              ],
              warnings: [
                "Do not lie flat. Ground current spreading through the earth is what injures most people, and lying down maximises your contact.",
                "Drop metal poles, ice axes and umbrellas, and move away from them — but do not waste time stripping gear.",
                "Someone struck by lightning carries no charge. Start CPR immediately; many are revived.",
                "Lightning strikes well ahead of the rain. Blue sky overhead is not safety."
              ],
              keywords: ["lightning", "thunder", "storm", "strike", "electrical", "crouch", "exposed", "ridge"]),

        Guide(id: "flash-flood",
              title: "Flash Floods",
              summary: "Water arrives from rain you never saw, in places that are bone dry. It is the fastest-moving hazard on this list.",
              steps: [
                "Never camp in a dry wash, canyon floor, gully or riverbed, however dry and comfortable it looks.",
                "Watch for the signs: rising or muddying water, floating debris, a roaring sound upstream, or heavy cloud over high ground even far away.",
                "If you hear or see it coming, go up immediately. Uphill, not downstream — you cannot outrun it along the channel.",
                "Abandon gear without hesitation. Climbing with a pack costs seconds you may not have.",
                "Thirty centimetres of moving water can take you off your feet, and sixty can move a car.",
                "Never drive into flowing water. You cannot see whether the road beneath still exists.",
                "If trapped in a vehicle in rising water, get out and onto the roof or to high ground while you still can open the door.",
                "Stay high until well after the rain stops. A second surge often follows the first."
              ],
              warnings: [
                "Flash floods happen in deserts under clear local skies. The storm can be many kilometres upstream.",
                "Never try to cross a flooded channel on foot or by vehicle.",
                "Floodwater carries debris, sewage and chemicals. Treat any wound exposed to it as contaminated.",
                "Do not return to retrieve gear."
              ],
              keywords: ["flood", "flash flood", "wash", "canyon", "arroyo", "rain", "water", "high ground"]),

        Guide(id: "wildfire",
              title: "Wildfire",
              summary: "Fire moves fastest uphill and with the wind. Your escape is sideways or downhill, never upslope ahead of it.",
              steps: [
                "Judge the wind and the slope first. Fire runs uphill and downwind many times faster than it moves against either.",
                "Move downhill and crosswind, away from the fire's path. Never try to outrun it uphill.",
                "Head for a road, river, large clearing, ploughed ground, rock scree or burnt ground — anything without fuel.",
                "Already-burnt ground is the safest place there is. If you can safely get through the flame front into it, that is survivable where staying is not.",
                "Avoid narrow canyons, saddles and gullies. They channel and accelerate fire like a chimney.",
                "Cover your mouth and nose with cloth, ideally damp. Smoke and heat injure the airway before flames reach you.",
                "If trapped with no escape: find the lowest, most open, least vegetated ground, clear what fuel you can, lie face down in a depression, cover yourself with soil and anything non-synthetic, and protect your airway.",
                "Water is not shelter. A shallow stream can be survivable, but a pond surrounded by burning vegetation is not."
              ],
              warnings: [
                "Synthetic clothing melts onto skin. Wool and cotton are far safer near fire.",
                "Radiant heat kills before flames arrive. Distance and a solid barrier matter more than anything else.",
                "Do not shelter in a vehicle unless there is truly no alternative, and if you must, close everything, lie below window level and stay until the front passes.",
                "Smoke disorients and hides the fire's position. Decide and move early."
              ],
              keywords: ["wildfire", "bushfire", "forest fire", "smoke", "burn", "evacuate", "escape", "flame front"]),

        Guide(id: "avalanche",
              title: "Avalanche",
              summary: "Most victims trigger the slide that buries them. Survival depends on companions digging you out within minutes.",
              steps: [
                "Avoid the risk rather than manage it: slopes of 30–45 degrees, convex rolls, lee slopes loaded by wind, and the 24–48 hours after heavy snow or rapid warming.",
                "Cross suspect slopes one person at a time, with everyone else watching from safe ground.",
                "If caught: shout so others see you, then fight hard to the side of the slide — the edges are slower and shallower than the centre.",
                "Try to stay on the surface with vigorous swimming motions, and let go of poles and shed your pack if it is dragging you down.",
                "As it slows, thrust one arm upward — it may break the surface and show where you are — and use the other to make an air pocket in front of your face.",
                "Take a deep breath and expand your chest as the snow stops. Set snow compresses hard and you will not be able to expand it afterwards.",
                "If you are a survivor on the surface, mark the last-seen point, search downhill from it, and dig. You have minutes, not hours — do not leave to fetch help first.",
                "Probe and dig with anything available. Most people recovered alive are found by their own party."
              ],
              warnings: [
                "Survival odds fall sharply after about 15 minutes of burial. Going for help instead of digging is usually fatal for the buried person.",
                "Never assume a slope is safe because someone crossed it already.",
                "Beacon, probe and shovel are useless without practice, and useless if only one person carries them.",
                "A small slide is enough. Most fatalities are in slides that look survivable."
              ],
              keywords: ["avalanche", "snow slide", "buried", "beacon", "transceiver", "probe", "shovel", "slope", "snowpack"]),

        Guide(id: "tornado",
              title: "Tornado & Severe Storm",
              summary: "You get minutes. The plan is to put as many walls as possible between you and the outside.",
              steps: [
                "Signs: a dark greenish sky, a wall of cloud, large hail, a loud continuous roar, or sudden stillness after strong wind.",
                "Go to the lowest floor, into the most interior room with no windows — a basement, a bathroom, a closet, a hallway.",
                "Put as many walls between you and outside as you can. Get under something sturdy and cover your head and neck.",
                "Cover yourself with a mattress, cushions or blankets. Most injuries are from flying debris, not the wind itself.",
                "Wear shoes. Afterwards the floor will be covered in glass and nails.",
                "In a mobile home or vehicle: get out. They are among the most dangerous places to be. Move to a solid building, or lie flat in a ditch away from vehicles and cover your head.",
                "Never try to outrun one in a car, and never shelter under a highway overpass — wind speeds increase there.",
                "Afterwards, watch for downed power lines, gas leaks and unstable structures before moving around."
              ],
              warnings: [
                "Do not open windows to 'equalise pressure'. It is a myth and it wastes the seconds you have.",
                "Do not shelter in a room with windows, or under an overpass.",
                "The calm after the first passage may be the eye — stay put until you are sure it has gone."
              ],
              keywords: ["tornado", "twister", "storm", "shelter", "basement", "hail", "severe weather"]),

        Guide(id: "gas-leak",
              title: "Gas Leak & Carbon Monoxide",
              summary: "One you can smell and one you can't. Both are handled by leaving, not by investigating.",
              steps: [
                "Natural gas smells of rotten eggs. If you smell it: don't touch any switch, plug or phone inside — a spark is enough.",
                "Open doors on the way out if it costs no time, get everyone outside, and call from a distance.",
                "Turn off the supply at the meter only if it is on your way out and you know how.",
                "Carbon monoxide has no smell at all. Suspect it with headache, dizziness, nausea, confusion or drowsiness that improves when you leave the building — especially if several people or pets are affected at once.",
                "Get everyone into fresh air immediately and leave the door open. Do not go back in.",
                "Get medical help for anyone affected. CO poisoning can need specific treatment, and symptoms mislead.",
                "Prevention is everything: never run a generator, barbecue, camping stove or engine indoors, in a garage, or near a window or vent.",
                "Fit a carbon monoxide alarm near sleeping areas and test it. It is the only way to detect it."
              ],
              warnings: [
                "No flames, no light switches, no doorbells, no phones inside a gas leak.",
                "Never re-enter to open windows, fetch belongings or look for the source.",
                "Carbon monoxide kills whole households in their sleep, most often from a generator or heater used indoors during a power cut."
              ],
              keywords: ["gas", "leak", "carbon monoxide", "co", "generator", "fumes", "alarm", "smell"]),

        Guide(id: "winter-storm",
              title: "Winter Storm at Home",
              summary: "Heat, water and carbon monoxide. The storm rarely kills anyone; the improvised heating does.",
              steps: [
                "Before it arrives: fill containers with water, charge everything, and bring fuel, torches and blankets to one room.",
                "Pick one room to heat — small, interior, few windows. Close every other door and block draughts at the bottom with towels.",
                "Hang blankets over windows at night and open curtains on sunny sides by day.",
                "Everyone sleeps in that room. Bodies heat a small space well, and insulation under you matters as much as blankets over you.",
                "Dress in layers with hats indoors, and eat and drink regularly — making heat takes fuel.",
                "Let taps drip to slow pipes freezing, and know where the stopcock is in case one bursts.",
                "Check on elderly or unwell neighbours. Cold kills them far sooner than it does you.",
                "If the house becomes genuinely unsafe to stay in, go to a shelter or a neighbour while roads are still passable, not after."
              ],
              warnings: [
                "Never heat a home with a gas oven, hob, barbecue, generator or camping stove. This is the single biggest cause of deaths during winter outages.",
                "Never run a generator in a garage, porch or near a window, even with the door open.",
                "Candles cause house fires at exactly the moment the fire service is least able to reach you.",
                "Alcohol makes you feel warm while speeding heat loss."
              ],
              keywords: ["winter", "snow storm", "blizzard", "freezing", "heating", "pipes", "power cut", "cold at home"]),
    ]

    static let animals: [Guide] = [

        Guide(id: "snake-bite",
              title: "Snake Bite",
              summary: "Keep them calm and still, and get to antivenom. Almost every traditional field treatment causes harm.",
              steps: [
                "Move away from the snake. Do not try to catch or kill it — a photograph from a safe distance is far more useful.",
                "Keep the person calm and as still as possible. Movement and a racing heart spread venom faster.",
                "Sit or lie them down with the bitten limb at or slightly below heart level.",
                "Remove rings, watches, bracelets and tight clothing from the limb before swelling starts.",
                "Immobilise the limb with a splint, as you would a fracture, and do not let them walk if it can be avoided.",
                "Mark the edge of the swelling with a pen and the time, and re-mark as it spreads. This tells the hospital how fast it is progressing.",
                "Get to medical help as fast as possible. Carry them if you can; antivenom is the only real treatment.",
                "Watch breathing and responsiveness throughout, and be ready to start CPR."
              ],
              warnings: [
                "Do not cut, suck, or use a suction device. All cause damage and remove essentially no venom.",
                "Do not apply a tourniquet or ice. Both concentrate the venom and can cost the limb.",
                "No alcohol, no caffeine, no aspirin or ibuprofen.",
                "Do not wait for symptoms before heading for help, and do not assume a 'dry bite' because there is no immediate pain."
              ],
              keywords: ["snake", "bite", "venom", "antivenom", "adder", "rattlesnake", "viper", "envenomation"]),

        Guide(id: "large-animals",
              title: "Bears & Large Predators",
              summary: "Almost all encounters end with no contact. What you do in the first seconds matters, and it differs by species.",
              steps: [
                "Prevention is nearly everything: make noise as you travel, keep food and scented items well away from where you sleep, and never approach young animals.",
                "On encountering a bear: stop. Do not run. Running triggers pursuit and you cannot outrun any of them.",
                "Make yourself look large, speak in a low calm voice, and back away slowly while facing it. Never turn your back.",
                "Brown or grizzly bear making contact: play dead. Lie face down, hands over the back of your neck, legs apart, pack on. Stay down until it has gone.",
                "Black bear making contact: fight back. Hit the face and muzzle with anything you have.",
                "Mountain lion or cougar: look large, maintain eye contact, shout, and fight back hard if attacked. Never crouch or turn away.",
                "Wolves and wild dogs: stay together, make noise, back away as a group, and do not let anyone run or become separated.",
                "Use bear spray at close range if you carry it, aimed slightly down at the animal's face as it approaches, and keep it where you can reach it instantly."
              ],
              warnings: [
                "Never run, and never climb a tree to escape a bear — they climb far better than you.",
                "A bear standing on its hind legs is identifying you, not attacking. A bear with head low and ears back is a serious threat.",
                "Never get between any animal and its young, or its food.",
                "Do not sleep in clothes you cooked in, and never keep food in your shelter."
              ],
              keywords: ["bear", "grizzly", "cougar", "mountain lion", "wolf", "predator", "attack", "bear spray", "wildlife"]),

        Guide(id: "insects-ticks",
              title: "Insects, Ticks & Stings",
              summary: "The smallest animals cause the most actual harm — through infection and disease rather than the bite itself.",
              steps: [
                "Check for ticks every evening, especially the warm hidden places: behind knees, groin, armpits, waistband, hairline and behind ears.",
                "Remove a tick with fine tweezers gripping as close to the skin as possible, pulling straight out with steady pressure. Do not twist.",
                "Clean the bite afterwards and note the date. Watch for a spreading rash, especially a ring or bull's-eye shape, and for fever or joint aches over following weeks.",
                "Bee sting: scrape the sting out sideways with a fingernail or card rather than squeezing it, which injects more venom.",
                "Cool any sting, raise the area, and watch for an allergic reaction. Swelling of lips, tongue or throat, or any breathing difficulty, is anaphylaxis.",
                "Mosquito protection matters more than the itching: cover up at dawn and dusk, use repellent on exposed skin, and sleep under a net where available.",
                "Scorpions and spiders: shake out boots, clothing and bedding before use in warm, dry regions.",
                "Avoid scratching anything. Broken skin in the field becomes an infected wound quickly."
              ],
              warnings: [
                "Never burn a tick off, smother it in petroleum jelly, or crush its body while it is attached — all increase disease transmission.",
                "A spreading rash, fever or severe headache after a tick bite needs medical treatment. Several tick-borne illnesses are serious and treatable only early.",
                "Multiple stings, or any sting in the mouth or throat, is an emergency.",
                "Do not dismiss an infected insect bite. Cellulitis spreads fast."
              ],
              keywords: ["tick", "lyme", "mosquito", "bee", "wasp", "sting", "spider", "scorpion", "repellent", "bite"])
    ]

    static let home: [Guide] = [

        Guide(id: "blackout",
              title: "Power Outage",
              summary: "A few days without power is survivable and uncomfortable. The real risks are heating, water, food and carbon monoxide.",
              steps: [
                "Check whether it is just you: look at the street and at neighbours. Your own breaker may have tripped.",
                "Switch off and unplug sensitive electronics to protect them from the surge when power returns, leaving one light on so you know when it does.",
                "Keep fridge and freezer doors shut. A full freezer holds safe temperatures for about 48 hours unopened, a half-full one for about 24.",
                "Fill bathtubs, pots and bottles with water early. Mains pressure often fails after the pumps lose power.",
                "Heat one room rather than the whole house. Close doors, block draughts, hang blankets over windows, and gather everyone in it.",
                "Wear layers and use blankets before considering any alternative heat source. Insulation is free and safe.",
                "Eat the perishable food first, the freezer next, and the shelf-stable food last.",
                "Charge phones from a car's USB socket if needed, running the engine outdoors only, and keep one phone off as a reserve."
              ],
              warnings: [
                "Never run a generator, barbecue, camping stove or charcoal indoors, in a garage, or near a window. Carbon monoxide has no smell and kills whole families.",
                "Never heat a home with a gas oven or hob.",
                "Candles are a major fire risk. Use torches, and never leave a flame unattended or near a child.",
                "Treat any fallen power line as live. Stay well clear and keep others away."
              ],
              keywords: ["blackout", "power cut", "outage", "generator", "candles", "fridge", "freezer", "carbon monoxide", "grid down"]),

        Guide(id: "water-at-home",
              title: "Water When the Taps Stop",
              summary: "There is more drinkable water already inside a house than most people realise.",
              steps: [
                "Fill everything the moment you suspect a problem: bath, sinks, buckets, pots, bottles. Pressure may last only minutes.",
                "The hot water cylinder holds a large volume of clean water. Turn off its power first, shut the inlet, then draw from the drain valve at the base.",
                "Toilet cisterns — the upper tank, not the bowl — hold clean water, provided no chemical block or cleaner tablet is in them.",
                "Melt ice from the freezer, and use the water from tinned vegetables and fruit.",
                "Collect rainwater from a downpipe into a clean container. Let the first few minutes wash the roof debris away before you collect.",
                "Treat anything you are unsure of: a rolling boil for one minute, or two drops of unscented 5% bleach per litre left thirty minutes.",
                "Allow about three litres per person per day for drinking and cooking, and more in heat. Collect separate, dirtier water for washing and flushing.",
                "Flush a toilet by pouring a bucket of water quickly straight into the bowl — it needs no cistern."
              ],
              warnings: [
                "Never drink from a toilet bowl, a radiator, a water bed, or a swimming pool. Pool water contains chemicals that concentrate dangerously.",
                "Do not use water from a cistern containing a cleaning block.",
                "Boiling does not remove chemical contamination. If a notice says the supply is chemically contaminated, boiling makes it worse by concentrating it.",
                "Do not ration below what you need while water is available to collect."
              ],
              keywords: ["water", "taps", "mains", "cylinder", "cistern", "rainwater", "bleach", "boil", "storage"]),

        Guide(id: "go-bag",
              title: "Go-Bag",
              summary: "A bag you can pick up and leave with in under a minute. Built once, checked twice a year.",
              steps: [
                "Water: a litre or two per person, plus a means of treating more — tablets or a filter weigh far less than water.",
                "Food: three days of things needing no cooking and no preparation.",
                "Warmth: a change of socks, a warm layer, a waterproof, a hat, and an emergency blanket or bag for each person.",
                "Light and power: a torch with spare batteries or a wind-up, plus a charged power bank and the right cables.",
                "First aid: a kit you have actually opened, plus a week of any prescription medicine and a written list of doses.",
                "Documents: copies of ID, insurance, prescriptions and key numbers, on paper and on a USB stick. Paper works when nothing else does.",
                "Cash in small notes. Card machines and ATMs fail with the power.",
                "Tools: a knife, a lighter and matches, duct tape, cord, a whistle per person, a dust mask, and a paper map of your area.",
                "Keep it where you can reach it in the dark, tell everyone where it is, and check it every six months for expiry and fit."
              ],
              warnings: [
                "Do not build a bag so heavy you cannot carry it for an hour. Weigh it and walk with it.",
                "Rotate food, water, batteries and medicines. An expired kit is a false sense of security.",
                "Children grow out of clothing in a go-bag. Check sizes at each review.",
                "Do not store the only copy of anything important in it."
              ],
              keywords: ["go bag", "bug out", "emergency kit", "72 hours", "evacuation", "preparedness", "grab bag", "documents"]),

        Guide(id: "earthquake",
              title: "Earthquake",
              summary: "Most injuries come from falling objects, not collapsing buildings. The right response takes two seconds.",
              steps: [
                "Drop, cover, hold on. Get low, get under or beside something solid, and hold on until the shaking stops.",
                "Indoors: stay indoors. Get under a sturdy table, or beside an interior wall away from windows, mirrors and anything tall. Protect your head and neck.",
                "Do not run outside during the shaking. Most injuries happen to people moving, and debris falls from facades.",
                "In bed: stay there, turn face down, and protect your head with a pillow unless something heavy hangs above you.",
                "Outdoors: move to open ground away from buildings, walls, power lines and trees, then get low.",
                "In a vehicle: pull over clear of bridges, overpasses and power lines, stay inside, and set the handbrake.",
                "After the shaking: check yourself, then others. Expect aftershocks and treat damaged structures as unsafe.",
                "Check for gas smells, water leaks and electrical damage. Shut off supplies if you suspect a problem and you know how, then leave."
              ],
              warnings: [
                "Doorways are not safer than anywhere else in a modern building. That advice is outdated.",
                "Do not use lifts, and do not re-enter a damaged building for possessions.",
                "No flames, no light switches and no matches if there is any smell of gas.",
                "Aftershocks can bring down what the first shock weakened. Stay out."
              ],
              keywords: ["earthquake", "quake", "drop cover hold", "aftershock", "tremor", "gas leak", "building"])
    ]
}
