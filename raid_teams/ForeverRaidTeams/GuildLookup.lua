local _, addon = ...
local Search = addon.Search
local loader = CreateFrame("Frame")
local memberList, controls, searchBox, counter, emptyMessage
local terms, timer
local query = ""
local selectedClubId
local resetting, installed = false, false
local resultsView, OnRosterRefreshed, LayoutControls
local directoryButton, directoryChoice
local Native = addon.Native
local function ClickInset() return ForeverRaidRosterAPI and (ForeverRaidRosterAPI.ResultClickInset or 128) or 86 end

local function ClearResults()
    Native:Release()
    if not resultsView then return end
    resultsView.members, resultsView.offset, resultsView.localView = nil, 0, nil
    resultsView.empty:Hide()
    for _, row in ipairs(resultsView.rows) do
        if ForeverRaidRosterAPI then ForeverRaidRosterAPI.ClearResult(row) end
        row.member = nil
        for _, cell in ipairs(row.cells) do cell:SetText("") end
        row.icon:Hide(); row:Hide()
    end
    resultsView:Hide()
end

local function CancelPending()
    if timer then
        timer:Cancel()
        timer = nil
    end
end

local function IsSearchable()
    if not memberList:IsVisible() or not memberList.expandedDisplay then
        return false
    end
    local club = memberList:GetSelectedClubInfo()
    if (issecretvalue and issecretvalue(club)) or (club and canaccesstable and not canaccesstable(club))
        or (club and issecretvalue and issecretvalue(club.clubType)) then return false end
    return club and club.clubType == Enum.ClubType.Guild and not memberList:IsDisplayingProfessions()
end

local function ClearSort()
    if addon.Roster and addon.Roster.sortColumn then
        addon.Roster:SetSort(nil)
        resultsView.offset = 0
    end
end
local function ResetSearch()
    directoryChoice = nil
    CancelPending()
    ClearSort()
    terms, query = nil, ""
    resetting = true
    searchBox:SetText("")
    searchBox:ClearFocus()
    resetting = false
    counter:SetText("")
    emptyMessage:Hide()
    ClearResults()
end

local function RefreshSearch()
    timer = nil
    if IsSearchable() then
        resultsView.offset = 0
        OnRosterRefreshed()
    end
end

local function OnTextChanged()
    searchBox.Hint:SetShown(searchBox:GetText() == "")
    searchBox.Clear:SetShown(searchBox:GetText() ~= "")
    if resetting then
        return
    end
    local newTerms, newQuery = Search.Parse(searchBox:GetText())
    if query == newQuery then
        return
    end
    CancelPending()
    Native:CancelPick()
    terms, query = newTerms, newQuery
    if not terms then
        RefreshSearch()
    else
        -- One cancellable timer per typing burst; no idle OnUpdate or polling.
        timer = C_Timer.NewTimer(0.06, RefreshSearch)
    end
end

LayoutControls = function()
    local dropdown = CommunitiesFrame.GuildMemberListDropdown
    local reserved = dropdown and dropdown:IsShown() and dropdown:GetWidth() + 12 or 0
    local offline = memberList.ShowOfflineButton
    local labelWidth = offline.Text:GetStringWidth() + offline:GetWidth() + 24
    local width = math.max(120, math.min(345, memberList:GetWidth() - reserved - labelWidth))
    controls:ClearAllPoints()
    controls:SetPoint("BOTTOMRIGHT", memberList, "TOPRIGHT", -reserved, 29)
    controls:SetWidth(width)
    local saved = directoryButton and directoryButton:IsShown()
    local showCount = width >= 250 and not saved
    counter:SetShown(showCount)
    searchBox:SetWidth(math.max(60,width - ((showCount or saved) and 105 or 6)))
end

