local _, addon = ...
local D, R = addon.RaidCooldowns, addon.RaidLeader
local Bar = {}
addon.RaidCooldownBar = Bar

-- Match the player's location, not the group channel. A premade dungeon
-- still uses PARTY and an outdoor raid still uses RAID.
local instances = {party="dungeons", raid="raids", pvp="bgs", arena="bgs", scenario="dungeons"}
local function inInstance(p)
    local ok, inside, kind = pcall(IsInInstance)
    if not ok or (issecretvalue and (issecretvalue(inside) or issecretvalue(kind))) then return false end
    return inside == true and instances[kind] and p[instances[kind]] ~= false
end
-- Never reorder the protocol's spell list. Save only spell IDs on the character.
local function ordered(p)
    if Bar.orderKey == p.order then return Bar.order or D.abilities end
    local list, available = {}, {}
    for _, a in ipairs(D.abilities) do available[a.key] = a end
    for _, id in ipairs(p.order or {}) do
        if available[id] then list[#list+1], available[id] = available[id], nil end
    end
    for _, a in ipairs(D.abilities) do if available[a.key] then list[#list+1] = a end end
    Bar.orderKey, Bar.order = p.order, list
    return list
end
local function reorder(p, i, j)
    local list = {}
    for j,a in ipairs(ordered(p)) do list[j] = a end
    if not i then table.sort(list, function(a,b) return a.label < b.label end)
    else
        list[i], list[j] = list[j], list[i]
    end
    p.order = {}
    for j,a in ipairs(list) do p.order[j] = a.key end
end
local styles = {
    {"face","Font","Default","Arial","Morpheus","Skurri"},
    {"ink","Text","Default","White","Gold","Ice","Class"},
    {"surface","Texture","Flat","Blizzard","Skills"},
    {"outline","Border","Status","Black","Silver","None"},
    {"back","Background","Navy","Black","Slate","Clear"},
}
local fonts = {Arial="Fonts\\ARIALN.TTF", Morpheus="Fonts\\MORPHEUS.TTF", Skurri="Fonts\\skurri.ttf"}
local inks = {White={1,1,1}, Gold={1,0.83,0.35}, Ice={0.55,0.94,1}}
local borders = {Black={0,0,0,1}, Silver={0.7,0.76,0.82,1}, None={0,0,0,0}}
local backs = {Navy={0.04,0.05,0.07,0.97}, Black={0,0,0,1}, Slate={0.16,0.19,0.23,1}, Clear={0,0,0,0}}
local textures = {Blizzard="Interface\\TargetingFrame\\UI-StatusBar", Skills="Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar"}

local core = {[20484]=true, [20707]=true, [16190]=true, [1022]=true, [29166]=true}
local function preset(source)
    local selected = {}
    for _, a in ipairs(D.abilities) do
        if source == "all" or (source == "core" and core[a.key]) then selected[a.key] = true end
    end
    return selected
end
local function settings()
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete=0} end
    local db = CoolGuildToolsCharacterDB
    if type(db.cooldownBar) ~= "table" then
        db.cooldownBar = {enabled=false, names=true, unreported=true, size=44, columns=16, selected=preset("core")}
    end
    local p = db.cooldownBar
    if not p.layout then
        -- Earlier versions used one icon per row to make a vertical bar.
        p.layout = p.columns == 1 and "vertical" or "horizontal"
        if p.columns == 1 then p.columns = 16 end
        p.verticalRows, p.gap = 40, 2
    elseif p.layout == "list" then
        p.layout, p.barRows = "bars", p.listRows or p.barRows
    end
    p.listRows = nil
    p.barRows = p.barRows or 10
    p.length = p.length or 240
    p.barHeight = p.barHeight or 30
    p.fillOpacity = p.fillOpacity or 72
    p.timerSize = p.timerSize or 12
    return p
end
local function label(f, font)
    local t = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetWordWrap(false)
    return t
end
local function box(f, r, g, b)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1})
    f:SetBackdropColor(r, g, b, 0.97)
    f:SetBackdropBorderColor(0.13, 0.24, 0.33, 1)
end
-- Reincarnation shares Rebirth's artwork. Keep the blue inset separate
-- from the status border, including when a pooled cell changes spells.
local function setAbility(frame, a)
    frame.icon:SetTexture(D:SpellIcon(a))
    local mark = a.key == 20608
    if mark and not frame.inset then
        frame.inset = {}
        for i, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
            local line = frame:CreateTexture(nil, "ARTWORK", nil, 2)
            line:SetColorTexture(0.08, 0.55, 1, 1)
            if i <= 2 then
                line:SetPoint(side.."LEFT", frame.icon, side.."LEFT")
                line:SetPoint(side.."RIGHT", frame.icon, side.."RIGHT")
                line:SetHeight(2)
            else
                line:SetPoint("TOP"..side, frame.icon, "TOP"..side)
                line:SetPoint("BOTTOM"..side, frame.icon, "BOTTOM"..side)
                line:SetWidth(2)
            end
            frame.inset[i] = line
        end
    end
    if frame.inset then
        for _, line in ipairs(frame.inset) do line:SetShown(mark) end
    end
end
local function tint(t, class)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then t:SetTextColor(color.r, color.g, color.b)
    else t:SetTextColor(0.86, 0.93, 1) end
end
local function position(f, p)
    f:ClearAllPoints()
    if p.x and p.y then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x / f:GetEffectiveScale(), p.y / f:GetEffectiveScale())
    else f:SetPoint("TOP", UIParent, "TOP", 0, -80) end
