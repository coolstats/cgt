-- Run through: lua5.1 raid_teams/tests/ui.lua .reference window
-- Uses native display-mode, tab updater, member-list lifecycle and renderer.
local ctx = ...
local cf, C, UI, F = ctx.cf, ctx.C, ctx.UI, ctx.F
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
function F:SetAttribute(key, value) self.attributes = self.attributes or {}; self.attributes[key] = value end
function F:GetAttribute(key) return self.attributes and self.attributes[key] end
function F:GetNumPoints()
    local count = 0; for _ in pairs(self.points or {}) do count = count + 1 end; return count
end
function RegisterStateDriver(frame, state, condition) frame.driver = {state, condition} end
function issecurevariable() return true end
local lookupMessage
DEFAULT_CHAT_FRAME = {AddMessage = function(_, message) lookupMessage = message end}
local function read(path)
    local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text
end
local native = read(ctx.nativeDirectory .. "/CommunitiesFrame.lua")
local members = read(ctx.nativeDirectory .. "/CommunitiesMemberList.lua")
local frameXML = read(ctx.nativeDirectory .. "/CommunitiesFrame.xml")
local function method(text, namespace, name)
    local source = assert(text:match("function " .. namespace .. ":" .. name .. "%b().-\nend"), name)
    assert(loadstring(source))()
    return _G[namespace][name]
end
local first = assert(native:find("COMMUNITIES_FRAME_DISPLAY_MODES%s*=%s*{"))
local modes = assert(native:match("%b{}", first))
assert(loadstring("COMMUNITIES_FRAME_DISPLAY_MODES = " .. modes))()
Enum.ClubType = {Guild = 1, Character = 2, BattleNet = 3}
ScrollBoxConstants = {RetainScrollPosition = true}
CommunitiesFrameMixin = {Event = {StreamSelected = "stream", ClubSelected = "club",
    DisplayModeChanged = "display", SelectedClubInfoUpdated = "info"}}
CommunitiesMemberListMixin = {}
FrameUtil = {RegisterFrameForEvents = function() end, UnregisterFrameForEvents = function() end}
C_ClubFinder = {IsEnabled = function() return false end}
C_SocialRestrictions = {IsChatDisabled = function() return false end}
C_Club.IsAccountMuted = function() return false end
function QueryGuildRecipes() end
function GetNumGuildPerks() return 0 end
local noop = function() end
for _, key in ipairs({"CloseActiveDialogs", "UpdateSeenApplicants", "UpdateMaximizeMinimizeButton",
    "DisplayReportedAlerts", "UpdateCommunitiesButtons", "CheckForTutorials", "HideOrShowNotificationOverlay"}) do cf[key] = noop end
function cf:IsShowingApplicantList() return false end
function cf:HasCommunityFinderPermissions() return false end
function cf:IsChatAccessible() return true end
function cf:GetDisplayMode() return self.displayMode end
function cf:GetSelectedClubInfo() return self.selectedClubInfo end
cf.callbacks = {}
function cf:RegisterCallback(event, fn, owner)
    self.callbacks[event] = self.callbacks[event] or {}
    self.callbacks[event][owner] = fn
end
function cf:UnregisterCallback(event, owner) if self.callbacks[event] then self.callbacks[event][owner] = nil end end
function cf:TriggerEvent(event, ...)
    local pending = {}
    for owner, fn in pairs(self.callbacks[event] or {}) do pending[#pending + 1] = {owner, fn} end
    for _, entry in ipairs(pending) do entry[2](entry[1], ...) end
end
for _, fields in pairs(COMMUNITIES_FRAME_DISPLAY_MODES) do
    for _, key in ipairs(fields) do if not cf[key] then cf[key] = CreateFrame("Frame", nil, cf) end end
end
-- Model the content that previously leaked through only on a cold Chat open.
cf.ChatEditBox:SetFrameLevel(assert(tonumber(frameXML:match('parentKey="ChatEditBox" frameLevel="(%d+)"'))))
cf.Chat.ScrollBar = CreateFrame("Frame", nil, cf.Chat)
cf.Chat.ScrollBar:SetFrameStrata("HIGH") -- CommunitiesChatFrame.xml explicitly raises this scrollbar.
cf.CommunitiesList:SetSize(171, cf:GetHeight() - 52)
cf.CommunitiesList:SetPoint("TOPLEFT", cf, "TOPLEFT", -1, -23)
cf.ChatEditBox:SetSize(500, 32)
cf.ChatEditBox:SetPoint("BOTTOMLEFT", cf.CommunitiesList, "BOTTOMRIGHT", 24, 0)
cf.InviteButton:SetSize(130, 20)
cf.InviteButton:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -5, 5)
cf.CommunitiesControlFrame:SetSize(500, 20)
cf.CommunitiesControlFrame:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -5, 5)
cf.PostingExpirationText = CreateFrame("Frame", nil, cf)
CommunitiesFrameInset = CreateFrame("Frame", nil, cf)
cf.Inset = CommunitiesFrameInset
cf.Inset:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -6, 26) -- ButtonFrameTemplate's actual content divider.
local ready = false
local guildId = C_Club.GetGuildClubId()
C_Club.GetClubInfo = function(id) return ready and id == guildId and {clubId = id, clubType = Enum.ClubType.Guild} or nil end
C_Club.AreMembersReady = function() return ready end
local promotions, actionMenu = {}, nil
local function clubMember(id)
    local member = C.ordered[id]
    if member then return {memberId = id, guid = member.guid, name = member.name, classID = member.classID,
        guildRankOrder = member.rank + 1, guildRank = member.rankName, isSelf = member.guid == C.me.guid} end