local function ShowDirectory(directory, sorting)
    Native:Release()
    local api, matches = ForeverRaidRosterAPI, {}
    local offline = memberList.showOfflinePlayers
    if issecretvalue and issecretvalue(offline) then offline = true end
    for _, m in ipairs(directory) do
        if offline or m.online then
            local item = {name=m.name, classID=m.classID, level=m.level, guildRank=m.rankName,
                zone=m.online and "Online" or "Offline"}
            if not terms or Search.Matches(item, terms, api.Role, api.Professions, api.Teams) then
                matches[#matches+1] = item
            end
        end
    end
    if sorting then addon.Roster:SortMembers(matches) end
    resultsView.localView, resultsView.members = true, matches
    resultsView:Show()
    resultsView:Render()
    resultsView.empty:SetShown(#matches == 0)
end

OnRosterRefreshed = function()
    local visible = IsSearchable()
    controls:SetShown(visible)
    -- This hook runs after the original method has installed an unfiltered
    -- provider. Do not touch sortedMemberList or its lookup tables.
    if not visible then
        ResetSearch()
        selectedClubId = nil
        return
    end
    local clubId = memberList:GetSelectedClubId()
    if issecretvalue and issecretvalue(clubId) then ResetSearch(); controls:Hide(); return end
    if selectedClubId ~= clubId then
        ResetSearch()
        selectedClubId = clubId
    end
    emptyMessage:Hide()
    local roster = addon.Roster
    if roster and roster.sortColumn and not roster:Context() then ClearSort() end
    local sorting = roster and roster.sortColumn
    local directory, unreadable
    if roster and roster.LocalDirectory then directory, unreadable = roster:LocalDirectory() end
    if not directory then directoryChoice = nil end
    local useLocal = directory and (terms or sorting or directoryChoice or (directoryChoice == nil and unreadable))
    directoryButton:SetShown(directory ~= nil)
    LayoutControls()
    directoryButton:SetText(useLocal and "Live roster" or "Saved roster")
    searchBox.Hint:SetText(useLocal and "Search saved roster..." or "Search guild...")
    if useLocal then ShowDirectory(directory, sorting); return end
    if resultsView.localView and (terms or sorting) then ClearResults() end
    if not terms and not sorting then
        ClearResults()
        counter:SetText("")
        return
    end
    -- Do not inspect secret club data, even if a stale provider remains readable.
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        ClearResults()
        counter:SetText("Unavailable here")
        return
    end
    local source = memberList.ScrollBox:GetDataProvider()
    if (issecretvalue and issecretvalue(source)) or not source then ClearResults(); return end
    local results = {}
    local total, matches = 0, 0
    for _, row in source:Enumerate() do
        if issecretvalue and issecretvalue(row) then ClearResults(); counter:SetText("Unavailable here"); return end
        local member = row.memberInfo
        if issecretvalue and issecretvalue(member) then ClearResults(); counter:SetText("Unavailable here"); return end
        if member and not Search.CanRead(member) then ClearResults(); counter:SetText("Unavailable here"); return end
        if member and not member.professionHeaderId then
            total = total + 1
            local api = ForeverRaidRosterAPI
            if not terms or Search.Matches(member, terms, api and api.Role, api and api.Professions, api and api.Teams) then
                matches = matches + 1
                results[matches] = member
            end
        end
    end
    -- The filtered view belongs to this addon. Never install an addon-created
    -- provider in Blizzard's ScrollBox or write into native member/row tables.
    if sorting then roster:SortMembers(results) end
    resultsView.members = results
    resultsView:Show()
    resultsView:Render()
    if terms then counter:SetFormattedText("%d / %d", matches, total) else counter:SetText("") end
    resultsView.empty:SetShown(matches == 0 and clubId ~= nil and C_Club.AreMembersReady(clubId))
end

-- A custom sort also uses these rows when there is no search term. Match
-- Blizzard's offline styling without depending on the synced CGT profile.
local function displayZone(member)
    local presence = Enum.ClubMemberPresence
    if not presence or (issecretvalue and issecretvalue(member.presence)) then return member.zone or "" end
    if member.presence == presence.Offline then
        local y, m, d, h = member.lastOnlineYear, member.lastOnlineMonth, member.lastOnlineDay, member.lastOnlineHour
        if TimeUtil and TimeUtil.GetRecentTimeDate
            and not (issecretvalue and (issecretvalue(y) or issecretvalue(m) or issecretvalue(d) or issecretvalue(h)))
            and y and m and d and h then
            return TimeUtil.GetRecentTimeDate(y, m, d, h), true
        end
        return COMMUNITIES_PRESENCE_OFFLINE or "Offline", true
    end
    if member.presence == presence.OnlineMobile then return COMMUNITIES_PRESENCE_MOBILE_CHAT or "Mobile" end
    return member.zone or ""
end

local function CreateResultsView()
    local f = CreateFrame("Frame", nil, memberList)
    resultsView, addon.Results = f, f
    f.rows, f.offset = {}, 0
    function f:SortBy(column)
        if not IsSearchable() then return end
        CancelPending()
        Native:CancelPick()
        searchBox:ClearFocus()
        if selectedClubId ~= memberList:GetSelectedClubId() then OnRosterRefreshed() end
        addon.Roster:SetSort(column)
        RefreshSearch()
    end
    f:SetPoint("TOPLEFT", memberList, "TOPLEFT")
    f:SetPoint("BOTTOMRIGHT", memberList, "BOTTOMRIGHT")
    f:SetFrameLevel(memberList.ScrollBox:GetFrameLevel() + 5)
    f:EnableMouse(true); f:EnableMouseWheel(true)
    local background = f:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(); background:SetColorTexture(0.055, 0.06, 0.065, 1)
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.empty:SetPoint("CENTER"); f.empty:SetText("No matching guild members"); f.empty:Hide()
    f.scroll = CreateFrame("Slider", "GuildLookupResultsScrollBar", f, "UIPanelScrollBarTemplate")
    f.scroll:SetPoint("TOPRIGHT", -2, -16); f.scroll:SetPoint("BOTTOMRIGHT", -2, 16)
    f.scroll:SetValueStep(1); f.scroll:SetObeyStepOnDrag(true)
    function f:Render()
        local hovered = Native.owner
        Native:CancelPick()
        if not self.members then return end
        if not self.localView and C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then ClearResults(); return end
        local count = #self.members
        local visible = math.max(1, math.min(#self.rows, math.floor(self:GetHeight() / 24)))
        self.offset = math.max(0, math.min(self.offset, math.max(0, count - visible)))
        self.settingScroll = true
        self.scroll:SetMinMaxValues(0, math.max(0, count - visible)); self.scroll:SetValue(self.offset)
        self.scroll:SetShown(count > visible); self.settingScroll = nil
        for i, row in ipairs(self.rows) do
            local member = i <= visible and self.members[self.offset + i] or nil
            if member and not Search.CanRead(member) then ClearResults(); return end
            row.member = member
            row:SetShown(member ~= nil)
            if member then
                row.cells[1]:SetText(member.level or "")
                row.cells[2]:SetText("")
                row.cells[3]:SetText(member.name or "")
                local zone, offline = displayZone(member)
                row.cells[4]:SetText(zone)
                row.cells[5]:SetText(member.guildRank or "")
                row.cells[6]:SetText(member.memberNote or "")
                local info = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
                local coords = info and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info.classFile]
                row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
                row.icon:SetShown(coords ~= nil)
                if coords then row.icon:SetTexCoord(unpack(coords)) end
                local color = info and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.classFile]
                if row.offline ~= offline then
                    row.offline = offline
                    local c = offline and 0.5 or 1
                    for _, cell in ipairs(row.cells) do cell:SetTextColor(c, c, c) end
                end
                if not offline then
                    row.cells[3]:SetTextColor(color and color.r or 1, color and color.g or 0.82, color and color.b or 0)
                end
                if ForeverRaidRosterAPI then ForeverRaidRosterAPI.DecorateResult(row, member.name, self.localView) end
            end
        end
        -- Avoid preparing a distant native row just because a header was
        -- clicked. A sorted, unfiltered list prepares on mouseover.
        local target = hovered and hovered:IsVisible() and hovered.member and hovered or (terms and self.rows[1])
        if not self.localView and target and target.member then Native:Prepare(target, target.member, ClickInset()) end
    end
    f.scroll:SetScript("OnValueChanged", function(_, value)
        if not f.settingScroll then f.offset = math.floor(value + 0.5); f:Render() end
    end)
    f:SetScript("OnMouseWheel", function(_, delta) f.offset = f.offset - delta * 3; f:Render() end)
    f:SetScript("OnSizeChanged", function() f:Render() end)
    for i = 1, 32 do
        local row = CreateFrame("Button", nil, f)
        f.rows[i] = row
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 24); row:SetPoint("TOPRIGHT", -22, -(i - 1) * 24); row:SetHeight(24)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints(); stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.025 or 0.055)
        row.cells = {}
        local x = 4
        for col, width in ipairs({40, 45, 100, 100, 85, 0}) do
            local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.cells[col] = text
            text:SetPoint("LEFT", x, 0); text:SetJustifyH("LEFT"); text:SetWordWrap(false)
            if width > 0 then text:SetWidth(width - 6) else text:SetPoint("RIGHT", -4, 0) end
            x = x + width
        end
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 47, 0)
        row:SetScript("OnClick", function(_, button)
            local member = row.member
            if not member or not Search.CanRead(member) then return end
            if f.localView then
                searchBox:SetText(button == "RightButton" and "" or member.name)
                return
            end
            if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
            Native:FallbackClick(row, member, ClickInset())
        end)
        row:SetScript("OnEnter", function()
            local member = row.member
            if not member or not Search.CanRead(member) then return end
            if f.localView then
                local api = ForeverRaidRosterAPI
                local _, teams = api.Teams(member.name)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:AddLine(member.name)
                GameTooltip:AddLine(({"Tank","Healer","DPS"})[api.Role(member.name)] or "Role unset", 1,1,1)
                if teams and teams ~= "" then GameTooltip:AddLine(teams,1,1,1,true) end
                local professions = api.Professions(member.name)
                if professions ~= "" then GameTooltip:AddLine(professions,1,1,1,true) end
                GameTooltip:AddLine("Saved roster / last known status",0.7,0.8,1)
                GameTooltip:AddLine("Click to isolate. Right-click to clear. Use Live roster for member actions.",1,1,1,true)
                GameTooltip:Show()
                return
            end
            if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
            Native:Prepare(row, member, ClickInset())
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:AddLine(member.name or "")
            GameTooltip:AddLine(member.guildRank or "", 1, 1, 1)
            GameTooltip:AddLine(member.memberNote or "", 1, 1, 1)
            GameTooltip:AddLine("Click the name for Blizzard's member panel; right-click for its menu.", 1, 1, 1)
            GameTooltip:Show()
        end)
        row.guildLookupWheel = function(delta) f.offset = f.offset - delta * 3; f:Render() end
        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        row:Hide()
    end
    f:Hide()
