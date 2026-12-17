local _, addon = ...
local C, M = addon.Core, addon.Model
local S = {classID = 0, cards = {}}
addon.Statistics = S
local blue = {0.2, 0.7, 1}
local function classInfo(id)
    local info = C_CreatureInfo.GetClassInfo(id)
    local color = info and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.classFile]
    return info and info.className or ("Class " .. id), color and {color.r, color.g, color.b} or blue, info and info.classFile
end
local function entry(title, count, color, classID, spec, icon)
    return {title = title, count = count or 0, color = color or blue, classID = classID, spec = spec, icon = icon}
end
-- Aggregate current level 60 guild characters only. Profiles of former members and
-- external raid guests never enter the denominator. No new persistent cache.
function S.Build(core, filter)
    local d = {total = 0, guild = 0, online = 0, roleKnown = 0, specKnown = 0, profKnown = 0,
        reports = 0, planned = 0, classes = {}, classTotals = {}, classPopulation = 0,
        roles = {[0] = 0, 0, 0, 0}, specs = {}, professions = {}, noPrimary = 0}
    local seen = {}
    for _, member in ipairs(core.ordered or {}) do
        if member.level == 60 and member.guid and not seen[member.guid] then
            seen[member.guid] = true; d.guild = d.guild + 1
            local class = M.specs[member.classID] and member.classID or 0
            -- The class chart retains its full context while the other charts
            -- drill into one class. The online filter applies to both scopes.
            if not filter.onlineOnly or member.online then
                d.classTotals[class] = (d.classTotals[class] or 0) + 1
                if class > 0 then d.classPopulation = d.classPopulation + 1 end
            end
            if (not filter.onlineOnly or member.online) and (filter.classID == 0 or member.classID == filter.classID) then
                d.total = d.total + 1; if member.online then d.online = d.online + 1 end
                d.classes[class] = (d.classes[class] or 0) + 1
                local profile = core.db and core.db.profiles[member.name]
                if profile and profile[1] ~= class then profile = nil end
                local ledger = core.db and core.db.roles[member.guid]
                local role = core:RoleFor(member.name)
                if not ledger and role == 0 and profile then role = profile[3] end
                if role == 4 then role = 3 end
                if not M.Integer(role, 0, 3) then role = 0 end
                d.roles[role] = d.roles[role] + 1; if role > 0 then d.roleKnown = d.roleKnown + 1 end
                local spec, source = 0, nil
                if filter.offSpec then spec = core:OffSpecFor(member.name, class)
                elseif profile and M.Integer(profile[2], 1, 3) then spec, source = profile[2], "reports"
                else
                    local plannedClass, plannedSpec = core:SpecFor(member.name)
                    if plannedClass == class and M.Integer(plannedSpec, 1, 3) then spec, source = plannedSpec, "planned" end
                end
                if class > 0 and M.Integer(spec, 1, 3) then
                    local key = class * 10 + spec
                    d.specs[key] = (d.specs[key] or 0) + 1; d.specKnown = d.specKnown + 1
                    if source then d[source] = d[source] + 1 end
                end
                local p = core.db and core.db.professions[member.guid]
                if p then
                    local learned = {}
                    for _, field in ipairs({3, 5}) do
                        if M.professionByID[p[field]] and p[field + 1] >= 275 then learned[p[field]] = true end
                    end
                    if not next(learned) then d.noPrimary = d.noPrimary + 1 end
                    for field, id in pairs({[7] = 185, [8] = 129, [9] = 356}) do if p[field] >= 275 then learned[id] = true end end
                    if next(learned) then d.profKnown = d.profKnown + 1 end
                    for id in pairs(learned) do d.professions[id] = (d.professions[id] or 0) + 1 end
                end
            end
        end
    end
    return d
