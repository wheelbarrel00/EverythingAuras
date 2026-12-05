-- Everything Auras: auras Blizzard draws on nameplates, the real EA/Native.lua against a stub AuraContainer.
local testsDir = arg[0]:match("^(.*)[/\\][^/\\]*$") or "."
package.path = testsDir .. "/?.lua;" .. package.path
local T = require("helpers")

local world = { secret = false, paused = false, created = {}, sounds = {}, nextSound = 0, units = {}, plates = {},
  reactions = {}, self = {}, bases = {}, timers = {} }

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

local function NewWidget(parent)
  local widget = Object({ parent = parent, alpha = 1, visible = true, color = { 1, 1, 1 } })
  widget.GetParent = function(self) return self.parent end
  widget.IsShown = function(self) return self.visible end
  widget.IsVisible = function(self) return self.visible and (not self.parent or self.parent:IsVisible()) end
  widget.SetAlpha = function(self, alpha) self.alpha = alpha end
  widget.SetVertexColor = function(self, r, g, b, a) self.color = { r, g, b }; self.alpha = a or 1 end
  widget.GetVertexColor = function(self) return self.color[1], self.color[2], self.color[3], self.alpha end
  widget.Show = function(self) self.visible = true end
  widget.Hide = function(self) self.visible = false end
  widget.SetShown = function(self, shown) self.visible = shown and true or false end
  widget.SetFrameLevel = function(self, level) self.level = level end
  widget.GetFrameLevel = function(self) return self.level or 5 end
  widget.GetFrameStrata = function() return "MEDIUM" end
  widget.GetEffectiveScale = function() return 1 end
  widget.SetSize = function(self, width, height) self.width, self.height = width, height end
  widget.CreateTexture = function(self) return NewWidget(self) end
  widget.CreateFontString = function(self) return NewWidget(self) end
  return widget
end

world.uiParent = NewWidget(nil)

