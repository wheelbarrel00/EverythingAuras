# Changelog

## [0.8.0-beta] - 2026-12-04

Everything in this version is for both Retail and WoW Forever, unless a line says otherwise.

### New Features

- Blizzard draws Auto-Clone auras on Nameplate, in combat too, even on a nameplate that shows up mid-fight. An aura anchored to Nameplates shows the one ending soonest on each nameplate, and a dynamic group with Group by Frame set to Nameplates lays out each nameplate's auras, listing every match (buffs on friendly nameplates not yet tested in game)
- Hostility and Ignore Self keep a nameplate aura drawn by Blizzard, while NPC ID, the count filters and Combine Matches Per Unit with Show Matches for other than Affected leave it to Everything Auras (these filters not yet tested in game)

### Improvements

- With a nameplate addon that hides Blizzard's own nameplate, such as EllesmereUI Nameplates, auras anchored to nameplates show around the nameplate's frame, the ones Everything Auras draws too. X Offset and Y Offset move them, and the switch's tooltip says so
- Updated to M33kAuras 5.20.7-rg4-m103, which keeps icon cooldowns from erroring when their visibility is secret (not yet seen in game)

### Bug Fixes

- On icons drawn by Blizzard, the swipe sits under the aura's glows and borders, as it does on Everything Auras' own icons
- Blizzard-drawn auras keep their frame strata when the game makes it secret (not yet tested in game with a secret frame strata)
- Picking several auras whose Author Options color differs no longer errors, and the color shows white
- Author Options color descriptions read the right option
- Pasting settings onto a group refreshes its auras' thumbnails at once

## [0.7.1-beta] - 2026-12-02

Everything in this version is for both Retail and WoW Forever, unless a line says otherwise.

### Improvements

- The Crowd Controlled trigger handles the loss-of-control details the game now keeps secret. Its type and interrupt school filters cannot match while those details are secret, and its options say so (not yet tested in game during a stun)
- Automated chat messages set to Emote are sent only inside instances, like Say and Yell
- Updated to M33kAuras 5.20.7-rg4-m102

### Bug Fixes

- On Retail, the raid difficulties added in 12.1.7 no longer print an "Unknown difficulty id found" message at login
- Picking or moving an aura in the options no longer errors when its frame strata is secret (not yet tested in game with a secret frame strata)

## [0.7.0-beta] - 2026-11-26

Everything in this version is for both Retail and WoW Forever, unless a line says otherwise.

### New Features

- Blizzard draws Texture, Text and Progress Texture auras, in combat too. It draws a texture while the aura is there, a text with one %p, %s or %n and fixed words around it, and a progress texture filled straight or round. Blizzard Draws This Texture, This Text and This Progress Texture are on by default wherever they work, for new auras and the ones you already have (an aura you already had starts once Everything Auras knows its spell IDs)
- Dynamic groups set to Sort None are laid out by Blizzard when it can draw every aura in them, growing left, right, up, down, centered or in a grid from a corner, so an aura that drops mid-fight leaves no gap
- An Auto-Clone aura in such a group becomes a list of every match, the one ending soonest first, up to the group's Limit when it is the group's only aura
- An icon set to Show On Always shows its missing look, and Blizzard draws the aura over it while it is there, in combat too. This works when the missing look is the icon itself, desaturated, dimmed or recolored, and not inside a dynamic group
- Blizzard draws an aura that names no spell, with Name(s) and Exact Spell ID(s) unticked, narrowed by its filters, debuffs on you included (debuffs on your pet or group not yet tested in game)
- Icon and bar timers drawn by Blizzard use the aura's own time format, and Remaining Time conditions that color or hide the timer keep working in combat
- Glows that are always on, all four types, and Square Full White borders, plain or colored by Debuff Type, are drawn by Blizzard
- On WoW Forever, ForeverAuras' Modern Aura Groups import as dynamic groups. One that holds another group keeps the fixed row (not yet tested in game)

### Improvements

- Filters for a Total Time of at most a number, a Debuff Type of Magic, Curse, Disease, Poison or Bleed, cast by you, and not stealable or not a boss aura, keep an aura drawn by Blizzard (stealable or boss set to yes not yet tested in game)
- Color conditions other than Remaining Time reach Blizzard's timer out of combat and hold in combat
- Blizzard's glow follows an icon that a condition resizes
- A group member that loads in combat, such as one set to Load: In Combat, joins Blizzard's layout mid-fight with its timer

### Bug Fixes

