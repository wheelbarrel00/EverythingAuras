-- Everything Auras 0.3.0: the "Blizzard Draws This Icon" switch and the rank IDs it stores from the spell cache.
local testsDir = arg[0]:match("^(.*)[/\\][^/\\]*$") or "."
package.path = testsDir .. "/?.lua;" .. package.path
local T = require("helpers")

local cache = { ["Seal of Righteousness"] = { [21084] = 1, [20287] = 1, [20154] = 1 }, ["Seal of the Crusader"] = { [21082] = 1 } }
local callbacks = { events = {} }
function callbacks:RegisterCallback(event, handler)
  self.events[event] = self.events[event] or {}
  table.insert(self.events[event], handler)
end
local function Fire(event, ...)
  for _, handler in ipairs(callbacks.events[event] or {}) do
    handler(event, ...)
  end
end

local qualifies = true
local retail, spellNames = false, {}
local corePrivate = {
  callbacks = callbacks,
  regionOptions = {
    icon = { create = function() return { icon = { color = { order = 1 } } } end },
    aurabar = { create = function() return { aurabar = { texture = { order = 1 } } } end },
    text = { create = function() return { text = { displayText = { order = 1 } } } end },
  },
  EANativeQualifies = function()
    if qualifies then
      return true
    end
    return false, "Needs exactly one trigger."
  end,
}
local options = {}
local timers, refreshed = {}, 0
local env = setmetatable({
  EverythingAuras = {
    IsLibsOK = function() return true end,
    IsRetail = function() return retail end,
    SafeToNumber = function(input)
      local nr = tonumber(input)
      return nr and nr < 2147483648 and nr or nil
    end,
    L = setmetatable({}, { __index = function(_, k) return k end }),
    doubleWidth = 2,
    spellCache = { GetSpellsMatching = function(name) return cache[name] end },
  },
  C_Spell = { GetSpellName = function(id)
    assert(id < 2147483648, "the C API takes only 32-bit values")
    return spellNames[id]
  end },
  tinsert = table.insert,
  C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
}, { __index = _G })
local chunk = assert(loadfile(T.repoRoot .. "/EverythingAurasOptions/EA/NativeOptions.lua"))
local ok, err = pcall(setfenv(chunk, env), "EverythingAurasOptions", options)
T.expect(ok, "the file loads before the options have Private" .. (ok and "" or (": " .. tostring(err))))
options.Private = corePrivate
options.savedVars = { odb = { rebuilding = true, needsRebuild = true } }
corePrivate.EANativeRefresh = function() refreshed = refreshed + 1 end
corePrivate.db = { displays = {
  Old = { regionType = "icon", eaNative = true, triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } },
  Kept = { regionType = "icon", eaNative = true, eaNativeIds = { 1 },
    triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } },
  Off = { regionType = "icon", eaNative = false, triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } },
} }
for _, fn in ipairs(options.registerRegions) do
  fn()
end

T.section("Ranks for auras switched on by default (0.5.0 scan)")
local displays = corePrivate.db.displays
T.expect(#timers == 1 and displays.Old.eaNativeIds == nil, "while the spell list is still building, the pass waits")
options.savedVars.odb = { rebuilding = false, needsRebuild = false }
timers[1]()
T.expect(displays.Old.eaNativeIds and table.concat(displays.Old.eaNativeIds, ",") == "20154,20287,21084",
  "once it is complete, an aura with no stored ranks gets them")
T.expect(displays.Kept.eaNativeIds[1] == 1 and #displays.Kept.eaNativeIds == 1 and displays.Off.eaNativeIds == nil,
  "a stored list and a switched-off aura are left alone")
T.expect(refreshed == 1, "and the drawing is refreshed once")
options.savedVars = nil

T.section("The switch")
local data = { regionType = "icon", triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } }
local result = corePrivate.regionOptions.icon.create("Seal", data)
local option = result.icon.eaNative
T.expect(option and option.type == "toggle" and option.name() == "Blizzard Draws This Icon" and option.order < 1,
  "an Icon gets the switch at the top of Icon Settings")
