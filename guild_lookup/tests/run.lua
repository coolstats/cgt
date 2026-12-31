-- Run from workspace root with Lua 5.1. Optional first argument: native
-- CommunitiesMemberList.lua, to exercise Blizzard's actual roster renderer.
local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message or ("check " .. checks .. " failed"))
end
local frames, timers = {}, {}
local providers = setmetatable({}, {__mode = "v"})
local providerSerial = 0
local Frame = {}
Frame.__index = Frame
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetWidth(w) self.width = w end
function Frame:GetWidth() return self.width or 24 end
function Frame:GetHeight() return self.height or 460 end
function Frame:GetFrameLevel() return 1 end
function Frame:GetParent() return self.parent end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetRect() return 0, 0, self:GetWidth(), self:GetHeight() end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:SetAlpha(value) self.alpha = value end
function Frame:GetFrameStrata() return self.strata or "MEDIUM" end
function Frame:SetFrameStrata(value) self.strata = value end
function Frame:GetNumPoints() return self.point and 1 or 0 end
function Frame:GetPoint() return unpack(self.point or {}) end
function Frame:IsMouseWheelEnabled() return self.wheel or false end
function Frame:EnableMouseWheel(value) self.wheel = value end
function GetCursorPosition() return 0, 0 end
function Frame:SetPoint(...) self.point = {...} end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetText(text)
    self.text = text
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function Frame:GetText() return self.text or "" end
function Frame:SetFormattedText(format, ...) self:SetText(format:format(...)) end
function Frame:GetStringWidth() return #self:GetText() * 6 end
function Frame:SetShown(shown)
    shown = not not shown
    if self.shown ~= shown then
        self.shown = shown
        local script = self.scripts[shown and "OnShow" or "OnHide"]
        if script then script(self) end
    end
end
function Frame:Show() self:SetShown(true) end
function Frame:Hide() self:SetShown(false) end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetScript(event, callback) self.scripts[event] = callback end
function Frame:HookScript(event, callback)
    local previous = self.scripts[event]
    self.scripts[event] = function(...)
        if previous then previous(...) end
        callback(...)
    end
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:SetFocus() self.focus = true end
function Frame:ClearFocus() self.focus = false end
function Frame:ScrollToBegin() self.scroll = 0 end
function Frame:SetDataProvider(provider)
    local caller = debug.getinfo(2, "S").source
    assert(not caller:find("/ForeverRaidTeams/", 1, true), "search wrote to the native provider")
    self.provider = provider
end
function Frame:GetDataProvider() return self.provider end
function Frame:ScrollToElementDataIndex() error("search must not drive native row initialization by scrolling") end
function Frame:FindFrame() return self.nativeRow end
function Frame:CreateTexture() return CreateFrame("Texture", nil, self) end
function Frame:SetMinMaxValues(low, high) self.min, self.max = low, high end
function Frame:SetValue(value)
    self.value = value
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
end
function Frame:ForEachFrame(callback) end
function Frame:SetAttribute(key, value) self.attributes = self.attributes or {}; self.attributes[key] = value end
function Frame:GetAttribute(key) return self.attributes and self.attributes[key] end
function RegisterStateDriver(frame, state, condition) frame.driver = {state, condition} end
function issecurevariable() return true end
UIParent = setmetatable({scripts = {}, shown = true}, Frame)
for _, method in ipairs({"SetAutoFocus", "SetMaxLetters", "SetTextInsets", "SetJustifyH",
    "SetNormalFontObject", "SetHighlightFontObject", "SetFrameLevel", "SetHeight", "EnableMouse",
    "SetAllPoints", "SetColorTexture", "SetValueStep", "SetObeyStepOnDrag", "RegisterForClicks", "SetHighlightTexture",
    "SetWordWrap", "SetTexture", "SetTexCoord", "SetTextColor"}) do
    Frame[method] = function() end