end
-- Keep the grab offset in screen pixels, independent of both UI and bar scale.
-- Only the drag owns the anchor until release, even if the group changes.
local function move(f)
    local x, y = GetCursorPosition()
    local scale, root = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    x = math.max(0, math.min(x + f.grabX, UIParent:GetWidth()*root - f:GetWidth()*scale))
    y = math.max(f:GetHeight()*scale, math.min(y + f.grabY, UIParent:GetHeight()*root))
    if x ~= f.dragX or y ~= f.dragY then
        f.dragX, f.dragY = x, y
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    end
end
local function startDrag()
    local f = Bar.frame
    if settings().locked or f.grabX then return end
    local left, bottom, _, height = f:GetRect()
    if not left or not bottom then return end
    local x, y = GetCursorPosition()
    local scale = f:GetEffectiveScale()
    f.grabX, f.grabY = left*scale - x, (bottom+height)*scale - y
    if Bar.hover then Bar.hover = nil; GameTooltip:Hide() end
    f:SetScript("OnUpdate", move)
end
local function finishDrag()
    local f = Bar.frame
    if not f.grabX then return end
    move(f)
    f:SetScript("OnUpdate", nil)
    local p = settings()
    p.x, p.y = f.dragX, f.dragY
    f.grabX, f.grabY, f.dragX, f.dragY = nil, nil, nil, nil
end
local function stopDrag()
    if not Bar.frame.grabX then return end
    finishDrag()
    Bar:Refresh()
end
local function drag(f)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            f.pressedGUID, f.pressedSpell = f.member and f.member.guid, f.ability
        end
    end)
    f:SetScript("OnDragStart", function()
        f.pressedGUID, f.pressedSpell = nil, nil
        startDrag()
    end)
    f:SetScript("OnDragStop", stopDrag)
    f:SetScript("OnMouseWheel", function(_, delta)
        if not settings().locked and not Bar.frame.grabX then Bar:Adjust("size", delta * 2) end
    end)
    f:SetScript("OnMouseUp", function(_, button)
        local clicked = f.member and f.member.guid == f.pressedGUID and f.ability == f.pressedSpell
        f.pressedGUID, f.pressedSpell = nil, nil
        if settings().locked then return end
        if button == "LeftButton" and f.member and f.ability and IsAltKeyDown and IsAltKeyDown()
            and not settings().locked and not Bar.frame.grabX then
            D:MarkUsed(f.member, f.ability)
            return
        end
        if button == "LeftButton" and not Bar.frame.grabX and f.member and f.ability
            and (f.ability.key == 20484 or f.ability.key == 20707) and IsShiftKeyDown and IsShiftKeyDown() then
            local why = D:AssignRez(f.member, f.ability.key)
            if why then print("CGT " .. why) end
        elseif button == "LeftButton" and clicked and not Bar.frame.grabX
            and not (IsShiftKeyDown and IsShiftKeyDown()) and not (IsControlKeyDown and IsControlKeyDown()) then
            local why = D:RequestSpell(f.member, f.ability)
            if why then print("CGT " .. why) end
        elseif button == "LeftButton" then stopDrag()
        elseif button == "RightButton" and not settings().locked and not Bar.frame.grabX then Bar:Configure() end
    end)
end
-- One commemorative name per class, used only for the settings preview.
local previewNames = {
    DRUID="Tunasalad", PALADIN="Whitepill", ROGUE="Jumpscared",
    SHAMAN="Fuzed", WARRIOR="Eldior", WARLOCK="Zekali",
    MAGE="Derane", HUNTER="Device", PRIEST="Zamba",
}
local function tooltip(cell)
    local m, a = cell.member, cell.ability
    if not a then return end
    GameTooltip:SetOwner(cell, "ANCHOR_TOP")
    GameTooltip:AddLine(a.label, 1, 0.84, 0.35)
    if m then
        GameTooltip:AddLine((m.name or m.display) .. "   " .. cell.status, 1, 1, 1)
        if a.key == 20484 or a.key == 20707 then
            local target = D.byGuid[m.rezTarget]
            if target then GameTooltip:AddLine("Assigned to " .. target.name, 1, 0.83, 0.3) end
            if R.IsLeader("player") then GameTooltip:AddLine("Shift-click to assign your target or clear the same target.", 0.4, 0.85, 1) end
        end
        GameTooltip:AddLine(D:Source(m, m.spells[a.key]), 0.6, 0.8, 1)
        if m ~= D.me and R.MessagesBlocked() then
            GameTooltip:AddLine("Group reports paused. Casts may be hidden.", 1, 0.73, 0.28)
        elseif m ~= D.me and not settings().locked then
            GameTooltip:AddLine("Click to whisper a request for " .. a.label .. ".", 0.4, 0.85, 1)
        end
        if m ~= D.me and not cell.finish then GameTooltip:AddLine("Alt-click to mark used locally.", 1, 0.83, 0.3) end
        if cell.status == "Last ready" then
            local t = m.spells[a.key]
            local age = t and t.observed and math.max(0, math.floor(GetTime() - t.observed))
            GameTooltip:AddLine(age and ("Last confirmed ready " .. age .. "s ago. No use observed since.") or "Last known ready.", 1, 0.73, 0.28)
        elseif cell.status == "~Ready" then GameTooltip:AddLine("Timer elapsed. Waiting for the player to confirm.", 1, 0.73, 0.28)
        elseif cell.estimated then GameTooltip:AddLine("Estimated from the last timer or visible use.", 1, 0.73, 0.28)
        elseif cell.status == "Unknown" or cell.status == "No report" then
            GameTooltip:AddLine("Availability is unconfirmed.", 0.7, 0.8, 0.9)
        end
        local age = m.reported and math.max(0, math.floor(GetTime() - m.reported))
        GameTooltip:AddLine(age and ("Last player report " .. age .. "s ago") or "No player report", 0.6, 0.75, 0.85)
    else GameTooltip:AddLine("Preview only  /  " .. (previewNames[a.class] or a.class), 0.6, 0.75, 0.85) end
    GameTooltip:AddLine("Drag to move  /  Wheel to resize  /  Right-click to configure", 0.65, 0.72, 0.78)
    GameTooltip:Show()
