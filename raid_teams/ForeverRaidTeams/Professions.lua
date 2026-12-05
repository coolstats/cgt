local _, addon = ...
local C, M = addon.Core, addon.Model
local P = {rows = {}, offset = 0, offline = true, filter = 0}
addon.Professions = P
local skillFields = {4, 6, 7, 8, 9}
local emptyProfile = {0, 0, 0, 0, 0, 0, 0, 0, 0}
local function text(parent, value, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetText(value); f:SetJustifyH("LEFT"); f:SetWordWrap(false)
    return f
end
local function fill(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(r, g, b, a)
    return t
end
local function button(parent, title, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22); b:SetText(title)
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end)
    return b
end
local function number(parent)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(48, 22); e:SetAutoFocus(false); e:SetMaxLetters(3); e:SetNumeric(true)
    e:SetScript("OnEscapePressed", function() e:ClearFocus() end)
    e:SetScript("OnEnterPressed", function() e:ClearFocus() end)
    return e
end
local function selected(r, id)
    if id == 0 then return true end
    if not r then return false end
    if id == 185 then return r[7] > 0 end
    if id == 129 then return r[8] > 0 end
    if id == 356 then return r[9] > 0 end
    return r[3] == id or r[5] == id
end
local function profession(r, index, editable)
    local p = M.professionByID[r[index]]
    return p and (p.name .. (r[index + 1] > 0 and (" " .. r[index + 1]) or ""))
        or (editable and "|cff66dd88+|r" or "|cff888888+|r")
end
function P:QueueRefresh()
    if not self.active or self.timer then return end
    self.timer = C_Timer.NewTimer(0.06, function() self.timer = nil; self:Refresh() end)
end
function P:Layout()
    if not self.panel then return end
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 12, -94)
    self.body:SetPoint("BOTTOMRIGHT", -32, self.draft and 172 or 30)
    local width = self.panel:GetWidth() - 44
    self.search:SetWidth(math.max(140, math.min(215, self.panel:GetWidth() - 340)))
    self.count:SetWidth(220); self.status:SetWidth(math.max(100, self.panel:GetWidth() - 260))
    local column = (self.panel:GetWidth() - 48) / 2
    for i, d in ipairs(self.primary) do
        d:ClearAllPoints(); d:SetPoint("TOPLEFT", 10 + (i - 1) * column, -33)
        d:SetWidth(math.max(120, math.min(175, column - 60)))
    end
    self.visible = math.max(1, math.min(#self.rows, math.floor((self.panel:GetHeight() - (self.draft and 266 or 124)) / 28)))
    for i, row in ipairs(self.rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -(i - 1) * 28)
        row:SetSize(width, 27)
        for col, cell in ipairs(row.cells) do
            local iconWidth = (col == 2 or col == 3) and 20 or 0
            cell:ClearAllPoints(); cell:SetPoint("LEFT", 8 + (col - 1) * width / 4 + iconWidth, 0)
            cell:SetWidth(width / 4 - 12 - iconWidth)
        end
        for col, icon in ipairs(row.icons) do icon:ClearAllPoints(); icon:SetPoint("LEFT", 8 + col * width / 4, 0) end
    end
    for i, header in ipairs(self.headers) do
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", 20 + (i - 1) * width / 4, -78)
    end
end
function P:Refresh()
    if not self.active or not self.panel or not self.panel:IsVisible() then return end
    self:Layout()
    local q = self.search:GetText():lower():match("^%s*(.-)%s*$")
    local matches, withoutProfessions, known = {}, {}, 0
    for _, member in ipairs(C.ordered) do
        local r = C.db and C.db.professions[member.guid]
        local summary = r and M.ProfessionText(r)
        if summary and summary ~= "" then known = known + 1 end
        if r or M.CanSetRole(C.me, member.guid) then
            if (self.offline or member.online) and selected(r, self.filter)
                and ((self.focusGuid and member.guid == self.focusGuid)
                    or (not self.focusGuid and (q == "" or (member.name .. " " .. (summary or "")):lower():find(q, 1, true)))) then
                local group = summary and summary ~= "" and matches or withoutProfessions
                group[#group + 1] = member
            end
        end
    end
    -- C.ordered is already alphabetical. Keep that order within each group
    -- while placing populated profiles ahead of missing or cleared profiles.
    for _, member in ipairs(withoutProfessions) do matches[#matches + 1] = member end
    self.matches = matches
    self.offset = math.max(0, math.min(self.offset, math.max(0, #matches - self.visible)))
    self.setting = true
    self.scroll:SetMinMaxValues(0, math.max(0, #matches - self.visible)); self.scroll:SetValue(self.offset)
    self.scroll:SetShown(#matches > self.visible); self.setting = false
    for i, row in ipairs(self.rows) do
        local member = i <= self.visible and matches[self.offset + i] or nil
        row.member = member; row:SetShown(member ~= nil)
        row.selection:SetShown(member ~= nil and member.guid == self.focusGuid)
        if member then
            local r = C.db.professions[member.guid] or emptyProfile
            local editable = M.CanSetRole(C.me, member.guid)
            row.cells[1]:SetText(member.name)
            local info = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
            local color = info and RAID_CLASS_COLORS[info.classFile]
            row.cells[1]:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
            local first, second = M.ProfessionOrder(r)
            row.cells[2]:SetText(profession(r, first, editable)); row.cells[3]:SetText(profession(r, second, editable))
            for col, icon in ipairs(row.icons) do
                local prof = M.professionByID[r[col == 1 and first or second]]
                icon:SetShown(prof ~= nil); if prof then icon:SetTexture(prof.icon) end
            end
            local days = math.floor(math.max(0, C:WallTime() - r[2]) / 86400)
            row.cells[4]:SetText((member.online and "Online" or "Offline") .. " / "
                .. (r[2] == 0 and "Not shared" or (days == 0 and "today" or days .. "d ago")))
        end
    end
    self.count:SetText(#matches .. " shown / " .. known .. " shared profiles")
    self.empty:SetShown(#matches == 0)
    self.editButton:SetEnabled(C.me ~= nil and C.db ~= nil)
end
function P:Edit(name)
    if not C.me or not C.db or not self.panel then return end
    local member = C.me
    if name then member = C:Resolve(name) end
    if not member or not M.CanSetRole(C.me, member.guid) then return end
    if not self.active then self:Open() end
    if not self.active then return end
    member = C:Resolve(member.name)
    if not member or not M.CanSetRole(C.me, member.guid) then return end
    -- A player shortcut must land on that exact member immediately, regardless
    -- of the directory's previous query, scroll position or profession filter.
    self.filter, self.offset, self.offline = 0, 0, true
    self.professionFilter:SetDefaultText("All professions"); self.offlineButton:SetChecked(true)
    self.search:SetText(member.name); self.search:ClearFocus()
    self.focusGuid = member.guid
    if self.timer then self.timer:Cancel(); self.timer = nil end
    local r = C.db.professions[member.guid] or emptyProfile
    self.editName, self.editGuid = member.name, member.guid
    self.editorTitle:SetText(member.name .. " / professions (skill 0 = unknown, max 300)")
    self.draft = {unpack(r, 1, 9)}
    if M.ProfessionOrder(r) == 5 then
        self.draft[3], self.draft[4], self.draft[5], self.draft[6] = r[5], r[6], r[3], r[4]
    end
    for i, dropdown in ipairs(self.primary) do
        local id = self.draft[i * 2 + 1]
        dropdown:SetDefaultText(M.professionByID[id] and M.professionByID[id].name or "None")
    end
    for i, e in ipairs(self.skills) do
        local rank = self.draft[skillFields[i]]
        e:SetText(rank > 0 and tostring(rank) or "")
    end
    self.editor:Show(); self:Refresh()
end
function P:CloseEditor()
    self.draft, self.editName, self.editGuid = nil, nil, nil
    if not self.editor then return end
    for _, e in ipairs(self.skills) do e:SetText(""); e:ClearFocus() end
    self.editorTitle:SetText("Professions")
    self.editor:Hide()
end
function P:Save()
    if not self.draft then return end
    local member = C:Resolve(self.editName)
    if not member or member.guid ~= self.editGuid then self.status:SetText("Guild member changed; reopen the editor"); return end
    local s = {}; for i, e in ipairs(self.skills) do s[i] = e:GetText() == "" and 0 or tonumber(e:GetText()) end
    local p1, p2 = self.draft[3], self.draft[5]
    local ok, why = C:SetProfessions(p1, p1 == 0 and 0 or s[1], p2, p2 == 0 and 0 or s[2], s[3], s[4], s[5], self.editName)
    if not ok then self.status:SetText(why); return end
    self:CloseEditor(); self.status:SetText("Professions saved / sharing with guild addon users"); self:Refresh()
    if addon.AutoProfessions and C.me and member.guid == C.me.guid and p1 == 0 and p2 == 0 then
        addon.AutoProfessions:Queue(0.25, true)
    end
end
function P:DetectMine()
    local detector, guid = addon.AutoProfessions, C.me and C.me.guid
    if not detector then self.status:SetText("Restart WoW once to load profession detection"); return end
    self.status:SetText("Reading your profession skills...")
    detector:Request(function(status, success)
        if not self.active then return end
        if success and guid and self.editGuid == guid and C.me and C.me.guid == guid then self:Edit() end
        self.status:SetText(success and "Your professions are up to date / shared with guild" or status)
        self:Refresh()
    end)
end
function P:Close()
    if not self.panel then return end
    local mode, club = self.nativeMode, self.nativeClub
    self.active, self.nativeMode, self.nativeClub = false, nil, nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self:CloseEditor()
    self.matches, self.focusGuid, self.offset, self.filter = nil, nil, 0, 0
    self.search:SetText(""); self.search:ClearFocus(); self.professionFilter:SetDefaultText("All professions")
    for _, row in ipairs(self.rows) do
        row.member = nil; row.selection:Hide(); row:Hide()
        for _, cell in ipairs(row.cells) do cell:SetText("") end
    end
    self.panel:Hide(); self.tab:SetChecked(false)
    local frame = CommunitiesFrame
    if mode and frame:GetDisplayMode() == mode and frame:GetSelectedClubId() == club then
        for key, name in pairs({ChatTab = "CHAT", RosterTab = "ROSTER", GuildInfoTab = "GUILD_INFO", GuildBenefitsTab = "GUILD_BENEFITS",
            GuildPreferredPlaySettingsTab = "GUILD_PREFERRED_PLAY_SETTINGS"}) do
            if frame[key] then frame[key]:SetChecked(mode == COMMUNITIES_FRAME_DISPLAY_MODES[name]) end
        end
    end
end
function P:Tabs()
    if not self.tab then return end
    local frame = CommunitiesFrame
    local guild = C_Club.GetGuildClubId()
    local valid = guild and frame:GetSelectedClubId() == guild and addon.UI.tab:IsShown()
    if self.active and (not valid or frame:GetDisplayMode() ~= self.nativeMode) then self:Close() end
    self.tab:SetShown(not not valid); self.tab:SetChecked(self.active or false)
    self.tab:ClearAllPoints(); self.tab:SetPoint("TOPLEFT", addon.UI.tab, "BOTTOMLEFT", 0, -20)
    if self.active then
        addon.UI.RaisePanel(self)
        for _, key in ipairs({"ChatTab", "RosterTab", "GuildInfoTab", "GuildBenefitsTab", "GuildPreferredPlaySettingsTab"}) do
            if frame[key] then frame[key]:SetChecked(false) end
        end
    end
end
function P:Open()
    local frame = CommunitiesFrame
    local guild = C_Club.GetGuildClubId()
    if not guild or frame:GetSelectedClubId() ~= guild then return end
    if addon.UI.active then addon.UI:CloseTeams() end
    C:RefreshGuild()
    self.active, self.nativeMode, self.nativeClub = true, frame:GetDisplayMode(), guild
    addon.UI.RaisePanel(self); self.panel:Show(); self:Tabs(); self:Refresh()
    if C.sync then C.sync:Hello(true) end
    if addon.AutoProfessions then addon.AutoProfessions:Queue(0.25, true) end
end
function P:Install()
    if self.panel or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    addon.UI:Install()
    if not addon.UI.tab then return end
    local frame = CommunitiesFrame
    local p = CreateFrame("Frame", nil, frame, "BackdropTemplate"); self.panel = p
    p:Hide(); p:SetFrameStrata("HIGH")
    p:SetPoint("TOPLEFT", frame.CommunitiesList, "TOPRIGHT", 18, -8)
    p:SetPoint("BOTTOMRIGHT", frame.Inset or frame, "BOTTOMRIGHT", frame.Inset and 1 or -5, frame.Inset and 0 or 26)
    p:EnableMouse(true); p:EnableMouseWheel(true); p:SetScript("OnMouseWheel", function() end)
    p:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10})
    p:SetBackdropColor(0.055, 0.06, 0.07, 1); p:SetBackdropBorderColor(0.32, 0.29, 0.22)
    fill(p, 0.055, 0.06, 0.07, 1)
    text(p, "Professions", "GameFontNormalLarge"):SetPoint("TOPLEFT", 14, -12)
    self.editButton = button(p, "My professions", 125, function() self:Edit() end); self.editButton:SetPoint("TOPRIGHT", -94, -9)
    self.detectButton = button(p, "Detect mine", 100, function() self:DetectMine() end)
    self.detectButton:SetPoint("TOPRIGHT", -230, -9)
    button(p, "Sync", 70, function() if C.sync then C.sync:Hello(true) end end):SetPoint("TOPRIGHT", -14, -9)
    self.search = CreateFrame("EditBox", nil, p, "SearchBoxTemplate")
    self.search:SetSize(215, 22); self.search:SetPoint("TOPLEFT", 14, -43); self.search:SetAutoFocus(false)
    self.search:SetMaxLetters(96); self.search:HookScript("OnTextChanged", function()
        self.focusGuid, self.offset = nil, 0; self:QueueRefresh()
    end)
    self.search:SetScript("OnEscapePressed", function() self.search:SetText(""); self.search:ClearFocus() end)
    self.search:SetScript("OnEnterPressed", function() self.search:ClearFocus(); self:Refresh() end)
    self.professionFilter = CreateFrame("DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    self.professionFilter:SetSize(170, 24); self.professionFilter:SetPoint("LEFT", self.search, "RIGHT", 12, 0)
    self.professionFilter:SetDefaultText("All professions")
    self.professionFilter:SetupMenu(function(_, root)
        local function add(id, title)
            root:CreateRadio(title, function(value) return self.filter == value end, function(value)
                self.filter, self.offset = value, 0; self.professionFilter:SetDefaultText(title); self:Refresh()
            end, id)
        end
        add(0, "All professions"); for _, prof in ipairs(M.professions) do add(prof[1], prof[2]) end
    end)
    self.offlineButton = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    self.offlineButton:SetPoint("LEFT", self.professionFilter, "RIGHT", 10, 0); self.offlineButton:SetChecked(true)
    self.offlineButton.Text:SetText("Show offline")
    self.offlineButton:SetScript("OnClick", function() self.offline = self.offlineButton:GetChecked(); self.offset = 0; self:Refresh() end)
    self.headers = {}
    for _, title in ipairs({"Guild member", "Primary profession", "Primary profession", "Status / updated"}) do self.headers[#self.headers + 1] = text(p, title, "GameFontNormalSmall") end
    self.body = CreateFrame("Frame", nil, p); self.body:SetClipsChildren(true)
    self.empty = text(self.body, "No matching shared profiles. Use My professions to add yours.", "GameFontDisableSmall"); self.empty:SetPoint("CENTER")
    for i = 1, 16 do
        local row = CreateFrame("Button", nil, self.body); self.rows[i] = row
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function() if row.member then self:Edit(row.member.name) end end)
        fill(row, 1, 1, 1, i % 2 == 0 and 0.025 or 0.055)
        row.selection = fill(row, 1, 0.8, 0.35, 0.12, "BORDER"); row.selection:Hide()
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight"); row.cells = {}
        row.icons = {}
        for col = 1, 2 do row.icons[col] = row:CreateTexture(nil, "ARTWORK"); row.icons[col]:SetSize(16, 16) end
        for col = 1, 4 do row.cells[col] = text(row, "") end
        row:SetScript("OnEnter", function()
            if not row.member then return end
            local r = C:ProfessionFor(row.member.name)
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:AddLine(row.member.name)
            GameTooltip:AddLine(r and M.ProfessionText(r) or "No professions shared", 1, 1, 1, true)
            if r then GameTooltip:AddLine("Last updated " .. date("%Y-%m-%d %H:%M", r[2]), 0.7, 0.7, 0.7) end
            if M.CanSetRole(C.me, row.member.guid) then GameTooltip:AddLine("Click to edit professions", 0.4, 0.87, 0.53) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    self.scroll = CreateFrame("Slider", "ForeverProfessionsScrollBar", p, "UIPanelScrollBarTemplate")
    self.scroll:SetPoint("TOPRIGHT", -10, -110); self.scroll:SetPoint("BOTTOMLEFT", self.body, "BOTTOMRIGHT", 12, 16)
    self.scroll:SetValueStep(1); self.scroll:SetObeyStepOnDrag(true)
    self.scroll:SetScript("OnValueChanged", function(_, value) if not self.setting then self.offset = math.floor(value + 0.5); self:Refresh() end end)
    self.body:EnableMouseWheel(true); self.body:SetScript("OnMouseWheel", function(_, delta) self.offset = self.offset - delta * 3; self:Refresh() end)
    self.count = text(p, "", "GameFontDisableSmall"); self.count:SetPoint("BOTTOMLEFT", 14, 12)
    self.status = text(p, "Click a profile to edit / officers can edit everyone", "GameFontDisableSmall")
    self.status:SetPoint("BOTTOMRIGHT", -14, 12)
    self.editor = CreateFrame("Frame", nil, p); self.editor:SetPoint("BOTTOMLEFT", 14, 32); self.editor:SetPoint("BOTTOMRIGHT", -14, 32); self.editor:SetHeight(130)
    fill(self.editor, 0.09, 0.10, 0.11, 1)
    self.editorTitle = text(self.editor, "Professions", "GameFontNormal")
    self.editorTitle:SetPoint("TOPLEFT", 10, -8); self.editorTitle:SetPoint("RIGHT", -10, 0)
    self.primary, self.skills = {}, {}
    for i = 1, 2 do
        local index, skillIndex = i * 2 + 1, i
        local d = CreateFrame("DropdownButton", nil, self.editor, "WowStyle1DropdownTemplate"); self.primary[i] = d
        d:SetSize(175, 24); d:SetPoint("TOPLEFT", 10 + (i - 1) * 242, -33)
        d:SetupMenu(function(_, root)
            local function add(id, title)
                root:CreateRadio(title, function(value) return self.draft and self.draft[index] == value end, function(value)
                    if self.draft then self.draft[index] = value; d:SetDefaultText(title); if value == 0 then self.skills[skillIndex]:SetText("") end end
                end, id)
            end
            add(0, "None"); for j = 1, 9 do add(M.professions[j][1], M.professions[j][2]) end
        end)
        self.skills[i] = number(self.editor); self.skills[i]:SetPoint("LEFT", d, "RIGHT", 6, 0)
    end
    for i, name in ipairs({"Cooking", "First Aid", "Fishing"}) do
        local t = text(self.editor, name); t:SetPoint("TOPLEFT", 10 + (i - 1) * 160, -74)
        self.skills[i + 2] = number(self.editor); self.skills[i + 2]:SetPoint("LEFT", t, "RIGHT", 8, 0)
    end
    button(self.editor, "Save", 75, function() self:Save() end):SetPoint("BOTTOMRIGHT", -92, 8)
    button(self.editor, "Cancel", 75, function() self:CloseEditor(); self:Refresh() end):SetPoint("BOTTOMRIGHT", -10, 8)
    self.editor:Hide()
    self.tab = CreateFrame("CheckButton", nil, frame, "CommunitiesFrameTabTemplate")
    self.tab:SetSize(frame.RosterTab:GetSize()); self.tab.tooltip = "Professions"
    self.tab.iconTexture = "Interface\\Icons\\Trade_Alchemy"; self.tab.Icon:SetTexture(self.tab.iconTexture)
    self.tab:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self:Open() end)
    hooksecurefunc(addon.UI, "RefreshTabs", function() self:Tabs() end)
    for _, key in ipairs({"ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab"}) do
        frame[key]:HookScript("OnClick", function() self:Close(); self:Tabs() end)
    end
    p:SetScript("OnSizeChanged", function() self:Layout(); self:QueueRefresh() end)
    p:SetScript("OnHide", function() if self.active then self:Close() end; GameTooltip:Hide() end)
    self:Layout(); self:Tabs()
end
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    P:Install()
    if P.panel then loader:UnregisterAllEvents(); loader:SetScript("OnEvent", nil) end
end)
P:Install()