end
function CreateFrame(kind, name, parent, template)
    local frame = setmetatable({kind = kind, parent = parent, template = template,
        scripts = {}, events = {}, shown = true}, Frame)
    frames[#frames + 1] = frame
    return frame
end
function Frame:CreateFontString() return CreateFrame("FontString", nil, self) end
function hooksecurefunc(object, method, callback)
    local original = object[method]
    object[method] = function(...)
        local result = original(...)
        callback(...)
        return result
    end
end
local nativeDepth = 0
function securecallfunction(fn, ...)
    nativeDepth = nativeDepth + 1
    local result = fn(...)
    nativeDepth = nativeDepth - 1
    return result
end
local function nativeOnly(fn)
    return function(...)
        for level = 2, 40 do
            local info = debug.getinfo(level, "S")
            if not info then break end
            assert(not info.source:find("/ForeverRaidTeams/", 1, true),
                "addon must not initialize native roster state, including through securecallfunction")
        end
        return fn(...)
    end
end
local secret = setmetatable({}, {__index = function() error("read secret value") end, __tostring = function() error("format secret value") end})
function issecretvalue(value) return rawequal(value, secret) end
function canaccesstable(value) return not issecretvalue(value) end
local lockdown = false
C_ChatInfo = {InChatMessagingLockdown = function() return lockdown end}
function CreateDataProvider()
    local provider = {rows = {}}
    function provider:Insert(row) self.rows[#self.rows + 1] = row end
    function provider:Enumerate() return ipairs(self.rows) end
    function provider:GetSize() return #self.rows end
    providerSerial = providerSerial + 1
    providers[providerSerial] = provider
    return provider
end
C_Timer = {NewTimer = function(delay, callback)
    local timer = {delay = delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer
    return timer
end}
local function flushTimers()
    local pending = timers
    timers = {}
    for _, timer in ipairs(pending) do
        if not timer.cancelled then timer.callback() end
    end
end
Enum = {ClubType = {Guild = 1, Character = 2, BattleNet = 3},
    ClubRoleIdentifier = {Owner = 1, Leader = 2, Moderator = 3, Member = 4}}
ScrollBoxConstants = {RetainScrollPosition = true}
C_CreatureInfo = {GetClassInfo = function(id)
    assert(not issecretvalue(id), "secret class ID passed to public class API")
    return ({[1] = {className = "Warrior"}, [8] = {className = "Mage"}})[id]
end}
local ready = true
C_Club = {AreMembersReady = function() return ready end}
local guildId = 1
C_Club.GetGuildClubId = function() return guildId end
GameTooltip = {SetOwner = function() end, AddLine = function() end,
    Show = function() end, Hide = function() end}
DEFAULT_CHAT_FRAME = {AddMessage = function() end}
function CreateFromMixins(...)
    local result = {}
    for i = 1, select("#", ...) do
        for key, value in pairs(select(i, ...)) do result[key] = value end
    end
    return result
end

local function nativeRefresh(self)
    local provider = CreateDataProvider()
    local list = self:IsDisplayingProfessions() and self.sortedProfessionList or self.sortedMemberList
    for _, member in ipairs(list or {}) do provider:Insert({memberInfo = member}) end
    if #self.invitations > 0 then
        provider:Insert({invitationHeaderCount = #self.invitations})
        for _, invitation in ipairs(self.invitations) do provider:Insert({invitationInfo = invitation}) end
    end
    self.ScrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
end
if arg[1] then
    assert(loadfile(arg[1]))()
    nativeRefresh = CommunitiesMemberListMixin.RefreshListDisplay
    print("Using Blizzard's native RefreshListDisplay: " .. arg[1])
end

local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Search.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Native.lua"))("ForeverRaidTeams", addon)
local lastActionMenu
MenuUtil = {CreateContextMenu = function(owner, generator)
    local root = {items = {}}
    function root:CreateTitle(text) self.items[#self.items + 1] = {title = text} end
    function root:CreateButton(text, callback) self.items[#self.items + 1] = {title = text, callback = callback} end
    lastActionMenu = root; generator(owner, root)
end}
local Search = addon.Search
local function matches(text, member)
    local parsed = Search.Parse(text)
    return parsed == nil or Search.Matches(member, parsed)
end
local papa = {name = "Papa Páven-Realm", classID = 8, level = 60,
    zone = "Warsong Gulch", guildRank = "Member", memberNote = "Alchemist [PvP] 100%"}
local warrior = {name = "Wiz Nogood", classID = 1, level = 42,
    zone = "The Barrens", guildRank = "Veteran", memberNote = "Tank"}
local offline = {name = "Offline Mage", classID = 8, level = 60}
check(matches("PAVEN", papa), "accent/case folding")
check(matches("páven mage 60 warsong alchemist", papa), "AND across public fields")
check(not matches("paven warrior", papa), "all terms must match")
check(matches("[PvP] 100%", papa), "punctuation is literal")
check(not matches(".*", papa), "Lua patterns must not run")
check(matches("  \t\n", {}), "whitespace is empty")
check(not matches("missing", {}), "incomplete roster data")
check(matches("officer", {memberNote = "officer"}), "public note is searchable")
check(not matches("secret", {officerNote = "secret"}), "officer notes excluded")
check(Search.Normalize("Ä Ö Ü Æ Ø ß À É Ñ") == "a o u ae o ss a e n", "Latin-1 folding")
check(matches("realm", papa), "realm suffix")
local assignedRole = 2
local function roleFor() return assignedRole end
check(Search.Matches(papa, Search.Parse("heal mage"), roleFor), "heal is a role filter combined with ordinary terms")
check(Search.Matches(papa, Search.Parse("healer"), roleFor), "healer alias matches the shared ledger")
assignedRole = 3
check(not Search.Matches({name = "Healer Name", memberNote = "healing"}, Search.Parse("heal"), roleFor),
    "healer words in names or notes cannot bypass role filtering")
check(Search.Matches(papa, Search.Parse("dps"), roleFor), "DPS alias uses the unified damage role")
assignedRole = 1
check(Search.Matches(papa, Search.Parse("tank"), roleFor) and not Search.Matches(papa, Search.Parse("healer"), roleFor), "tank and healer are exclusive ledger roles")
check(not Search.Matches(papa, Search.Parse("heal")), "missing role data is never guessed from class or notes")
check(Search.Matches(papa, Search.Parse("alchemy 300"), nil, function() return "Alchemy 300" end), "shared profession metadata is searchable")
local function assigned() return "J" end
local function absent() return "" end
local noTeam = Search.Parse("no team")
check(not Search.Matches(papa, noTeam) and not Search.Matches(papa, noTeam, nil, nil, function() return nil end),
    "missing assignment data never marks a player as unassigned")
check(not Search.Matches({name = "Available", memberNote = "no team"}, noTeam, nil, nil, assigned),
    "availability follows the roster even if a note says otherwise")
check(Search.Matches(papa, Search.Parse("mage not rostered 60"), nil, nil, absent),
    "availability phrases can appear between other filters")
check(not Search.Matches(papa, Search.Parse("mage unassigned 59"), nil, nil, absent),
    "unassigned still applies all other terms")
check(Search.Matches({name = "Teamster"}, Search.Parse("team"), nil, nil, assigned),
    "ordinary team substrings remain searchable")

-- Start before Blizzard_Communities loads, then deliver ADDON_LOADED twice.
assert(loadfile("raid_teams/ForeverRaidTeams/GuildLookup.lua"))("ForeverRaidTeams", addon)
local loader = frames[1]
check(loader.events.ADDON_LOADED and loader.events.PLAYER_LOGIN, "wait for lazy UI load")
CommunitiesFrame = CreateFrame("Frame")
COMMUNITIES_FRAME_DISPLAY_MODES = {ROSTER = {}, CHAT = {}}
CommunitiesFrame.SelectClub = nativeOnly(function(self, id) self.selectedClubId = id end)
CommunitiesFrame.SetDisplayMode = nativeOnly(function(self, mode) self.displayMode = mode end)
CommunitiesFrame.UpdateClubSelection = nativeOnly(function(self) self:SelectClub(guildId) end)
local list = CreateFrame("Frame", nil, CommunitiesFrame)
CommunitiesFrame.MemberList = list
list:SetWidth(700)
list.expandedDisplay, list.clubType, list.clubId = true, Enum.ClubType.Guild, 1
list.sortedMemberList, list.invitations = {papa, warrior}, {}
list.ShowOfflineButton = CreateFrame("CheckButton", nil, list)
list.ShowOfflineButton.Text = list:CreateFontString()
list.ShowOfflineButton.Text:SetText("Show Offline Members")
list.ScrollBox = CreateFrame("ScrollBox", nil, list)
function list.ScrollBox:ForEachFrame(callback)
    for _, data in self:GetDataProvider():Enumerate() do
        callback({memberInfo = data.memberInfo, IsShown = function() return true end, SetExpanded = function() end})
    end
end
CommunitiesFrame.GuildMemberListDropdown = CreateFrame("Dropdown", nil, CommunitiesFrame)
CommunitiesFrame.GuildMemberListDropdown:SetWidth(180)
CommunitiesFrame.GuildMemberListDropdown:Hide()
function list:GetSelectedClubInfo() return {clubId = self.clubId, clubType = self.clubType} end
function list:GetSelectedClubId() return self.clubId end
function list:IsDisplayingProfessions() return self.professions or false end
list.RefreshListDisplay = nativeOnly(nativeRefresh)
list.SetExpandedDisplay = nativeOnly(function(self, value) self.expandedDisplay = value; self:RefreshListDisplay() end)
list:RefreshListDisplay() -- Blizzard initializes its own provider before addon hooks.
loader.scripts.OnEvent(loader, "ADDON_LOADED", "Blizzard_Communities")
local frameCount = #frames
check(not loader.scripts.OnEvent and next(loader.events) == nil, "loader goes idle")
local edit
for _, frame in ipairs(frames) do if frame.kind == "EditBox" then edit = frame end end
local controls = edit.parent
local counter, emptyMessage
for _, frame in ipairs(frames) do
    if frame.parent == controls and frame.kind == "FontString" then counter = frame end
    if frame:GetText() == "No matching guild members" then emptyMessage = frame end
end
check(edit and controls:IsVisible(), "search field installed")
check(not edit.focus, "opening guild UI does not steal focus")
local function size() return addon.Results.members and #addon.Results.members or list.ScrollBox:GetDataProvider():GetSize() end
local function typeQuery(text) edit:SetText(text); flushTimers() end
check(size() == 2, "unfiltered native list")
edit:SetText("p")
edit:SetText("pa")
edit:SetText("paven")
check(size() == 2 and #timers == 3, "typing defers work")
check(timers[1].cancelled and timers[2].cancelled and timers[3].delay == 0.06, "debounce cancels older work")
flushTimers()
check(size() == 1 and counter:GetText() == "1 / 2", "filtered result count")
check(addon.Results.members[1] == papa, "result member identity preserved")
check(list.ScrollBox:GetDataProvider():GetSize() == 2, "native provider is never replaced by search")
check(#list.sortedMemberList == 2 and list.sortedMemberList[2] == warrior, "native data untouched")
check(addon.Results.offset == 0, "query resets addon result scroll")
edit:SetText("warrior")
edit:SetText("WARRIOR  ")
check(not timers[#timers].cancelled, "equivalent text keeps its pending refresh")
flushTimers()
check(size() == 1 and addon.Results.members[1] == warrior,
    "case/whitespace changes during typing still apply")
typeQuery("paven")
list.ScrollBox.scroll = 0.5
list:RefreshListDisplay()
check(size() == 1 and list.ScrollBox.scroll == 0.5, "native refresh retains query and scroll")
typeQuery("mage")
list.sortedMemberList = {papa, warrior, offline}
list:RefreshListDisplay()
check(size() == 2 and counter:GetText() == "2 / 3", "offline checkbox/live roster update")
list.sortedMemberList = {offline, warrior, papa}
list:RefreshListDisplay()
check(addon.Results.members[1] == offline, "native sort retained")
lockdown = true
for _, frame in ipairs(frames) do
    if frame.events.PLAYER_REGEN_DISABLED then frame.scripts.OnEvent(frame, "PLAYER_REGEN_DISABLED") end
end
check(not addon.Results:IsShown() and addon.Results.members == nil, "lockdown releases filtered data")
check(list.ScrollBox:GetDataProvider():GetSize() == 3, "lockdown leaves native roster available")
check(counter:GetText() == "Unavailable here", "restriction is visible without a Lua error")
local saved = {{name="Buddy", online=true}, {name="Another", online=true}, {name="Away", online=false}}
local oldAPI, oldRoster = ForeverRaidRosterAPI, addon.Roster
local decorated = 0
ForeverRaidRosterAPI = {
    Role = function(name) return name == "Buddy" and 2 or 1 end,
    DecorateResult = function(_, _, locked) assert(locked); decorated = decorated + 1 end,
    ClearResult = function() end,
}
addon.Roster = {LocalDirectory = function() return saved, true end}
typeQuery("")
check(addon.Results.localView and size() == 2 and decorated >= 2, "read-only directory shows online members when native rows are hidden")
local switch
for _, f in ipairs(frames) do if f.parent == controls and f:GetText() == "Live roster" then switch = f end end
check(switch and switch:IsVisible(), "native roster remains reachable")
typeQuery("healer")
check(size() == 1 and addon.Results.members[1].name == "Buddy" and not addon.Native.owner, "local role lookup never binds a protected native click")
addon.Results.rows[1].scripts.OnClick(nil,"RightButton")
check(size() == 2 and edit:GetText() == "", "right click clears the saved search")
switch.scripts.OnClick()
check(not addon.Results:IsShown() and switch:GetText() == "Saved roster", "live switch removes the overlay")
switch.scripts.OnClick()
check(addon.Results.localView and size() == 2, "saved roster can be reopened")
ForeverRaidRosterAPI, addon.Roster = oldAPI, oldRoster
typeQuery("mage")
lockdown = false
list:RefreshListDisplay()
check(size() == 2 and addon.Results:IsShown(), "search resumes after restrictions lift")
local originalClass = papa.classID
papa.classID = secret
list:RefreshListDisplay()
check(not addon.Results:IsShown() and addon.Results.members == nil, "stale secret field is rejected without arithmetic or API calls")
check(not Search.Matches({name = secret}, Search.Parse("mage")), "secret name is never formatted")
check(not Search.Matches(secret, Search.Parse("mage")), "whole secret member is never indexed")
papa.classID = originalClass
list:RefreshListDisplay()
check(size() == 2 and addon.Results:IsShown(), "ordinary data recovers after a secret snapshot")
papa.memberNote = "Fresh note"
typeQuery("fresh")
check(size() == 1, "in-place note edits never use stale cache")
typeQuery("unfindable")
check(size() == 0 and emptyMessage:IsVisible(), "zero results message")
ready = false
list:RefreshListDisplay()
check(not emptyMessage:IsShown(), "loading roster is not an empty result")
ready = true
edit.Clear.scripts.OnClick()
check(size() == 3 and edit:GetText() == "" and edit.focus, "clear is immediate")
typeQuery("mage")
edit.scripts.OnEscapePressed()
check(size() == 3 and not edit.focus and not emptyMessage:IsShown(), "Escape resets")
local originalRoster = list.sortedMemberList
local largeRoster = {}
for i = 1, 50 do largeRoster[i] = {name = "Mage " .. i, classID = 8, level = 60} end
list.sortedMemberList = largeRoster
list:RefreshListDisplay()
local preservedProvider = list.ScrollBox:GetDataProvider()
typeQuery("mage")
check(size() == 50 and addon.Results.rows[1].cells[3]:GetText() == "Mage 1", "addon view renders filtered roster")
addon.Results.scripts.OnMouseWheel(addon.Results, -2)
check(addon.Results.rows[1].cells[3]:GetText() == "Mage 7", "mouse wheel renders the next matching players")
CommunitiesFrame.OpenGuildMemberDetailFrame = function() error("addon must not initialize the protected member-details panel") end
UnitPopup_OpenMenu = function() error("addon must not inject a native player-menu context") end
addon.Results.rows[1].scripts.OnClick(addon.Results.rows[1], "LeftButton")
check(list.ScrollBox.locatedIndex == nil and edit:GetText() == "mage" and addon.Results:IsShown()
    and addon.Results.offset == 6 and not lastActionMenu,
    "an addon-origin click cannot initialize native UI and retains the filtered view and scroll")
check(addon.Native.target and addon.Native.identity == "Mage 7", "secure button targets the original member row")
check(addon.Native.pick:GetParent() == UIParent and addon.Native.pick:GetPoint(1) == "BOTTOMLEFT",
    "secure pick is independent of the addon view")
check(addon.Native.pick:GetAttribute("clickbutton1") == addon.Native.target
    and addon.Native.pick:GetAttribute("clickbutton2") == addon.Native.target,
    "both physical mouse buttons delegate to Blizzard's original row")
check(list.ScrollBox:GetDataProvider() == preservedProvider, "secure preparation leaves the original native provider intact")
list:RefreshListDisplay()
preservedProvider = list.ScrollBox:GetDataProvider() -- Blizzard alone created this refreshed provider.
check(addon.Results:IsShown() and edit:GetText() == "mage" and addon.Results.offset == 6,
    "native refresh keeps the query and filtered scroll")
addon.Results.rows[1].scripts.OnClick(addon.Results.rows[1], "RightButton")
check(addon.Results:IsShown() and edit:GetText() == "mage", "right-click fallback never clears or hides the query")
typeQuery("mage 8")
check(addon.Results:IsShown() and addon.Native.identity == "Mage 8", "editing the query changes the secure selection target")
typeQuery("mage")
addon.Results.rows[1].scripts.OnClick(addon.Results.rows[1], "LeftButton")
list:Hide()
check(addon.Native.target == nil and addon.Native.owner == nil and addon.Results.members == nil
    and not addon.Native.pick:IsShown() and edit:GetText() == "", "close drops all pick and search references")
list:Show()
list:RefreshListDisplay()
preservedProvider = list.ScrollBox:GetDataProvider()
typeQuery("mage")
check(list.ScrollBox:GetDataProvider() == preservedProvider, "typing and scrolling never replace native data")
if arg[2] then
    assert(loadfile("guild_lookup/tests/rank.lua"))({nativePath = arg[2], list = list, addon = addon,
        check = check, query = typeQuery, edit = edit, frames = frames, Frame = Frame,
        removalXML = arg[3], dialogDefinitions = arg[4]})
    frameCount = #frames -- Include the fixed stock details-panel test fixture.
end
assert(loadfile("guild_lookup/tests/native.lua"))({list = list, addon = addon, check = check,
    query = typeQuery, edit = edit, frames = frames, Frame = Frame, flush = flushTimers, secret = secret})
frameCount = #frames
edit:SetText("")
check(not addon.Results:IsShown() and addon.Results.rows[1].member == nil
    and addon.Results.rows[1].cells[3]:GetText() == "", "clear releases visible result data and text")
list.sortedMemberList = originalRoster
list:RefreshListDisplay()
originalRoster, largeRoster, preservedProvider = nil, nil, nil
edit:SetText("warrior")
edit.scripts.OnEnterPressed()
check(size() == 1 and not edit.focus, "Enter applies immediately")
flushTimers()
check(size() == 1, "cancelled Enter timer stays cancelled")
typeQuery("mage")
list.clubId = 2
list:RefreshListDisplay()
check(edit:GetText() == "" and size() == 3, "switching guild resets")
typeQuery("mage")
list.clubType = Enum.ClubType.Character
list:RefreshListDisplay()
check(not controls:IsShown() and edit:GetText() == "" and size() == 3, "other communities untouched")
list.clubType = Enum.ClubType.Guild
list:RefreshListDisplay()
typeQuery("mage")
list.expandedDisplay = false
list:RefreshListDisplay()
check(not controls:IsShown() and edit:GetText() == "", "chat sidebar is not filtered")
list.expandedDisplay = true
list:RefreshListDisplay()
list.professions = true
list.sortedProfessionList = {{professionHeaderId = 171}, papa}
list:RefreshListDisplay()
check(not controls:IsShown() and size() == 2, "profession grouping preserved")
list.professions = false
list:RefreshListDisplay()
CommunitiesFrame.GuildMemberListDropdown:Show()
check(controls.point[4] == -192, "dropdown reserves space")
check(edit:GetWidth() < 240, "field adapts to narrow layout")
CommunitiesFrame.GuildMemberListDropdown:Hide()
check(controls.point[4] == 0, "hidden dropdown frees space")

-- Capture temporary objects weakly and verify they become collectible on close.
typeQuery("mage")
local weak = setmetatable({addon.Results.members}, {__mode = "v"})
edit:SetText("pending")
for i = 1, 30 do
    local name, value = debug.getupvalue(edit.scripts.OnTextChanged, i)
    if name == "terms" then weak[2] = value end
    if not name then break end
end
check(weak[2] ~= nil, "capture active query table")
list:Hide()
check(edit:GetText() == "" and not controls:IsShown() and size() == 3, "close clears and restores provider")
check(addon.Native.target == nil and not addon.Native.pick:IsShown(), "close releases secure click target")
check(timers[#timers].cancelled, "close cancels pending timer")
flushTimers()
collectgarbage("collect")
check(weak[1] == nil and weak[2] == nil, "temporary results and query table released")
for i = 1, 100 do
    list:Show()
    list:RefreshListDisplay()
    typeQuery("mage")
    list:Hide()
end
collectgarbage("collect")
check(#frames == frameCount, "100 reopen cycles reuse all frames")
local liveProviders = 0
for _ in pairs(providers) do liveProviders = liveProviders + 1 end
check(liveProviders == 1, "only the native provider remains after close")
list:Show()
list:RefreshListDisplay()
check(size() == 3 and edit:GetText() == "", "reopening starts fresh")
CommunitiesFrame.selectedClubId = 99
CommunitiesFrame:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT)
CommunitiesFrame:Hide()
CommunitiesFrame:Show()
flushTimers()
check(CommunitiesFrame.selectedClubId == 99, "opening preserves Blizzard's club selection")
check(CommunitiesFrame.displayMode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT,
    "opening preserves Blizzard's display mode")
CommunitiesFrame:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT)
check(CommunitiesFrame.displayMode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT,
    "tabs can still be changed while open")
CommunitiesFrame:Hide()
CommunitiesFrame:Show()
flushTimers()
check(CommunitiesFrame.displayMode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT,
    "reopening never forces a native view rebuild")
guildId = nil
CommunitiesFrame.selectedClubId = 99
CommunitiesFrame:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT)
CommunitiesFrame:Hide()
CommunitiesFrame:Show()
flushTimers()
check(CommunitiesFrame.selectedClubId == 99
    and CommunitiesFrame.displayMode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT,
    "unguilded characters retain native behavior")
for _, frame in ipairs(frames) do
    check(not frame.scripts.OnUpdate or frame == addon.Native.pick, "only the visible secure pick validates its hover target")
end

-- Informational throughput only; no machine-dependent performance assertion.
local parsed = Search.Parse("paven mage")
local start = os.clock()
for i = 1, 10000 do Search.Matches(papa, parsed) end
print(("PASS: %d checks; 10,000 member matches in %.1f ms; Lua %s")
    :format(checks, (os.clock() - start) * 1000, _VERSION))