T.expect(not option.desc():find("Not available", 1, true), "available: no reason in the tooltip")
T.expect(not option.desc():find("Show On Always", 1, true) and not option.desc():find("Total Time", 1, true),
  "no Show On Always or Total Time note when the trigger uses neither")
data.triggers[1].trigger.matchesShowOn = "showAlways"
data.triggers[1].trigger.useTotal = true
T.expect(option.desc():find("missing look", 1, true) and option.desc():find("lasts until canceled", 1, true),
  "Show On Always and a Total Time limit each add their note (0.7.0)")
data.triggers[1].trigger.matchesShowOn, data.triggers[1].trigger.useTotal = nil, nil
T.expect(option.desc():find("except on an aura that names no spell, shows always or watches nameplates", 1, true),
  "the sound sentence names the auras whose sounds stay their own (0.7.0 scan)")
T.expect(option.desc():find("a named buff only on friendly units", 1, true), "the reaction rule is for named auras")
T.expect(not option.desc():find("never ends last", 1, true), "one named aura gets no note about which aura shows")
T.expect(not option.desc():find("nameplate addon", 1, true), "no nameplate note off nameplates")
data.triggers[1].trigger.unit = "nameplate"
T.expect(option.desc():find("X Offset and Y Offset move them", 1, true), "on nameplates the tooltip says how to move icons")
data.triggers[1].trigger.unit = "player"
data.triggers[1].trigger.useName = nil
T.expect(option.desc():find("never ends last", 1, true), "an aura that names none says which one Blizzard shows")
data.triggers[1].trigger.useName = true
T.expect(option.disabled == nil, "never disabled, so its tooltip always shows (a disabled checkbox gets no mouse-over in game)")
qualifies = false
T.expect(option.name():find("(not available)", 1, true) and option.name():find("^|cff808080"), "unavailable: gray label marked not available")
T.expect(option.desc():find("Needs exactly one trigger.", 1, true), "unavailable: the reason is in the tooltip")
qualifies = true
local group = corePrivate.regionOptions.icon.create("Group", { controlledChildren = {} })
T.expect(group.icon.eaNative == nil, "not offered for a selection of several auras")

T.section("On by default, ticked only where it works (0.5.0)")
data.eaNative = true
T.expect(option.get() == true, "on and drawable: ticked")
qualifies = false
T.expect(option.get() == false, "on but not drawable yet: unticked, so it never looks like Blizzard draws it")
qualifies = true
data.eaNative = false
T.expect(option.get() == false, "switched off: unticked")
data.eaNative = nil
T.expect(option.set == nil, "setting it is left to the Display tab's own setter")

T.section("Progress bars (0.5.0)")
local barData = { regionType = "aurabar", eaNative = true,
  triggers = { { trigger = { useName = true, auranames = { "Seal of the Crusader" } } } } }
local barOption = corePrivate.regionOptions.aurabar.create("Bar", barData).aurabar.eaNative
T.expect(barOption and barOption.name() == "Blizzard Draws This Bar" and barOption.get() == true,
  "a Progress Bar gets its own switch, on by default")
T.expect(barOption.desc():find("%n or %p", 1, true) and barOption.desc():find("%s becomes", 1, true)
  and barOption.desc():find("on by default", 1, true), "its tooltip names the texts Blizzard fills and the default")
Fire("Add", "Bar", "Bar", barData)
T.expect(table.concat(barData.eaNativeIds or {}, ",") == "21082", "a bar stores its ranks too")
local textOption = corePrivate.regionOptions.text and corePrivate.regionOptions.text.create("Words",
  { regionType = "text", triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } }).text
textOption = textOption and textOption.eaNative
T.expect(textOption and not textOption.desc():find("%s becomes", 1, true) and not textOption.desc():find("Square Full White", 1, true),
  "a Text's tooltip leaves out sub-texts, glows and borders, which a Text cannot have")

