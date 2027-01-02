# Changelog

What changes for players. Each release on GitHub shows its part of this file, and so does the website. Collect the news for the next version under "Next", here and in `CHANGELOG.de.md`.

## Next

### New

- **Healing fires:** a green fire burns behind your first bastion on each lane. Walk into it when you are hurt, and you get a quarter of your health back. It burns again after a minute. If the bastion falls, the fire is gone.
- **The website explains all effects:** the new page "Effects" says what each effect does, and who causes it.

### Changed

- **Return is on B now:** a circle on the ground fills up, light winds around your commander, and a ray takes it home. In matches with factories, the build menu is on D.
- **"Infested" is "Poisoned" now:** it is the same effect for everyone. The victim loses health for a time, and has its own sign on the ground.
- **The arrows at your commander are smaller:** they still point at each attacker, but they hide less.
- **Rounds are much slower:** after each fight, 30 seconds pass without a wave. Before, it was 12 seconds. The waves are larger.
- **Commanders keep their English titles in German:** for example, "Kiln, the Walking Foundry".

### Fixed

- **Your attack is not lost if you move at once:** a click on the ground directly after an attack order canceled the attack. The commander now shoots first and then walks.
- **A right click next to an enemy goes to the ground:** before, it was an attack order if an enemy was close to the mouse.
- **The entries of the end screen show their last letter:** before, it disappeared below the mouse.

### Removed

- **The Sleeper is gone.**

## 0.22.0 (2 January 2027)

### New

- **All seven commanders have new models:** they burnt with the god, and each one shows it in its own way. Each has its own shape, its own two colors and its own light.
- **All abilities look new:** they break the ground open and throw real things, such as slag, scrap, thorns or a great bell. Each has the colors of its commander.
- **All units and buildings match them:** they have burns, broken parts and repairs. The units of a specialization have the second color and the light of their commander.
- **Dead units leave their own wreck:** each one breaks into the pieces of its own model, and its embers burn out on the ground. A fallen bastion leaves a ruin.
- **The maps look new:** fire glows in cracks of the ground and of the rocks, and iron plates mend the broken places. The dead foundries, the pipes and the relics in the melt have torn edges, clamps and blistered paint. The Sleeper is now a fallen Colossus with a split roof.
- **The menus and the display in a match are new:** each plate is cracked iron, and embers glow in its broken corner. What you choose is red clay with an edge of copper. Cards and names have the color of their commander.
- **The crests have new colors:** Tempest is violet, Toll is green copper, and Barrow shows a bucket wheel. The website has the same look.

### Changed

- **The logo matches the new Kiln:** the head has a brow of red clay, a copper ridge and curved horns. Black slag runs down its burnt side.
- **Commanders do not wear the color of their team any more:** look at the health bar. Green is a friend, and red is an enemy.
- **The health bar of an enemy always stays red:** before, it became orange at low health, as the bar of a friend does.

### Fixed

- **The menu in a match is always on top:** the cards of the specializations covered its entries.
- **A short loss of the connection has less effect:** after it, the game keeps its protection against late updates. Before, the next late update stopped the picture again. This helps most on Wi-Fi.
- **The first wave does not slow the server down:** the server prepares the paths of the waves before they start.

## 0.21.0 (2 January 2027)

### Changed

- **The units of your specialization are easy to see:** they are larger and stand on a ring in the color of their saint. Each one always shows its health bar.
- **Waves are simpler:** they consist of bots, tanks and artillery. Anti-armor and Wasps do not come any more, and your metal does not buy them. Breaker, Warden and Colossus still come later in the match.
- **Everyone can see the traps of Shrike:** an enemy sees a trap when its place is in sight.
- **Brood brings tanks and bots:** the choices that brought Wasps now bring five tanks, or two bots from a fallen unit.
- **New balance for the new waves:** Barrow, Toll and Brood have more health, and Toll does more damage. Kiln, Paragon and Tempest have less health, and the attacks of Paragon do less damage.

### Fixed

- **The host can start the next match again:** if the connection of the host was lost during a match, nobody could start the next one from the lobby. The host now stays the host.
- **A new host can end the match:** if the host leaves, another person gets the button to return to the lobby.

## 0.20.0 (2 January 2027)

### New