end

local registeredBridge
local function ConnectRosterBridge()
    local api = ForeverRaidRosterAPI
    if api and api ~= registeredBridge then
        registeredBridge = api
        api.Listen(function()
            if memberList:IsVisible() and (terms or directoryButton:IsShown()
                or (addon.Roster and (addon.Roster.sortColumn or addon.Roster.unavailable))) then OnRosterRefreshed() end
        end)
    end
end

local function CreateControls()
    controls = CreateFrame("Frame", nil, memberList)
    controls:SetSize(345, 26)
    controls:SetPoint("BOTTOMRIGHT", memberList, "TOPRIGHT", 0, 29)
    controls:Hide()

    searchBox = CreateFrame("EditBox", nil, controls, "InputBoxTemplate")
    searchBox:SetSize(240, 24)
    searchBox:SetPoint("LEFT", controls, "LEFT", 6, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(120)
    searchBox:SetTextInsets(5, 25, 0, 0)

    searchBox.Hint = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchBox.Hint:SetPoint("LEFT", searchBox, "LEFT", 5, 0)
    searchBox.Hint:SetText("Search guild...")

    searchBox.Clear = CreateFrame("Button", nil, searchBox)
    searchBox.Clear:SetSize(22, 22)
    searchBox.Clear:SetPoint("RIGHT", searchBox, "RIGHT", -1, 0)
    searchBox.Clear:SetNormalFontObject("GameFontNormal")
    searchBox.Clear:SetHighlightFontObject("GameFontHighlight")
    searchBox.Clear:SetText("x")
    searchBox.Clear:Hide()
    searchBox.Clear:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:SetFocus()
    end)

    counter = controls:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    counter:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
    counter:SetPoint("RIGHT", controls, "RIGHT", 0, 0)
    counter:SetJustifyH("RIGHT")
    directoryButton = CreateFrame("Button", nil, controls, "UIPanelButtonTemplate")
    directoryButton:SetSize(94,22); directoryButton:SetPoint("RIGHT",controls,"RIGHT",0,0)
    directoryButton:Hide()
    directoryButton:SetScript("OnClick", function()
        local useLocal = not resultsView.localView
        ResetSearch()
        directoryChoice = useLocal
        RefreshSearch()
    end)

    emptyMessage = resultsView.empty

    searchBox:SetScript("OnTextChanged", OnTextChanged)
    searchBox:SetScript("OnEnterPressed", function()
        CancelPending()
        Native:CancelPick()
        RefreshSearch()
        searchBox:ClearFocus()
    end)
    searchBox:SetScript("OnEscapePressed", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
    end)
    searchBox:SetScript("OnEnter", function()
        GameTooltip:SetOwner(searchBox, "ANCHOR_TOP")
        GameTooltip:AddLine("Cool Guild Tools / Guild Search")
        GameTooltip:AddLine("Search name, class, zone, rank, level or public note.", 1, 1, 1)
        GameTooltip:AddLine("Use several words to narrow results, e.g. mage 60.", 1, 1, 1)
        GameTooltip:AddLine("Shared roles: heal, healer, tank, DPS. Professions are searchable too.", 1, 1, 1)
        GameTooltip:AddLine("Find members without a raid team using unassigned, no team or available.", 1, 1, 1)
        GameTooltip:AddLine("Use Show Offline Members to include offline players.", 1, 1, 1)
        GameTooltip:Show()
    end)
    searchBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    controls:HookScript("OnHide", function() GameTooltip:Hide() end)
