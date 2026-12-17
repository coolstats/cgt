local _, addon = ...
local C, M = addon.Core, addon.Model
local R = {widgets = {}, spare = {}, widgetCount = 0}
addon.Roster = R
local atlases = {"roleicon-tiny-tank", "roleicon-tiny-healer", "roleicon-tiny-dps"}
local names = {"Unset", "Tank", "Healer", "DPS"}
-- Both views share the same pitch. Blizzard overlaps adjacent header borders by 2.
local TEAM_WIDTH = 46
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function nativeParked()
    return GuildLookupNativeAPI and GuildLookupNativeAPI.IsNativeParked and GuildLookupNativeAPI.IsNativeParked()
end
local function restricted()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end
function R:Whisper(name, draft)
    if restricted() or not safe(name) then return false end
    local member = C:Resolve(name)
    if not member and not C:IsGuestAssigned(name) then return false end
    local target = member and member.name or C:Canonical(name)
    if not target or target == "" or not M.CleanText(target, 96) then return false end
    local sendTell = ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    local compose = ChatFrameUtil and ChatFrameUtil.SendTellWithMessage or ChatFrame_SendTellWithMessage
    if draft and type(compose) == "function" then
        if pcall(compose, target, draft) then return true end
    end
    if type(sendTell) ~= "function" then
        if addon.UI then addon.UI:Message("Whisper chat is unavailable") end
        return false
    end
    if addon.UI and addon.UI.browser then addon.UI.browser.search:ClearFocus() end
    -- Open Blizzard's whisper composer. The player types and sends the message.
    local ok = pcall(sendTell, target)
    if not ok and addon.UI then addon.UI:Message("Could not open whisper chat") end
    return ok
end
function R:AppendMenu(root, name)
    local member = C:Resolve(name)
    if not member and not C:IsGuestAssigned(name) then return false end
    root:CreateButton("Whisper", function() self:Whisper(name) end)
    local editable = member and M.CanSetRole(C.me, member.guid) or (not member and C:CanEdit())
    if editable then
        local submenu = root:CreateButton("Raid role")
        for role = 0, 3 do
            local choice = role
            local title = (atlases[role] and CreateAtlasMarkup(atlases[role], 16, 16) .. " " or "") .. names[role + 1]
            submenu:CreateRadio(title, function() return C:RoleFor(name) == choice end, function() C:SetRole(name, choice) end)
        end
        if member then root:CreateButton("Edit professions", function()
            if addon.Professions then addon.Professions:Edit(name) end
        end) end
    end
    return editable
end
function R:Menu(owner, name, extra)
    if restricted() or (not C:Resolve(name) and not C:IsGuestAssigned(name)) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(name)
        if not self:AppendMenu(root, name) then root:CreateTitle("Only officers can change another player's role") end
        if extra then extra(root) end
    end)