end
function Bar:Create()
    local f = CreateFrame("Frame", nil, UIParent)
    self.frame = f
    f:SetClampedToScreen(true); f:SetFrameStrata("HIGH")
    f:SetScript("OnHide", finishDrag)
    f.cells = {}
    f.grip = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.grip:SetSize(12, 44); f.grip:SetPoint("TOPLEFT"); box(f.grip, 0.04, 0.09, 0.14)
    f.grip:EnableMouse(true); f.grip:EnableMouseWheel(true); drag(f.grip)
    for i = 1, 3 do
        local dot = f.grip:CreateTexture(nil, "ARTWORK")
        dot:SetSize(4, 3); dot:SetColorTexture(0.3, 0.75, 1, 1); dot:SetPoint("CENTER", 0, (i-2)*6)
    end
end
local function createCell(f, i)
    local cell = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.cells[i] = cell
    cell:SetSize(44, 44); box(cell, 0.04, 0.05, 0.07); drag(cell)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", 2, -2)
    cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    cell.clock = label(cell, "GameFontHighlight")
    local font, _, flags = cell.clock:GetFont()
    cell.font, cell.fontFlags = font, flags
    cell.check = cell:CreateTexture(nil, "OVERLAY")
    cell.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    cell.check:SetSize(20, 20)
    cell.name = label(cell)
    cell.assigned = label(cell)
    cell.assigned:SetPoint("TOPLEFT", cell.icon, "TOPLEFT", 0, 0)
    cell.assigned:SetText("|cffffd24a*|r")
    cell.nameFont, cell.nameSize, cell.nameFlags = cell.name:GetFont()
    cell:SetScript("OnEnter", function() if not f.grabX then Bar.hover = cell; tooltip(cell) end end)
    cell:SetScript("OnLeave", function()
        cell.pressedGUID, cell.pressedSpell = nil, nil
        if Bar.hover == cell then Bar.hover = nil; GameTooltip:Hide() end
    end)
    return cell
end
local function smoothTexture(texture)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end
-- The fill lives behind the labels, leaving the spell icon unobstructed.
local function setFill(cell, remaining)
    local amount = cell.drain and remaining or 1 - remaining
    local width = cell.trackWidth * math.max(0, math.min(1, amount))
    -- Keep the moving edge visible even on the first tick of a long cooldown.
    if cell.finish then width = math.max(2, width) end
    if cell.fillWidth and math.abs(width - cell.fillWidth) < 0.01 then return end
    if not cell.fillWidth or (width > 0) ~= (cell.fillWidth > 0) then cell.fill:SetShown(width > 0) end
    cell.fillWidth = width
    if width > 0 then cell.fill:SetWidth(width) end
end
local fallbackColor = {r=0.55, g=0.62, b=0.70}
local function progress(cell, p, class, finish, duration, ready, estimated, now)
    cell.finish = nil
    if p.layout ~= "bars" or (not ready and not finish) then
        if cell.fill then
            cell.track:Hide(); cell.edge:Hide(); cell.fill:Hide()
            cell.fillWidth = nil
        end
        return
    end
    if not cell.fill then
        cell.track = cell:CreateTexture(nil, "ARTWORK", nil, -1)
        cell.track:SetColorTexture(0.10, 0.16, 0.22, 0.85)
        cell.fill = cell:CreateTexture(nil, "ARTWORK", nil, 0)
        smoothTexture(cell.fill)
        cell.fill:SetPoint("LEFT", cell.track, "LEFT")
        cell.edge = cell:CreateTexture(nil, "ARTWORK", nil, 1)
        smoothTexture(cell.edge)
        cell.edge:SetPoint("RIGHT", cell.fill, "RIGHT")
        cell.edge:SetWidth(2)
    end
    local width, height = p.length - p.barHeight - 2, p.barHeight - 4
    if cell.trackWidth ~= width or cell.trackHeight ~= height then
        cell.trackWidth, cell.trackHeight = width, height
        cell.track:ClearAllPoints()
        cell.track:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", p.barHeight, 2)
        cell.track:SetSize(cell.trackWidth, height)
        cell.fill:SetHeight(height)
        cell.edge:SetHeight(height)
    end
    cell.drain = p.drain
    cell.track:SetShown(p.back ~= "Clear")
    if p.back == "Black" or p.back == "Slate" then cell.track:SetColorTexture(unpack(backs[p.back]))
    else cell.track:SetColorTexture(0.10, 0.16, 0.22, 0.85) end
    cell.edge:SetShown(not ready)
    -- Keep the class hue behind white labels, even for priests at full opacity.
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or fallbackColor
    local r, g, b = color.r, color.g, color.b
    local shade = math.min(0.85, 0.42 / math.max(0.01, 0.30*r + 0.59*g + 0.11*b))
    if textures[p.surface] then
        cell.fill:SetTexture(textures[p.surface])
        cell.fill:SetVertexColor(r * shade, g * shade, b * shade, p.fillOpacity / 100)
    else
        cell.fill:SetVertexColor(1,1,1,1)
        cell.fill:SetColorTexture(r * shade, g * shade, b * shade, p.fillOpacity / 100)
    end
    if ready then
        setFill(cell, 0)
    else
        if estimated then
            cell.edge:SetColorTexture(1, 0.78, 0.33, 1)
        else
            cell.edge:SetColorTexture(0.4 + 0.6*r, 0.4 + 0.6*g, 0.4 + 0.6*b, 1)
        end
        cell.finish, cell.duration = finish, duration
        setFill(cell, (finish - now) / duration)
    end