- **You choose your abilities:** you start with one point, and each level gives you one more. Click the plus above an ability to learn or improve it, or press Ctrl and its key. The points are not enough for everything, so you have to decide.
- **Tooltips show numbers:** each ability shows its damage, its cooldown and all its other values. Green numbers show what the next upgrade brings. The cards of the specializations show the values of their units.
- **See who hurts you:** a red arrow around your commander points at each attacker, and a red number counts the damage. You can turn this off in the settings.
- **See what holds a commander:** "Stunned", "Rooted", "Slowed" and other effects stand as text above it. A bar shows how long the effect on you lasts. You can turn off the text in the settings.

### Changed

- **Effects have new animations:** each one has its own sign on the ground. Stars circle over stunned units and move with them.
- **Tooltips appear almost at once.**
- **The ball of Tempest does a little less damage:** you can now improve it much earlier.

### Fixed

- **You can always choose your specialization:** if you pressed Escape, the cards disappeared for the rest of the match. Escape now only closes the large panel.
- **The Flicker of Tempest always goes as far as it can:** this also works if the mouse is further away or next to the map. A cliff does not make the jump shorter any more. The Pounce of Shrike follows the same rule.

## 0.19.0 (1 January 2027)

### New

- **Rounds, a slower way to play:** choose the pace of a match next to the map. In "Rounds", a new wave comes only after the fight of the last one. The waves are larger, and you have some seconds to breathe. In "Nonstop", a wave comes every 20 seconds, as before.
- **See how a wall will stand:** when you aim the Scrap Wall of Barrow or the Wall of Light of Paragon, a bar on the ground shows it. Before, you only saw a circle.
- **Big Game, a new upgrade for the Grapnels of Barrow:** with it, they also pull commanders. You can choose it at level 7. It replaces the longer range.

### Changed

- **Grapnels do not hold you any more:** they pull every 9 seconds, not every 5, and they leave commanders alone without the upgrade. A thin chain shows for one second whom they pull next. Leave their reach or go behind a wall, and they miss. Whoever they pulled is safe from them for 12 seconds.
- **The Hook of Barrow is ready after 13 seconds, not after 9.**
- **Tempest does more damage and stuns for less time:** Ball Lightning, Chain and Flicker hurt about a quarter more. The ball stuns for 0.6 seconds, not for 0.9. The Chain roots for 1.1 seconds, not for 1.6.
- **The Wall of Light is a real wall:** it is now a row of tall windows of golden light. It rises from the ground and breaks apart at the end. Its foot has the color of the team.

### Fixed

- **Cherubs repair, and do not fly into the enemy:** they stay behind the tanks of the wave.
- **The dome of a Rampart moves with it:** it jumped behind the unit before.

## 0.18.0 (1 January 2027)

### New

- **Chat:** press Enter in a match to write to your team. Press Shift and Enter to write to all players. While you write, Tab changes who can read it. In a match without other people in your team, Enter writes to all players.
- **Turn off the chat:** in the settings under "General", you can turn off the team chat and the global chat separately. If a chat is off, you do not see its messages.

### Changed

- **Titles and menus have a new font:** it is the font of the new logo, and it is easier to read. The iron of the logo is also smoother now, like the map.
- **You do not order units any more:** the panel with squads and prices is gone. Your metal turns into more units with every wave, by itself. First come the units of your specialization, then the strongest that your metal is enough for.
- **More time at the start:** the first wave comes after 30 seconds, not after 10. Use the time to walk to the lane and to choose a specialization.
- **Fog of war is always on:** you cannot turn it off for a match any more.

### Fixed

- **Barrow does not get stuck any more:** it ran into its own Scrap Wall. Barrow and its team now walk through the wall. It still stops all enemies.

## 0.17.1 (1 January 2027)

### Changed

- **See at once what your wave costs:** a bar shows your metal and the cost of your squads, for example "142 / 180". Each part of the bar is one squad. Bright squads are paid, and pale squads are paid before the wave comes. Red squads stay at home.

### Fixed

- **The cards for a specialization do not cover the army panel any more:** they are a little narrower.

## 0.17.0 (1 January 2027)

### New

- **Every saint fights in a new way:** all seven have new or changed abilities.
  - Kiln can breathe fire and walk at the same time. The hammer of Kiln stuns.
  - Barrow builds walls from scrap and throws enemies over its back.
  - Shrike hides when it stays calm, and it sets traps.
  - Paragon tells your waves whom to attack. The Wall of Light stops shots, and Paragon can return to its banner.
  - Tempest ties enemies down. If you use Ball Lightning again, it bursts.
  - Toll rings its bell twice: the first ring throws enemies back, and the second ring stuns them.
  - Brood catches enemies in a web and puts drones into them.
