local _, addon = ...
local U = addon.RaidUsage
local R, L, B = addon.RaidLeader, addon.RaidLoot, addon.Consumables
local MIN_W, MIN_H, MAX_W, MAX_H = 440, 430, 900, 900
local DEFAULT_W, DEFAULT_H = 560, 600
local function bounds(scale, usage)
    return math.max(MIN_W, math.min(usage and 1800 or MAX_W, UIParent:GetWidth() / scale - 24)), math.max(MIN_H, math.min(MAX_H, UIParent:GetHeight() / scale - 24))
end
local function text(parent, value, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetText(value); f:SetJustifyH("LEFT"); f:SetWordWrap(false); return f
end
local function fill(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(r, g, b, a); return t
end
local function backdrop(f, r, g, b)
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f:SetBackdropColor(r, g, b, 0.99); f:SetBackdropBorderColor(0.16, 0.24, 0.31, 1)
end
local function click() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
local function tooltip(button, title, detail)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_TOP"); GameTooltip:AddLine(title); GameTooltip:AddLine(detail, 1, 1, 1, true); GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function smallButton(parent, title, width, callback)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate"); b:SetSize(width, 24)
    backdrop(b, 0.09, 0.14, 0.19); b.caption = text(b, title); b.caption:SetPoint("CENTER"); b.caption:SetJustifyH("CENTER")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b:SetScript("OnClick", function() click(); callback() end); return b
end
function U:ShowEntryPrompt(zone)
    local f = self.entryPrompt
    if not f then
        f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        self.entryPrompt = f
        f:SetSize(348, 120); f:SetPoint("CENTER", UIParent, "CENTER", 0, 130)
        f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        backdrop(f, 0.035, 0.055, 0.08)
        local title = text(f, "Track raid consumables?", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -14)
        f.detail = text(f, "", "GameFontHighlight")
        f.detail:SetPoint("TOP", 0, -43); f.detail:SetWidth(324); f.detail:SetJustifyH("CENTER")
        f.start = smallButton(f, "Start tracking", 148, function() U:AnswerEntry(true) end)
        f.start:SetPoint("BOTTOMLEFT", 20, 16)
        f.start:SetBackdropColor(0.03, 0.28, 0.48, 1)
        f.skip = smallButton(f, "Not now", 148, function() U:AnswerEntry(false) end)
        f.skip:SetPoint("BOTTOMRIGHT", -20, 16)
    end
    f.detail:SetText(zone)
    f:Show()
end
local STATUS_ICONS = {
    good = "|TInterface\\RaidFrame\\ReadyCheck-Ready:16:16:0:0|t",
    bad = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:16:16:0:0|t",
    unknown = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:16:16:0:0|t",
    warning = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:16:16:0:0|t",
}
function R:CloseOverview(replacing)
    if self.overviewTimer then self.overviewTimer:Cancel(); self.overviewTimer = nil end
    self.overviewActive, self.overviewCardCount = nil, nil
    local f = self.overview
    if not f then return end
    GameTooltip:Hide()
    f:Hide(); f.title:SetText(""); f.context:SetText("")
    f.preview:SetText("")
    for _, card in ipairs(f.cards) do card.label:SetText(""); card.stats:SetText(""); card:Hide() end
    for _, detail in ipairs(f.details) do detail:SetText(""); detail:Hide() end
    if not replacing and self.frame and self.frame:IsShown() then self:Layout(); self:RefreshRows() end
end
function R:ShowOverview(title, cards, details, members)
    if not self:CanAct() or not self.frame or not self.frame:IsShown() then return end
    local relayout = not self.overviewActive
    if not self.overview then
        local f = CreateFrame("Frame", nil, self.frame, "BackdropTemplate"); self.overview = f
        f:Hide(); f:EnableMouse(true)
        backdrop(f, 0.035, 0.055, 0.075); f:SetBackdropBorderColor(0.18, 0.55, 0.75, 1)
        local line = f:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(0.2, 0.7, 1, 1); line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)
        f.title = text(f, "", "GameFontHighlightSmall"); f.title:SetPoint("TOPLEFT", 10, -8); f.title:SetTextColor(0.9, 0.96, 1)
        f.context = text(f, "", "GameFontDisableSmall"); f.context:Hide()
        f.cards, f.details = {}, {}
        for i = 1, 2 do
            local card = CreateFrame("Frame", nil, f, "BackdropTemplate"); f.cards[i] = card
            backdrop(card, 0.065, 0.095, 0.13)
            card.label = text(card, "", "GameFontHighlightSmall"); card.label:SetPoint("LEFT", 8, 0); card.label:SetTextColor(0.6, 0.77, 0.9)
            card.stats = text(card, "", "GameFontHighlightSmall")
        end
        for i = 1, 4 do
            local detail = text(f, "", "GameFontHighlightSmall"); f.details[i] = detail; detail:Hide()
        end
        f.preview = text(f, "", "GameFontDisableSmall"); f.preview:SetHeight(16)
        f.view = smallButton(f, "Hide summary", 98, function() self:CloseOverview() end); f.view:SetHeight(20); f.view:SetPoint("TOPRIGHT", -6, -4)
        f:SetScript("OnEnter", function()
            GameTooltip:SetOwner(f, "ANCHOR_RIGHT"); GameTooltip:AddLine(f.title:GetText())
            GameTooltip:AddLine(f.context:GetText(), 0.65, 0.75, 0.85, true)
            for _, detail in ipairs(f.details) do if detail:GetText() ~= "" then GameTooltip:AddLine(detail:GetText(), 1, 1, 1, true) end end
            GameTooltip:AddLine("Full player results are listed below. Click Hide summary to clear these totals.", 0.6, 0.7, 0.8, true); GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local f = self.overview
    f:SetFrameLevel(self.frame:GetFrameLevel() + 3)
    f.title:SetText(title); f.context:SetText((members.kind == "raid" and "Raid" or "Party") .. " check / " .. #members .. " of " .. members.expected .. " players / local overview")
    for i, card in ipairs(f.cards) do
        local data = cards[i]; card:SetShown(data ~= nil)
        if data then card.label:SetText(data[1]); card.stats:SetText(data[2]) end
    end
    for i, detail in ipairs(f.details) do
        detail:SetText(details[i] or ""); detail:Hide()
    end
    f.preview:SetText(details[1] or "")
    self.overviewActive, self.overviewCardCount = true, #cards
    if relayout then self:Layout() end
    self:RefreshRows()
end
local labels = {"Flask", "Food 45+", "Elixir", "Firewater", "Weapon"}
function R:ShowBuffOverview(members)
    local I, t = STATUS_ICONS, B.Summary(self.results, members.expected)
    local stats = ("%s %d ready   %s %d attention   %s %d unknown"):format(I.good, t.ready, I.bad, t.attention, I.unknown, t.unknown)
    local details = {
        ("Missing / low     Flask %d    Food %d    Elixir %d    Firewater %d"):format(
            t.flask, t.food, t.elixir, t.firewater) .. (t.weapon and ("    Weapon " .. t.weapon) or ""),
        I.warning .. " " .. t.expiring .. " buffs under 5 minutes. Hover a player for details.",
        "A dash means this check does not apply. Unknown means the effect could not be verified.",
    }
    local title = self.checkRun and (self.checkRun.public and "Checking for group report..." or "Checking privately...") or "Consumables overview"
    self:ShowOverview(title, {{"GROUP", stats}}, details, members)
end
local function panelKey(self)
    return self.view == "usage" and "usagePanel" or "panel"
end
function R:SaveLayout()
    local f = self.frame; if not f then return end
    local left, bottom, width, height = f:GetRect()
    if type(left) ~= "number" or type(bottom) ~= "number" then return end
    local scale = f:GetScale()
    L:Data()[panelKey(self)] = {width, height, scale, (left + width / 2) * f:GetEffectiveScale(), (bottom + height / 2) * f:GetEffectiveScale()}
end
function R:RestoreLayout()
    local settings, f = L:Data()[panelKey(self)] or {}, self.frame
    local usage = self.view == "usage"
    self.restoring, self.wide = true, usage
    local scale = math.max(0.65, math.min(1.5, settings[3] or 1))
    local maxWidth, maxHeight = bounds(scale, usage)
    f:SetScale(scale); f:SetResizeBounds(MIN_W, MIN_H, maxWidth, maxHeight)
    f:SetSize(math.max(MIN_W, math.min(maxWidth, settings[1] or (usage and 1080 or DEFAULT_W))),
        math.max(MIN_H, math.min(maxHeight, settings[2] or (usage and 720 or DEFAULT_H))))
    f:ClearAllPoints()
    if settings[4] and settings[5] then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", settings[4] / f:GetEffectiveScale(), settings[5] / f:GetEffectiveScale())
    else f:SetPoint("CENTER") end
    self.restoring = nil
end
function R:ScaleBy(delta)
    self:SaveLayout()
    local settings = L:Data()[panelKey(self)]
    settings[3] = math.max(0.65, math.min(1.5, math.floor(((settings[3] or 1) + delta) * 100 + 0.5) / 100))
    self:RestoreLayout(); self:Layout(); self:RefreshRows(); self:SaveLayout()
end
function R:ResetLayout()
    L:Data()[panelKey(self)] = {}; self:RestoreLayout(); self:Layout(); self:RefreshRows(); self:SaveLayout()
end
local columns = B.usageColumns
local foodNames = {[1248406]="Stamina", [1248420]="Agility", [1248421]="Intellect", [1248422]="Strength",
    [1249519]="Attack power", [1249520]="Spell damage", [1249926]="Spirit", [1249927]="Healing power",
    [24799]="Strength", [25661]="Stamina", [1225778]="Strength / Stamina", [1225779]="Agility / Stamina",
    [1225780]="Spell / Stamina", [1225782]="Mixed stats"}
local function spell(id)
    local get = C_Spell and C_Spell.GetSpellName or GetSpellInfo
    local name = get and get(id)
    if foodNames[id] then return "Well Fed - " .. foodNames[id] end
    local column = columns[B.usageCategory[id]]
    if column.variants then
        for _, variant in ipairs(column.variants) do
            if variant[1] == id then return variant[3] end
        end
    end
    return name or column.name
end
local function usageLog() return U.review or U end
local function liveReports()
    return U.active and not U.review and not U.selected
end
local function reporting(r)
    return r.member and r.member.online and r.reportAt and GetTime() - r.reportAt <= 75
end
local function usageTip(row)
    local r, log = row.usage, usageLog().selected or usageLog()
    local data = usageLog().selected and log.rows[r.guid] or r
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:AddLine(r.display)
    local specs = addon.Model.specs[r.classID]
    GameTooltip:AddLine(specs and specs[r.spec] or "Spec unknown", 1, 0.82, 0.35)
    local status = data.peer and "CGT report received" or "Local observations"
    if liveReports() then
        if r.guid == U.me then status = "Recording your own uses"
        elseif not r.member or not r.member.online then status = "Offline or no longer in group"
        elseif r.reportAt then status = "Last self-report " .. math.floor(GetTime() - r.reportAt) .. "s ago"
        else status = "Waiting for self-report / local observations only" end
    end
    GameTooltip:AddLine(status, 0.4, 0.8, 1)
    local ids = {}
    for id in pairs(data.counts) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)
        if B.usageCategory[a] == B.usageCategory[b] then return a < b end
        return B.usageCategory[a] < B.usageCategory[b]
    end)
    for _, id in ipairs(ids) do
        local elapsed = math.floor(data.last[id] - log.started)
        GameTooltip:AddLine(("|cff%s%d x %s|r   +%d:%02d"):format(columns[B.usageCategory[id]].color, data.counts[id], spell(id), math.floor(elapsed / 60), elapsed % 60))
    end
    GameTooltip:AddLine("Times show last observation. Hidden events can be missed.", 0.63, 0.7, 0.78, true)
    GameTooltip:Show()