end
-- One shared animation pass. Only change a texture when its edge moves.
local function animate(f)
    local now = GetTime()
    if f.previewTick and now >= f.previewTick then Bar:Refresh(); return end
    for i = 1, f.count do
        local cell = f.cells[i]
        if cell.finish then
            if now >= cell.finish then Bar:Refresh(); return end
            setFill(cell, (cell.finish - now) / cell.duration)
        end
    end
end
local function drawClock(cell, p, seconds)
    local row = p.layout == "bars"
    local text = ""
    if seconds then
        if row then text = cell.status:gsub("^~", "")
        elseif seconds < 100 then text = tostring(seconds)
        else text = math.ceil(seconds / 60) .. "m" end
    elseif cell.status == "~Ready" or cell.status == "Last ready" then
        text = row and "~Ready" or "~OK"
    elseif cell.member and cell.status ~= "Ready" then
        text = "?"
    end
    -- Restore the original row font when switching away from icon layouts.
    local size = row and p.timerSize or (#text <= 2 and 26 or #text == 3 and 17 or 13)
    if cell.clockSize ~= size or cell.clockRow ~= row or cell.face ~= p.face then
        cell.clockSize, cell.clockRow = size, row
        cell.face = p.face
        cell.name:SetFont(fonts[p.face] or cell.nameFont, cell.nameSize, cell.nameFlags)
        if row then cell.clock:SetFont(fonts[p.face] or cell.font, size, cell.fontFlags)
        else cell.clock:SetFont(fonts[p.face] or cell.font, size, "THICKOUTLINE") end
    end
    cell.clock:SetText(text)
end
local function playerLabel(member, ability, row)
    if not member then return previewNames[ability.class] or "Preview" end
    if not row then return member.display end
    return (member.name or member.display):match("^[^%s%-]+") or member.display
end
local function drawCell(cell, m, a, status, estimated, p, seconds)
    local target = m and (a.key == 20484 or a.key == 20707) and D.byGuid[m.rezTarget]
    local stoneName = p.layout == "bars" and p.names and a.key == 20707
        and (target and target.display or (not m and previewNames.PRIEST)) or nil
    if cell.member == m and cell.ability == a and cell.status == status and cell.estimated == estimated
        and cell.stoneName == stoneName and not Bar.layoutDirty then return end
    if cell.stoneName ~= stoneName then
        cell.stoneName = stoneName
        Bar.layoutDirty = true
    end
    if cell.ability ~= a then setAbility(cell, a) end
    cell.member, cell.ability, cell.status, cell.estimated = m, a, status, estimated
    local ready = status == "Ready"
    cell.icon:SetDesaturated(not ready and status ~= "Last ready")
    cell.check:SetShown(ready)
    local row = p.layout == "bars"
    drawClock(cell, p, seconds)
    if estimated then cell.clock:SetTextColor(1, 0.74, 0.24)
    elseif row then cell.clock:SetTextColor(1, 1, 1)
    else cell.clock:SetTextColor(0.85, 0.93, 1) end
    if ready then cell:SetBackdropBorderColor(0.22, 0.94, 0.55, 1)
    elseif estimated then cell:SetBackdropBorderColor(1, 0.65, 0.14, 1)
    elseif seconds and not row then cell:SetBackdropBorderColor(0.22, 0.65, 1, 1)
    else cell:SetBackdropBorderColor(0.27, 0.34, 0.44, 1) end
    cell.assigned:SetShown(target and not stoneName or false)
    if stoneName then
        if not cell.recipient then
            cell.recipient = label(cell)
            cell.recipient:SetTextColor(1, 0.82, 1)
            cell.recipient:SetJustifyH("RIGHT")
        end
        cell.recipient:SetText("|TInterface\\AddOns\\ForeverRaidTeams\\VioletGemHD.tga:14:14|t " .. stoneName)
    end
    if cell.recipient then cell.recipient:SetShown(stoneName ~= nil) end
    cell.name:SetShown(p.names)
    if p.names then
        local suffix = target and row and not stoneName and (" |cffffd24a> " .. target.display .. "|r") or ""
        cell.name:SetText(playerLabel(m, a, row) .. suffix)
        if row then cell.name:SetTextColor(1, 1, 1) else tint(cell.name, a.class) end
    end
    if borders[p.outline] then cell:SetBackdropBorderColor(unpack(borders[p.outline])) end
    cell:SetBackdropColor(unpack(backs[p.back] or backs.Navy))
    if inks[p.ink] then
        cell.name:SetTextColor(unpack(inks[p.ink]))
        if not estimated then cell.clock:SetTextColor(unpack(inks[p.ink])) end
    elseif p.ink == "Class" then
        tint(cell.name, a.class)
        if not estimated then tint(cell.clock, a.class) end
    end
    cell:EnableMouse(not p.locked); cell:EnableMouseWheel(not p.locked)
    cell:Show()
end
local function wrapKey(p)
    if p.layout == "bars" then return "barRows" end
    if p.layout == "vertical" then return "verticalRows" end
    return "columns"
end
local function arrange(f, p, n)
    local bars, across = p.layout == "bars", p.layout == "horizontal"
    local gap, inset = p.gap, 14
    local width = bars and p.length or 44
    local height = bars and p.barHeight or (p.names and 59 or 44)
    local w, h = width + gap, height + gap
    local scale = p.size / 44
    local maxW, maxH = UIParent:GetWidth()-20, UIParent:GetHeight()-20
    local maxCols = math.max(1, math.floor((maxW/scale - inset + gap)/w))
    local maxRows = math.max(1, math.floor((maxH/scale + gap)/h))
    local cols, rows
    if across then
        cols = math.min(n, maxCols, math.max(p.columns, math.ceil(n/maxRows)))
        rows = math.ceil(n/cols)
    else
        rows = math.min(n, maxRows, math.max(p[wrapKey(p)], math.ceil(n/maxCols)))
        cols = math.ceil(n/rows)
    end
    local totalW, totalH = inset + cols*w - gap, rows*h - gap
    scale = math.min(scale, maxW/totalW, maxH/totalH)
    -- Compare our own values. GetScale() can round-trip through a float.
    if not Bar.layoutDirty and n == f.lastCount and cols == f.cols and rows == f.rows
        and scale == f.layoutScale then return end
    Bar.layoutDirty, f.lastCount, f.cols, f.rows, f.layoutScale = nil, n, cols, rows, scale
    f:SetScale(scale); f:SetSize(totalW, totalH)
    f.grip:SetShown(not p.locked); f.grip:SetHeight(bars and height or 44)
    for i = 1, n do
        local c = f.cells[i]
        local col = across and (i-1)%cols or math.floor((i-1)/rows)
        local row = across and math.floor((i-1)/cols) or (i-1)%rows
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", inset + col*w, -row*h)
        c:SetSize(width, bars and height or 44)
        c:SetHitRectInsets(0, 0, 0, not bars and p.names and -15 or 0)
        c.clock:ClearAllPoints(); c.check:ClearAllPoints(); c.name:ClearAllPoints()
        if bars then
            c.icon:SetSize(height - 4, height - 4)
            local room = math.max(1, width - height - 14 - 3.5 * p.timerSize)
            local stack = c.stoneName and height >= 29 and room < 116
            local nameWidth = room
            if c.stoneName then
                -- Reserve a stable timer column, and give the caster all
                -- the space to the left of the gem and target.
                c.recipient:ClearAllPoints()
                c.recipient:SetFont(fonts[p.face] or c.nameFont, math.min(11, c.nameSize), "OUTLINE")
                local natural = c.recipient.GetUnboundedStringWidth and c.recipient:GetUnboundedStringWidth() or 0
                local cap = math.floor(room * 0.46)
                local targetWidth = stack and room or math.min(cap, natural > 0 and math.ceil(natural)+3 or cap)
                c.recipient:SetPoint("RIGHT", -10 - 3.5 * p.timerSize, stack and -6 or 0)
                c.recipient:SetWidth(targetWidth)
                if not stack then nameWidth = room - targetWidth - 4 end
            end
            c.name:SetPoint("LEFT", height + 4, stack and 6 or 0); c.name:SetJustifyH("LEFT")
            c.name:SetWidth(nameWidth)
            c.check:SetPoint("RIGHT", -7, 0)
            c.clock:SetPoint("RIGHT", -6, 0)
        else
            c.icon:SetSize(40, 40)
            c.name:SetPoint("TOP", c, "BOTTOM", 0, -2); c.name:SetJustifyH("CENTER"); c.name:SetWidth(w)
            c.check:SetPoint("BOTTOMRIGHT", 1, -1)
            c.clock:SetPoint("CENTER")
        end
    end
    position(f, p)
end
function Bar:Hide()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.frame then
        finishDrag()
        self.frame:SetScript("OnUpdate", nil)
        self.frame.previewStart, self.frame.previewTick = nil, nil
        self.frame:Hide()
        for _, c in ipairs(self.frame.cells) do c.member, c.finish, c.status = nil, nil, nil end
    end
    if self.hover then self.hover = nil; GameTooltip:Hide() end
end
-- Independent sample deadlines for the settings preview. No player
-- records, spell scans or messages are involved in this animation.
local sampleOffsets = {0, 10, 4, 7}
function Bar:Refresh()
    local db = CoolGuildToolsCharacterDB
    local p = type(db) == "table" and db.cooldownBar and settings()
    if not p or not p.enabled or R.worldReady == false then return self:Hide() end
    local editing = self.options and self.options:IsShown()
    local live = D.me and inInstance(p)
    if not live and not editing then return self:Hide() end
    if not live and self.timer then self.timer:Cancel(); self.timer = nil end
    if not self.frame then self:Create() end
    if self.frame.grabX then
        if not p.locked then return end
        finishDrag()
    end
    local f, n, now, locked = self.frame, 0, GetTime(), R.MessagesBlocked()
    local animating = false
    local function add(a, m, t)
        n = n + 1
        local cell = f.cells[n] or createCell(f, n)
        local state, fraction, estimated, finish, duration
        if m then
            state, fraction, estimated = D.Status(m, t, locked, now, a)
            if fraction then finish, duration = t.finish, t.full end
        else
            local elapsed = (now - f.previewStart + sampleOffsets[(n-1)%4+1]) % 12
            if elapsed >= 10 then state = "Ready"
            else
                finish, duration = now + (10 - elapsed), 10
                state = ("0:%02d"):format(math.ceil(10 - elapsed))
            end
        end
        if state == "~Ready" and m ~= D.me and m.confirmed and not locked and t.checkedFinish ~= t.finish then
            -- Allow the normal owner update to arrive before asking once.
            t.checkedFinish = t.finish
            D:Recover()
        end
        progress(cell, p, a.class, finish, duration, state == "Ready" or state == "Last ready", estimated, now)
        if cell.finish then animating = true end
        drawCell(cell, m, a, state, estimated, p, finish and math.ceil(finish - now))
    end
    if live then
        for _, a in ipairs(ordered(p)) do
            if p.selected[a.key] then
                for _, m in ipairs(D.members) do
                    if m.online and m.class == a.class then
                        local t = m.spells[a.key]
                        if t or (p.unreported and not m.reported) then add(a, m, t) end
                    end
                end
            end
        end
    end
    if n == 0 and editing and next(p.selected) then
        f.previewStart = f.previewStart or now
        f.previewTick = f.previewStart + math.floor(now - f.previewStart) + 1
        for _, a in ipairs(ordered(p)) do if p.selected[a.key] then add(a) end end
    else
        f.previewStart, f.previewTick = nil, nil
    end
    if editing then
        self.options.title:SetText(f.previewStart and "Raid cooldown bar  /  Preview" or "Raid cooldown bar")
    end
    for i = n + 1, #f.cells do
        local c = f.cells[i]
        c.member, c.ability, c.finish = nil, nil, nil; c:Hide()
    end
    if self.hover then
        if self.hover.ability and not p.locked then tooltip(self.hover) else self.hover = nil; GameTooltip:Hide() end
    end
    f.count = n
    f:SetScript("OnUpdate", (animating or f.previewTick) and animate or nil)
    f:SetShown(n > 0)
    if n > 0 then arrange(f, p, n) end
    if live and not self.timer and next(p.selected) then
        self.timer = C_Timer.NewTimer(0.5, function() self.timer = nil; self:Refresh() end)
    end
end

local function button(f, title, x, y, w, fn)
    local b = CreateFrame("Button", nil, f, "BackdropTemplate")
    box(b, 0.07, 0.12, 0.17); b:SetPoint("TOPLEFT", x, -y); b:SetSize(w, 24)
    b.text = label(b); b.text:SetPoint("CENTER"); b.text:SetText(title)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        fn()
        Bar:Redraw()
    end)
    return b