T.section("Rank IDs from the spell cache")
data.eaNative = true
Fire("Add", "Seal", "Seal", data)
T.expect(table.concat(data.eaNativeIds, ",") == "20154,20287,21084", "every rank of the name, sorted")
local stored = data.eaNativeIds
Fire("Add", "Seal", "Seal", data)
T.expect(data.eaNativeIds == stored, "an unchanged list is left as it is")
data.triggers[1].trigger.auranames = { "Seal of Righteousness", "Seal of the Crusader", "6673", "" }
Fire("Add", "Seal", "Seal", data)
T.expect(table.concat(data.eaNativeIds, ",") == "20154,20287,21082,21084", "several names, spell IDs typed as names skipped")
data.triggers[1].trigger.auranames = { "Not Cached Yet" }
Fire("Add", "Seal", "Seal", data)
T.expect(#data.eaNativeIds == 4, "a cache with nothing yet keeps the stored list")
options.savedVars = { odb = { rebuilding = true, needsRebuild = true } }
data.triggers[1].trigger.auranames = { "Seal of Righteousness" }
cache["Seal of Righteousness"] = { [20154] = 1 }
Fire("Add", "Seal", "Seal", data)
T.expect(#data.eaNativeIds == 4, "while the cache rebuilds, a stored list is not replaced by the ranks scanned so far")
local fresh = { regionType = "icon", eaNative = true,
  triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } }
Fire("Add", "Fresh", "Fresh", fresh)
T.expect(fresh.eaNativeIds and fresh.eaNativeIds[1] == 20154, "an aura with no stored list still gets what the cache has")
options.savedVars.odb = { rebuilding = false, needsRebuild = false }
cache["Seal of Righteousness"] = { [21084] = 1, [20287] = 1, [20154] = 1 }
Fire("Add", "Seal", "Seal", data)
T.expect(table.concat(data.eaNativeIds, ",") == "20154,20287,21084", "after the rebuild the full list is stored again")
local off = { regionType = "icon", triggers = { { trigger = { useName = true, auranames = { "Seal of Righteousness" } } } } }
Fire("Add", "Off", "Off", off)
T.expect(off.eaNativeIds == nil, "nothing is stored while the switch is off")

T.section("A spell ID in Name(s), on both clients since the Forever launch check")
cache["Divine Steed"] = { [221885] = 1, [190784] = 1, [221883] = 1 }
spellNames[190784] = "Divine Steed"
local function SteedAura(entry)
  return { regionType = "icon", eaNative = true, triggers = { { trigger = { useName = true, auranames = { entry } } } } }
end
local forever = SteedAura("190784")
Fire("Add", "Forever", "Forever", forever)
T.expect(forever.eaNativeIds and table.concat(forever.eaNativeIds, ",") == "190784,221883,221885",
  "Forever: a spell ID now stores every ID of its name as well")
retail = true
local steed = SteedAura("190784")
Fire("Add", "Steed", "Steed", steed)
T.expect(steed.eaNativeIds and table.concat(steed.eaNativeIds, ",") == "190784,221883,221885",
  "retail: every ID of that spell's name, because the trigger matches the name")
local byName = SteedAura("Divine Steed")
Fire("Add", "ByName", "ByName", byName)
T.expect(table.concat(byName.eaNativeIds, ",") == "190784,221883,221885", "retail: a typed name gives the same list")
local unknown = SteedAura("999999")
Fire("Add", "Unknown", "Unknown", unknown)
T.expect(unknown.eaNativeIds == nil, "retail: a spell ID with no name stores nothing")
local tooBig = SteedAura("2147483648")
Fire("Add", "TooBig", "TooBig", tooBig)
T.expect(tooBig.eaNativeIds == nil, "retail: a number past 32 bits never reaches the C API")
T.finish()
