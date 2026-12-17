local _, addon = ...
local C, M = addon.Core, addon.Model
local S = {}
addon.Schedule = S
local function label(parent, text, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetText(text); f:SetJustifyH("LEFT"); return f
end
function S:Close()
    self.team, self.db, self.guild, self.author = nil, nil, nil, nil
    if not self.frame then return end
    self.frame.time:SetText(""); self.frame.time:ClearFocus(); self.frame:Hide()
end
function S:Save(clear)
    if not C:CanEdit() or self.db ~= C.db or self.guild ~= C.guild or self.author ~= C.me.guid
        or self.team ~= addon.UI.team then self:Close(); return end
    local mask, minutes = 0, 0
    if not clear then
        for i, b in ipairs(self.frame.days) do if b:GetChecked() then mask = mask + 2 ^ (i - 1) end end
        local hour, minute = self.frame.time:GetText():match("^%s*(%d%d?):(%d%d)%s*$")
        hour, minute = tonumber(hour), tonumber(minute)
        if mask == 0 or not hour or hour > 23 or minute > 59 then
            self.frame.error:SetText("Choose a day and enter a time, e.g. 20:00"); return
        end
        minutes = hour * 60 + minute
    end
    local ok, why = C:SetSchedule(self.team, mask, minutes)
    if ok then self:Close() else self.frame.error:SetText(why) end
end
function S:Open(team)
    if not C:CanEdit() or not M.Integer(team, 1, M.TEAMS) then return end
    local UI = addon.UI
    if not UI.active then return end
    UI:CancelDrag(); UI:CloseGuest(); UI:CloseArmory(); UI:CloseClearConfirmation()
    if UI.renameBox then UI.renameBox:Hide(); UI.renameBox.edit:ClearFocus() end
    UI.browser.search:ClearFocus()
    if not self.frame then
        local f = CreateFrame("Frame", nil, UI.panel, "BackdropTemplate"); self.frame = f
        f:Hide(); f:SetSize(372, 206); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12})
        f:SetBackdropColor(0.055, 0.065, 0.08, 1); f:SetBackdropBorderColor(0.35, 0.6, 0.8, 1)
        f.title = label(f, "Raid schedule", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 16, -14)
        label(f, "Raid days / CET (UTC+1)", "GameFontDisableSmall"):SetPoint("TOPLEFT", 16, -42)
        f.days = {}
        for i, day in ipairs(M.weekdays) do
            local b = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate"); f.days[i] = b
            b:SetSize(22, 22); b:SetPoint("TOPLEFT", 13 + (i - 1) * 49, -65); b.Text:SetText(day)
        end
        label(f, "Start time (24h)"):SetPoint("TOPLEFT", 17, -108)
        f.time = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.time:SetSize(78, 22); f.time:SetPoint("TOPLEFT", 133, -101); f.time:SetAutoFocus(false); f.time:SetMaxLetters(5)
        f.time:SetScript("OnEnterPressed", function() self:Save() end)
        f.time:SetScript("OnEscapePressed", function() self:Close() end)
        f.error = label(f, ""); f.error:SetPoint("TOPLEFT", 17, -136); f.error:SetTextColor(1, 0.4, 0.3)
        local function button(text, x, fn)
            local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); b:SetSize(106, 23); b:SetPoint("BOTTOMLEFT", x, 14); b:SetText(text)
            b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end); return b
        end
        f.save = button("Save", 16, function() self:Save() end)
        f.clear = button("Clear time", 132, function() self:Save(true) end)
        f.cancel = button("Cancel", 248, function() self:Close() end)
    end
    self.team, self.db, self.guild, self.author = team, C.db, C.guild, C.me.guid
    local r, f = C.db.schedules[team], self.frame
    f.title:SetText(M.TeamName(C.db, team) .. " / raid time")
    for i, b in ipairs(f.days) do b:SetChecked(r and math.floor(r[3] / 2 ^ (i - 1)) % 2 == 1 or false) end
    f.time:SetText(r and r[3] ~= 0 and ("%02d:%02d"):format(math.floor(r[4] / 60), r[4] % 60) or "20:00")
    f.error:SetText(""); f:Show(); f.time:SetFocus(); f.time:HighlightText()
end
