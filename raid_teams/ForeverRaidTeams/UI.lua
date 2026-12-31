local _, addon = ...
local C, M = addon.Core, addon.Model
local UI = {team = 1, selectedGroup = 1, rows = {}, groups = {}, teamButtons = {}, offset = 0, offline = true}
addon.UI = UI
local ROLE_ATLAS = {[1] = "roleicon-tiny-tank", [2] = "roleicon-tiny-healer", [3] = "roleicon-tiny-dps", [4] = "roleicon-tiny-dps"}
local function sound() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
local function label(parent, text, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetText(text)
    f:SetJustifyH("LEFT")
    f:SetWordWrap(false)
    return f
end
local function shade(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints()
    t:SetColorTexture(r, g, b, a)
    return t
end
local function background(frame)
    frame:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = {left = 3, right = 3, top = 3, bottom = 3}})
    frame:SetBackdropColor(0.055, 0.06, 0.07, 0.98)
    frame:SetBackdropBorderColor(0.32, 0.29, 0.22)
end
local function action(parent, text, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", function(self) sound(); fn(self) end)
    return b
end
local function blueAction(parent, text, width, fn, withPlus)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, 22)
    b:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 8, insets = {left = 2, right = 2, top = 2, bottom = 2}})
    local shine = b:CreateTexture(nil, "BORDER")
    shine:SetColorTexture(0.55, 0.8, 1, 0.16)
    shine:SetPoint("TOPLEFT", 3, -3); shine:SetPoint("TOPRIGHT", -3, -3); shine:SetHeight(7)
    local hasPlus = withPlus ~= false
    b.caption = label(b, text, "GameFontHighlightSmall"); b.caption:SetJustifyH("CENTER")
    b.plusLabel = label(b, hasPlus and "+" or "", "GameFontHighlight"); b.plusLabel:SetShown(hasPlus)
    local function paint()
        local enabled = b:IsEnabled()
        if not enabled then
            b:SetBackdropColor(0.07, 0.11, 0.16, 1); b:SetBackdropBorderColor(0.17, 0.25, 0.33, 1)
        elseif b.pressed then
            b:SetBackdropColor(0.035, 0.17, 0.32, 1); b:SetBackdropBorderColor(0.2, 0.5, 0.8, 1)
        elseif b.hovered then
            b:SetBackdropColor(0.08, 0.35, 0.61, 1); b:SetBackdropBorderColor(0.5, 0.8, 1, 1)
        else
            b:SetBackdropColor(0.055, 0.24, 0.45, 1); b:SetBackdropBorderColor(0.25, 0.6, 0.92, 1)
        end
        b.caption:SetTextColor(enabled and 0.87 or 0.46, enabled and 0.95 or 0.53, enabled and 1 or 0.61)
        b.plusLabel:SetTextColor(enabled and 0.72 or 0.46, enabled and 0.9 or 0.53, enabled and 1 or 0.61)
        shine:SetAlpha(enabled and 1 or 0.3)
        local y = b.pressed and enabled and -1 or 0
        b.caption:ClearAllPoints(); b.caption:SetPoint("CENTER", b, "CENTER", hasPlus and 5 or 0, y)
        b.plusLabel:ClearAllPoints(); b.plusLabel:SetPoint("LEFT", 10, y)
    end
    b:SetScript("OnEnter", function() b.hovered = true; paint() end)
    b:SetScript("OnLeave", function() b.hovered, b.pressed = false, false; paint() end)
    b:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then b.pressed = true; paint() end end)
    b:SetScript("OnMouseUp", function() b.pressed = false; paint() end)
    b:SetScript("OnEnable", paint); b:SetScript("OnDisable", paint)
    b:SetScript("OnHide", function() b.hovered, b.pressed = false, false; paint() end)
    b:SetScript("OnClick", function() sound(); fn() end)
    paint()
    return b
end
local function flat(parent, text, fn)
    local b = CreateFrame("Button", nil, parent)
    b.text = label(b, text)
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -8, 0)
    b.fill = shade(b, 1, 0.8, 0.35, 0.12)
    b.fill:Hide()
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b:SetScript("OnClick", function(self) sound(); fn(self) end)
    return b
end
local function short(name) return name:match("^(.-)%-") or name end
local function externalTag(parent, nameLabel)
    local t = label(parent, "(ext.)", "GameFontHighlightSmall")
    t:SetSize(30, 12); t:SetPoint("LEFT", nameLabel, "RIGHT", 4, 0)
    t:SetTextColor(0.55, 0.75, 0.94); t:Hide()
    return t
end
local function presenceDot(parent)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(6, 6); t:SetPoint("LEFT", 4, 0)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t); t:AddMaskTexture(mask); t:Hide()
    return t
end
local function presenceStyle(online)
    if online == true then return "Online", 0.3, 0.9, 0.45 end
    if online == false then return "Offline", 0.48, 0.48, 0.48 end
    return "Online status unknown", 0.9, 0.68, 0.3
end
local function setPresenceDot(texture, online)
    local _, r, g, b = presenceStyle(online)
    texture:SetColorTexture(r, g, b, 1); texture:Show()
end
local function readable(value) return not issecretvalue or not issecretvalue(value) end
function UI:PlayerOnline(name)
    if not readable(name) then return nil end
    local canonical = C:Canonical(name)
    if not canonical then return nil end
    local live = self.livePresence and self.livePresence[canonical:lower()]
    if live ~= nil then return live end
    local member = C:Resolve(name)
    if member and readable(member.online) and type(member.online) == "boolean" then return member.online end
end
function UI:RefreshPresence()
    local live = self.livePresence or {}
    self.livePresence = live
    for key in pairs(live) do live[key] = nil end
    if not UnitFullName or not UnitIsConnected or not GetNumGroupMembers or not IsInRaid then return end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
    local ok, raid = pcall(IsInRaid)
    if not ok or not readable(raid) then return end
    local countOK, count = pcall(GetNumGroupMembers)
    if not countOK or not readable(count) or not M.Integer(count, 0, 40) then return end
    local function readUnit(unit)
        local success, character, realm = pcall(UnitFullName, unit)
        if not success or not readable(character) or not readable(realm) or type(character) ~= "string"
            or (realm ~= nil and type(realm) ~= "string") then return end
        local connectedOK, connected = pcall(UnitIsConnected, unit)
        if not connectedOK or not readable(connected) or type(connected) ~= "boolean" then return end
        local name = C:Canonical(realm and realm ~= "" and (character .. "-" .. realm) or character)
        if name and M.CleanText(name, 96) then live[name:lower()] = connected end
    end
    readUnit("player")
    for i = 1, raid and count or math.min(4, math.max(0, count - 1)) do
        readUnit((raid and "raid" or "party") .. i)
    end
end
function UI:RefreshPresenceIcons()
    for slot, row in ipairs(self.rows) do
        local r = self:Record(slot)
        if r then setPresenceDot(row.online, self:PlayerOnline(r[3])) else row.online:Hide() end
    end
    if self.drag and self.dragGhost then
        setPresenceDot(self.dragGhost.online, self:PlayerOnline(self.drag.record[3]))
    end
end
local function urlEncode(text)
    return (text:gsub("([^A-Za-z0-9._~%-])", function(c) return ("%%%02X"):format(c:byte()) end))
end
function UI:ArmoryURL(name, region, search)
    if (region ~= "eu" and region ~= "us") or not M.CleanText(name, 96) then return nil end
    name = short(name):match("^%s*(.-)%s*$")
    if name == "" then return nil end
    local base = "https://worldofwarcraft.blizzard.com/en-us/forever/" .. region .. "/armory/character"
    if search or name:find("[^A-Za-z0-9 ]") then return base .. "?q=" .. urlEncode(name) end
    return base .. "/" .. urlEncode(name:lower():gsub("%s+", "-"))
end
local function classInfo(id) return id and C_CreatureInfo.GetClassInfo(id) end
local function className(id)
    local info = classInfo(id)
    return info and info.className or "Unknown"
end
local function classColor(id)
    local info = classInfo(id)
    local color = info and RAID_CLASS_COLORS[info.classFile]
    return color and color.r or 1, color and color.g or 1, color and color.b or 1
end
local function setIcon(texture, id, spec)
    local asset = M.SpecIcon(id, spec)
    if asset and texture:SetTexture(asset) then texture:SetTexCoord(0, 1, 0, 1); texture:Show(); return end
    texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    local info = classInfo(id)
    local coords = info and CLASS_ICON_TCOORDS[info.classFile]
    texture:SetShown(coords ~= nil)
    if coords then texture:SetTexCoord(unpack(coords)) end
end
local function setRoleIcon(texture, role)
    local atlas = ROLE_ATLAS[role]
    texture:SetShown(atlas ~= nil)
    if atlas then texture:SetAtlas(atlas) end
end
local function specName(classID, spec) return M.specs[classID] and M.specs[classID][spec] or "Spec not set" end
local function effectiveSpec(record)
    if record[6] > 0 then return record[6] end
    local member = C:Resolve(record[3])
    local report = member and C.db.profiles[member.name]
    return report and report[1] == record[4] and report[2] or 0
end
local function dropdown(parent, choices, current, choose)
    local b = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    b:SetSize(170, 24)
    b:SetupMenu(function(_, root)
        for _, entry in ipairs(choices()) do
            root:CreateRadio(entry[2], function(value) return current() == value end,
                function(value) choose(value) end, entry[1])
        end
    end)
    return b
end
function UI:Message(text)
    self.notice = text
    if self.status then self.status:SetText(text) end
end
local function groupName(slot)
    return slot>M.SLOTS and "Bench" or "Group "..math.ceil(slot/5)
end
function UI:FindEmpty(group)
    if not C.db then return nil end
    for slot = (group - 1) * 5 + 1, group * 5 do
        local r = C.db.records[M.SlotKey(self.team,slot)]
        if not r or r[3] == "" then return slot end
    end
end
function UI:AssignmentSlot()
    if not C.db then return nil end
    if self.selectedSlot and not self:Record(self.selectedSlot) then return self.selectedSlot end
    if self.selectedGroup==M.BENCH then return self:FindEmpty(M.BENCH) end
    for offset = 0, M.GROUPS - 1 do
        local group = (self.selectedGroup - 1 + offset) % M.GROUPS + 1
        local slot = self:FindEmpty(group)
        if slot then return slot end
    end
end
function UI:Record(slot)
    local r = C.db and C.db.records[M.SlotKey(self.team,slot)]
    return r and r[3] ~= "" and r or nil
end
function UI:ClearCandidates()
    self.matches = nil
    if self.browser then
        self.browser.list:Hide()
        for _, b in ipairs(self.browser.rows) do b.member = nil; b:Hide() end
    end
end
function UI:CloseEditor()
    self.stonePick = nil
    if self.stonePrompt then self.stonePrompt:Hide() end
    self.selectedSlot, self.draft, self.autoRequest = nil, nil, nil
    self:CloseArmory()
    if self.inspector then self:RefreshPlayerDetails(nil); self.inspector:Hide() end
end
function UI:SelectGroup(group)
    self:ClearCandidates()
    self:CloseEditor()
    self.selectedGroup, self.offset = group, 0
    self.notice = nil
    self:Refresh()
end
function UI:Edit(slot)
    if not M.Integer(slot, 1, M.ROSTER_SLOTS) then return end
    self:CloseEditor()
    self.selectedSlot, self.selectedGroup = slot, math.ceil(slot / 5)
    self.notice = nil
    self:Refresh()
    if not self:Record(slot) and C:CanEdit() then
        self.browser.search:SetFocus()
        if not self.browser.list:IsShown() then self:Candidates() end
    end
end
function UI:FullMessage()
    return self.selectedGroup==M.BENCH and "Bench is full (5/5)" or "This team is full (20/20)"
end
function UI:Assign(member)
    if not C:CanEdit() then return end
    local target = self:AssignmentSlot()
    if not target then self:Message(self:FullMessage()); return end
    GameTooltip:Hide()
    local profile = C.db.profiles[member.name]
    local previous = self.selectedSlot
    self.selectedSlot = nil
    -- Keep following the owner's report until an officer explicitly plans a spec.
    local ok, reason = C:SaveSlot(self.team, target, member.name, member.classID,
        profile and profile[3] or 0, 0)
    if not ok then self.selectedSlot = previous; self:Message(reason); return end
    self.selectedSlot, self.draft = nil, nil
    self.selectedGroup = math.ceil(target / 5)
    self.notice = "Added " .. short(member.name) .. " to " .. groupName(target)
    self.browser.search:ClearFocus()
    self:ClearCandidates()
    self:Refresh()
end
function UI:Apply(field, value)
    local d = self.draft
    if not d then return end
    self.autoRequest = nil
    local classID, role, spec = d.classID, d.role, d.spec
    if field == "role" then
        local ok, reason = C:SetRole(d.name, math.min(value, 3))
        self:Message(ok and "Shared role saved" or reason)
        return
    end
    if not C:CanEdit() then return end
    if field == "offSpec" then
        local ok, reason = C:SetOffSpec(d.name, d.classID, value)
        self:Message(ok and "Off-spec saved" or reason); return
    end
    if field == "classID" then classID, spec = value, 0
    elseif field == "spec" then
        spec = value
        if role == 0 then role = M.DefaultRole(classID, spec) end
    end
    local ok, reason = C:SaveSlot(self.team, d.slot, d.name, classID, role, spec)
    if not ok then self:Message(reason) else self:Message("Assignment saved") end