- Icons drawn by Blizzard show their swipe, which was hidden under the icon picture
- A text switched off in an aura's settings no longer shows on Blizzard's copy
- Blizzard-drawn auras in a scaled group draw their texts, glows and borders at the group's scale
- Blizzard now shows the aura with the least time left, and an aura that never ends last, instead of your own aura first. An aura whose Preferred Match is not Least remaining time is drawn by Everything Auras, because Blizzard could show a different aura than the trigger
- Moving a Blizzard-drawn aura into a group that Blizzard cannot lay out keeps its Tooltip on Mouseover (not yet tested in game)
- An aura set to Show If Unit Does Not Exist is drawn by Everything Auras again, so it still shows with no unit (not yet tested in game)

## [0.6.1-beta] - 2026-11-16

Everything in this version is for Retail. Nothing changes on WoW Forever.

### New Features

- Bag Space trigger: free, used and total slots and free space, for all bags or general bags. Your reagent bag counts as a general bag, the same as on your backpack button (specialty bags not yet tested in game)
- Equipment Durability trigger: overall and lowest durability, broken items, and the most worn item's name
- Range Check, Spell in Range and Spell in Range (Action Bar) triggers, in and out of combat (tested on my target at a training dummy, not yet in dungeons, raids or PvP)
- Tracking trigger for your tracking spells and map filters, with Any Tracking Spell for when none of your tracking spells is on (not yet tested in game with none on)
- Load Flag load option, set and read from custom code with SetLoadFlag, SetLoadFlags and LoadFlag
- Money triggers can check gold, silver and copper

### Improvements

- Imported auras that use Range Check, a Load Flag, or Money's total, silver or copper filters now work instead of carrying a warning

## [0.6.0-beta] - 2026-11-13

Everything in this version is for WoW Forever. Nothing changes on Retail.

### New Features

- Bag Space trigger: free, used and total slots and free space, for all bags or general bags (specialty bags not yet tested in game)
- Equipment Durability trigger: overall and lowest durability, broken items, and the most worn item's name
- Ammo trigger: the ammo in your bags, all of it or by item ID (ammo in the ammo slot not yet tested in game)
- Range Check, Spell in Range and Spell in Range (Action Bar) triggers, in and out of combat
- Tracking trigger for your tracking spells and map filters, with Any Tracking Spell for when none of your tracking spells is on
- Role trigger for your assigned group role (not yet tested in game with a role assigned)
- Specialization load option: an aura loads for the talent tree with 21 or more points and the most points, the tree further left on a tie. Click a tree once to load for it, twice to never load for it (tested in game below 21 points only)
- Load Flag load option, set and read from custom code with SetLoadFlag, SetLoadFlags and LoadFlag
- Money triggers can check gold, silver and copper
- Stance/Form/Aura can check a form by its form ID (shapeshift forms and stances not yet tested in game)
- Weapon Enchant has an Enchant Type: Any, Imbue, or Oil, Stone or Poison (imbues not yet tested in game)

### Improvements

- Imported auras with a talent spec setting now load by talent tree, as above, instead of loading for every tree. Until a tree has 21 or more points, an aura set to load for a spec stays unloaded
- Imported Cooldown Manager triggers become standard triggers. The aura's note names any extra spells, and its warning names settings that did not carry over
- Imported Modern Aura Groups are laid out as a fixed row
- Imported custom code that calls AuraOverlay, WatchSwingTimer or GetSwingTimerInfo now works, and the options send their open and close events to custom code
- After you import a ForeverAuras string, a summary lists what was converted and which auras still have a warning
- /fa opens Everything Auras when no other addon uses it at login

## [0.5.1-beta] - 2026-11-10

### Improvements

- An ignore list of exact spell IDs no longer stops Blizzard from drawing the icon
- Imported auras now name what Everything Auras cannot do yet, such as functions their custom code calls or a Load Flag, and Health filters it has to ignore because health is secret, instead of dropping them silently

### Bug Fixes

- Imported ForeverAuras Aura (Modern) triggers with Total Time set to "=" now keep that filter
- Imported Aura (Modern) triggers keep Own Only
- Spell names typed into an imported Aura (Modern) trigger are kept, and its ignored spell IDs carry over
- Auras you imported before this update get these fixes at your next login
- Imported swing timers keep their off hand or ranged setting (ranged not yet tested in game)
- Updated the bundled LibRangeCheck-3.0 to its newest version, which adds a fix for WoW Forever

## [0.5.0-beta] - 2026-11-07

### New Features

- Spell cooldown auras keep a time left in combat, learned the last time you used the spell out of combat. Conditions, the trigger's Remaining Time and sorting by time left work mid-fight, and the estimate never plays sounds, sends chat, runs custom code or shows glows
- Blizzard Draws This Bar on Progress Bars: Blizzard draws the bar, its icon, its name and its time in combat too
- A text that shows only %s becomes Blizzard's stack count on auras Blizzard draws
- Blizzard can draw buffs on your pet and on a party or raid member set as a Specific Unit (not yet tested in game)