- **Choose a specialization:** each saint has three. Each one brings its own unit, and a free squad of this unit joins every wave. At levels 2, 4, 7 and 10, you choose one of two upgrades. Press U to see the whole tree. You can change your specialization during the match. Then you lose its upgrades, and your own units stay away for 60 seconds.
- **Build your own army:** you order squads, and they come with every wave. You pay for them with your metal each time. A click adds a squad, and a right-click removes one. Breakers, Wardens and Colossi are also squads now, from levels 3, 5 and 8. A basic wave is always free.
- **Enemies can stop you for a moment:** if you are stunned, you can do nothing. If you are rooted, you cannot walk, but you can shoot. Some abilities also throw you through the air. Giants recover in half the time.
- **Every player has a color:** each player has a different shade of the team color. Their units have the same shade, so you see whose army fights.

### Changed

- **Bastions are deadly:** every shot at you is 40% stronger than the one before, up to three times as strong. Five or six shots in a row kill a saint on every level. Giants feel this too. Their shots also burst among your units, and bastions have half again as much health.
- **A team has one level:** all players of a team share their experience. Abilities improve with the level, and you do not spend points any more. The ultimate ability comes at level 6.
- **A team shares its metal:** each player gets an equal part of the metal from wrecks.
- **The works are not for sale any more:** specializations and the army replace their upgrades. The works grow with your level. You do not have to walk back to your base to buy something.
- **All matches are on Ironway:** you cannot choose another map for now. The campaign keeps its maps.

### Fixed

- **A pause also stops the conversations of the campaign:** before, the next lines were spoken while the match stood still.

## 0.16.0 (1 January 2027)

### Changed

- **Common units and the Colossus have new models:** bots wear deep hoods and carry blades below their guns. The rockets of anti-armor units stand in a small shrine. Tanks have a toothed plough and a horned helmet, and artillery has the front of a chapel. Wasps, drones and the Colossus also have much more detail. Zoom in to see it. If you zoom out, the game shows simpler models, so that large battles stay fast.
- **The commanders, the Breaker and the Warden have much more detail:** Shrike carries a different trophy on each thorn, and the bell of Toll hangs between pointed arches. The next drone lies in a mould of Brood. The Breaker is now a furnace with a horned ram, and the Warden is a shrine with a spire and lamps. All commanders keep their shape, so you still know them at once.
- **The paint is old:** the color of your team has come off in some places, on units and on buildings.
- **The game has a new logo:** it shows the head of Kiln in the broken halo, and the name in cracked iron. When the game starts, the cold iron catches fire. The embers also glow in the menu, at the end of a match and on the website.

## 0.15.0 (1 January 2027)

### New

- **Each saint brings its own lane upgrades:** your three works have four large steps now, and each step adds a crew to your waves. The second and the fourth step depend on your saint. Bots of Kiln burst when they fall, and units of Barrow rise again. Only one of your works can reach the last step, so you have to choose. Press U to see all steps.
- **Your base grows:** with each step, the works get larger. They get chimneys, banners, fires and at last a halo. To take a step, your commander has to be in your base, or dead.
- **Send giants:** instead of a permanent step, you can send an experimental with the next wave. The Breaker breaks buildings early. The Warden protects the wave around it. The Colossus is for the end.
- **Pause:** press P to stop a match for 15 seconds. You can do this twice in each match, and everyone else can end the pause. Alone against bots, the pause has no limit.

### Changed

- **The lobby shows the real map:** you see the ground, the rocks and the melt from above, as in the match. The Cores, bastions and lanes are easy to find. Your side is blue, and the enemy side is red.
- **Attacks are faster, and you do not cancel them by accident:** an attack that has started always hits, also if you walk on at once. It also starts about a third faster.
- **Shrike gives a warning:** for the Lance, Shrike stands and aims for half a second, and everyone sees the line. The range is 32 m, not 38 m. The Verdict hits the commander or giant you point at, and a circle shows you who that is. It strikes after 1.6 seconds, not 0.9, and does less damage. In return, Shrike collects metal from 14 m away, not 10 m.
- **Toll gets metal from far away:** 40% of the metal of victims out of its reach flies to Toll at once. In team matches, it does 20% less damage, not 25%.
- **Tempest is stronger in teams:** with more than two players, it does 8% more damage and takes 5% less.
- **Small changes to the reach for metal:** Brood collects from 20 m away, not 19 m. Barrow collects from 13 m away, not 15 m.
- **Damage numbers are smaller:** they appear beside the health bar and do not cover it.

