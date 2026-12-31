local ctx = ...
local cf, C, M, F = ctx.cf, ctx.C, ctx.M, ctx.F
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local function loadModule(file) assert(loadfile("raid_teams/ForeverRaidTeams/" .. file .. ".lua"))("ForeverRaidTeams", ctx.addon) end
local list = cf.MemberList
list.expandedDisplay = true
list:SetWidth(700)
list.ColumnDisplay = CreateFrame("Frame", nil, list)
list.ColumnDisplay:SetSize(700, 60)
function CreateFramePool(_, parent, template)
    local pool = {used = {}, free = {}}
    function pool:ReleaseAll()
        for _, frame in ipairs(self.used) do frame:Hide(); frame:ClearAllPoints(); self.free[#self.free + 1] = frame end
        self.used = {}
    end
    function pool:Acquire()
        local frame = table.remove(self.free) or CreateFrame("Button", nil, parent, template)
        frame:SetHeight(24); self.used[#self.used + 1] = frame; return frame
    end
    function pool:EnumerateActive()
        local i = 0
        return function() i = i + 1; return self.used[i] end
    end
    return pool
end
assert(loadfile(".reference/ColumnDisplay.lua"))()
ColumnDisplayMixin.OnLoad(list.ColumnDisplay)
local columns = {{title = "Lvl", width = 40}, {title = "Class", width = 45}, {title = "Name", width = 100},
    {title = "Zone", width = 100}, {title = "Rank", width = 85}, {title = "Note", width = 0}}
list.ColumnDisplay.LayoutColumns = ColumnDisplayMixin.LayoutColumns
list.ColumnDisplay:LayoutColumns(columns)
list.ScrollBox = CreateFrame("Frame", nil, list)
list.ScrollBox.entries = {}
function list:GetSelectedClubId() return cf.selectedClubId end
function list:GetSelectedClubInfo() return {clubId = cf.selectedClubId, clubType = 1} end
function list:IsDisplayingProfessions() return self.professions or false end
function list:RefreshLayout() self.ColumnDisplay:LayoutColumns(columns) end
function list:RefreshListDisplay() end
function F:ForEachFrame(callback) for _, row in ipairs(self.entries or {}) do callback(row) end end
local initialized, acquired
ScrollUtil = {AddInitializedFrameCallback = function(_, callback, owner)
    initialized = function(row) callback(owner, row) end
end, AddAcquiredFrameCallback = function(_, callback, owner)
    acquired = function(row) callback(owner, row) end
end}
local lockdown = false
C_ChatInfo.InChatMessagingLockdown = function() return lockdown end
local secret = setmetatable({}, {__index = function() error("secret indexed") end, __tostring = function() error("secret formatted") end})
function issecretvalue(v) return rawequal(v, secret) end
function canaccesstable(v) return not issecretvalue(v) end
local function description()
    local root = {items = {}}
    function root:CreateTitle(title) self.items[#self.items + 1] = {title = title} end
    function root:CreateButton(title, callback)
        local child = description(); child.title, child.callback = title, callback
        self.items[#self.items + 1] = child
        return child
    end
    function root:CreateRadio(title, selected, callback)
        self.items[#self.items + 1] = {title = title, selected = selected, callback = callback}
    end
    return root
end
local lastMenu
local function menuItem(menu, title)
    for _, item in ipairs(menu.items) do if item.title == title then return item end end
    error("Missing menu item: " .. title)
end
MenuUtil = {CreateContextMenu = function(owner, callback)
    lastMenu = description(); callback(owner, lastMenu)
end}
Menu = {ModifyMenu = function() error("addon must not extend Blizzard's native unit menus") end}
local function nativeRow(member)
    local row = CreateFrame("Button", nil, list.ScrollBox)
    row.info = member
    for _, key in ipairs({"Class", "Level", "NameFrame", "Note", "Rank"}) do row[key] = CreateFrame("Frame", nil, row) end
    function row:GetMemberInfo() return self.info end
    function row:UpdateNameFrame() self.NameFrame:SetPoint("LEFT", self.Class, "RIGHT", 18, 0) end
    function row:RefreshExpandedColumns() end
    function row:Init(info) self.info = info; self:RefreshExpandedColumns() end
    row:UpdateNameFrame()
    row.Note:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    list.ScrollBox.entries[#list.ScrollBox.entries + 1] = row
    return row
end
local master = C.me
local raider = C:Resolve("Raider")
local officer = C:Resolve("Officer")
local row = nativeRow({name = raider.name, guid = raider.guid})
local secondRow = nativeRow({name = officer.name})
CommunitiesFrame = nil
function IsLoggedIn() return false end
C_AddOns = {LoadAddOn = function() error("addon must not load Blizzard's guild UI") end}
loadModule("Roster")
local R = ctx.addon.Roster
local warmLoader = ctx.frames[#ctx.frames]
check(R.widgetCount == 0 and CommunitiesFrame == nil, "addon waits for Blizzard's own UI loading")
warmLoader.scripts.OnEvent(warmLoader, "PLAYER_LOGIN")
check(CommunitiesFrame == nil and not R.list, "warming our widgets does not load or initialize native UI")
check(R.widgetCount == 32 and #R.warmTextures == 3, "login prepares only 32 addon widgets and three atlas regions")
CommunitiesFrame = cf
warmLoader.scripts.OnEvent(warmLoader, "ADDON_LOADED", "Blizzard_Communities")
check(R.list == list and not warmLoader.scripts.OnEvent and next(warmLoader.events) == nil,
    "native UI loading attaches decorations once and releases the loader")
local warmedFrames = #ctx.frames
R:Install(); R:PreparePool()
check(#ctx.frames == warmedFrames, "repeated preparation and installation allocate nothing")
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show()
check(R.roleHeader:IsVisible() and R.roleHeader:GetText() == "Role", "Role column keeps its own header")
check(R.roleHeader.point[1] == "BOTTOMLEFT" and R.roleHeader.point[2] == R.headerLevel,
    "Role header anchors to the actual bottom header row, not the top of its 60-pixel container")
check(R.professionHeader:IsVisible() and R.professionHeader:GetText() == "Prof."
    and R.professionHeader.point[2] == R.roleHeader, "named profession column sits beside Role")
check(R.teamHeader:IsVisible() and R.teamHeader:GetText() == "Team" and R.headerClass.point[2] == R.teamHeader
    and R.teamHeader.point[2] == R.professionHeader and R.headerClass:GetID() == 2, "native Class header keeps its sorting ID after all addon columns")
check(row.Class.point[4] == 146 and row.NameFrame.point[4] == 18, "role, professions and team have full-width columns; native name anchor is untouched")
check(row.Note.point[4] == -4, "public notes keep their original right edge")
local widget = R.widgets[row]
check(widget.name == raider.name and widget.unset:IsShown() and widget.team:GetText() == "-", "unassigned role and team have explicit placeholders")
check(widget.unset:GetText() == "+" and widget.unset.color[2] == 0.87 and widget.prof.empty:GetText() == "+"
    and widget.prof.empty.color[2] == 0.87, "empty roles and professions have small green plus affordances for officers")
check(widget.prof.empty:IsShown() and not widget.prof.icons[1]:IsShown() and not widget.prof.icons[2]:IsShown(),
    "unknown professions show a placeholder instead of invented icons")
local officerWidget = R.widgets[secondRow]
C.me = raider; R:Refresh()
check(officerWidget.unset:GetText() == "+" and officerWidget.unset.color[2] == 0.53
    and officerWidget.prof.empty.color[2] == 0.53, "non-officers see muted pluses on someone else's unassigned fields")
check(widget.unset.color[2] == 0.87 and widget.prof.empty.color[2] == 0.87,
    "ordinary members still have green pluses on their own empty role and professions")
C.me = master
assert(M.MergeProfession(C.db, raider.guid, {1, C:WallTime(), 171, 300, 0, 0, 0, 0, 0}))
R:Refresh()
check(widget.prof.icons[1]:IsShown() and not widget.prof.empty:IsShown() and widget.prof.add:IsShown()
    and widget.prof.add:GetText() == "+" and widget.prof.add.color[2] == 0.87,
    "one known profession retains its icon and adds a green plus in the missing second slot")
assert(M.MergeProfession(C.db, raider.guid, {2, C:WallTime(), 171, 300, 182, 250, 0, 0, 0}))
C:Changed()
check(widget.prof.icons[1]:GetTexture() == M.professionByID[171].icon
    and widget.prof.icons[2]:GetTexture() == M.professionByID[182].icon and not widget.prof.empty:IsShown(),
    "shared profession metadata paints both native-row icons immediately")
local textureWrites, originalTexture = 0, widget.prof.icons[1].SetTexture
widget.prof.icons[1].SetTexture = function(self, ...) textureWrites = textureWrites + 1; return originalTexture(self, ...) end
R:Refresh(); R:Refresh()
check(textureWrites == 0, "unchanged profession metadata does not reload icon textures")
assert(M.MergeProfession(C.db, raider.guid, {3, C:WallTime(), 182, 250, 171, 300, 0, 0, 0}))
local profileDigest = M.ProfessionDigest(C.db)
C:Changed()
check(widget.prof.ids[1] == 171 and widget.prof.ids[2] == 182 and textureWrites == 0,
    "reversing saved input slots keeps native-row icon order stable without reloading textures")
check(M.ProfessionDigest(C.db) == profileDigest, "native roster decoration never rewrites profession records")
widget.prof.icons[1].SetTexture = originalTexture
local nativeProvider = {}; list.ScrollBox.provider = nativeProvider
check(C:SetRole(raider.name, 2), "officer can save a guild member role")
check(widget.icon.atlas == "roleicon-tiny-healer" and C.db.roles[raider.guid][3] == 2,
    "ledger change updates the visible native-row icon")
check(list.ScrollBox.provider == nativeProvider, "metadata never replaces the native roster provider")
list.ColumnDisplay:LayoutColumns(columns)
check(R.headerClass.point[2] == R.teamHeader and R.teamHeader.point[2] == R.professionHeader and R.professionHeader.point[2] == R.roleHeader,
    "a direct native header-pool rebuild restores all addon columns before returning")
local guildMembers = C.members
C.members = {}; R:Refresh()
check(widget.icon.atlas == "roleicon-tiny-healer", "first paint can use the saved GUID role before the guild API cache arrives")
check(widget.prof.icons[1]:IsShown() and widget.prof.icons[2]:IsShown() and widget.guid == raider.guid,
    "first paint reads saved professions by native GUID without waiting for the name cache")
C.members = guildMembers
local layoutWrites, nativePoint = 0, row.Class.SetPoint
row.Class.SetPoint = function(self, ...) layoutWrites = layoutWrites + 1; return nativePoint(self, ...) end
for i = 1, 100 do R:Refresh() end
check(layoutWrites == 0, "unchanged metadata refreshes never reposition native rows")
row.Class.SetPoint = nativePoint
C:Rename(1, "Team hoof"); C:Rename(2, "Team Jump"); C:Rename(3, "Team C")
C:SaveSlot(1, 1, raider.name, 8, 4, 1); C:SaveSlot(2, 1, raider.name, 8, 4, 1)
local savedMembers, savedRole = C.members, C.db.roles[raider.guid]
C.members, C.db.roles[raider.guid], C.indexClock = {}, nil, nil
R:Refresh()
check(widget.icon.atlas == "roleicon-tiny-dps" and widget.spec:GetTexture() == M.SpecIcon(8, 1),
    "legacy assignment roles/specs paint from the bounded name index before the native guild cache arrives")
check(widget.team:GetText() == "|cffFFD152H|r/|cff55C1FFJ|r", "team initials work while the guild cache is loading")
C.members, C.db.roles[raider.guid], C.indexClock = savedMembers, savedRole, nil
R:Refresh()
local savedDB = C.db
C.db = nil; R:Refresh()
check(R.roleHeader:IsShown() and widget.unset:GetText() == "?" and widget.team:GetText() == "", "column geometry is available independently of late guild database initialization")
C.db = savedDB; R:Refresh()
check(widget.team:GetText() == "|cffFFD152H|r/|cff55C1FFJ|r" and C:TeamsFor(raider.name) == "H/J", "two memberships show in roster order")
assert(C:SaveSlot(3, 1, raider.name, 8, 4, 1))
assert(C:SaveSlot(4, 1, raider.name, 8, 4, 1))
check(widget.team:GetText() == "|cffFFD152H|r|cff55C1FFJ|r|cff58EBACC|r|cffC399FF4|r", "all four memberships fit in the compact column")
assert(C:RemoveSlot(3, 1)); assert(C:RemoveSlot(4, 1))
C:Rename(2, "Team C")
check(C:TeamsFor(raider.name) == "H/C" and widget.team:GetText() == "|cffFFD152H|r/|cff55C1FFC|r", "renaming invalidates the cached membership index")
assert(C:Rename(1, "Team hoof", 5))
check(widget.team:GetText() == "|cffFF7777H|r/|cff55C1FFC|r" and C:TeamsFor(raider.name) == "H/C",
    "a color-only edit updates just its own initial and preserves plain lookup data")
C:RemoveSlot(2, 1)
check(C:TeamsFor(raider.name) == "H" and widget.team:GetText() == "|cffFF7777H|r" and C:RoleFor(raider.name) == 2, "removing membership updates the index without removing the character role")
check(widget.spec:GetTexture() == M.SpecIcon(8, 1) and row.Class:GetAlpha() == 0, "default roster overlays an assigned spec without altering native icon data")
C:SaveSlot(1, 1, raider.name, 8, 4, 0)
check(not widget.spec:IsShown() and row.Class:GetAlpha() == 1, "clearing the spec reveals the default class icon")
local _, roles = M.Count(C.db, 1, function(name) return C:RoleFor(name) end)
check(roles[3] == 1, "raid role counts consume the shared ledger")
local root = description()
R:AppendMenu(root, raider.name)
check(#menuItem(root, "Raid role").items == 4, "addon-owned role menu contains the role choices")
menuItem(root, "Raid role").items[2].callback()
check(C:RoleFor(raider.name) == 1 and widget.icon.atlas == "roleicon-tiny-tank", "right-click choice updates saved role and icon")

-- Switch identity without reloading: current rank and GUID gate every write.
C.me = raider
widget.role.scripts.OnClick()
check(menuItem(lastMenu, "Raid role") ~= nil, "ordinary member can open their own role menu")
menuItem(lastMenu, "Raid role").items[4].callback()
check(C:RoleFor(raider.name) == 3, "ordinary member can set their own DPS role")
local before = M.RoleDigest(C.db)
check(not C:SetRole(officer.name, 1) and M.RoleDigest(C.db) == before, "ordinary member cannot set another member role directly")
local denied = description()
R:AppendMenu(denied, officer.name)
check(#denied.items == 1 and menuItem(denied, "Whisper"), "ordinary members retain Whisper without role editing")
menuItem(root, "Raid role").items[3].callback() -- The old officer menu is still bound to the raider's own character.
check(C:RoleFor(raider.name) == 2, "menu authorization is evaluated at click time")
C.me = master
local stale = description(); R:AppendMenu(stale, officer.name)
C.me = raider; local staleBefore = M.RoleDigest(C.db); menuItem(stale, "Raid role").items[2].callback()
check(M.RoleDigest(C.db) == staleBefore, "an old officer menu cannot change somebody else after demotion")
C.me = master

-- Recycled rows must never retain the previous member's badge or role target.
row.info = {name = officer.name}; initialized(row)
check(widget.team:GetText() == "-" and widget.name == officer.name and not widget.spec:IsShown(), "recycled row clears the previous spec target")
check(widget.prof.empty:IsShown() and not widget.prof.icons[1]:IsShown() and not widget.prof.icons[2]:IsShown(),
    "recycling a native row cannot retain another character's profession icons")
widget.role.scripts.OnClick(); menuItem(lastMenu, "Raid role").items[3].callback()
check(C:RoleFor(officer.name) == 2, "recycled role control edits its current member")
row:Hide()
check(widget.name == nil and not widget.role:IsVisible(), "released row drops its target while retaining the reusable skin")
row:Show()
check(widget.name == officer.name and widget.icon.atlas == "roleicon-tiny-healer" and widget.role:IsVisible(),
    "cached row re-show restores the correct icon without a list update, event or timer")
row.Class:Hide(); row:RefreshExpandedColumns()
check(widget.role:IsVisible(), "role icons do not wait for the independent native class-icon load")
row.Class:Show()
row:Init({name = raider.name, guid = raider.guid})
check(widget.name == raider.name, "native Init retargets a reused row synchronously")
row:Init({name = officer.name, guid = officer.guid})
assert(M.MergeProfession(C.db, officer.guid, {1, C:WallTime(), 333, 300, 197, 250, 0, 0, 0}))
R:Refresh()
check(R.stateEvents.events.ADDON_RESTRICTION_STATE_CHANGED and R.stateEvents.events.GUILD_ROSTER_UPDATE,
    "visible roster listens for restriction and data availability changes")
lockdown = true; R:Refresh()
check(R.roleHeader:IsShown() and widget.name == nil and widget.guid == nil and row.Class.point[4] == 146
    and widget.icon:IsShown() and widget.icon.atlas == "roleicon-tiny-healer" and widget.prof:IsShown()
    and widget.prof.icons[1]:IsShown() and widget.prof.icons[2]:IsShown(),
    "chat lockdown alone still displays readable rows with no edit targets")
check(R:Status() == "chat paused / 2 of 2 roster rows readable", "diagnostic separates chat and roster visibility")
local oldMenu = lastMenu
widget.role.scripts.OnClick(); widget.prof.scripts.OnClick()
check(lastMenu == oldMenu and not widget.name, "locked metadata cannot open an editor")
row:Init({name=raider.name, guid=secret})
check(widget.name == nil and widget.team:GetText() == "|cffFF7777H|r" and widget.prof.ids[1] == 171
    and widget.icon.atlas == "roleicon-tiny-healer", "readable name alone repaints a recycled row during lockdown")
row:Init({name=secret, guid=officer.guid})
check(widget.name == nil and widget.guid == nil and widget.team:GetText() == "-" and widget.prof.ids[1] == 333
    and widget.icon.atlas == "roleicon-tiny-healer", "readable GUID can identify a cached member without a name")
row:Init({name=secret, guid=secret})
check(widget.unset:GetText() == "?" and not widget.icon:IsShown() and not widget.prof:IsShown()
    and widget.team:GetText() == "" and row.Class:GetAlpha() == 1, "unreadable rows never inherit the old identity")
row:Init(secret)
check(R:Status() == "chat paused / 1 of 2 roster rows readable", "secret table is not indexed or counted as readable")
row.NameFrame.Name = row.NameFrame:CreateFontString()
row.NameFrame.Name:SetText(raider.name)
R:Refresh()
check(widget.name == nil and widget.prof.ids[1] == 171 and widget.team:GetText() == "|cffFF7777H|r",
    "an independently readable matching label paints the correct badges without enabling edits")
row.NameFrame.Name:SetText(secret)
secondRow:Init(secret)
R:Refresh()
local directory, fallback = R:LocalDirectory()
check(directory == C.ordered and fallback and not widget.prof:IsShown(), "fully hidden native roster selects a separate saved directory")
local originalRoster = GetGuildRosterInfo
GetGuildRosterInfo = function() return secret end
C:RefreshGuild()
check(C.ordered == directory and not C.me and not C:CanEdit() and C:RoleFor(raider.name) == 2,
    "blocked guild reads retain saved badges without retaining edit rights")
GetGuildRosterInfo = originalRoster
C:RefreshGuild()
check(C.me and C:CanEdit(), "a fresh readable guild roster restores permissions")
secondRow:Init({name=officer.name})
row.NameFrame.Name = nil
local originalInfo = row.GetMemberInfo
row.GetMemberInfo = function() error("unavailable") end
R:Refresh()
check(widget.unset:GetText() == "?" and not widget.prof:IsShown(), "guard a failing native getter")
row.GetMemberInfo = originalInfo
row.info = {name=officer.name, guid=officer.guid}
R.stateEvents.scripts.OnEvent(R.stateEvents, "PLAYER_REGEN_ENABLED")
check(widget.name == nil and widget.icon:IsShown(), "combat ending alone keeps readable data read-only")
lockdown = false
R.stateEvents.scripts.OnEvent(R.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
ctx.advance(0)
check(widget.name == officer.name and widget.icon.atlas == "roleicon-tiny-healer"
    and widget.prof.icons[1]:IsShown() and widget.prof.icons[2]:IsShown(),
    "roles and professions return after restrictions lift without scrolling or reinitializing a row")
-- The activation notification is dispatched before enforcement starts.
R.stateEvents.scripts.OnEvent(R.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 1)
lockdown = true; ctx.advance(0)
check(widget.name == nil and widget.prof:IsShown(), "deferred state refresh switches readable rows to read-only after event dispatch")
lockdown = false; row.info = {name = secret}
R.stateEvents.scripts.OnEvent(R.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
ctx.advance(0)
check(R.refreshTimer ~= nil and widget.name == nil, "a temporarily unreadable row gets a bounded retry after unlock")
row.info = {name = officer.name, guid = officer.guid}; ctx.advance(0.05)
check(widget.name == officer.name and widget.prof.icons[1]:IsShown() and not R.refreshTimer,
    "late row data repaints on the next short retry without user scrolling")
row.info = {name = secret}
R.stateEvents.scripts.OnEvent(R.stateEvents, "ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
ctx.advance(0.2)
check(not R.refreshTimer and widget.name == nil, "persistently secret data does not start permanent polling")
lockdown = false; row.info = {name = secret}; R:Refresh()
check(widget.name == nil and widget.unset:GetText() == "?", "secret identity is not inspected or used as an editing target")
row.info = {name = officer.name}; R:Refresh()
check(widget.role:IsShown(), "metadata recovers after ordinary data returns")
list.extraGuildColumnIndex = 1; row.guildColumnIndex = 1; row.Note:SetWidth(93); R:Refresh()
check(not widget.role:IsShown() and row.Note:GetWidth() == 93, "native extra-column layouts keep their original note geometry")
list.extraGuildColumnIndex, row.guildColumnIndex = nil, nil; R:Refresh()
list.expandedDisplay = false; row.Class:Hide(); R:Refresh()
check(not R.roleHeader:IsShown() and not R.professionHeader:IsShown() and not R.teamHeader:IsShown() and row.Class.point[4] == 8,
    "compact community rows hide addon columns and keep their native class placement")
list.expandedDisplay = true; row.Class:Show(); R:Refresh()
local realRecords, reads = C.db.records, 0
C.db.records = setmetatable({}, {__index = function(_, key) reads = reads + 1; return realRecords[key] end})
C.indexClock = nil
for i = 1, 1000 do C:RoleFor("Sleeper"); C:TeamsFor("Sleeper") end
check(reads == 108, "role/membership lookups index active and bench slots once instead of rescanning every lookup")
C.db.records = realRecords; C.indexClock = nil
local actions = description(); R:AppendMenu(actions, C.me.name)
check(#actions.items == 3 and menuItem(actions, "Whisper") and menuItem(actions, "Raid role")
    and menuItem(actions, "Edit professions"), "role menus contain only whisper, role and profession actions")
cf:Hide()
check(widget.name == nil, "closing the guild window drops role-control targets")
check(next(R.stateEvents.events) == nil, "hidden roster owns no live state-event subscriptions")
check(not R.refreshTimer, "closing cancels pending metadata refresh work")
local stableFrames = #ctx.frames
for i = 1, 100 do
    cf:Show()
    check(R.roleHeader:IsVisible() and widget.role:IsVisible() and widget.name == officer.name,
        "every reopen has its column and row icon before any timers or server updates")
    cf:Hide()
    check(widget.name == nil, "every close releases interaction targets")
end
check(#ctx.frames == stableFrames and R.widgetCount == 32, "100 reopen cycles allocate no additional UI objects")
C:SetRole(officer.name, 1) -- Arrives while the window is closed.
cf:Show()
check(widget.icon.atlas == "roleicon-tiny-tank", "closed-window metadata changes are visible on the first frame of reopening")
local fresh = nativeRow({name = raider.name, guid = raider.guid})
fresh:Hide(); acquired(fresh); fresh:Init(fresh.info); fresh:Show()
check(R.widgets[fresh].name == raider.name and R.widgets[fresh].role:IsVisible() and R.widgetCount == 32,
    "a newly acquired native row consumes a preloaded widget and paints immediately")
local oldLookup, beforeWidgets = GuildLookupNativeAPI, R.widgetCount
GuildLookupNativeAPI = {IsNativeParked = function() return true end}
local offscreen = nativeRow({name = raider.name, guid = raider.guid})
acquired(offscreen); R:Row(offscreen)
check(not R.widgets[offscreen] and R.widgetCount == beforeWidgets,
    "offscreen native preparation allocates no role or spec widgets")
list.ScrollBox.entries[#list.ScrollBox.entries] = nil -- Return the native fixture to its visible set.
GuildLookupNativeAPI = oldLookup
cf:Hide()
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "roster preloading adds no polling loop") end
print(("PASS guild roster columns/menus: %d checks"):format(checks))