end
local function text(parent, title, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetText(title); t:SetJustifyH("LEFT"); t:SetWordWrap(false); return t
end
local function box(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f:SetBackdropColor(0.055, 0.075, 0.1, 1); f:SetBackdropBorderColor(0.13, 0.23, 0.31, 1); return f
end
local function percent(n, total) return total > 0 and math.floor(n / total * 100 + 0.5) or 0 end
function S:QueueRefresh()
    if not self.active or self.timer then return end
    self.timer = C_Timer.NewTimer(0.08, function() self.timer = nil; self:Refresh() end)
end
function S:SetFilter(class)
    self.classID = class or 0
    self:Refresh()
end
function S:MakeCard(title, capacity)
    local f = box(self.content); f.title = text(f, title, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.xAxis = f:CreateTexture(nil, "ARTWORK")
    f.xAxis:SetColorTexture(0.85, 0.7, 0.35, 0.25); f.xAxis:SetHeight(0.5)
    f.rows = {}
    for i = 1, capacity do
        local row = CreateFrame("Button", nil, f)
        row.bar = row:CreateTexture(nil, "BORDER"); row.bar:SetPoint("TOPLEFT"); row.bar:SetPoint("BOTTOMLEFT")
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(16, 16); row.icon:SetPoint("LEFT", 4, 0)
        row.label = text(row, ""); row.label:SetPoint("LEFT", 24, 0)
        row.value = text(row, ""); row.value:SetPoint("RIGHT", -5, 0); row.value:SetWidth(72); row.value:SetJustifyH("RIGHT")
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row:SetScript("OnEnter", function()
            if not row.entry or not self.data then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:AddLine(row.entry.title)
            local total = row.entry.total or self.data.total
            GameTooltip:AddLine(("%d / %d characters (%d%%)"):format(row.entry.count, total, percent(row.entry.count, total)), 1, 1, 1)
            if row.entry.basis then GameTooltip:AddLine(row.entry.basis, 0.6, 0.75, 0.85, true) end
            if f == self.cards[1] and row.entry.classID then
                GameTooltip:AddLine(self.classID == row.entry.classID and "Click to clear the class filter." or "Click to drill into this class.", 0.4, 0.8, 1)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function()
            if f ~= self.cards[1] or not row.entry or not row.entry.classID then return end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            self:SetFilter(self.classID == row.entry.classID and 0 or row.entry.classID)
        end)
        row:Hide(); f.rows[i] = row
    end
    self.cards[#self.cards + 1] = f
    return f
end
function S:FillCard(f, entries)
    f.count = #entries
    for i, row in ipairs(f.rows) do
        local e = entries[i]; row.entry = e; row:SetShown(e ~= nil)
        if e then
            row.label:SetText(e.short or e.title); row.value:SetText(e.count >= 1000 and (e.count / 1000 .. "k") or tostring(e.count))
            local selected = f == self.cards[1] and self.classID == e.classID
            local muted = f == self.cards[1] and self.classID ~= 0 and not selected
            row.bar:SetColorTexture(e.color[1], e.color[2], e.color[3], muted and 0.22 or (selected and 1 or 0.9))
            row.value:SetTextColor(muted and 0.45 or 1, muted and 0.5 or (selected and 0.84 or 1), muted and 0.58 or (selected and 0.3 or 1))
            row.icon:SetTexCoord(0, 1, 0, 1)
            local icon = e.icon or (e.spec and M.SpecIcon(e.classID, e.spec))
            if e.atlas then row.icon:SetAtlas(e.atlas)
            elseif icon then row.icon:SetTexture(icon)
            elseif e.classID then
                local _, _, file = classInfo(e.classID)
                row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
                local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file]
                if coords then row.icon:SetTexCoord(unpack(coords)) end
            else row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
            row.icon:SetDesaturated(muted); row.icon:SetAlpha(muted and 0.4 or 1)
        end
    end
end
function S:Refresh()
    if not self.active or not self.panel:IsVisible() then return end
    self.data = S.Build(C, self)
    local d, classes, roles, specs, professions = self.data, {}, {}, {}, {}
    for _, class in ipairs(M.classes) do
        local title, color = classInfo(class); classes[#classes + 1] = entry(title, d.classTotals[class], color, class)
        classes[#classes].total = d.classPopulation
        classes[#classes].basis = "Among level 60 guild characters with a known class."
    end
    local titles, colors = {"Tank", "Healer", "DPS"}, {{0.3, 0.65, 1}, {0.3, 0.85, 0.55}, {1, 0.45, 0.3}}
    local roleAtlases = {"roleicon-tiny-tank", "roleicon-tiny-healer", "roleicon-tiny-dps"}
    for i, title in ipairs(titles) do
        roles[i] = entry(title, d.roles[i], colors[i]); roles[i].atlas = roleAtlases[i]
        roles[i].total, roles[i].basis = d.roleKnown, "Among level 60 guild characters with a role set."
    end
    local shown = self.classID
    if not shown or shown == 0 then
        shown = M.classes[1]
        for _, id in ipairs(M.classes) do if (d.classes[id] or 0) > (d.classes[shown] or 0) then shown = id end end
    end
    self.specClassShown = shown
    local known = 0
    for spec, title in ipairs(M.specs[shown]) do
        local count = d.specs[shown * 10 + spec] or 0
        local _, color = classInfo(shown)
        specs[#specs + 1] = entry(title, count, color, shown, spec)
        known = known + count
    end
    for _, e in ipairs(specs) do e.total, e.basis = known, "Among known level 60 " .. classInfo(shown) .. " specs." end
    for _, p in ipairs(M.professions) do
        local e = entry(p[2], d.professions[p[1]], blue, nil, nil, "Interface\\Icons\\" .. p[3])
        e.total, e.basis = d.profKnown, "Among level 60 members with a reported skill of 275+. Only skills at 275+ count; members may have several."
        professions[#professions + 1] = e
    end
    self:FillCard(self.cards[1], classes)
    self:FillCard(self.cards[2], roles)
    self:FillCard(self.cards[3], specs)
    self:FillCard(self.cards[4], professions)
    self.cards[3].title:SetText("Main specs / " .. classInfo(shown))
    self:Layout()
end
function S:Layout()
    if not self.panel then return end
    local width, height = self.panel:GetWidth(), self.panel:GetHeight()
    local compact = height < 380
    local cw = (width - 36) / 2
    local top = 12
    local ch = (height - top - 20) / 2
    self.content:ClearAllPoints(); self.content:SetPoint("TOPLEFT", 12, -top); self.content:SetSize(width - 24, height - top - 12)
    for index, card in ipairs(self.cards) do
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", ((index - 1) % 2) * (cw + 12), index <= 2 and 0 or -(ch + 8))
        card:SetSize(cw, ch)
        local count = math.max(1, card.count or 1)
        local step = (cw - 16) / count
        local plotTop = 30
        local bottom = (index == 2 or index == 3) and 38 or 25
        local baseline = ch - bottom
        card.xAxis:ClearAllPoints(); card.xAxis:SetPoint("TOPLEFT", 8, -baseline); card.xAxis:SetWidth(cw - 16)
        local maxValue = 0
        for _, row in ipairs(card.rows) do if row.entry then maxValue = math.max(maxValue, row.entry.count) end end
        local plotHeight = math.max(1, baseline - plotTop - 14)
        for i, row in ipairs(card.rows) do
            local e = row.entry
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 8 + (i - 1) * step, -plotTop); row:SetSize(step, math.max(1, ch - plotTop - 3))
            local barHeight = e and maxValue > 0 and plotHeight * e.count / maxValue or 0
            local barWidth = math.max(3, math.min(36, step - 5))
            row.bar:ClearAllPoints(); row.bar:SetPoint("BOTTOM", 0, bottom - 3); row.bar:SetSize(barWidth, math.max(1, barHeight)); row.bar:SetShown(e ~= nil and e.count > 0)
            row.icon:ClearAllPoints(); row.icon:SetPoint("TOP", 0, -(baseline - plotTop + 4)); row.icon:SetSize(math.min(16, step - 2), math.min(16, step - 2))
            row.value:ClearAllPoints(); row.value:SetPoint("BOTTOM", row, "TOP", 0, -(baseline - plotTop - barHeight - 2)); row.value:SetSize(step, 12); row.value:SetJustifyH("CENTER")
            row.value:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", step < 22 and 9 or 11, "OUTLINE")
            row.label:ClearAllPoints(); row.label:SetPoint("TOP", 0, -(baseline - plotTop + 21)); row.label:SetSize(step - 2, 12); row.label:SetJustifyH("CENTER")
            row.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", compact and 9 or 10, "")
            row.label:SetShown(index == 2 or index == 3)
        end
    end
end
function S:Tabs()
    if not self.tab then return end
    local frame, guild = CommunitiesFrame, C_Club.GetGuildClubId()
    local valid = guild and frame:GetSelectedClubId() == guild and addon.UI.tab:IsShown()
    if self.active and (not valid or frame:GetDisplayMode() ~= self.nativeMode) then self:Close() end
    self.tab:SetShown(not not valid); self.tab:SetChecked(self.active or false)
    self.tab:ClearAllPoints(); self.tab:SetPoint("TOPLEFT", addon.Professions.tab, "BOTTOMLEFT", 0, -20)
    if self.active then
        addon.UI.RaisePanel(self)
        for _, name in ipairs({"ChatTab", "RosterTab", "GuildInfoTab", "GuildBenefitsTab", "GuildPreferredPlaySettingsTab"}) do if frame[name] then frame[name]:SetChecked(false) end end
    end
end
function S:Close()
    if not self.panel then return end
    local mode, club = self.nativeMode, self.nativeClub
    self.active, self.nativeMode, self.nativeClub = false, nil, nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if C.listeners then C.listeners[self.listener] = nil end
    self.data = nil; self.classID, self.specClassShown = 0, nil
    for _, card in ipairs(self.cards) do for _, row in ipairs(card.rows) do row.entry = nil; row.label:SetText(""); row.value:SetText(""); row:Hide() end end
    self.panel:Hide(); self.tab:SetChecked(false); GameTooltip:Hide()
    local frame = CommunitiesFrame
    if mode and frame:GetDisplayMode() == mode and frame:GetSelectedClubId() == club then
        for name, value in pairs({ChatTab = "CHAT", RosterTab = "ROSTER", GuildInfoTab = "GUILD_INFO", GuildBenefitsTab = "GUILD_BENEFITS", GuildPreferredPlaySettingsTab = "GUILD_PREFERRED_PLAY_SETTINGS"}) do
            if frame[name] then frame[name]:SetChecked(mode == COMMUNITIES_FRAME_DISPLAY_MODES[value]) end
        end
    end
end
function S:Open()
    local frame, guild = CommunitiesFrame, C_Club.GetGuildClubId()
    if not guild or frame:GetSelectedClubId() ~= guild then return end
    self:CreatePanel()
    if addon.UI.active then addon.UI:CloseTeams() end
    if addon.Professions.active then addon.Professions:Close() end
    C:RefreshGuild()
    self.active, self.nativeMode, self.nativeClub = true, frame:GetDisplayMode(), guild
    C.listeners = C.listeners or {}; C.listeners[self.listener] = true
    addon.UI.RaisePanel(self); self.panel:Show(); self:Tabs(); self:Refresh()
end
function S:CreatePanel()
    if self.panel or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    addon.Professions:Install(); if not addon.Professions.tab then return end
    local frame = CommunitiesFrame
    local p = box(frame); self.panel = p; p:Hide(); p:SetFrameStrata("HIGH")
    p:SetPoint("TOPLEFT", frame.CommunitiesList, "TOPRIGHT", 18, -8)
    p:SetPoint("BOTTOMRIGHT", frame.Inset or frame, "BOTTOMRIGHT", frame.Inset and 1 or -5, frame.Inset and 0 or 26)
    local opaque = p:CreateTexture(nil, "BACKGROUND"); opaque:SetAllPoints(); opaque:SetColorTexture(0.025, 0.04, 0.06, 1)
    p:EnableMouse(true); p:EnableMouseWheel(true); p:SetScript("OnMouseWheel", function() end)
    self.content = CreateFrame("Frame", nil, p)
    self:MakeCard("Classes", 9); self:MakeCard("Raid roles", 3); self:MakeCard("Main specs", 3); self:MakeCard("Professions (275+)", 12)
    p:SetScript("OnSizeChanged", function() self:Layout() end)
    p:SetScript("OnHide", function() if self.active then self:Close() end end)
    self:Layout()
end
function S:Install()
    if self.tab or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    addon.Professions:Install(); if not addon.Professions.tab then return end
    local frame = CommunitiesFrame
    self.tab = CreateFrame("CheckButton", nil, frame, "CommunitiesFrameTabTemplate"); self.tab:SetSize(frame.RosterTab:GetSize())
    self.tab.tooltip = "Guild Statistics"; self.tab.iconTexture = "Interface\\Buttons\\WHITE8X8"; self.tab.Icon:SetTexture(self.tab.iconTexture)
    self.tab.Icon:SetVertexColor(0.025, 0.065, 0.11)
    for i = 1, 3 do
        local bar = self.tab:CreateTexture(nil, "OVERLAY"); bar:SetColorTexture(0.2, 0.55 + i * 0.1, 1, 1)
        bar:SetSize(5, 6 + i * 5); bar:SetPoint("BOTTOMLEFT", self.tab.Icon, "BOTTOMLEFT", 4 + (i - 1) * 8, 5)
    end
    self.tab:SetScript("OnClick", function() PlaySound(SOUNDKIT.GUILD_VAULT_OPEN); self:Open() end)
    self.listener = function() self:QueueRefresh() end
    hooksecurefunc(addon.UI, "RefreshTabs", function() self:Tabs() end)
    for _, name in ipairs({"ChatTab", "RosterTab", "GuildInfoTab", "GuildBenefitsTab", "GuildPreferredPlaySettingsTab"}) do frame[name]:HookScript("OnClick", function() self:Close(); self:Tabs() end) end
    self:Tabs()
end
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function() S:Install(); if S.tab then loader:UnregisterAllEvents(); loader:SetScript("OnEvent", nil) end end)
S:Install()