### Fixed

- **A right click on the upper part of an enemy attacks it:** before, a click on the head of a commander or on the top of a bastion counted as a click on the ground.

## 0.14.0 (1 January 2027)

### New

- **See how good your connection is:** the display of frame rate and network now shows your ping and the number of stalls. A stall is a moment in which the picture stands still, because data from the server is late. Turn on the display in the settings. If the game feels slow, send us a screenshot of it.
- **Help us to make the game faster:** the game asks once whether our server may save how well your online matches run. This is off until you agree. The data has no name and no IP address, and we delete it after 90 days. You can change your answer in the settings at any time.

### Changed

- **The campaign tells a new story:** God was a furnace that ate machines, and Kiln was its stoker. In "The Furnace", you now shut the door on God and lead ten thousand children out. The missions tell why everybody fights, and what Kiln hides from his own people. All texts and recordings are new.
- **Three children come along:** Oda, Bram and Ilse follow Kiln through every mission. They talk to him, they fight, and they can die. Those who followed you out of the furnace also march with you.
- **The campaign has a map:** it shows the road to the furnace and how many nights the ember of your city still burns. A defeat costs one night.
- **The story on the website is clearer:** it says who the saints are, what they lost and what they want from each other.

### Fixed

- **The army in the main menu walks around the rock:** before, units walked through the rock of your commander, and the first rows disappeared in front of you.

## 0.13.0 (1 January 2027)

### Changed

- **Team matches have a balance of their own:** with more than two players, Toll does 25% less damage. Shrike does 15% more and takes 10% less. Brood does 25% more and takes 25% less. You see this when you choose a commander. 1v1 stays as it is. In 840 team matches between bots, each commander won between 45% and 59%. Before, Toll won about 70%.
- **The choice of commanders has a stage:** each commander stands in a dark hall, in the light of its own color. If you point at an ability, the commander shows it. When you lock in, the halo catches fire.
- **Victory and defeat have more weight:** you see the Core fall, then the title strikes. Your own numbers count up. A click or a key shows everything at once. From the battlefield, you can go back to the result.
- **You can read the table of statistics:** level, kills, units, metal and damage are large and come first. The best value of each column has a mark.
- **The interface shows what changes:** lost health leaves a trail. An ability shines for a moment when it is ready. The metal counts to its new value. A white ring on the minimap marks your commander.
- **You learn abilities with one click:** the buttons to learn do not cover the abilities any more. A click on a locked ability also learns it.
- **Commanders move with more weight:** they lean into each step, wind up before a blow and swing back after it. Bells, banners and chains follow later. Each commander has its own tempo.
- **The menus are clearer:** pages glide in, and the keyboard shows where it is. The settings are in groups and have switches. In the lobby, you see who joins, changes sides or leaves.
- **Soot closes over the picture** before and after each match.

### Fixed

- **A key that waits for your input:** if you leave the settings, the game does not wait for a key any more.
- **Large interface:** at 115% and 130%, the choice of commanders fits on the screen.

## 0.12.0 (31 December 2026)

### New

- **Attacks of commanders that you can see and feel:** each commander winds up visibly, and the barrel flashes. Each has its own shot, which is larger and faster than before. A hit bursts in the color of the commander, with sparks and its own sound.
- **The game shows your damage:** each hit of your commander shows its damage as a number, and a red ring marks your target. You can switch off the numbers in the settings under "Display".
- **A siege mode for Toll (E):** Toll cannot move in siege mode. In exchange, it attacks on its own, reaches almost twice as far, hits harder and takes less damage. Press E again to end it. This replaces Haul and Footing.
- **A countdown before each match:** you see the map for 5 seconds. Orders that you give in this time start with the match.
- **The host starts, then everybody chooses:** you choose your commander after the start of the match, also when you play alone. You see what the others choose. If other people wait, you have 60 seconds.
- **The menu shows a living picture:** the host of the dead god marches past your last commander.
- **A new lobby:** it fills the screen. It shows both sides with their free places, and the map between them.
- **The campaign has a new beginning:** in "The Furnace", you walk through the night in which the fire died. You carry the last ember out of the furnace. Its light wakes the engines on the road, and they follow you. Wrecks feed the ember. Your way decides how many engines come out. The campaign is an experiment. You can switch it on in the settings under "Experiments".

### Changed

