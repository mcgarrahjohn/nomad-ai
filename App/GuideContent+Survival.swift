import Foundation

// Cold, heat, water, fire and shelter — the four things that decide whether a
// bad night becomes a fatal one. Order of priority in most situations:
// shelter, water, fire, then food a long way behind.
extension GuideContent {

    static let coldAndHeat: [Guide] = [

        Guide(id: "hypothermia",
              title: "Hypothermia",
              summary: "Losing core heat faster than you make it. It takes judgement before it takes life — the person usually denies there is a problem.",
              steps: [
                "Early signs: shivering, clumsy hands, stumbling, slurred speech, withdrawal, bad decisions. Violent shivering that then stops is a bad sign, not improvement.",
                "Get out of the wind and wet. Shelter matters more than anything else you can do.",
                "Swap wet clothing for dry. Wet clothing strips heat many times faster than air does.",
                "Insulate from the ground. This is the step people skip, and the ground drains heat relentlessly.",
                "Cover the head and neck — a lot of heat leaves there.",
                "If alert and able to swallow, give warm sweet drinks. Sugar is fuel for making heat.",
                "Add gentle heat to the chest, armpits and groin: another body, warm bottles, heat packs wrapped in cloth.",
                "Handle a severely hypothermic person very gently and keep them horizontal. Rough handling can stop the heart."
              ],
              warnings: [
                "Do not rub or massage the limbs. It drives cold blood to the core and can be fatal.",
                "No alcohol. It feels warming and accelerates heat loss.",
                "Severe hypothermia can look like death. Someone cold and apparently lifeless may still be saveable.",
                "No hot baths and no fire against the skin — rewarm the core, slowly."
              ],
              keywords: ["cold", "freezing", "shivering", "exposure", "core temperature", "warm up", "chilled"]),

        Guide(id: "frostbite",
              title: "Frostbite",
              summary: "Frozen tissue. Rewarm it once, properly, and never let it refreeze.",
              steps: [
                "Look for skin that is white, grey or waxy, hard to the touch, and numb.",
                "Get into shelter and treat hypothermia first — the core comes before the fingers.",
                "Remove anything constricting and any wet clothing from the area.",
                "Rewarm in warm water, comfortable to your own elbow, for 20–40 minutes until the tissue softens and colour returns.",
                "With no warm water, use skin-to-skin contact — armpit, stomach, or a companion's.",
                "Pad between affected fingers and toes afterwards, cover loosely, and keep them raised.",
                "Expect severe pain as it rewarms. That is normal and a sign it is working.",
                "Frostnip — skin white and numb but still soft — rewarms quickly and fully. Treat it immediately and it causes no lasting harm."
              ],
              warnings: [
                "Do not rewarm if there is any chance of refreezing before safety. Refreezing destroys tissue that would otherwise survive. Walking out on frozen feet is better than thawing and refreezing them.",
                "Never rub frostbite, and never use snow on it.",
                "No direct heat — no fire, stove, exhaust or heater. Numb tissue burns without you feeling it.",
                "Do not burst blisters, and do not walk on thawed feet."
              ],
              keywords: ["frozen", "fingers", "toes", "frostnip", "white skin", "numb", "rewarming"]),

        Guide(id: "trench-foot",
              title: "Trench Foot",
              summary: "Damage from being wet and cold for days without freezing. It disables people who never saw frost.",
              steps: [
                "Look for feet that are pale, wrinkled, cold, numb or painful after prolonged damp — it needs no ice, just hours of wet.",
                "Get the feet dry and keep them dry. This is the entire treatment.",
                "Remove boots and wet socks, dry the feet thoroughly, and air them.",
                "Rewarm gently and raise them. Do not plunge them in hot water.",
                "Put on dry socks. Dry a spare pair against your body while you wear the other.",
                "Do not walk on badly affected feet if you have any choice.",
                "Expect intense pain and swelling as they recover, sometimes for weeks.",
                "Prevention is everything: dry socks daily, feet aired at every stop, and boots loosened when resting."
              ],
              warnings: [
                "Do not rub the feet or apply direct heat.",
                "Do not pop blisters that form.",
                "Severe cases can lead to tissue loss. Do not dismiss numb wet feet as inconvenience."
              ],
              keywords: ["immersion foot", "wet feet", "damp", "socks", "boots", "feet cold"]),

        Guide(id: "snow-blindness",
              title: "Snow Blindness",
              summary: "Sunburn of the eye surface from reflected ultraviolet light. It arrives hours after the damage is done.",
              steps: [
                "Symptoms appear 6–12 hours after exposure: gritty painful eyes, watering, redness, and intolerance of light.",
                "Get into darkness or cover the eyes with a cool damp cloth.",
                "Rest the eyes completely. No reading, no screens, no bright light.",
                "Cool compresses help the pain. So does paracetamol.",
                "It normally resolves in a day or two without lasting damage.",
                "Prevention: wear proper dark glasses or goggles on snow, water, sand or at altitude, even in overcast conditions.",
                "Improvise goggles if you lose yours — cut narrow horizontal slits in cloth, bark, card or tape worn across the eyes.",
                "Blacken the skin under the eyes with charcoal to cut reflected glare."
              ],
              warnings: [
                "Do not rub the eyes. It makes the damage worse.",
                "Overcast days are not safe. Cloud passes plenty of ultraviolet and snow reflects it upward.",
                "Someone snow blind cannot navigate. Treat it as a group emergency."
              ],
              keywords: ["eyes", "glare", "uv", "goggles", "sunglasses", "snow", "photokeratitis"]),

        Guide(id: "heatstroke",
              title: "Heat Illness",
              summary: "Heat exhaustion becomes heatstroke, and heatstroke kills. Cooling is the treatment.",
              steps: [
                "Heat exhaustion: heavy sweating, headache, nausea, cramps, dizziness, weakness. Heatstroke adds confusion, hot skin that may be dry, and collapse.",
                "Get them into shade immediately, or make shade.",
                "Remove excess clothing.",
                "Cool aggressively: douse with water, fan them, put wet cloth on the neck, armpits and groin. Immersion in cool water is the fastest method if available.",
                "If alert and not vomiting, give small frequent sips of water with a little salt.",
                "Keep cooling until they are lucid and the skin is cool to touch.",
                "Heatstroke with confusion or unconsciousness is a true emergency — cool and get help at the same time, not one after the other.",
                "Afterwards, rest in shade. Do not resume activity the same day."
              ],
              warnings: [
                "Confusion means heatstroke, not exhaustion. Do not wait to see if it passes.",
                "Do not give salt tablets — they irritate the stomach and cause vomiting.",
                "No alcohol or caffeine.",
                "Someone who has had heatstroke is vulnerable to it again for weeks."
              ],
              keywords: ["heat", "hot", "sunstroke", "exhaustion", "cramps", "overheating", "cooling"])
    ]

