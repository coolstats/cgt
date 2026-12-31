local _, addon = ...
local R, B = addon.RaidLeader, addon.Consumables
local P = {}
addon.ReadyCheck = P

local columns = {
    {"Flask", "INV_Potion_62"}, {"Food 45+", "INV_Misc_Food_01"},
    {"Elixir", "INV_Potion_32"}, {"Firewater", "INV_Potion_92"},
    {"Ready", "Interface\\RaidFrame\\ReadyCheck-Ready"},
}
local replies = {
    ready = "|cff6ee7a1Yes|r", notready = "|cffff7769No|r",
    waiting = "|cffffc45cWaiting|r", unanswered = "|cff94adbfNo reply|r",
    offline = "|cff94adbfOffline|r", preview = "|cff94adbf-|r",
}
local symbols = {
    present = "|TInterface\\RaidFrame\\ReadyCheck-Ready:15:15|t",
    missing = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:15:15|t",
    warning = "|cffffbc4b<5m|r", low = "|cffff825dLow|r",
    unknown = "|cff94adbf?|r", skip = "|cff516271-|r",
}
local width, limit, duration = 492, 20, 20
local nameX, cellWidth = 79, 65
-- Keep the buff indices in report order while showing the response before the name.
local function columnX(i)
    return i == #columns and 6 or 225 + (i - 1) * cellWidth
end
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function label(f, x, y, w, font)
    local t = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", x, -y); t:SetWidth(w); t:SetJustifyH("LEFT"); t:SetWordWrap(false)
    return t
end
local function stripe(f, x, y, w, h, ...)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetPoint("TOPLEFT", x, -y); t:SetSize(w, h); t:SetColorTexture(...)
    return t
end
local function state(r, key)
    if key == "flask" and r.flask == "present" and not r.flaskLeft then return "unknown" end
    return B.State(r, key)
end
local function tooltip(row)
    if not row.data then return end
    local r = row.data
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:AddLine(r.display)
    for i, key in ipairs(B.readyFields) do
        local v, left = state(r, key), r[key .. "Left"]
        local detail = r[key .. "Info"] or (v == "skip" and "Not required" or v == "unknown" and "Unverified" or v)
        GameTooltip:AddLine(symbols[v] .. "  " .. columns[i][1] .. "   " .. detail ..
            (left and ("  " .. B.TimeLeft(left)) or ""), 1, 1, 1, true)
    end
    if r.reason then GameTooltip:AddLine(r.reason, 0.6, 0.72, 0.8, true) end
    GameTooltip:Show()
