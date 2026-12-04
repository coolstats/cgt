local _, addon = ...
local B = {status = "idle", panel = "no secure click yet", clicks = 0, attempts = 0, step = 12}
addon.Native = B
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function restricted()
    return combat() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
        or (ForeverRaidRosterAPI and ForeverRaidRosterAPI.IsTeamsOpen and ForeverRaidRosterAPI.IsTeamsOpen())
end
local function clean(t, key)
    if not issecurevariable then return false, "taint inspection unavailable" end
    local ok, origin = issecurevariable(t, key)
    return ok, key .. (origin and (" / " .. origin) or "")
end
local function within(owner, inset)
    if not owner or not owner:IsVisible() then return false end
    local x, y, w, h = owner:GetRect()
    if not x then return false end
    local mx, my = GetCursorPosition()
    local scale = owner:GetEffectiveScale()
    return mx >= (x + (inset or 0)) * scale and mx <= (x + w) * scale
        and my >= y * scale and my <= (y + h) * scale
end
function B:CancelPick()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.owner and self.owner.UnlockHighlight then self.owner:UnlockHighlight() end
    self.owner, self.identity, self.target = nil, nil, nil
    if self.pick and not combat() then
        self.pick:Hide()
        self.pick:SetAttribute("clickbutton1", nil); self.pick:SetAttribute("clickbutton2", nil)
    end
end
function B:Restore()
    self:CancelPick()
    if self.resume then self.resume:Cancel(); self.resume = nil end
    if not self.saved then return end
    if combat() then self.restorePending = true; return end
    local box, saved = self.box, self.saved
    self.saved, self.parked, self.rows, self.restorePending = nil, nil, nil, nil
    box:ClearAllPoints()
    for _, point in ipairs(saved.points) do box:SetPoint(unpack(point)) end
    box:SetSize(saved.width, saved.height)
    -- Let the engine finish its geometry/layout pass before decorating visible rows.
    if self.list:IsVisible() then self.resume = C_Timer.NewTimer(0, function()
        self.resume = nil
        if not self.parked and ForeverRaidRosterAPI and ForeverRaidRosterAPI.RefreshNative then
            ForeverRaidRosterAPI.RefreshNative()
        end
    end) end
end
function B:Release()
    self:Restore()
    self.status = "idle"
end
function B:Audit(row, member)
    for _, key in ipairs({"memberInfo", "isInvitation", "professionId"}) do
        local ok, why = clean(row, key); if not ok then return false, why end
    end
    for _, key in ipairs({"memberId", "guid", "guildRankOrder"}) do
        local ok, why = clean(member, key); if not ok then return false, why end
    end
    for _, key in ipairs({"selectedClubId", "selectedClubInfo"}) do
        local ok, why = clean(CommunitiesFrame, key); if not ok then return false, why end
    end
    return true
end
function B:Find()
    local found
    self.box:ForEachFrame(function(row)
        local member = row.memberInfo
        if not found and addon.Search.CanRead(member) and safe(row.isInvitation) and not row.isInvitation
            and member.name == self.identity then found = row end
    end)
    return found
end
function B:Bind(row)
    local ok, why = self:Audit(row, row.memberInfo)
    if not ok then self.status = "unsafe native binding: " .. why; self:CancelPick(); return false end
    if self.timer then self.timer:Cancel(); self.timer = nil end
    local owner, p = self.owner, self.pick
    local left, bottom, width, height = owner:GetRect()
    if not left then return false end
    local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
    p:ClearAllPoints()
    -- Absolute UIParent coordinates avoid making the result view a protected ancestor.
    p:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (left + self.inset) * scale, bottom * scale)
    p:SetSize(math.max(1, width - self.inset) * scale, height * scale)
    p:SetAttribute("clickbutton1", row); p:SetAttribute("clickbutton2", row)
    self.target = row
    p:Show()
    if owner.LockHighlight then owner:LockHighlight() end
    self.status = "secure click ready / " .. self.identity
    return true
end
function B:Queue()
    if self.timer then return end
    self.timer = C_Timer.NewTimer(0, function() self.timer = nil; self:Advance() end)
end
function B:Advance()
    if not self.owner or not self.owner:IsVisible() or not self.owner.member
        or self.owner.member.name ~= self.identity or restricted() then self:CancelPick(); return end
    local row = self:Find()
    if row then self:Bind(row); return end
    local source = self.box:GetDataProvider()
    if not source or not safe(source) then self.status = "native roster unavailable"; return end
    local total = source:GetSize()
    if not self.saved then
        local points = {}
        for i = 1, self.box:GetNumPoints() do points[i] = {self.box:GetPoint(i)} end
        self.saved = {points = points, width = self.box:GetWidth(), height = self.box:GetHeight()}
        self.rows = math.max(1, math.floor(self.saved.height / 24))
        self.parked = true
        self.box:ClearAllPoints()
        self.box:SetPoint("TOPLEFT", UIParent, "TOPRIGHT", 2000, 0)
    end
    if self.rows >= total then self.status = "native row unavailable after preparation"; return end
    self.rows = math.min(total, self.rows + self.step)
    -- Geometry only. The engine runs native layout/initializers; no addon calls
    -- ScrollTo*, RefreshListDisplay, Init, SetMember or a native click handler.
    self.box:SetSize(self.saved.width, self.rows * 24 + 24)
    self.status = "preparing native rows: " .. self.rows .. " / " .. total
    self:Queue()
