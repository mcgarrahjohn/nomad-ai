import Foundation

// Guidance taken from published US Government sources, which are not subject to
// copyright (17 USC 105) and can be used and cited directly.
//
// THIS FILE IS DIFFERENT FROM THE OTHERS. Everything here was retrieved from
// the named source and kept close to its original wording, including the parts
// in quotation marks, which are verbatim. Every article carries a `source`, and
// the app shows it under the title. Nothing in this file was written from
// general knowledge — if a line isn't in the source, it doesn't belong here.
//
// Where these contradict the app's own articles, THESE WIN. One contradiction
// already found: the NWS no longer recommends the "lightning crouch", which our
// own lightning article still described.
extension GuideContent {

    static let official: [Guide] = [

        Guide(id: "src-lightning",
              title: "Lightning Safety",
              summary: "\"NO PLACE outside is safe when thunderstorms are in the area!!\"",
              steps: [
                "\"If you hear thunder, lightning is close enough to strike you.\"",
                "When you hear thunder, move immediately to a substantial building with electricity or plumbing, or to an enclosed, metal-topped vehicle with the windows up.",
                "\"Stay in safe shelter at least 30 minutes after you hear the last sound of thunder.\"",
                "Indoors: \"Stay off corded phones, computers and other electrical equipment that put you in direct contact with electricity.\"",
                "Indoors: \"Avoid plumbing, including sinks, baths and faucets.\"",
                "Indoors: \"Stay away from windows and doors, and stay off porches.\"",
                "Indoors: \"Do not lie on concrete floors, and do not lean against concrete walls.\"",
                "Caught outside with no shelter nearby: \"Immediately get off elevated areas such as hills, mountain ridges or peaks.\"",
                "\"Immediately get out and away from ponds, lakes and other bodies of water.\"",
                "\"Stay away from objects that conduct electricity (barbed wire fences, power lines, windmills, etc.)\""
              ],
              warnings: [
                "\"Never lie flat on the ground.\"",
                "\"Never shelter under an isolated tree.\"",
                "\"Never use a cliff or rocky overhang for shelter.\"",
                "The crouching position once taught as a last resort is no longer recommended by the National Weather Service. There is no safe position outdoors — keep moving toward shelter."
              ],
              keywords: ["lightning", "thunder", "storm", "strike", "shelter", "30 minutes", "nws"],
              source: "National Weather Service — Lightning Safety Tips"),

        Guide(id: "src-earthquake",
              title: "Earthquakes",
              summary: "\"If an earthquake happens, protect yourself right away.\" Drop, Cover, Hold On.",
              steps: [
                "Drop: \"Drop where you are onto hands and knees.\"",
                "Cover: \"Cover your head and neck with one arm and hand.\" If a sturdy table or desk is nearby, crawl under it. Otherwise crawl next to an interior wall away from windows, and stay on your knees.",
                "Hold On: \"Hold until the shaking stops.\" If under shelter, hold on with one hand and move with it. If not, hold your head and neck with both arms.",
                "Inside: \"If you are inside, stay and do not run outside.\" Avoid doorways.",
                "In bed: \"turn face down and cover your head and neck with a pillow.\"",
                "In a car: \"pull over and stop. Set your parking brake.\"",
                "Outside: \"Move to an open area away from buildings, trees, streetlights and power lines.\"",
                "Using a wheelchair or walker: lock the wheels if applicable, then cover your head and neck and hold on until the shaking stops.",
                "Afterwards: \"Expect aftershocks to follow the main shock.\" Be ready to drop, cover and hold on again.",
                "If trapped: \"send a text or bang on a pipe or wall.\" Use a whistle rather than shouting, and cover your mouth with a shirt."
              ],
              warnings: [
                "\"Do not enter damaged buildings.\"",
                "\"There can be serious hazards after an earthquake\" — building damage, gas or water leaks, and downed power lines.",
                "\"Do not try to remove heavy debris by yourself.\"",
                "\"Children should not take part in disaster cleanup work.\""
              ],
              keywords: ["earthquake", "drop cover hold on", "aftershock", "quake", "trapped", "fema"],
              source: "Ready.gov (FEMA) — Earthquakes"),

        Guide(id: "src-flood",
              title: "Floods",
              summary: "\"Turn Around. Don't Drown!\" Most flood deaths happen in vehicles.",
              steps: [
                "If you are under a flood warning, find shelter immediately.",
                "\"Do not walk, swim or drive through flood waters.\"",
                "\"Just six inches of moving water can knock you down, and one foot of moving water can sweep your vehicle away.\"",
                "\"Stay off bridges over fast-moving water\" — fast-moving water can wash bridges away without warning.",
                "Evacuate immediately if told to. \"Never drive around barricades.\"",
                "\"Stay inside your car if it is trapped in rapidly moving water.\"",
                "If trapped in a building, go to its highest level.",
                "Afterwards, return home only when authorities say it is safe, and \"avoid driving except in emergencies.\"",
                "\"Avoid wading in floodwater, which can be contaminated and contain dangerous debris.\""
              ],
              warnings: [
                "\"Do not climb into a closed attic to avoid getting trapped by rising floodwater.\"",
                "\"Underground or downed power lines can electrically charge the water.\"",
                "\"Use a generator or other gasoline-powered machinery ONLY outdoors and away from windows.\""
              ],
              keywords: ["flood", "flash flood", "turn around dont drown", "floodwater", "driving", "fema"],
              source: "Ready.gov (FEMA) — Floods"),

        Guide(id: "src-winter",
              title: "Winter Storms",
              summary: "\"IF YOU ARE UNDER A WINTER STORM WARNING, FIND SHELTER RIGHT AWAY.\"",
              steps: [
                "Stay off roads if possible. If you're trapped in your car, stay inside.",
                "Limit time outdoors and dress in layers. Watch for frostbite and hypothermia.",
                "Avoid overexertion when shovelling snow or walking in it, to reduce heart attack risk.",
                "Frostbite — watch for numbness and white or grayish-yellow, firm or waxy skin. Move to a warm room, soak in warm water, and use body heat to warm up.",
                "Hypothermia — watch for shivering, exhaustion, confusion, slurred speech or drowsiness. \"A temperature below 95 degrees is an emergency.\" Move to a warm room, warm the chest, neck, head and groin first, and keep wrapped in dry blankets.",
                "Prepare beforehand: \"Prepare your home to keep out the cold with insulation, caulking and weather stripping.\"",
                "Stock supplies to stay home several days without power, including medication and pet needs.",
                "Build a car kit with jumper cables, sand, a flashlight, warm clothes, blankets, bottled water and non-perishable snacks. Keep the gas tank full."
              ],
              warnings: [
                "\"Only use generators and grills outdoors and away from windows and never heat your home with a gas stovetop or oven.\"",
                "Operate generators outdoors, at least 20 feet from windows, doors and attached garages.",
                "\"Install working carbon monoxide detectors on every level of your home.\"",
                "For frostbite: \"Do not massage or use a heating pad.\""
              ],
              keywords: ["winter", "snow", "blizzard", "frostbite", "hypothermia", "generator", "fema"],
              source: "Ready.gov (FEMA) — Winter Weather")
    ]
}