- **Commanders are balanced by their income:** each commander now collects metal from wrecks at its own distance: Paragon and Brood within 19 m, Kiln and Barrow 15 m, Tempest 14 m, Toll 12 m, Shrike 10 m. In 1,176 duels between bots, each commander won between 43% and 54%. Before, it was between 28% and 72%. In teams of three, Toll is still too strong.
- **You see how far you collect metal:** a circle appears around your commander when a wreck is close. When you choose a commander, a bar compares the distance.
- **Barrow swallows less metal with Devour (W):** at most 50, not 250.
- **A darker battlefield:** the sun is lower and weaker, shadows are longer, and smoke drifts over the map. The ground has cracks, soot, ash and shell holes. They are only decoration.
- **Towers and works give light:** their fires light up the ground and the units around them.
- **Units do less damage to commanders late in a match:** upgraded works no longer make units stronger against commanders. With each level, a commander takes 4% less damage from units.
- **Toll finds the way out of its base:** before, it stopped behind its own Core if you sent it straight along the lane.
- **Attacks follow a fair rhythm:** the windup is now a part of the time between two attacks. If you move during the windup, you lose no time. If the windup is complete, the shot leaves, also when the target steps back a little.

## 0.11.0 (31 December 2026)

### New

- **A kill feed:** the top right of the screen shows who destroyed which commander or bastion. You see the ability that did it and the players who helped.
- **Kill announcements:** when a commander falls, the crests of both commanders appear in the middle. Double kills, streaks, the end of a streak and the fall of a whole team have their own texts and sounds. When you fall, you see who did it.
- **New models for all units:** they are dark iron now, with plates in the color of the team. You can recognize each one by its shape: the hood of a bot, the rocket rack of the anti-armor, the horns of a tank. The Colossus is a cathedral that walks on legs with knees. Tracks run, wings beat, and guns recoil.
- **The artillery fires rockets:** each shot is a salvo of five that fly in an arc and leave smoke. Range, damage and speed are the same as before.
- **New shots and explosions:** rockets have a flame and a trail of smoke. Tanks and bots fire lines of light. Muzzles flash, hits throw sparks, and smoke rises from explosions and wrecks.
- **New sounds for all units:** each weapon, each hit and each wreck has its own sound. You hear the steps of a Colossus.

### Changed

- **Your army gives you kills:** if your own units or turrets destroy a commander, you get the kill. The units of a wave still give no kill.
- **Bots play Barrow, Paragon and Kiln better:** Barrow learns Devour first, and Paragon and Kiln stay longer on the lane. Kiln also looks for fights only if it is sure to win them.
- **Large battles need less from your graphics card:** the game now draws only the units in the picture. In a battle with 5,000 units, the graphics card needed about a quarter to almost half less time for each frame in our test.
- **The server can run more matches at once:** when players steer their commanders with the mouse button held, a match needs about half the computing time.

### Fixed

- **The server rests after a match:** before, it used a whole processor core while players looked at the result. This also applies to your computer when you play offline.

## 0.10.0 (31 December 2026)

### New

- **A campaign to try out:** the first act of "The Last Ember" has three missions: a lane battle, a defense with turrets, and a war of armies. The saints speak during the missions. After each victory, you choose a gift for Kiln. The campaign is an experiment. You can switch it on in the settings under "Experiments".

## 0.9.1 (31 December 2026)

### New

- **Three levels for bots:** choose "Easy", "Normal" or "Hard" before the match. In a lobby, the host can give each bot its own level. Bots now make mistakes: they react late, overlook dangers and miss with their abilities.
- **New sounds:** each commander has its own sounds for its attack and its four abilities. You now also hear the abilities of allies and enemies. Heavy hits, low health, a kill and a new level have their own sounds. Wind and distant guns fill the background.
- **A new website:** it has moving pictures from the game, a new menu and a language menu.
- **The story on the website:** read about the furnace, the night, the saints and the war.
- **A page about the technology:** send 5,000 units through a demo in your browser.
- **A unit database:** you can search, sort and compare all units. Each unit has its own page, which shows how it does against other units.
- **Discord shows what you play:** your profile shows your commander, the size of the match and its time. This needs the Discord app on the same computer. You can switch it off in the settings under "General".

### Changed