end

local function Install()
    if installed or not CommunitiesFrame or not CommunitiesFrame.MemberList then
        return
    end
    memberList = CommunitiesFrame.MemberList
    if type(memberList.RefreshListDisplay) ~= "function" or not memberList.ScrollBox then
        return
    end
    installed = true
    Native:Install(memberList)
    CreateResultsView()
    CreateControls()
    ConnectRosterBridge()
    local bridgeLoader = CreateFrame("Frame")
    bridgeLoader:RegisterEvent("ADDON_LOADED")
    bridgeLoader:SetScript("OnEvent", function()
        ConnectRosterBridge()
        if registeredBridge then bridgeLoader:UnregisterAllEvents(); bridgeLoader:SetScript("OnEvent", nil) end
    end)
    hooksecurefunc(memberList, "RefreshListDisplay", OnRosterRefreshed)
    if memberList.SortByColumnIndex then
        -- Blizzard passes keepDirection for roster updates. Only a new
        -- header click should take over from a custom sort.
        hooksecurefunc(memberList, "SortByColumnIndex", function(_, _, keepDirection)
            if not keepDirection then ClearSort() end
        end)
    end
    local securityEvents = CreateFrame("Frame", nil, memberList)
    for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED"}) do
        securityEvents:RegisterEvent(event)
    end
    securityEvents:SetScript("OnEvent", function()
        if memberList:IsVisible() then OnRosterRefreshed() end
    end)
    memberList:HookScript("OnShow", OnRosterRefreshed)
    memberList:HookScript("OnHide", function()
        ResetSearch()
        selectedClubId = nil
        controls:Hide()
    end)
    local dropdown = CommunitiesFrame.GuildMemberListDropdown
    if dropdown then
        dropdown:HookScript("OnShow", LayoutControls)
        dropdown:HookScript("OnHide", LayoutControls)
    end
    memberList:HookScript("OnSizeChanged", LayoutControls)
    loader:UnregisterAllEvents()
    loader:SetScript("OnEvent", nil)
    if memberList:IsVisible() then OnRosterRefreshed() end
end

loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", Install)
Install()