end
function B:Prepare(owner, member, inset)
    if restricted() then
        self:CancelPick(); self.status = "native clicks unavailable during combat or a restricted view"; return false
    end
    if not owner:IsVisible() or not addon.Search.CanRead(member)
        or not self.list:IsVisible() or not self.list.expandedDisplay then return false end
    if not self.pick then self.status = "secure button awaiting combat end"; return false end
    if self.owner == owner and self.identity == member.name then
        if not self.target then return false end
        if addon.Search.CanRead(self.target.memberInfo) and self.target.memberInfo.name == member.name then
            return self:Bind(self.target)
        end
    end
    self:CancelPick()
    self.owner, self.identity, self.inset = owner, member.name, inset or 0
    self:Advance()
    return self.target ~= nil
end
function B:FallbackClick(owner, member, inset)
    self.attempts = self.attempts + 1
    self:Prepare(owner, member, inset)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("Guild Lookup: " .. self.status .. ". "
            .. (self.target and "Click the player's name to use Blizzard's member panel."
                or "Wait for preparation, then click the name. /guildlookup shows the status."))
    end
end
function B:CreatePick()
    if self.pick or combat() then return end
    local p = CreateFrame("Button", "GuildLookupSecurePick", UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    self.pick = p
    p:Hide(); p:SetFrameStrata("TOOLTIP"); p:RegisterForClicks("AnyDown", "AnyUp")
    p:SetAttribute("type1", "click"); p:SetAttribute("type2", "click")
    p:SetAttribute("_onstate-combat", [[
        if newstate == "1" then
            self:Hide()
            self:SetAttribute("clickbutton1", nil)
            self:SetAttribute("clickbutton2", nil)
        end
    ]])
    RegisterStateDriver(p, "combat", "[combat] 1; 0")
    p:SetScript("OnLeave", function() self:CancelPick(); GameTooltip:Hide() end)
    p:SetScript("OnEnter", function()
        if not self.owner or not addon.Search.CanRead(self.owner.member) then return end
        GameTooltip:SetOwner(self.owner, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.owner.member.name)
        GameTooltip:AddLine("Left-click: Blizzard member panel / right-click: Blizzard menu", 1, 1, 1)
        GameTooltip:Show()
    end)
    p:SetScript("OnMouseWheel", function(_, delta)
        local owner = self.owner
        self:CancelPick()
        if owner and owner.guildLookupWheel then owner.guildLookupWheel(delta) end
    end)
    p:EnableMouseWheel(true)
    p:SetScript("OnUpdate", function()
        -- Only this one visible pick button runs a script, while hovering a name.
        local owner, target = self.owner, self.target
        if restricted() or not within(owner, self.inset) or not owner.member
            or owner.member.name ~= self.identity or not target or not target:IsShown()
            or not addon.Search.CanRead(target.memberInfo) or target.memberInfo.name ~= self.identity then
            self:CancelPick()
        end
    end)
    p:SetScript("PostClick", function(_, button, down)
        local get = C_CVar and C_CVar.GetCVarBool or GetCVarBool
        if (down == true) ~= (get and get("ActionButtonUseKeyDown") == true or false) then return end
        self.clicks = self.clicks + 1
        if button == "RightButton" then self.panel = "right-click forwarded to Blizzard"; return end
        local detail = CommunitiesFrame.GuildMemberDetailFrame
        local a = detail and clean(detail, "memberId")
        local b = detail and clean(detail, "clubId")
        local c = detail and detail.RankDropdown and clean(detail.RankDropdown, "menuGenerator")
        local member = self.target and self.target.memberInfo
        self.panel = a and b and c and addon.Search.CanRead(member) and safe(member.memberId)
            and safe(detail.memberId) and detail.memberId == member.memberId and detail:IsShown()
            and "Blizzard panel open / rank IDs secure" or "secure click delivered / panel not verified"
    end)
end
function B:Install(list)
    self.list, self.box = list, list.ScrollBox
    self:CreatePick()
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function()
        self:CreatePick()
        if self.restorePending then self:Restore() end
    end)
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(self.box, function(_, row, data)
            if self.target == row then self:CancelPick() end -- never retain a recycled binding
            if self.owner and not self.target and safe(data) and addon.Search.CanRead(data.memberInfo)
                and data.memberInfo.name == self.identity then self:Queue() end
        end, self)
    end
end
GuildLookupNativeAPI = {version = "1.4.0", IsNativeParked = function() return B.parked == true end}