- **You learn your abilities one by one:** you start with one ability of your choice, and each level gives you one more point. You can learn the ultimate (R) from level 6 and improve it at levels 9 and 12.
- **Kiln clears waves more slowly with Eruption (R):** the area is smaller, the ability takes 45 seconds to come back, not 40, and it does less damage to the units of a wave. In exchange, Kiln has more health, a stronger shield and a stronger attack.
- **The match stops when it is decided:** the Core bursts, then nothing moves behind the result.
- **A new version comes first:** while the game downloads a new version, the menu shows the progress. You can start a match when the version is installed.

### Fixed

- **The Esc key opens the menu during a match again.**

## 0.9.0 (31 December 2026)

### New

- **One button for multiplayer:** select "Online" or "LAN" at the top, then create a game or join one. In the lobby, the host can change between online and LAN. The map, the bots and the commanders stay the same.
- **A new look for all abilities:** each commander has its own colors and shapes. You can see the area of each ability, and if it helps allies or hurts enemies.
- **A larger cursor:** it has brighter colors and a dark outline. You can change its size in the settings under "Display".
- **The commanders speak:** each one has its own machine voice. You hear your commander in the selection and at important moments of a match. The screen shows each line. You can change the volume in the settings under "Sound".

### Changed

- **Tempest, Ball Lightning (Q):** the ball flies to the cursor and stays there for 3 seconds. It shocks all enemies in its area.
- **More metal gives stronger waves:**
  - Each level of a works makes all units of your waves 4% stronger against other units.
  - Metal for the waves pays for twice as many units.
  - The next level of a works is cheaper than before.
  - The team with less metal gets a smaller bonus: 25% at most, not 80%.
  - Below your metal, you see how many units the metal of your team adds to the next wave.
- **Waves grow more slowly without metal.**
- **New balance:** Kiln and Toll are stronger, and Barrow is weaker.
- **New models for all seven commanders:** each one carries the relic of its story, such as the cracked bell of Toll or the open maw of Barrow. You can recognize them better from above.
- **Commanders move better:** their feet stay on the ground when they walk. Each ability has its own movement. The commander selection shows these movements.
- **The Core is a foundry:** its ember burns between eight claws. Some of the claws break off as the Core takes damage.
- **A clearer interface during a match:** the top of the screen shows your goal, the bastions that still stand, and whether a Core is protected. All abilities and buttons show their names.
- **Works are easier to upgrade:** each one shows its level, what the next level adds to your waves, and the price. It lights up when you have enough metal. Your metal is now next to them.
- **New models for all buildings:** the bastion is an iron mask with one eye, which gets brighter with every shot at a commander. Works get one more smokestack with each level.

## 0.8.0 (31 December 2026)

### New