end
function UI:Move(group)
    if not self.draft or not C:CanEdit() then return end
    local target = self:FindEmpty(group)
    if not target then self:Message("Group " .. group .. " is full"); return end
    local d = self.draft
    local ok, reason = C:SaveSlot(self.team, target, d.name, d.classID, d.role, d.spec)
    if ok then self:Edit(target) else self:Message(reason) end
end
function UI:RowMenu(row, slot)
    local team, record = self.team, self:Record(slot)
    if not record or not addon.Roster then return end
    addon.Roster:Menu(row, record[3], function(root)
        if C:CanEdit() then root:CreateButton("Remove from team", function()
            if not C:CanEdit() then return end
            if self.team ~= team or self:Record(slot) ~= record then self:Message("Assignment changed; open the menu again"); return end
            if C:RemoveSlot(team, slot) then
                sound(); self:CloseEditor(); self:Refresh(); self:Message("Removed " .. short(record[3]) .. " from this team")
            end
        end) end
    end)
end
local function screenRect(frame)
    if not frame:IsVisible() then return nil end
    local left, bottom, width, height = frame:GetRect()
    if not left or not bottom or not width or not height or width <= 0 or height <= 0 then return nil end
    local scale = frame:GetEffectiveScale()
    return left * scale, bottom * scale, width * scale, height * scale
end
local function inside(frame, x, y, padding)
    local left, bottom, width, height = screenRect(frame)
    if not left then return false end
    local p = padding or 0
    return x >= left - p and x <= left + width + p and y >= bottom - p and y <= bottom + height + p,
        bottom + height / 2
end
function UI:UpdateMoveCursor()
    local active = self.drag ~= nil
    if active then SetCursor("UI_MOVE_CURSOR"); self.ownsMoveCursor = true
    elseif self.ownsMoveCursor then SetCursor(nil); self.ownsMoveCursor = nil end
end
function UI:ResumeRowHover(slot)
    local x, y = GetCursorPosition()
    if slot and inside(self.rows[slot], x, y) then self.hoverSlot = slot end
    self:UpdateMoveCursor()
end
function UI:DropAt(x, y)
    local target, closest
    for slot, row in ipairs(self.rows) do
        local hit, center = inside(row, x, y, 2)
        if hit and (not closest or math.abs(y - center) < closest) then
            target, closest = slot, math.abs(y - center)
        end
    end
    if target then return target end
    for group, card in ipairs(self.groups) do
        if inside(card, x, y) then
            target = self:FindEmpty(group)
            if not target and self.drag and math.ceil(self.drag.source / 5) == group then target = self.drag.source end
            return target, not target and group or nil
        end
    end
end
function UI:PreviewDrop(target, blocked)
    local mode = target and (self:Record(target) and "swap" or "move") or "cancel"
    if self.drag and target == self.drag.source then mode = "stay" end
    if target == self.dropTarget and blocked == self.blockedGroup and mode == self.dropMode then return end
    if self.dropTarget then self.rows[self.dropTarget].drop:Hide() end
    if self.blockedGroup then self.groups[self.blockedGroup].drop:Hide() end
    self.dropTarget, self.blockedGroup, self.dropMode = target, blocked, mode
    if blocked then
        self.groups[blocked].drop:Show()
        self:Message("Group is full. Drop on a player to swap.")
    elseif target and mode ~= "stay" then
        local overlay = self.rows[target].drop
        overlay:SetColorTexture(mode == "swap" and 1 or 0.2, 0.8, mode == "swap" and 0.2 or 0.5, 0.24)
        overlay:Show()
        local r = self:Record(target)
        self:Message(r and ("Swap with " .. short(r[3])) or
            ("Move to " .. groupName(target) .. ", position " .. ((target - 1) % 5 + 1)))
    else self:Message(mode == "stay" and "Release to leave in place" or "Release outside the roster to cancel") end
end
function UI:ArmDrag(slot)
    local r = self:Record(slot)
    if not C:CanEdit() or not r then return end
    local left, bottom = screenRect(self.rows[slot])
    if not left then return end
    local x, y = GetCursorPosition()
    self.pendingGrab = {source = slot, team = self.team, x = x - left, y = y - bottom, record = r, startX = x, startY = y}
    if not self.dragStartWatcher then self.dragStartWatcher = CreateFrame("Frame", nil, UIParent or self.panel) end
    self.dragStartWatcher:SetScript("OnUpdate", function()
        local grab = self.pendingGrab
        if not grab or not C:CanEdit() or (IsMouseButtonDown and not IsMouseButtonDown("LeftButton")) then self:CancelDrag(); return end
        local mx, my = GetCursorPosition()
        if (mx - grab.startX)^2 + (my - grab.startY)^2 >= 9 then self:BeginDrag(grab.source) end
    end)
    self.dragStartWatcher:Show()
end
function UI:CancelDrag()
    local drag = self.drag
    self.drag, self.pendingGrab, self.hoverSlot = nil, nil, nil
    if self.dragStartWatcher then self.dragStartWatcher:SetScript("OnUpdate", nil); self.dragStartWatcher:Hide() end
    if self.dragGhost then self.dragGhost:SetScript("OnUpdate", nil); self.dragGhost:Hide() end
    if self.dropTarget then self.rows[self.dropTarget].drop:Hide() end
    if self.blockedGroup then self.groups[self.blockedGroup].drop:Hide() end
    self.dropTarget, self.dropMode, self.blockedGroup = nil, nil, nil
    if drag and self.rows[drag.source] then
        self.rows[drag.source]:SetAlpha(1)
    end
    self:UpdateMoveCursor()
end
function UI:BeginDrag(slot)
    if self.drag then return end
    local r = self:Record(slot)
    if not C:CanEdit() or not r then return end
    self.rowClickTarget = nil
    local grab = self.pendingGrab
    if grab and (grab.source ~= slot or grab.team ~= self.team) then grab = nil end
    self:CancelDrag()
    if grab and (grab.record[1] ~= r[1] or grab.record[2] ~= r[2]) then self:Message("Assignment changed. Try dragging again."); return end
    local source, root = self.rows[slot], UIParent or self.panel
    self:ClearCandidates()
    if self.inspector:IsShown() then self:CloseEditor(); self:Refresh() end
    local sourceScale = source:GetEffectiveScale()
    self.drag = {team = self.team, source = slot, record = r,
        x = grab and grab.x or source:GetWidth() * sourceScale / 2,
        y = grab and grab.y or source:GetHeight() * sourceScale / 2}
    if not self.dragGhost then
        local ghost = CreateFrame("Frame", nil, root, "BackdropTemplate")
        self.dragGhost = ghost
        ghost:SetFrameStrata("TOOLTIP"); ghost:EnableMouse(false); background(ghost)
        ghost:SetAlpha(0.94)
        ghost:SetBackdropBorderColor(0.85, 0.67, 0.28, 1)
        for i = 1, 2 do
            local spread = 3 - i
            local shadow = ghost:CreateTexture(nil, "BACKGROUND", nil, -8 + i)
            shadow:SetColorTexture(0, 0, 0, i == 1 and 0.16 or 0.28)
            shadow:SetPoint("TOPLEFT", -spread * 2, -spread * 2)
            shadow:SetPoint("BOTTOMRIGHT", spread * 4, -spread * 4)
        end
        ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
        ghost.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        ghost.icon:SetPoint("LEFT", 16, 0)
        ghost.role = ghost:CreateTexture(nil, "ARTWORK")
        ghost.role:SetPoint("RIGHT", -4, 0)
        ghost.text = label(ghost, "")
        ghost.text:SetPoint("LEFT", 38, 0); ghost.text:SetPoint("RIGHT", -28, 0)
        ghost.online = presenceDot(ghost)
        ghost.external = externalTag(ghost, ghost.text)
        ghost.spec = label(ghost, "", "GameFontDisableSmall")
        ghost.spec:SetPoint("BOTTOMLEFT", 38, 2); ghost.spec:SetPoint("BOTTOMRIGHT", -28, 2); ghost.spec:SetHeight(10)
    end
    self.dragGhost:SetScale(sourceScale / root:GetEffectiveScale())
    self.dragGhost:SetSize(source:GetSize())
    self.dragGhost.icon:SetSize(source.icon:GetSize())
    self.dragGhost.role:SetSize(source.role:GetSize())
    self.dragGhost.text:ClearAllPoints()
    local external = not C:Resolve(r[3])
    local nameRight = external and -62 or -28
    self.dragGhost.external:SetShown(external)
    if source.spec:IsShown() then
        self.dragGhost.text:SetPoint("TOPLEFT", 38, -2); self.dragGhost.text:SetPoint("TOPRIGHT", nameRight, -2)
    else
        self.dragGhost.text:SetPoint("LEFT", 38, 0); self.dragGhost.text:SetPoint("RIGHT", nameRight, 0)
    end
    self.dragGhost.text:SetHeight(12)
    local spec = effectiveSpec(r)
    self.dragGhost.spec:SetText(specName(r[4], spec)); self.dragGhost.spec:SetShown(source.spec:IsShown())
    setIcon(self.dragGhost.icon, r[4], spec)
    setRoleIcon(self.dragGhost.role, C:RoleFor(r[3]))
    self.dragGhost.text:SetText(short(r[3]))
    self.dragGhost.text:SetTextColor(classColor(r[4]))
    setPresenceDot(self.dragGhost.online, self:PlayerOnline(r[3]))
    self.rows[slot]:SetAlpha(0.28)
    GameTooltip:Hide()
    local function follow()
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:EndDrag(); return end
        local x, y = GetCursorPosition()
        local scale = self.dragGhost:GetEffectiveScale()
        self.dragGhost:ClearAllPoints()
        self.dragGhost:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", (x - self.drag.x) / scale, (y - self.drag.y) / scale)
        self:PreviewDrop(self:DropAt(x, y))
        self:UpdateMoveCursor()
    end
    self.dragGhost:SetScript("OnUpdate", follow)
    follow(); self.dragGhost:Show()
end
function UI:EndDrag(target)
    local drag = self.drag
    if not drag then return end
    local blocked
    if not target then target, blocked = self:DropAt(GetCursorPosition()) end
    self:CancelDrag()
    self.ignoreClickUntil = GetTime() + 0.2
    if not target or drag.team ~= self.team then self:Message(blocked and "Group is full. Drop on a player to swap." or "Move cancelled"); return end
    if target == drag.source then self:ResumeRowHover(target); self:Message("Position unchanged"); return end
    local swapped = self:Record(target) ~= nil
    local ok, reason = C:MoveSlot(self.team, drag.source, target, drag.record)
    if ok then
        if self.selectedSlot == drag.source then self.selectedSlot = target
        elseif self.selectedSlot == target then self.selectedSlot = drag.source end
        self.selectedGroup = target>M.SLOTS and math.ceil(drag.source/5) or math.ceil(target/5)
        sound(); self:Refresh(); self:ResumeRowHover(target); self:Message(swapped and "Players swapped" or "Player moved")
    else self:Message(reason) end
end
function UI:UseReport()
    local d = self.draft
    if not d or not C:CanEdit() then return end
    local member = C:Resolve(d.name)
    if member and member.online then
        self.autoRequest = {name = d.name, at = C:WallTime(), slot = d.slot}
        self:Message("Requesting " .. short(d.name) .. "'s spec. They need this addon.")
        C.sync:RequestProfile(d.name)
    else
        local p = C.db.profiles[d.name]
        if not p then self:Message("No cached spec. Choose a spec manually."); return end
        local ok, reason = C:SaveSlot(self.team, d.slot, d.name, p[1], p[3], p[2])
        self:Message(ok and "Applied cached player report" or reason)
    end
