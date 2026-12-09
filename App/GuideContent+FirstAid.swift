import Foundation

// First aid. THESE ARTICLES NEED REVIEW BY A QUALIFIED SOURCE BEFORE SHIPPING.
// Guidance in this area genuinely changes; being confidently wrong here can
// hurt someone. See the provenance note in GuideLibrary.swift.
extension GuideContent {
    static let firstAid: [Guide] = [

        Guide(id: "assess",
              title: "First Thing to Do",
              summary: "Before you treat anything, make sure you are not about to become the second casualty.",
              steps: [
                "Stop and look at the scene. Rockfall, traffic, fire, deep water, live wires, unstable snow — if it hurt them it can hurt you.",
                "Make it safe or move the casualty, but only move them if staying is more dangerous than moving.",
                "Check for a response. Shout and squeeze a shoulder.",
                "If unresponsive, check breathing: look at the chest, listen, feel for air for up to ten seconds. Gasping is not breathing.",
                "Not breathing: start CPR. Breathing but unresponsive: put them in the recovery position.",
                "Then find and stop any serious bleeding.",
                "Then keep them warm and watch for shock. Insulate underneath as well as over.",
                "Only then deal with lesser injuries — fractures, burns, wounds."
              ],
              warnings: [
                "Never put yourself in the water, the fire or the rockfall. A second casualty halves everyone's chance.",
                "Do not move someone with a suspected spinal injury unless their life depends on it."
              ],
              keywords: ["primary survey", "abc", "assessment", "scene safety", "what to do first", "triage", "priorities"]),

        Guide(id: "bleeding",
              title: "Severe Bleeding",
              summary: "Heavy blood loss can kill in minutes. Stopping it comes before everything else except your own safety.",
              steps: [
                "Press hard directly on the wound with the cleanest cloth you have. Your bare hand is better than waiting to find something clean.",
                "Keep pressing without stopping for at least ten minutes. Do not lift the cloth to check — that restarts the bleeding.",
                "If blood soaks through, add more cloth on top. Never remove what is already there.",
                "Raise the wound above the level of the heart if you can do it without easing the pressure.",
                "If blood is bright red and spurting from an arm or leg and pressure is not holding it, apply a tourniquet 5–8 cm above the wound, never over a joint. Tighten until the bleeding actually stops.",
                "Write the time the tourniquet went on somewhere you cannot lose it — the casualty's forehead works. Once on, leave it on.",
                "For a wound you cannot press, such as a deep junction at the groin or armpit, pack it tightly with cloth pushed right into the wound, then press on top.",
                "Lay them down, keep them warm, and treat for shock. Blood loss causes it."
              ],
              warnings: [
                "No tourniquet on the neck, chest or abdomen — press instead.",
                "A tourniquet tight enough to work hurts a great deal. Pain is not a reason to loosen it.",
                "Never loosen or 'release' a tourniquet to let blood through.",
                "Do not remove an impaled object. Pad around it and leave it in place."
              ],
              keywords: ["blood", "haemorrhage", "hemorrhage", "tourniquet", "wound", "cut", "artery", "pressure", "packing"]),

        Guide(id: "cpr",
              title: "CPR",
              summary: "For someone unresponsive and not breathing normally. Compressions keep blood moving to the brain until help arrives.",
              steps: [
                "Confirm it: no response to shouting and shaking, and no normal breathing. Occasional gasps do not count.",
                "Send someone for help. Alone with any signal, put the phone on speaker and call while you work.",
                "Lay them flat on their back on a firm surface.",
                "Heel of one hand in the centre of the chest, between the nipples. Other hand on top, fingers interlocked, arms straight, shoulders over your hands.",
                "Press straight down hard and fast: about 5–6 cm deep, about twice a second.",
                "Let the chest come fully back up between presses without lifting your hands off.",
                "Keep going. Swap with someone every two minutes if you can — effective compressions exhaust people faster than they expect.",
                "If you are trained and willing, add two rescue breaths every thirty compressions. If not, compressions alone are still worth doing.",
                "Stop only if they wake and breathe normally, help takes over, or you physically cannot continue."
              ],
              warnings: [
                "Agonal gasping is not breathing. If unsure, start compressions.",
                "Broken ribs are a known cost of effective CPR and not a reason to stop.",
                "Imperfect compressions beat no compressions by an enormous margin.",
                "Do not stop to repeatedly re-check for a pulse."
              ],
              keywords: ["resuscitation", "compressions", "heart", "cardiac", "arrest", "not breathing", "unresponsive", "pulse", "rescue breaths"]),

        Guide(id: "choking",
              title: "Choking",
              summary: "A blocked airway kills in minutes. If they cannot cough, speak or breathe, act now.",
              steps: [
                "Ask if they are choking. If they can cough forcefully or speak, let them keep coughing and do not interfere.",
                "If they cannot cough, speak or breathe: lean them well forward and give five sharp blows between the shoulder blades with the heel of your hand.",
                "If that fails, stand behind them, make a fist just above the navel, grasp it with your other hand, and pull sharply inwards and upwards. Five times.",
                "Alternate five back blows and five abdominal thrusts until it clears.",
                "For a pregnant or very large person, do chest thrusts instead — fist on the breastbone, pull straight back.",
                "If they go unconscious, lower them carefully to the ground and start CPR.",
                "Anyone who received abdominal thrusts should be checked by a medic afterwards even if they seem fine."
              ],
              warnings: [
                "No abdominal thrusts on an infant — back blows and chest thrusts only.",
                "Do not reach blindly into the mouth. You can drive the object deeper.",
                "The silent choking person is the emergency. A loudly coughing one is clearing it themselves."
              ],
              keywords: ["airway", "heimlich", "blocked", "obstruction", "swallowed", "throat", "suffocating", "abdominal thrusts"]),

        Guide(id: "anaphylaxis",
              title: "Severe Allergic Reaction",
              summary: "Anaphylaxis closes the airway and drops blood pressure within minutes. Adrenaline is the only real treatment.",
              steps: [
                "Suspect it with swelling of the lips, tongue or throat, a spreading rash or hives, wheeze, a tight throat, or sudden collapse after a sting, bite, food or drug.",
                "Use their adrenaline auto-injector immediately. Firmly into the outer mid-thigh, through clothing if necessary, and hold it in place as its instructions say.",
                "Get help moving the moment the injector is in.",
                "Lay them flat with legs raised. If they are struggling to breathe, let them sit up instead. If vomiting, put them on their side.",
                "If there is no improvement after five minutes and a second injector is available, give it in the other thigh.",
                "Remove the trigger if you can do it safely — scrape a bee sting out sideways rather than squeezing it.",
                "Keep them still. Standing or walking after adrenaline can cause sudden collapse.",
                "Stay with them. Anaphylaxis can return hours later even after it appears to resolve."
              ],
              warnings: [
                "Do not stand them up or walk them anywhere, even if they feel better.",
                "Antihistamine tablets are far too slow for anaphylaxis. They are not a substitute for adrenaline.",
                "Never delay adrenaline to see whether it gets worse."
              ],
              keywords: ["allergy", "allergic", "epipen", "adrenaline", "epinephrine", "sting", "swelling", "hives", "wasp", "bee", "peanut"]),

        Guide(id: "shock",
              title: "Shock",
              summary: "Circulation failing after blood loss, burns or serious injury. It kills people whose original injury would not have.",
              steps: [
                "Look for pale, cold, clammy skin, fast shallow breathing, a fast weak pulse, restlessness, confusion, thirst or yawning.",
                "Treat the cause first. Stop the bleeding.",
                "Lay them down and raise the legs about 30 cm if their injuries allow.",
                "Keep them warm, with insulation underneath as well as over — the ground steals more heat than the air.",
                "Loosen tight clothing at the neck, chest and waist.",
                "Reassure them and keep them still. Fear and movement both make shock worse.",
                "Do not give food or drink even if they beg. Moisten their lips instead.",
                "Keep checking breathing and responsiveness. Be ready to start CPR."
              ],
              warnings: [
                "Someone in shock can seem stable then deteriorate very fast. Keep watching.",
                "Do not raise the legs with a suspected spinal, head, chest or leg fracture.",
                "No alcohol, and no cigarettes.",
                "Do not warm them with direct heat such as a fire or hot water bottle against skin."
              ],
              keywords: ["circulatory", "pale", "clammy", "collapse", "blood pressure", "fainting", "shocky"]),

        Guide(id: "unconscious",
              title: "Unconscious but Breathing",
              summary: "An unconscious person on their back can drown in their own tongue or vomit. The recovery position keeps the airway open.",
              steps: [
                "Confirm they are breathing normally. If not, start CPR instead.",
                "Kneel beside them. Place the near arm out at a right angle, elbow bent, palm up.",
                "Bring the far arm across the chest and hold the back of that hand against their near cheek.",
                "Pull the far knee up, then use it as a lever to roll them towards you onto their side.",
                "Tilt the head gently back and down so fluid drains from the mouth.",
                "Adjust the upper leg so hip and knee are bent at right angles, stopping them rolling further.",
                "Check breathing every minute and stay with them.",
                "If they must stay like this a long while, roll them onto the other side every thirty minutes."
              ],
              warnings: [
                "Never leave an unconscious person on their back unattended.",
                "With a suspected spinal injury, keep the head, neck and spine in line as you roll, and get help to do it if you can.",
                "Nothing by mouth — no water, no food, no tablets."
              ],
              keywords: ["recovery position", "passed out", "collapsed", "fainted", "airway", "coma", "unresponsive breathing"]),

        Guide(id: "head-injury",
              title: "Head Injury",
              summary: "The danger is bleeding or swelling inside the skull, which can take hours to show. Watch, don't dismiss.",
              steps: [
                "Sit them down and keep them still. Apply pressure to any scalp wound — scalps bleed heavily but it looks worse than it is.",
                "Note whether they lost consciousness at all, and for how long.",
                "Check what they remember. Repeated questions, confusion or memory gaps all matter.",
                "Cool the area with something cold wrapped in cloth, not directly on skin.",
                "Watch them for at least 24 hours and wake them periodically through the night.",
                "Get urgent help for: worsening drowsiness, repeated vomiting, a severe or growing headache, unequal pupils, fits, weakness on one side, slurred speech, or clear fluid or blood from the nose or ears.",
                "No alcohol, no driving, no strenuous activity until fully recovered.",
                "Suspect a neck injury alongside any significant head injury and handle accordingly."
              ],
              warnings: [
                "Do not give aspirin or ibuprofen — they thin the blood and can worsen bleeding inside the skull. Paracetamol is safer.",
                "'They seem fine' means nothing in the first hours. Deterioration is often delayed.",
                "Never leave someone with a head injury alone overnight."
              ],
              keywords: ["concussion", "skull", "knocked out", "brain", "hit head", "pupils", "headache"]),

        Guide(id: "spinal",
              title: "Suspected Spinal Injury",
              summary: "Moving a broken spine can cause permanent paralysis. The treatment is mostly not moving them.",
              steps: [
                "Suspect it after any fall from height, a diving accident, a vehicle crash, or a heavy blow to the head, neck or back.",
                "Signs include neck or back pain, tingling, numbness, weakness, loss of bladder control, or an odd position of the limbs.",
                "Tell them clearly not to move, and do not move them yourself.",
                "Kneel behind the head and hold it steady with both hands, keeping head, neck and spine in one line. Keep holding until help arrives.",
                "Keep them warm where they lie. Insulate underneath without rolling them if possible.",
                "Keep checking breathing and responsiveness.",
                "If they vomit or stop breathing you must move them — roll them as one rigid unit with as many helpers as you have, keeping the spine in line.",
                "If you must move them to save their life, that decision is correct. Paralysis is better than drowning."
              ],
              warnings: [
                "Do not take a helmet off unless you cannot otherwise maintain an airway.",
                "Do not let them 'just sit up and see how it feels'.",
                "Do not improvise a neck collar. Hands held steady are better."
              ],
              keywords: ["neck", "back injury", "paralysis", "vertebrae", "spine", "immobilise", "cervical"]),

        Guide(id: "chest-wound",
              title: "Chest & Abdominal Wounds",
              summary: "A hole in the chest can collapse a lung. Exposed abdominal organs must never be pushed back in.",
              steps: [
                "Chest wound: cover it immediately with your gloved hand or a plastic sheet to stop air being sucked in.",
                "Tape the covering on three sides only, leaving the bottom edge free so trapped air can escape as they breathe out.",
                "Sit them up, leaning towards the injured side, which helps the good lung work.",
                "Watch for worsening breathlessness, blue lips, or a swelling neck — lift the dressing briefly to release pressure, then reseal.",
                "Abdominal wound: lay them on their back with knees bent to take tension off the wound.",
                "If organs are exposed, do not push them back. Cover with a clean dressing moistened with clean water, then cover that to keep it damp.",
                "Nothing by mouth. Moisten the lips only.",
                "Treat for shock throughout and get help as fast as possible — both injuries need surgery."
              ],
              warnings: [
                "Never seal a chest wound on all four sides. Trapped air builds pressure and can be fatal.",
                "Do not remove an impaled object from the chest or abdomen. Pad around it.",
                "Do not give anything to drink, however thirsty they are."
              ],
              keywords: ["sucking chest wound", "pneumothorax", "punctured lung", "stabbing", "gunshot", "evisceration", "abdomen", "stomach wound"]),

        Guide(id: "wound-care",
              title: "Wounds & Infection",
              summary: "Days from help, infection is the thing most likely to turn a small wound into a serious problem.",
              steps: [
                "Wash your hands as well as you can, or use the cleanest covering available.",
                "Irrigate the wound with a strong stream of clean drinkable water. Pressure matters more than volume — squeeze it from a bottle.",
                "Pick out visible dirt, grit and debris with clean tweezers.",
                "Do not scrub the inside of the wound. Clean the skin around it, working outwards.",
                "Close only clean, fresh, straight cuts, and leave a gap for drainage. Leave anything dirty, deep, ragged or animal-caused open.",
                "Cover with a clean dry dressing and change it daily, or sooner if it gets wet or dirty.",
                "Check daily for spreading redness, heat, swelling, increasing pain, pus, a bad smell, red streaks tracking up the limb, or fever. Any of those means infection.",
                "Rest and raise the injured part. Movement and dependency both slow healing."
              ],
              warnings: [
                "Never close a bite wound, a puncture, or anything more than a few hours old.",
                "Red streaks spreading up a limb, or fever, means get to real medical help now.",
                "Do not pour alcohol, iodine or hydrogen peroxide into a wound — it damages the tissue trying to heal.",
                "Tetanus is a real risk with any dirty wound, especially puncture wounds."
              ],
              keywords: ["infection", "cleaning", "dressing", "stitches", "cut", "graze", "laceration", "sepsis", "pus", "antiseptic"]),

        Guide(id: "burns",
              title: "Burns",
              summary: "Cooling a burn within the first twenty minutes limits how deep the damage goes.",
              steps: [
                "Stop the burning. Move away from the heat and remove anything smouldering or soaked in a hot liquid.",
                "Cool the burn under running water for twenty full minutes. Cool or lukewarm, not freezing.",
                "Remove rings, watches and tight clothing near the burn before it swells — but leave anything stuck to the skin.",
                "Cover loosely with clean non-fluffy material. Cling film or a clean plastic bag is ideal and does not stick.",
                "Keep the rest of the body warm. Cooling a large burn can drop core temperature dangerously.",
                "Give small sips of water if they are alert — burns lose a lot of fluid.",
                "Chemical burn: brush off dry powder first, then flush with running water for at least twenty minutes.",
                "Get help for any burn bigger than the person's palm, or deep, white or charred, or on the face, hands, feet, genitals or across a joint."
              ],
              warnings: [
                "No ice, no butter, no ointment, no toothpaste. All make it worse.",
                "Do not burst blisters.",
                "Soot around the mouth, a hoarse voice or singed nose hair may mean the airway is burned — immediately life-threatening.",
                "Electrical burns are often far deeper than they look, and the current may have stopped the heart."
              ],
              keywords: ["scald", "burned", "blister", "fire injury", "chemical burn", "sunburn", "electrical"]),

        Guide(id: "fracture",
              title: "Broken Bones",
              summary: "Immobilise it where it lies. Moving a fracture causes more damage and far more pain.",
              steps: [
                "Do not try to straighten the limb or push bone back under the skin.",
                "Support it in the position you found it, with your hands, until you have something better.",
                "Pad generously around it with clothing or soft material.",
                "Splint with something rigid — a straight branch, trekking pole, rolled foam mat — long enough to cross the joints above and below the break.",
                "Tie the splint above and below the break, never directly over it. Firm, not tight.",
                "Check fingers or toes beyond the splint every fifteen minutes. Cold, blue or numb means loosen it.",
                "Open fracture: cover the wound with a clean dressing before splinting, and do not push bone back in.",
                "A sling supports an arm well. For a leg, splinting it to the other leg works when nothing else is available."
              ],
              warnings: [
                "Suspected neck or spine injury: do not move them at all unless life depends on it.",
                "A splint tight enough to cut circulation can cost the limb.",
                "Broken thigh bones and pelvises bleed heavily inside the body. Treat for shock.",
                "Nothing by mouth if surgery is a possibility."
              ],
              keywords: ["fractured", "splint", "limb", "broken arm", "broken leg", "bone", "sling", "immobilise"]),

        Guide(id: "sprain",
              title: "Sprains & Dislocations",
              summary: "Most walking injuries are soft tissue. Treating them early decides whether you can still walk out.",
              steps: [
                "Rest it. Stop and deal with it rather than walking on it and making it worse.",
                "Cool it for twenty minutes with cold water, snow or a wet cloth — wrapped, never directly on skin.",
                "Compress with a firm bandage, snug but not tight enough to numb or discolour the toes or fingers.",
                "Raise it above heart level whenever you are resting.",
                "Strap an ankle firmly inside the boot and keep the boot on — it is acting as your splint. Taking it off may mean you cannot get it back on.",
                "For a dislocation, splint it in the most comfortable position and get help. Do not pull on it.",
                "If you are hours from help and a dislocated shoulder is the only thing stopping you walking, gentle traction may relocate it — but it risks nerve and vessel damage.",
                "Expect it to be worse the next morning. Plan the walk out accordingly."
              ],
              warnings: [
                "If it cannot bear any weight at all, or looks deformed, treat it as a fracture.",
                "Never force a joint back into place.",
                "Do not apply heat in the first 48 hours.",
                "Numbness or coldness beyond the injury is an emergency, not a sprain."
              ],
              keywords: ["twisted ankle", "sprained", "dislocated", "shoulder", "knee", "swelling", "rice", "strain"]),

        Guide(id: "feet",
              title: "Blisters & Foot Care",
              summary: "Unglamorous and the single most common reason people cannot walk out. Prevention is almost entirely about friction and moisture.",
              steps: [
                "Stop at the first hot spot. A blister dealt with at the rubbing stage costs two minutes; one left to form can end the walk.",
                "Cover the hot spot with tape, moleskin or a blister plaster, smooth and wrinkle-free.",
                "Keep feet dry. Change socks when damp and dry the old pair against your body or in the sun.",
                "Air and dry your feet at every long stop. Wet skin tears far more easily.",
                "Leave an intact blister alone and pad around it with a doughnut of tape or foam.",
                "Drain one only if it is large and under pressure where you must walk: clean the skin, pierce the edge with something sterilised, press the fluid out, and leave the roof of skin in place as a dressing.",
                "Cover a burst blister with a clean dressing and watch it for infection.",
                "Keep toenails trimmed straight across, and deal with grit in socks immediately."
              ],
              warnings: [
                "Never peel the skin off a blister. That roof is the dressing.",
                "Spreading redness, heat or pus means infection — that becomes serious fast on a foot.",
                "Do not lace boots so tight they restrict circulation in the cold."
              ],
              keywords: ["blister", "boots", "socks", "hot spot", "walking", "rubbing", "chafing", "feet"]),

        Guide(id: "dehydration",
              title: "Dehydration",
              summary: "It degrades judgement long before you feel desperately thirsty — and bad judgement is what kills.",
              steps: [
                "Early signs: thirst, dark urine, headache, tiredness, dry mouth, irritability. Later: dizziness, little or no urine, confusion, racing pulse.",
                "Get into shade and stop working. Heat and effort are what is draining you.",
                "Drink steadily rather than in one go. Large volumes at once are mostly passed straight through.",
                "Replace salt as well as water for heavy sweating or diarrhoea. Water alone can make matters worse.",
                "Rehydration mix: one litre of clean water, six level teaspoons of sugar, half a level teaspoon of salt. It should taste no saltier than tears.",
                "Sip it continuously — a mouthful every few minutes beats a cupful every hour.",
                "Check urine colour as your gauge. Pale straw is the target; dark amber means drink more.",
                "Ration sweat, not water: work in the cool, rest in the heat, keep covered, and keep your mouth shut while moving."
              ],
              warnings: [
                "Never drink seawater, urine or blood. All three cost more water than they provide.",
                "Alcohol and caffeine both worsen dehydration.",
                "Confusion means it is now an emergency.",
                "Do not withhold water to 'save it'. Water in you is more use than water in the bottle."
              ],
              keywords: ["thirst", "water loss", "rehydration", "salt", "electrolytes", "urine", "ors", "heat"]),

        Guide(id: "seizure",
              title: "Seizures",
              summary: "Most seizures stop on their own. Your job is to stop them hurting themselves, and to time it.",
              steps: [
                "Note the time it starts. This matters more than anything else you will do.",
                "Clear hard and sharp objects away from them.",
                "Cushion the head with something soft.",
                "Loosen anything tight around the neck.",
                "Let the seizure run. Do not restrain them or try to hold them still.",
                "When the convulsions stop, check breathing and put them in the recovery position.",
                "Stay with them while they come round. Confusion and drowsiness afterwards are normal and can last a while.",
                "Get urgent help if it lasts more than five minutes, repeats without them recovering, is their first ever seizure, or they are injured, pregnant, diabetic, or in water."
              ],
              warnings: [
                "Never put anything in their mouth. They cannot swallow their tongue, and you will be bitten or break their teeth.",
                "Do not restrain them or move them unless they are in immediate danger.",
                "Nothing to eat or drink until fully alert."
              ],
              keywords: ["fit", "convulsion", "epilepsy", "epileptic", "shaking", "spasm"]),

        Guide(id: "drowning",
              title: "Drowning",
              summary: "Unlike cardiac arrest, drowning is a breathing problem first — so breaths matter here.",
              steps: [
                "Do not enter the water unless you are a trained swimmer and it is safe. Reach, throw a rope or float, or wade only if you can stand.",
                "Get them out horizontally if you can, and keep them horizontal.",
                "Check breathing immediately. If absent, give five initial rescue breaths before starting compressions — this differs from standard CPR for a reason.",
                "Then do thirty compressions and two breaths, repeating.",
                "Expect vomiting. Turn the head aside, clear the mouth, carry on.",
                "Do not waste time trying to drain water from the lungs.",
                "Once breathing, put them in the recovery position and get them warm and dry — cold water casualties are usually hypothermic too.",
                "Anyone who was submerged needs medical assessment even if they seem completely fine. Lung complications can appear hours later."
              ],
              warnings: [
                "Cold-water casualties can appear dead and still be revivable. Keep going and rewarm.",
                "Never let someone who has been rescued walk around and 'shake it off'.",
                "Do not perform abdominal thrusts to expel water."
              ],
              keywords: ["drowned", "submersion", "water rescue", "near drowning", "rescue breaths", "cold water"]),

        Guide(id: "altitude",
              title: "Altitude Sickness",
              summary: "Above about 2,500 m the only reliable treatment is going down. Everything else buys time.",
              steps: [
                "Mild signs: headache, nausea, poor appetite, poor sleep, breathlessness on effort. That is altitude sickness, not unfitness.",
                "Stop ascending. Rest at the same height, drink, eat, and keep warm.",
                "If symptoms do not clear in 24–48 hours, descend.",
                "Descend immediately for any of: stumbling or an inability to walk a straight line, confusion, severe headache that does not respond to rest, breathlessness at rest, a wet cough or frothy spit, or blue lips.",
                "Descend at least 500–1,000 m, and more if symptoms persist. Even a few hundred metres helps.",
                "Never let someone with severe symptoms descend alone or make the decision alone — their judgement is affected.",
                "Prevention: ascend slowly, sleep no more than 300–500 m higher each night above 3,000 m, climb high and sleep low, drink plenty.",
                "Descend by day if at all possible, but do not wait for morning if symptoms are severe."
              ],
              warnings: [
                "Confusion, stumbling or breathlessness at rest are life-threatening. Descend at once, at night if necessary.",
                "Do not ascend further with any symptoms, however mild.",
                "Alcohol and sleeping tablets both make it worse and can mask it.",
                "Fitness gives no protection whatsoever."
              ],
              keywords: ["altitude", "ams", "mountain sickness", "hape", "hace", "elevation", "thin air", "descend"]),

        Guide(id: "heart-attack",
              title: "Heart Attack",
              summary: "Chest pain that doesn't ease with rest. Minutes of heart muscle are dying while you decide.",
              steps: [
                "Suspect it with central chest pain or pressure — often described as a band, a weight or a squeezing — that may spread to the arm, jaw, neck or back.",
                "Other signs: breathlessness, sweating, nausea, grey skin, a sense of doom. In women, older people and diabetics it can present as fatigue or indigestion with little chest pain at all.",
                "Get help moving immediately. This is the single most useful thing you can do.",
                "Sit them down, half-sitting with knees bent and head and shoulders supported. Do not let them walk about.",
                "If they are not allergic to aspirin and it is available, have them slowly chew a single 300 mg adult tablet. Chewing works faster than swallowing.",
                "Loosen tight clothing and keep them calm and still. Effort makes the heart demand more oxygen it cannot get.",
                "If they have their own prescribed angina medication, help them take it.",
                "Stay with them and be ready to start CPR — cardiac arrest often follows."
              ],
              warnings: [
                "Do not let them drive themselves anywhere.",
                "No aspirin for anyone allergic to it, under 16, or with a bleeding disorder.",
                "Pain that eases with rest within a few minutes is more likely angina, but treat it seriously and get it checked.",
                "Never dismiss chest pain as indigestion."
              ],
              keywords: ["chest pain", "cardiac", "angina", "heart", "aspirin", "myocardial"]),

        Guide(id: "stroke",
              title: "Stroke",
              summary: "Brain tissue is dying. Treatment works only within a few hours, so the clock starts now.",
              steps: [
                "Use FAST. Face: ask them to smile — has one side dropped? Arms: can they raise both and hold them? Speech: is it slurred, or are they using the wrong words? Time: if any of these fail, get help immediately.",
                "Note the exact time symptoms started, or the last time they were definitely normal. Treatment decisions hang on this number — write it down.",
                "Get help moving at once. Say clearly that you suspect a stroke.",
                "Lay them down with head and shoulders slightly raised and supported.",
                "If they are unconscious but breathing, put them in the recovery position with the weak side uppermost.",
                "Give nothing by mouth. A stroke often takes away the ability to swallow safely, and food or water can go into the lungs.",
                "Loosen tight clothing and keep them warm and calm.",
                "Keep watching their breathing. Be ready to start CPR."
              ],
              warnings: [
                "Symptoms that pass within minutes are still an emergency — a mini-stroke often precedes a major one within days.",
                "Nothing to eat or drink, not even sips of water, and no medication by mouth.",
                "Do not wait to see whether it improves. The treatment window is measured in hours."
              ],
              keywords: ["fast", "face arm speech", "brain", "tia", "mini stroke", "paralysis", "slurred"]),

        Guide(id: "diabetic",
              title: "Diabetic Emergency",
              summary: "Low blood sugar drops people in minutes and looks like drunkenness or aggression. Sugar fixes it fast.",
              steps: [
                "Low blood sugar: sudden onset, pale and sweaty, trembling, confused, irritable or aggressive, hungry, weak, slurring. They may seem drunk.",
                "If they are conscious and can swallow, give something sugary at once — glucose tablets, sweet juice, sugary (not diet) soft drink, jam, honey.",
                "Improvement usually comes within ten minutes. If it does, follow with slower food: bread, biscuits, a sandwich.",
                "If there is no improvement after ten to fifteen minutes, give sugar again and get help.",
                "If they are unconscious, give NOTHING by mouth. Put them in the recovery position and get help immediately.",
                "High blood sugar comes on over hours or days instead: thirst, frequent urination, warm dry skin, rapid breathing, and breath smelling sweet or of pear drops. That also needs urgent help.",
                "If you cannot tell which it is, and they can swallow, give sugar. Sugar harms a high far less slowly than a low harms them.",
                "Help them use their own glucose gel or injection if they have one and you know how."
              ],
              warnings: [
                "Never give food or drink to someone who is not fully alert.",
                "Do not assume someone behaving oddly is drunk — check for a medical bracelet or an insulin pen.",
                "Diet drinks are useless here. They need actual sugar."
              ],
              keywords: ["diabetes", "blood sugar", "hypo", "insulin", "glucose", "hypoglycaemia", "confused"]),

        Guide(id: "asthma",
              title: "Asthma & Breathing Difficulty",
              summary: "The airways tighten. Their own reliever inhaler is the treatment, and sitting upright helps it work.",
              steps: [
                "Signs: wheezing, difficulty getting a breath out, coughing, distress, struggling to speak a full sentence.",
                "Sit them upright, leaning slightly forward with arms supported on a table or their knees. Never lie them down.",
                "Help them use their own reliever inhaler — usually blue. One puff, breathing in slowly and deeply, then hold for ten seconds.",
                "Repeat one puff every thirty to sixty seconds, up to ten puffs. A spacer, or a bottle with the base cut out, makes each puff far more effective.",
                "Keep them calm. Panic tightens the chest further and burns oxygen.",
                "Get help if the inhaler isn't working after ten puffs, if they can't speak in sentences, if their lips or fingers look blue, or if they are exhausted.",
                "If they improve, they still need to be checked — attacks often come back within hours.",
                "Loosen tight clothing and get them into fresh air, away from smoke, dust or whatever triggered it."
              ],
              warnings: [
                "Never lie an asthmatic flat.",
                "Blue lips or fingers, silence where there was wheezing, or exhaustion are signs of a severe attack — get help now.",
                "Don't use someone else's preventer inhaler; it does nothing in an attack."
              ],
              keywords: ["asthma", "inhaler", "wheeze", "breathing", "attack", "spacer", "ventolin"]),

        Guide(id: "poisoning",
              title: "Poisoning & Overdose",
              summary: "Identify what, how much and when. Do not make them vomit — that causes more harm than it prevents.",
              steps: [
                "Work out what was taken, roughly how much, and when. Keep the container, the plant, or a sample of vomit — it tells the medics what to treat.",
                "Get expert help immediately. Poison services will tell you what to do for that specific substance.",
                "If they are alert, keep them still and calm. Movement speeds absorption.",
                "Swallowed chemicals: wipe the mouth and give small sips of water or milk unless told otherwise. Do not try to neutralise acid with alkali or the reverse.",
                "On the skin: remove contaminated clothing without pulling it over the head, and flush the skin with running water for at least twenty minutes.",
                "In the eyes: flush with clean running water for twenty minutes, holding the lid open, washing away from the other eye.",
                "Inhaled: get them into fresh air without putting yourself in the same atmosphere. Fumes that dropped them will drop you.",
                "If unconscious but breathing, recovery position. If not breathing, start CPR — but use a barrier, and do not do mouth-to-mouth if a corrosive or pesticide was swallowed."
              ],
              warnings: [
                "Never induce vomiting. Corrosives burn twice on the way back up, and anything can be inhaled.",
                "No salt water, and no 'universal antidote'. Both are myths and both cause harm.",
                "Never enter an enclosed space full of fumes to pull someone out. That is how rescuers die."
              ],
              keywords: ["poison", "overdose", "swallowed", "chemical", "fumes", "toxic", "carbon monoxide", "antidote"]),

        Guide(id: "hygiene",
              title: "Staying Clean in the Field",
              summary: "Days from help, the thing most likely to disable you isn't an injury — it's diarrhoea from your own hands.",
              steps: [
                "Wash hands before handling food and after every toilet trip. Soap and any water beats clean water with no soap.",
                "No soap: scrub with sand, ash or clean grit and rinse. Friction does most of the work.",
                "Site a latrine at least 60 m downhill and well away from any water you might drink, and from camp.",
                "Dig a hole 20–30 cm deep, use it, and cover it. In a group, dig one trench rather than letting everyone scatter.",
                "Keep one set of clothing dry for sleeping. Damp clothing against skin for days causes rashes that become infections.",
                "Air and dry feet daily, and change socks. Feet are the first thing to fail.",
                "Wash cooking gear and let it dry in sun if possible. Sunlight is a genuine disinfectant.",
                "Keep wounds covered and clean, and keep nails short — most field infections start under a fingernail."
              ],
              warnings: [
                "Never site a latrine uphill of your water source, or near a dry streambed that could flow after rain.",
                "Diarrhoea in a place with little water is an emergency: it dehydrates far faster than heat does.",
                "Don't share water bottles, utensils or towels in a group — one person's illness becomes everyone's."
              ],
              keywords: ["hygiene", "sanitation", "latrine", "washing", "diarrhoea", "infection", "toilet", "clean"]),

        Guide(id: "eye",
              title: "Eye Injuries",
              summary: "Eyes are unforgiving. Almost every serious eye injury is treated by covering it and getting help.",
              steps: [
                "Dust or grit: blink repeatedly, then flush with clean water from the inner corner outwards.",
                "Do not rub. Rubbing turns a loose particle into a scratched cornea.",
                "Chemical splash: flush continuously with clean water for at least twenty minutes, holding the lid open, washing away from the other eye.",
                "Embedded object: do not remove it. Cover the eye without pressing — a paper cup taped over it works well.",
                "Cover the uninjured eye too if you can. The eyes move together, so resting one means resting both.",
                "A blow to the eye: cool gently, do not press, and get help if vision is affected, the pupil looks odd, or there is blood visible in the eye.",
                "Keep them calm and sitting up, and do not let them bend over or strain.",
                "Get to help for anything involving pain, light sensitivity, changed vision, or a penetrating injury."
              ],
              warnings: [
                "Never try to remove anything embedded in the eyeball.",
                "No ointment, drops or 'eyewash' of unknown origin.",
                "Contact lenses must come out before flushing a chemical splash, if you can do it quickly.",
                "Loss of vision, even briefly, is an emergency."
              ],
              keywords: ["eyes", "cornea", "grit", "chemical splash", "vision", "blind", "foreign body"])
    ]
}