end
local function choose(b, value)
    if value then
        b:SetBackdropColor(0.055, 0.21, 0.31, 1); b:SetBackdropBorderColor(0.2, 0.65, 0.95, 1)
    else
        b:SetBackdropColor(0.042, 0.066, 0.094, 1); b:SetBackdropBorderColor(0.15, 0.22, 0.28, 1)
    end
end
local limits = {size={22,88}, gap={0,20}, columns={1,40}, verticalRows={1,40},
    barRows={1,40}, length={140,440}, barHeight={22,44}, fillOpacity={20,100}, timerSize={10,18}}
local function slider(f, x, key, y)
    local s = CreateFrame("Slider", nil, f)
    s:SetPoint("TOPLEFT", x, -(y or 475)); s:SetSize(146, 22)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(unpack(limits[key]))
    s:SetValueStep(1); s:SetObeyStepOnDrag(true)
    s.title = label(s); s.title:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 3)
    s.valueLabel = label(s); s.valueLabel:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 0, 3)
    s.valueLabel:SetTextColor(0.35, 0.81, 1)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 5, 0); track:SetSize(136, 4); track:SetColorTexture(0.13, 0.22, 0.29, 1)
    s.fill = s:CreateTexture(nil, "ARTWORK")
    s.fill:SetPoint("LEFT", 5, 0); s.fill:SetHeight(4); s.fill:SetColorTexture(0.08, 0.56, 0.88, 1)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16); thumb:SetColorTexture(0.55, 0.86, 1, 1)
    s:SetThumbTexture(thumb)
    s:SetScript("OnValueChanged", function(_, value)
        local p = settings()
        local field = key == "columns" and wrapKey(p) or key
        value = math.floor(value + 0.5)
        if p[field] ~= value then
            p[field] = value
            Bar:Redraw()
        end
    end)
    return s
