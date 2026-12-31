-- WoW API/UI simulation. This exercises the actual Core and UI modules; it does
-- not claim to verify pixels or real-client protected-frame behavior.
local checks, frames, timers, clock, messages = 0, {}, {}, 0, {}
SlashCmdList = {}
local mouseX, mouseY = 100, 100
local function check(value, why) checks = checks + 1; assert(value, why or ("check " .. checks)) end
local F = {}; F.__index = F
function F:IsShown() return self.shown end
function F:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function F:SetShown(shown)
    shown = not not shown
    if self.shown == shown then return end
    local old = {}
    local function capture(f) old[f] = f:IsVisible(); for _, c in ipairs(f.children) do capture(c) end end
    capture(self)
    self.shown = shown
    local function notify(f)
        local visible = f:IsVisible()
        if visible ~= old[f] then
            local callback = f.scripts[visible and "OnShow" or "OnHide"]
            if callback then callback(f) end
        end
        for _, c in ipairs(f.children) do notify(c) end
    end
    notify(self)
end
function F:Show() self:SetShown(true) end
function F:Hide() self:SetShown(false) end
function F:SetSize(w, h) self.width, self.height = w, h end
function F:SetWidth(w) self.width = w end
function F:SetHeight(h) self.height = h end
function F:GetWidth() return self.width or 640 end
function F:GetHeight() return self.height or 460 end
function F:GetSize() return self:GetWidth(), self:GetHeight() end
function F:GetFrameLevel() return self.frameLevel or (self.parent and self.parent:GetFrameLevel() + 1) or 1 end
function F:SetFrameLevel(value) self.frameLevel = value end
function F:GetFrameStrata() return self.frameStrata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function F:SetFrameStrata(value) self.frameStrata = value end
function F:GetParent() return self.parent end
function F:SetParent(parent)
    if self.parent then
        for i, child in ipairs(self.parent.children) do if child == self then table.remove(self.parent.children, i); break end end
    end
    self.parent = parent
    if parent then parent.children[#parent.children + 1] = self end
end
function F:GetEffectiveScale() return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1) end
function F:GetRect()
    local width, height = self:GetSize()
    if not self.point then return self.left or 0, self.bottom or 0, width, height end
    local p, relative, anchor, dx, dy = self.point
    if type(p[2]) == "table" then relative, anchor, dx, dy = p[2], p[3], p[4] or 0, p[5] or 0
    else relative, anchor, dx, dy = self.parent, p[1], p[2] or 0, p[3] or 0 end
    if not relative then return dx, dy, width, height end
    local left, bottom, w, h = relative:GetRect()
    local function offset(point, a, b)
        return point:find("LEFT") and 0 or (point:find("RIGHT") and a or a / 2),
            point:find("BOTTOM") and 0 or (point:find("TOP") and b or b / 2)
    end
    local x, y = offset(anchor, w, h)
    local ownX, ownY = offset(p[1], width, height)
    local ratio = relative:GetEffectiveScale() / self:GetEffectiveScale()
    return (left + x) * ratio + dx - ownX, (bottom + y) * ratio + dy - ownY, width, height
end
function F:SetScale(value) self.scale = value end
function F:GetScale() return self.scale or 1 end
function F:SetAlpha(value) self.alpha = value end
function F:GetAlpha() return self.alpha or 1 end
function F:IsMouseOver() return self.hover or false end
function F:RegisterForDrag(...) self.dragButtons = {...} end
function F:SetAtlas(atlas) self.atlas = atlas end
function F:SetPoint(...)
    self.point = {...}
    self.points = self.points or {}; self.points[self.point[1]] = self.point
end
function F:GetPoint() return unpack(self.point or {}) end
function F:SetID(id) self.id = id end
function F:GetID() return self.id end
function F:ClearAllPoints() self.point, self.points = nil, nil end
function F:SetText(text) self.text = text; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function F:GetText() return self.text or "" end
function F:SetTextColor(...) self.color = {...} end
function F:SetScript(event, callback) self.scripts[event] = callback end
function F:HookScript(event, callback)
    local original = self.scripts[event]
    self.scripts[event] = function(...)
        if original then original(...) end
        callback(...)
    end
end
function F:RegisterEvent(event)
    assert(event ~= "UNIT_GUILD", "Unknown client event UNIT_GUILD")
    self.events[event] = true