end
local function usageKind()
    return usageLog().started and usageLog().kind or R.groupKind or "raid"
end
local function startLabel()
    return R.groupKind == "party" and "Start log" or "Start raid"
end
local function pullTitle(p)
    return p and ("%s #%d  /  %s"):format(p.name, p.attempt, p.result or "Live") or "Whole " .. usageKind()
end
-- Let Blizzard render the localized item and effect text. Keep a single
-- hover target so a late item load cannot replace a different tooltip.
local hovered
local function hideUsageTip()
    hovered = nil
    GameTooltip:Hide()
end
local function showItem(tip, columnID, count, owner, retry)
    local column = columns[columnID]
    if not column then return end
    hovered = tip
    tip.loadToken = nil
    GameTooltip:SetOwner(tip, owner and "ANCHOR_CURSOR" or "ANCHOR_TOP")
    local item = column.item
    local ok = false
    local data = owner and (usageLog().selected and usageLog().selected.rows[owner.guid] or owner)
    local counts = data and data.counts or (usageLog().selected or usageLog()).items or {}
    -- Show the actual item for a single observed variant. For a mix, use
    -- the most frequent item for the native tooltip and list all counts.
    local variantName = column.name
    if column.variants then
        local highest = -1
        for _, variant in ipairs(column.variants) do
            local n = counts[variant[1]] or 0
            if n > highest then highest, item, variantName = n, variant[2], variant[3] end
        end
    end
    -- The cheese is a visual key. Its restoration effect would misidentify meals.
    if columnID == B.foodColumn then
        local first
        for id in pairs(counts) do
            if B.usageCategory[id] == columnID and (not first or id < first) then first = id end
        end
        item = nil
        if first and GameTooltip.SetSpellByID then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, first) end
    elseif item then
        if GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, item) end
        if not ok and GameTooltip.SetHyperlink then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. item) end
    elseif GameTooltip.SetSpellByID then
        ok = pcall(GameTooltip.SetSpellByID, GameTooltip, column.spell)
    end
    if not ok then GameTooltip:AddLine(variantName) end
    if column.variants then
        GameTooltip:AddLine(column.name, 0.6, 0.85, 1, true)
        for _, variant in ipairs(column.variants) do
            local n = counts[variant[1]]
            if n or (not count and #column.variants <= 10) then
                GameTooltip:AddLine((n and (n .. " x ") or "") .. variant[3], 0.6, 0.9, 0.7)
            end
        end
        if not count and columnID == B.usageCategory[23063] then
            GameTooltip:AddLine("Dynamite, bombs, grenades and Crystal Charge. Sappers are counted separately.", 0.6, 0.9, 0.7, true)
        end
    end
    if columnID == B.foodColumn then
        GameTooltip:AddLine("Cheese represents all food buffs. Dishes can share the same effect.", 0.6, 0.85, 1, true)
        for id, n in pairs(counts) do
            if B.usageCategory[id] == columnID then GameTooltip:AddLine(n .. " x " .. spell(id), 0.6, 0.9, 0.7) end
        end
    elseif column.spell == 17038 then
        GameTooltip:AddLine("Includes Distilled Firewater.", 0.6, 0.85, 1)
    end
    GameTooltip:AddLine((owner and owner.display or "Group") .. "   /   " .. (count or 0) .. " observed", 0.7, 0.8, 0.9)
    GameTooltip:Show()
    if not retry and item and Item and Item.CreateFromItemID and C_Item and C_Item.IsItemDataCachedByID
        and not C_Item.IsItemDataCachedByID(item) then
        local token = {}
        tip.loadToken = token
        Item:CreateFromItemID(item):ContinueOnItemLoad(function()
            if hovered == tip and tip.loadToken == token and tip:IsVisible() and R.view == "usage" then
                showItem(tip, columnID, count, owner, true)
            end
        end)
    end
end
-- Track only the hovered row, without creating a button for every cell.
local function leaveRow(row)
    row:SetScript("OnUpdate", nil)
    row.hoverID, row.hoverData, row.hoverCount = nil, nil, nil
    if hovered == row then hideUsageTip() end
end
local function hoverRow(row)
    if not row.usage then leaveRow(row); return end
    local f, player = R.frame, row.usage
    local detail = usageLog().selected and usageLog().selected.rows[player.guid] or player
    local left = f.body:GetLeft()
    local j = left and math.floor((GetCursorPosition() / f:GetEffectiveScale() - left - f.gridLeft) / f.gridStep) + 1
    local id = j and f.itemTips[j] and f.itemTips[j].id
    local count = id and detail.totals and detail.totals[id]
    if row.hoverID == id and row.hoverData == detail and row.hoverCount == count then return end
    row.hoverID, row.hoverData, row.hoverCount = id, detail, count
    if id then showItem(row, id, count, player)
    else
        row.loadToken, hovered = nil, row
        usageTip(row)
    end
end
local usageHeaderHeight = 45
local function headerCount(parent)
    local count = text(parent, "")
    count:SetPoint("BOTTOM", 0, 3)
    count:SetJustifyH("CENTER")
    -- Thicken the digits without increasing their width in narrow columns.
    count:SetShadowOffset(0.75, 0)
    return count
end
local function setHeaderCount(label, value, color)
    if label.totalColor ~= color then
        local r = tonumber(color:sub(1, 2), 16) / 255
        local g = tonumber(color:sub(3, 4), 16) / 255
        local b = tonumber(color:sub(5, 6), 16) / 255
        label:SetTextColor(r, g, b)
        label:SetShadowColor(r, g, b, 1)
        label.totalColor = color
    end
    label:SetText(value or 0)
end
local function itemHeader(f, j)
    local tip = CreateFrame("Frame", nil, f.body); tip:EnableMouse(true)
    tip.icon = tip:CreateTexture(nil, "ARTWORK"); tip.icon:SetSize(23, 23); tip.icon:SetPoint("TOP", 0, -4)
    tip.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    tip.total = headerCount(tip)
    tip.line = f.body:CreateTexture(nil, "BACKGROUND"); tip.line:SetColorTexture(0.28, 0.40, 0.52, 0.20)
    tip.line:SetPoint("TOPLEFT", tip, "TOPLEFT"); tip.line:SetWidth(1)
    tip:SetScript("OnEnter", function() showItem(tip, tip.id, tip.count) end)
    tip:SetScript("OnLeave", hideUsageTip)
    tip:SetScript("OnHide", function() if hovered == tip then hideUsageTip() end end)
    f.itemTips[j] = tip
    return tip
end
local function usageList()
    local list, totals = {}, {}
    for id, count in pairs((usageLog().selected or usageLog()).items or {}) do
        local index = B.usageCategory[id]
        totals[index] = (totals[index] or 0) + count
    end
    for i, column in ipairs(columns) do
        if totals[i] or (not U.usedOnly and not column.extra) then list[#list + 1] = i end
    end
    return list, totals
end
-- The client's Latin fonts can render Greek sigma as an empty rectangle.
local function sumHeader(parent)
    local header = CreateFrame("Frame", nil, parent)
    header:SetSize(36, usageHeaderHeight)
    header.band = header:CreateTexture(nil, "BACKGROUND")
    header.band:SetPoint("BOTTOMLEFT")
    header.band:SetHeight(16)
    header.band:SetColorTexture(0.25, 0.64, 0.92, 0.16)
    local function stroke(x, y, w, h)
        local t = header:CreateTexture(nil, "ARTWORK")
        t:SetPoint("TOPLEFT", x, -y - 4); t:SetSize(w, h)
        t:SetColorTexture(1, 0.82, 0.24, 1)
    end
    stroke(12, 2, 12, 2); stroke(12, 16, 12, 2)
    stroke(22, 4, 2, 2); stroke(22, 14, 2, 2)
    for i = 0, 5 do
        stroke(12 + i, 4 + i, 3, 1)
        stroke(12 + i, 15 - i, 3, 1)
    end
    return header
end
local function usageLayout(f, width, bodyWidth)
    f.pullMenu:SetWidth(width - 248)
    local left = math.max(142, math.min(190, math.floor(bodyWidth * 0.16)))
    local cell = math.min(48, math.floor((bodyWidth - left) / math.max(1, f.gridSize)))
    f.gridLeft, f.gridStep = left, cell
    local iconSize = math.min(25, cell - 3)
    for j = 1, f.gridSize do
        local tip = f.itemTips[j] or itemHeader(f, j)
        tip:ClearAllPoints(); tip:SetPoint("TOPLEFT", left + (j - 1) * cell, 0); tip:SetSize(cell, usageHeaderHeight)
        tip.icon:SetSize(iconSize, iconSize)
        tip.line:SetHeight(f:GetHeight() - 230)
    end
    f.columns[1]:SetText(usageKind() == "party" and "PLAYER" or "RAIDER"); f.columns[1]:SetWidth(left - 44)
    f.totalTitle:ClearAllPoints(); f.totalTitle:SetPoint("TOPLEFT", f.body, "TOPLEFT", left - 37, 0)
    f.totalTitle.band:SetWidth(37 + cell * f.gridSize)
end
local function usageSummary(f)
    local log, results, peers, online = usageLog().selected or usageLog(), {}, 0, 0
    local list, totals = usageList()
    if f.gridSize ~= #list then R:Layout(#list) end
    for _, row in ipairs(usageLog().rows) do
        if not usageLog().selected or log.rows[row.guid] then
            results[#results + 1] = row
            if liveReports() then
                if row.member and row.member.online and row.guid ~= U.me then
                    online = online + 1
                    if reporting(row) then peers = peers + 1 end
                end
            elseif (usageLog().selected and log.rows[row.guid] or row).peer then peers = peers + 1 end
        end
    end
    local duration = log.started and math.floor((log.ended or GetTime()) - log.started) or 0
    local state = usageLog().selected and (log.result or "LIVE") or U.review and "HISTORY"
        or U.active and "|cff58e5a0LIVE|r" or U.ended and "|cff8bcaffENDED|r" or "IDLE"
    f.history:SetDefaultText(U.review and U.review.label or "Session history")
    f.session.caption:SetText(U.review and (U.active and "Back to live" or "Back to latest")
        or U.active and (U.kind == "party" and "End log" or "End raid") or startLabel())
    f.session:SetEnabled(U.review ~= nil or U.active or R:CanAct())
    if U.active and not U.review then backdrop(f.session, 0.35, 0.09, 0.10) else backdrop(f.session, 0.04, 0.26, 0.20) end
    f.mode.caption:SetText(U.usedOnly and "Show all" or "Used only")
    f.mode:SetEnabled(U.usedOnly or next(totals) ~= nil)
    f.pullMenu:SetDefaultText(pullTitle(usageLog().selected))
    local reports = liveReports() and (peers .. "/" .. online .. " reporting") or (peers .. " CGT")
    f.summary:SetText(not U.review and U.error or log.started and ("%s  %d:%02d   |cff73cfef%d uses|r   %s"):format(state, math.floor(duration/60), duration%60, log.total, reports)
        or (select(2, R:CanAct()) or "Choose " .. startLabel() .. " to record."))
    setHeaderCount(f.totalCount, log.total, "ffd34d")
    for j, tip in ipairs(f.itemTips) do
        local id = list[j]
        if hovered == tip and tip.id ~= id then hideUsageTip() end
        tip:SetShown(id ~= nil); tip.line:SetShown(id ~= nil)
        if id then
            local column = columns[id]
            if tip.id ~= id then
                local icon = id == B.foodColumn and "Interface\\Icons\\INV_Misc_Food_01"
                    or column.item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(column.item)
                icon = icon or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(column.spell))
                tip.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                if column.item and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(column.item) end
            end
            tip.count = totals[id]
            tip.icon:SetAlpha(tip.count and 1 or 0.72)
            setHeaderCount(tip.total, tip.count, tip.count and column.color or "546474")
        end
        tip.id = id
    end
    return results
end
local function usageRow(row, r, f)
    local detail = usageLog().selected and usageLog().selected.rows[r.guid] or r
    local counts = detail.totals or {}
    local sum = 0
    for _, count in pairs(counts) do sum = sum + count end
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
    local tint = color and color.colorStr or "ffdce5ee"
    local marker = detail.peer and "|cff55ccff+|r " or ""
    if liveReports() and r.member and r.member.online and r.guid ~= U.me then
        marker = reporting(r) and "|cff55ccff+|r " or "|cffffbc4b?|r "
    end
    local icon = addon.Model.SpecIcon(r.classID, r.spec)
    local coords = not icon and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[r.class]
    row.icon:SetTexture(icon or (coords and "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes") or "Interface\\Icons\\INV_Misc_QuestionMark")
    if coords then row.icon:SetTexCoord(unpack(coords)) else row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    row.icon:Show()
    row.marker:SetText(marker)
    row.name:SetText("|c" .. ((U.review or r.member) and tint or "ff778390") .. r.display .. "|r")
    row.first:SetText(sum > 0 and ("|cffffffff" .. sum .. "|r") or "|cff5464740|r")
    for j = 1, f.gridSize do
        local id = f.itemTips[j].id
        local count = counts[id]
        row.cells[j]:SetText(count and ("|cff" .. columns[id].color .. count .. "|r") or "")
    end
end
function R:Layout(columnCount)
    local f = self.frame; if not f or not f.body or self.restoring then return end
    if self.view == "usage" then
        f.gridSize = columnCount or #usageList()
        -- Keep a legible minimum per item, even on narrow screens. Only the
        -- usage tab changes size and scale as uncommon items are added.
        local minimum = math.max(MIN_W, 238 + f.gridSize * 21)
        local scale = math.min(f:GetScale(), UIParent:GetWidth() / (minimum + 24))
        local maximum, height = bounds(scale, true)
        self.restoring = true
        f:SetScale(scale); f:SetResizeBounds(minimum, MIN_H, math.max(minimum, maximum), height)
        if f:GetWidth() < minimum then f:SetWidth(minimum) end
        self.restoring = nil
    end
    local width, height, loot = f:GetWidth(), f:GetHeight(), self.view == "loot"
    for i, key in ipairs({"checks", "cooldowns", "usage", "loot"}) do
        local tab = f.tabs[key]
        local w = (width - 50) / 4
        tab:ClearAllPoints(); tab:SetPoint("TOPLEFT", 16 + (i - 1) * (w + 6), -76); tab:SetWidth(w)
    end
    local usage = self.view == "usage"
    for _, control in ipairs(f.usageControls) do control:SetShown(usage) end
    if not usage then for _, tip in ipairs(f.itemTips) do tip:Hide(); tip.line:Hide() end end
    local tileWidth = (width - 46) / 2
    for i, button in ipairs(self.buttons) do
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", 16 + (i - 1) % 2 * (tileWidth + 14), -112 - math.floor((i - 1) / 2) * 54)
        button:SetSize(tileWidth, 46); button.caption:SetWidth(tileWidth - 57); button.detail:SetWidth(tileWidth - 57); button:SetShown(not loot and not usage)
    end
    local inline = not loot and not usage and self.overviewActive
    local overviewHeight = 0
    if self.overview then
        local overview = self.overview
        overview:SetShown(not not inline)
        if inline then
            local compact = height < 500
            overviewHeight = (compact and 26 or 52) + (self.overviewCardCount or 1) * (compact and 24 or 26)
            overview:ClearAllPoints(); overview:SetPoint("TOPLEFT", 16, -222); overview:SetSize(width - 32, overviewHeight)
            overview.title:SetWidth(width - 164)
            for i, card in ipairs(overview.cards) do
                card:ClearAllPoints(); card:SetPoint("TOPLEFT", 6, -(compact and 26 or 28) - (i - 1) * (compact and 24 or 26)); card:SetSize(width - 44, compact and 22 or 24)
                local labelWidth = 54
                card.label:SetWidth(labelWidth); card.stats:ClearAllPoints(); card.stats:SetPoint("LEFT", labelWidth + 16, 0); card.stats:SetWidth(width - labelWidth - 68)
            end
            overview.preview:ClearAllPoints(); overview.preview:SetPoint("BOTTOMLEFT", 10, 7); overview.preview:SetWidth(width - 52); overview.preview:SetShown(not compact)
        end
    end
    f.status:ClearAllPoints(); f.status:SetPoint("TOPLEFT", 18, -224); f.status:SetSize(width - 36, 28); f.status:SetShown(not loot and not usage and not inline)
    f.search:SetShown(loot); f.clear:SetShown(loot); f.lootHint:SetShown(loot)
    f.search:SetWidth(width - 172)
    f.summary:ClearAllPoints(); f.summary:SetPoint("TOPLEFT", 18, (loot or usage) and -157 or -262); f.summary:SetWidth(width - (usage and 234 or 36))
    f.summary:SetShown(not inline)
    local top = (loot or usage) and 186 or (inline and (222 + overviewHeight + 10) or 294)
    local bodyWidth = width - 48
    f.body:ClearAllPoints(); f.body:SetPoint("TOPLEFT", 16, -top); f.body:SetPoint("BOTTOMRIGHT", -32, 42)
    local compactEmpty = height - top - 42 < 150
    f.empty:SetHeight(compactEmpty and 60 or 90); f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER", 0, compactEmpty and -10 or -4)
    f.empty.icon:SetShown(not compactEmpty)
    f.empty.title:ClearAllPoints(); f.empty.title:SetPoint("TOP", 0, compactEmpty and 0 or -36)
    f.empty.detail:ClearAllPoints(); f.empty.detail:SetPoint("TOP", 0, compactEmpty and -22 or -58)
    local rowHeight, head = usage and 22 or 26, usage and 46 or 28
    self.visible = math.max(1, math.min(#self.rows, math.floor((height - top - 42 - head) / rowHeight)))
    local second, third = math.floor(bodyWidth * (loot and 0.50 or 0.47)), math.floor(bodyWidth * 0.75)
    local buffs = not loot
    local cellWidth = math.floor(bodyWidth * 0.14)
    local fields = B.CheckFields(self.results)
    if buffs then second = bodyWidth - cellWidth * #fields end
    local titles = loot and {"ITEM", "RECIPIENT", "CET / SOURCE"} or {"PLAYER"}
    for i, header in ipairs(f.columns) do
        header:ClearAllPoints()
        header:SetShown(i == 1 or (not usage and (i <= 3 or (buffs and i <= #fields + 1))))
        if buffs and i > 1 then
            header:SetText(i == 5 and cellWidth < 65 and "AP" or labels[i - 1])
            header:SetPoint("TOPLEFT", f.body, "TOPLEFT", second + (i - 2) * cellWidth, -10)
            header:SetWidth(cellWidth); header:SetJustifyH("CENTER")
        elseif i <= 3 then
            header:SetText(titles[i]); header:SetPoint("TOPLEFT", f.body, "TOPLEFT", ({10, second, third})[i], -10)
            header:SetWidth(({second - 12, third - second, bodyWidth - third})[i]); header:SetJustifyH("LEFT")
        end
    end
    if usage then
        usageLayout(f, width, bodyWidth)
        second, cellWidth = f.gridLeft, f.gridStep
    end
    for i, row in ipairs(self.rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", f.body, "TOPLEFT", 3, -head - (i - 1) * rowHeight); row:SetSize(bodyWidth - 6, rowHeight - 1)
        local iconSize = usage and 17 or 20
        row.icon:SetSize(iconSize, iconSize)
        row.marker:SetShown(usage)
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", usage and 15 or 5, 0)
        row.name:ClearAllPoints(); row.name:SetPoint("LEFT", usage and 36 or loot and 32 or 8, 0); row.name:SetWidth(second - (usage and 78 or loot and 42 or 18))
        row.first:ClearAllPoints(); row.first:SetPoint("LEFT", second - (usage and 40 or 3), 0)
        row.first:SetWidth(usage and 36 or third - second - 10); row.first:SetJustifyH(usage and "CENTER" or "LEFT")
        row.second:ClearAllPoints(); row.second:SetPoint("LEFT", third - 3, 0); row.second:SetWidth(bodyWidth - third - 10)
        row.first:SetShown(usage or loot); row.second:SetShown(loot)
        local limit = usage and f.gridSize or #fields
        if usage and i <= self.visible then
            for j = #row.cells + 1, limit do
                local cell = text(row, ""); cell:SetJustifyH("CENTER"); row.cells[j] = cell
            end
        end
        for j, cell in ipairs(row.cells) do
            cell:SetShown(buffs and j <= limit)
            if buffs and j <= limit then
                cell:ClearAllPoints(); cell:SetPoint("LEFT", second + (j - 1) * cellWidth - 3, 0)
                cell:SetWidth(cellWidth)
            end
        end
    end
    f.scroll:ClearAllPoints(); f.scroll:SetPoint("TOPRIGHT", -11, -top - 42); f.scroll:SetPoint("BOTTOMRIGHT", -11, 57)
    f.scaleText:SetText(math.floor(f:GetScale() * 100 + 0.5) .. "%")
end
function R:SetView(view)
    if view == "cooldowns" then return addon.RaidCooldownBar:Open() end
    if view ~= "usage" then U.review = nil end
    local resize = (view == "usage") ~= (self.view == "usage")
    if resize then self:SaveLayout() end
    if hovered then hideUsageTip() end
    self.view, self.offset, self.matches = view, 0, nil
    if resize then self:RestoreLayout() end
    self.frame.confirm:Hide(); self:Layout(); self:RefreshRows()
end
function R:QueueLootRefresh()
    if self.lootTimer or not self.frame or not self.frame:IsShown() or self.view ~= "loot" then return end
    self.lootTimer = C_Timer.NewTimer(0.06, function() self.lootTimer = nil; self:RefreshRows() end)
end
local function name(value) return value:match("^(.-)%-") or value end
local timeLeft = B.TimeLeft
local function buffLabel(r, key)
    local state, left = B.State(r, key), r[key .. "Left"]
    if state == "skip" then return "|cff687989-|r" end
    if state == "unknown" then return STATUS_ICONS.unknown end
    if state == "missing" then return STATUS_ICONS.bad end
    if state == "low" then return "|cffff985dLow|r" end
    if state == "warning" then return STATUS_ICONS.warning .. " |cffffc568" .. timeLeft(left) .. "|r" end
    if key == "flask" then return STATUS_ICONS.good .. " " .. (left and timeLeft(left) or "?") end
    return STATUS_ICONS.good
end
local function buffTooltip(row, r)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(r.display or r.name)
    if r.reported then GameTooltip:AddLine("CGT consumable report received", 0.45, 0.85, 0.7) end
    if r.reason then GameTooltip:AddLine(r.reason, 0.7, 0.76, 0.82) end
    for i, key in ipairs(B.CheckFields(R.results)) do
        local state, left = r[key], r[key .. "Left"]
        local info = r[key .. "Info"] or (state == "skip" and "Not required" or state == "missing" and "Missing" or "Unknown")
        if key == "weapon" and not r.weaponInfo then info = "No coating report (CGT 0.9.44+ required)" end
        if key == "elixir" and state == "missing" and r.elixirInfo then info = "No match / " .. info end
        if left and B.State(r, key) ~= "warning" and key ~= "flask" and key ~= "elixir" then info = info .. " / " .. timeLeft(left) end
        GameTooltip:AddLine(buffLabel(r, key) .. "  " .. labels[i] .. "  |cffe0ebf5" .. info .. "|r", 0.6, 0.8, 1, true)
    end
    GameTooltip:AddLine("Any raid-tier elixir qualifies, including mixed buffs.", 0.8, 0.8, 0.8, true)
    if r.firewater ~= "skip" then GameTooltip:AddLine("Attack power / Winterfall or Distilled Firewater, or Juju Might", 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
end
function R:RefreshRows()
    if not self.frame or not self.frame:IsShown() then return end
    local f, loot, results = self.frame, self.view == "loot", self.results or {}
    local usage = self.view == "usage"
    if usage then
        results = usageSummary(f)
    elseif loot then
        results = {}
        local query, rows = f.search:GetText():lower():match("^%s*(.-)%s*$"), L:Data().loot
        for i = #rows, 1, -1 do
            local r = rows[i]
            if query == "" or (r[2] .. " " .. r[3] .. " " .. r[5] .. " " .. r[6]):lower():find(query, 1, true) then results[#results + 1] = r end
        end
        self.matches = results
        local received = 0; for _, r in ipairs(rows) do if r[3] ~= "" then received = received + 1 end end
        f.summary:SetText(("%d shown   /   %d received   /   %d unassigned"):format(#results, received, #rows - received))
    else
        local totals = B.Summary(results, self.buffMembers and self.buffMembers.expected or #results)
        local good, attention, unknown = totals.ready, totals.attention, totals.unknown
        f.summary:SetText(#results > 0 and ("|cff65d99b" .. good .. " ready|r     |cffffb85c" .. attention .. " need attention|r     |cff98a9ba" .. unknown .. " unknown|r") or "READINESS OVERVIEW")
    end
    for view, tab in pairs(f.tabs) do tab.line:SetShown(self.view == view); tab.caption:SetTextColor(self.view == view and 0.4 or 0.55, self.view == view and 0.82 or 0.62, self.view == view and 1 or 0.69) end
    self.offset = math.max(0, math.min(self.offset, math.max(0, #results - self.visible)))
    self.setting = true; f.scroll:SetMinMaxValues(0, math.max(0, #results - self.visible)); f.scroll:SetValue(self.offset); self.setting = nil
    f.scroll:SetShown(#results > self.visible)
    f.empty:SetShown(#results == 0)
    f.empty.title:SetText(usage and "Track this " .. (R.groupKind or "raid") or loot and "No matching loot yet" or "Ready when you are")
    f.empty.detail:SetText(usage and startLabel() .. " to log new buffs and successful casts.\nRecording continues with this panel closed." or loot and "Rare+ group drops and confirmed recipients appear here.\nRecording continues while this panel is closed." or "Consumables posts names in group chat.\nUse Private check to see results here only.")
    for i, row in ipairs(self.rows) do
        local r = i <= self.visible and results[i + self.offset] or nil
        row.record = loot and r or nil; row:SetShown(r ~= nil); row.icon:SetShown(loot and r ~= nil)
        row.usage = usage and r or nil
        row.name:SetTextColor(1, 1, 1)
        row.buff = not loot and not usage and r or nil
        if row.buff then
            for j, key in ipairs(B.CheckFields(results)) do row.cells[j]:SetText(buffLabel(r, key)) end
        end
        row.first:SetTextColor(0.73, 0.8, 0.86); row.second:SetTextColor(0.6, 0.69, 0.77)
        if row.usage then usageRow(row, r, f)
        elseif r and loot then
            row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            local id = L.Item(r[2])
            local getIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
            local ok, icon = false, nil; if getIcon then ok, icon = pcall(getIcon, id) end
            row.icon:SetTexture(ok and type(icon) == "number" and icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.name:SetText(r[2] .. (r[4] > 1 and (" x" .. r[4]) or ""))
            row.first:SetText(r[3] ~= "" and name(r[3]) or "Unassigned")
            row.first:SetTextColor(r[3] ~= "" and 0.4 or 0.85, r[3] ~= "" and 0.85 or 0.66, r[3] ~= "" and 0.65 or 0.35)
            row.second:SetText(date("!%H:%M", r[1] + 3600) .. (r[5] ~= "" and (" / " .. r[5]) or ""))
        elseif r then
            row.name:SetText(r.display or name(r.name))
            row.second:SetText("")
            row.first:SetText("")
        else row.name:SetText(""); row.first:SetText(""); row.second:SetText("") end
    end
end
function R:Open()
    self.view = self.view or "checks"
    if not self.frame then
        local frameName = "CoolGuildToolsRaidCommand"
        local f = CreateFrame("Frame", frameName, UIParent, "BackdropTemplate"); self.frame = f; f:Hide()
        if UISpecialFrames then table.insert(UISpecialFrames, frameName) end
        f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:SetResizable(true); f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
        f:SetClampedToScreen(true); f:EnableMouse(true); backdrop(f, 0.035, 0.048, 0.063)
        local accent = f:CreateTexture(nil, "ARTWORK"); accent:SetColorTexture(0.12, 0.62, 0.9, 1); accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1); accent:SetHeight(2)
        local header = CreateFrame("Frame", nil, f); header:SetPoint("TOPLEFT", 1, -3); header:SetPoint("TOPRIGHT", -1, -3); header:SetHeight(64)
        fill(header, 0.065, 0.095, 0.13, 1); header:EnableMouse(true); header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function() f:StartMoving() end); header:SetScript("OnDragStop", function() f:StopMovingOrSizing(); self:SaveLayout() end)
        local brand = text(header, "COOL GUILD TOOLS", "GameFontNormalSmall"); brand:SetPoint("TOPLEFT", 17, -10); brand:SetTextColor(0.3, 0.75, 1)
        f.title = text(header, "Raid command", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 17, -29); f.title:SetTextColor(0.9, 0.95, 1)
        f.scope = text(header, "", "GameFontDisableSmall"); f.scope:SetPoint("BOTTOMRIGHT", -38, 12); f.scope:SetWidth(200); f.scope:SetJustifyH("RIGHT")
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -3, -4); close:SetScript("OnClick", function() self:Close() end)
        f.tabs = {}
        for i, choice in ipairs({{"checks", "Checks"}, {"cooldowns", "Cooldowns"}, {"usage", "Raid usage"}, {"loot", "Loot history"}}) do
            local key = choice[1]
            local b = smallButton(f, choice[2], 98, function() self:SetView(key) end); b:SetHeight(26)
            b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(0.2, 0.7, 1, 1); b.line:SetPoint("BOTTOMLEFT", 0, 0); b.line:SetPoint("BOTTOMRIGHT", 0, 0); b.line:SetHeight(2); f.tabs[key] = b
        end
        f.session = smallButton(f, "Start raid", 110, function()
            if U.review then U:Review(nil) elseif U.active then U:Stop() else U:Start() end
        end)
        f.session:SetPoint("TOPLEFT", 16, -116)
        tooltip(f.session, "Group consumables", "Start archives the previous log. While reviewing history, return to the current log here.")
        f.history = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
        f.history:SetSize(190, 25); f.history:SetPoint("TOPRIGHT", -18, -150)
        f.history:SetupMenu(function(_, root)
            local label = U.active and "Live session" or "Latest session"
            root:CreateButton(U.label and (label .. " / " .. U.label) or label, function() U:Review(nil) end)
            for _, entry in ipairs(U:History()) do
                root:CreateButton(("%s  /  %d uses"):format(entry.label, entry.total), function() U:Review(entry) end)
            end
        end)
        f.mode = smallButton(f, "Used only", 88, function() U.usedOnly = not U.usedOnly; self:RefreshRows() end)
        f.mode:SetPoint("TOPRIGHT", -18, -116)
        tooltip(f.mode, "Show or hide unused items", "Hover an icon for its effects or a name for the player breakdown.")
        f.pullMenu = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
        f.pullMenu:SetHeight(26); f.pullMenu:SetPoint("LEFT", f.session, "RIGHT", 7, 0)
        f.pullMenu:SetupMenu(function(_, root)
            local function selectPull(p)
                usageLog().selected, self.offset = p, 0
                self:RefreshRows()
            end
            root:CreateButton(pullTitle(nil), function() selectPull(nil) end)
            for i = #usageLog().pulls, 1, -1 do
                local p = usageLog().pulls[i]
                root:CreateButton(pullTitle(p), function() selectPull(p) end)
            end
        end)
        self.buttons = {}
        local function tile(title, detail, icon, callback, help)
            local b = CreateFrame("Button", nil, f, "BackdropTemplate"); backdrop(b, 0.075, 0.105, 0.14)
            local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(26, 26); t:SetPoint("LEFT", 11, 0); t:SetTexture("Interface\\Icons\\" .. icon); t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.caption = text(b, title, "GameFontHighlight"); b.caption:SetPoint("TOPLEFT", 47, -8)
            b.detail = text(b, detail, "GameFontDisableSmall"); b.detail:SetPoint("TOPLEFT", 47, -26)
            b:SetScript("OnClick", function() click(); callback() end); tooltip(b, title, help)
            local function paint()
                if b.latched then
                    b:SetBackdropColor(0.18, 0.12, 0.035, 1); b:SetBackdropBorderColor(1, b.hovered and 0.82 or 0.68, 0.23, 1)
                    b.caption:SetTextColor(1, 0.83, 0.38); b.detail:SetTextColor(0.85, 0.72, 0.47)
                elseif b.pressed and b:IsEnabled() then
                    b:SetBackdropColor(0.035, 0.08, 0.12, 1); b:SetBackdropBorderColor(0.25, 0.65, 0.9, 1)
                    b.caption:SetTextColor(1, 1, 1); b.detail:SetTextColor(0.55, 0.61, 0.68)
                elseif b.hovered and b:IsEnabled() then
                    b:SetBackdropColor(0.1, 0.19, 0.26, 1); b:SetBackdropBorderColor(0.25, 0.65, 0.9, 1)
                    b.caption:SetTextColor(1, 1, 1); b.detail:SetTextColor(0.55, 0.61, 0.68)
                else
                    b:SetBackdropColor(0.075, 0.105, 0.14, 1); b:SetBackdropBorderColor(0.16, 0.24, 0.31, 1)
                    b.caption:SetTextColor(1, 1, 1); b.detail:SetTextColor(0.55, 0.61, 0.68)
                end
                local offset = (b.latched or (b.pressed and b:IsEnabled())) and -1 or 0
                b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT", 47, -8 + offset)
                b.detail:ClearAllPoints(); b.detail:SetPoint("TOPLEFT", 47, -26 + offset)
                t:ClearAllPoints(); t:SetPoint("LEFT", 11, offset)
                b:SetAlpha(b:IsEnabled() and 1 or 0.45)
            end
            function b:SetLatched(value) self.latched = not not value; paint() end
            b:HookScript("OnEnter", function() b.hovered = true; paint() end)
            b:HookScript("OnLeave", function() b.hovered, b.pressed = false, false; paint() end)
            b:SetScript("OnEnable", paint); b:SetScript("OnDisable", paint)
            b:SetScript("OnMouseDown", function(_, mouse) if mouse == "LeftButton" then b.pressed = true; paint() end end)
            b:SetScript("OnMouseUp", function() b.pressed = false; paint() end)
            paint(); self.buttons[#self.buttons + 1] = b; return b
        end
        self.ready = tile("Ready check", "Also post consumables", "Spell_Holy_BlessingOfStrength", function() self:Ready() end, "Start Blizzard's ready check. Use /cgt ready off or /cgt ready on to toggle automatic consumables.")
        self.pull = tile("Pull 10", "Shared 10-second countdown", "INV_Misc_PocketWatch_01", function() self:Pull() end, "Start a shared 10-second pull countdown. The button stays gold and pressed while active; click it again to cancel.")
        local help = "Flask, food 45+, elixir, Firewater and weapon coatings. Visible buffs work without CGT. Updated players can report their own buffs. Local results appear immediately. Replies update the table live."
        self.buffs = tile("Consumables", "Post names to group", "INV_Potion_62", function() self:CheckBuffs(true) end, "Post a named report. Raid leaders also whisper players with low-tier food or elixirs. " .. help)
        self.private = tile("Private check", "No chat report", "INV_Misc_Food_15", function() self:CheckBuffs(false) end, "Show consumables here only. " .. help)
        f.status = text(f, "", "GameFontDisableSmall"); f.status:SetWordWrap(true)
        f.summary = text(f, "", "GameFontHighlightSmall")
        f.search = CreateFrame("EditBox", nil, f, "SearchBoxTemplate"); f.search:SetHeight(22); f.search:SetPoint("TOPLEFT", 20, -117); f.search:SetAutoFocus(false); f.search:SetMaxLetters(80)
        f.search:HookScript("OnTextChanged", function() if not self.changingSearch then self.offset = 0; self:QueueLootRefresh() end end)
        f.search:SetScript("OnEscapePressed", function() self:Close() end)
        f.lootHint = text(f, "Local history / last 500 rare+ group items", "GameFontDisableSmall"); f.lootHint:SetPoint("TOPLEFT", 18, -175)
        f.clear = smallButton(f, "Clear history", 110, function() f.confirm:Show() end); f.clear:SetPoint("TOPRIGHT", -18, -116)
        f.body = CreateFrame("Frame", nil, f, "BackdropTemplate"); backdrop(f.body, 0.045, 0.06, 0.077); f.body:SetClipsChildren(true)
        f.columns = {}; for i = 1, 1 + #B.fields do f.columns[i] = text(f.body, "", "GameFontNormalSmall"); f.columns[i]:SetTextColor(0.5, 0.63, 0.74) end
        f.empty = CreateFrame("Frame", nil, f.body); f.empty:SetSize(340, 90); f.empty:SetPoint("CENTER", 0, -4)
        local emptyIcon = f.empty:CreateTexture(nil, "ARTWORK"); f.empty.icon = emptyIcon; emptyIcon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01"); emptyIcon:SetSize(26, 26); emptyIcon:SetPoint("TOP", 0, 0); emptyIcon:SetAlpha(0.45)
        f.empty.title = text(f.empty, "", "GameFontHighlight"); f.empty.title:SetPoint("TOP", 0, -36); f.empty.title:SetJustifyH("CENTER")
        f.empty.detail = text(f.empty, "", "GameFontDisableSmall"); f.empty.detail:SetPoint("TOP", 0, -58); f.empty.detail:SetSize(330, 32); f.empty.detail:SetJustifyH("CENTER"); f.empty.detail:SetWordWrap(true)
        f.itemTips = {}
        f.totalTitle = sumHeader(f.body)
        f.totalCount = headerCount(f.totalTitle)
        f.totalCount:SetWidth(36)
        f.usageControls = {f.session, f.mode, f.history, f.pullMenu, f.totalTitle, f.totalCount}
        for i = 1, 28 do
            local row = CreateFrame("Button", nil, f.body); self.rows[i] = row
            fill(row, 1, 1, 1, i % 2 == 0 and 0.015 or 0.035); row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            row.name, row.first, row.second = text(row, ""), text(row, ""), text(row, "")
            row.marker = text(row, ""); row.marker:SetPoint("LEFT", 3, 0)
            row.cells = {}
            for j = 1, #B.fields do
                local cell = text(row, ""); cell:SetJustifyH("CENTER"); row.cells[j] = cell
            end
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 5, 0); row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            row:SetScript("OnEnter", function()
                if row.usage then row:SetScript("OnUpdate", hoverRow); hoverRow(row); return end
                if row.buff then buffTooltip(row, row.buff); return end
                local r = row.record; if not r then return end
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(r[2])
                GameTooltip:AddLine(r[3] ~= "" and ("Received by " .. r[3]) or "Observed drop / recipient not confirmed", 0.55, 0.85, 1)
                GameTooltip:AddLine((r[5] ~= "" and r[5] .. " / " or "") .. r[6] .. " / " .. date("!%d %b %H:%M CET", r[1] + 3600), 0.7, 0.7, 0.7, true)
                GameTooltip:AddLine("Game receipts do not confirm later trades or council decisions.", 0.6, 0.65, 0.7, true); GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() leaveRow(row); GameTooltip:Hide() end)
            row:SetScript("OnHide", leaveRow)
            row:SetScript("OnClick", function()
                if row.record and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(row.record[2]) end
            end)
        end
        f.scroll = CreateFrame("Slider", nil, f, "UIPanelScrollBarTemplate"); f.scroll:SetValueStep(1); f.scroll:SetObeyStepOnDrag(true)
        f.scroll:SetScript("OnValueChanged", function(_, value) if not self.setting then self.offset = math.floor(value + 0.5); self:RefreshRows() end end)
        f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", function(_, delta)
            self.offset = self.offset - delta * 3
            self:RefreshRows()
        end)
        f.scaleDown = smallButton(f, "-", 24, function() self:ScaleBy(-0.05) end); f.scaleDown:SetPoint("BOTTOMLEFT", 16, 9)
        f.scaleText = text(f, "100%", "GameFontDisableSmall"); f.scaleText:SetPoint("LEFT", f.scaleDown, "RIGHT", 8, 0); f.scaleText:SetWidth(36)
        f.scaleUp = smallButton(f, "+", 24, function() self:ScaleBy(0.05) end); f.scaleUp:SetPoint("LEFT", f.scaleText, "RIGHT", 5, 0)
        f.reset = smallButton(f, "Reset size", 78, function() self:ResetLayout() end); f.reset:SetPoint("LEFT", f.scaleUp, "RIGHT", 10, 0)
        local resize = CreateFrame("Button", nil, f); f.resize = resize; resize:SetSize(20, 20); resize:SetPoint("BOTTOMRIGHT", -3, 3)
        resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); resize:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        resize:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end end)
        resize:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); self:Layout(); self:RefreshRows(); self:SaveLayout() end)
        tooltip(resize, "Resize", "Drag this corner to resize. Use - and + to change UI scale. Your layout is saved across reloads.")
        local confirm = CreateFrame("Frame", nil, f, "BackdropTemplate"); f.confirm = confirm; confirm:Hide(); confirm:SetSize(340, 116); confirm:SetPoint("CENTER"); confirm:SetFrameLevel(f:GetFrameLevel() + 20); confirm:EnableMouse(true); backdrop(confirm, 0.07, 0.1, 0.14)
        text(confirm, "Clear your local loot history?", "GameFontHighlight"):SetPoint("TOPLEFT", 16, -17)
        text(confirm, "This removes all saved loot entries on this account.", "GameFontDisableSmall"):SetPoint("TOPLEFT", 16, -42)
        confirm.yes = smallButton(confirm, "Clear history", 140, function() L:Clear(); confirm:Hide(); self:RefreshRows() end); confirm.yes:SetPoint("BOTTOMLEFT", 16, 15)
        confirm.no = smallButton(confirm, "Cancel", 140, function() confirm:Hide() end); confirm.no:SetPoint("BOTTOMRIGHT", -16, 15)
        f:SetScript("OnSizeChanged", function() if self.frame.body and not self.restoring then self:Layout(); self:RefreshRows() end end)
        f:SetScript("OnHide", function() self:Close() end); f:SetScript("OnEvent", function() self:RefreshControls() end)
        self:RestoreLayout(); self:Layout()
    end
    if self.wide and self.view ~= "usage" then self:RestoreLayout() end
    self.frame:Show(); self:Layout()
    for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED"}) do self.frame:RegisterEvent(event) end
    self:RefreshControls(); self:RefreshRows()
    self:ArmPullExpiry()
    if not self.message then self:Status("Consumables posts names to your group. Private check stays here.") end
end