local function NewContainer()
  local container = NewWidget(nil)
  container.shown = true
  container.groups = {}
  container.Hide = function(self) self.shown = false end
  container.Show = function(self) self.shown = true end
  container.IsShown = function(self) return self.shown end
  container.SetShown = function(self, shown) self.shown = shown end
  container.SetPoint = function(self, ...) self.point = { ... } end
  container.UpdateAllAuras = function(self) self.refreshes = (self.refreshes or 0) + 1 end
  container.SetAuraGroupFilterString = function(self, key, filter) self.groups[key].filter = filter end
  container.SetUnit = function(self, unit) self.unit = unit end
  container.HasAuraGroup = function(self, key) return self.groups[key] ~= nil end
  container.AddAuraGroup = function(self, key, filter, options)
    if world.failGroup then
      error("group failed")
    end
    local group = { key = key, filter = filter, options = options, enabled = true, buttons = {} }
    self.groups[key] = group
    for _ = 1, 2 do
      local button = NewWidget(self)
      button.EnableMouse = function(b, on) b.mouse = on end
      button.SetIcon = function(b, texture) b.iconWidget = texture end
      button.SetDurationCooldown = function(b, cooldown) b.cooldownWidget = cooldown end
      button.SetApplicationCount = function(b, count) b.countWidget = count end
      button.SetDurationBar = function(b, bar) b.barWidget = bar end
      button.SetSpellName = function(b, text) b.nameWidget = text end
      button.SetDurationText = function(b, text) b.timerWidget = text end
      options.initializeFrame(button)
      group.buttons[#group.buttons + 1] = button
    end
  end
  container.SetAuraGroupEnabled = function(self, key, enabled)
    self.groups[key].enabled = enabled
  end
  container.SetAuraGroupLayout = function(self, key, layout)
    self.groups[key].options.layout = layout
  end
  container.SetAuraGroupCandidateFilters = function(self, key, filters)
    self.groups[key].options.candidateFilters = filters
  end
  container.SetAuraGroupMaxFrameCount = function(self, key, count)
    self.groups[key].options.maxFrameCount = count
  end
  return container
end

local function CreateFrame(kind, _, parent, template)
  if kind == "AuraContainer" then
    local container = NewContainer()
    container.template = template
    world.created[#world.created + 1] = container
    return container
  end
  local frame = NewWidget(parent)
  frame.RegisterEvent = function() end
  frame.RegisterUnitEvent = function() end
  frame.SetScript = function(self, name, handler) self.scripts = self.scripts or {}; self.scripts[name] = handler end
  return frame
end

local auras, regions, errors = {}, {}, {}
local private = {
  frames = {},
  loaded = {},
  clones = {},
  regionTypes = {
    icon = { modify = function(_, region, data) region.modified = data.id end },
    aurabar = { modify = function(_, region, data) region.modified = data.id end },
    dynamicgroup = { modify = function(_, region, data) region.modified = data.id end },
  },
  RunConditions = function() end,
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
    IsForever = function() return true end,
    L = setmetatable({}, { __index = function(_, key) return key end }),
    GetData = function(id) return auras[id] end,
    GetRegion = function(id) return regions[id] end,
    IsPaused = function() return world.paused end,
    -- As AuraEnvironment.lua's wrapper does.
    GetUnitNameplate = function(unit) return private.EAVisibleNameplate(unit, world.plates[unit]) end,
  },
  C_Secrets = { ShouldAurasBeSecret = function() return world.secret end },
  C_NamePlate = { GetNamePlateForUnit = function(unit) return world.bases[unit] end },
  C_Timer = { After = function(_, callback) world.timers[#world.timers + 1] = callback end },
  C_Spell = { GetSpellInfo = function() return nil end, GetSpellTexture = function() return 1 end },
  UnitExists = function(unit) return world.units[unit] ~= nil end,
  UnitCanAssist = function(_, unit) return world.units[unit] == "friend" end,
  UnitReaction = function(_, unit) return world.reactions[unit] end,
  UnitIsUnit = function(a, b) return a == "player" and world.self[b] or false end,
  UnitIsPlayerControlledOrGroupMember = function(unit) return unit == "player" end,
  C_UnitAuras = {
    AddAuraSound = function(trigger, info)
      world.nextSound = world.nextSound + 1
      world.sounds[world.nextSound] = { trigger = trigger, info = info }
      return world.nextSound
    end,
    RemoveAuraSound = function(handle) world.sounds[handle] = nil end,
  },
  Enum = { UnitAuraSoundTrigger = { Added = 0, Removed = 2 }, StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 } },
  AnchorUtil = { FlowLayoutAxis = { Horizontal = 0, Vertical = 1 }, FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } },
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
local chunk = assert(loadfile(T.repoRoot .. "/EverythingAuras/EA/Native.lua"))
setfenv(chunk, env)("EverythingAuras", private)
local qualifies = private.EANativeQualifies

-- Like a real frame: the aura sits at 100, 200 and its %s text's BOTTOMRIGHT 2 px in from its corner.
local function NewRegion(id, regionType)
  local region = NewWidget(nil)
  region.id, region.cloneId, region.regionType = id, "", regionType or "icon"
  region.icon = NewWidget(region)
  region.icon.GetTexCoord = function() return 0, 0, 0, 1, 1, 0, 1, 1 end
  region.icon.GetDesaturation = function() return 0 end
  region.GetColor = function() return 1, 1, 1, 1 end
  region.cooldown = NewWidget(region)
  region.cooldown.Hide = function(self) self.hidden = true end
  region.cooldown.Show = function(self) self.hidden = false end
  region.GetLeft, region.GetBottom, region.GetRight, region.GetTop = function() return 100 end,
    function() return 200 end, function() return 132 end, function() return 232 end
  local text = NewWidget(region)
  text.GetFont = function() return "font", 12, "OUTLINE" end
  text.GetShadowColor = function() return 0, 0, 0, 1 end
  text.GetShadowOffset = function() return 1, -1 end
  text.GetJustifyH = function() return "RIGHT" end
  text.GetPoint = function() return "BOTTOMRIGHT", region, "BOTTOMRIGHT", -2, 2 end
  text.GetLeft, text.GetBottom, text.GetRight, text.GetTop = function() return 120 end,
    function() return 202 end, function() return 130 end, function() return 214 end
  local sub = NewWidget(region)
  sub.type, sub.text_text, sub.text = "subtext", "%s", text
  region.subRegions = { sub }
  region.countText = text
  regions[id] = region
  return region
end


local function Plate(token, kind)
  world.units[token] = kind or "enemy"
  world.reactions[token] = (kind or "enemy") == "friend" and 5 or 2
  world.plates[token] = NewWidget(nil)
  return world.plates[token]
end

local function Unplate(token)
  world.units[token], world.reactions[token], world.plates[token] = nil, nil, nil
end

local function Fire(event, token)
  private.frames["Everything Auras Native Nameplates"].scripts.OnEvent(nil, event, token)
end

local function PlateAura(id, extra, trigger)
  local data = { id = id, uid = id, regionType = "icon", eaNative = true, width = 24, height = 24, alpha = 1,
    cooldown = true, actions = {}, anchorFrameType = "NAMEPLATE", selfPoint = "BOTTOM", anchorPoint = "TOP",
    xOffset = 3, yOffset = 6,
    subRegions = { { type = "subbackground" }, { type = "subtext", text_text = "%s" } },
    triggers = { { trigger = trigger or { type = "aura2", unit = "nameplate", debuffType = "HARMFUL", ownOnly = true,
      useExactSpellId = true, auraspellids = { "853" }, showClones = true } } } }
  for key, value in pairs(extra or {}) do
    data[key] = value
  end
  auras[id] = data
  if not regions[id] then
    NewRegion(id, data.regionType)
  end
  return data
end

-- An Everything Auras clone of the aura for one unit, as Auto-Clone makes it.
local function Clone(id, unit)
  local region = NewRegion(id .. "@" .. unit, "icon")
  regions[id .. "@" .. unit] = nil
  region.id, region.cloneId, region.state = id, unit, { unit = unit, show = true }
  private.clones[id] = private.clones[id] or {}
  private.clones[id][unit] = region
  return region
end

local function Group(id, children, extra)
  local data = { id = id, uid = id, regionType = "dynamicgroup", grow = "RIGHT", selfPoint = "LEFT", sort = "none",
    space = 4, stagger = 0, alpha = 1, controlledChildren = children }
  for key, value in pairs(extra or {}) do
    data[key] = value
  end
  auras[id] = data
  if not regions[id] then
    regions[id] = NewWidget(nil)
  end
  return data
end

local function Modify(data)
  private.regionTypes[data.regionType].modify(nil, regions[data.id], data)
end

local function Box(token)
  for _, container in ipairs(world.created) do
    if container.unit == token then
      return container
    end
  end
end

T.section("Which nameplate auras Blizzard draws")
local plate = PlateAura("P")
T.expect(qualifies(plate), "Auto-Clone on Nameplate, anchored to Nameplates, a debuff by spell ID: qualifies")
local trigger = plate.triggers[1].trigger
trigger.showClones = nil
local ok, reason = qualifies(plate)
T.expect(not ok and reason:find("Auto-Clone", 1, true), "without Auto-Clone it does not, and says why")
trigger.showClones = true
plate.anchorFrameType = "SCREEN"
ok, reason = qualifies(plate)
T.expect(not ok and reason:find("Nameplates", 1, true), "anchored to the screen it does not")
plate.anchorFrameType = "NAMEPLATE"
trigger.combinePerUnit = true
T.expect(qualifies(plate), "Combine Matches Per Unit with Affected qualifies")
trigger.perUnitMode = "all"
T.expect(not qualifies(plate), "with All it does not, since Blizzard cannot draw a unit without the aura")
trigger.perUnitMode = "affected"
trigger.combineMode = "showHighest"
T.expect(not qualifies(plate), "combined per unit by anything but the least time left does not")
trigger.combineMode, trigger.combinePerUnit, trigger.perUnitMode = nil, nil, nil
for _, key in ipairs({ "useNpcId", "useGroup_count", "useMatch_count", "useMatchPerUnit_count" }) do
  trigger[key] = true
  T.expect(not qualifies(plate), key .. " keeps the aura Everything Auras' own")
  trigger[key] = nil
end
trigger.useHostility, trigger.hostility = true, "hostile"
T.expect(qualifies(plate), "Hostility carries over")
trigger.useHostility, trigger.hostility = nil, nil
trigger.matchesShowOn = "showAlways"
T.expect(not qualifies(plate), "Show On Always does not")
trigger.matchesShowOn = nil
plate.subRegions[2].text_text = "%n"
T.expect(not qualifies(plate), "an icon text other than %s or %p does not, since Blizzard places the aura itself")
plate.subRegions[2].text_text = "%s"

local perUnit = Group("PG", { "PA", "PB" }, { useAnchorPerUnit = true, anchorPerUnit = "NAMEPLATE", selfPoint = "LEFT",
  anchorPoint = "RIGHT", xOffset = 2, yOffset = 0 })
PlateAura("PA", { parent = "PG", anchorFrameType = "SCREEN" })
PlateAura("PB", { parent = "PG", anchorFrameType = "SCREEN" })
T.expect(qualifies(auras.PA) and qualifies(auras.PB), "in a group by Nameplates the aura needs no anchor of its own")
perUnit.anchorPerUnit = "UNITFRAME"
T.expect(not qualifies(auras.PA), "a group by Unit Frames does not")
perUnit.anchorPerUnit, perUnit.useAnchorPerUnit = "NAMEPLATE", nil
ok, reason = qualifies(auras.PA)
T.expect(not ok and reason:find("Group by Frame", 1, true), "nameplate auras in a group not by frame do not")
perUnit.useAnchorPerUnit = true
perUnit.useLimit, perUnit.limit = true, 3
ok, reason = qualifies(auras.PA)
T.expect(not ok and reason:find("Limit", 1, true), "a Limit across two Auto-Clone auras does not, as in any dynamic group")
perUnit.useLimit, perUnit.limit = nil, nil
auras.PB.triggers[1].trigger.unit = "player"
T.expect(not qualifies(auras.PA), "a group by Nameplates with an aura on another unit does not")
auras.PB.triggers[1].trigger.unit = "nameplate"

T.section("One container per nameplate")
private.loaded.P = true
Plate("nameplate1")
local mine, other = Clone("P", "nameplate1"), Clone("P", "nameplate2")
local before = #world.created
Modify(plate)
local box1 = Box("nameplate1")
T.expect(#world.created == before + 1 and box1 and box1.shown, "a nameplate that is showing gets a container, shown")
local slot = box1 and box1.groups["P:icon"]
T.expect(slot and slot.filter == "HARMFUL|PLAYER" and slot.options.maxFrameCount == 1
  and slot.options.candidateFilters.includeSpellIDs[853], "its list shows one of my debuffs by spell ID, the one ending soonest")
T.expect(box1.point and box1.point[1] == "BOTTOM" and box1.point[2] == world.plates.nameplate1 and box1.point[3] == "TOP"
  and box1.point[4] == 3 and box1.point[5] == 6, "placed on the nameplate by the aura's own anchor points and offsets")
T.expect((box1.refreshes or 0) >= 1, "and reads the unit's auras")
local button = slot and slot.buttons[1]
T.expect(button and button.width == 24 and button.height == 24, "its buttons take the aura's size")
T.expect(mine.eaNativeOn and not mine.icon.visible and not other.eaNativeOn and other.icon.visible,
  "the aura's own copy hides on the nameplate Blizzard draws and stays on one it does not")

world.secret = true
Plate("nameplate2")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
local box2 = Box("nameplate2")
T.expect(box2 and box2.shown and other.eaNativeOn, "a nameplate that shows in combat gets its own container (probe 080)")
local refreshes = box1.refreshes
Unplate("nameplate1")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
T.expect(not box1.shown and not mine.eaNativeOn and mine.icon.visible, "a nameplate that goes hides its container")
local count = #world.created
Plate("nameplate1")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
T.expect(#world.created == count and box1.shown and box1.refreshes > refreshes,
  "a nameplate token used again reuses its container and reads the new unit's auras")
Fire("UNIT_FLAGS", "nameplate1")
T.expect(box1.refreshes == refreshes + 1, "a flag change on a shown nameplate does not read its auras again")
Fire("UNIT_FLAGS", "target")
world.secret = false

local fresh = Clone("P", "nameplate3")
fresh.state.unit = "nameplate1"
private.RunConditions(fresh, "P")
T.expect(fresh.eaNativeOn and not fresh.icon.visible, "a clone made later hides as soon as it shows on a drawn nameplate")

Plate("nameplate4", "friend")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
T.expect(not (Box("nameplate4") and Box("nameplate4").shown), "a named debuff is not drawn on a friendly nameplate (AuraContainerUtil.lua:78-80)")

T.section("Unit filters")
trigger.useHostility, trigger.hostility = true, "friendly"
Modify(plate)
T.expect(not box1.shown and not mine.eaNativeOn, "Hostility Friendly leaves an enemy nameplate to the trigger")
trigger.hostility = "hostile"
Modify(plate)
T.expect(box1.shown and mine.eaNativeOn, "Hostility Hostile draws it")
world.reactions.nameplate1 = nil
Fire("UNIT_FACTION", "nameplate1")
T.expect(not box1.shown, "a unit with no reaction fails the filter, as in the trigger")
world.reactions.nameplate1 = 2
Fire("UNIT_FACTION", "nameplate1")
trigger.useHostility, trigger.hostility = nil, nil
trigger.ignoreSelf = true
world.self.nameplate1 = true
Modify(plate)
T.expect(not box1.shown, "Ignore Self leaves your own nameplate out")
world.self.nameplate1 = nil
trigger.ignoreSelf = nil
Modify(plate)
T.expect(box1.shown, "and draws it again when off")

T.section("Loading, options and delete")
private.loaded.P = nil
private.callbacks:Fire("ScanForLoads")
T.expect(not box1.shown and not box2.shown and mine.icon.visible, "an aura that unloads hides every container")
private.loaded.P = true
world.paused = true
private.callbacks:Fire("ScanForLoads")
T.expect(not box1.shown and mine.icon.visible, "with the options open the aura's own copy shows")
world.paused = false
private.callbacks:Fire("ScanForLoads")
T.expect(box1.shown and mine.eaNativeOn, "and Blizzard draws again when they close")
private.callbacks:Fire("Delete", "P")
T.expect(not box1.shown and not mine.eaNativeOn and mine.icon.visible, "a deleted aura gives the nameplates back")
local spareCount = #world.created
local again = PlateAura("Q")
private.loaded.Q = true
Modify(again)
T.expect(#world.created == spareCount and Box("nameplate1").groups["Q:icon"], "its containers are reused by the next nameplate aura")

T.section("A group by Nameplates")
private.loaded.PA, private.loaded.PB = true, true
Modify(perUnit)
local groupBox
for _, container in ipairs(world.created) do
  if container.unit == "nameplate1" and container.groups["PA:icon"] then
    groupBox = container
  end
end
T.expect(groupBox and groupBox.shown and groupBox.groups["PB:icon"], "each nameplate gets one container holding every aura")
T.expect(groupBox and groupBox.point[1] == "LEFT" and groupBox.point[3] == "RIGHT" and groupBox.point[4] == 2,
  "placed by the group's own point at the nameplate")
local listA, listB = groupBox.groups["PA:icon"], groupBox.groups["PB:icon"]
T.expect(listA.options.maxFrameCount == math.huge and listA.options.layout.layoutIndex == 1
  and listB.options.layout.layoutIndex == 2, "Auto-Clone lists every match, in list order")
auras.PB.triggers[1].trigger.combinePerUnit = true
Modify(perUnit)
T.expect(listB.options.maxFrameCount == 1, "combined per unit an aura shows one per nameplate")
auras.PB.triggers[1].trigger.debuffType = "HELPFUL"
Modify(perUnit)
T.expect(not listA.enabled and not listB.enabled,
  "an aura Blizzard cannot draw on a nameplate leaves the group's whole nameplate to Everything Auras, so no slot is shared")
auras.PB.triggers[1].trigger.debuffType = "HARMFUL"
Modify(perUnit)
T.expect(listA.enabled and listB.enabled, "and Blizzard draws it again once every aura can")
perUnit.useAnchorPerUnit = nil
Modify(perUnit)
T.expect(not groupBox.shown, "a group no longer by frame hides its nameplate containers")
auras.PA.width, auras.PB.width = 30, 30
perUnit.useAnchorPerUnit = true
Modify(perUnit)
T.expect(groupBox.shown and listA.buttons[1].width == 30,
  "grouped by Nameplates again it takes its container back, and the buttons built there follow the aura's size")
perUnit.useAnchorPerUnit = nil
Modify(perUnit)

T.section("Nameplate addons that hide Blizzard's health bar")
local function RunTimers()
  local timers = world.timers
  world.timers = {}
  for _, callback in ipairs(timers) do
    callback()
  end
end
private.loaded.Q = nil
Modify(again)
private.loaded.P = true
Modify(plate)
local base = NewWidget(nil)
world.bases.nameplate5 = base
Plate("nameplate5")
world.plates.nameplate5.parent = NewWidget(nil)
world.plates.nameplate5.parent.visible = false
Fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
local box5 = Box("nameplate5")
T.expect(box5 and box5.shown and box5.point[2] == base, "a hidden health bar leaves the container on the nameplate itself")
world.bases.nameplate6 = NewWidget(nil)
local bar6 = Plate("nameplate6")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
local box6 = Box("nameplate6")
T.expect(box6 and box6.point[2] == bar6, "a health bar that shows is the anchor, as for Blizzard's own nameplates")
local reads = box6.refreshes
bar6.visible = false
RunTimers()
T.expect(box6.point[2] == world.bases.nameplate6 and box6.refreshes == reads + 1,
  "a bar hidden after the nameplate showed moves the container to the nameplate one frame later")
RunTimers()
Fire("UNIT_FLAGS", "nameplate6")
world.bases.nameplate7 = NewWidget(nil)
world.bases.nameplate7.visible = false
local bar7 = Plate("nameplate7")
bar7.parent = world.bases.nameplate7
Fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
T.expect(Box("nameplate7") and Box("nameplate7").point[2] == bar7,
  "while the nameplate itself is not showing yet its bar stays the anchor")
T.expect(box6.refreshes == reads + 1, "with the anchor unchanged nothing is read again")
world.units.nameplate6 = "friend"
Fire("UNIT_FACTION", "nameplate6")
T.expect(not box6.shown, "a nameplate that turns friendly hides a named debuff's container")
world.units.nameplate6 = "enemy"
Fire("UNIT_FACTION", "nameplate6")
T.expect(box6.shown and box6.refreshes == reads + 2, "and shows it again, reading its auras, when it turns hostile")
local wrapper = io.open(T.repoRoot .. "/EverythingAuras/AuraEnvironment.lua"):read("*a")
T.expect(wrapper:find("Private.EAVisibleNameplate(unit, frame)", 1, true),
  "Everything Auras' own nameplate auras find their nameplate the same way")
T.expect(#errors == 0, "no errors reported")
T.finish()