end
function F:UnregisterEvent(event) self.events[event] = nil end
function F:UnregisterAllEvents() self.events = {} end
function F:SetEnabled(enabled) self.enabled = not not enabled end
function F:IsEnabled() return self.enabled ~= false end
function F:Disable() self:SetEnabled(false) end
function F:SetFocus() self.focus = true end
function F:SetAltArrowKeyMode(value) self.altArrow=value end
function F:ClearFocus() self.focus = false end
function F:HighlightText() self.highlighted = true end
function F:Click() if self.enabled ~= false and self.scripts.OnClick then self.scripts.OnClick(self) end end
function F:SetChecked(value) self.checked = value end
function F:GetChecked() return self.checked end
function F:SetTexture(value) self.texture = value; return true end
function F:SetBlendMode(value) self.blendMode = value end
function F:SetVertexColor(...) self.vertexColor = {...} end
function F:SetDesaturated(value) self.desaturated = value end
function F:SetScrollChild(child) self.scrollChild = child end
function F:SetVerticalScroll(value) self.verticalScroll = value end
function F:GetValue() return self.value or 0 end
function F:SetColorTexture(...) self.color = {...} end
function F:GetTexture() return self.texture end
function F:SetMinMaxValues(low, high) self.min, self.max = low, high end
function F:SetOrientation(value) self.orientation = value end
function F:SetThumbTexture(texture) self.thumb = texture end
function F:SetValue(value)
    self.value = math.max(self.min or 0, math.min(self.max or 0, value))
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, self.value) end
end
function F:SetupMenu(callback) self.menuGenerator = callback end
function F:SetDefaultText(text) self.defaultText = text end
function F:GenerateMenu()
    self.options = {}
    local options = self.options
    local root = {CreateRadio = function(_, text, selected, callback, value)
        options[#options + 1] = {text = text, selected = selected, callback = callback, value = value}
    end, CreateButton = function(_, text, callback) options[#options + 1] = {text = text, callback = callback} end}
    self.menuGenerator(self, root)
end
function F:Choose(value)
    if self.enabled == false then return end
    self:GenerateMenu()
    for _, entry in ipairs(self.options) do if entry.value == value then entry.callback(value); return end end
    error("No matching menu choice")
end
function F:SetFont(path, size, flags)
    self.fontPath, self.fontSize, self.fontFlags = path, size, flags
    return true
end
function F:GetFont() return self.fontPath or "Fonts\\FRIZQT__.TTF", self.fontSize or 12, self.fontFlags or "" end
function F:SetJustifyH(value) self.justifyH=value end
function F:SetJustifyV(value) self.justifyV=value end
for _, method in ipairs({"SetAutoFocus", "SetMaxLetters", "SetTextInsets", "SetWordWrap",
    "SetNumeric", "SetMovable", "StartMoving", "StopMovingOrSizing", "SetResizable", "SetResizeBounds", "StartSizing", "SetNormalTexture", "SetPushedTexture",
    "EnableMouse", "EnableMouseWheel", "SetBackdrop", "SetBackdropColor", "SetShadowColor", "SetShadowOffset",
    "SetBackdropBorderColor", "SetClampedToScreen", "SetAllPoints", "SetHighlightTexture",
    "SetTexCoord", "SetCheckedTexture", "SetFontObject", "SetClipsChildren", "SetValueStep", "SetObeyStepOnDrag",
    "RegisterForClicks", "SetHitRectInsets"}) do F[method] = function() end end
function CreateFrame(kind, name, parent, template)
    local f = setmetatable({kind = kind, parent = parent, template = template, shown = true,
        scripts = {}, events = {}, children = {}}, F)
    if name then _G[name] = f end
    frames[#frames + 1] = f
    if parent then parent.children[#parent.children + 1] = f end
    if template == "CommunitiesFrameTabTemplate" then
        f.Icon = f:CreateTexture()
        if RightSideTabMixin then RightSideTabMixin.OnLoad(f) end
    end
    if template == "UICheckButtonTemplate" then f.Text = f:CreateFontString() end
    return f
end
function F:CreateFontString() return CreateFrame("FontString", nil, self) end
function F:GetFontString()
    self.fontString = self.fontString or self:CreateFontString()
    return self.fontString
end
function F:CreateTexture(_,layer,_,sublevel)
    local texture = CreateFrame("Texture", nil, self)
    texture.drawLayer,texture.sublevel = layer,sublevel or 0
    return texture
end
function F:CreateMaskTexture() return CreateFrame("MaskTexture", nil, self) end
function F:AddMaskTexture(mask) self.mask = mask end
function hooksecurefunc(object, method, callback)
    local original = assert(object[method], method)
    object[method] = function(...)
        original(...)
        callback(...)
    end
end
local nativeDepth = 0
function securecallfunction(fn, ...)
    nativeDepth = nativeDepth + 1
    local result = fn(...)
    nativeDepth = nativeDepth - 1
    return result
end
local function nativeGuard(fn)
    return function(...)
        -- securecallfunction does not sanitize addon arguments. Refuse native
        -- view/row initialization from addon code even through that wrapper.
        do
            for level = 2, 40 do
                local info = debug.getinfo(level, "S")
                if not info then break end
                assert(not info.source:find("/ForeverRaidTeams/", 1, true)
                    and not info.source:find("/GuildLookup/", 1, true), "addon tainted a native roster mutator")
            end
        end
        return fn(...)
    end
end
C_Timer = {NewTimer = function(delay, callback)
    local timer = {at = clock + delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer
    return timer
end}
local function advance(seconds)
    local finish = clock + seconds
    while true do
        local nextTimer, index
        for i, t in ipairs(timers) do
            if not t.cancelled and t.at <= finish and (not nextTimer or t.at < nextTimer.at) then nextTimer, index = t, i end
        end
        if not nextTimer then break end
        table.remove(timers, index)
        clock = nextTimer.at
        nextTimer.callback()
    end
    clock = finish
end
function GetTime() return clock end
function GetCursorPosition() return mouseX, mouseY end
local cursor
function SetCursor(value) cursor = value end
function CreateAtlasMarkup(name) return "[" .. name .. "]" end
function time() return math.floor(1800000000 + clock) end
local classes = {[1] = "Warrior", [2] = "Paladin", [3] = "Hunter", [4] = "Rogue", [5] = "Priest",
    [7] = "Shaman", [8] = "Mage", [9] = "Warlock", [11] = "Druid"}
C_CreatureInfo = {GetClassInfo = function(id)
    local name = classes[id]
    return name and {className = name, classFile = name:upper()}
end}
RAID_CLASS_COLORS, CLASS_ICON_TCOORDS = {}, {}
for _, class in pairs(classes) do
    RAID_CLASS_COLORS[class:upper()] = {r = 1, g = 0.8, b = 0.2}
    CLASS_ICON_TCOORDS[class:upper()] = {0, 1, 0, 1}
end
local roster = {
    {name = "Master-Realm", guid = "Player-1-00000001", rank = 0, classID = 1, level = 60, online = true},
    {name = "Officer-Realm", guid = "Player-1-00000002", rank = 1, classID = 2, level = 60, online = true},
    {name = "Raider-Realm", guid = "Player-1-00000003", rank = 4, classID = 8, level = 60, online = true},
    {name = "Sleeper-Realm", guid = "Player-1-00000004", rank = 4, classID = 5, level = 60, online = false},
}
local player, guild, normalizedRealm = roster[1], 12345, "Realm"
function GetNormalizedRealmName() return normalizedRealm end
function UnitGUID() return player.guid end
function UnitClass() return classes[player.classID], classes[player.classID]:upper(), player.classID end
function IsInGuild() return guild ~= nil end
function GetNumGuildMembers() return guild and #roster or 0 end
function GetGuildRosterInfo(index)
    local r = roster[index]
    return r.name, "Rank " .. r.rank, r.rank, r.level, classes[r.classID], "City", "", "", r.online, 0,
        classes[r.classID]:upper(), 0, 0, false, false, 0, r.guid
end
function GuildControlGetRankName(index) return ({"Guild Master", "Officer", "Veteran", "Raider", "Member"})[index] end
function GuildControlGetNumRanks() return 5 end
C_Club = {GetGuildClubId = function() return guild end}
C_GuildInfo = {GuildRoster = function() end, IsGuildReputationEnabled = function() return false end,
    GetPreferredPlaySettingsFeatures = function() return false, false end}
local groupNames, groupRaid, inviteCalls = {}, false, {}
function IsInRaid() return groupRaid end
function IsInGroup(category) return not category and #groupNames > 0 end
function GetNumGroupMembers() return #groupNames > 0 and (#groupNames + 1) or 0 end
function InCombatLockdown() return false end
function UnitIsGroupLeader() return true end
function UnitIsGroupAssistant() return false end
function UnitFullName(unit)
    if unit == "player" then return player.name:match("^(.-)%-") or player.name, normalizedRealm end
    return nil
end
C_PartyInfo = {CanInvite = function() return true end,
    InviteUnit = function(name) inviteCalls[#inviteCalls + 1] = name end,
    ConvertToRaid = function() groupRaid = true end}
C_ChatInfo = {RegisterAddonMessagePrefix = function(prefix) check(prefix == "ForeverTeams2", "registered prefix") end,
    SendAddonMessage = function(prefix, text, channel) messages[#messages + 1] = {prefix, text, channel}; return 0 end}
C_SpecializationInfo = {GetSpecialization = function() return 2 end,
    GetSpecializationInfo = function() return 72, "Fury", "", 0, "DAMAGER" end}
Enum = {SendAddonMessageResult = {Success = 0}}
GameTooltip = {SetOwner = function() end, AddLine = function() end, Show = function() end, Hide = function() end}
function SetUIPanelAttribute(frame, key, value) frame[key] = value end
function UpdateUIPanelPositions() end
local sounds = 0
SOUNDKIT = {IG_MAINMENU_OPTION_CHECKBOX_ON = 1, GUILD_VAULT_OPEN = 12188, TALENT_SCREEN_OPEN = 98765}
local lastSound
function PlaySound(id) check(id == 1 or id == 12188 or id == 47615 or id == SOUNDKIT.TALENT_SCREEN_OPEN, "standard UI sound"); sounds = sounds + 1; lastSound = id end
CommunitiesFrameTabMixin = {OnClick = function(self)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    self:GetParent():SetDisplayMode(self.displayMode)
end}
if arg[1] then
    function CreateFromMixins(...)
        local result = {}
        for i = 1, select("#", ...) do for k, v in pairs(select(i, ...)) do result[k] = v end end
        return result
    end
    assert(loadfile(arg[1] .. "/RightSideTab.lua"))()
    assert(loadfile(arg[1] .. "/CommunitiesTabs.lua"))()
    print("Using Blizzard's actual right-side tab and Communities tab mixins")
end

local addon = {}
UIParent = CreateFrame("Frame")
UIParent:SetSize(1920, 1080)
if arg[2] == "commands" then
    assert(loadfile("raid_teams/tests/commands.lua"))(addon, advance)
    return
end
assert(loadfile("raid_teams/ForeverRaidTeams/Commands.lua"))("ForeverRaidTeams", addon)
local function pointAt(frame, fx, fy)
    local x, y, w, h = frame:GetRect()
    local scale = frame:GetEffectiveScale()
    mouseX, mouseY = (x + w * (fx or 0.5)) * scale, (y + h * (fy or 0.5)) * scale
end
for _, file in ipairs({"Model", "Sync", "Core", "Recipes"}) do assert(loadfile("raid_teams/ForeverRaidTeams/" .. file .. ".lua"))("ForeverRaidTeams", addon) end
local coreEvents = frames[#frames]
assert(loadfile("raid_teams/ForeverRaidTeams/Invites.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Groups.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Assistants.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Attendance.lua"))("ForeverRaidTeams", addon)
local C, M = addon.Core, addon.Model
coreEvents.scripts.OnEvent(coreEvents, "PLAYER_LOGIN")
check(C.me == C:Resolve("Master") and C:CanEdit() and C:IsLeader(), "core uses current authoritative guild rank")
check(C:Resolve("Unknown") == nil and C:Resolve("Raider-OtherRealm") == nil, "no ambiguous cross-realm fallback")
check(C:Resolve("Raider-") == C:Resolve("Raider-Realm"), "legacy empty suffix uses the current realm when available")
check(C:OwnProfile()[2] == 2, "specialization namespace reports own spec")
local classAPI, lookups = C_CreatureInfo.GetClassInfo, 0
C_CreatureInfo.GetClassInfo = function(id) lookups = lookups + 1; return classAPI(id) end
C:RefreshGuild()
check(lookups == 0, "guild refresh reuses the class lookup instead of querying every class for every member")
C_CreatureInfo.GetClassInfo = classAPI
check(#C.ordered == 4 and C:Resolve("Sleeper").online == false, "offline members available")
C_Item = {}
check(C.OwnOnyxiaStatus == nil, "the retired necklace check does not read player inventory")

-- Load UI before Blizzard_Communities exists, then create native frame fixture.
assert(loadfile("raid_teams/ForeverRaidTeams/UI.lua"))("ForeverRaidTeams", addon)
local uiLoader = frames[#frames]
check(addon.UI.panel == nil, "guild UI stays lazy")
COMMUNITIES_FRAME_DISPLAY_MODES = {
    ROSTER = {"CommunitiesList", "MemberList"}, CHAT = {"CommunitiesList", "Chat"},
    GUILD_INFO = {"CommunitiesList", "Info"}, GUILD_BENEFITS = {"CommunitiesList", "Benefits"},
    GUILD_PREFERRED_PLAY_SETTINGS = {"CommunitiesList", "Settings"},
}
CommunitiesFrame = CreateFrame("Frame", nil, UIParent)
local cf = CommunitiesFrame
cf:SetSize(1024, 768)
cf.selectedClubId = guild
cf:Hide()
for _, key in ipairs({"CommunitiesList", "MemberList", "Chat", "Info", "Benefits", "Settings",
    "ChatTab", "RosterTab", "GuildInfoTab", "GuildBenefitsTab", "GuildPreferredPlaySettingsTab"}) do cf[key] = CreateFrame("Frame", nil, cf) end
cf.RosterTab:SetSize(32, 32)
cf.RosterTab.Icon = cf.RosterTab:CreateTexture()
cf.RosterTab.Icon:SetTexture(1234)
function cf:GetSelectedClubId() return self.selectedClubId end
function cf:GetDisplayMode() return self.mode end
function cf:OnClubSelected() self:UpdateCommunitiesTabs() end
function cf:UpdateCommunitiesTabs()
    for _, key in ipairs({"ChatTab", "RosterTab", "GuildInfoTab", "GuildBenefitsTab", "GuildPreferredPlaySettingsTab"}) do self[key]:Hide() end
    if self.mode == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER or self.mode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT then
        self.ChatTab:Show(); self.RosterTab:Show(); self.GuildInfoTab:Show()
    end
end
function cf:SetDisplayMode(mode)
    if self.mode == mode then return end
    self.mode = mode
    local visible = {}
    for _, key in ipairs(mode) do visible[key] = true end
    for _, fields in pairs(COMMUNITIES_FRAME_DISPLAY_MODES) do
        for _, key in ipairs(fields) do self[key]:SetShown(visible[key]) end
    end
    self:UpdateCommunitiesTabs()
end
if arg[2] == "roster" then
    assert(loadfile("raid_teams/tests/roster.lua"))({cf = cf, C = C, M = M, addon = addon, frames = frames, F = F,
        advance = advance, nativeGuard = nativeGuard, coreEvents = coreEvents})
    return
end
if arg[2] == "auto_recipes" then
    for _, file in ipairs({"AutoProfessions", "Onboarding", "AutoRecipes"}) do
        assert(loadfile("raid_teams/ForeverRaidTeams/" .. file .. ".lua"))("ForeverRaidTeams", addon)
    end
    assert(loadfile("raid_teams/tests/auto_recipes.lua"))(addon, advance)
    return
end
if arg[2] == "professions" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/ForeverRaidTeams/Professions.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/tests/professions.lua"))({cf = cf, C = C, M = M, addon = addon, frames = frames, F = F,
        advance = advance, nativeGuard = nativeGuard, coreEvents = coreEvents})
    return
end
if arg[2] == "attendance" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/tests/attendance.lua"))({C = C, M = M, UI = addon.UI, addon = addon, frames = frames, cf = cf, advance = advance})
    return
end
if arg[2] == "onboarding" then
    assert(loadfile("raid_teams/ForeverRaidTeams/Onboarding.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/tests/onboarding.lua"))({C = C, M = M, addon = addon, frames = frames, advance = advance, coreEvents = coreEvents})
    return
end
if arg[2] == "guild_armory" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/tests/guild_armory.lua"))(addon, cf, F, advance)
    return
end
if arg[2] == "statistics" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/ForeverRaidTeams/Professions.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Statistics.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Armory.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/ArmoryView.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/tests/statistics.lua"))({cf = cf, C = C, M = M, UI = addon.UI, addon = addon, frames = frames, F = F, advance = advance, coreEvents = coreEvents, roster = roster})
    return
end
if arg[2] == "leader" or arg[2] == "raid_cooldowns" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/ForeverRaidTeams/Schedule.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidLoot.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Consumables.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidLeader.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidUsage.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidCooldowns.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidCooldownBar.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/RaidLeaderView.lua"))("ForeverRaidTeams", addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/ReadyCheck.lua"))("ForeverRaidTeams", addon)
    if arg[2] == "raid_cooldowns" then
        assert(loadfile("raid_teams/tests/raid_cooldowns.lua"))(addon, advance)
        return
    end
    assert(loadfile("raid_teams/tests/leader.lua"))({cf = cf, C = C, M = M, UI = addon.UI, addon = addon, frames = frames,
        advance = advance, coreEvents = coreEvents})
    return
end
if arg[2] == "guests" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/tests/guests.lua"))({cf = cf, C = C, M = M, addon = addon, frames = frames, F = F,
        advance = advance, nativeGuard = nativeGuard, messages = messages})
    return
end
if arg[2] == "presence" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/tests/presence.lua"))({cf = cf, C = C, M = M, addon = addon, frames = frames,
        nativeGuard = nativeGuard, coreEvents = coreEvents})
    return
end
if arg[2] == "armory" then
    uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
    assert(loadfile("raid_teams/tests/armory.lua"))({cf = cf, C = C, M = M, addon = addon, frames = frames,
        nativeGuard = nativeGuard})
    return
end
if arg[2] == "window" or arg[2] == "window-reverse" then
    assert(loadfile("raid_teams/tests/window.lua"))({cf = cf, C = C, M = M, UI = addon.UI, addon = addon, frames = frames, F = F,
        check = check, advance = advance, install = function() uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities") end,
        nativeDirectory = arg[1] or ".reference", reverse = arg[2] == "window-reverse", nativeGuard = nativeGuard})
    return
end
cf.SetDisplayMode = nativeGuard(cf.SetDisplayMode)
cf.UpdateCommunitiesTabs = nativeGuard(cf.UpdateCommunitiesTabs)
local unsafeCall = assert(loadstring("local frame = ...; securecallfunction(frame.SetDisplayMode, frame, COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER)",
    "@raid_teams/ForeverRaidTeams/regression.lua"))
check(not pcall(unsafeCall, cf), "native guard rejects tainted initialization even inside securecallfunction")
uiLoader.scripts.OnEvent(uiLoader, "ADDON_LOADED", "Blizzard_Communities")
local UI = addon.UI
check(UI.panel and not uiLoader.scripts.OnEvent and next(uiLoader.events) == nil, "installs once and unregisters loader")
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER)
cf:Show()
check(UI.tab:IsVisible() and not UI.panel:IsShown(), "Raid Teams tab available beside roster")
UI.tab:Click()
check(UI.panel:IsVisible() and cf.MemberList:IsShown(), "addon panel covers the untouched native roster")
check(cf.RosterTab:IsShown() and cf.ChatTab:IsShown() and cf.GuildInfoTab:IsShown(), "built-in tabs remain reachable")
check(UI.tab.template == "CommunitiesFrameTabTemplate", "tab inherits native border and highlight")
check(UI.tab.Icon:GetTexture() ~= nil and UI.tab:GetWidth() == cf.RosterTab:GetWidth(), "native-sized tab has icon")
local beforeSound = sounds
UI.tab:Click()
check(sounds == beforeSound + 1, "native tab click plays one sound")
check(lastSound == 12188, "Raid Rosters uses the guild-bank opening sound")
check(#UI.rows == 25 and #UI.groups == 5 and #UI.teamButtons == 4, "four teams with four groups and a bench")
check(not UI.browser.list:IsShown() and not UI.matches and not UI.browser.search.focus, "member dropdown starts hidden")
local filter=UI.browser.offline
filter:SetChecked(false); filter:Click()
check(not UI.browser.list:IsShown() and not UI.matches and not UI.offline, "filter leaves closed results hidden")
filter:SetChecked(true); filter:Click()
UI:Refresh()
check(not UI.browser.list:IsShown() and not UI.matches, "refresh respects manual collapse")
UI.browser.arrow:Click()
check(UI.browser.list:IsShown(), "arrow opens the member dropdown")
filter.hover=true
UI.browser.list.scripts.OnEvent()
filter:SetChecked(false); filter:Click()
check(UI.browser.list:IsShown() and UI.matches, "filter keeps open results visible")
for _,m in ipairs(UI.matches) do check(m.online,"offline members filtered in place") end
filter:SetChecked(true); filter:Click()
filter.hover=false
UI.browser.search:SetText("Raider")
UI.browser.arrow:Click()
check(not UI.browser.list:IsShown() and not UI.matches and not UI.browser.search.focus
    and UI.browser.search:GetText() == "Raider", "arrow dismisses filtered results without losing text")
UI.browser.arrow:Click()
check(UI.browser.list:IsShown() and #UI.matches > 0, "arrow reopens filtered results")
UI.browser.clear:Click()
UI.browser.arrow:Click()
check(not UI.browser.list:IsShown(), "arrow closes the unfiltered dropdown without picking a player")
UI.rows[21]:Click()
check(UI.browser.list:IsShown() and UI:AssignmentSlot() == 21, "selecting a bench vacancy opens member search")
UI.browser.search.scripts.OnArrowPressed(nil, "DOWN")
local reserveName = UI.matches[2].name
UI.browser.search.scripts.OnTabPressed()
UI.browser.search.scripts.OnEnterPressed()
check(UI:Record(21)[3] == reserveName and M.Count(C.db,1) == 0 and not UI.browser.list:IsShown(),
    "arrow, tab, and enter add to bench without filling active positions")
UI.teamButtons[2]:Click()
check(not UI.browser.list:IsShown(), "new team starts with member list hidden")
UI.browser.arrow:Click()
UI.teamButtons[1]:Click()
check(not UI.browser.list:IsShown(), "team change closes the member list to expose the bench")
UI.browser.search.scripts.OnMouseDown()
check(#UI.matches == 0 and UI.clearRoster.enabled, "bench-only team omits assigned member and supports clearing")
UI.browser.search.scripts.OnEscapePressed()
check(not UI.matches and not UI.browser.list:IsShown(), "Escape dismisses the dropdown")
UI.rows[21]:Click()
check(UI.rows[21]:IsVisible() and not UI.inspector:IsShown() and UI:Record(21)[3] == reserveName,
    "first click keeps the occupied bench row visible for the second click")
UI.rows[21].scripts.OnDoubleClick(UI.rows[21], "LeftButton")
check(not UI:Record(21) and not UI.inspector:IsShown(), "double-click removes a reserve without opening player info")
UI.rows[1]:Click()
check(UI.selectedSlot == 1 and UI.browser:IsVisible() and not UI.inspector:IsShown(), "empty position uses persistent picker without popup")
check(UI.matches[1].online, "online candidates appear first")
UI.browser.search:SetText("Raider")
UI.browser.search:SetFocus()
local clickedName
local oldRoster = addon.Roster
addon.Roster = {Menu = function(_, _, name) clickedName = name end, Refresh = function() end}
GuildLookupNativeAPI = {Prepare = function() error("raid browser must not prepare native member rows") end}
for _, b in ipairs(UI.browser.rows) do
    if b.member and b.member.name == roster[3].name then
        b.scripts.OnClick(b, "RightButton")
        check(clickedName == roster[3].name and UI.browser.search:GetText() == "Raider" and not C.db.records[101],
            "right-clicking a queried name opens shared-role actions without native initialization or clearing search")
        b:Click(); break
    end
end
GuildLookupNativeAPI = nil
addon.Roster = oldRoster
check(C.db.records[101][3] == roster[3].name and C.db.records[101][4] == 8, "one click adds player with actual guild class")
check(UI.rows[1].icon:GetTexture() == "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes", "unset spec uses the class icon")
check(UI.selectedSlot == nil and UI.browser:IsVisible(), "picker stays ready for next addition")
check(UI.browser.search:GetText() == "Raider" and not UI.browser.list:IsShown(), "assignment dismisses results and preserves the current search")
UI.browser.search.scripts.OnMouseDown()
for _, member in ipairs(UI.matches) do check(member.name ~= roster[3].name, "assigned player omitted from available pool") end
UI:Edit(1)
check(UI.inspector:IsVisible() and not UI.browser:IsShown(), "occupied position opens inline inspector")
UI.inspector.role.buttons[3]:Click()
UI.inspector.spec.buttons[3]:Click()
check(C:RoleFor(roster[3].name) == 3 and C.db.records[101][6] == 3, "shared role and spec changes save immediately")
check(UI.rows[1].icon:GetTexture() == M.SpecIcon(8, 3), "assigned spec uses its talent-tree icon")
check(not UI.inspector.auto and not UI.inspector.move and not UI.inspector.remove,
    "the three redundant inspector controls are removed")
local mainRecord, mainRole = C.db.records[101], C:RoleFor(roster[3].name)
UI.inspector.offSpec.buttons[2]:Click()
check(C:OffSpecFor(roster[3].name, 8) == 2 and UI.inspector.offSpec.buttons[2].selected:IsShown()
    and C.db.records[101] == mainRecord and C:RoleFor(roster[3].name) == mainRole,
    "off-spec icon clicks save without changing the main spec, role or roster record")
UI.inspector.offSpec.buttons[2]:Click()
check(C:OffSpecFor(roster[3].name, 8) == 0 and not UI.inspector.offSpec.buttons[2].selected:IsShown(), "clicking the selected off-spec clears it")
UI.inspector.offSpec.buttons[1]:Click()
UI.inspector.spec.buttons[3]:Click()
check(C.db.records[101][6] == 0 and UI.rows[1].icon:GetTexture() == "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
    and C:OffSpecFor(roster[3].name, 8) == 1, "clearing main spec restores the class icon while keeping off-spec independent")
UI.inspector.spec.buttons[3]:Click()
local glyphs = UI.inspector.offSpec.buttons
check(glyphs[1].icon:GetTexture() == M.SpecIcon(8, 1) and glyphs[3].icon:GetTexture() == M.SpecIcon(8, 3), "all three spec buttons use the selected class's talent icons")
local offSpecMe = C.me; C.me = C:Resolve(roster[3].name); UI:Refresh()
glyphs[2]:Click()
check(not glyphs[2]:IsEnabled() and C:OffSpecFor(roster[3].name, 8) == 1
    and not C:SetOffSpec(roster[3].name, 8, 2), "non-officers cannot edit roster off-specs")
C.me = offSpecMe; UI:Refresh()
check(UI.rows[1].name:GetText() == "Raider", "saved row renders guild player")
check(C:SaveSlot(1, 7, roster[3].name, 8, 4, 2), "move player to another group")
check(C.db.records[101][3] == "" and C.db.records[107][3] == roster[3].name, "move clears previous position")
check(C:SaveSlot(2, 1, roster[3].name, 8, 4, 1), "same player may join another team")
UI.teamButtons[2]:Click(); UI:Edit(1)
check(UI.draft.offSpec == 1 and C:OffSpecFor(roster[3].name, 5) == 0, "off-spec follows a player across teams but never leaks onto another class")
UI.teamButtons[1]:Click()
check(not C:SaveSlot(1, 1, "Outsider-Realm", 8, 4, 1), "non-guild assignment rejected")
check(not C:SaveSlot(1, 26, roster[3].name, 8, 4, 1) and not C:RemoveSlot(1, 26), "20 active plus five bench slots enforced beneath UI")
UI.rows[7]:Click()
check(C.db.records[107][3] == roster[3].name, "a single assigned-row click still opens the editor without removing the player")
UI.rows[7].scripts.OnDoubleClick(UI.rows[7], "RightButton")
check(C.db.records[107][3] == roster[3].name, "right double-click never removes an assignment")
UI.rows[7].scripts.OnDoubleClick(UI.rows[7], "LeftButton")
check(C.db.records[107][3] == "" and C.db.records[201][3] == roster[3].name and not UI.draft,
    "left double-click removes the assignment only from the displayed team and closes its inspector")
check(C:SaveSlot(1, 7, roster[3].name, 8, 4, 2), "restore a player for concurrent-update double-click testing")
UI.rows[7]:Click()
check(C:SaveSlot(1, 7, roster[3].name, 8, 4, 3), "an incoming assignment can change between clicks")
UI.rows[7].scripts.OnDoubleClick(UI.rows[7], "LeftButton")
check(C.db.records[107][3] == roster[3].name and C.db.records[107][6] == 3,
    "a changed assignment is not removed by a double-click aimed at the previous record")
UI.rows[7]:Click(); UI:BeginDrag(7)
UI.rows[7].scripts.OnDoubleClick(UI.rows[7], "LeftButton")
check(UI.drag and C.db.records[107][3] == roster[3].name, "double-click removal cannot fire during a drag")
UI:CancelDrag(); UI:CloseEditor()
check(C:Rename(1, "Thursday Raid"), "team renamed")
check(UI.teamButtons[1].text:GetText():find("Thursday Raid", 1, true), "renamed team rendered")
check(not C:Rename(1, "Bad|name"), "unsafe team name rejected")
do
    local master, before = C.me, C.db.records[100]
    for team = 1, 4 do
        check(M.TeamColor(C.db, team).id == team and UI.teamButtons[team].text.color[1] == M.teamColors[team].r,
            "team tabs have distinct defaults before choosing colors")
    end
    UI.rename:Click()
    local box = UI.renameBox
    check(box:IsVisible() and #box.swatches == 16 and box.swatches[1].check:IsShown(), "edit team shows current color")
    box.swatches[6]:Click()
    check(box.colorID == 6 and box.swatches[6].check:IsShown() and not box.swatches[1].check:IsShown()
        and box.edit.color[2] == M.teamColors[6].g and C.db.records[100] == before, "selection previews locally")
    box.cancel:Click()
    check(not box:IsShown() and not box.db and C.db.records[100] == before, "cancel discards color preview")
    UI.rename:Click(); box.swatches[5]:Click(); box.save:Click()
    local color = M.teamColors[5]
    check(not box:IsShown() and M.TeamColor(C.db, 1) == color and M.TeamColor(C.db, 2).id == 2,
        "save changes one team only")
    check(UI.teamButtons[1].line.color[2] == color.g and UI.teamButtons[1].fill.color[3] == color.b
        and UI.title.color[2] == color.g, "active title, line and fill match")
    assert(C:Rename(1, "Thursday Raid"))
    check(M.TeamColor(C.db, 1) == color, "a name-only edit retains the chosen color")
    UI.rename:Click(); box.swatches[3]:Click()
    C.me = C:Resolve("Raider"); UI:Refresh()
    check(not box:IsShown() and not UI.rename:IsEnabled() and not C:Rename(1, "Forged", 2),
        "losing officer permission cancels the draft and prevents color changes")
    C.me = master; UI:Refresh()
    UI.rename:Click(); box.swatches[4]:Click()
    assert(C:Rename(1, "Thursday Raid", 8))
    box.save:Click()
    check(not box:IsShown() and M.TeamColor(C.db, 1).id == 8, "a stale draft cannot overwrite an incoming team edit")
    check(not C:Rename(1, "Thursday Raid", 17), "reject invalid palette IDs")
end
check(UI.access == nil and C.SetEditorRank == nil, "access dropdown and configurable editing API removed")
local oldPolicy = C.db.policy
C.db.policy = {999, C.me.guid, 9}
check(not C:CanEdit(C:Resolve(roster[3].name)), "legacy policy cannot grant lower-rank editing")
C.db.policy = oldPolicy
UI:Edit(7)
UI:UseReport()
check(UI.autoRequest, "requests live player report")
advance(3)
C.sync:Receive("ForeverTeams2", "P|12345|Raider-Realm|8|1|4", "GUILD", "Raider-Realm")
check(UI.draft.spec == 1 and not UI.autoRequest, "explicit use-report action applies received spec")
check(C.db.records[107][6] == 1, "background reports only apply after explicit officer request")
UI:CloseEditor()
UI:Edit(2)
UI.browser.search:SetText("")
for _, b in ipairs(UI.browser.rows) do if b.member and b.member.name == player.name then b.plus:Click(); break end end
UI:Edit(2)
UI:UseReport()
check(UI.draft.spec == 2 and not UI.autoRequest, "own spec report works without a self-message round trip")
check(UI.rows[2].icon:GetTexture() == "Interface\\Icons\\Ability_Warrior_InnerRage", "Fury uses the Fury icon")
UI:CloseEditor()
UI:Refresh()
UI.browser.search:SetText("paladin")
check(#UI.matches == 1 and UI.matches[1].name == roster[2].name, "picker searches class as well as name")
UI.browser.search:SetText("")
local ordered = C.ordered
C.ordered = {}
for i = 1, 197 do C.ordered[i] = {name = ("Candidate%03d-Realm"):format(i), classID = 8, online = true} end
UI:Candidates()
UI.browser.scroll:SetValue(5)
check(UI.offset == 5 and UI.browser.rows[1].member.name == "Candidate006-Realm", "visible native scrollbar browses large guild list")
UI.browser.list.scripts.OnMouseWheel(UI.browser.list, -1)
check(UI.offset == 8, "mouse wheel advances available guild list")
C.ordered = ordered
UI:Refresh()
UI:SelectGroup(1)
local firstEmpty = UI:FindEmpty(1)
UI.browser.search:SetText("Paladin")
UI.browser.search.scripts.OnEnterPressed()
check(C.db.records[100 + firstEmpty][3] == roster[2].name, "one-click additions continue into next empty group slot")
for _, size in ipairs({{580, 360}, {700, 420}, {800, 500}}) do
    UI.panel:SetSize(size[1], size[2]); UI:Layout()
    for group, g in ipairs(UI.groups) do
        for i = 1, 5 do
            local row = UI.rows[(group - 1) * 5 + i]
            check(-row.point[3] + row:GetHeight() <= g:GetHeight() - 3, "all five rows fit inside each group")
        end
    end
    local form = UI.inspector
    check(-form.spec.point[3] + form.spec:GetHeight() < form:GetHeight() - 58,
        "inspector controls fit above actions at every supported size")
end

-- Automatic assignment fills the next available position across full groups.
UI.team = 4; UI:CloseEditor()
for slot = 1, M.SLOTS do
    if slot ~= 14 and slot ~= 15 then
        assert(M.Edit(C.db, C.me.guid, 400 + slot, "Existing" .. slot .. "-Realm", 8, 3, 1))
    end
end
UI:SelectGroup(1); UI.browser.search:SetText("Raider")
UI.browser.rows[1]:Click()
check(C.db.records[414][3] == roster[3].name and UI.selectedGroup == 3 and UI.browser.search:GetText() == "Raider",
    "a name click skips full Groups 1 and 2 and fills the first empty slot below Group 3's existing players")
UI.browser.search:SetText("Officer"); UI.browser.rows[1]:Click()
check(C.db.records[415][3] == roster[2].name and M.Count(C.db, 4) == 20,
    "the next name click fills the following empty slot without another group selection")
local fullDigest = M.Digest(C.db)
UI.browser.search:SetText("Master"); UI.browser.rows[1]:Click()
check(M.Digest(C.db) == fullDigest and UI.status:GetText() == "This team is full (20/20)",
    "clicking a candidate in a full team does not replace anyone")
check(C:RemoveSlot(4, 2), "prepare a vacancy before the selected group")
UI:SelectGroup(4); UI.browser.search:SetText("Master"); UI.browser.rows[1]:Click()
check(C.db.records[402][3] == roster[1].name and UI.selectedGroup == 1,
    "automatic assignment wraps to an earlier group's vacancy when later groups are full")
check(C:RemoveSlot(4, 18), "prepare an explicitly selected vacancy")
UI:Edit(18); UI.browser.search:SetText("Sleeper"); UI.browser.rows[1].plus:Click()
check(C.db.records[418][3] == roster[4].name and UI.selectedGroup == 4,
    "the separate plus button still honours an explicitly selected empty slot")
UI.browser.search:SetText("")

-- Clearing one team requires a current, explicit confirmation and publishes
-- normal versioned removals without touching another team or shared metadata.
check(C:Rename(4, "Practice Raid"), "prepare a named roster for confirmation")
local beforeClear = M.Digest(C.db)
local roleLedger, professionLedger = M.RoleDigest(C.db), M.ProfessionDigest(C.db)
local otherTeamRecord, teamNameRecord = C.db.records[107], C.db.records[400]
UI.clearRoster:Click()
local clearDialog = UI.clearDialog
check(clearDialog:IsVisible() and clearDialog.team == 4 and clearDialog.message:GetText():find("Practice Raid", 1, true)
    and M.Digest(C.db) == beforeClear, "clear button asks about the named selected team before changing any assignments")
check(clearDialog:GetFrameStrata() == "DIALOG" and clearDialog.scripts.OnMouseWheel,
    "confirmation covers the addon content and consumes background scrolling")
clearDialog.cancel:Click()
check(not clearDialog:IsShown() and not clearDialog.db and not clearDialog.team and M.Digest(C.db) == beforeClear,
    "Cancel drops confirmation context without modifying the roster")
local confirmationFrames = #frames
UI.clearRoster:Click()
check(#frames == confirmationFrames, "reopening the confirmation reuses all dialog controls")
UI.teamButtons[2]:Click()
clearDialog.confirm:Click()
check(not clearDialog:IsShown() and M.Digest(C.db) == beforeClear,
    "switching teams cancels confirmation and an old accept cannot clear either team")
UI.teamButtons[4]:Click(); UI.clearRoster:Click()
local masterRank = C.me.rank
C.me.rank = 4
clearDialog.confirm:Click()
check(M.Digest(C.db) == beforeClear and not C:ClearTeam(4), "permission loss blocks both an open confirmation and direct clearing")
C.me.rank = masterRank; UI:Refresh(); UI.clearRoster:Click()
local originalGuild = C.guild
C.guild = "other-guild"
clearDialog.confirm:Click(); C.guild = originalGuild
check(M.Digest(C.db) == beforeClear, "a confirmation from a different guild session is rejected")
UI.clearRoster:Click(); cf:Hide()
check(not clearDialog:IsShown() and not clearDialog.db and not clearDialog.author and M.Digest(C.db) == beforeClear,
    "closing the guild window discards pending destructive confirmation")
cf:Show(); UI.tab:Click()
check(addon.Inviter:Start(4), "prepare pending invitations for the roster being cleared")
local clearMessages, recordSender = {}, C.sync.Record
C.sync.Record = function(sync, key, record)
    clearMessages[#clearMessages + 1] = {key, record}
    return recordSender(sync, key, record)
end
local remoteBeforeClear = M.Load(C.db)
UI.clearRoster:Click(); clearDialog.confirm:Click()
C.sync.Record = recordSender
check(M.Count(C.db, 4) == 0 and not clearDialog:IsShown() and not UI.clearRoster.enabled,
    "confirm clears all selected-team slots and disables Clear roster on an empty team")
check(not addon.Inviter.run and not addon.Inviter.timer, "clearing a roster cancels its pending invitation batch")
check(C.db.records[107] == otherTeamRecord and C.db.records[400] == teamNameRecord
    and M.RoleDigest(C.db) == roleLedger and M.ProfessionDigest(C.db) == professionLedger,
    "other teams, the selected team's name, shared roles and professions are preserved")
check(#clearMessages == 25, "every slot including bench gets a versioned removal for guild synchronization")
for i = #clearMessages, 1, -1 do
    local key, record = unpack(clearMessages[i])
    check(((key >= 401 and key <= 420) or (key >= 441 and key <= 445)) and record[3] == "" and M.Merge(remoteBeforeClear, key, record),
        "clear synchronizes only selected-team slot removals")
end
check(M.Count(remoteBeforeClear, 4) == 0 and remoteBeforeClear.records[107][3] == otherTeamRecord[3],
    "a receiving guild client clears the same team even when removals arrive in reverse order")
check(not C:ClearTeam(0) and not C:ClearTeam(5), "clearing rejects invalid team identifiers")
local clearClock = C.db.clock
C.db.clock = 1999999981
local remainingRecord = C.db.records[107]
check(not C:ClearTeam(1) and C.db.records[107] == remainingRecord, "revision exhaustion refuses the whole operation before any slot changes")
C.db.clock = clearClock

-- Exercise the production grouping adapter against live-style GUID/index data.
local originalGUID, originalRaid, originalGroup, originalSize = UnitGUID, IsInRaid, IsInGroup, GetNumGroupMembers
local raidGroups, liveMoves = {1, 2}, 0
UnitGUID = function(unit)
    if unit == "raid1" then return roster[1].guid elseif unit == "raid2" then return roster[3].guid end
    return originalGUID(unit)
end
IsInRaid = function() return true end
IsInGroup = function(category) return not category end
GetNumGroupMembers = function() return 2 end
GetRaidRosterInfo = function(index) return "Live member", 0, raidGroups[index] end
SetRaidSubgroup = function(index, group)
    check(index == 2, "native grouping adapter uses the matching raid index by GUID")
    raidGroups[index] = group; liveMoves = liveMoves + 1
end
SwapRaidSubgroup = function() error("this fixture has empty target groups") end
UI.teamButtons[2]:Click(); UI.autoGroups:Click(); advance(1)
check(raidGroups[2] == 1 and liveMoves == 1 and addon.Grouping.run and not addon.Grouping.timer
    and UI.autoGroups:GetText() == "Stop grouping", "Auto groups applies the selected saved team and idles after the server snapshot matches")
check(C:SaveSlot(2, 7, roster[3].name, 8, 3, 1), "move a saved assignment while grouping is enabled")
advance(1)
check(raidGroups[2] == 2 and liveMoves == 2, "a saved drag/move wakes real subgroup placement")
UI.teamButtons[1]:Click()
check(not addon.Grouping.run and not addon.Grouping.timer, "switching teams stops the previous live grouping session")
UI.invite:Click()
check(addon.Inviter.run and addon.Grouping.run, "Invite team also arms automatic grouping for arriving members")
UI.invite:Click()
check(not addon.Inviter.run and not addon.Grouping.run, "cancelling invitations also stops automatic grouping")
UI.autoGroups:Click(); cf:Hide()
check(not addon.Grouping.run and not addon.Grouping.timer, "closing the tab cancels grouping and releases its session")
UnitGUID, IsInRaid, IsInGroup, GetNumGroupMembers = originalGUID, originalRaid, originalGroup, originalSize
GetRaidRosterInfo, SetRaidSubgroup, SwapRaidSubgroup = nil, nil, nil
cf:Show(); UI.tab:Click()

-- Actual drag callbacks move/swap both records without losing role/spec data.
UI.team = 3
check(C:SaveSlot(3, 1, roster[3].name, 8, 4, 3), "prepare drag source")
check(C:SaveSlot(3, 6, roster[2].name, 2, 2, 1), "prepare occupied drop target")
UI:Refresh()
pointAt(UI.rows[1], 0.3, 0.4)
UI.rows[1].scripts.OnMouseDown(UI.rows[1], "LeftButton")
mouseX = mouseX + 2; UI.dragStartWatcher.scripts.OnUpdate()
check(not UI.drag, "two pixels still permits a normal click")
mouseX = mouseX + 1; UI.dragStartWatcher.scripts.OnUpdate()
check(UI.drag and UI.dragGhost:IsShown(), "three pixels starts dragging immediately without the engine's hold threshold")
check(UI.dragGhost.icon:GetTexture() == M.SpecIcon(8, 3), "drag ghost preserves the spec icon")
UI:CancelDrag()
check(not UI.dragStartWatcher.scripts.OnUpdate, "drag arming stops when the interaction ends")
-- Cursor positions and drag anchors stay in physical pixels across UI scales.
UIParent:SetScale(0.9); cf:SetScale(0.85); UI.rows[1]:SetScale(1.1)
pointAt(UI.rows[1], 0.3, 0.4)
local sourceLeft, sourceBottom = UI.rows[1]:GetRect()
local sourceScale = UI.rows[1]:GetEffectiveScale()
UI.rows[1].scripts.OnMouseDown(UI.rows[1], "LeftButton")
UI.rows[1].scripts.OnDragStart()
local point = UI.dragGhost.point
local ghostScale = UI.dragGhost:GetEffectiveScale()
check(math.abs(point[4] * ghostScale - sourceLeft * sourceScale) < 0.00001
    and math.abs(point[5] * ghostScale - sourceBottom * sourceScale) < 0.00001, "grab starts without jumping at mixed UI scales")
local oldX, oldY = point[4] * ghostScale, point[5] * ghostScale
mouseX, mouseY = mouseX + 37, mouseY - 11
UI.dragGhost.scripts.OnUpdate()
check(math.abs(UI.dragGhost.point[4] * ghostScale - oldX - 37) < 0.00001
    and math.abs(UI.dragGhost.point[5] * ghostScale - oldY + 11) < 0.00001, "drag follows pointer immediately with the grab offset preserved")
UI:CancelDrag()
UIParent:SetScale(1); cf:SetScale(1); UI.rows[1]:SetScale(1)
pointAt(UI.rows[1], 0.3, 0.4)
UI.rows[1].scripts.OnEnter()
check(cursor == nil, "hovering an editable assignment keeps the normal cursor")
UI.rows[1].scripts.OnMouseDown(UI.rows[1], "LeftButton")
UI.rows[1].scripts.OnDragStart()
check(UI.drag and UI.dragGhost:IsVisible() and UI.dragGhost.scripts.OnUpdate, "drag creates temporary cursor label")
check(cursor == "UI_MOVE_CURSOR" and UI.rows[1]:GetAlpha() < 0.5, "four-way cursor and suspended source feedback")
UI:Refresh()
check(UI.rows[1]:GetAlpha() < 0.5, "roster refresh preserves suspended source")
pointAt(UI.rows[6])
UI.dragGhost.scripts.OnUpdate()
check(UI.dropTarget == 6 and UI.dropMode == "swap" and UI.rows[6].drop:IsShown(), "occupied drop preview matches physical target")
UI.rows[1].scripts.OnDragStop()
check(C.db.records[301][3] == roster[2].name and C.db.records[306][3] == roster[3].name,
    "dropping on occupied position swaps players")
check(not UI.inspector:IsShown() and UI.browser:IsVisible(), "drop does not unexpectedly open the assignment inspector")
check(C.db.records[301][4] == 2 and C.db.records[301][5] == 2 and C.db.records[301][6] == 1
    and C.db.records[306][4] == 8 and C.db.records[306][5] == 4 and C.db.records[306][6] == 3,
    "swap preserves both class/role/spec assignments")
check(not UI.drag and not UI.dragGhost:IsShown() and not UI.dragGhost.scripts.OnUpdate, "drop releases drag updates")
check(cursor == nil and UI.rows[1]:GetAlpha() == 1, "drop restores the normal cursor while still hovering a player")
UI.rows[6].scripts.OnLeave()
check(cursor == nil, "leaving the row restores normal cursor")
SetCursor("CAST_CURSOR")
UI:CancelDrag()
check(cursor == "CAST_CURSOR", "inactive cleanup leaves unrelated cursors alone")
SetCursor(nil)
UI.rows[6].scripts.OnDragStart()
UI.rows[11].scripts.OnReceiveDrag()
UI.rows[6].scripts.OnDragStop()
check(C.db.records[306][3] == "" and C.db.records[311][3] == roster[3].name, "empty-slot drop moves and clears source")
UI.rows[11].scripts.OnDragStart()
pointAt(UI.groups[4], 0.5, 1 - 12 / UI.groups[4]:GetHeight())
UI.rows[11].scripts.OnDragStop()
check(C.db.records[311][3] == "" and C.db.records[316][3] == roster[3].name, "group header drop chooses first empty position")
UI.rows[16].scripts.OnDragStart()
C:SaveSlot(3, 16, roster[3].name, 8, 1, 3)
UI:EndDrag(17)
check(not C.db.records[317] and C.db.records[316][5] == 1, "concurrent source update cancels stale drag")
UI.rows[16].scripts.OnDragStart()
local beforeCancel = M.Digest(C.db)
mouseX, mouseY = -1000, -1000
UI:EndDrag()
check(M.Digest(C.db) == beforeCancel and not UI.drag and cursor == nil and UI.rows[16]:GetAlpha() == 1,
    "drop outside roster cancels and restores cursor/source")
UI:Edit(16)
UI.inspector.role.buttons[1]:Click()
check(UI.rows[16].role.atlas == "roleicon-tiny-tank" and UI.inspector.role.buttons[1].fill:IsShown(), "tank icon on row and selected control")
UI.inspector.role.buttons[2]:Click()
check(UI.rows[16].role.atlas == "roleicon-tiny-healer", "healer icon on row")
UI.inspector.role.buttons[3]:Click()
check(UI.rows[16].role.atlas == "roleicon-tiny-dps" and C:RoleFor(C.db.records[316][3]) == 3, "DPS uses the shared role ledger")
UI.inspector.role.clear:Click()
check(not UI.rows[16].role:IsShown() and C:RoleFor(C.db.records[316][3]) == 0, "shared role can be cleared")
check(not C:MoveSlot(3, 1, 26), "drag cannot exceed the bench")
local activeBefore, benched = M.Count(C.db, 3), UI:Record(1)
UI:BeginDrag(1)
check(UI.groups[5]:IsVisible(), "drag reveals bench even with inspector open")
pointAt(UI.rows[21]); UI:EndDrag()
check(UI:Record(21)[3] == benched[3] and not UI:Record(1) and M.Count(C.db, 3) == activeBefore - 1
    and C:TeamsFor(benched[3]) ~= "" and not C:TeamContains(3, benched[3]), "bench retains team tag outside active raid")
UI:BeginDrag(21); UI:EndDrag(16)
check(UI:Record(16)[3] == benched[3] and UI:Record(21), "bench swaps with active player")
UI:BeginDrag(16); UI:EndDrag(21)
UI:BeginDrag(21); UI:EndDrag(1)
check(UI:Record(1)[3] == benched[3] and not UI:Record(21) and M.Count(C.db, 3) == activeBefore, "drag back to active roster")
for slot = 17, 20 do M.Edit(C.db, C.me.guid, 300 + slot, "Occupied" .. slot .. "-Realm", 8, 4, 1) end
UI:Refresh()
pointAt(UI.rows[1]); UI:BeginDrag(1)
pointAt(UI.groups[4], 0.5, 1 - 12 / UI.groups[4]:GetHeight())
UI.dragGhost.scripts.OnUpdate()
check(UI.blockedGroup == 4 and UI.groups[4].drop:IsShown(), "full-group header previews a blocked drop")
local fullGroupDigest = M.Digest(C.db)
UI:EndDrag()
check(M.Digest(C.db) == fullGroupDigest and not UI.groups[4].drop:IsShown(), "blocked drop leaves assignments intact and clears highlight")
UI:CloseEditor()

-- Invite toolbar uses the production API adapter and cancels unsent work.
UI.team = 4
C:SaveSlot(4, 1, roster[2].name, 2, 2, 1)
UI:Refresh()
local callCount = #inviteCalls
UI.invite:Click()
check(#inviteCalls == callCount + 1 and inviteCalls[#inviteCalls] == roster[2].name, "invite button calls native party invite API")
check(addon.Inviter.run and UI.invite:GetText() == "Cancel invites", "active batch has a cancel button")
UI.invite:Click()
check(not addon.Inviter.run and not addon.Inviter.timer and UI.invite:GetText() == "Invite team", "cancel button stops batch")
UI.invite:Click()
UI:BeginDrag(1)
cf:Hide()
check(not addon.Inviter.run and not addon.Inviter.timer and not UI.drag and not UI.dragGhost.scripts.OnUpdate and cursor == nil,
    "closing guild UI releases invitation and drag work")
cf:Show()
UI.tab:Click()
UI.team = 1
UI:CloseEditor(); UI:Refresh()
advance(0.25)

-- Simulate login as a viewer, using the same account-wide saved guild plan.
player = roster[3]
C:RefreshGuild()
check(not C:CanEdit() and not C:IsLeader(), "ordinary member is a viewer")
UI:BeginDrag(7)
check(not UI.drag and not C:MoveSlot(1, 7, 8), "viewer cannot drag or directly move records")
check(UI.invite.enabled == false, "invite button requires editing rank")
check(not UI.clearRoster.enabled and not C:ClearTeam(1), "Clear roster remains officer/GM only")
UI.rows[7]:Click()
check(UI.draft and UI.inspector:IsVisible() and UI.inspector.role.enabled and not UI.inspector.class.enabled,
    "member can edit own shared role while roster controls remain disabled")
UI.rows[7].scripts.OnDoubleClick(UI.rows[7], "LeftButton")
check(C.db.records[107][3] == roster[3].name, "double-click cannot remove assignments for a non-officer")
local viewDigest = M.Digest(C.db)
UI.inspector.role.buttons[1]:Click()
UI:Apply("role", 1)
check(M.Digest(C.db) == viewDigest and C:RoleFor(player.name) == 1, "member role changes never mutate team assignments")
local ownRoles = M.RoleDigest(C.db)
UI:Edit(2)
UI:Apply("role", 2)
check(M.RoleDigest(C.db) == ownRoles and not UI.inspector.role.enabled, "member cannot edit another player's role")
check(not C:SaveSlot(1, 1, roster[3].name, 8, 4, 1) and not C:RemoveSlot(1, 7), "mutations guarded beneath UI")
check(C.SetEditorRank == nil, "no configurable permission mutation API")
UI:CloseEditor(); UI:Refresh(); UI.browser.search:SetText("Sleeper")
local viewerDigest = M.Digest(C.db)
UI.browser.rows[1]:Click()
check(M.Digest(C.db) == viewerDigest, "a non-officer name click cannot add a player")
UI.rows[7].scripts.OnEnter()
UI.rows[7].scripts.OnLeave()
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT)
check(not UI.panel:IsShown() and UI.tab:IsShown(), "native chat navigation works")
UI.tab:Click()
cf.selectedClubId = 99999
cf:OnClubSelected()
check(not UI.panel:IsShown() and not UI.tab:IsShown(), "another community exits custom panel")
cf.selectedClubId = guild
cf:OnClubSelected()
UI.tab:Click()

player = roster[1]
C:RefreshGuild()
UI:Edit(7)
UI.inspector.class:GenerateMenu()
check(#UI.inspector.class.options == 9, "native class menu contains supported guild classes")
local frameCount = #frames
cf:Hide()
check(not UI.draft and not UI.inspector:IsShown() and not UI.matches and not UI.autoRequest and not UI.rowClickTarget,
    "closing guild UI drops inspector, candidate arrays, pending report and double-click target")
check(UI.browser.search:GetText() == "" and not UI.browser.search.focus, "closing clears search and focus")
for _, b in ipairs(UI.browser.rows) do check(b.member == nil, "candidate references cleared") end
for i = 1, 20 do cf:Show(); UI.tab:Click(); UI:Edit(7); cf:Hide() end
check(#frames == frameCount, "reopening reuses UI frames")
check(C.db.records[107][3] == roster[3].name, "saved teams survive window close")

-- Guild leave/switch isolates data, disables edits and cancels old queue.
local oldDB, oldSync = C.db, C.sync
guild = nil
C:RefreshGuild()
check(C.db == nil and not C:CanEdit() and not oldSync.active, "guild leave clears active session")
check(not UI.tab:IsShown(), "unguilded character has no custom tab")
guild = 54321
C:RefreshGuild()
check(C.db ~= oldDB and next(C.db.records) == nil, "new guild has separate saved plan")
guild = 12345
C:RefreshGuild()
check(C.db.records[107][3] == roster[3].name, "returning to guild restores validated plan")
local saved = M.Digest(C.db)
local loaded = M.Load(C.db)
check(saved == M.Digest(loaded), "saved record round trip")

-- Forever can return an empty realm and character names containing spaces.
normalizedRealm, guild = "", 67890
for _, member in ipairs(roster) do member.name = member.name:gsub("%-Realm$", "") end
roster[3].name, roster[3].classID = "Jump Scared", 4
C:RefreshGuild()
for _, member in ipairs(C.ordered) do
    check(C:Resolve(member.name) == member, "realmless roster names resolve after canonicalization")
end
check(C:Canonical("Jump Scared") == "Jump Scared", "empty realm adds no trailing separator")
check(C:Canonical("Jump Scared-") == "Jump Scared", "previous trailing separator normalizes once")
check(C:Canonical(C:Canonical("Jump Scared")) == "Jump Scared", "realmless normalization is idempotent")
normalizedRealm = nil
check(C:Canonical("Jump Scared") == "Jump Scared", "missing realm is supported too")
normalizedRealm = ""
check(C:Resolve("Jump Scared-ForeignRealm") == nil, "explicit foreign realm does not alias a local member")
cf.selectedClubId = guild
cf:Show()
UI.tab:Click()
UI.team = 4
UI:SelectGroup(1)
UI.browser.search:SetText("Jump")
check(#UI.matches == 1, "realmless spaced-name player appears in picker")
UI.browser.rows[1].plus:Click()
check(C.db.records[401] and C.db.records[401][3] == "Jump Scared" and M.Count(C.db, 4) == 1,
    "clicking realmless player changes the visible team and saved assignment")
UI:Edit(1)
UI.inspector.role.buttons[3]:Click()
check(C:RoleFor("Jump Scared") == 3, "realmless assignment role can be edited")
UI:Move(2)
check(C.db.records[401][3] == "" and C.db.records[406][3] == "Jump Scared", "realmless player moves without duplicating")
local realmlessUpdate = {C.db.clock + 1, roster[2].guid, "Sleeper", 5, 2, 1}
C.sync:Receive("ForeverTeams2", M.RecordMessage(C.guild, 407, realmlessUpdate), "GUILD", "Officer")
check(C.db.records[407] and C.db.records[407][3] == "Sleeper", "realmless officer sender passes roster authorization")
UI.invite:Click()
check(inviteCalls[#inviteCalls] == "Jump Scared", "invite adapter keeps realmless spaced names intact")
cf:Hide()

-- Bounded profile cache, including in-session eviction.
C.db.profiles = {}
for i = 1, 501 do C:StoreProfile("Name" .. i .. "-Realm", {8, 1, 4, i}) end
local count = 0
for _ in pairs(C.db.profiles) do count = count + 1 end
check(count == 500 and not C.db.profiles["Name1-Realm"], "oldest profile evicted")
for _, f in ipairs(frames) do check(not f.scripts.OnUpdate, "no frame polling") end
coreEvents.scripts.OnEvent(coreEvents, "PLAYER_LOGOUT")
check(not C.sync.active and C.heartbeat.cancelled, "logout stops all networking timers")
print(("PASS core/UI: %d checks, %d reusable UI objects"):format(checks, #frames))