end
C_Club.GetClubMembers = function()
    local ids = {}; for id = 1, #C.ordered do ids[id] = id end; return ids
end
C_Club.GetMemberInfo = function(_, id) return clubMember(id) end
C_Club.GetMemberInfoForSelf = function()
    for id, member in ipairs(C.ordered) do if member.guid == C.me.guid then return clubMember(id) end end
end
function CanGuildPromote() return true end
function CanGuildDemote() return true end
C_GuildInfo = C_GuildInfo or {}
C_GuildInfo.Promote = function(name) promotions[#promotions + 1] = name end
C_GuildInfo.Demote = function() error("unexpected demotion") end
C_GuildInfo.SetGuildRankOrder = function() error("addon must not call the protected native rank setter") end
local function description()
    local root = {items = {}}
    function root:CreateTitle(text) self.items[#self.items + 1] = {title = text} end
    function root:CreateButton(text, callback)
        local child = description(); child.title, child.callback = text, callback
        self.items[#self.items + 1] = child
        return child
    end
    function root:CreateRadio(text, selected, callback)
        self.items[#self.items + 1] = {title = text, selected = selected, callback = callback}
    end
    return root
end
MenuUtil = {CreateContextMenu = function(owner, generator)
    actionMenu = description(); generator(owner, actionMenu)
end}
cf.SetDisplayMode = method(native, "CommunitiesFrameMixin", "SetDisplayMode")
cf.UpdateCommunitiesTabs = method(native, "CommunitiesFrameMixin", "UpdateCommunitiesTabs")
cf.SelectClub = method(native, "CommunitiesFrameMixin", "SelectClub")
cf.UpdateSelectedClubInfo = method(native, "CommunitiesFrameMixin", "UpdateSelectedClubInfo")
function cf:UpdateClubSelection() self:SelectClub(guildId) end
cf:RegisterEvent("CLUB_UPDATED")
cf:SetScript("OnEvent", function(self, event, id)
    if event == "CLUB_UPDATED" and id == self:GetSelectedClubId() then self:UpdateSelectedClubInfo(id) end
end)
cf.ValidateDisplayMode = method(native, "CommunitiesFrameMixin", "ValidateDisplayMode")
for _, key in ipairs({"SetDisplayMode", "UpdateCommunitiesTabs", "SelectClub", "UpdateSelectedClubInfo", "ValidateDisplayMode"}) do
    cf[key] = ctx.nativeGuard(cf[key])
end
cf.ChatTab.IconOverlay = CreateFrame("Texture", nil, cf.ChatTab)
function cf:OnClubSelected(id)
    if not self:GetDisplayMode() then self:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT) end
    self:TriggerEvent(CommunitiesFrameMixin.Event.ClubSelected, id)
    self:UpdateCommunitiesTabs()
end
function cf.GuildMemberListDropdown:SetupMenu() self:Hide() end -- Forever has no extra guild columns here.
cf.GuildMemberListDropdown:SetScript("OnShow", function(self) self:SetupMenu() end)
cf.CommunityMemberListDropdown:Hide()
function F:SetFormattedText(format, ...) self:SetText(format:format(...)) end
function F:GetStringWidth() return #self:GetText() * 6 end
F.SetNormalFontObject, F.SetHighlightFontObject = noop, noop
function F:ScrollToBegin() end
function CreateDataProvider()
    local p = {rows = {}}
    function p:Insert(row) self.rows[#self.rows + 1] = row end
    function p:Enumerate() return ipairs(self.rows) end
    function p:GetSize() return #self.rows end
    return p
end
function F:SetDataProvider(provider)
    self.provider, self.entries = provider, {}
    for _, row in ipairs(provider.rows) do
        local b = {member = row.memberInfo, memberInfo = row.memberInfo, IsShown = function() return true end,
            SetExpanded = function(self, expanded) self.classVisible = expanded end}
        self.entries[#self.entries + 1] = b
    end
end
function F:GetDataProvider() return self.provider end
function F:ForEachFrame(callback) for _, row in ipairs(self.entries or {}) do callback(row) end end
local list = cf.MemberList
for _, key in ipairs({"MemberCount", "WatermarkFrame", "ColumnDisplay", "ScrollBox"}) do list[key] = CreateFrame("Frame", nil, list) end
list.ShowOfflineButton = CreateFrame("CheckButton", nil, list, "UICheckButtonTemplate")
list.ShowOfflineButton.Text:SetText("Show Offline Members")
list.invitations, list.expandedDisplay = {}, false
local headers = {}
for i = 1, 2 do
    headers[i] = CreateFrame("Button", nil, list.ColumnDisplay)
    headers[i]:SetID(i)
end
list.ColumnDisplay.columnHeaders = {}
function list.ColumnDisplay.columnHeaders:EnumerateActive()
    local i = 0
    return function() i = i + 1; return headers[i] end
end
function list:SortByColumnIndex(index, keepDirection) self.activeColumnSortIndex = index end
assert(loadstring(members:match("function CommunitiesMemberListColumnDisplay_OnClick%b().-\nend")))()
function list:GetCommunitiesFrame() return cf end
function list:GetSelectedClubId() return cf:GetSelectedClubId() end
function list:GetSelectedClubInfo() return cf:GetSelectedClubInfo() end
function list:IsDisplayingProfessions() return false end
function list:RefreshLayout() self.ColumnDisplay:SetShown(self.expandedDisplay and self:GetSelectedClubInfo() ~= nil) end
list.RefreshListDisplay = method(members, "CommunitiesMemberListMixin", "RefreshListDisplay")
function list:UpdateMemberList() self.sortedMemberList = C.ordered; self:RefreshListDisplay() end
list.UpdateInvitations, list.ResetColumnSort = noop, noop
list.OnStreamSelected, list.OnClubSelected, list.OnSelectedClubInfoChanged = noop, noop, noop
local expandedCalls = 0
local nativeExpand = method(members, "CommunitiesMemberListMixin", "SetExpandedDisplay")
list.SetExpandedDisplay = function(self, expanded) expandedCalls = expandedCalls + 1; return nativeExpand(self, expanded) end
list.OnCommunitiesDisplayModeChanged = method(members, "CommunitiesMemberListMixin", "OnCommunitiesDisplayModeChanged")
local showList = method(members, "CommunitiesMemberListMixin", "OnShow")
local hideList = method(members, "CommunitiesMemberListMixin", "OnHide")
list:SetScript("OnShow", showList); list:SetScript("OnHide", hideList)
list:Hide()
cf:SetScript("OnShow", function(self)
    self:SelectClub(guildId, true)
    if not self:GetDisplayMode() then self:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.CHAT) end
    self:UpdateCommunitiesTabs()
end)
for key, mode in pairs({ChatTab = "CHAT", RosterTab = "ROSTER", GuildInfoTab = "GUILD_INFO",
    GuildBenefitsTab = "GUILD_BENEFITS", GuildPreferredPlaySettingsTab = "GUILD_PREFERRED_PLAY_SETTINGS"}) do
    cf[key].displayMode = COMMUNITIES_FRAME_DISPLAY_MODES[mode]
    cf[key]:SetScript("OnClick", function(self) CommunitiesFrameTabMixin.OnClick(self) end)
end
local lookup = ctx.addon -- The merged manifest shares one private addon namespace.
local function loadLookup()
    assert(loadfile("raid_teams/ForeverRaidTeams/Search.lua"))("ForeverRaidTeams", lookup)
    assert(loadfile("raid_teams/ForeverRaidTeams/Native.lua"))("ForeverRaidTeams", lookup)
    assert(loadfile("raid_teams/ForeverRaidTeams/GuildLookup.lua"))("ForeverRaidTeams", lookup)
end
local function loadRosters()
    ctx.install()
    assert(loadfile("raid_teams/ForeverRaidTeams/Roster.lua"))("ForeverRaidTeams", ctx.addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Professions.lua"))("ForeverRaidTeams", ctx.addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Statistics.lua"))("ForeverRaidTeams", ctx.addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Armory.lua"))("ForeverRaidTeams", ctx.addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/ArmoryView.lua"))("ForeverRaidTeams", ctx.addon)
    assert(loadfile("raid_teams/ForeverRaidTeams/Onboarding.lua"))("ForeverRaidTeams", ctx.addon)
end
local manifestFile = assert(io.open("raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc", "rb"))
local manifest = manifestFile:read("*a"); manifestFile:close()
local modules, seen = {}, {}
for path in manifest:gmatch("([^\r\n]+)") do
    if path:match("^[%w_]+%.lua$") then
        check(not seen[path], "combined manifest loads every module once")
        seen[path] = true; modules[#modules + 1] = path
    end
end
check(manifest:find("Recipes.lua", 1, true) < manifest:find("Professions.lua", 1, true), "recipe directory loads before professions")
check(#modules == 31 and seen["Armory.lua"] and seen["ArmoryView.lua"]
    and seen["Commands.lua"] and seen["RaidCooldownBar.lua"] and seen["ReadyCheck.lua"] and seen["RaidCooldowns.lua"] and seen["Recipes.lua"] and seen["RaidUsage.lua"] and seen["Attendance.lua"] and seen["Onboarding.lua"] and seen["Statistics.lua"] and seen["Assistants.lua"] and seen["Groups.lua"] and seen["Search.lua"] and seen["Native.lua"] and seen["GuildLookup.lua"]
    and seen["Professions.lua"] and seen["AutoProfessions.lua"] and seen["AutoRecipes.lua"] and seen["Cooldowns.lua"]
    and seen["Schedule.lua"] and seen["Consumables.lua"] and seen["RaidLeader.lua"] and seen["RaidLoot.lua"] and seen["RaidLeaderView.lua"], "one manifest contains every guild feature")
check(manifest:find("Consumables.lua", 1, true) < manifest:find("RaidLeader.lua", 1, true), "consumable rules load before raid tools")
check(manifest:find("RaidLeader.lua", 1, true) < manifest:find("RaidCooldowns.lua", 1, true)
    and manifest:find("RaidCooldowns.lua", 1, true) < manifest:find("RaidLeaderView.lua", 1, true),
    "cooldown tracker loads between raid transport and UI")
check(manifest:find("## SavedVariables: ForeverRaidTeamsDB", 1, true), "combined addon retains the existing saved database")
check(manifest:find("## SavedVariablesPerCharacter: CoolGuildToolsCharacterDB", 1, true), "onboarding preferences and completion are stored per character")
if ctx.reverse then loadLookup(); loadRosters() else loadRosters(); loadLookup() end
local function emit(event)
    local frames = {}
    for _, f in ipairs(ctx.frames) do frames[#frames + 1] = f end
    for _, f in ipairs(frames) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, guildId) end end
end
local function assertRoster(why)
    check(cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER, why .. ": native roster mode")
    check(list:IsVisible() and list.expandedDisplay and list.ColumnDisplay:IsShown() and list.ShowOfflineButton:IsShown(), why .. ": expanded native controls")
    for _, row in ipairs(list.ScrollBox.entries) do check(row.classVisible, why .. ": full member row") end
    check(cf.ChatTab:IsShown() and cf.RosterTab:IsShown() and cf.GuildInfoTab:IsShown(), why .. ": native side tabs")
    check(UI.tab:IsVisible() and UI.tab.Icon:GetTexture(), why .. ": custom tab visible")
    check(not cf.GuildMemberListDropdown:IsShown(), why .. ": no blank extra-column dropdown")
end
emit("ADDON_LOADED")
cf:Show(); ctx.advance(0)
check(not ready and cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT, "cold cache waits for guild metadata")
ready = true; emit("CLUB_UPDATED"); ctx.advance(0)
check(cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT, "readiness never causes addon-driven view initialization")
-- No visit to the native Roster tab before the first custom-panel open.
local function anchorPosition(point)
    local relative, anchor, dx, dy = point[2], point[3], point[4] or 0, point[5] or 0
    local left, bottom, width, height = relative:GetRect()
    return left + (anchor:find("RIGHT") and width or 0) + dx,
        bottom + (anchor:find("TOP") and height or 0) + dy
end
local left, top = anchorPosition(UI.panel.points.TOPLEFT)
local right, bottom = anchorPosition(UI.panel.points.BOTTOMRIGHT)
local _, insetBottom = cf.Inset:GetRect()
check(bottom == insetBottom, "panel meets the actual native inset with no exposed strip above the bottom bar")
-- Resolve the stretched panel size as the engine would, before its first Show.
UI.panel:SetSize(right - left, top - bottom)
local firstProvider = list.ScrollBox:GetDataProvider()
UI.tab:Click()
check(UI.active and UI.panel:IsShown() and cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT,
    "first Raid Rosters open works directly over native Chat")
check(UI.panel:GetFrameLevel() > cf.ChatEditBox:GetFrameLevel(), "cold chat input is below the entire addon subtree")
check(UI.browser:GetFrameLevel() > cf.ChatEditBox:GetFrameLevel(), "first-open child controls inherit the correct layer")
check(UI.panel:GetFrameStrata() == cf.Chat.ScrollBar:GetFrameStrata()
    and UI.browser:GetFrameStrata() == "HIGH" and UI.panel:GetFrameLevel() > cf.Chat.ScrollBar:GetFrameLevel(),
    "the native HIGH-strata chat scrollbar cannot paint through first-open addon content")
for _, key in ipairs({"ChatEditBox"}) do
    local x, y, width, height = cf[key]:GetRect()
    check(x >= left and y >= bottom and x + width <= right and y + height <= top,
        "panel completely covers native content: " .. key)
end
for _, key in ipairs({"InviteButton", "CommunitiesControlFrame"}) do
    local _, y, _, height = cf[key]:GetRect()
    check(y + height <= bottom and cf[key]:IsShown(), "normal bottom-bar controls remain visible below the panel: " .. key)
end
check(UI.panel.scripts.OnMouseWheel ~= nil, "blank panel space consumes scrolling instead of the roster underneath")
check(list.ScrollBox:GetDataProvider() == firstProvider and cf.ChatEditBox:IsShown(),
    "covering first-open native content never rebuilds or hides it")
UI.browser.search:SetText("Raider")
local candidate = UI.browser.rows[1]
local candidateName = candidate.member.name
local oldSlot = C.db.records[101]
candidate.scripts.OnClick(candidate, "RightButton")
local hasRole, hasWhisper = false, false
if actionMenu then
    for _, item in ipairs(actionMenu.items) do
        hasRole = hasRole or item.title == "Raid role"
        hasWhisper = hasWhisper or item.title == "Whisper"
    end
end
check(hasRole and hasWhisper and UI.browser.search:GetText() == "Raider"
    and C.db.records[101] == oldSlot, "right-clicking a raid query opens player actions and retains search")
for _, item in ipairs(actionMenu.items) do
    check(not item.title:find("Promote", 1, true) and not item.title:find("Demote", 1, true),
        "shared-role menu never substitutes guild rank actions")
end
check(#promotions == 0, "addon player click never calls the protected name-based promotion API")
candidate:Click()
check(C.db.records[101][3] == candidateName and UI.browser.search:GetText() == "Raider",
    "clicking the queried name assigns the player without clearing the filter")
-- Native layer adjustments and parent resizing must not require tab cycling.
UI.browser.search.scripts.OnMouseDown()
cf.ChatEditBox:SetFrameLevel(1800); UI:RefreshTabs()
check(UI.panel:GetFrameLevel() > 1800, "native layer changes are handled while the panel is open")
UI.panel:SetSize(700, 420); UI:Refresh()
local expectedRows = math.min(12, math.max(1, math.floor((420 - 108 - 116) / 30)))
local visibleRows = 0
for _, row in ipairs(UI.browser.rows) do if row:IsShown() then visibleRows = visibleRows + 1 end end
check(visibleRows == math.min(#UI.matches, expectedRows), "resizing lays out the browser before filling visible results")
UI.panel:SetSize(right - left, top - bottom)
cf.RosterTab:Click() -- A real native tab click selects and builds the stock roster.
assertRoster("first open after asynchronous metadata")
check(COMMUNITIES_FRAME_DISPLAY_MODES.FOREVER_RAID_TEAMS == nil, "addon adds no unsupported native display mode")
local nativeProvider = list.ScrollBox:GetDataProvider()
local nativeMembers, nativeClub = list.sortedMemberList, cf.selectedClubInfo
UI.tab:Click()
check(UI.active and UI.panel:IsShown() and list:IsShown(), "Raid Teams covers the untouched native roster")
check(list.ScrollBox:GetDataProvider() == nativeProvider and list.sortedMemberList == nativeMembers
    and cf.selectedClubInfo == nativeClub, "opening Raid Rosters preserves native provider, member records and selected club")
check(cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER, "custom panel keeps native roster state")
cf:ValidateDisplayMode()
check(UI.active and UI.panel:IsShown() and list:IsShown()
    and not cf.GuildMemberListDropdown:IsShown(), "native validation preserves custom overlay")
cf.RosterTab:Click(); assertRoster("native roster tab restores overlay")
check(cf.RosterTab:GetChecked(), "clicking the same native tab restores its visual check without rebuilding it")
UI.tab:Click(); cf.ChatTab:Click()
check(not UI.panel:IsShown() and not UI.active and not list.expandedDisplay, "native chat uses compact rows intentionally")
nativeProvider = list.ScrollBox:GetDataProvider()
UI.tab:Click()
check(UI.active and cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT
    and list.ScrollBox:GetDataProvider() == nativeProvider,
    "Raid Rosters opens over chat without switching, initializing or replacing the native roster")
cf.RosterTab:Click(); assertRoster("chat back to roster")
UI.tab:Click(); cf:Hide(); cf:Show()
assertRoster("first reopen after closing custom panel")
check(not UI.panel:IsShown() and not UI.active, "custom overlay is reset on window close")
local beforeStable = expandedCalls
cf:Hide(); cf:Show()
assertRoster("same-stack first paint before advancing timers")
check(expandedCalls == beforeStable + 1, "stable reopen builds the native list once without an addon-forced second expansion")
cf:Hide(); ready = false; cf:Show(); ctx.advance(0); cf:Hide()
ready = true; emit("CLUB_UPDATED"); ctx.advance(0)
check(not cf:IsShown(), "late data after close cannot reopen the window")
cf:Show(); cf.GuildInfoTab:Click(); ctx.advance(0)
check(cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.GUILD_INFO, "explicit native tab cancels pending default")
cf:Hide(); cf:Show()
-- Reproduce the reported stale combination from a late initialization pass.
list:SetExpandedDisplay(false); list.ColumnDisplay:Show()
check(not list.expandedDisplay, "addon never repairs native row state by calling initializers")
cf.ChatTab:Click(); cf.RosterTab:Click()
assertRoster("native tab click controls row expansion")
local search
for _, f in ipairs(ctx.frames) do if f.kind == "EditBox" and f.Hint then search = f end end
check(search and search.parent:IsVisible(), "search field visible on first stable roster")
search:SetText("Raider"); ctx.advance(0.06)
check(lookup.Results:IsShown() and #lookup.Results.members == 1, "search works after native mode transitions")
check(list.ScrollBox:GetDataProvider():GetSize() == #C.ordered, "search leaves the native data provider intact")
local result = lookup.Results.rows[1]
local raider = C:Resolve("Raider")
check(C:SetRole(raider.name, 2), "shared role can be saved while guild search is active")
local decoration = ctx.addon.Roster.widgets[result]
check(decoration.icon.atlas == "roleicon-tiny-healer", "shared role change refreshes active Guild Lookup results")
search:SetText("heal"); ctx.advance(0.06)
check(#lookup.Results.members == 1 and lookup.Results.members[1].name == raider.name,
    "combined guild lookup filters heal by the shared role ledger")
C:SetRole(raider.name, 3)
check(#lookup.Results.members == 0, "changing a role immediately removes a nonmatching search result")
C:SetRole(raider.name, 2)
check(#lookup.Results.members == 1, "role changes immediately restore newly matching results")
check(C:SetProfessions(171, 300, 182, 250, 0, 0, 0), "own profession profile can be saved while lookup is active")
search:SetText("alchemy 300"); ctx.advance(0.06)
check(#lookup.Results.members == 1 and lookup.Results.members[1].name == C.me.name,
    "guild lookup searches shared profession names and skills")
local profWidget = ctx.addon.Roster.widgets[lookup.Results.rows[1]]
check(profWidget.prof.icons[1]:GetTexture() == ctx.M.professionByID[171].icon
    and profWidget.prof.icons[2]:GetTexture() == ctx.M.professionByID[182].icon,
    "combined filtered results show both shared primary-profession icons")
check(lookup.Results.rows[1].cells[3].point[2] == 227 and lookup.Results.rows[1].icon.point[2] == 190
    and lookup.Native.inset == 224, "search text, class icon and secure click area follow all added columns")
for _, query in ipairs({"available", "Unassigned", " no   TEAM ", "unrostered", "teamless", "not assigned", "not rostered", "no raid team"}) do
    search:SetText(query); ctx.advance(0.06)
    check(#lookup.Results.members == #C.ordered - 1, query .. " finds every unassigned member")
    for _, match in ipairs(lookup.Results.members) do
        check(match.name ~= raider.name, query .. " excludes the assigned raider")
    end
end
search:SetText("no team alchemy 300"); ctx.advance(0.06)
check(#lookup.Results.members == 1 and lookup.Results.members[1].name == C.me.name, "combine a profession with availability")
assert(C:RemoveSlot(1, 1))
search:SetText("healer no team"); ctx.advance(0.06)
check(#lookup.Results.members == 1 and lookup.Results.members[1].name == raider.name, "combine a role with availability")
assert(C:SaveSlot(1, 1, raider.name, 8, 4, 1))
check(#lookup.Results.members == 0, "active availability results drop assigned players without retyping")
assert(C:SaveSlot(2, 1, raider.name, 8, 4, 1))
assert(C:ClearTeam(1))
check(#lookup.Results.members == 0, "a second roster still counts after clearing the first")
assert(C:RemoveSlot(2, 1))
check(#lookup.Results.members == 1 and decoration.team:GetText() == "-", "last removal restores a member and clears the previous team")
search:SetText("Raider"); ctx.advance(0.06)
check(ctx.addon.Roster.widgets[lookup.Results.rows[1]].prof.empty:IsShown(),
    "recycling a filtered row to an unknown profile removes its previous profession icons")
C:SaveSlot(1, 1, raider.name, 8, 4, 1)
C:Rename(1, "Team Jump")
check(decoration.team:GetText() == "|cffFFD152J|r" and C:TeamsFor(raider.name) == "J", "filtered results update on team rename")
assert(C:Rename(1, "Team Jump", 4))
check(decoration.team:GetText() == "|cffC399FFJ|r", "changing team color repaints an active search")
C:Rename(1, "Zebedy")
check(decoration.team:GetText() == "|cffC399FFZ|r", "filtered results preserve team color after renaming without a Team prefix")
result:Click()
check(search:GetText() == "Raider" and lookup.Results:IsShown() and lookup.Native.target,
    "combined install retains query and delegates physical clicks to the original roster row")
check(lookup.Native.pick:GetParent() == UIParent and lookup.Native.pick:GetAttribute("type1") == "click",
    "combined secure button stays independent of addon window protection")
list:RefreshListDisplay()
check(lookup.Results:IsShown() and lookup.Native.target and search:GetText() == "Raider",
    "combined native refresh retains filter and resolves the new original row")
local chatRestriction, originalRestriction = false, C_ChatInfo.InChatMessagingLockdown
C_ChatInfo.InChatMessagingLockdown = function() return chatRestriction end
chatRestriction = true
ctx.addon.Roster.stateEvents.scripts.OnEvent(ctx.addon.Roster.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 1)
ctx.advance(0)
check(lookup.Results:IsShown() and lookup.Results.localView and search:GetText() == "Raider"
    and #lookup.Results.members == 1 and lookup.Results.members[1].name == raider.name
    and not lookup.Native.target and not lookup.Native.pick:IsShown() and not decoration.name
    and decoration.icon.atlas == "roleicon-tiny-healer" and decoration.team:GetText() == "|cffC399FFZ|r",
    "restriction replaces live bindings with read-only saved results and preserves the query")
chatRestriction = false
ctx.addon.Roster.stateEvents.scripts.OnEvent(ctx.addon.Roster.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
ctx.advance(0)
check(lookup.Results:IsShown() and not lookup.Results.localView and lookup.Native.target and lookup.Results.rows[1].member.name == raider.name
    and decoration.icon.atlas == "roleicon-tiny-healer" and decoration.prof:IsShown(),
    "unrestricted search results and metadata recover without scrolling or retyping")
C_ChatInfo.InChatMessagingLockdown = originalRestriction
local professions = ctx.addon.Professions
decoration.prof:Click()
check(professions.draft and professions.editGuid == raider.guid,
    "clicking the filtered profession plus opens that player's authorized editor")
check(#professions.matches == 1 and professions.rows[1].member.guid == raider.guid
    and professions.rows[1].selection:IsShown() and professions.search:GetText() == raider.name,
    "the profession shortcut lands directly on the selected player's visible highlighted profile")
check(professions.active and cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER
    and ForeverRaidRosterAPI.IsTeamsOpen(), "profession overlay blocks secure search picks without changing native mode")
lookup.Native.pick.scripts.OnUpdate()
check(not lookup.Native.pick:IsShown(), "a native search pick cannot sit above the profession panel")
local _, _, _, _, professionBottom = professions.panel:GetPoint(2)
check(professionBottom == 0, "profession panel uses the actual native inset above the normal bottom bar")
UI:OpenTeams()
check(not professions.active and UI.active, "switching from professions to raid rosters leaves one overlay")
professions:Open()
check(professions.active and not UI.active, "switching back closes the raid roster overlay")
cf.RosterTab:Click()
check(not professions.active and not professions.panel:IsShown(), "native roster tab closes the professions overlay")
check(search:GetText() == "Raider" and lookup.Results:IsShown(), "profession editing leaves the original roster query intact")
local statistics = ctx.addon.Statistics
ctx.addon.Armory.tab:Click()
ctx.addon.Armory.statisticsButton:Click()
check(statistics.active and not UI.active and not professions.active and ForeverRaidRosterAPI.IsTeamsOpen(),
    "statistics opens as the only overlay and suspends the native search click bridge")
lookup.Native.pick.scripts.OnUpdate()
check(not lookup.Native.pick:IsShown() and cf:GetDisplayMode() == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER,
    "filtered roster picks cannot intercept statistics clicks or change native display mode")
cf.RosterTab:Click()
check(not statistics.active and not statistics.data and search:GetText() == "Raider", "native roster restores the prior search after closing statistics")
local R, view = lookup.Roster, lookup.Results
local officer = C:Resolve("Officer")
assert(C:SaveSlot(2, 1, officer.name, 2, 3, 1))
assert(C:Rename(2, "Team Alpha"))
assert(C:SetRole(C.me.name, 1))
C:SetRole(officer.name, 3)
C:SetRole(raider.name, 2)
assert(C:SetProfessions(186, 300, 202, 280, 0, 0, 0, officer.name))
assert(C:SetProfessions(197, 300, 0, 0, 0, 0, 0, raider.name))
search:SetText("")
local provider, originalList = list.ScrollBox:GetDataProvider(), list.sortedMemberList
Enum.ClubMemberPresence = {Offline = 1, OnlineMobile = 2}
TimeUtil = {GetRecentTimeDate = function(y, m, d, h) return d .. " days" end}
for _, m in ipairs(originalList) do
    if m.name == "Sleeper-Realm" then
        m.presence = Enum.ClubMemberPresence.Offline
        m.lastOnlineYear, m.lastOnlineMonth, m.lastOnlineDay, m.lastOnlineHour = 0, 0, 4, 1
    end
end
local function order()
    local names = {}
    for i, member in ipairs(view.members) do names[i] = member.name:match("^[^-]+") end
    return table.concat(names, " ")
end
check(R.roleHeader:IsVisible() and R.professionHeader:IsVisible() and R.teamHeader:IsVisible(), "custom headers visible")
R.roleHeader:Click()
check(order() == "Master Raider Officer Sleeper" and R.roleHeader.arrow[1]:IsShown(), "sort full roster by role")
check(view.rows[4].cells[4]:GetText() == "4 days" and view.rows[4].cells[3].color[1] == 0.5,
    "sorted roster preserves last-online time and dims offline members")
search:SetText("Sleeper"); ctx.advance(0.06)
check(view.rows[1].offline, "filtered sort updates offline styling")
search:SetText("")
check(not view.rows[1].offline and view.rows[1].cells[4].color[1] == 1, "recycled rows restore online colors")
R.roleHeader:Click()
check(order() == "Officer Raider Master Sleeper" and R.reverseSort, "reverse roles with unset last")
view.rows[1]:Click()
check(lookup.Native.target.memberInfo.name == officer.name, "sorted click resolves correct native member")
check(list.ScrollBox:GetDataProvider() == provider and list.sortedMemberList == originalList,
    "custom sorting leaves Blizzard's provider and list in place")
assert(C:SetRole(C.me.name, 3))
check(order() == "Master Officer Raider Sleeper", "live role updates re-sort with alphabetical ties")
R.professionHeader:Click()
check(order() == "Master Officer Raider Sleeper" and not R.roleHeader.arrow[1]:IsShown(), "sort by displayed professions")
R.professionHeader:Click()
check(order() == "Raider Officer Master Sleeper", "reverse professions with unset last")
R.teamHeader:Click()
check(order() == "Officer Raider Master Sleeper", "team initials precede unassigned players")
assert(C:Rename(1, "Team Aardvark"))
check(order() == "Raider Officer Master Sleeper", "team name breaks matching initials after rename")
search:SetText("Raider")
R.teamHeader:Click()
ctx.advance(0.06)
check(order() == "Raider" and R.reverseSort, "header click applies pending search")
list:SortByColumnIndex(3, true)
list:RefreshListDisplay()
check(R.sortColumn == "team" and order() == "Raider", "automatic native refresh retains custom sort")
CommunitiesMemberListColumnDisplay_OnClick(list.ColumnDisplay, 3)
check(not R.sortColumn and order() == "Raider", "native header clears custom order while keeping query")
search:SetText("")
R.teamHeader:Click()
R.teamHeader.scripts.OnClick(R.teamHeader, "RightButton")
check(not R.sortColumn and not view:IsShown() and not view.members, "right click restores stock roster")
R.roleHeader:Click()
cf:Hide()
check(not R.sortColumn and not R.roleHeader.arrow[1]:IsShown(), "closing resets roster sorting")
check(search:GetText() == "", "closing clears search state")
check(decoration.name == nil and lookup.Results.members == nil, "closing clears shared-column targets and search references")
print(("PASS native guild-window lifecycle (%s): %d checks"):format(ctx.reverse and "lookup first" or "teams first", checks))
