-- Everything Auras 0.3.0: the real EA/Native.lua and EA/Migrate.lua against a stub of Blizzard's AuraContainer.
local testsDir = arg[0]:match("^(.*)[/\\][^/\\]*$") or "."
package.path = testsDir .. "/?.lua;" .. package.path
local T = require("helpers")

local world = { secret = false, paused = false, created = {}, sounds = {}, nextSound = 0, failContainer = false,
  units = { target = "enemy" } }

-- Plain fields must read as nil, because Native.lua tests fields such as region.eaNativeRecord.
local function Object(fields)
  local object = fields or {}
  object.calls = object.calls or {}
  return setmetatable(object, { __index = function(self, key)
    if type(key) ~= "string" or not key:find("^%u") then
      return nil
    end
    return function(_, ...)
      local list = self.calls[key] or {}
      self.calls[key] = list
      list[#list + 1] = { ... }
    end
  end })
end

local function Last(object, method)
  local list = object.calls[method]
  return list and list[#list]
end

local function Count(object, method)
  return object.calls[method] and #object.calls[method] or 0
end

local function Record(object, method, ...)
  local list = object.calls[method] or {}
  object.calls[method] = list
  list[#list + 1] = { ... }
end

-- Like a game texture, alpha and the vertex color's alpha are one value (FloatingChatFrame.lua:550, 1151).
local function NewWidget(parent)
  local widget = Object({ parent = parent, alpha = 1, visible = true, color = { 1, 1, 1 } })
  widget.GetParent = function(self) return self.parent end
  widget.IsShown = function(self) return self.visible end
  widget.GetEffectiveScale = function(self) return self.scale or 1 end
  widget.SetAlpha = function(self, alpha) self.alpha = alpha end
  widget.SetVertexColor = function(self, r, g, b, a)
    Record(self, "SetVertexColor", r, g, b, a)
    self.color = { r, g, b }
    self.alpha = a or 1
  end
  widget.GetVertexColor = function(self) return self.color[1], self.color[2], self.color[3], self.alpha end
  widget.Show = function(self) self.visible = true end
  widget.Hide = function(self) self.visible = false end
  widget.SetShown = function(self, shown) self.visible = shown and true or false end
  widget.SetFrameLevel = function(self, level) self.level = level end
  widget.CreateTexture = function(self, _, layer)
    local texture = NewWidget(self)
    texture.layer = layer
    return texture
  end
  widget.CreateFontString = function(self) return NewWidget(self) end
  return widget
end

world.uiParent = NewWidget(nil)

local function NewContainer()
  local container = NewWidget(nil)
  container.shown = true
  container.Hide = function(self) self.shown = false end
  container.SetShown = function(self, shown) self.shown = shown end
  container.SetUnit = function(self, unit)
    self.unit = unit
    local list = self.calls.SetUnit or {}
    self.calls.SetUnit = list
    list[#list + 1] = { unit }
  end
  container.AddAuraSlot = function(self, key, filter, options)
    if world.failSlot then
      error("slot failed")
    end
    self.slot = { key = key, filter = filter, options = options }
    local button = NewWidget(self)
    button.mouse = true
    button.EnableMouse = function(b, on) b.mouse = on end
    button.SetIcon = function(b, texture) b.iconWidget = texture end
    button.SetDurationCooldown = function(b, cooldown) b.cooldownWidget = cooldown end
    button.SetApplicationCount = function(b, count) b.countWidget = count end
    button.SetDurationBar = function(b, bar, barOptions) b.barWidget, b.barOptions = bar, barOptions end
    button.SetSpellName = function(b, text) b.nameWidget = text end
    button.SetDurationText = function(b, text) b.timerWidget = text end
    options.initializeFrame(button)
    self.button = button
    return button
  end
  return container
end

local function CreateFrame(kind, _, parent, template)
  world.frameCount = (world.frameCount or 0) + 1
  if kind == "AuraContainer" then
    if world.failContainer then
      error("no AuraContainer")
    end
    local container = NewContainer()
    container.template = template
    world.created[#world.created + 1] = container
    return container
  end
  local frame = NewWidget(parent)
  frame.kind = kind
  frame.RegisterEvent = function(self, event) self.events = self.events or {}; self.events[event] = true end
  frame.SetScript = function(self, name, handler) self.scripts = self.scripts or {}; self.scripts[name] = handler end
  if parent and parent == world.uiParent then
    world.lastTopFrame = frame
  end
  return frame
end

local auras, regions, errors = {}, {}, {}
local private = {
  frames = {},
  loaded = {},
  regionTypes = {
    icon = { modify = function(_, region, data)
      region.modified = data.id
      if region.watchText then
        region.textShownAtModify = region.watchText.visible
      end
    end },
    aurabar = { modify = function(_, region, data)
      region.modified = data.id
      if region.watchText then
        region.textShownAtModify = region.watchText.visible
      end
    end },
  },
  RunConditions = function(region) region.conditionsRun = (region.conditionsRun or 0) + 1 end,
  Pause = function() world.paused = true end,
  callbacks = { events = {} },
  UIDtoID = function(uid) return uid end,
  TraverseParents = function(data)
    return coroutine.wrap(function()
      local current = data
      while current.parent do
        local parent = auras[current.parent]
        coroutine.yield(parent)
        if not parent then return end
        current = parent
      end
    end)
  end,
}
function private.callbacks:RegisterCallback(event, handler)
  self.events[event] = self.events[event] or {}
  table.insert(self.events[event], handler)
end
function private.callbacks:Fire(event, ...)
  for _, handler in ipairs(self.events[event] or {}) do
    handler(event, ...)
  end
end

local env = setmetatable({
  EverythingAuras = {
    IsLibsOK = function() return true end,
    IsForever = function() return false end,
    SafeToNumber = function(v) local n = tonumber(v) return n and n < 2147483648 and n > -2147483649 and n or nil end,
    L = setmetatable({}, { __index = function(_, key) return key end }),
    GetData = function(id) return auras[id] end,
    GetRegion = function(id) return regions[id] end,
    IsPaused = function() return world.paused end,
  },
  C_Secrets = { ShouldAurasBeSecret = function() return world.secret end },
  C_Spell = { GetSpellInfo = function(name) if name == "Seal of Righteousness" then return { spellID = 20293 } end end,
    GetSpellTexture = function(id) return id and 900000 + id or nil end },
  UnitExists = function(unit) return world.units[unit] ~= nil end,
  UnitCanAssist = function(_, unit) return world.units[unit] == "friend" end,
  UnitIsPlayerControlledOrGroupMember = function(unit) return unit == "player" end,
  C_UnitAuras = {
    AddAuraSound = function(trigger, info)
      if world.secret and world.soundLockedWhileSecret then
        return nil
      end
      world.nextSound = world.nextSound + 1
      world.sounds[world.nextSound] = { trigger = trigger, info = info }
      return world.nextSound
    end,
    RemoveAuraSound = function(handle) world.sounds[handle] = nil end,
  },
  Enum = { UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 },
    StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 } },
  CreateFrame = CreateFrame,
  UIParent = world.uiParent,
  STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF",
  issecretvalue = function() return false end,
  geterrorhandler = function() return function(err) errors[#errors + 1] = err end end,
  hooksecurefunc = function(object, method, hook)
    local original = object[method]
    object[method] = function(...)
      original(...)
      hook(...)
    end
  end,
  wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
for _, file in ipairs({ "EverythingAuras/EA/Native.lua", "EverythingAuras/EA/Migrate.lua" }) do
  local chunk = assert(loadfile(T.repoRoot .. "/" .. file))
  setfenv(chunk, env)("EverythingAuras", private)
end
local modify = private.regionTypes.icon.modify
local events = private.frames["Everything Auras Native Icons"]

local function NewRegion(id)
  local region = NewWidget(nil)
  region.id, region.cloneId, region.regionType = id, "", "icon"
  region.icon = NewWidget(region)
  region.icon.GetTexCoord = function() return 0.1, 0.1, 0.1, 0.9, 0.9, 0.1, 0.9, 0.9 end
  region.icon.GetDesaturation = function() return 0 end
  region.GetColor = function() return 1, 1, 1, 1 end
  region.cooldown = NewWidget(region)
  region.cooldown.Hide = function(self) self.hidden = true end
  region.cooldown.Show = function(self) self.hidden = false end
  -- Like RegionPrototype.lua:619, which reads state.progressType: a region that is not showing has no state.
  region.UpdateProgress = function(self)
    if not self.state then
      error("attempt to index local 'state' (a nil value)")
    end
    Record(self, "UpdateProgress")
  end
  region.GetFrameLevel = function() return 10 end
  region.GetFrameStrata = function() return "MEDIUM" end
  region.UpdateTime = function(self) self.cooldown:Show() end
  region.UpdateEffectiveInverse = function(self) self.cooldown:Show() end
  region.subRegions = {}
  regions[id] = region
  return region
end

local function NewAura(id, trigger, extra)
  local data = { id = id, uid = id, regionType = "icon", eaNative = true, alpha = 1, cooldown = true,
    triggers = { { trigger = trigger } }, actions = {} }
  for key, value in pairs(extra or {}) do
    data[key] = value
  end
  auras[id] = data
  return data
end

local function Seal(extra)
  return NewAura("Seal", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
    auranames = { "Seal of Righteousness" } }, extra)
end

local function Add(data)
  local region = regions[data.id] or NewRegion(data.id)
  modify(nil, region, data)
  return region
end

T.section("Which auras Blizzard can draw")
local qualifies = private.EANativeQualifies
local base = { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Seal" } }
local function With(changes)
  local trigger = {}
  for k, v in pairs(base) do trigger[k] = v end
  for k, v in pairs(changes) do trigger[k] = v end
  return NewAura("Q", trigger)
end
T.expect(qualifies(With({})), "a player buff by name qualifies")
T.expect(qualifies(With({ unit = "target", debuffType = "HARMFUL" })), "a debuff on the target qualifies (probe N1a)")
T.expect(not qualifies(With({ debuffType = "HARMFUL" })), "a debuff on you does not (probe N8)")
T.expect(not qualifies(With({ unit = "group" })), "group units do not")
T.expect(not qualifies(With({ debuffType = "BOTH" })), "buff and debuff together do not")
T.expect(not qualifies(With({ matchesShowOn = "showOnMissing" })), "Missing does not")
T.expect(not qualifies(With({ showClones = true })), "Auto-Clone does not")
T.expect(not qualifies(With({ useStacks = true })), "a stacks filter does not")
T.expect(qualifies(With({ use_stealable = false })), "a stealable, boss or cast by you filter qualifies, even when false (0.7.0)")
T.expect(not qualifies(With({ auranames = { "" } })), "no names or IDs does not")
local two = With({})
two.triggers[2] = { trigger = { type = "aura2" } }
T.expect(not qualifies(two), "a second trigger does not")
auras.DG = { id = "DG", regionType = "dynamicgroup" }
local inGroup = With({})
inGroup.parent = "DG"
T.expect(not qualifies(inGroup), "inside a dynamic group it does not")
auras.Plain = { id = "Plain", regionType = "group", parent = "DG" }
inGroup.parent = "Plain"
T.expect(not qualifies(inGroup), "nor in a group inside a dynamic group")
local ok, reason = qualifies(With({ debuffType = "HARMFUL" }))
T.expect(not ok and type(reason) == "string" and reason ~= "", "a refusal carries its reason for the tooltip")

T.section("Building the slot")
private.loaded.Seal = true
local data = Seal({ eaNativeIds = { 20154, 20287 } })
data.triggers[1].trigger.ownOnly = true
local region = Add(data)
local container = world.created[#world.created]
T.expect(container and container.template == "CustomAuraContainerTemplate", "one container from Blizzard's template")
T.expect(container.slot.filter == "HELPFUL|PLAYER", "own only becomes the PLAYER filter")
local ids = container.slot.options.candidateFilters.includeSpellIDs
T.expect(ids[20293] and ids[20154] and ids[20287], "names give the known rank plus the stored ranks")
T.expect(container.unit == "player" and Count(container, "SetEditModePreviewEnabled") == 1, "unit set, Edit Mode fakes off (probe N9)")
local button = container.button
T.expect(button.iconWidget and button.cooldownWidget, "icon and cooldown handed to Blizzard")
T.expect(button.mouse == false, "the button never eats clicks (probe N0)")
T.expect(container.level == 9 and button.level == 10, "the button lands on the region's own level")
T.expect(button.iconWidget.layer == "BACKGROUND" and button.cooldownWidget.level == 10,
  "the icon draws on BACKGROUND and the swipe on the button's level, over it like the aura's own icon")
T.expect(container.shown and region.eaNativeOn and not region.icon.visible, "loaded: Blizzard draws, Everything Auras' icon steps aside")
T.expect(region.modified == "Seal", "the region is modified as usual first")
region:UpdateTime()
T.expect(region.cooldown.hidden, "Everything Auras' own swipe stays hidden")
region:UpdateEffectiveInverse()
T.expect(region.cooldown.hidden, "also after an Inverse change sets the cooldown again (M33kAuras m103)")
T.expect(#errors == 0, "no errors")

T.section("Spell IDs")
local exact = NewAura("Exact", { type = "aura2", unit = "target", debuffType = "HARMFUL", useExactSpellId = true,
  auraspellids = { "5588", "x" } })
private.loaded.Exact = true
Add(exact)
local exactContainer = world.created[#world.created]
local exactIds = exactContainer.slot.options.candidateFilters.includeSpellIDs
T.expect(exactIds[5588] and exactContainer.unit == "target" and exactContainer.slot.filter == "HARMFUL", "exact IDs on the target")
local fa = NewAura("FA", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Unknown Spell" }, auraRankSpellIDs = { 111, 222 } })
private.loaded.FA = true
Add(fa)
local faIds = world.created[#world.created].slot.options.candidateFilters.includeSpellIDs
T.expect(faIds[111] and faIds[222], "ForeverAuras' rank lists count")
local ignored = NewAura("Ignored", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Unknown Spell" }, auraRankSpellIDs = { 111, 222, 333 }, useIgnoreExactSpellId = true,
  ignoreAuraSpellids = { "222" } })
T.expect(qualifies(ignored), "an ignore list of exact IDs still lets Blizzard draw")
T.expect(not qualifies(With({ useIgnoreName = true, ignoreAuranames = { "Seal" } })), "an ignore list by name does not")
private.loaded.Ignored = true
Add(ignored)
local ignoredIds = world.created[#world.created].slot.options.candidateFilters.includeSpellIDs
T.expect(ignoredIds[111] and ignoredIds[333] and not ignoredIds[222], "an ignored ID is left out of the slot's list")
local allIgnored = NewAura("AllIgnored", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Unknown Spell" }, auraRankSpellIDs = { 444 }, useIgnoreExactSpellId = true, ignoreAuraSpellids = { "444" } })
private.loaded.AllIgnored = true
local beforeIgnored = #world.created
local allIgnoredRegion = Add(allIgnored)
T.expect(#world.created == beforeIgnored and not allIgnoredRegion.eaNativeOn, "every ID ignored: no slot, Everything Auras draws it")
local typedOnly = NewAura("TypedOnly", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" }, auraRankSpellIDs = { "Seal of Righteousness" } })
private.loaded.TypedOnly = true
local beforeTyped = #world.created
local typedRegion = Add(typedOnly)
T.expect(#world.created == beforeTyped and not typedRegion.eaNativeOn, "a typed name in a rank list is not a known ID, so it waits")
local before = #world.created
local none = NewAura("None", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Nothing Known" } })
private.loaded.None = true
local noneRegion = Add(none)
T.expect(#world.created == before and not noneRegion.eaNativeOn, "no spell IDs: no slot at all, Everything Auras draws it (probe N0)")

T.section("Loaded, paused, unloaded")
private.Pause()
T.expect(not container.shown and not region.eaNativeOn and region.icon.visible, "options open: Everything Auras draws for the preview")
world.paused = false
private.callbacks:Fire("ScanForLoads")
T.expect(container.shown and region.eaNativeOn, "options closed: Blizzard draws again")
private.loaded.Seal = false
private.callbacks:Fire("ScanForLoads")
T.expect(not container.shown, "unloaded: hidden")
private.loaded.Seal = true
private.callbacks:Fire("ScanForLoads")
T.expect(container.shown, "loaded again: shown")

T.section("Changes reuse the slot")
data.triggers[1].trigger.ownOnly = nil
data.eaNativeIds = { 20154 }
private.callbacks:Fire("Add", data.uid, data.id, data)
T.expect(Last(container, "SetAuraSlotFilterString")[2] == "HELPFUL", "filter updated in place")
local updated = Last(container, "SetAuraSlotCandidateFilters")[2].includeSpellIDs
T.expect(updated[20154] and not updated[20287], "spell IDs updated in place")
data.eaNative = false
Add(data)
T.expect(not container.shown and region.icon.visible and not region.eaNativeOn, "switched off: Everything Auras draws again")
data.eaNative = true
Add(data)
T.expect(container.shown and #world.created == before, "switched on again: the same container")

T.section("Stack count (0.5.0, decision 24)")
local text = NewWidget(region)
local countSub = NewWidget(region)
countSub.type, countSub.text_text, countSub.text = "subtext", "%s", text
region.subRegions = { countSub }
Add(data)
T.expect(button.countWidget and button.countWidget.alpha == 1 and not text.visible, "Blizzard's count takes over the aura's %s text")
region.subRegions = {}
Add(data)
T.expect(text.visible and button.countWidget.alpha == 0, "without that text, the aura's own one is back and Blizzard's count is invisible")

T.section("Look")
private.callbacks:Fire("ScanForLoads")
private.callbacks:Fire("ScanForLoads")
T.expect(button.iconWidget.alpha == 1, "Blizzard's icon keeps full alpha through refreshes (it went invisible in game 2026-10-15)")
region.icon:SetVertexColor(1, 0, 0, 1)
T.expect(not region.icon.visible, "a color change does not bring Everything Auras' own icon back")
T.expect(button.iconWidget.calls.SetVertexColor and Last(button.iconWidget, "SetVertexColor")[1] == 1
  and Last(button.iconWidget, "SetVertexColor")[2] == 0, "color changes reach Blizzard's icon out of combat")
local calls = Count(button.iconWidget, "SetVertexColor")
world.secret = true
region.icon:SetVertexColor(0, 1, 0, 1)
T.expect(Count(button.iconWidget, "SetVertexColor") == calls, "while auras are secret nothing touches the locked button (probe N2)")
local styled = Count(button.iconWidget, "SetTexCoord")
Add(data)
T.expect(Count(button.iconWidget, "SetTexCoord") == styled, "a change while secret waits")
world.secret = false
events.scripts.OnEvent(events, "ADDON_RESTRICTION_STATE_CHANGED")
T.expect(Count(button.iconWidget, "SetTexCoord") > styled, "and is applied when auras are readable again")
data.useTooltip = true
Add(data)
T.expect(Last(button, "EnableMouseMotion")[1] == true and Last(button, "SetMouseClickEnabled")[1] == false, "Tooltip on Mouseover: Blizzard's tooltip, clicks pass through (probe N6)")
data.useTooltip = nil

T.section("Target changes")
local targetCalls = Count(exactContainer, "UpdateAllAuras")
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(Count(exactContainer, "UpdateAllAuras") == targetCalls + 1 and Count(container, "UpdateAllAuras") == 0, "a new target refreshes target slots only (probe N1b)")

T.section("Friend or enemy (Blizzard_AuraContainerUtil.lua:52-87)")
local exactRegion = regions.Exact
exact.actions = { start = { do_sound = true, sound = "Interface\\Alert.ogg" } }
Add(exact)
T.expect(exactRegion.eaNativeOn and not exactRegion.icon.visible and exactContainer.shown, "a debuff on an enemy target: Blizzard draws it")
T.expect(private.EANativeSound(exact, "start"), "and plays its sound")
world.units.target = "friend"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(not exactRegion.eaNativeOn and exactRegion.icon.visible and not exactContainer.shown,
  "a friendly target: Everything Auras draws the debuff icon itself, Blizzard's container hides, never two icons")
T.expect(not private.EANativeSound(exact, "start"), "and Everything Auras plays the sound itself")
world.units.target = "enemy"
events.scripts.OnEvent(events, "UNIT_FACTION", "target")
T.expect(exactRegion.eaNativeOn and not exactRegion.icon.visible and exactContainer.shown, "turning hostile hands it back to Blizzard")
exactRegion.state = { show = true }
world.units.target = "friend"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(Count(exactRegion, "UpdateProgress") >= 1, "a showing aura gets its own swipe back at once")
exactRegion.state = nil
world.units.target = "enemy"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
world.units.target = "friend"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
world.units.target = "enemy"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(#errors == 0 and exactRegion.eaNativeOn, "swapping targets while it is not showing raises no error (the re-scan's blocker)")
local enemyBuff = NewAura("EnemyBuff", { type = "aura2", unit = "target", debuffType = "HELPFUL", useExactSpellId = true,
  auraspellids = { "9" } })
private.loaded.EnemyBuff = true
local enemyBuffRegion = Add(enemyBuff)
T.expect(not enemyBuffRegion.eaNativeOn and enemyBuffRegion.icon.visible, "a buff on an enemy target: Everything Auras draws it")
-- Registering a sound while auras are secret was never measured (probe N5c), so assume it fails.
world.soundLockedWhileSecret = true
world.secret = true
world.units.target = "friend"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
world.units.target = "enemy"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(exactRegion.eaNativeOn and private.EANativeSound(exact, "start"), "a friend and back in combat keeps Blizzard's sound for the rest of the fight")
world.secret, world.soundLockedWhileSecret = false, false
world.units.target = "friend"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
local targetSounds = 0
for _, sound in pairs(world.sounds) do
  if sound.info.unitToken == "target" then
    targetSounds = targetSounds + 1
  end
end
T.expect(targetSounds == 0, "out of combat on a friend, Blizzard's sound for it is removed")
world.units.target = "enemy"
events.scripts.OnEvent(events, "UNIT_FLAGS", "target")
T.expect(exactRegion.eaNativeOn and private.EANativeSound(exact, "start"), "a reaction change through UNIT_FLAGS hands it back, sound included")

T.section("Learning a rank read out of combat")
region.states = { [1] = { show = true, spellId = 99999 } }
private.RunConditions(region, "Seal")
local learned = Last(container, "SetAuraSlotCandidateFilters")[2].includeSpellIDs
T.expect(learned[99999] and region.conditionsRun == 1, "a rank Everything Auras saw joins the slot's list")
region.states = { [1] = { show = true, spellId = 88888, eaUnsure = "lastKnown" } }
private.RunConditions(region, "Seal")
T.expect(not Last(container, "SetAuraSlotCandidateFilters")[2].includeSpellIDs[88888], "a guessed state teaches nothing")

T.section("Sounds")
data.actions = {
  start = { do_sound = true, sound = "Interface\\AddOns\\BigWigs\\Media\\Sounds\\Alert.ogg", sound_channel = "SFX" },
  finish = { do_sound = true, sound = " KitID", sound_kit_id = "8959" },
}
Add(data)
local added = 0
for _, sound in pairs(world.sounds) do
  if sound.trigger == 0 and sound.info.unitToken == "player" and sound.info.outputChannel == "SFX" then
    added = added + 1
  end
end
T.expect(added >= 2, "On Show registers Blizzard's sound for every rank")
T.expect(private.EANativeSound(data, "start") and not private.EANativeSound(data, "finish"), "a sound kit stays Everything Auras' own")
data.actions.finish = { do_sound = true, sound = " custom", sound_path = "Interface\\Custom.ogg" }
Add(data)
local removed = false
for _, sound in pairs(world.sounds) do
  removed = removed or (sound.trigger == 2 and sound.info.soundFileName == "Interface\\Custom.ogg")
end
T.expect(removed and private.EANativeSound(data, "finish"), "On Hide becomes Blizzard's Removed sound")
private.loaded.Seal = false
private.callbacks:Fire("ScanForLoads")
T.expect(next(world.sounds) == nil or not private.EANativeSound(data, "start"), "unloaded: Blizzard's sounds are removed")
local leftover = 0
for _, sound in pairs(world.sounds) do
  if sound.info.spellID and ids[sound.info.spellID] then
    leftover = leftover + 1
  end
end
T.expect(leftover == 0, "none left behind")
private.loaded.Seal = true
private.callbacks:Fire("ScanForLoads")
T.expect(private.EANativeSound(data, "start"), "loaded again: Blizzard's sound is back")
data.triggers[1].trigger.ownOnly = true
Add(data)
local playerSounds = 0
for _, sound in pairs(world.sounds) do
  if sound.info.unitToken == "player" then
    playerSounds = playerSounds + 1
  end
end
T.expect(playerSounds == 0 and not private.EANativeSound(data, "start"),
  "Own Only: Blizzard's sound cannot tell who cast the aura, so the aura keeps its own sound")
data.triggers[1].trigger.ownOnly = nil
Add(data)

T.section("Delete and reuse")
local reused = #world.created
private.callbacks:Fire("Delete", "Exact", "Exact")
T.expect(not exactContainer.shown, "a deleted aura's container hides")
local later = NewAura("Later", { type = "aura2", unit = "focus", debuffType = "HARMFUL", useExactSpellId = true, auraspellids = { "7" } })
private.loaded.Later = true
Add(later)
T.expect(#world.created == reused and exactContainer.unit == "focus" and exactContainer.shown, "a new aura reuses it out of combat")

T.section("Failure keeps the aura working")
world.failContainer = true
local broken = NewAura("Broken", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true, auraspellids = { "1" } })
private.loaded.Broken = true
local brokenRegion = Add(broken)
T.expect(not brokenRegion.eaNativeOn and brokenRegion.icon.visible, "no container: Everything Auras draws the icon itself")
world.failContainer = false
local errorsBefore = #errors
world.failSlot = true
local failing = NewAura("Failing", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true, auraspellids = { "2" } })
private.loaded.Failing = true
local failingRegion = Add(failing)
world.failSlot = false
private.callbacks:Fire("ScanForLoads")
private.callbacks:Fire("ScanForLoads")
T.expect(#errors == errorsBefore + 1 and not failingRegion.eaNativeOn and failingRegion.icon.visible,
  "a failure is reported once, then Everything Auras keeps drawing that icon until /reload")
table.remove(errors)

T.section("Region type change")
local changing = NewAura("Changing", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true, auraspellids = { "3" } })
private.loaded.Changing = true
Add(changing)
local changingContainer = world.created[#world.created]
changing.regionType = "aurabar"
private.callbacks:Fire("Add", "Changing", "Changing", changing)
T.expect(not changingContainer.shown, "turned into another region type: Blizzard's container hides")
local pooled = #world.created
local nextAura = NewAura("NextAura", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true, auraspellids = { "5" } })
private.loaded.NextAura = true
Add(nextAura)
T.expect(#world.created == pooled and changingContainer.shown, "and its container goes back to the pool")

T.section("Built in combat")
world.secret = true
local quiet = NewAura("Quiet", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true, auraspellids = { "4" } },
  { cooldown = false })
private.loaded.Quiet = true
Add(quiet)
local quietCooldown = world.created[#world.created].button.cooldownWidget
T.expect(quietCooldown.alpha == 0, "a button built while auras are secret already has its swipe settings")
world.secret = false

T.section("Ranks the options store later")
local unknown = NewAura("Unknown", { type = "aura2", unit = "target", debuffType = "HARMFUL", useName = true,
  auranames = { "Somebody Else's Debuff" } })
private.loaded.Unknown = true
local createdBefore = #world.created
local unknownRegion = Add(unknown)
T.expect(#world.created == createdBefore and not unknownRegion.eaNativeOn, "a name with no spell IDs yet: Everything Auras draws it")
unknown.eaNativeIds = { 77 }
private.callbacks:Fire("ScanForLoads")
local unknownContainer = world.created[#world.created]
T.expect(unknownContainer and unknownContainer.slot.options.candidateFilters.includeSpellIDs[77] and unknownRegion.eaNativeOn,
  "the ranks the options store after it are picked up on the next refresh, no /reload")

T.section("ForeverAuras imports")
private.EAUpdateWarnings = function() end
local function Imported(trigger)
  local import = { id = "Imp", uid = "Imp", regionType = "icon", eaVersion = 2, triggers = { { trigger = trigger } } }
  trigger.type, trigger.eaConvertedFrom = "aura2", "secretAura"
  return import
end
local import = Imported({ unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Seal" } })
private.EAModernize(import)
T.expect(import.eaNative == true and import.eaVersion == 8, "a converted Aura (Modern) icon that qualifies is drawn by Blizzard")
local mine = NewAura("Mine", base)
mine.eaVersion, mine.eaNative = 2, nil
private.EAModernize(mine)
T.expect(mine.eaNative == true, "an icon that was never Aura (Modern) gets it too, on by default (decision 24)")
local off = Imported({ unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Seal" } })
off.eaNative = false
private.EAModernize(off)
T.expect(off.eaNative == false, "switched off stays off")
local missing = Imported({ unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Seal" }, matchesShowOn = "showOnMissing" })
private.EAModernize(missing)
T.expect(missing.eaNative == true and not private.EANativeWanted(missing),
  "one Blizzard cannot draw is switched on, yet Everything Auras draws it until it qualifies")
local fresh = { id = "Fresh", uid = "Fresh", regionType = "aurabar", triggers = {} }
private.EAModernize(fresh)
T.expect(fresh.eaNative == true and fresh.eaVersion == 8, "a new Progress Bar starts with it on")
local textAura = { id = "Text", uid = "Text", regionType = "text", triggers = {} }
private.EAModernize(textAura)
local saved = { id = "Saved", uid = "Saved", regionType = "progresstexture", triggers = {}, eaVersion = 7 }
private.EAModernize(saved)
local model = { id = "Model", uid = "Model", regionType = "model", triggers = {} }
private.EAModernize(model)
T.expect(textAura.eaNative == true and saved.eaNative == true, "Texts, Textures and Progress Textures start with it on too, saved ones as well (0.7.0)")
T.expect(model.eaNative == nil, "other region types are left alone")
local kept = { id = "Kept", uid = "Kept", regionType = "icon", eaVersion = 3, eaNative = false, triggers = {} }
private.EAModernize(kept)
T.expect(kept.eaNative == false, "an icon switched off before the update stays off")

T.section("More units (0.5.0)")
T.expect(qualifies(With({ unit = "pet" })), "a buff on your pet qualifies")
T.expect(qualifies(With({ unit = "member", specificUnit = "party2" })) and qualifies(With({ unit = "member", specificUnit = "Raid40" })),
  "a party or raid member qualifies")
T.expect(not qualifies(With({ unit = "member", specificUnit = "raid41" })) and not qualifies(With({ unit = "member", specificUnit = "boss1" }))
  and not qualifies(With({ unit = "member", specificUnit = "party5" })), "other specific units do not")
T.expect(not qualifies(With({ unit = "pet", debuffType = "HARMFUL" }))
  and not qualifies(With({ unit = "member", specificUnit = "party1", debuffType = "HARMFUL" })), "debuffs on your pet or group do not")
local member = NewAura("Member", { type = "aura2", unit = "member", specificUnit = "Party1", debuffType = "HELPFUL",
  useName = true, auranames = { "Seal of Righteousness" } }, { eaNativeIds = { 20293 } })
private.loaded.Member = true
local memberRegion = Add(member)
local memberContainer = world.created[#world.created]
T.expect(memberContainer.unit == "party1" and memberRegion.eaNativeOn, "the container watches party1 and Blizzard draws it")
local rosterCalls, targetSlotCalls = Count(memberContainer, "UpdateAllAuras"), Count(exactContainer, "UpdateAllAuras")
events.scripts.OnEvent(events, "GROUP_ROSTER_UPDATE")
T.expect(Count(memberContainer, "UpdateAllAuras") == rosterCalls + 1 and Count(exactContainer, "UpdateAllAuras") == targetSlotCalls,
  "a roster change refreshes group slots only")
local pet = NewAura("Pet", { type = "aura2", unit = "pet", debuffType = "HELPFUL", useName = true, auranames = { "Seal of Righteousness" } },
  { eaNativeIds = { 20293 } })
private.loaded.Pet = true
Add(pet)
local petContainer = world.created[#world.created]
local petCalls = Count(petContainer, "UpdateAllAuras")
events.scripts.OnEvent(events, "UNIT_PET", "player")
T.expect(petContainer.unit == "pet" and Count(petContainer, "UpdateAllAuras") == petCalls + 1, "a new pet refreshes pet slots")

local function SubText(region, format)
  local sub = NewWidget(region)
  sub.type, sub.text_text, sub.color_r, sub.color_g, sub.color_b, sub.color_a = "subtext", format, 1, 0.5, 0, 1
  sub.text = NewWidget(region)
  sub.text.GetFont = function() return "font", 14, "OUTLINE" end
  sub.text.GetShadowColor = function() return 0, 0, 0, 1 end
  sub.text.GetShadowOffset = function() return 1, -1 end
  sub.text.GetJustifyH = function() return "LEFT" end
  sub.text.GetPoint = function() return "LEFT", region, "LEFT", 2, 0 end
  return sub
end

T.section("Stack count (0.5.0)")
local stacks = NewAura("Stacks", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } }, { eaNativeIds = { 20293 } })
private.loaded.Stacks = true
local stacksRegion = NewRegion("Stacks")
local stackText = SubText(stacksRegion, "%s")
stacksRegion.subRegions = { stackText }
modify(nil, stacksRegion, stacks)
local stacksButton = world.created[#world.created].button
T.expect(stacksButton.countWidget and stacksButton.countWidget.alpha == 1 and Last(stacksButton.countWidget, "SetFont")[2] == 14
  and Last(stacksButton.countWidget, "SetPoint")[1] == "LEFT", "a text that shows only %s becomes Blizzard's count, in its font and place")
T.expect(not stackText.text.visible, "and the aura's own %s hides while Blizzard draws")
stacksRegion.watchText = stackText.text
modify(nil, stacksRegion, stacks)
T.expect(stacksRegion.textShownAtModify == true, "it is visible again before the region is modified, since texts are pooled")
stacks.eaNative = false
modify(nil, stacksRegion, stacks)
T.expect(stackText.text.visible and not stacksRegion.eaNativeOn, "switched off: the aura's own %s shows again")
local plain = NewAura("Plain2", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } }, { eaNativeIds = { 20293 } })
private.loaded.Plain2 = true
Add(plain)
T.expect(world.created[#world.created].button.countWidget.alpha == 0, "without a %s text Blizzard's count stays invisible")

T.section("Progress bars (0.5.0)")
local barModify = private.regionTypes.aurabar.modify
local function NewBarRegion(id)
  local region = NewRegion(id)
  region.regionType = "aurabar"
  region.bar = NewWidget(region)
  region.bar.fg = NewWidget(region.bar)
  region.bar.fg.GetAtlas = function() return nil end
  region.bar.fg.GetTexture = function() return "bar-texture" end
  region.bar.fg:SetVertexColor(0, 0.8, 0, 1)
  region.bar.bg = NewWidget(region)
  region.bar.bg:SetVertexColor(0, 0, 0, 0.5)
  region.iconFrame = NewWidget(region)
  region.iconVisible = true
  region.effectiveOrientation = "HORIZONTAL_INVERSE"
  region.subRegions = { SubText(region, "%n"), SubText(region, "%p"), SubText(region, "%s") }
  return region
end
local bar = NewAura("Bar", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } }, { regionType = "aurabar", eaNativeIds = { 20293 } })
T.expect(qualifies(bar), "a Progress Bar on a player buff qualifies")
private.loaded.Bar = true
local barRegion = NewBarRegion("Bar")
local barCount = #world.created
barModify(nil, barRegion, bar)
local barContainer = world.created[#world.created]
local barButton = barContainer.button
local remaining = env.Enum.StatusBarTimerDirection.RemainingTime
T.expect(#world.created == barCount + 1 and barButton.barWidget and barButton.barOptions.direction == remaining,
  "a bar gets its own container, and its fill goes to Blizzard draining")
T.expect(barButton.iconWidget and barButton.nameWidget and barButton.timerWidget and barButton.countWidget,
  "icon, name, timer and stack count are handed over")
T.expect(barRegion.eaNativeOn and not barRegion.bar.visible and not barRegion.bar.bg.visible and not barRegion.iconFrame.visible,
  "drawn: the bar's own fill, background and icon step aside")
local fill = barButton.barWidget
T.expect(Last(fill, "SetOrientation")[1] == "HORIZONTAL" and Last(fill, "SetReverseFill")[1] == true,
  "it fills from the same side as the bar's own secret bar")
T.expect(Last(fill, "SetStatusBarTexture")[1] == "bar-texture" and Last(fill, "SetStatusBarColor")[2] == 0.8,
  "with the bar's texture and color")
local nameText = barRegion.subRegions[1].text
T.expect(not nameText.visible and barButton.nameWidget.alpha == 1 and Last(barButton.nameWidget, "SetFont")[2] == 14
  and not barRegion.subRegions[2].text.visible, "the name and timer texts are Blizzard's, in the bar's font, and the bar's own hide")
barRegion.bar.fg:SetVertexColor(1, 0, 0, 1)
T.expect(Last(fill, "SetStatusBarColor")[1] == 1, "a color change on the bar reaches Blizzard's fill out of combat")
bar.inverse = true
barModify(nil, barRegion, bar)
local inverseButton = world.created[#world.created].button
T.expect(inverseButton ~= barButton and inverseButton.barOptions.direction == env.Enum.StatusBarTimerDirection.ElapsedTime
  and #world.created == barCount + 2, "Inverse takes a button whose bar fills, since a bar's direction is set once")
bar.inverse = nil
barModify(nil, barRegion, bar)
T.expect(world.created[#world.created].button == inverseButton and barRegion.eaNativeRecord.button == barButton,
  "back to draining reuses the first button")
world.secret = true
barModify(nil, barRegion, bar)
T.expect(barRegion.eaNativeOn and not nameText.visible, "an edit while auras are secret still hides the texts Blizzard fills")
world.secret = false
bar.eaNative = false
barModify(nil, barRegion, bar)
T.expect(barRegion.bar.visible and barRegion.bar.bg.visible and barRegion.iconFrame.visible and nameText.visible
  and not barRegion.eaNativeOn and not barContainer.shown, "switched off: the bar draws itself again, texts included")
world.secret = true
local secretBar = NewAura("SecretBar", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } }, { regionType = "aurabar", eaNativeIds = { 20293 } })
private.loaded.SecretBar = true
barModify(nil, NewBarRegion("SecretBar"), secretBar)
local secretFill = world.created[#world.created].button.barWidget
T.expect(Last(secretFill, "SetStatusBarTexture")[1] == "bar-texture" and Last(secretFill, "SetStatusBarColor")[2] == 0.8,
  "a bar built while auras are secret is styled as it is built, not left white until combat ends")
world.secret = false

T.section("Settings Blizzard cannot follow (0.5.0 scan)")
local function WithData(extra)
  local aura = With({})
  for key, value in pairs(extra) do
    aura[key] = value
  end
  return aura
end
T.expect(not qualifies(WithData({ iconSource = 0 })) and qualifies(WithData({ iconSource = 1 })),
  "a manual icon does not qualify, the trigger's own icon does")
T.expect(not qualifies(WithData({ progressSource = { 1, "stacks" } })) and qualifies(WithData({ progressSource = { -1, "" } })),
  "a progress source other than Automatic does not")
T.expect(not qualifies(WithData({ useAdjustededMax = true })) and not qualifies(WithData({ useAdjustededMin = true })),
  "Adjust Min or Max does not")
local conditioned = true
for _, property in ipairs({ "iconSource", "displayIcon", "progressSource", "adjustedMin", "adjustedMax" }) do
  conditioned = conditioned and not qualifies(WithData({ conditions = { { changes = { { property = property } } } } }))
end
T.expect(conditioned and qualifies(WithData({ conditions = { { changes = { { property = "color" } } } } })),
  "a condition that changes the icon source, progress source or Adjust Min or Max does not, a color change does")

T.section("A name alone waits for a known ID (0.5.0 scan)")
local named = NewAura("Named", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } })
private.loaded.Named = true
local namedCount = #world.created
local namedRegion = Add(named)
T.expect(#world.created == namedCount and not namedRegion.eaNativeOn and namedRegion.icon.visible,
  "only the cast's ID from a name: Everything Auras keeps drawing it, as before")
world.secret = true
namedRegion.states = { [1] = { show = true, spellId = 30000 } }
private.RunConditions(namedRegion, "Named")
T.expect(named.eaNativeIds == nil, "nothing is learned while auras are secret")
world.secret = false
namedRegion.states = { [1] = { show = true, spellId = 20293 } }
private.RunConditions(namedRegion, "Named")
T.expect(named.eaNativeIds and named.eaNativeIds[1] == 20293 and namedRegion.eaNativeOn,
  "an ID read out of combat is kept with the aura, and Blizzard draws from then on")
namedRegion.states = { [1] = { show = true, spellId = 20293 } }
private.RunConditions(namedRegion, "Named")
T.expect(#named.eaNativeIds == 1, "an ID already kept is not added twice")
local waiting = NewAura("Waiting", { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true,
  auranames = { "Seal of Righteousness" } })
private.loaded.Waiting = true
local waitingRegion = Add(waiting)
waiting.eaNative = false
modify(nil, waitingRegion, waiting)
waitingRegion.states = { [1] = { show = true, spellId = 20293 } }
private.RunConditions(waitingRegion, "Waiting")
T.expect(waiting.eaNativeIds == nil and not waitingRegion.eaNativeWanted,
  "switched off while still waiting for an ID: nothing is learned for it any more")

T.section("Filters Blizzard applies (0.7.0)")
T.expect(qualifies(With({ useTotal = true, total = "30", totalOperator = "<=" })), "Total Time <= qualifies")
T.expect(not qualifies(With({ useTotal = true, total = "30", totalOperator = ">=" }))
  and not qualifies(With({ useTotal = true, total = "x", totalOperator = "<=" })), "another operator or no number does not")
T.expect(qualifies(With({ use_debuffClass = true, debuffClass = { magic = true, poison = true, curse = false } })),
  "Debuff Type with named types qualifies")
T.expect(not qualifies(With({ use_debuffClass = true, debuffClass = { enrage = true } }))
  and not qualifies(With({ use_debuffClass = true, debuffClass = { magic = true, none = true } })),
  "Enrage or None does not, since Blizzard has no name to list for them")
local filtered = NewAura("Filtered", { type = "aura2", unit = "target", debuffType = "HARMFUL", useExactSpellId = true,
  auraspellids = { "5588" }, useTotal = true, total = "30", totalOperator = "<=", use_debuffClass = true,
  debuffClass = { magic = true }, use_isBossDebuff = true, use_castByPlayer = false })
private.loaded.Filtered = true
local filteredRegion = Add(filtered)
local filteredContainer = world.created[#world.created]
local candidate = filteredContainer.slot.options.candidateFilters
T.expect(candidate.includeSpellIDs[5588] and candidate.maxDuration == 30 and candidate.includeDispelTypes.Magic
  and candidate.isBossAura == true and candidate.isFromPlayerOrPlayerPet == false and candidate.isStealable == nil,
  "the slot gets Blizzard's own filters for them")
T.expect(filteredRegion.eaNativeOn, "Blizzard draws it")
local filterUpdates = Count(filteredContainer, "SetAuraSlotCandidateFilters")
Add(filtered)
T.expect(Count(filteredContainer, "SetAuraSlotCandidateFilters") == filterUpdates, "no change, no new filters")
filtered.triggers[1].trigger.total = "20"
Add(filtered)
local refiltered = Last(filteredContainer, "SetAuraSlotCandidateFilters")
T.expect(refiltered and refiltered[2].maxDuration == 20 and refiltered[2].includeSpellIDs[5588], "a changed filter reaches the slot")

T.section("Show On Always (0.7.0)")
local function AlwaysAura(id, conditions, extra)
  local aura = NewAura(id, { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true,
    auraspellids = { "20154" }, matchesShowOn = "showAlways" }, extra)
  aura.conditions = conditions
  return aura
end
local missingLook = {
  { check = { trigger = 1, variable = "buffed", value = 0 },
    changes = { { property = "desaturate", value = true }, { property = "alpha", value = 0.5 } } },
  { check = { trigger = 1, variable = "buffed", value = 1 },
    changes = { { property = "color", value = { 1, 0.5, 0.5, 1 } } } },
}
T.expect(qualifies(AlwaysAura("A1", missingLook)), "an icon whose missing look is only desaturate, color or alpha qualifies")
T.expect(qualifies(AlwaysAura("A2", nil)), "with no conditions too")
local alwaysBar = AlwaysAura("A3", nil)
alwaysBar.regionType = "aurabar"
T.expect(not qualifies(alwaysBar), "not on a Progress Bar for now")
T.expect(not qualifies(AlwaysAura("A4", { { check = { trigger = 1, variable = "stacks", value = 2 },
  changes = { { property = "desaturate", value = true } } } })), "a condition on something else does not")
T.expect(not qualifies(AlwaysAura("A5", { { check = { trigger = 1, variable = "buffed", value = 0 },
  changes = { { property = "sub.2.text_text", value = "MISSING" } } } })), "a text, glow or sound for the missing state does not")
T.expect(not qualifies(AlwaysAura("A6", { { check = { trigger = -2, variable = "OR", checks = {} },
  changes = { { property = "alpha", value = 0.5 } } } })), "a combined check does not")
local missingOk, missingReason = qualifies(With({ matchesShowOn = "showOnMissing" }))
T.expect(not missingOk and missingReason:find("Missing reminder", 1, true), "a Missing reminder still does not, and says why")

local always = AlwaysAura("Always", missingLook, { alpha = 1, desaturate = false, color = { 1, 1, 1, 1 },
  actions = { start = { do_sound = true, sound = "Interface\\Alert.ogg" } } })
private.loaded.Always = true
local framesBefore, soundMark = world.frameCount, world.nextSound
local alwaysRegion = NewRegion("Always")
alwaysRegion.icon.GetTexture = function() return 135961 end
-- Built while missing, so the aura's own icon already wears the desaturated missing look.
alwaysRegion.icon.GetDesaturation = function() return 1 end
modify(nil, alwaysRegion, always)
local alwaysContainer = world.created[#world.created]
local under = world.lastTopFrame
T.expect(world.frameCount > framesBefore and under and under.parent == env.UIParent and under.icon,
  "an Always icon gets a frame of its own for the missing look")
T.expect(alwaysRegion.eaNativeOn and under.visible and alwaysContainer.shown and not alwaysRegion.icon.visible,
  "Blizzard draws, the missing look shows under it, the aura's own icon steps aside")
T.expect(under.level == 8 and alwaysContainer.level == 9, "the missing look sits under Blizzard's button")
local underIcon = under.icon
T.expect(Last(underIcon, "SetDesaturated")[1] == true and under.alpha == 0.5 and Last(underIcon, "SetTexture")[1] == 135961,
  "the missing look: the aura's icon, desaturated and at its missing alpha")
local blizzardIcon = alwaysContainer.button.iconWidget
T.expect(Last(blizzardIcon, "SetDesaturated")[1] == false and blizzardIcon.color[2] == 0.5,
  "Blizzard's icon wears the found look from the settings")
T.expect(alwaysContainer.alpha == 1, "Blizzard's icon at the found alpha")
local desaturations = Count(blizzardIcon, "SetDesaturated")
alwaysRegion.icon:SetDesaturated(true)
T.expect(Count(blizzardIcon, "SetDesaturated") == desaturations, "the aura's own missing look is never copied onto Blizzard's icon")
alwaysRegion.icon:SetTexCoord(0.2, 0.8, 0.2, 0.8)
T.expect(Last(underIcon, "SetTexCoord")[1] == 0.2, "a zoom change reaches the missing look")
T.expect(not private.EANativeSound(always, "start"), "its On Show sound stays its own, it means the icon showing")
T.expect(world.nextSound == soundMark, "no Blizzard sound is registered for it")
private.loaded.Always = false
private.callbacks:Fire("ScanForLoads")
T.expect(not under.visible and not alwaysContainer.shown, "unloaded: neither the missing look nor Blizzard's icon shows")
private.loaded.Always = true
private.callbacks:Fire("ScanForLoads")
T.expect(under.visible, "loaded again: the missing look is back")
private.callbacks:Fire("Delete", "Always")
T.expect(not under.visible, "deleted: the missing look goes too")
T.section("Pre-ship scan fixes (0.7.0)")
local fallbackOk, fallbackReason = qualifies(NewAura("Fallback", { type = "aura2", unit = "target", debuffType = "HARMFUL",
  useExactSpellId = true, auraspellids = { "853" }, unitExists = true }))
T.expect(not fallbackOk and fallbackReason:find("Show If Unit Does Not Exist", 1, true),
  "Show If Unit Does Not Exist stays Everything Auras' own, and says why")
world.units.target = "enemy"
local alwaysTarget = NewAura("AlwaysTarget", { type = "aura2", unit = "target", debuffType = "HARMFUL",
  useExactSpellId = true, auraspellids = { "853" }, matchesShowOn = "showAlways" })
private.loaded.AlwaysTarget = true
local targetRegion = NewRegion("AlwaysTarget")
modify(nil, targetRegion, alwaysTarget)
local targetUnder = targetRegion.eaNativeRecord.under
T.expect(targetUnder and targetUnder.visible, "Show On Always on Target: the missing look shows while there is a target")
world.units.target = nil
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(not targetUnder.visible, "and goes with the target, as the trigger shows nothing then")
world.units.target = "enemy"
events.scripts.OnEvent(events, "PLAYER_TARGET_CHANGED")
T.expect(targetUnder.visible, "and comes back with the next one")
private.callbacks:Fire("Delete", "AlwaysTarget")

local unset = NewAura("AlwaysUnset", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true,
  auraspellids = { "20154" }, matchesShowOn = "showAlways" })
unset.conditions = { { check = { trigger = 1, variable = "buffed" }, changes = { { property = "alpha", value = 0.3 } } } }
private.loaded.AlwaysUnset = true
local unsetRegion = NewRegion("AlwaysUnset")
modify(nil, unsetRegion, unset)
T.expect(unsetRegion.eaNativeRecord.under.alpha == 1,
  "a condition with no value picked never applies, so the missing look leaves it out too")
private.callbacks:Fire("Delete", "AlwaysUnset")

local tipAura = NewAura("TipAura", { type = "aura2", unit = "player", debuffType = "HELPFUL", useExactSpellId = true,
  auraspellids = { "20154" } }, { useTooltip = true })
private.loaded.TipAura = true
local tipRegion = NewRegion("TipAura")
tipRegion.tooltipFrame = NewWidget(tipRegion)
modify(nil, tipRegion, tipAura)
auras.TipGroup = { id = "TipGroup", uid = "TipGroup", regionType = "dynamicgroup", sort = "ascending",
  controlledChildren = { "TipAura" } }
tipAura.parent = "TipGroup"
modify(nil, tipRegion, tipAura)
T.expect(Last(tipRegion.tooltipFrame, "EnableMouseMotion")[1] == true,
  "moved into a group Blizzard cannot lay out, its own Tooltip on Mouseover stays on")

local SECRET = {}
private.frame_strata_types = { "Inherited", "BACKGROUND", "LOW", "MEDIUM", "HIGH" }
env.issecretvalue = function(value) return value == SECRET end
local strataAura = NewAura("StrataAura", { type = "aura2", unit = "player", debuffType = "HELPFUL",
  useExactSpellId = true, auraspellids = { "20154" } }, { frameStrata = 5 })
private.loaded.StrataAura = true
local strataRegion = NewRegion("StrataAura")
strataRegion.GetFrameStrata = function() return SECRET end
modify(nil, strataRegion, strataAura)
local strataContainer = world.created[#world.created]
T.expect(strataRegion.eaNativeOn and Last(strataContainer, "SetFrameStrata")[1] == "HIGH",
  "a secret strata falls back to the aura's own setting and Blizzard keeps drawing")
strataAura.frameStrata = 1
strataRegion.GetParent = function() return { GetFrameStrata = function() return "LOW" end } end
modify(nil, strataRegion, strataAura)
T.expect(Last(strataContainer, "SetFrameStrata")[1] == "LOW", "an inherited strata reads the parent's")
strataRegion.GetParent = function() return { GetFrameStrata = function() return SECRET end } end
modify(nil, strataRegion, strataAura)
T.expect(Last(strataContainer, "SetFrameStrata")[1] == "MEDIUM", "with the parent secret too it is MEDIUM")
env.issecretvalue = function() return false end
private.callbacks:Fire("Delete", "StrataAura")

T.expect(#errors == 0, "no errors at all" .. (errors[1] and (": " .. tostring(errors[1])) or ""))
T.finish()