- **German:** the game and the website are now also available in German. Both start in the language of your system. You can change it in the game under "Settings", and on the website in the menu.
- **Choose your name:** the game asks for your name at the first start. You can change it in the settings under "General".
- **A story at the start:** a narrator leads you into the war. Any key skips the story. You can switch it off in the settings under "General".
- **A new soundtrack:** the start, the menu and the match have new, epic music.
- **More on the website:** a trailer, films and all numbers of every commander, and a [list of all units](https://deusferrum.dev/units.html).

### Changed

- **A new look for all maps:** the ground is a crust of cold slag, broken into large plates. The rocks are black slag glass.
- **The water is now melt:** liquid metal flows slowly, and it lights up the ground, the rocks and the units at its shore. The melt begins where your units must stop.
- **Dead foundries:** furnaces, smokestacks and cranes stand between the rocks. Pipes and girders replace the trees. Old parts of the furnace lie in the melt.
- **The sanctuary is a hearth of iron:** the melt in its channels has the color of the team. It heals up to the ring of brass, as before.
- **Better shadows:** they have a higher resolution and soft edges. If the game is slow, set "Shadows" to "Simple" in the settings.

## 0.7.2 (31 December 2026)

### Better

- **Updates do not interrupt online matches any more:** when a new version comes out, the server has it within minutes, and running matches are played to the end. Only new matches need the new version.

## 0.7.1 (31 December 2026)

### New

- **A sanctuary behind each Core:** the small fountain has become a paved headland above the sea of tar, with a ruined colonnade, bowls of fire and a pool of embers in the color of the team.
  - It heals up to the ring of brass, more than twice as far as before.
  - Your commander starts there and returns there after its death.
  - Whoever leaves it moves faster for a few seconds.
  - Your team always sees who is in it.

### Changed

- **Matches come to an end:** break both bastions on a lane, and the enemy line is broken. From then on
  - a Colossus marches with every one of your waves on that lane,
  - the enemy's waves are half as big,
  - the enemy's bastions and Core take twice the damage,
  - and the bastions at the enemy Core stay down once they fall.
- The game announces when a line breaks.

## 0.7.0 (31 December 2026)

### New

- **A real selection of commanders:** see each one in 3D, with its role, its strengths and all abilities at a glance. In a lobby you also see who plays what, and the host chooses for bots the same way.
- **Every commander strengthens its lane and its teammates now:**
  - **Barrow:** Devour gives allies plates from the scrap. They take a third less damage.
  - **Shrike:** Cloak has become the Call of the Hunt. Allies charge while Shrike vanishes.
  - **Tempest:** Static Field charges allies, who move and fire faster.
  - **Toll:** allies who hear Peal stand firm and take a third less damage.
  - **Brood:** Clutch repairs allies.
  - Kiln and Paragon could do this before.
- **Every commander can clear a wave without its ultimate:** Shrike's Lance is wider and its Pounce crushes groups, Barrow's Stampede tramples a way through a wave, and Brood's drones dive on their target.

### Changed

- **New balance,** from more than 2,000 simulated matches: Kiln and Brood are weaker, Shrike, Tempest, Toll and Barrow stronger.
- **Bots play much better:** they take duels they can win and leave the others, dodge, keep their distance and aim ahead.

## 0.6.0 (31 December 2026)

### New

- **Play online without entering an address:** the game knows its server now. If you run your own, tick "Another server".
- **Play now** joins the public match where most people wait, or opens one.
- **A list of all public matches** with map, players and bots, also of those that are already running. Below it you see how many people are online, and your ping.
- **Public or private:** choose it when you open a match, and change it in the lobby. Friends always get in with the code.
- **Fill with bots:** one click in the lobby evens out both sides. When a match is full, bots make room for people.

### Changed

- **Play at home** is one page now, for hosting and for joining in your own network.
- The main menu shows which page is open.
- If your version does not fit the server, the game tells you what to do.
- The website has moved to [deusferrum.dev](https://deusferrum.dev/).

## 0.5.2 (30 December 2026)

### Changed

- **Waves behave like minions in League of Legends:**
  - Units stay with their target until it is dead or out of range, instead of switching to whoever is closest.
  - They fight units first, then buildings. Commanders come last.
  - **Attack an enemy commander, and its wave turns on you** for a few seconds. Aimed abilities do not provoke units, only bastions.
- Your commander stays with its target as well, until you choose another one.
- **Balance for the new rules:** Barrow and Paragon are a little weaker, Brood and her drones a little stronger.

### Fixed

- A match could end with a crash when a crowd pushed a unit off the edge of the map.

## 0.5.1 (30 December 2026)

### Changed

- **The Sleeper looks like a giant:** it kneels, with a horned skull and its fists on the ground.
- **The result shows the statistics** of everyone. Bots are listed by their commander, and columns that nobody needs are left out.
- Commanders stay recognizable under heavy fire, instead of flashing white all the time.
- Falling scrap and shells announce themselves with a growing shadow, which no longer hides who stands there.
- The list of keys only shows what does something in Lanes.
- No more green lines on the ground at the edge of sight.

### Fixed

- After leaving a match you had hosted, "Fight" could hang at "One moment ...".

## 0.5.0 (30 December 2026)

### New

- **Play online:** create a room and give your friends the code, or let anybody join. This needs an internet server, whose address you enter under "Play online".
- **Lost the connection?** The game goes back into the match on its own. Until then, a bot plays for you.
- **A fountain behind each Core** heals its own team quickly and burns enemies. It replaces the healing around the Core.
- **Return home (D):** stand still for 6 seconds, and your commander is back at the fountain. Moving, casting and damage interrupt it.
- **Statistics (hold Tab):** kills, deaths and assists of everyone, damage by ability, attacks and army, healing and more. Every finished match is also saved in `matches.csv`, next to the settings of the game.
- **The Sleeper:** a giant lies in a side passage, away from the lanes. From minute 3 on, stand next to it for 8 seconds without an enemy commander there, and it marches for your team.
- **Kills pay:** metal for you and your helpers, and bigger waves. Strong victims are worth more.

### Changed

- **Only Lanes for now.** Factories is out of the menu.
- **No more building in Lanes.** Your three works stand in your base from the start. Upgrade them from anywhere: with their buttons, their keys, or a click on one. Nobody can destroy them. Turrets, repair pads and radar towers are gone.
- **Easier to catch up:** metal and experience are worth more to whoever is behind.
- **Abilities do less damage to waves,** and as much as before to commanders.
- **Abilities no longer hurt bastions, turrets and Cores.** Attacks still do, also when an ability makes them stronger.
- **Your commander attacks only when told to:** with a right-click on an enemy or an attack move. "Attack without an order" in the settings brings the old behavior back.
- **Tempest's Storm is weaker against single enemies:** nobody is struck more than once per second, and each strike does less.
- **Toll digs in visibly:** it lowers its body, spreads its legs and drives spades into the ground. You can see when it is ready to fire far.
- **Commanders are closer to each other:**
  - **Shrike** is tougher, hits harder, and recovers while he holds back.
  - **Tempest** is tougher and attacks faster. Its full charge now also counts against a lone enemy, and Static Field shields it.
  - **Brood** is repaired by her drones.
  - **Kiln, Barrow and Paragon** are a little weaker. Barrow no longer collects wrecks faster than others.
- Matches need much less bandwidth.

## 0.4.0 (30 December 2026)

### New

- **Lanes: your commander gains levels**, up to 12. Each one makes it stronger and gives a point to improve an ability: click the +, or Ctrl and the key of the ability.
- **Lanes: build works for better waves.** Bot works, Tank works and Air works add their units to every wave. Your commander has to build them, and they break easily, so keep them in your base. Build on top of one to improve it.
- **Wasps:** the first aircraft. They fly over cliffs, and tanks and artillery cannot hit them.
- **Four more commanders**, seven in all:
  - **Paragon, the Standard Bearer,** is as strong as the army around him. He protects it, and brings back the fallen.
  - **Tempest, the Caged Storm,** throws lightning into crowds and has to keep moving to stay charged.
  - **Toll, the Siege Bell,** digs in and outranges everything, but is slow and weak on the move.
  - **Brood, the Machine Mother,** never fights alone: she builds drones and sends them ahead.

### Changed

- **Bastions are to be feared.** They look down on you with a horned skull, and follow the rules of League of Legends: come alone and they shoot you, and they never miss. Come with a wave and they shoot it first, unless you hurt an enemy commander next to them. Every further hit on you is harder. A red border shows how far they reach.
- **Attack move goes for the enemy closest to the cursor**, if your commander can reach it. Otherwise it walks there and fights on the way.
- Bots stay away from bastions unless a wave takes the shots.
- **Shrike is stronger:** more health, a slightly faster attack, and Lance and Cloak are ready sooner.
- **Lanes: matches come to an end.** The longer it takes, the weaker bastions get, and from minute 20 on the Cores burn out, faster for whoever lost more bastions.
- Lanes: commanders recover quickly at home. The towers at the Core do not return while enemies stand there.
- Commanders and units walk around buildings instead of getting stuck.

## 0.3.0 (30 December 2026)

### New

- **A third commander: Shrike, the Impaler.** A fast, fragile hunter for giants and commanders. The longer it holds back, the harder its next hit. It can cloak, leap over cliffs and execute wounded enemies.
- **An opening:** the emblem catches fire when the game starts. Any key skips it.

## 0.2.0 (30 December 2026)

### New
- **A second commander: Barrow, the Wreck Eater.** He lives off wrecks: weak when empty, hard to stop when full. Choose him before the match, for bots as well.
- **Sound and music.** The game is no longer silent. Volumes are in the settings.
- **New menu**, with map previews and a direct start against bots, up to 5v5.
- **Settings** for display, sound, controls and keybindings, also during a match. Every action key can be changed.
- **Minimap:** left-click looks there, right-click sends your units.
- **Announcements** when a tower falls, a commander dies or your Core is under attack.

### Changed
- The game starts in fullscreen. F11 switches.
- The interface is smaller, and its size can be set.
- **Lanes:** the Core cannot be hurt while one of its two base towers stands. Only those two return, 2 minutes after their fall.
- There are no wrecks on the map at the start any more.
- Chapels no longer hide units.

## 0.1.1 (30 December 2026)

### New

- The dark look: ash, embers and ruined chapels instead of green meadows.
- Kiln's crest in the commander panel.

## 0.1.0 (30 December 2026)

The first playtest version.

- Two modes: Factories and Lanes.
- Three maps, for 1v1 to 5v5.
- The commander Kiln, the Walking Foundry.
- Matches over LAN, with bots for empty places.
- Updates install themselves.