    static let water: [Guide] = [

        Guide(id: "finding-water",
              title: "Finding Water",
              summary: "You have roughly three days without water, and far less when it is hot or you are working hard.",
              steps: [
                "Go downhill. Water collects in valleys, at the base of cliffs, and on the outside bends of dry riverbeds.",
                "Follow animal tracks downhill, and watch where birds converge at dawn and dusk — especially seed-eating birds.",
                "Look for green vegetation in otherwise dry ground. It marks water near the surface.",
                "Dig at the lowest point of a dry streambed, on the outside of a bend. Wait for seepage to collect, then let the silt settle.",
                "Collect dew before sunrise by dragging cloth through grass and wringing it out. A surprising volume is available this way.",
                "Collect rain with any sheet, tarp or jacket funnelled into a container. Rain is the cleanest water you will find.",
                "In snow country, melt snow before drinking. Eating snow costs more heat than the water is worth.",
                "Follow drainage lines, and if you reach a stream, drink and fill everything before moving on."
              ],
              warnings: [
                "Never drink seawater, urine or blood. All three cost more water than they give.",
                "Clear water is not clean water. Treat everything you can.",
                "Ration sweat, not water: work in the cool, rest in the heat, and drink what you need.",
                "Avoid water near mines, industry, farmland runoff or dead animals entirely."
              ],
              keywords: ["thirst", "spring", "stream", "dew", "rain", "snow", "drinking", "seepage", "riverbed"]),

        Guide(id: "purify-water",
              title: "Making Water Safe",
              summary: "Untreated water carries organisms that cause the diarrhoea that dehydrates you faster than the thirst you were solving.",
              steps: [
                "Let cloudy water stand until silt settles, then pour off the clear water. Strain through cloth to remove the rest.",
                "Boiling is the most reliable method: a rolling boil for one minute, or three minutes above about 2,000 m.",
                "Purification tablets or drops: follow their instructions exactly and wait the full contact time, longer if the water is cold or cloudy.",
                "Unscented household bleach in an emergency: two drops of 5% bleach per litre, stirred, left thirty minutes. It should smell faintly of chlorine; if not, repeat once and wait again.",
                "A filter removes organisms and sediment but not viruses or chemicals. Boiling or chemicals on top is safer.",
                "Solar disinfection: clear plastic bottles, filled with clear water, laid in strong direct sun for at least six hours, or two full days if overcast.",
                "Let treated water stand uncovered or pour it between containers to improve the taste.",
                "Keep treated and untreated containers clearly separate and never let them touch."
              ],
              warnings: [
                "Boiling removes neither chemical pollution nor salt.",
                "Improvised charcoal filters improve taste, not safety. Do not rely on one.",
                "If you must drink untreated water to survive, drink it — dehydration kills faster than most pathogens.",
                "Never assume mountain streams are clean. Animals use them upstream of you."
              ],
              keywords: ["boil", "purify", "filter", "treat", "bleach", "tablets", "giardia", "contaminated", "sterilise", "sodis"]),

        Guide(id: "water-plants",
              title: "Water from Plants & Air",
              summary: "Slow methods that keep you alive when there is no surface water at all.",
              steps: [
                "Transpiration bag: tie a clear plastic bag tightly over a leafy branch of a non-poisonous tree, with a corner hanging low. Water condenses and collects there through the day.",
                "Use several bags at once. Each yields only a cup or so, but they work while you do other things.",
                "Solar still: dig a pit, put a container in the centre, line the pit with green vegetation, cover with plastic sealed at the edges with soil, and weight a small stone in the centre over the container.",
                "Condensation runs down the underside of the plastic and drips into the container. Yield is modest but it purifies as it goes.",
                "Add urine or undrinkable water to the vegetation in the pit — the still distils it clean.",
                "Many thick-stemmed vines yield drinkable sap. Cut a high notch first, then cut the vine low and let it drip into a container.",
                "Green bamboo sections and some cacti hold water, but identification matters.",
                "Collect in the cool of early morning, and keep everything shaded once collected."
              ],
              warnings: [
                "Do not use plants with milky sap for a transpiration bag — the water may be toxic.",
                "Sap that is milky, bitter or soapy should be discarded.",
                "Never rely on a solar still as your only plan. It yields less than you lose digging it.",
                "Do not drink from an unidentified cactus. Several cause vomiting, which costs more water than they give."
              ],
              keywords: ["transpiration", "solar still", "condensation", "vine", "sap", "desert", "bamboo", "cactus"])
    ]