end
function UI:Candidates()
    if not self.browser or not self.browser:IsVisible() then self:ClearCandidates(); return end
    for _,b in ipairs(self.browser.rows) do b.member=nil; b:Hide() end
    local search = self.browser.search:GetText():lower()
    local assigned, matches = {}, {}
    for slot = 1, M.ROSTER_SLOTS do
        local r = self:Record(slot)
        if r then assigned[(C:Canonical(r[3]) or r[3]):lower()] = true end
    end
    -- Online players first; assigned players are omitted from this team's pool.
    for pass = 1, self.offline and 2 or 1 do
        for _, member in ipairs(C.ordered) do
            if member.online == (pass == 1) and not assigned[member.name:lower()]
                and (member.name:lower():find(search, 1, true) or className(member.classID):lower():find(search, 1, true)) then
                matches[#matches + 1] = member
            end
        end
    end
    self.matches = matches
    local visible = self.browser.visibleRows or 6
    self.offset = math.max(0, math.min(self.offset or 0, math.max(0, #matches - visible)))
    self.cursor = math.max(self.offset+1,math.min(self.cursor or 1,self.offset+visible,#matches))
    for i, b in ipairs(self.browser.rows) do
        local member = i <= visible and matches[self.offset + i]
        if member then
            b.member = member
            b.highlight:SetShown(self.offset+i==self.cursor)
            b.name:SetText(short(member.name))
            b.name:SetTextColor(classColor(member.classID))
            b.detail:SetText(className(member.classID) .. (member.online and "" or " / offline"))
            local class, spec = C:SpecFor(member.name)
            setIcon(b.icon, class or member.classID, spec)
            b.plus:SetShown(C:CanEdit())
            b:Show()
        end
    end
    self.browser.range:SetText(#matches == 0 and "No available players" or
        ("%d-%d of %d"):format(self.offset + 1, math.min(self.offset + visible, #matches), #matches))
    self.settingScroll = true
    self.browser.scroll:SetMinMaxValues(0, math.max(1, #matches - visible))
    self.browser.scroll:SetValue(self.offset)
    self.browser.scroll:SetEnabled(#matches > visible)
    self.browser.scroll:SetAlpha(#matches > visible and 1 or 0.25)
    self.settingScroll = false
    self.browser.addGuest:SetEnabled(C:CanEdit() and self:AssignmentSlot() ~= nil)
    self.browser.list:Show()
end
function UI:CloseGuest()
    local f = self.guestDialog
    if not f then return end
    f.team, f.db, f.guild, f.author, f.classID = nil, nil, nil, nil, nil
    f.edit:SetText(""); f.edit:ClearFocus(); f.error:SetText(""); f:Hide()
end
function UI:CloseArmory()
    local f = self.armoryDialog
    if not f then return end
    f.name, f.url, f.search, f.searchOnly = nil, nil, nil, nil
    f.edit:SetText(""); f.edit:ClearFocus(); f.title:SetText("Armory link"); f:Hide()
end
function UI:RefreshArmoryLink()
    local f = self.armoryDialog
    f.url = self:ArmoryURL(f.name, self.armoryRegion, f.search)
    f.edit:SetText(f.url or "")
    f.hint:SetText(f.url and "Ctrl+C to copy, then paste into your browser." or "Choose a region, then copy the link with Ctrl+C.")
    f.fallback:SetEnabled(not f.searchOnly)
    f.fallback:SetText(f.searchOnly and "Name search" or (f.search and "Profile link" or "Search by name"))
    if f.url then f.edit:SetFocus(); f.edit:HighlightText() end
end
function UI:ShowArmory(name)
    if addon.Schedule then addon.Schedule:Close() end
    if not self.active or not M.CleanText(name, 96) or name == "" then return end
    self.rowClickTarget = nil
    self:CancelDrag(); self:CloseGuest(); self:CloseClearConfirmation()
    self.browser.search:ClearFocus(); GameTooltip:Hide()
    if self.renameBox then self.renameBox:Hide(); self.renameBox.edit:ClearFocus() end
    if not self.armoryDialog then
        local f = CreateFrame("Frame", nil, self.panel); self.armoryDialog = f
        f:Hide(); f:SetAllPoints(self.panel); f:SetFrameStrata("DIALOG")
        f:EnableMouse(true); f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", function() end)
        shade(f, 0, 0, 0, 0.55)
        local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
        box:SetSize(450, 154); box:SetPoint("CENTER"); box:EnableMouse(true); background(box)
        f.title = label(box, "Armory link", "GameFontNormal")
        f.title:SetPoint("TOPLEFT", 16, -15); f.title:SetWidth(280)
        f.region = dropdown(box, function() return {{"eu", "Europe"}, {"us", "Americas"}} end,
            function() return self.armoryRegion end, function(value)
                self.armoryRegion = value; f.region:SetDefaultText(value == "eu" and "Europe" or "Americas"); self:RefreshArmoryLink()
            end)
        f.region:SetSize(120, 24); f.region:SetPoint("TOPRIGHT", -14, -9)
        f.hint = label(box, ""); f.hint:SetPoint("TOPLEFT", 16, -44)
        f.edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        f.edit:SetSize(410, 24); f.edit:SetPoint("TOPLEFT", 20, -69); f.edit:SetAutoFocus(false); f.edit:SetMaxLetters(600)
        f.edit:SetScript("OnEditFocusGained", function(edit) edit:HighlightText() end)
        f.edit:SetScript("OnEscapePressed", function() self:CloseArmory() end)
        f.fallback = action(box, "Search by name", 150, function() f.search = not f.search; self:RefreshArmoryLink() end)
        f.fallback:SetPoint("BOTTOMLEFT", 16, 14)
        f.close = action(box, "Close", 110, function() self:CloseArmory() end); f.close:SetPoint("BOTTOMRIGHT", -16, 14)
    end
    if not self.armoryRegion then
        local getRegion = GetCurrentRegion
        local ok, region = pcall(function() return getRegion and getRegion() end)
        if ok then self.armoryRegion = region == 3 and "eu" or (region == 1 and "us" or nil) end
        if not self.armoryRegion then
            local get = C_CVar and C_CVar.GetCVar or GetCVar
            local success, portal = pcall(function() return get and get("portal") end)
            if success and type(portal) == "string" and (portal:lower() == "eu" or portal:lower() == "us") then self.armoryRegion = portal:lower() end
        end
    end
    local f = self.armoryDialog
    f.name = name
    f.searchOnly = short(name):find("[^A-Za-z0-9 ]") ~= nil
    f.search = f.searchOnly
    f.title:SetText(short(name) .. " / Armory")
    f.region:SetDefaultText(self.armoryRegion == "eu" and "Europe" or (self.armoryRegion == "us" and "Americas" or "Choose region"))
    f:Show(); self:RefreshArmoryLink()
end
local function circle(parent, blue)
    local b = CreateFrame("Button", nil, parent)
    b.rim = b:CreateTexture(nil, "BACKGROUND"); b.rim:SetAllPoints()
    local function resetRim()
        if blue then b.rim:SetColorTexture(0.16, 0.55, 0.95, 1)
        else b.rim:SetColorTexture(0.45, 0.4, 0.28, 1) end
    end
    resetRim()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    local inset = blue and 3 or 2
    b.icon:SetPoint("TOPLEFT", inset, -inset); b.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    for _, texture in ipairs({b.rim, b.icon}) do
        local mask = b:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(texture); texture:AddMaskTexture(mask)
    end
    b.empty = label(b, "+", "GameFontNormal"); b.empty:SetPoint("CENTER")
    b:SetScript("OnLeave", function() resetRim(); GameTooltip:Hide() end)
    b:SetScript("OnHide", resetRim)
    return b
end
function UI:RefreshPlayerDetails(name)
    local f = self.inspector
    if not f or not f.details then return end
    local r = name and C:ProfessionFor(name)
    local member = name and C:Resolve(name)
    local editable = member and M.CanSetRole(C.me, member.guid)
    local first, second = M.ProfessionOrder(r)
    for i = 1, 2 do
        local b = f.details[i]
        local profession = r and M.professionByID[r[i == 1 and first or second]]
        b.icon:SetShown(profession ~= nil); b.empty:SetShown(profession == nil)
        if profession then b.icon:SetTexture(profession.icon) else b.icon:SetTexture(nil) end
        b.empty:SetTextColor(editable and 0.4 or 0.5, editable and 0.87 or 0.5, editable and 0.53 or 0.5)
    end
end
local stoneIcon = "Interface\\AddOns\\ForeverRaidTeams\\VioletGemHD.tga"
function UI:RefreshTeamCounts()
    local count, missing, warlocks, seen = 0, 0, 0, {}
    for slot = 1, M.SLOTS do
        local r = self:Record(slot)
        if r then
            local member = C:Resolve(r[3])
            local key = member and member.guid or r[3]:lower()
            if not seen[key] then
                seen[key] = true
                if r[4] == 9 then warlocks = warlocks + 1 end
                local p = C:ProfessionFor(r[3])
                if p and (p[3] == 202 or p[5] == 202) then count = count + 1
                elseif not p or p[3] == 0 or p[5] == 0 then missing = missing + 1 end
            end
        end
    end
    self.engineers.count, self.engineers.missing = count, missing
    self.engineers.warlocks = warlocks
end
function UI:RequestGuest()
    if addon.Schedule then addon.Schedule:Close() end
    if not self.active or not C:CanEdit() then return end
    if not self:AssignmentSlot() then self:Message(self:FullMessage()); return end
    self:ClearCandidates()
    self:CancelDrag(); self:CloseArmory(); self:CloseClearConfirmation(); GameTooltip:Hide(); self.browser.search:ClearFocus()
    if self.renameBox then self.renameBox:Hide(); self.renameBox.edit:ClearFocus() end
    if not self.guestDialog then
        local f = CreateFrame("Frame", nil, self.panel); self.guestDialog = f
        f:Hide(); f:SetAllPoints(self.panel); f:SetFrameStrata("DIALOG")
        f:EnableMouse(true); f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", function() end)
        shade(f, 0, 0, 0, 0.55)
        local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
        box:SetSize(360, 206); box:SetPoint("CENTER"); box:EnableMouse(true); background(box)
        label(box, "Add guest", "GameFontNormalLarge"):SetPoint("TOPLEFT", 16, -14)
        label(box, "Name"):SetPoint("TOPLEFT", 16, -47)
        f.edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        f.edit:SetSize(266, 22); f.edit:SetPoint("TOPLEFT", 76, -40); f.edit:SetAutoFocus(false); f.edit:SetMaxLetters(96)
        f.edit:SetScript("OnEscapePressed", function() self:CloseGuest() end)
        f.edit:SetScript("OnEnterPressed", function() self:SaveGuest() end)
        f.edit:SetScript("OnTextChanged", function() if f.error then f.error:SetText("") end end)
        label(box, "Class"):SetPoint("TOPLEFT", 16, -82)
        f.class = dropdown(box, function()
            local choices = {}; for _, id in ipairs(M.classes) do choices[#choices + 1] = {id, className(id)} end
            return choices
        end, function() return f.classID end, function(id)
            f.classID = id; f.class:SetDefaultText(className(id)); f.error:SetText("")
        end)
        f.class:SetSize(266, 24); f.class:SetPoint("TOPLEFT", 76, -74)
        local hint = label(box, "Name or Name-Realm. Set role and spec after adding.", "GameFontDisableSmall")
        hint:SetPoint("TOPLEFT", 16, -111); hint:SetSize(328, 30); hint:SetWordWrap(true)
        f.error = label(box, ""); f.error:SetPoint("TOPLEFT", 16, -143); f.error:SetSize(328, 20); f.error:SetTextColor(1, 0.35, 0.35)
        f.save = blueAction(box, "Add guest", 154, function() self:SaveGuest() end); f.save:SetPoint("BOTTOMLEFT", 16, 14)
        f.cancel = action(box, "Cancel", 154, function() self:CloseGuest() end); f.cancel:SetPoint("BOTTOMRIGHT", -16, 14)
    end
    local f = self.guestDialog
    f.team, f.db, f.guild, f.author, f.classID = self.team, C.db, C.guild, C.me.guid, nil
    f.class:SetDefaultText("Choose class"); f.error:SetText("")
    f.edit:SetText(self.browser.search:GetText()); f:Show(); f.edit:SetFocus()
end
function UI:SaveGuest()
    local f = self.guestDialog
    if not f or not f:IsVisible() then return end
    if not C:CanEdit() or f.team ~= self.team or f.db ~= C.db or f.guild ~= C.guild or f.author ~= C.me.guid then self:CloseGuest(); return end
    local name = C:GuestName(f.edit:GetText())
    if not name then f.error:SetText("Enter a player name, optionally Name-Realm"); return end
    local member = C:Resolve(name)
    local classID = member and member.classID or f.classID
    if not M.specs[classID] then f.error:SetText("Choose their class first"); return end
    for slot = 1, M.ROSTER_SLOTS do
        local r = self:Record(slot)
        if r and C:Canonical(r[3]):lower() == name:lower() then f.error:SetText("That player is already in this team"); return end
    end
    local target = self:AssignmentSlot()
    if not target then f.error:SetText(self:FullMessage()); return end
    local ok, why = C:SaveSlot(self.team, target, name, classID, 0, 0, true)
    if not ok then f.error:SetText(why); return end
    self:CloseGuest(); self:Edit(target); self:Message("Added " .. short(name) .. " / set role and spec here")
end
function UI:CreateBrowser()
    local b = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
    self.browser = b
    background(b)
    local list = CreateFrame("Frame", nil, b, "BackdropTemplate")
    b.list = list
    list:Hide()
    background(list)
    list:SetFrameStrata("DIALOG")
    list:EnableMouse(true)
    list:SetPoint("TOPLEFT", 0, -90)
    list:SetPoint("TOPRIGHT", 0, -90)
    list:SetScript("OnShow", function()
        b.arrow.icon:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
        list:RegisterEvent("GLOBAL_MOUSE_DOWN")
    end)
    list:SetScript("OnHide", function()
        b.arrow.icon:SetTexCoord(0, 1, 0, 1)
        list:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    end)
    list:SetScript("OnEvent", function()
        -- Include the Offline label in the filter's click area.
        if not list:IsMouseOver() and not b.search:IsMouseOver() and not b.offline:IsMouseOver(0,0,0,46) then
            self:ClearCandidates()
            b.search:ClearFocus()
        end
    end)
    b.title = label(b, "Guild members", "GameFontNormal")
    b.title:SetPoint("TOPLEFT", 12, -12)
    b.offline = CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate")
    b.offline:SetSize(20, 20)
    b.offline:SetPoint("TOPRIGHT", -49, -8)
    b.offline:SetHitRectInsets(0,-46,0,0)
    b.offline.Text:SetText("Offline")
    b.offline.Text:SetFontObject("GameFontHighlightSmall")
    b.offline:SetChecked(true)
    b.offline:SetScript("OnClick", function(selfButton)
        sound()
        self.offline, self.offset, self.cursor = selfButton:GetChecked(), 0, 1
        if list:IsShown() then self:Candidates() end
    end)
    b.search = CreateFrame("EditBox", nil, b, "InputBoxTemplate")
    b.search:SetHeight(22)
    b.search:SetPoint("TOPLEFT", 16, -65)
    b.search:SetPoint("TOPRIGHT", -12, -65)
    b.search:SetAutoFocus(false)
    b.search:SetMaxLetters(96)
    b.search:SetTextInsets(4, 43, 0, 0)
    b.hint = label(b.search, "Find name or class", "GameFontDisableSmall")
    b.hint:SetPoint("LEFT", 5, 0)
    b.search:SetScript("OnTextChanged", function()
        b.hint:SetShown(b.search:GetText() == "")
        b.clear:SetShown(b.search:GetText() ~= "")
        self.offset, self.cursor = 0, 1
        self:Candidates()
    end)
    b.search:SetScript("OnMouseDown", function() if not list:IsShown() then self:Candidates() end end)
    b.search:SetScript("OnEditFocusGained", function() if not list:IsShown() then self:Candidates() end end)
    b.search:SetScript("OnEscapePressed", function()
        b.search:SetText(""); b.search:ClearFocus(); self:ClearCandidates()
    end)
    b.search:SetScript("OnArrowPressed", function(_, key)
        if key ~= "UP" and key ~= "DOWN" then return end
        if not self.matches then self:Candidates() end
        if not self.matches or #self.matches == 0 then return end
        self.cursor = (self.cursor - 1 + (key == "UP" and -1 or 1)) % #self.matches + 1
        self.offset = math.max(self.cursor - b.visibleRows, math.min(self.offset, self.cursor - 1))
        self:Candidates()
    end)
    b.search:SetScript("OnTabPressed", function()
        local member = self.matches and self.matches[self.cursor]
        if member then b.search:SetText(member.name) end
    end)
    b.search:SetScript("OnEnterPressed", function()
        local member = self.matches and self.matches[self.cursor]
        if member and C:CanEdit() then self:Assign(member) end
    end)
    b.arrow = CreateFrame("Button", nil, b.search)
    b.arrow:SetSize(22, 22); b.arrow:SetPoint("RIGHT")
    b.arrow.icon = b.arrow:CreateTexture(nil, "ARTWORK")
    b.arrow.icon:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    b.arrow.icon:SetSize(14, 14); b.arrow.icon:SetPoint("CENTER")
    b.arrow:SetScript("OnClick", function()
        if list:IsShown() then
            b.search:ClearFocus()
            self:ClearCandidates()
        else
            b.search:SetFocus()
            if not list:IsShown() then self:Candidates() end
        end
    end)
    b.clear = flat(b.search, "x", function() b.search:SetText(""); b.search:SetFocus() end)
    b.clear:Hide()
    b.clear.text:ClearAllPoints(); b.clear.text:SetPoint("CENTER")
    b.clear:SetSize(20, 20)
    b.clear:SetPoint("RIGHT", b.arrow, "LEFT", 0, 0)
    b.addGuest = blueAction(b, "Add guest...", 150, function() self:RequestGuest() end)
    b.addGuest:SetPoint("TOPLEFT", 12, -34); b.addGuest:SetPoint("TOPRIGHT", -12, -34)
    b.destination = label(b, "", "GameFontDisableSmall")
    b.destination:SetPoint("TOPLEFT", 12, -99)
    b.addGuest:HookScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_TOP"); GameTooltip:AddLine("Add a player outside the guild")
        GameTooltip:AddLine("Enter their name and class. Your search text is prefilled.", 1, 1, 1); GameTooltip:Show()
    end)
    b.addGuest:HookScript("OnLeave", function() GameTooltip:Hide() end)
    b.rows = {}
    for i = 1, 12 do
        local row = CreateFrame("Button", nil, list)
        b.rows[i] = row
        row.highlight = shade(row, 1, .75, .2, .16, "BORDER")
        shade(row, 1, 1, 1, i % 2 == 0 and 0.025 or 0.05)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        row.icon:SetSize(19, 19)
        row.icon:SetPoint("LEFT", 5, 0)
        row.name = label(row, "")
        row.name:SetPoint("TOPLEFT", 29, -3)
        row.name:SetPoint("TOPRIGHT", -26, -3)
        row.name:SetHeight(12)
        row.detail = label(row, "", "GameFontDisableSmall")
        row.detail:SetPoint("BOTTOMLEFT", 29, 3)
        row.detail:SetPoint("BOTTOMRIGHT", -26, 3)
        row.detail:SetHeight(10)
        row.plus = CreateFrame("Button", nil, row)
        row.plus:SetSize(22, 29); row.plus:SetPoint("RIGHT", -1, 0)
        label(row.plus, "+", "GameFontNormal"):SetPoint("CENTER")
        row.plus:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.plus:SetScript("OnClick", function()
            if row.member and C:CanEdit() then sound(); self:Assign(row.member) end
        end)
        row.plus:SetScript("OnEnter", function(button)
            if not row.member then return end
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            local slot = self:AssignmentSlot()
            GameTooltip:AddLine(slot and ("Add " .. row.member.name .. " to " .. groupName(slot)) or self:FullMessage())
            GameTooltip:Show()
        end)
        row.plus:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.guildLookupWheel = function(delta)
            self.offset = math.max(0, self.offset - delta * 3); self:Candidates()
        end
        row:SetScript("OnClick", function(_, mouseButton)
            if not row.member then return end
            if mouseButton == "RightButton" then
                if addon.Roster then addon.Roster:Menu(row, row.member.name) end
            elseif C:CanEdit() then sound(); self:Assign(row.member) end
        end)
        row:SetScript("OnEnter", function()
            if not row.member then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:AddLine(row.member.name)
            if C:CanEdit() then
                local slot = self:AssignmentSlot()
                GameTooltip:AddLine(slot and ("Click name or + to add to " .. groupName(slot)) or self:FullMessage(), 1, 1, 1)
            end
            GameTooltip:AddLine("Right-click for Whisper and player actions", 1, 1, 1)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    b.scroll = CreateFrame("Slider", "ForeverRaidTeamsGuildScrollBar", list, "UIPanelScrollBarTemplate")
    b.scroll:SetPoint("TOPRIGHT", -6, -20)
    b.scroll:SetPoint("BOTTOMRIGHT", -6, 43)
    b.scroll:SetValueStep(1)
    b.scroll:SetObeyStepOnDrag(true)
    b.scroll:SetScript("OnValueChanged", function(_, value)
        if not self.settingScroll then self.offset = math.floor(value + 0.5); self:Candidates() end
    end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        self.offset = (self.offset or 0) - delta * 3
        self:Candidates()
    end)
    b.range = label(list, "", "GameFontDisableSmall")
    b.range:SetPoint("BOTTOMLEFT", 12, 8)
end
function UI:StonePickValid()
    local pick = self.stonePick
    return pick and C:CanEdit() and pick.db == C.db and pick.team == self.team
        and pick.slot == self.selectedSlot and self:Record(pick.slot) == pick.caster
        and C:StoneTarget(self.team,pick.caster[3]) == pick.target
end
function UI:FinishStonePick(slot, clear)
    local pick = self.stonePick
    if not pick then return end
    local target = slot and self:Record(slot)
    if slot and not target then return end
    local valid = self:StonePickValid()
    self.stonePick, self.rowClickTarget = nil, nil
    GameTooltip:Hide()
    if valid and (target or clear) then
        local name = target and target[3]
        if not C:SetStone(self.team,pick.caster[3],name) then self:Message("Could not save Soulstone target") end
    end
    self:Refresh()
end
function UI:CreateInspector()
    local f = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
    self.inspector = f
    background(f)
    f.title = label(f, "Assignment", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -12)
    f.back = flat(f, "< Guild members", function() self:CloseEditor(); self:Refresh(); self:Candidates() end)
    f.back:SetHeight(22)
    f.back:SetPoint("TOPLEFT", 4, -35)
    f.back:SetPoint("TOPRIGHT", -4, -35)
    f.name = label(f, "", "GameFontHighlight")
    f.name:SetJustifyH("CENTER")
    f.name:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    f.name:SetPoint("TOPLEFT", 12, -65)
    f.name:SetPoint("TOPRIGHT", -12, -65)
    f.name:SetHeight(18)
    f.crown = CreateFrame("Button", nil, f, "BackdropTemplate")
    f.crown:SetSize(22, 22); f.crown:SetPoint("LEFT", f.name, "RIGHT", 4, 0)
    f.crown:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f.crown.icon = f.crown:CreateTexture(nil, "ARTWORK"); f.crown.icon:SetSize(18, 18); f.crown.icon:SetPoint("CENTER")
    f.crown.icon:SetDesaturated(true); f.crown.icon:SetVertexColor(0.3, 0.75, 1)
    f.crown:SetScript("OnClick", function()
        if not C:CanEdit() or self.drag or (self.ignoreClickUntil and GetTime() < self.ignoreClickUntil) then return end
        local r = self.selectedSlot and self:Record(self.selectedSlot)
        if not r then return end
        local leader = C:TeamLeader(self.team)
        local selected = leader and leader:lower() == r[3]:lower()
        local ok, why = C:SetTeamLeader(self.team, not selected and r[3] or nil)
        if ok then sound(); self:Message(selected and "Team raid leader cleared" or (short(r[3]) .. " is this team's raid leader"))
        else self:Message(why) end
    end)
    f.crown:SetScript("OnEnter", function()
        local r = self.selectedSlot and self:Record(self.selectedSlot); if not r then return end
        GameTooltip:SetOwner(f.crown, "ANCHOR_TOP")
        GameTooltip:AddLine("Raid Leader")
        GameTooltip:AddLine(C:CanEdit() and (f.crown.selected and "Clear this person's team raid leader assignment." or "Promote this person to team raid leader.") or "Officers and the guild master can change this assignment.", 1, 1, 1, true)
        GameTooltip:AddLine("One raid leader per team. This is the saved roster designation.", 0.7, 0.7, 0.7, true); GameTooltip:Show()
    end)
    f.crown:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.assist = CreateFrame("Button", nil, f, "BackdropTemplate")
    f.assist:SetSize(22, 22); f.assist:SetPoint("TOP", f.crown, "BOTTOM", 0, -4)
    f.assist:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f.assist.icon = f.assist:CreateTexture(nil, "ARTWORK"); f.assist.icon:SetSize(18, 18); f.assist.icon:SetPoint("CENTER")
    f.assist.icon:SetTexture("Interface\\Icons\\Ability_Warrior_CommandingShout")
    f.assist:SetScript("OnClick", function()
        if not C:CanEdit() or self.drag or (self.ignoreClickUntil and GetTime() < self.ignoreClickUntil) then return end
        local r = self.selectedSlot and self:Record(self.selectedSlot); if not r then return end
        local selected = C:TeamAssistant(self.team, r[3])
        local ok, why = C:SetTeamAssistant(self.team, r[3], not selected)
        if ok then
            sound(); addon.Assisting:Select(self.team)
            self:Message(selected and "Saved assist cleared / existing raid assist kept" or (short(r[3]) .. " assigned assist / raid leader applies automatically"))
        else self:Message(why) end
    end)
    f.assist:SetScript("OnEnter", function()
        GameTooltip:SetOwner(f.assist, "ANCHOR_TOP")
        GameTooltip:AddLine(f.assist.selected and "Team assistant / assigned" or "Assign team assistant")
        GameTooltip:AddLine(C:CanEdit() and "Click to toggle. Multiple assistants can be assigned." or "Officers and the guild master can change this assignment.", 1, 1, 1, true)
        GameTooltip:AddLine("The actual raid leader's addon grants assist for the selected team, including later joins. Waits during combat.", 0.6, 0.8, 1, true)
        GameTooltip:AddLine("Your client: " .. addon.Assisting.status, 0.6, 0.8, 1, true)
        GameTooltip:AddLine("Clearing the saved assignment keeps existing raid assist. Manual demotions are respected until the player rejoins or you select another team.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    f.assist:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.context = label(f, "", "GameFontDisableSmall")
    f.context:SetPoint("TOPLEFT", 52, -84); f.context:SetWidth(145)
    f.details = {}
    for i = 1, 3 do
        local index = i
        local b = circle(f, i == 3); f.details[i] = b
        if i == 3 then
            f.armory = b; b.empty:Hide(); b.icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
        end
        b:SetScript("OnClick", function()
            local r = self.selectedSlot and self:Record(self.selectedSlot)
            if not r or self.drag or (self.ignoreClickUntil and GetTime() < self.ignoreClickUntil) then return end
            if index == 3 then
                sound()
                local member = C:Resolve(r[3])
                if member and addon.Armory and addon.Armory.Open then
                    addon.Armory:Open(member.guid)
                else
                    self:ShowArmory(r[3])
                end
            else
                local member = C:Resolve(r[3])
                if member and M.CanSetRole(C.me, member.guid) and addon.Professions then
                    sound(); addon.Professions:Edit(r[3])
                end
            end
        end)
        b:SetScript("OnEnter", function()
            local r = self.selectedSlot and self:Record(self.selectedSlot)
            if not r or self.drag then return end
            b.rim:SetColorTexture(0.6, 0.8, 1, 1)
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            if index == 3 then
                GameTooltip:AddLine("Armory")
                GameTooltip:AddLine(C:Resolve(r[3]) and "Open this player's Guild Armory." or "Copy the official Armory link for this guest.", 1, 1, 1)
            else
                local p = C:ProfessionFor(r[3])
                local first, second = M.ProfessionOrder(p)
                local field = index == 1 and first or second
                local profession = p and M.professionByID[p[field]]
                GameTooltip:AddLine(profession and profession.name or ("Profession " .. index .. " / not shared"))
                if profession then
                    GameTooltip:AddLine(p[field + 1] > 0 and ("Skill: " .. p[field + 1] .. " / 300") or "Skill not shared", 1, 1, 1)
                end
                local member = C:Resolve(r[3])
                if member and M.CanSetRole(C.me, member.guid) then
                    GameTooltip:AddLine("Click to edit this player's professions.", 0.4, 0.87, 0.53)
                end
            end
            GameTooltip:Show()
        end)
    end
    f.fieldLabels = {}
    local function field(title, y)
        local l = label(f, title, "GameFontDisableSmall")
        l:SetPoint("TOPLEFT", 12, -y)
        f.fieldLabels[#f.fieldLabels + 1] = l
    end
    field("Class", 110)
    f.class = dropdown(f, function()
        local choices = {}
        for _, id in ipairs(M.classes) do choices[#choices + 1] = {id, className(id)} end
        return choices
    end, function() return self.draft and self.draft.classID end, function(v) self:Apply("classID", v) end)
    field("Role", 157)
    f.stone = flat(f, "", function()
        local caster = self.selectedSlot and self:Record(self.selectedSlot)
        if not caster or caster[4] ~= 9 or not C:CanEdit() then return end
        self:CancelDrag(); self.browser.search:ClearFocus(); GameTooltip:Hide()
        self.rowClickTarget = nil
        self.stonePick = {team=self.team, db=C.db, slot=self.selectedSlot, caster=caster,
            target=C:StoneTarget(self.team,caster[3])}
        self:Refresh()
    end)
    f.stone:SetPoint("BOTTOMLEFT",8,5); f.stone:SetPoint("BOTTOMRIGHT",-8,5)
    f.stone:SetHeight(22); f.stone:Hide()
    f.stone.fill:SetColorTexture(0.52,0.22,0.88,0.24); f.stone.fill:Show()
    f.stone.text:ClearAllPoints(); f.stone.text:SetPoint("LEFT",29,0); f.stone.text:SetPoint("RIGHT",-4,0)
    local gem = f.stone:CreateTexture(nil,"ARTWORK")
    gem:SetTexture(stoneIcon); gem:SetSize(20,20); gem:SetPoint("LEFT",4,0)
    local prompt = CreateFrame("Frame",nil,self.panel,"BackdropTemplate")
    self.stonePrompt = prompt
    prompt:SetAllPoints(f); background(prompt); prompt:Hide()
    prompt:SetBackdropBorderColor(0.64,0.38,0.92)
    local icon = prompt:CreateTexture(nil,"ARTWORK")
    icon:SetTexture(stoneIcon); icon:SetSize(36,36); icon:SetPoint("TOP",0,-14)
    local function line(text,y,font)
        local t = label(prompt,text,font)
        t:SetPoint("TOPLEFT",8,-y); t:SetPoint("TOPRIGHT",-8,-y); t:SetJustifyH("CENTER")
        return t
    end
    line("Assign Soulstone",56,"GameFontNormal")
    prompt.caster = line("",76,"GameFontHighlight")
    line("< Click a roster player",104,"GameFontNormalSmall")
    prompt.target = line("",124,"GameFontHighlightSmall")
    prompt.clear = flat(prompt,"Clear target",function() self:FinishStonePick(nil,true) end)
    prompt.clear:SetSize(90,22); prompt.clear:SetPoint("BOTTOMLEFT",6,10)
    prompt.cancel = blueAction(prompt,"Cancel",78,function() self:FinishStonePick() end,false)
    prompt.cancel:SetPoint("BOTTOMRIGHT",-8,10)
    f.role = CreateFrame("Frame", nil, f)
    f.role.buttons = {}
    for i, title in ipairs({"Tank", "Healer", "DPS"}) do
        local choice = i
        local b = flat(f.role, "", function()
            if not self.draft then return end
            self:Apply("role", choice == 3 and M.DamageRole(self.draft.classID, self.draft.spec, self.draft.role) or choice)
        end)
        b:SetSize(28, 22); b:SetPoint("LEFT", (i - 1) * 32, 0)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("CENTER")
        setRoleIcon(b.icon, i)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:AddLine(title); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.role.buttons[i] = b
    end
    f.role.clear = flat(f.role, "x", function() self:Apply("role", 0) end)
    f.role.clear:SetSize(20, 22); f.role.clear:SetPoint("LEFT", 96, 0)
    f.role.clear:SetScript("OnEnter", function()
        GameTooltip:SetOwner(f.role.clear, "ANCHOR_TOP"); GameTooltip:AddLine("Clear role"); GameTooltip:Show()
    end)
    f.role.clear:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function f.role:SetEnabled(enabled)
        self.enabled = not not enabled
        for _, b in ipairs(self.buttons) do b:SetEnabled(enabled) end
        self.clear:SetEnabled(enabled)
    end
    for _, entry in ipairs({{"MS", "spec", 204}, {"OS", "offSpec", 247}}) do
        local title, property = entry[1], entry[2]
        field(title, entry[3])
        local chooser = CreateFrame("Frame", nil, f); f[property] = chooser; chooser.buttons = {}
        for i = 1, 3 do
            local spec = i
            local b = flat(chooser, "", function()
                local d = self.draft; if not d or not C:CanEdit() then return end
                self:Apply(property, d[property] == spec and 0 or spec)
            end)
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 3, -3); b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
            b.selected = b:CreateTexture(nil, "OVERLAY"); b.selected:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            b.selected:SetBlendMode("ADD"); b.selected:SetSize(42, 42); b.selected:SetPoint("CENTER"); b.selected:Hide()
            if property == "offSpec" then b.fill:SetColorTexture(0.15, 0.6, 1, 0.28); b.selected:SetVertexColor(0.3, 0.75, 1) end
            b:SetScript("OnEnter", function()
                local d = self.draft; if not d then return end
                GameTooltip:SetOwner(b, "ANCHOR_TOP")
                GameTooltip:AddLine((property == "spec" and "Main spec / " or "Off-spec / ") .. specName(d.classID, spec))
                GameTooltip:AddLine(C:CanEdit() and (d[property] == spec and "Click to clear." or "Click to select.") or "Officers and the guild master can edit this spec.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            chooser.buttons[i] = b
        end
    end
    f:Hide()
end
function UI:Layout()
    if not self.panel then return end
    local width, height = self.panel:GetWidth(), self.panel:GetHeight()
    if width < 500 or height < 325 then return end
    local side = math.max(190, math.min(225, math.floor(width * 0.30)))
    local boardWidth, bodyHeight = width - side - 34, height - 121
    local col, groupHeight = (boardWidth - 8) / 2, (bodyHeight - 8) / 2
    local rowHeight = (groupHeight - 28) / 5
    local _, leaderSlot = C:TeamLeader(self.team)
    local stones = {}
    for slot = 1, M.SLOTS do
        local caster = self:Record(slot)
        if caster and caster[4] == 9 then
            local target = C:StoneTarget(self.team, caster[3])
            if target then
                local name = short(caster[3])
                stones[target] = stones[target] and (stones[target] .. ", " .. name) or name
            end
        end
    end
    for group, g in ipairs(self.groups) do
        g:ClearAllPoints()
        local groupWidth = group == M.BENCH and side or col
        if group == M.BENCH then g:SetPoint("TOPRIGHT", -12, -98 - groupHeight)
        else g:SetPoint("TOPLEFT", 12 + ((group - 1) % 2) * (col + 8), -90 - math.floor((group - 1) / 2) * (groupHeight + 8)) end
        g:SetSize(groupWidth, groupHeight)
        for i = 1, 5 do
            local slot = (group - 1) * 5 + i
            local row = self.rows[slot]
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -24 - (i - 1) * rowHeight)
            row:SetSize(groupWidth - 8, rowHeight - 1)
            row.icon:SetSize(math.min(18, rowHeight - 4), math.min(18, rowHeight - 4))
            row.spec:SetShown(rowHeight >= 26 and row.occupied)
            row.name:ClearAllPoints()
            local record = self:Record(slot)
            local crown = slot == leaderSlot or (record and C:TeamAssistant(self.team, record[3]))
            local iconRight = crown and -44 or -28
            row.stoneCasters = record and stones[record[3]]
            row.stone:SetShown(row.stoneCasters ~= nil)
            if row.stoneCasters then
                row.stone:ClearAllPoints()
                row.stone:SetPoint("RIGHT", crown and row.crown or row.role, "LEFT", -2, 0)
                iconRight = iconRight - 18
            end
            local nameRight = iconRight - (record and not C:Resolve(record[3]) and 34 or 0)
            row.spec:ClearAllPoints()
            row.spec:SetPoint("BOTTOMLEFT", 38, 2); row.spec:SetPoint("BOTTOMRIGHT", iconRight, 2)
            local nameLeft = record and 38 or 26
            if rowHeight >= 26 then
                row.name:SetPoint("TOPLEFT", row, "TOPLEFT", nameLeft, -2)
                row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", nameRight, -2)
            else
                row.name:SetPoint("LEFT", nameLeft, 0)
                row.name:SetPoint("RIGHT", nameRight, 0)
            end
            row.name:SetHeight(12)
        end
    end
    for _, f in ipairs({self.browser, self.inspector}) do
        f:ClearAllPoints()
        f:SetPoint("TOPRIGHT", -12, -90)
        f:SetSize(side, f == self.browser and groupHeight or bodyHeight)
    end
    local b = self.browser
    b.destination:SetShown(groupHeight >= 118)
    b.visibleRows = math.min(12, math.max(1, math.floor((bodyHeight - 120) / 30)))
    b.list:SetHeight(b.visibleRows * 30 + 30)
    for i, row in ipairs(b.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 7, -5 - (i - 1) * 30)
        row:SetSize(side - 33, 29)
    end
    -- Inspector uses a compact two-column form at short native window sizes.
    local f = self.inspector
    local compact, tiny = bodyHeight < 405, bodyHeight < 291
    local tight = bodyHeight < 232
    local positions = compact and {{f.class, tiny and (tight and 68 or 82) or 130}, {f.role, tiny and (tight and 94 or 108) or 156},
        {f.spec, tiny and (tight and 120 or 134) or 188}, {f.offSpec, tiny and (tight and 152 or 170) or 230}}
        or {{f.class, 164}, {f.role, 211}, {f.spec, 258}, {f.offSpec, 305}}
    if tight then positions[3][2], positions[4][2] = 117, 147 end
    f.title:SetShown(not tiny)
    f.back:ClearAllPoints(); f.back:SetPoint("TOPLEFT", 4, tiny and -4 or -30); f.back:SetPoint("TOPRIGHT", -4, tiny and -4 or -30)
    f.name:ClearAllPoints(); f.name:SetPoint("TOP", f, "TOP", 0, tiny and -26 or -54); f.name:SetWidth(side - 72)
    f.context:SetShown(not compact)
    f.context:SetWidth(side - 92)
    local diameter, top = tiny and (tight and 20 or 24) or 32, tiny and (tight and 44 or 50) or (compact and 88 or 106)
    for i, b in ipairs(f.details) do
        b:ClearAllPoints(); b:SetSize(diameter, diameter)
        b:SetPoint("TOP", f, "TOP", (i - 2) * math.floor(side / 4), -top)
    end
    -- Form labels follow the same responsive positions as their controls.
    for _, item in ipairs(positions) do
        item[1]:ClearAllPoints()
        local inline = compact
        item[1]:SetPoint("TOPLEFT", inline and 52 or 10, -item[2])
        item[1]:SetSize(side - (inline and 62 or 20), compact and 22 or 24)
    end
    for index, l in ipairs(f.fieldLabels) do
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 12, -(positions[index][2] + (compact and 5 or -13)))
    end
    for _, chooser in ipairs({f.spec, f.offSpec}) do
        chooser:SetHeight(30)
        for i, button in ipairs(chooser.buttons) do
            button:ClearAllPoints(); button:SetSize(30, 30); button:SetPoint("LEFT", (i - 1) * 38, 0)
        end
    end
    local teamWidth = (width - 24) / 4
    for i, tab in ipairs(self.teamButtons) do
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", 12 + (i - 1) * teamWidth, -37)
        tab:SetSize(teamWidth, 42)
        tab.text:ClearAllPoints(); tab.text:SetPoint("TOPLEFT", 8, -5); tab.text:SetPoint("TOPRIGHT", -8, -5); tab.text:SetHeight(12)
        tab.schedule:SetWidth(teamWidth - 16)
    end
end
function UI:RaisePanel()
    if not self.panel then return end
    local frame = CommunitiesFrame
    local level = frame:GetFrameLevel()
    -- ChatEditBox is level 1200 in Blizzard's XML. Keep our entire subtree
    -- above the existing native content without hiding or initializing it.
    for _, key in ipairs({"ChatEditBox", "Chat", "MemberList", "CommunitiesControlFrame", "InviteButton"}) do
        local child = frame[key]
        if child then level = math.max(level, child:GetFrameLevel()) end
    end
    local list = frame.MemberList
    for _, key in ipairs({"ScrollBox", "ScrollBar", "ColumnDisplay"}) do
        local child = list and list[key]
        if child then level = math.max(level, child:GetFrameLevel()) end
    end
    local chatScrollBar = frame.Chat and frame.Chat.ScrollBar
    if chatScrollBar then level = math.max(level, chatScrollBar:GetFrameLevel()) end
    level = level + 20
    if self.panel:GetFrameLevel() ~= level then self.panel:SetFrameLevel(level) end
end
function UI:RefreshTabs()
    if not self.tab then return end
    local frame = CommunitiesFrame
    local guildId = C_Club.GetGuildClubId()
    local guild = guildId ~= nil and frame:GetSelectedClubId() == guildId
    local mode = frame:GetDisplayMode()
    if self.active and (not guild or mode ~= self.nativeMode) then
        self:CloseTeams()
    end
    if self.active then
        self:RaisePanel()
        for _, key in ipairs({"ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab"}) do
            if frame[key] then frame[key]:SetChecked(false) end
        end
    end
    local visible = mode == COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER or mode == COMMUNITIES_FRAME_DISPLAY_MODES.CHAT
        or mode == COMMUNITIES_FRAME_DISPLAY_MODES.GUILD_INFO or mode == COMMUNITIES_FRAME_DISPLAY_MODES.GUILD_BENEFITS
        or mode == COMMUNITIES_FRAME_DISPLAY_MODES.GUILD_PREFERRED_PLAY_SETTINGS
    self.tab:SetShown(guild and visible)
    self.tab:SetChecked(self.active or false)
    local anchor = frame.RosterTab
    for _, key in ipairs({"GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab"}) do
        if frame[key] and frame[key]:IsShown() then anchor = frame[key] end
    end
    self.tab:ClearAllPoints()
    self.tab:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)
end
function UI:CloseTeams()
    local mode, club = self.nativeMode, self.nativeClub
    self.active, self.nativeMode = false, nil
    self.nativeClub = nil
    self.panel:Hide()
    -- Restore only visual checks, never invoke a native tab/view handler.
    local frame = CommunitiesFrame
    if frame:GetDisplayMode() == mode and frame:GetSelectedClubId() == club then
        for key, name in pairs({ChatTab = "CHAT", RosterTab = "ROSTER", GuildBenefitsTab = "GUILD_BENEFITS",
            GuildInfoTab = "GUILD_INFO", GuildPreferredPlaySettingsTab = "GUILD_PREFERRED_PLAY_SETTINGS"}) do
            if frame[key] then frame[key]:SetChecked(mode == COMMUNITIES_FRAME_DISPLAY_MODES[name]) end
        end
    end
end
function UI:OpenTeams()
    if addon.Armory and addon.Armory.active then addon.Armory:Close() end
    if addon.Professions and addon.Professions.active then addon.Professions:Close() end
    if self.active then return end
    local frame = CommunitiesFrame
    local guildId = C_Club.GetGuildClubId()
    if not guildId or frame:GetSelectedClubId() ~= guildId then return end
    C:RefreshGuild()
    -- Never call native view/row initialization from addon execution, including
    -- through securecallfunction: its arguments are not made untainted. Keep the
    -- original view running underneath an opaque, mouse-blocking addon panel.
    self.active, self.nativeMode = true, frame:GetDisplayMode()
    self.nativeClub = frame:GetSelectedClubId()
    GameTooltip:Hide()
    self.panel:Show()
    addon.Assisting:Select(self.team)
    self:Refresh()
end
function UI:Refresh()
    if not self.panel then return end
    self:RefreshTabs()
    if not self.panel:IsVisible() then return end
    -- Establish capacity and positions before populating the candidate browser,
    -- including the first open and a resize while this panel was hidden.
    self:Layout()
    local editable = C:CanEdit()
    if not editable then self:CancelDrag() end
    local editor = self.renameBox
    if editor and editor:IsShown() and (not editable or editor.db ~= C.db or editor.team ~= self.team
        or editor.author ~= C.me.guid or editor.original ~= C.db.records[self.team * 100]) then editor:Hide() end
    local schedule = addon.Schedule
    if schedule and schedule.team and (not editable or schedule.db ~= C.db or schedule.guild ~= C.guild
        or schedule.team ~= self.team or schedule.author ~= C.me.guid) then schedule:Close() end
    local guest = self.guestDialog
    if guest and guest:IsShown() and (not editable or guest.db ~= C.db or guest.guild ~= C.guild
        or guest.team ~= self.team or guest.author ~= C.me.guid) then self:CloseGuest() end
    local confirmation = self.clearDialog
    if confirmation and confirmation:IsShown() and (not editable or confirmation.db ~= C.db
        or confirmation.guild ~= C.guild or confirmation.team ~= self.team or confirmation.author ~= C.me.guid) then
        self:CloseClearConfirmation()
    end
    if not C.db then
        self:CloseEditor(); self:ClearCandidates(); self.panel:Hide(); return
    end
    local activeColor = M.TeamColor(C.db, self.team)
    self.title:SetText(M.TeamName(C.db, self.team))
    self.title:SetTextColor(activeColor.r, activeColor.g, activeColor.b)
    self:RefreshPresence()
    local count, roles, duplicates = M.Count(C.db, self.team, function(name) return C:RoleFor(name) end)
    self:RefreshTeamCounts()
    self.summary:SetText(("%d / 20   %s %d   %s %d   %s %d   |T%s:12:12:0:0|t %d   |T%s:14:14:0:0|t %d%s")
        :format(count, CreateAtlasMarkup(ROLE_ATLAS[1], 12, 12), roles[2], CreateAtlasMarkup(ROLE_ATLAS[2], 12, 12),
        roles[3], CreateAtlasMarkup(ROLE_ATLAS[3], 12, 12), roles[4] + roles[5], M.professionByID[202].icon,
        self.engineers.count, stoneIcon, self.engineers.warlocks, duplicates > 0 and " / duplicate" or ""))
    for i, tab in ipairs(self.teamButtons) do
        tab.text:SetText(M.TeamName(C.db, i))
        tab.schedule:SetText(M.ScheduleText(C.db, i))
        local color = M.TeamColor(C.db, i)
        tab.text:SetTextColor(color.r, color.g, color.b)
        tab.fill:SetColorTexture(color.r, color.g, color.b, 0.12)
        tab.line:SetColorTexture(color.r, color.g, color.b, 1)
        tab.fill:SetShown(i == self.team)
        tab.line:SetShown(i == self.team)
    end
    for group, g in ipairs(self.groups) do
        local n = 0
        for i = 1, 5 do if self:Record((group - 1) * 5 + i) then n = n + 1 end end
        g.header.count:SetText(n .. "/5")
        g.header.text:SetText(group == M.BENCH and "BENCH" or "GROUP " .. group)
        g.header.fill:SetShown(group == self.selectedGroup)
    end
    local teamLeader, leaderSlot = C:TeamLeader(self.team)
    if not self:StonePickValid() then self.stonePick = nil end
    local pick = self.stonePick
    self.stonePrompt:SetShown(pick ~= nil)
    if pick then
        self.stonePrompt.caster:SetText(short(pick.caster[3]))
        self.stonePrompt.target:SetText(pick.target and "Current: "..short(pick.target) or "Unassigned")
        self.stonePrompt.clear:SetShown(pick.target ~= nil)
    end
    for slot, row in ipairs(self.rows) do
        local r = self:Record(slot)
        row.pick:SetShown(pick ~= nil and r ~= nil)
        if pick and r then
            row.pick:SetColorTexture(0.58,0.28,1,r[3] == pick.target and 0.48 or 0.16)
        end
        row.occupied = r ~= nil
        row.crown:SetShown(r ~= nil and (slot == leaderSlot or C:TeamAssistant(self.team, r[3])))
        row.crown:SetTexture(slot == leaderSlot and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or "Interface\\GroupFrame\\UI-Group-AssistantIcon")
        row.selection:SetShown(slot == self.selectedSlot)
        if r then
            row.name:SetText(short(r[3])); row.name:SetTextColor(classColor(r[4]))
            row.external:SetShown(not C:Resolve(r[3]))
            local spec = effectiveSpec(r)
            row.spec:SetText((not C:Resolve(r[3]) and "Guest / " or "") .. specName(r[4], spec))
            setRoleIcon(row.role, C:RoleFor(r[3]))
            setIcon(row.icon, r[4], spec)
            row:SetAlpha(self.drag and self.drag.source == slot and self.drag.team == self.team and 0.28 or 1)
        else
            row.external:Hide()
            row.name:SetText(editable and "Add player" or "Empty")
            row.name:SetTextColor(0.43, 0.43, 0.43)
            row.role:Hide(); row.spec:SetText(""); row.icon:Hide(); row:SetAlpha(1)
        end
    end
    self:RefreshPresenceIcons()
    self.rename:SetEnabled(editable)
    self.scheduleButton:SetEnabled(editable)
    self.autoGroups:SetEnabled((editable and count > 0) or addon.Grouping.run ~= nil)
    self.clearRoster:SetEnabled(editable and (count > 0 or self:HasBench()))
    self.invite:SetEnabled(editable or addon.Inviter.run ~= nil)
    local r = self.selectedSlot and self:Record(self.selectedSlot)
    self.groups[M.BENCH]:SetShown(not r)
    if r then
        self.draft = {slot = self.selectedSlot, name = r[3], classID = r[4], role = C:RoleFor(r[3]), spec = effectiveSpec(r), offSpec = C:OffSpecFor(r[3], r[4])}
        local f = self.inspector
        local activeSlot = self.selectedSlot <= M.SLOTS
        f.crown:SetShown(activeSlot)
        f.assist:SetShown(activeSlot)
        self.browser:Hide(); self:ClearCandidates(); f:SetShown(not pick)
        f.name:SetText(short(r[3]) .. (not C:Resolve(r[3]) and " (Guest)" or "")); f.name:SetTextColor(classColor(r[4]))
        local selectedLeader = teamLeader ~= nil and teamLeader:lower() == r[3]:lower()
        f.crown.selected = selectedLeader; f.crown:SetEnabled(editable); f.crown:SetAlpha(editable and 1 or 0.65)
        f.crown.icon:SetTexture(selectedLeader and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or "Interface\\GroupFrame\\UI-Group-AssistantIcon")
        f.crown.icon:SetAlpha(selectedLeader and 1 or 0.55)
        f.crown:SetBackdropColor(0.04, selectedLeader and 0.2 or 0.12, selectedLeader and 0.34 or 0.23, 1)
        f.crown:SetBackdropBorderColor(selectedLeader and 0.2 or 0.15, selectedLeader and 0.7 or 0.4, selectedLeader and 1 or 0.65, 1)
        local selectedAssist = C:TeamAssistant(self.team, r[3])
        f.assist.selected = selectedAssist; f.assist:SetEnabled(editable); f.assist:SetAlpha(editable and 1 or 0.65)
        f.assist.icon:SetAlpha(selectedAssist and 1 or 0.6)
        f.assist:SetBackdropColor(0.04, selectedAssist and 0.2 or 0.12, selectedAssist and 0.34 or 0.23, 1)
        f.assist:SetBackdropBorderColor(selectedAssist and 0.2 or 0.15, selectedAssist and 0.7 or 0.4, selectedAssist and 1 or 0.65, 1)
        f.context:SetText(groupName(self.selectedSlot) .. " / " .. (editable and "Changes save immediately" or "View only"))
        self:RefreshPlayerDetails(r[3])
        f.class:SetDefaultText(className(r[4]))
        if activeSlot and r[4] == 9 then
            local stone = f.stone
            local target = C:StoneTarget(self.team,r[3])
            stone.text:SetText(target and short(target) or (editable and "Assign Soulstone" or "Unassigned"))
            stone:SetEnabled(editable)
            stone:Show()
        else
            f.stone:Hide()
        end
        for _, property in ipairs({"spec", "offSpec"}) do
            for index, button in ipairs(f[property].buttons) do
                button.icon:SetTexture(M.SpecIcon(r[4], index))
                button.fill:SetShown(self.draft[property] == index); button.selected:SetShown(self.draft[property] == index)
                button:SetEnabled(editable); button:SetAlpha(editable and 1 or 0.6)
            end
        end
        for i, b in ipairs(f.role.buttons) do b.fill:SetShown(i == self.draft.role) end
        f.class:SetEnabled(editable)
        local member = C:Resolve(r[3])
        f.role:SetEnabled(member and M.CanSetRole(C.me, member.guid) or (not member and editable))
        f.class:GenerateMenu()
    else
        self.draft, self.autoRequest = nil, nil
        self:RefreshPlayerDetails(nil)
        self.inspector:Hide(); self.browser:Show()
        local target = self:AssignmentSlot()
        self.browser.addGuest:SetEnabled(editable and target ~= nil)
        self.browser.destination:SetText(not editable and "View only" or target and ("Adding to " .. groupName(target)) or self:FullMessage())
        if self.browser.list:IsShown() then self:Candidates() end
    end
    self.status:SetText(self.notice or "")
    if self.autoRequest then
        if not editable then self.autoRequest = nil
        else
            local request = self.autoRequest
            local p = C.db.profiles[request.name]
            if p and p[4] >= request.at then
                self.autoRequest = nil
                local ok, reason = C:SaveSlot(self.team, request.slot, request.name, p[1], p[3], p[2])
                self:Message(ok and "Player report applied" or reason)
            end
        end
    end
    self:UpdateMoveCursor()
end
function UI:CloseClearConfirmation()
    local f = self.clearDialog
    if not f then return end
    f.team, f.guild, f.db, f.author = nil, nil, nil, nil
    f.message:SetText(""); f:Hide()
end
function UI:HasBench()
    for slot = M.SLOTS + 1, M.ROSTER_SLOTS do
        if self:Record(slot) then return true end
    end
    return false
end
function UI:RequestClearRoster()
    if addon.Schedule then addon.Schedule:Close() end
    if not self.active or not C:CanEdit() or (M.Count(C.db, self.team) == 0 and not self:HasBench()) then return end
    self:CancelDrag(); GameTooltip:Hide()
    self:CloseGuest()
    self:CloseArmory()
    self.browser.search:ClearFocus()
    if self.renameBox then self.renameBox:Hide(); self.renameBox.edit:ClearFocus() end
    if not self.clearDialog then
        local f = CreateFrame("Frame", nil, self.panel); self.clearDialog = f
        f:Hide(); f:SetAllPoints(self.panel); f:SetFrameStrata("DIALOG")
        f:EnableMouse(true); f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", function() end)
        shade(f, 0, 0, 0, 0.55)
        local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
        box:SetSize(350, 148); box:SetPoint("CENTER"); box:EnableMouse(true); background(box)
        label(box, "Clear roster?", "GameFontNormalLarge"):SetPoint("TOPLEFT", 16, -14)
        f.message = label(box, "", "GameFontHighlight")
        f.message:SetPoint("TOPLEFT", 16, -40); f.message:SetSize(318, 58); f.message:SetWordWrap(true)
        f.confirm = action(box, "Clear roster", 150, function()
            local team, guild, db, author = f.team, f.guild, f.db, f.author
            self:CloseClearConfirmation()
            if not self.active or team ~= self.team or guild ~= C.guild or db ~= C.db or not C.me or author ~= C.me.guid then return end
            local ok, reason = C:ClearTeam(team)
            if not ok then self:Message(reason); return end
            if addon.Inviter.run and addon.Inviter.run.team == team then addon.Inviter:Stop("Roster cleared / invites cancelled") end
            if addon.Grouping.run and addon.Grouping.run.team == team then addon.Grouping:Stop("Roster cleared / Auto groups off") end
            self:CloseEditor(); self:Refresh(); self:Message("Cleared " .. M.TeamName(C.db, team))
        end)
        f.confirm:SetPoint("BOTTOMLEFT", 16, 14)
        f.cancel = action(box, "Cancel", 150, function() self:CloseClearConfirmation() end)
        f.cancel:SetPoint("BOTTOMRIGHT", -16, 14)
    end
    local f = self.clearDialog
    f.team, f.guild, f.db, f.author = self.team, C.guild, C.db, C.me.guid
    f.message:SetText("Clear all 20 slots and the bench in \"" .. M.TeamName(C.db, self.team) .. "\"?\nThis change is shared with the guild.")
    f:Show()
end
function UI:Rename()
    if not self.active or not C:CanEdit() then return end
    if addon.Schedule then addon.Schedule:Close() end
    self:CloseArmory(); self:CloseGuest(); self:CloseClearConfirmation()
    self.browser.search:ClearFocus()
    if not self.renameBox then
        local f = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
        self.renameBox = f
        f:Hide(); f:SetSize(310, 202); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); background(f)
        label(f, "Team name", "GameFontNormal"):SetPoint("TOPLEFT", 16, -14)
        f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.edit:SetSize(274, 24); f.edit:SetPoint("TOPLEFT", 20, -32); f.edit:SetAutoFocus(false); f.edit:SetMaxLetters(32)
        label(f, "Team color", "GameFontNormal"):SetPoint("TOPLEFT", 16, -68)
        f.colorName = label(f, "", "GameFontHighlightSmall")
        f.colorName:SetPoint("TOPRIGHT", -16, -69)
        f.swatches = {}
        local function selectColor(color)
            f.colorID = color.id
            f.colorName:SetText(color.name)
            f.colorName:SetTextColor(color.r, color.g, color.b)
            f.edit:SetTextColor(color.r, color.g, color.b)
            for i, button in ipairs(f.swatches) do button.check:SetShown(i == color.id) end
        end
        f.selectColor = selectColor
        for i, color in ipairs(M.teamColors) do
            local swatch = CreateFrame("Button", nil, f)
            swatch:SetSize(26, 26); swatch:SetPoint("TOPLEFT", 16 + (i - 1) % 8 * 36, -90 - math.floor((i - 1) / 8) * 32)
            shade(swatch, color.r, color.g, color.b, 1)
            swatch.check = swatch:CreateTexture(nil, "ARTWORK")
            swatch.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            swatch.check:SetVertexColor(0.06, 0.06, 0.06); swatch.check:SetAllPoints()
            shade(swatch, 1, 1, 1, 0.18, "HIGHLIGHT")
            swatch:SetScript("OnClick", function() sound(); selectColor(color) end)
            swatch:SetScript("OnEnter", function()
                GameTooltip:SetOwner(swatch, "ANCHOR_TOP"); GameTooltip:AddLine(color.name, color.r, color.g, color.b); GameTooltip:Show()
            end)
            swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.swatches[i] = swatch
        end
        local function save()
            if not f:IsVisible() or not self.active or not C:CanEdit() or f.author ~= C.me.guid or f.db ~= C.db
                or f.team ~= self.team or f.original ~= C.db.records[self.team * 100] then f:Hide(); return end
            local ok, reason = C:Rename(f.team, f.edit:GetText(), f.colorID)
            if ok then f:Hide() else self:Message(reason) end
        end
        f:SetScript("OnHide", function()
            f.db, f.author, f.team, f.original = nil, nil, nil, nil
            f.edit:ClearFocus(); f.edit:SetText(""); GameTooltip:Hide()
        end)
        f.edit:SetScript("OnEnterPressed", save)
        f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
        f.save = action(f, "Save", 134, save); f.save:SetPoint("BOTTOMLEFT", 16, 12)
        f.cancel = action(f, "Cancel", 134, function() f:Hide() end); f.cancel:SetPoint("BOTTOMRIGHT", -16, 12)
    end
    local f = self.renameBox
    f.db, f.author, f.team, f.original = C.db, C.me.guid, self.team, C.db.records[self.team * 100]
    f.selectColor(M.TeamColor(C.db, self.team))
    f.edit:SetText(M.TeamName(C.db, self.team)); f:Show(); f.edit:SetFocus()
end
function UI:Install()
    if self.panel or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    local frame = CommunitiesFrame
    local p = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    self.panel = p
    p:Hide()
    -- Blizzard's chat scrollbar explicitly uses HIGH, independently of its
    -- parent's level. Match that strata before placing our subtree above it.
    p:SetFrameStrata("HIGH")
    self:RaisePanel()
    p:SetPoint("TOPLEFT", frame.CommunitiesList, "TOPRIGHT", 18, -8)
    -- The inherited inset ends at y=26; the communities sidebar ends at y=29.
    -- Follow the actual inset so no native roster strip remains above the bar.
    local inset = frame.Inset
    p:SetPoint("BOTTOMRIGHT", inset or frame, "BOTTOMRIGHT", inset and 1 or -5, inset and 0 or 26)
    p:EnableMouse(true); p:EnableMouseWheel(true); background(p)
    shade(p, 0.055, 0.06, 0.07, 1) -- Opaque through the backdrop's border insets.
    p:SetBackdropColor(0.055, 0.06, 0.07, 1)
    p:SetScript("OnMouseWheel", function() end) -- Consume scrolling over blank space.
    self.title = label(p, "Raid Rosters", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 14, -12)
    self.title:SetWidth(120)
    self.summary = label(p, "", "GameFontDisableSmall")
    self.rename = action(p, "Edit team", 76, function() self:Rename() end)
    self.rename:SetPoint("TOPRIGHT", -44, -9)
    self.summary:SetPoint("LEFT", self.title, "RIGHT", 12, 0)
    self.invite = action(p, "Invite team", 100, function()
        if addon.Inviter.run then addon.Inviter:Stop("Invites cancelled"); addon.Grouping:Stop()
        else
            local ok, reason = addon.Inviter:Start(self.team)
            if not ok then self:Message(reason)
            elseif not addon.Grouping.run then
                local grouping, why = addon.Grouping:Start(self.team)
                if not grouping then self:Message("Invites started / " .. why) end
            end
        end
    end)
    self.invite:SetPoint("RIGHT", self.rename, "LEFT", -8, 0)
    self.summary:SetPoint("RIGHT", self.invite, "LEFT", -12, 0)
    self.engineers = CreateFrame("Frame", nil, p)
    self.engineers:SetAllPoints(self.summary); self.engineers:EnableMouse(true)
    self.engineers:SetScript("OnEnter", function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_TOP"); GameTooltip:AddLine("Engineers in this team: " .. (frame.count or 0))
        GameTooltip:AddLine("Counts each assigned player once, using the shared profession ledger.", 1, 1, 1)
        GameTooltip:AddLine((frame.missing or 0) .. " players have incomplete or unshared primary professions.", 0.75, 0.75, 0.75)
        GameTooltip:AddLine("Soulstones / Warlocks in this team: " .. (frame.warlocks or 0), 0.84, 0.63, 1)
        GameTooltip:AddLine("Counts each rostered warlock regardless of assignment or cooldown.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.engineers:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.invite:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:AddLine(addon.Inviter.run and "Cancel unsent invitations" or "Invite selected team")
        GameTooltip:AddLine("Skips offline guild members, already grouped and duplicate players.", 1, 1, 1)
        GameTooltip:AddLine("Guests are invited by name; the game checks availability.", 1, 1, 1)
        GameTooltip:AddLine("Auto groups places members as they join while this tab stays open.", 1, 1, 1)
        GameTooltip:AddLine(addon.Inviter.status, 1, 1, 1)
        GameTooltip:Show()
    end)
    self.invite:SetScript("OnLeave", function() GameTooltip:Hide() end)
    addon.Inviter.changed = function(text)
        self.invite:SetText(addon.Inviter.run and "Cancel invites" or "Invite team")
        self:Message(text)
    end
    self.scheduleButton = action(p, "", 24, function()
        if addon.Schedule then addon.Schedule:Open(self.team) end
    end)
    self.scheduleButton:SetPoint("TOPRIGHT", -12, -8); self.scheduleButton:SetHeight(24)
    local clock = self.scheduleButton:CreateTexture(nil, "ARTWORK")
    clock:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01"); clock:SetSize(18, 18); clock:SetPoint("CENTER")
    self.scheduleButton:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:AddLine("Raid day and time")
        GameTooltip:AddLine(M.ScheduleText(C.db, self.team), 1, 1, 1)
        GameTooltip:AddLine("All raid times are CET (UTC+1).", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Officers can edit. Rosters synchronize automatically.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    self.scheduleButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    for team = 1, M.TEAMS do
        local selected = team
        local b = flat(p, "Team " .. team, function()
            self:CancelDrag()
            self:CloseGuest()
            self:CloseArmory()
            if addon.Attendance then addon.Attendance:Close() end
            if addon.Schedule then addon.Schedule:Close() end
            addon.Grouping:Stop("Auto groups off / team changed")
            self.rowClickTarget = nil
            self:CloseClearConfirmation()
            self:CloseEditor(); self:ClearCandidates()
            if self.renameBox then self.renameBox:Hide(); self.renameBox.edit:ClearFocus() end
            self.team, self.offset, self.notice, self.selectedGroup = selected, 0, nil, 1
            addon.Assisting:Select(selected)
            self:Refresh()
            self.browser.search:ClearFocus()
        end)
        b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(1, 0.78, 0.25, 1)
        b.schedule = label(b, "Raid time not set", "GameFontDisableSmall"); b.schedule:SetPoint("TOPLEFT", 8, -22)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:AddLine(M.TeamName(C.db, selected))
            GameTooltip:AddLine(M.ScheduleText(C.db, selected), 1, 1, 1); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.line:SetPoint("BOTTOMLEFT", 4, 0); b.line:SetPoint("BOTTOMRIGHT", -4, 0); b.line:SetHeight(2)
        self.teamButtons[team] = b
    end
    for group = 1, M.BENCH do
        local selected = group
        local g = CreateFrame("Frame", nil, p, "BackdropTemplate")
        self.groups[group] = g
        background(g); g:SetClipsChildren(true); g:EnableMouse(true)
        g.drop = shade(g, 1, 0.2, 0.15, 0.18, "BORDER"); g.drop:Hide()
        g.header = flat(g, "GROUP " .. group, function() self:SelectGroup(selected) end)
        if group == M.BENCH then
            g.header:SetScript("OnEnter", function(button)
                GameTooltip:SetOwner(button, "ANCHOR_TOP")
                GameTooltip:AddLine("Bench")
                GameTooltip:AddLine("Keeps team membership. Excluded from invites and auto groups.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            g.header:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        g.header:SetPoint("TOPLEFT", 4, -3); g.header:SetPoint("TOPRIGHT", -4, -3); g.header:SetHeight(20)
        g.header.count = label(g.header, "0/5", "GameFontDisableSmall"); g.header.count:SetPoint("RIGHT", -8, 0)
        for i = 1, 5 do
            local slot = (group - 1) * 5 + i
            local row = CreateFrame("Button", nil, g)
            self.rows[slot] = row
            shade(row, 1, 1, 1, i % 2 == 0 and 0.025 or 0.055)
            row.selection = shade(row, 1, 0.8, 0.2, 0.12, "BORDER"); row.selection:Hide()
            row.pick = shade(row,0.58,0.28,1,0.16,"BORDER"); row.pick:Hide()
            row.drop = shade(row, 0.2, 0.8, 0.5, 0.24, "BORDER"); row.drop:Hide()
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
            row.icon:SetPoint("LEFT", 16, 0)
            row.role = row:CreateTexture(nil, "ARTWORK"); row.role:SetPoint("RIGHT", -4, 0); row.role:SetSize(18, 18)
            row.crown = row:CreateTexture(nil, "ARTWORK"); row.crown:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
            row.crown:SetSize(12, 12); row.crown:SetPoint("RIGHT", row.role, "LEFT", -2, 0); row.crown:Hide()
            row.stone = row:CreateTexture(nil, "ARTWORK")
            row.stone:SetSize(16,16); row.stone:Hide()
            row.stone:SetTexture(stoneIcon, "CLAMP", "CLAMP", "TRILINEAR")
            row.name = label(row, "")
            row.online = presenceDot(row)
            row.external = externalTag(row, row.name)
            row.spec = label(row, "", "GameFontDisableSmall")
            row.spec:SetHeight(10)
            row:RegisterForDrag("LeftButton")
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            row:SetScript("OnMouseDown", function(_, button) if not self.stonePick and button == "LeftButton" then self:ArmDrag(slot) end end)
            row:SetScript("OnMouseUp", function(_, button)
                if button == "LeftButton" then
                    if self.drag then self:EndDrag() else self:CancelDrag() end
                end
            end)
            row:SetScript("OnDragStart", function() if not self.stonePick then self:BeginDrag(slot) end end)
            row:SetScript("OnDragStop", function() self:EndDrag() end)
            row:SetScript("OnReceiveDrag", function() self:EndDrag(slot) end)
            row:SetScript("OnClick", function(_, button)
                if self.stonePick then
                    sound()
                    if button == "RightButton" then self:FinishStonePick() else self:FinishStonePick(slot) end
                    return
                end
                if self.drag or (self.ignoreClickUntil and GetTime() < self.ignoreClickUntil) then return end
                if button == "RightButton" and addon.Roster then
                    self:RowMenu(row, slot)
                    return
                end
                local record = self:Record(slot)
                self.rowClickTarget = {team = self.team, slot = slot, record = record}
                -- The inspector covers the Bench and would intercept the second click.
                if slot > M.SLOTS and record then return end
                sound(); self:Edit(slot)
            end)
            row:SetScript("OnDoubleClick", function(_, button)
                if self.stonePick or button ~= "LeftButton" or not C:CanEdit() or self.drag
                    or (self.ignoreClickUntil and GetTime() < self.ignoreClickUntil) then return end
                local clicked, record = self.rowClickTarget, self:Record(slot)
                self.rowClickTarget = nil
                if not record or not clicked or clicked.team ~= self.team or clicked.slot ~= slot then return end
                if clicked.record ~= record then self:Message("Assignment changed; click again"); return end
                self:CancelDrag(); GameTooltip:Hide()
                if C:RemoveSlot(self.team, slot) then
                    sound(); self:CloseEditor(); self:Refresh(); self:Message("Removed " .. short(record[3]) .. " from this team")
                end
            end)
            row:SetScript("OnEnter", function()
                self.hoverSlot = slot; self:UpdateMoveCursor()
                if self.drag then GameTooltip:Hide(); return end
                local r = self:Record(slot)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:AddLine(r and r[3] or "Empty position")
                if self.stonePick then
                    if r then GameTooltip:AddLine("Assign Soulstone from "..short(self.stonePick.caster[3]),0.84,0.63,1) end
                    GameTooltip:AddLine("Right-click to cancel",1,1,1); GameTooltip:Show(); return
                end
                if r then GameTooltip:AddLine(presenceStyle(self:PlayerOnline(r[3]))) end
                if r and not C:Resolve(r[3]) then GameTooltip:AddLine("Guest / outside the guild", 0.7, 0.7, 0.7) end
                local leader = r and C:TeamLeader(self.team)
                if r and leader and leader:lower() == r[3]:lower() then GameTooltip:AddLine("Team raid leader", 1, 0.82, 0.3) end
                if r and C:TeamAssistant(self.team, r[3]) then GameTooltip:AddLine("Raid assistant", 0.5, 0.8, 1) end
                local stone = r and r[4] == 9 and C:StoneTarget(self.team,r[3])
                if stone then GameTooltip:AddLine("Soulstone > "..short(stone),0.8,0.6,1) end
                if row.stoneCasters then GameTooltip:AddLine("Soulstone from "..row.stoneCasters,0.8,0.6,1,true) end
                if r then
                    local offSpec = C:OffSpecFor(r[3], r[4])
                    if offSpec > 0 then GameTooltip:AddLine("OS: " .. specName(r[4], offSpec), 0.5, 0.8, 1) end
                end
                local role = r and C:RoleFor(r[3]) or 0
                GameTooltip:AddLine(r and (className(r[4]) .. " / " .. specName(r[4], effectiveSpec(r)) .. " / " .. (role == 3 and "DPS" or M.roles[role + 1]))
                    or (C:CanEdit() and "Click, then choose a guild member" or "Unassigned"), 1, 1, 1)
                if r and C:CanEdit() then
                    GameTooltip:AddLine("Drag to move / drop on a player to swap", 1, 1, 1)
                    GameTooltip:AddLine("Double-click to remove from this team", 1, 1, 1)
                end
                if r then GameTooltip:AddLine("Right-click for Whisper and player actions", 1, 1, 1) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function()
                if self.hoverSlot == slot then self.hoverSlot = nil end
                self:UpdateMoveCursor(); GameTooltip:Hide()
            end)
        end
    end
    self:CreateBrowser()
    self:CreateInspector()
    self.autoGroups = action(p, "Auto groups", 105, function()
        if addon.Grouping.run then addon.Grouping:Stop()
        else local ok, why = addon.Grouping:Start(self.team); if not ok then self:Message(why) end end
    end)
    self.autoGroups:SetPoint("BOTTOMLEFT", 12, 6)
    self.autoGroups:GetFontString():SetJustifyH("CENTER")
    self.leaderTools = blueAction(p, "Raid tools", 110, function()
        if addon.RaidLeader then addon.RaidLeader:Open() end
    end, false)
    self.leaderTools:SetPoint("LEFT", self.autoGroups, "RIGHT", 10, 0)
    self.leaderTools:HookScript("OnEnter", function()
        GameTooltip:SetOwner(self.leaderTools, "ANCHOR_TOP"); GameTooltip:AddLine("Raid tools")
        GameTooltip:AddLine("Ready check, pull timer and public or private consumable checks.", 1, 1, 1)
        GameTooltip:AddLine("Party or raid tools  /cgtrl     Consumable log  /cgtparty", 0.7, 0.7, 0.7); GameTooltip:Show()
    end)
    self.leaderTools:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.autoGroups:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_TOP"); GameTooltip:AddLine("Match the saved team's raid groups")
        GameTooltip:AddLine("Raid leader/assistant only. Pauses during combat.", 1, 1, 1)
        GameTooltip:AddLine("Enable on one controlling client at a time.", 1, 1, 1)
        GameTooltip:AddLine("Stops when this tab closes or you change teams.", 1, 1, 1)
        GameTooltip:AddLine(addon.Grouping.status, 1, 1, 1, true)
        GameTooltip:AddLine("Saved assists: " .. addon.Assisting.status, 0.6, 0.8, 1, true)
        GameTooltip:AddLine("/cgtassist shows status; /cgtassist apply reapplies saved assists.", 0.7, 0.7, 0.7, true); GameTooltip:Show()
    end)
    self.autoGroups:SetScript("OnLeave", function() GameTooltip:Hide() end)
    addon.Grouping.changed = function(message)
        self.autoGroups:SetText(addon.Grouping.run and "Stop grouping" or "Auto groups"); self:Message(message)
    end
    self.clearRoster = action(p, "Clear roster", 105, function() self:RequestClearRoster() end)
    self.clearRoster:SetPoint("BOTTOMRIGHT", -12, 6)
    self.attendanceButton = blueAction(p, "Attendance", 90, function()
        if addon.Attendance then addon.Attendance:Open(self.team) end
    end, false)
    self.attendanceButton:SetPoint("LEFT", self.leaderTools, "RIGHT", 10, 0)
    self.attendanceButton:HookScript("OnEnter", function()
        GameTooltip:SetOwner(self.attendanceButton, "ANCHOR_TOP"); GameTooltip:AddLine("Attendance")
        GameTooltip:AddLine("View this team's raid history, player attendance and rates.", 1, 1, 1, true); GameTooltip:Show()
    end)
    self.attendanceButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.status = label(p, "", "GameFontDisableSmall")
    self.status:SetPoint("LEFT", self.attendanceButton, "RIGHT", 12, 0)
    self.status:SetPoint("RIGHT", self.clearRoster, "LEFT", -12, 0); self.status:SetHeight(12)
    -- Use Blizzard's tab, including its border, checked highlight and sound.
    local tab = CreateFrame("CheckButton", nil, frame, "CommunitiesFrameTabTemplate")
    self.tab = tab
    tab.tooltip = "Raid Rosters"
    tab.iconTexture = "Interface\\Icons\\INV_Helmet_06"
    tab:SetSize(frame.RosterTab:GetSize())
    if not tab.Icon:SetTexture(tab.iconTexture) then
        tab.iconTexture = frame.RosterTab.Icon:GetTexture()
        tab.Icon:SetTexture(tab.iconTexture)
    end
    tab:SetScript("OnClick", function(button)
        PlaySound(SOUNDKIT.GUILD_VAULT_OPEN)
        button:SetChecked(true)
        self:OpenTeams()
    end)
    hooksecurefunc(frame, "UpdateCommunitiesTabs", function() self:RefreshTabs() end)
    hooksecurefunc(frame, "SetDisplayMode", function() self:RefreshTabs() end)
    if frame.ValidateDisplayMode then
        hooksecurefunc(frame, "ValidateDisplayMode", function() self:RefreshTabs() end)
    end
    for _, key in ipairs({"ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab"}) do
        frame[key]:HookScript("OnClick", function() self:CloseTeams(true); self:RefreshTabs() end)
    end
    hooksecurefunc(frame, "OnClubSelected", function()
        self:RefreshTabs()
    end)
    p:SetScript("OnSizeChanged", function() self:Layout(); if self.browser.list:IsShown() then self:Candidates() end end)
    self.presenceEvents = CreateFrame("Frame")
    self.presenceEvents:SetScript("OnEvent", function(_, event, unit)
        if not p:IsVisible() then return end
        if event == "UNIT_CONNECTION" or event == "UNIT_NAME_UPDATE" then
            if not readable(unit) or type(unit) ~= "string" or
                (unit ~= "player" and not unit:match("^raid%d+$") and not unit:match("^party%d+$")) then return end
        end
        self:RefreshPresence(); self:RefreshPresenceIcons()
    end)
    p:SetScript("OnShow", function()
        for _, event in ipairs({"GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", "UNIT_NAME_UPDATE", "ADDON_RESTRICTION_STATE_CHANGED"}) do
            self.presenceEvents:RegisterEvent(event)
        end
        self:RaisePanel(); self:Refresh(); if C.sync then C.sync:Hello(false) end
    end)
    p:SetScript("OnHide", function()
        if addon.Attendance then addon.Attendance:Close() end
        if addon.Schedule then addon.Schedule:Close() end
        self.presenceEvents:UnregisterAllEvents(); self.livePresence = nil
        self:CloseArmory()
        self:CloseGuest()
        addon.Grouping:Stop("Auto groups off / tab closed")
        self.rowClickTarget = nil
        self:CloseClearConfirmation()
        if self.active then self:CloseTeams(true) end
        self:CancelDrag()
        addon.Inviter:Stop("Invites cancelled when tab closed")
        self:CloseEditor(); self:ClearCandidates()
        self.browser.search:SetText(""); self.browser.search:ClearFocus()
        if self.renameBox then self.renameBox:Hide(); self.renameBox.edit:SetText(""); self.renameBox.edit:ClearFocus() end
        self.offset, self.notice, self.selectedGroup = 0, nil, 1
        GameTooltip:Hide()
    end)
    self:Layout(); self:RefreshTabs()
end
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    UI:Install()
    if UI.panel then loader:UnregisterAllEvents(); loader:SetScript("OnEvent", nil) end
end)
UI:Install()