end
function P:Create()
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    self.frame = f
    f:Hide(); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true)
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -48, -150)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1})
    f:SetBackdropColor(0.021, 0.038, 0.059, 0.98); f:SetBackdropBorderColor(0.14, 0.29, 0.39, 1)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) self.offset = self.offset - d * 3; self:Draw() end)
    -- Keep both the track and its draining fill above the opaque backdrop.
    local track = f:CreateTexture(nil, "ARTWORK")
    track:SetPoint("TOPLEFT", 1, -1); track:SetSize(width - 2, 5)
    track:SetColorTexture(0.06, 0.18, 0.26, 1)
    f.bar = f:CreateTexture(nil, "OVERLAY")
    f.bar:SetPoint("TOPLEFT", track, "TOPLEFT"); f.bar:SetSize(width - 2, 5)
    f.bar:SetColorTexture(0.09, 0.73, 1, 1)
    if f.bar.SetSnapToPixelGrid then f.bar:SetSnapToPixelGrid(false) end
    if f.bar.SetTexelSnappingBias then f.bar:SetTexelSnappingBias(0) end
    f.title = label(f, 14, 13, 340, "GameFontNormalLarge")
    f.time = label(f, 396, 15, 58); f.time:SetJustifyH("RIGHT")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -4, -7); f.close:SetScript("OnClick", function() self:Close() end)
    f.summary = label(f, 14, 39, 465, "GameFontHighlight")
    stripe(f, 1, 62, width - 2, 46, 0.053, 0.094, 0.135, 1)
    f.heading = label(f, nameX, 80, 140)
    for i, column in ipairs(columns) do
        local x = columnX(i)
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(21, 21); icon:SetPoint("TOPLEFT", x + 22, -66)
        icon:SetTexture(i == #columns and column[2] or "Interface\\Icons\\" .. column[2])
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        -- The icon and label share the same column center.
        local heading = label(f, x, 91, cellWidth)
        heading:SetJustifyH("CENTER"); heading:SetText(column[1])
    end
    f.rows = {}
    for i = 1, limit do
        local row = CreateFrame("Frame", nil, f)
        row:SetPoint("TOPLEFT", 1, -109 - (i-1)*23); row:SetSize(width - 2, 23)
        row.bg = stripe(row, 0, 0, width - 2, 22, 0, 0, 0, 0)
        row.name = label(row, nameX - 1, 5, 144, "GameFontHighlight")
        row.cells = {}
        for j = 1, #columns do
            row.cells[j] = label(row, columnX(j) - 1, 4, cellWidth)
            row.cells[j]:SetJustifyH("CENTER")
        end
        row:EnableMouse(true)
        row:SetScript("OnEnter", function() self.hover = row; tooltip(row) end)
        row:SetScript("OnLeave", function() self.hover = nil; GameTooltip:Hide() end)
        f.rows[i] = row
    end
    f.footer = label(f, 14, 0, 466, "GameFontDisableSmall")
    f.footer:ClearAllPoints(); f.footer:SetPoint("BOTTOMLEFT", 14, 9)
    f:SetScript("OnEvent", function(_, event, ...) self:Event(event, ...) end)
end

function P:Draw()
    local f, list = self.frame, {}
    local summary = B.Summary(self.rows, self.expected)
    local yes, no = 0, 0
    for i, r in ipairs(self.rows) do
        local member = self.scope[i]
        local answer = self.answers[member.guid]
        if answer == "ready" then yes = yes + 1 elseif answer == "notready" then no = no + 1 end
        local rank = 4
        for _, key in ipairs(B.readyFields) do
            local v = state(r, key)
            if v == "missing" or v == "low" then rank = 1; break
            elseif v == "warning" then rank = 2
            elseif v == "unknown" then rank = math.min(rank, 3) end
        end
        local order = self.pinSelf and member.guid == self.me and 0 or rank
        list[#list+1] = {r, rank, replies[answer] or replies[self.pending], order}
    end
    table.sort(list, function(a, b)
        if a[4] ~= b[4] then return a[4] < b[4] end
        return a[1].display < b[1].display
    end)
    f.title:SetText(self.preview and "Ready check  /  Preview" or "Ready check  /  Consumables")
    local counts = self.preview and "" or ("|cff6ee7a1%d Yes|r   |cffff7769%d No|r     /     "):format(yes, no)
    f.summary:SetText(counts .. ("Buffs    |cffff7769%d missing or low|r    |cff9abbd1%d unverified|r"):format(
        summary.attention, summary.unknown))
    f.heading:SetText("PLAYER")
    local visible = math.min(#list, self.capacity)
    self.offset = math.max(0, math.min(self.offset, #list - visible))
    f:SetSize(width, 139 + visible * 23)
    for i, row in ipairs(f.rows) do
        local entry = i <= visible and list[i+self.offset] or nil
        row.data = entry and entry[1]
        row:SetShown(entry ~= nil)
        if entry then
            local r, rank = entry[1], entry[2]
            row.name:SetText(r.display)
            if rank == 1 then row.bg:SetColorTexture(0.33, 0.075, 0.065, 0.44)
            elseif rank == 2 then row.bg:SetColorTexture(0.31, 0.21, 0.04, 0.46)
            else row.bg:SetColorTexture(0.1, 0.16, 0.21, 0.4) end
            for j, key in ipairs(B.readyFields) do row.cells[j]:SetText(symbols[state(r, key)]) end
            row.cells[#columns]:SetText(entry[3])
        end
    end
    if self.hover then
        if self.hover.data then tooltip(self.hover) else self.hover = nil; GameTooltip:Hide() end
    end
    local range = #list > visible and ("   /   %d-%d of %d   Scroll"):format(self.offset+1, self.offset+visible, #list) or ""
    f.footer:SetText(symbols.missing .. " Missing    |cffffbc4b<5m|r Expiring    ? Unverified    - Not required" .. range)
end

function P:Close()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.hover then self.hover = nil; GameTooltip:Hide() end
    self.rows, self.members, self.dirty, self.source, self.scope = nil, nil, nil, nil, nil
    self.answers, self.byGuid, self.changed, self.pending, self.player = nil, nil, nil, nil, nil
    if self.frame then
        self.frame:SetScript("OnUpdate", nil)
        self.frame:UnregisterAllEvents(); self.frame:Hide()
        for _, row in ipairs(self.frame.rows) do row.data = nil; row.name:SetText("") end
    end
end
-- Key native replies by character, independent of aura refreshes and row sorting.
function P:ReadAnswers()
    if self.pending ~= "waiting" then return end
    local get = C_PartyInfo and C_PartyInfo.GetReadyCheckStatus or GetReadyCheckStatus
    if not get then return end
    for _, member in ipairs(self.scope) do
        if not self.answers[member.guid] then
            local ok, status = pcall(get, member.unit)
            if ok and safe(status) and (status == "ready" or status == "notready") then
                self.answers[member.guid] = status
                self.changed = true
            end
        end
    end
end
function P:Event(event, unit, ready)
    if not self.rows then return end
    if event == "GROUP_ROSTER_UPDATE" then
        local current = R:Members()
        if current.key ~= self.members.key then self:Close(); return end
        self.members = current
        for _, member in ipairs(current) do
            local tracked = self.byGuid[member.guid]
            if tracked then
                tracked.unit = member.unit
                tracked.online, tracked.connectionUnknown = member.online, member.connectionUnknown
                if not member.online and not member.connectionUnknown and not self.answers[member.guid] then
                    self.answers[member.guid], self.changed = "offline", true
                elseif member.online and self.answers[member.guid] == "offline" then
                    self.answers[member.guid], self.changed = nil, true
                end
            end
        end
    elseif event == "READY_CHECK_CONFIRM" then
        if self.pending ~= "waiting" or not safe(unit) or type(unit) ~= "string"
            or not safe(ready) or type(ready) ~= "boolean" then return end
        local guid = UnitGUID(unit)
        if safe(guid) and self.byGuid[guid] then
            self.answers[guid] = ready and "ready" or "notready"
            self.changed = true
        end
    elseif event == "READY_CHECK_FINISHED" then
        if self.pending ~= "waiting" then return end
        -- After timeout the native status can be cleared or mark silence as a decline.
        self.pending, self.changed = "unanswered", true
    elseif event == "UNIT_AURA" then
        if safe(unit) and type(unit) == "string" then self.dirty[unit] = true end
    else self:Close() end
end
local function animate(f)
    local fraction = (P.ends - GetTime()) / duration
    f.bar:SetWidth(math.max(0.01, (width - 2) * math.min(1, fraction)))
end
function P:Tick()
    local left = self.ends - GetTime()
    if left <= 0 or R.MessagesBlocked() then self:Close(); return end
    local f = self.frame
    local seconds = math.ceil(left)
    if seconds ~= self.seconds then self.seconds = seconds; f.time:SetText(seconds .. "s") end
    if next(self.dirty) then
        for i, member in ipairs(self.scope) do
            local own = member.guid == self.me
            if self.dirty[member.unit] or (own and self.dirty.player) then
                local guid = UnitGUID(member.unit)
                if safe(guid) and guid == member.guid then
                    local old = self.rows[i]
                    local r = R:Buffs(own and self.player or member)
                    r.display = member.display
                    if not own and not r.complete and old.reported then r = old end
                    self.rows[i] = r
                end
            end
        end
        self.dirty = {}
        self.changed = true
    end
    if self.changed then self.changed = nil; self:Draw() end
    self.timer = C_Timer.NewTimer(math.min(0.25, left), function() self.timer = nil; self:Tick() end)
end
function P:Show(members, results, preview, initiator)
    self:Close()
    if InCombatLockdown() or R.MessagesBlocked() then return end
    members = members or R:Members()
    local guid = UnitGUID("player")
    if not safe(guid) or not guid or (#members == 0 and not preview) then return end
    self.preview, self.pinSelf = preview, not R.IsLeader("player")
    self.pending = preview and "preview" or "waiting"
    self.answers, self.byGuid = {}, {}
    self.player = {unit = "player", guid = guid, display = "You", online = true}
    self.scope = members
    if #members == 0 then
        self.scope = {self.player}
    end
    self.expected = math.max(#self.scope, members.expected)
    self.me, self.members, self.rows, self.dirty, self.offset = guid, members, {readyCheck = true}, {}, 0
    self.source = results
    local starter
    if results then starter = guid
    elseif safe(initiator) and type(initiator) == "string" then
        if initiator:match("^raid%d+$") or initiator:match("^party%d+$") or initiator == "player" then
            local id = UnitGUID(initiator)
            if safe(id) then starter = id end
        end
    else initiator = nil end
    for i, member in ipairs(self.scope) do
        self.byGuid[member.guid] = member
        if not member.online and not member.connectionUnknown then self.answers[member.guid] = "offline"
        elseif member.guid == starter or (not starter and initiator and
            (member.display == initiator or R.SenderMatches(member, initiator))) then
            self.answers[member.guid] = "ready"
        end
        local r = results and results[i] or R:Buffs(member.guid == guid and self.player or member)
        r.display = member.display
        self.rows[i] = r
    end
    if not self.frame then self:Create() end
    self.capacity = math.min(limit, math.max(1, math.floor(((UIParent:GetHeight() or 800) - 155) / 23)))
    for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PLAYER_REGEN_DISABLED",
        "PLAYER_LEAVING_WORLD", "UNIT_AURA", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED"}) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self.ends, self.seconds = GetTime() + duration, nil
    -- A button click can precede the server's READY_CHECK event. Only sample
    -- the native status on that event, never from a previous check.
    if not results then self:ReadAnswers() end
    animate(self.frame)
    self.frame:SetScript("OnUpdate", animate)
    self.changed = true
    self.frame:Show(); self:Tick()
end
function P:Reply(results, row)
    if not self.rows or self.source ~= results then return end
    for i, r in ipairs(results) do
        if r == row then self.rows[i] = row; self.changed = true; break end
    end
end