    static let fire: [Guide] = [

        Guide(id: "fire-building",
              title: "Building a Fire",
              summary: "Fire gives warmth, dry clothes, safe water, cooked food, signal and morale. Prepare completely before you strike a spark.",
              steps: [
                "Gather everything first, in three sizes: tinder that catches a spark, kindling about the width of a pencil, and fuel about the width of your wrist. Collect three times what you think you need.",
                "Clear a patch down to bare earth or stone, out of the wind. Build on a platform of dry sticks if the ground is wet or snowy.",
                "Find dry tinder: dead grass, inner bark fibre, pine resin, seed down, wood shavings, birch bark. Dead branches still attached to a tree are drier than anything on the ground.",
                "Build a loose tepee of kindling over a nest of tinder, leaving a gap on the windward side to feed air and your flame.",
                "Light the tinder low and on the upwind side, shielding the flame with your body.",
                "Feed kindling gradually as it catches. Rushing to large fuel is what kills most fires.",
                "Once established, lay fuel in a criss-cross that keeps air moving through it.",
                "Keep a reserve of dry fuel under cover for the night and for restarting in the morning."
              ],
              warnings: [
                "Never light a fire inside a sealed shelter, tent or vehicle. Carbon monoxide has no smell and kills while you sleep.",
                "Clear flammable material well back, and never build under snow-laden or dead branches.",
                "Wet or porous rock can crack and throw fragments when heated.",
                "Put it out completely with water or soil. Embers travel and reignite."
              ],
              keywords: ["tinder", "kindling", "matches", "lighter", "spark", "warmth", "flame", "ignite", "firewood"]),

        Guide(id: "fire-no-matches",
              title: "Fire Without Matches",
              summary: "Every method needs perfect tinder. Prepare the tinder first and the spark becomes the easy part.",
              steps: [
                "Make the finest tinder you can: shred bark, grass or cloth until it is almost fluff. A spark will not catch on anything coarse.",
                "Ferrocerium rod: hold it against the tinder and scrape hard and fast with a sharp edge at a steep angle. Sparks are extremely hot and this works when wet.",
                "Lens: a magnifying glass, spectacle lens, camera lens, or even a clear bottle filled with water focuses sun onto a tiny bright point. Hold it steady until it smokes, then blow gently.",
                "Battery and steel wool: rub fine steel wool across both terminals of any battery. It ignites instantly, so have tinder ready.",
                "Flint and hard steel: strike a glancing blow to throw sparks into a tinder nest. Char cloth catches these far better than raw fibre.",
                "Bow drill: a hardwood spindle spun fast in a softwood baseboard, with a notch for the ember to fall into and bark beneath to catch it. It is genuinely hard and takes practice.",
                "When you get an ember, transfer it carefully into the tinder nest and breathe on it steadily — long gentle breaths, not short puffs.",
                "Build the kindling up the instant you have flame. The first thirty seconds decide it."
              ],
              warnings: [
                "A lens needs direct sun. It is useless in cloud, so do not rely on it alone.",
                "Lithium batteries can vent or catch fire violently when shorted. Keep your face clear.",
                "Friction methods on damp wood will not work no matter how hard you try. Find dry heartwood by splitting a dead branch.",
                "Never waste your last match on unprepared tinder."
              ],
              keywords: ["ferro rod", "flint", "steel", "bow drill", "friction", "lens", "magnifying", "battery", "char cloth", "ember"]),

        Guide(id: "fire-wet",
              title: "Fire in Wet or Snow",
              summary: "Rain does not make fire impossible, it makes preparation non-negotiable. Dry wood exists inside wet wood.",
              steps: [
                "Split dead branches. The outside may be soaked but the heartwood inside is usually dry — that is your kindling.",
                "Take standing dead branches from trees rather than anything off the ground. Ground wood holds water for days.",
                "Look under overhangs, at the base of dense conifers, and in hollow stumps for dry material.",
                "Build a platform of thumb-thick sticks to raise the fire off wet ground or snow, or it will drown itself as it melts in.",
                "Make a reflector or windbreak from logs, rock or a propped sheet to hold heat in and rain off.",
                "Shave feather sticks: shallow curls cut into a dry split stick, left attached. They catch far better than whole wood.",
                "Resin-rich pine knots, birch bark and fatwood burn even when damp. Collect them whenever you see them.",
                "Once lit, stack damp wood around the edge of the fire to dry for later. Keep a drying rotation going."
              ],
              warnings: [
                "A fire built directly on snow sinks, floods and dies. Always use a platform.",
                "Do not build under snow-laden branches — the first heat drops the load on your fire.",
                "Keep your tinder dry on your body, not in your pack.",
                "A damp fire smokes heavily. Position yourself and your shelter upwind."
              ],
              keywords: ["rain", "damp", "wet wood", "feather stick", "fatwood", "platform", "snow", "reflector", "heartwood"]),

        Guide(id: "fire-overnight",
              title: "Keeping a Fire Overnight",
              summary: "Relighting at 3am in the cold is miserable. A banked fire survives until morning with little attention.",
              steps: [
                "Build the fire down to a solid bed of coals before you settle. Coals hold heat far longer than flames.",
                "Lay two or three large logs close together across the coals. They will burn slowly against each other.",
                "Bank it: push ash over the edges of the coal bed to insulate it and slow the airflow.",
                "A long-log fire — two big logs laid parallel with coals between — burns for hours with no attention.",
                "Build a reflector wall of logs or stone on the far side to throw heat back towards your shelter.",
                "Sleep between the fire and the reflector, with insulation beneath you.",
                "Keep your next morning's tinder and kindling dry, under cover, within arm's reach of where you sleep.",
                "In the morning, rake the ash off the coals, add fine kindling and blow. A well-banked fire relights in seconds."
              ],
              warnings: [
                "Never sleep so close that a shifting log or spark can reach you or your insulation. Synthetic fabrics melt.",
                "Never bring a fire or stove into a closed shelter for warmth. Carbon monoxide kills silently.",
                "Clear the ground around a banked fire — it can creep through leaf litter and roots.",
                "Do not leave a fire unattended in dry country, banked or otherwise."
              ],
              keywords: ["banking", "coals", "embers", "overnight", "long log", "reflector", "relight", "night"])
    ]