end
function R:MakeWidget()
    if not self.poolRoot then
        self.poolRoot = CreateFrame("Frame", nil, UIParent)
        self.poolRoot:SetSize(1, 1); self.poolRoot:Hide()
    end
    local w = {frame = CreateFrame("Frame", nil, self.poolRoot)}
    self.widgetCount = self.widgetCount + 1
    w.frame:Hide()
    w.role = CreateFrame("Button", nil, w.frame)
    w.role:SetSize(20, 20); w.role:SetPoint("LEFT", w.frame, "LEFT", 50, 0)
    w.role:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    w.icon = w.role:CreateTexture(nil, "ARTWORK"); w.icon:SetAllPoints()
    w.unset = w.role:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    w.unset:SetText("+"); w.unset:SetPoint("CENTER")
    w.spec = w.frame:CreateTexture(nil, "OVERLAY")
    w.spec:Hide()
    w.prof = CreateFrame("Button", nil, w.frame)
    -- The native header chain centres Prof. at row x=105 (including its
    -- overlapping borders). Centre the whole icon pair on that same axis.
    w.prof:SetSize(44, 20); w.prof:SetPoint("CENTER", w.frame, "LEFT", 105, 0); w.prof:EnableMouse(true)
    w.prof:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    w.team = w.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    w.team:SetPoint("CENTER", w.frame, "LEFT", 130 + TEAM_WIDTH / 2, 0)
    w.team:SetWidth(TEAM_WIDTH); w.team:SetJustifyH("CENTER"); w.team:SetWordWrap(false)
    w.prof:SetScript("OnClick", function()
        if not restricted() and w.name and addon.Professions then addon.Professions:Edit(w.name) end
    end)
    w.prof.icons, w.prof.ids = {}, {}
    for i = 1, 2 do
        local icon = w.prof:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18); icon:SetPoint("CENTER", w.prof, "CENTER", (i - 1) * 22 - 11, 0); icon:Hide()
        w.prof.icons[i] = icon
    end
    w.prof.empty = w.prof:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    w.prof.empty:SetText("+"); w.prof.empty:SetPoint("CENTER")
    w.prof.add = w.prof:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    w.prof.add:SetText("+"); w.prof.add:Hide()
    w.prof:SetScript("OnEnter", function()
        if not w.name then return end
        local r = C:ProfessionFor(w.name) or (w.guid and C.db and C.db.professions[w.guid])
        GameTooltip:SetOwner(w.prof, "ANCHOR_RIGHT"); GameTooltip:AddLine(w.name .. " / Professions")
        local any = false
        if r then
            local first, second = M.ProfessionOrder(r)
            for pass = 1, 2 do
                local i = pass == 1 and first or second
                local p = M.professionByID[r[i]]
                if p then
                    any = true
                    GameTooltip:AddLine(p.name .. (r[i + 1] > 0 and (" / " .. r[i + 1]) or " / skill not shared"), 1, 1, 1)
                end
            end
            GameTooltip:AddLine("Last updated " .. date("%Y-%m-%d %H:%M", r[2]), 0.7, 0.7, 0.7)
        end
        if not any then GameTooltip:AddLine("No primary professions shared", 0.7, 0.7, 0.7) end
        if M.CanSetRole(C.me, w.guid) then GameTooltip:AddLine("Click to edit professions", 0.4, 0.87, 0.53)
        else GameTooltip:AddLine("Only this player and officers can edit", 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    w.prof:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.role:SetScript("OnClick", function() if w.name then self:Menu(w.role, w.name) end end)
    w.role:SetScript("OnEnter", function()
        if not w.name then return end
        GameTooltip:SetOwner(w.role, "ANCHOR_RIGHT")
        GameTooltip:AddLine(w.name .. " / " .. names[C:RoleFor(w.name) + 1])
        local _, teams = C:TeamsFor(w.name)
        if teams ~= "" then GameTooltip:AddLine(teams, 1, 0.82, 0, true) end
        GameTooltip:AddLine(M.CanSetRole(C.me, (C:Resolve(w.name) or {}).guid)
            and "Right-click to set shared role" or "Officers manage this role", 1, 1, 1)
        GameTooltip:Show()
    end)
    w.role:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w
end
function R:PreparePool()
    while self.widgetCount < 32 do self.spare[#self.spare + 1] = self:MakeWidget() end
    if not self.warmTextures then
        self.warmTextures = {}
        for i, atlas in ipairs(atlases) do
            local texture = self.poolRoot:CreateTexture(nil, "ARTWORK")
            texture:SetAtlas(atlas); self.warmTextures[i] = texture
        end
    end
end
function R:Widget(row)
    local w = self.widgets[row]
    if w then return w end
    w = table.remove(self.spare) or self:MakeWidget()
    self.widgets[row] = w
    w.frame:SetParent(row); w.frame:SetAllPoints(row)
    w.frame:SetFrameLevel(row:GetFrameLevel() + 1)
    row:HookScript("OnHide", function()
        if row.GetMemberInfo and self:Context() then
            -- Keep numeric/icon/layout state ready while the parent is hidden.
            -- Drop the only per-player interaction target immediately.
            w.name, w.guid = nil, nil
        else self:Clear(row) end
    end)
    if row.GetMemberInfo then
        row:HookScript("OnShow", function() self:Row(row) end)
        for _, method in ipairs({"Init", "RefreshExpandedColumns"}) do
            if type(row[method]) == "function" then hooksecurefunc(row, method, function() self:Row(row) end) end
        end
    end
    return w
end
function R:Clear(row)
    local w = self.widgets[row]
    if not w then return end
    w.name, w.guid, w.roleValue, w.asset = nil, nil, nil, nil
    w.team:SetText("")
    w.frame:Hide(); w.role:Hide(); w.spec:Hide(); w.prof:Hide()
    w.prof.ids[1], w.prof.ids[2] = nil, nil
    for _, icon in ipairs(w.prof.icons) do icon:Hide() end
    if w.adjusted then
        w.adjusted = nil
        row.Class:ClearAllPoints(); row.Class:SetPoint("LEFT", row.Level, "RIGHT", 8, 0)
        row.Class:SetAlpha(1)
    end
end
function R:Fill(row, name, cachedRole, cachedProfession)
    local w = self:Widget(row)
    w.name = name
    local member = C:Resolve(name)
    w.guid = member and member.guid
    local editable = member and M.CanSetRole(C.me, member.guid)
    local red, green = editable and 0.4 or 0.53, editable and 0.87 or 0.53
    w.unset:SetTextColor(red, green, 0.53)
    w.prof.empty:SetTextColor(red, green, 0.53)
    w.prof.add:SetTextColor(red, green, 0.53)
    local tags, _, colored = C:TeamsFor(name)
    if tags ~= "" then
        w.team:SetText(colored); w.team:SetTextColor(0.76, 0.8, 0.84)
    else
        w.team:SetText(C.db and "-" or ""); w.team:SetTextColor(0.5, 0.5, 0.5)
    end
    local role = cachedRole ~= nil and cachedRole or C:RoleFor(name)
    if role ~= w.roleValue then
        w.roleValue = role
        w.unset:SetText("+")
        w.icon:SetShown(role > 0); w.unset:SetShown(role == 0)
        if role > 0 then w.icon:SetAtlas(atlases[role]) end
    end
    local r, any = cachedProfession or C:ProfessionFor(name), false
    local first, second = M.ProfessionOrder(r)
    for i, icon in ipairs(w.prof.icons) do
        local id = r and r[i == 1 and first or second] or 0
        local p = M.professionByID[id]
        if p then
            any = true
            if w.prof.ids[i] ~= id then icon:SetTexture(p.icon) end
        end
        w.prof.ids[i] = id; icon:SetShown(p ~= nil)
    end
    w.prof.empty:SetShown(not any)
    local missing = not M.professionByID[w.prof.ids[1]] and 1 or (not M.professionByID[w.prof.ids[2]] and 2 or nil)
    w.prof.add:SetShown(any and missing ~= nil)
    if any and missing then
        w.prof.add:ClearAllPoints(); w.prof.add:SetPoint("CENTER", w.prof.icons[missing], "CENTER", 0, 0)
    end
    w.prof:Show(); w.role:Show(); w.frame:Show()
    return w
end
function R:Context()
    local list = self.list
    local guild = C_Club.GetGuildClubId()
    return list and list.expandedDisplay and guild ~= nil
        and list:GetSelectedClubId() == guild and not list:IsDisplayingProfessions()
        and not list.extraGuildColumnIndex
end
function R:Eligible() return self:Context() and self.list:IsVisible() end
function R:LayoutRow(row, w)
    if not w.adjusted then
        w.adjusted = true
        row.Class:ClearAllPoints(); row.Class:SetPoint("LEFT", row.Level, "RIGHT", 100 + TEAM_WIDTH, 0)
        w.spec:SetAllPoints(row.Class)
    end
end
function R:Unavailable(row, w)
    self.unavailable = true
    w.name, w.guid, w.roleValue, w.asset = nil, nil, nil, nil
    w.team:SetText("")
    w.icon:Hide(); w.spec:Hide(); w.prof:Hide(); w.unset:SetText("?"); w.unset:Show()
    w.role:Show(); w.frame:Show()
    row.Class:SetAlpha(1)
end
function R:Row(row)
    if nativeParked() then self:Clear(row); return end
    if not self:Context() or not row.GetMemberInfo or not row.Class then self:Clear(row); return end
    local w = self:Widget(row)
    self:LayoutRow(row, w)
    if not C.db or restricted() then self:Unavailable(row, w); return end
    local member = row:GetMemberInfo()
    if not safe(member) or (type(member) == "table" and canaccesstable and not canaccesstable(member)) then
        self:Unavailable(row, w); return
    end
    if type(member) ~= "table" then self.unavailable = true; w.name, w.guid = nil, nil; w.frame:Hide(); return end
    local name = member.name
    if not safe(name) or type(name) ~= "string" then self:Unavailable(row, w); return end
    local guid = member.guid
    local cached = safe(guid) and type(guid) == "string" and C.db.roles[guid]
    local profession = safe(guid) and type(guid) == "string" and C.db.professions[guid]
    self:Fill(row, name, cached and cached[3], profession)
    w.guid = safe(guid) and type(guid) == "string" and guid or nil
    local class, spec = C:SpecFor(name)
    local asset = M.SpecIcon(class, spec)
    if asset ~= w.asset then
        w.asset = asset
        if asset then w.spec:SetTexture(asset); w.spec:SetTexCoord(0, 1, 0, 1) end
        w.spec:SetShown(asset ~= nil)
        row.Class:SetAlpha(asset and 0 or 1)
    end
end
function R:Headers()
    if not self.list then return end
    local pool = self.list.ColumnDisplay.columnHeaders
    local level, class
    if pool then
        for header in pool:EnumerateActive() do
            if header:GetID() == 1 then level = header elseif header:GetID() == 2 then class = header end
        end
    end
    local show = self:Context() and level ~= nil and class ~= nil
    self.roleHeader:SetShown(show)
    self.professionHeader:SetShown(show)
    self.teamHeader:SetShown(show)
    if show then
        local _, roleAnchor = self.roleHeader:GetPoint(1)
        if roleAnchor ~= level then
            self.roleHeader:ClearAllPoints(); self.roleHeader:SetPoint("BOTTOMLEFT", level, "BOTTOMRIGHT", -2, 0)
        end
        local _, professionAnchor = self.professionHeader:GetPoint(1)
        if professionAnchor ~= self.roleHeader then
            self.professionHeader:ClearAllPoints(); self.professionHeader:SetPoint("BOTTOMLEFT", self.roleHeader, "BOTTOMRIGHT", -2, 0)
        end
        local _, teamAnchor = self.teamHeader:GetPoint(1)
        if teamAnchor ~= self.professionHeader then
            self.teamHeader:ClearAllPoints(); self.teamHeader:SetPoint("BOTTOMLEFT", self.professionHeader, "BOTTOMRIGHT", -2, 0)
        end
        local _, classAnchor = class:GetPoint(1)
        if classAnchor ~= self.teamHeader then
            class:ClearAllPoints(); class:SetPoint("BOTTOMLEFT", self.teamHeader, "BOTTOMRIGHT", -2, 0)
        end
        self.headerClass, self.headerLevel = class, level
    elseif self.headerClass then
        local _, relative = self.headerClass:GetPoint(1)
        if relative == self.teamHeader then
            self.headerClass:ClearAllPoints()
            self.headerClass:SetPoint("BOTTOMLEFT", self.headerLevel, "BOTTOMRIGHT", -2, 0)
        end
        self.headerClass, self.headerLevel = nil, nil
    end
end
function R:Refresh()
    if not self.list then return end
    if not self:Context() or not self.roleHeader:IsShown() then self:Headers() end
    if not self.list:IsVisible() then return end
    self.unavailable = false
    self.list.ScrollBox:ForEachFrame(function(row) self:Row(row) end)
end
function R:QueueRefresh(attempt)
    if self.refreshTimer or not self.list:IsVisible() then return end
    attempt = attempt or 0
    self.refreshTimer = C_Timer.NewTimer(attempt == 0 and 0 or 0.05, function()
        self.refreshTimer = nil
        if not self.list:IsVisible() then return end
        self:Refresh()
        if C.listeners then for callback in pairs(C.listeners) do callback() end end
        -- Restriction events can precede enforcement and native row updates.
        -- Retry only a short transition; never poll an idle or restricted UI.
        if self.unavailable and not restricted() and attempt < 2 then self:QueueRefresh(attempt + 1) end
    end)
end
function R:Install()
    if self.list or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    self.list = CommunitiesFrame.MemberList
    self.roleHeader = CreateFrame("Button", nil, self.list, "ColumnDisplayButtonNoScriptsTemplate")
    self.roleHeader:SetWidth(44); self.roleHeader:SetText("Role"); self.roleHeader:EnableMouse(false)
    local function centeredHeader(title, width)
        local header = CreateFrame("Button", nil, self.list, "ColumnDisplayButtonNoScriptsTemplate")
        header:SetWidth(width); header:SetText(title)
        local label = header:GetFontString()
        label:ClearAllPoints()
        label:SetPoint("LEFT", header, "LEFT", 4, 0)
        label:SetPoint("RIGHT", header, "RIGHT", -4, 0)
        label:SetJustifyH("CENTER")
        return header
    end
    self.professionHeader = centeredHeader("Prof.", 52)
    self.teamHeader = centeredHeader("Team", TEAM_WIDTH + 2)
    self.teamHeader:SetScript("OnEnter", function()
        GameTooltip:SetOwner(self.teamHeader, "ANCHOR_TOP"); GameTooltip:AddLine("Raid teams")
        GameTooltip:AddLine("Hover a role for full team names. Search 'no team' to find unassigned members.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.teamHeader:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.professionHeader:SetScript("OnEnter", function()
        GameTooltip:SetOwner(self.professionHeader, "ANCHOR_TOP"); GameTooltip:AddLine("Primary professions")
        GameTooltip:AddLine("Hover for profession names and skills; click to edit when permitted.", 1, 1, 1); GameTooltip:Show()
    end)
    self.professionHeader:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if self.list.ColumnDisplay.LayoutColumns then
        hooksecurefunc(self.list.ColumnDisplay, "LayoutColumns", function() self:Headers() end)
    end
    hooksecurefunc(self.list, "RefreshLayout", function() self:Headers(); self:Refresh() end)
    hooksecurefunc(self.list, "RefreshListDisplay", function() self:Refresh() end)
    self.stateEvents = CreateFrame("Frame")
    self.stateEvents:SetScript("OnEvent", function() self:Headers(); self:Refresh(); self:QueueRefresh() end)
    local function onShow()
        for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
            "ADDON_RESTRICTION_STATE_CHANGED", "ENCOUNTER_START", "ENCOUNTER_END", "GUILD_ROSTER_UPDATE"}) do self.stateEvents:RegisterEvent(event) end
        self:Headers(); self:Refresh(); self:QueueRefresh()
    end
    self.list:HookScript("OnShow", onShow)
    self.list:HookScript("OnHide", function()
        self:Headers()
        self.stateEvents:UnregisterAllEvents()
        if self.refreshTimer then self.refreshTimer:Cancel(); self.refreshTimer = nil end
        self.unavailable = nil
        for row, w in pairs(self.widgets) do
            if row.GetMemberInfo and self:Context() then w.name, w.guid = nil, nil else self:Clear(row) end
        end
    end)
    if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
        ScrollUtil.AddAcquiredFrameCallback(self.list.ScrollBox, function(_, row)
            if not nativeParked() then self:Widget(row) end
        end, self)
    end
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(self.list.ScrollBox, function(_, row) self:Row(row) end, self)
    end
    self.list.ScrollBox:ForEachFrame(function(row) if row.GetMemberInfo then self:Widget(row) end end)
    if self.list:IsVisible() then onShow() else self:Headers(); self:Refresh() end
end
ForeverRaidRosterAPI = {
    ResultClickInset = 178 + TEAM_WIDTH,
    RefreshNative = function() R:Refresh() end,
    IsTeamsOpen = function() return (addon.UI and addon.UI.active == true)
        or (addon.Professions and addon.Professions.active == true)
        or (addon.Statistics and addon.Statistics.active == true) end,
    Professions = function(name) return M.ProfessionText(C:ProfessionFor(name)) end,
    Role = function(name) return C:RoleFor(name) end,
    Teams = function(name) if C.db then return C:TeamsFor(name) end end,
    Menu = function(owner, name) R:Menu(owner, name) end,
    DecorateResult = function(row, name)
        if restricted() then R:Clear(row); return end
        local w = R:Fill(row, name)
        local x = 4 + 40 + 42 + 50 + TEAM_WIDTH + 45
        for i = 3, 6 do
            row.cells[i]:ClearAllPoints(); row.cells[i]:SetPoint("LEFT", x, 0)
            if i == 6 then row.cells[i]:SetPoint("RIGHT", -4, 0) end
            x = x + (i == 5 and 85 or 100)
        end
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", 144 + TEAM_WIDTH, 0)
        local class, spec = C:SpecFor(name)
        local asset = M.SpecIcon(class, spec)
        if asset then row.icon:SetTexture(asset); row.icon:SetTexCoord(0, 1, 0, 1) end
        w.spec:Hide()
    end,
    ClearResult = function(row) R:Clear(row) end,
    Listen = function(callback) C.listeners = C.listeners or {}; C.listeners[callback] = true end,
}
-- Keep role menus on our own controls. Blizzard's unit menus and
-- member rank dropdown must create their protected callbacks without addon
-- menu extensions or addon-supplied member contexts.
-- Warm only our own reusable controls. Blizzard loads and initializes its UI
-- from its original controls; never trigger that load from addon execution.
local loader = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED", "PLAYER_LOGIN"}) do loader:RegisterEvent(event) end
loader:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then R:PreparePool() end
    R:Install()
    if R.list then loader:UnregisterAllEvents(); loader:SetScript("OnEvent", nil) end
end)
if IsLoggedIn and IsLoggedIn() then R:PreparePool() end
R:Install()