### Improvements

- Blizzard Draws This Icon and Blizzard Draws This Bar are on by default, also for auras you already have, unless you turned them off. An existing aura starts once Everything Auras knows its spell IDs, from the options or from seeing the buff out of combat
- A spell ID typed in Name(s) gives Blizzard every rank of that spell on WoW Forever too

## [0.4.0-beta] - 2026-11-01

### New Features

- Everything Auras now runs on Retail as well as WoW Forever
- On Retail, auras Blizzard never hides stay exact in combat, and Browse never-secret auras on the Trigger tab lists them
- Retail has its own What's New and its own wording on the In Combat page

### Improvements

- Premade Auras and Apply Template stay off on Retail, because their data predates Midnight
- Removed three optional dependencies that nothing in Everything Auras uses

## [0.3.3-beta] - 2026-10-18

### Bug Fixes

- Auras with Show On set to Always no longer stay dimmed after combat when the buff ran out during the fight
- A change to your group during combat no longer clears the buffs your Player auras show
- A seal swapped at the very start of a fight replaces the old one right away
- Hovering the icon of a buff you recast in combat shows that spell's tooltip
- The Global Cooldown trigger no longer stays on screen for a whole fight
- Custom triggers whose Duration Info returns secret values, such as UnitHealth, no longer cause Lua errors
- When Everything Auras switches off an aura's custom code after repeated errors, its custom animations stop erroring too, and a new aura with a deleted aura's name no longer starts with its custom code off
- Blizzard Draws This Icon keeps all of its spell ranks while the options rebuild their spell list after an update

## [0.3.2-beta] - 2026-10-18

### New Features

- Character Stats triggers can check your Holy, Fire, Nature, Frost, Shadow and Arcane resistances, the same values your character window shows
- Unit Characteristics triggers can check a unit's creature family

### Improvements

- The options keep their spell list between sessions instead of rebuilding it the first time you open them in each session
- The Browse never-secret buttons are gone, since WoW Forever has no never-secret auras, cooldowns or casts
- Power Type lists only Mana, Rage, Focus, Energy and Combo Points
- The texture picker lists the Everything Auras logo
- Updated to M33kAuras 5.20.7-rg4-m101

### Bug Fixes

- With Use Display Info Id on, Model auras no longer offer the unit model and the model picker, which do not apply to display IDs
- Two Blizzard spark textures that WoW Forever does not have are no longer listed

## [0.3.1-beta] - 2026-10-17

### Bug Fixes

- The 0.3.0-beta download had a broken copy of one bundled library (Archivist), which caused a Lua error at login. Bundled libraries are now packaged exactly as they are

## [0.3.0-beta] - 2026-10-16

### New Features

- Blizzard Draws This Icon: on an Icon aura with one Aura trigger on Player, Target or Focus (not debuffs on you), Blizzard draws the icon, swipe and timer, in combat too, the moment the aura changes. The aura's own texts, borders and glows hide while Everything Auras is unsure
- Its On Show and On Hide sound files play through Blizzard, so they play in combat too. Blizzard stops a sound after 5 seconds, and with Own Only set the aura keeps its own sounds
- On Target or Focus, Blizzard draws buffs only on friendly units and debuffs only on enemies. Otherwise Everything Auras draws the icon as usual
- ForeverAuras' Aura (Modern) icons that Blizzard can draw have it switched on, also the ones you imported before, and their note says so

### Improvements

- Item triggers list the Ammo and Ranged slots, and no longer list profession slots WoW Forever doesn't have
- What's New and the In Combat page describe icons Blizzard draws

### Bug Fixes

- The cast tracking behind estimated buffs no longer keeps casts that ended out of combat or failed
- An unused file is no longer included in the download

## [0.2.0-beta] - 2026-10-13

The first public beta of Everything Auras, a modified fork of WeakAuras for WoW Forever, built on M33kAuras.

### New Features

- WeakAuras on WoW Forever, with its own saved auras, settings and commands (/eauras, plus /wa and /ea when no other addon uses them)
- Imports from WeakAuras, M33kAuras and ForeverAuras. ForeverAuras' "Aura (Modern)" triggers become standard Aura triggers matched by spell name, its spec restrictions become class restrictions, and its media paths point at the same files
- In combat, an aura Forever hides stays shown as last known, dimmed with a corner marker, and your own buffs start over from your casts. Nothing unsure plays a sound, glows or sends chat
- Warnings on auras that use the combat log, secret health values or functions Forever lacks, and stand-ins for older Classic functions inside custom code
- An aura whose custom code causes 10 Lua errors in a session has that code switched off, with a button to turn it back on
- The Everything Auras window (In Combat, General and About), What's New, an options window in the same look as my other addons, and its own logo