    static let shelter: [Guide] = [

        Guide(id: "shelter-basics",
              title: "Making Shelter",
              summary: "Exposure kills faster than hunger or thirst. In wind and wet, shelter is the first job, before water and before fire.",
              steps: [
                "Choose the site before you build: out of the wind, off the valley floor where cold air pools, away from dead trees, loose rock, and flood channels.",
                "Small is warm. Build it barely bigger than your body — a large shelter is a cold one.",
                "Insulate underneath first, and thickly. Most of your heat is lost into the ground and this is the step people skip.",
                "Make a frame: a fallen trunk, a ridge pole between two rocks, or branches leant against a bank.",
                "Layer debris over the frame from the bottom upwards so it sheds water like roof tiles. Aim for about an arm's depth for a cold night.",
                "Keep the entrance small, facing away from the wind, and block it with your pack once you are inside.",
                "Add a reflector and a small fire outside the entrance if you can do it safely.",
                "Test it before dark, while you can still fix it. Lie down inside and find the draughts and the lumps."
              ],
              warnings: [
                "Never dig into a slope that could avalanche, or shelter in a gully that could channel water, rock or snow.",
                "Do not sleep directly on bare ground, ever.",
                "Sweating while you build will chill you afterwards. Strip a layer and work slower.",
                "Do not build so far from water and firewood that using them costs you the heat you saved."
              ],
              keywords: ["lean-to", "debris hut", "bivouac", "tarp", "exposure", "camp", "insulation", "site selection"]),

        Guide(id: "shelter-snow",
              title: "Snow Shelters",
              summary: "Snow is an excellent insulator. A snow shelter holds near freezing however cold it gets outside, which can be a thirty-degree improvement.",
              steps: [
                "Quickest option is a snow trench: dig a body-width slot, roof it with branches, skis or blocks, and cover with snow.",
                "A tree well — the hollow around the trunk of a large conifer — is often ready-made and sheltered from above.",
                "For a quinzee, pile snow into a mound, let it settle and harden for 1–2 hours, then hollow it out from a low entrance.",
                "Keep the sleeping platform higher than the entrance. Cold air sinks and drains out of the doorway.",
                "Make the roof domed, not flat, and at least 30 cm thick. Smooth the inside so meltwater runs down the walls instead of dripping.",
                "Punch a ventilation hole through the roof with a stick and keep it clear. Leave the stick in it.",
                "Insulate the sleeping platform heavily with branches, a mat or a pack — snow conducts heat out of you fast.",
                "Mark the entrance clearly from outside and keep a digging tool inside with you."
              ],
              warnings: [
                "Always leave a ventilation hole, and check it has not drifted over. Suffocation is the real risk, not cold.",
                "Never use a stove or candle inside without generous ventilation — carbon monoxide builds quickly in snow.",
                "Do not build on an avalanche slope or beneath a cornice.",
                "A collapsing quinzee can trap you. Let the snow set properly and keep the walls thick."
              ],
              keywords: ["quinzee", "igloo", "snow cave", "snow trench", "tree well", "winter", "ventilation", "drift"]),

        Guide(id: "shelter-desert",
              title: "Desert Shelter",
              summary: "In the desert, shade is the shelter, and the ground is the enemy. Air a foot above the sand can be far cooler than the surface.",
              steps: [
                "Rest in the heat and move in the cool — dawn, dusk and night. This saves more water than anything else you can do.",
                "Use natural shade: an overhang, a boulder's north side, a dry wash bank. Check for snakes and scorpions first.",
                "Rig a double-layer sunshade with any sheet, with a gap of 20–30 cm between layers. The air gap matters more than the fabric.",
                "Raise your sitting or sleeping surface off the hot sand if possible, or dig down 20 cm to reach cooler ground to lie on.",
                "Stay clothed and covered. Loose, light, full-length clothing slows sweat loss far better than bare skin.",
                "Cover your head and the back of your neck at all times.",
                "Do not dig unnecessarily. Digging in heat costs water you cannot replace.",
                "Expect cold nights. Desert temperatures swing enormously, so keep insulation for after dark."
              ],
              warnings: [
                "Never camp in a dry wash or canyon floor. Flash floods arrive from storms you cannot see.",
                "Do not lie directly on sun-heated sand or rock.",
                "Do not ration water while sitting on a supply. Drink what you need and find more.",
                "Avoid alcohol and heavy food — both demand water to process."
              ],
              keywords: ["desert", "shade", "sun", "heat", "sand", "wash", "tarp", "hot", "arid"]),

        Guide(id: "shelter-vehicle",
              title: "Stranded with a Vehicle",
              summary: "The vehicle is shelter, signal and supply cache. Leaving it on foot is what kills most people in this situation.",
              steps: [
                "Stay with the vehicle. It is vastly easier to spot from the air than a person, and it holds your supplies.",
                "Make it visible: raise the bonnet, tie bright cloth to the antenna, and lay out contrasting material on the ground nearby.",
                "Insulate inside. Floor mats, seat covers, upholstery and paper all work. The metal shell conducts heat away fast.",
                "Run the engine for heat only in short bursts — ten minutes an hour — and only with the exhaust pipe checked clear of snow or mud.",
                "Crack a window on the downwind side whenever the engine runs.",
                "Move about inside periodically to keep circulation going, and huddle together if there are several of you.",
                "Inventory everything: water, food, fuel, fluids, tools, and anything that burns or signals. Ration from the start.",
                "Only walk out if you are certain of the distance and direction, you are fit for it, and nobody will search here. Leave a written note of your route and the time you left."
              ],
              warnings: [
                "Carbon monoxide from a blocked exhaust kills quickly and without warning. Check it every time before running the engine.",
                "Do not burn anything inside a closed vehicle.",
                "Do not drain the battery on music or lights — you need it for starting and for headlight signals.",
                "Never set out on foot in a whiteout, a sandstorm or at night."
              ],
              keywords: ["car", "truck", "stranded", "broken down", "snowbound", "exhaust", "carbon monoxide", "stay put", "vehicle"])
    ]
}