end
local function syncSlider(s, title, key, value, text)
    local min, max = unpack(limits[key])
    s.title:SetText(title); s.valueLabel:SetText(text)
    s.fill:SetShown(value > min)
    s.fill:SetWidth(math.max(1, 136*(value-min)/(max-min)))
    if s:GetValue() ~= value then s:SetValue(value) end
end
local optionsHeight = 690
function Bar:Redraw()
    local p, f = settings(), self.options
    if f and f:IsShown() then
        f.toggle.text:SetText(p.enabled and "Bar on" or "Bar off")
        choose(f.toggle, p.enabled)
        for layout, b in pairs(f.layouts) do choose(b, p.layout == layout) end
        for key, b in pairs(f.toggles) do
            choose(b, p[key])
            b.text:SetText((p[key] and "|cff6de599ON|r  " or "|cff889aaaOFF|r  ") .. b.title)
        end
        local count = 0
        for i, a in ipairs(ordered(p)) do
            local b, selected = f.choices[i], p.selected[a.key]
            b.text:SetText(a.label); tint(b.text, a.class); setAbility(b,a)
            choose(b, selected)
            b.check:SetShown(selected == true)
            b.icon:SetDesaturated(not selected)
            if selected then count = count + 1 end
        end
        f.count:SetText(count .. " of " .. #D.abilities .. " abilities")
        local key = wrapKey(p)
        syncSlider(f.size, "Scale", "size", p.size, math.floor(p.size*100/44 + 0.5) .. "%")
        syncSlider(f.gap, "Spacing", "gap", p.gap, p.gap .. " px")
        syncSlider(f.columns, key == "columns" and "Per row" or "Per column", key, p[key], p[key])
        local bars = p.layout == "bars"
        f.length:SetShown(bars); f.barHeight:SetShown(bars)
        f.fillOpacity:SetShown(bars); f.timerSize:SetShown(bars)
        f.fill:SetShown(bars); f.drain:SetShown(bars)
        if bars then
            syncSlider(f.length, "Bar length", "length", p.length, p.length .. " px")
            syncSlider(f.barHeight, "Bar height", "barHeight", p.barHeight, p.barHeight .. " px")
            syncSlider(f.fillOpacity, "Fill opacity", "fillOpacity", p.fillOpacity, p.fillOpacity .. "%")
            syncSlider(f.timerSize, "Timer size", "timerSize", p.timerSize, p.timerSize .. " px")
            choose(f.fill, not p.drain); choose(f.drain, p.drain)
        end
        for key,b in pairs(f.zones) do b:SetChecked(p[key] ~= false) end
        for key,b in pairs(f.alerts) do b:SetChecked(D:AlertEnabled(key)) end
        f.alerts.extraAlerts:SetEnabled(D:AlertEnabled("castAlerts"))
        f.autoReady:SetChecked(R:ReadyEnabled())
        for _,s in ipairs(styles) do
            f.styles[s[1]].text:SetText(s[2] .. "  |cff77d6ff" .. (p[s[1]] or s[3]) .. "|r")
        end
        local height = optionsHeight + (bars and 96 or 0)
        f:SetHeight(height)
        f:SetScale(math.min(1, (UIParent:GetWidth()-20)/490, (UIParent:GetHeight()-20)/height))
    end
    self.layoutDirty = true
    self:Refresh()
end
function Bar:Adjust(key, delta)
    local p = settings()
    local min, max = unpack(limits[key])
    p[key] = math.max(min, math.min(max, p[key] + delta))
    self:Redraw()
end
-- Spell slots are all occupied. As in the roster, dropping on one swaps
-- positions. Keep the saved list untouched until a valid release.
local function spellAtMouse(f)
    for i, b in ipairs(f.choices) do
        if b:IsMouseOver() then return i end
    end
end
local function endSpellDrag(f, cancel)
    local grab = f.spellGrab
    if not grab then return end
    f.spellGrab = nil
    f:SetScript("OnUpdate", nil)
    if not grab.active then return end
    f.ghost:Hide()
    f.choices[grab.index]:SetAlpha(1)
    if grab.target then f.choices[grab.target].drop:Hide() end
    SetCursor(nil)
    local target = not cancel and spellAtMouse(f)
    if target and target ~= grab.index then
        reorder(settings(), grab.index, target)
        Bar:Redraw()
    end
end
local function followSpell(f)
    local g = f.spellGrab
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then endSpellDrag(f); return end
    local x,y = GetCursorPosition()
    if not g.active then
        if (x-g.x)^2 + (y-g.y)^2 < 9 then return end
        local b, a = f.choices[g.index], ordered(settings())[g.index]
        if not f.ghost then
            local ghost = CreateFrame("Frame", nil, f, "BackdropTemplate")
            ghost:SetFrameStrata("TOOLTIP"); ghost:EnableMouse(false)
            box(ghost, 0.045, 0.14, 0.22)
            ghost:SetBackdropBorderColor(0.25, 0.78, 1, 1)
            ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
            ghost.icon:SetSize(20,20); ghost.icon:SetPoint("LEFT",3,0)
            ghost.text = label(ghost); ghost.text:SetPoint("LEFT",31,0)
            ghost:SetSize(b:GetSize()); ghost:SetAlpha(0.82)
            f.ghost = ghost
        end
        setAbility(f.ghost,a)
        f.ghost.text:SetText(a.label); tint(f.ghost.text,a.class)
        g.active, b.skipClick = true, true
        b:SetAlpha(0.28)
    end
    local ghost = f.ghost
    ghost:ClearAllPoints()
    ghost:SetPoint("TOPLEFT", f.choices[g.index], "TOPLEFT",
        (x-g.x)/ghost:GetEffectiveScale(), (y-g.y)/ghost:GetEffectiveScale())
    ghost:Show()
    SetCursor("UI_MOVE_CURSOR")
    local target = spellAtMouse(f)
    if target == g.index then target = nil end
    if target ~= g.target then
        if g.target then f.choices[g.target].drop:Hide() end
        g.target = target
        if target then f.choices[target].drop:Show() end
    end
end
function Bar:CreateOptions()
    local f = CreateFrame("Frame", "CoolGuildToolsCooldownOptions", UIParent, "BackdropTemplate")
    self.options = f
    f:Hide(); f:SetSize(490, optionsHeight); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f:SetScript("OnHide", function() endSpellDrag(f, true); self:Refresh() end)
    box(f, 0.024, 0.042, 0.065)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)
    line:SetColorTexture(0.16, 0.69, 1, 1)
    f.title = label(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 16, -16); f.title:SetText("Raid cooldown bar")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -3, -4); close:SetScript("OnClick", function() f:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "CoolGuildToolsCooldownOptions") end
    f.toggle = button(f, "", 344, 12, 98, function()
        local p = settings(); p.enabled = not p.enabled
        if p.enabled then D:Open() end
    end)
    local help = label(f, "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", 16, -47); help:SetText("Click to toggle. Drag onto a spell to swap.")
    f.alpha = button(f, "A-Z", 325, 42, 72, function() reorder(settings()) end)
    button(f, "Original", 402, 42, 72, function() settings().order = nil end)
    f.count = label(f); f.count:SetPoint("TOPLEFT", 16, -79)
    for i, v in ipairs({"Core", "All", "None"}) do
        button(f, v, 248 + (i-1)*77, 71, 72, function() settings().selected = preset(v:lower()) end)
    end
    f.choices, f.toggles = {}, {}
    for i, a in ipairs(D.abilities) do
        local x, y = 16 + (i-1)%2*232, 103 + math.floor((i-1)/2)*28
        local b = button(f, a.label, x, y, 226, function()
            if f.choices[i].skipClick then f.choices[i].skipClick = nil; return end
            local selected = settings().selected
            local key = ordered(settings())[i].key
            selected[key] = not selected[key] or nil
        end)
        b.drop = b:CreateTexture(nil, "OVERLAY")
        b.drop:SetAllPoints(); b.drop:SetColorTexture(1,0.8,0.2,0.35); b.drop:Hide()
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnMouseDown", function(_, key)
            if key ~= "LeftButton" then return end
            b.skipClick = nil
            local mx, my = GetCursorPosition()
            f.spellGrab = {index=i, x=mx, y=my}
            f:SetScript("OnUpdate", followSpell)
        end)
        b:SetScript("OnMouseUp", function(_, key)
            if key == "LeftButton" then endSpellDrag(f) end
        end)
        b:SetScript("OnDragStart", function() if f.spellGrab then followSpell(f) end end)
        b:SetScript("OnDragStop", function() endSpellDrag(f) end)
        f.choices[i] = b
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 31, 0); tint(b.text, a.class)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 3, 0)
        setAbility(b, a); b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
        b.check = b:CreateTexture(nil, "OVERLAY"); b.check:SetSize(16, 16); b.check:SetPoint("RIGHT", -6, 0)
        b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    end
    f.layouts = {}
    for i, title in ipairs({"Horizontal", "Vertical", "Bars"}) do
        local layout = title:lower()
        f.layouts[layout] = button(f, title, 16 + (i-1)*117, 388, 111, function() settings().layout = layout end)
    end
    f.reset = button(f, "Reset layout", 368, 388, 106, function()
        local p = settings()
        p.size, p.gap, p.layout, p.names = 44, 2, "horizontal", true
        p.columns, p.verticalRows = 16, 40
        p.length, p.barRows, p.drain = 240, 10, false
        p.barHeight, p.fillOpacity, p.timerSize = 30, 72, 12
        p.x, p.y, p.locked = nil, nil, false
    end)
    for i, data in ipairs({{"names","Player names"},{"unreported","Unreported"},{"locked","Lock bar"}}) do
        local key = data[1]
        local b = button(f, "", 16 + (i-1)*155, 420, 148, function()
            local p = settings(); p[key] = not p[key]
        end)
        b.title = data[2]; f.toggles[key] = b
    end
    for i, key in ipairs({"size","gap","columns"}) do
        f[key] = slider(f, 17 + (i-1)*155, key)
    end
    f.length = slider(f, 17, "length", 523)
    f.barHeight = slider(f, 172, "barHeight", 523)
    f.fillOpacity = slider(f, 327, "fillOpacity", 523)
    f.timerSize = slider(f, 17, "timerSize", 571)
    f.fill = button(f, "Fill toward ready", 171, 565, 148, function() settings().drain = false end)
    f.drain = button(f, "Drain toward ready", 326, 565, 148, function() settings().drain = true end)
    f.zones, f.styles = {}, {}
    for i,entry in ipairs({{"raids","Raids"},{"dungeons","Dungeons"},{"bgs","Battlegrounds"},{"ready","CGT ready checks"}}) do
        local key = entry[1]
        local b = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        b:SetPoint("BOTTOMLEFT", ({13,99,199,329})[i], 149); b:SetSize(25,25)
        b.Text:SetText(entry[2])
        if key == "ready" then f.autoReady = b else f.zones[key] = b end
        b:SetScript("OnClick", function()
            if key == "ready" then R:SetReadyEnabled(not R:ReadyEnabled())
            else local p = settings(); p[key] = p[key] == false end
            self:Redraw()
        end)
    end
    f.alerts = {}
    for _, entry in ipairs({
        {"castAlerts", 13, "Group chat", "Announce Grounding Totem and Last Stand in raids. Announce Mana Tide and Fear Ward to the group. Mana Tide also alerts your raid subgroup. Covers Rebirth and Divine Intervention when /say is unavailable."},
        {"extraAlerts", 119, "Add BoP", "Announce Blessing of Protection to the group."},
        {"castSay", 245, "/say", "Use /say for Rebirth and Divine Intervention in PvE instances. Requests always stay private."},
        {"castWhispers", 327, "Whispers", "Whisper the recipient of Soulstone, Innervate, Power Infusion, Rebirth or Divine Intervention."},
    }) do
        local key, x, title, hint = unpack(entry)
        local b = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        f.alerts[key] = b
        b:SetPoint("BOTTOMLEFT", x, 121); b:SetSize(25,25)
        b.Text:SetText(title)
        b:SetScript("OnClick", function()
            settings()[key] = not D:AlertEnabled(key)
            self:Redraw()
        end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(hint, 1, 1, 1, true)
            GameTooltip:AddLine("Only when chat is available. Works with the bar hidden.", 0.6, 0.8, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    for i, s in ipairs(styles) do
        local b = button(f, "", 16 + (i-1)%3*155, 0, 148, function()
            local p, key = settings(), s[1]
            local j = 3
            while j < #s and s[j] ~= (p[key] or s[3]) do j = j+1 end
            p[key] = s[j+1] or s[3]
        end)
        b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 16 + (i-1)%3*155, i <= 3 and 92 or 63)
        f.styles[s[1]] = b
    end
    local reset = button(f, "Reset style", 0, 0, 148, function()
        for _, s in ipairs(styles) do settings()[s[1]] = nil end
    end)
    reset:ClearAllPoints(); reset:SetPoint("BOTTOMLEFT", 326, 63)
    local legend = label(f)
    legend:SetPoint("BOTTOMLEFT", 16, 40)
    legend:SetText("|cff5ce397Ready|r    Reported    |cffffbc4bEstimated / ~OK Likely ready|r    |cffabc3d5? Unverified|r")
    local note = label(f, "GameFontDisableSmall"); note:SetPoint("BOTTOMLEFT", 16, 18)
    note:SetText("Unreported includes possible abilities. Lock lets clicks pass through.")
end
function Bar:Open()
    -- Closing Raid Command cancels an active check and its queued chat lines.
    if R.frame and R.frame:IsShown() and not R.checkRun and not R.chat then R:Close() end
    settings().enabled = true
    self:Configure()
end
function Bar:Configure()
    if not self.options then self:CreateOptions() end
    local p = settings()
    if not p.configured then p.configured, p.enabled = true, true end
    self.options:Show()
    D:Open()
    self:Redraw()
end

function Bar:SetEnabled(enabled)
    local p = settings()
    p.configured, p.enabled = true, enabled
    if enabled then D:Open() end
    self:Redraw()
end
