local _, addon = ...
local C, M = addon.Core, addon.Model
local D = addon.Recipes
local recipeEdges = {0, 0.47, 0.685, 0.90, 1}
local memberEdges = {0, 0.25, 0.50, 0.75, 1}
local P = {rows = {}, offset = 0, offline = true, filter = 0, view = "recipes", cooldownService = 1}
addon.Professions = P
local skillFields = {4, 6, 7, 8, 9}
local emptyProfile = {0, 0, 0, 0, 0, 0, 0, 0, 0}
local function onlineText(online)
    return online and "|cff4ce573Online|r" or "|cff7a7a7aOffline|r"
end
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
    local w, h = self.panel:GetSize()
    local editing = self.draft ~= nil
    if self.layoutView == self.view and self.layoutEditing == editing and self.layoutW == w and self.layoutH == h then return end
    self.layoutView, self.layoutEditing, self.layoutW, self.layoutH = self.view, editing, w, h
    local recipes = self.view == "recipes"
    local top, step = recipes and 207 or 158, recipes and 24 or 28
    local bottom = self.draft and 172 or 26
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 12, -top)
    self.body:SetPoint("BOTTOMRIGHT", -32, bottom)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPRIGHT", -10, -top - 16)
    self.scroll:SetPoint("BOTTOMLEFT", self.body, "BOTTOMRIGHT", 12, 16)
    local width = self.panel:GetWidth() - 44
    self.search:ClearAllPoints(); self.search:SetPoint("TOPLEFT", 14, recipes and -161 or -108)
    self.search:SetWidth(recipes and math.max(100, math.min(280, w - 550)) or math.max(140, math.min(215, w - 340)))
    self.count:SetWidth(200); self.status:SetWidth(math.max(100, self.panel:GetWidth() - 245))
    local column = (self.panel:GetWidth() - 48) / 2
    for i, d in ipairs(self.primary) do
        d:ClearAllPoints(); d:SetPoint("TOPLEFT", 10 + (i - 1) * column, -33)
        d:SetWidth(math.max(120, math.min(175, column - 60)))
    end
    local cardWidth = (self.panel:GetWidth() - 48) / 3
    for i, card in ipairs(self.cooldownCards) do
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", 14 + (i - 1) * (cardWidth + 10), -42)
        card:SetSize(cardWidth, 54); card.title:SetWidth(math.max(45, cardWidth - 40))
    end
    local tileWidth = (self.panel:GetWidth() - 28 - 6 * (#self.tiles - 1)) / #self.tiles
    for i, tile in ipairs(self.tiles) do
        tile:ClearAllPoints(); tile:SetPoint("TOPLEFT", (i - 1) * (tileWidth + 6), 0)
        tile:SetSize(tileWidth, 50)
        tile.icon:SetSize(25, 25)
        tile.title:SetWidth(tileWidth - 4)
    end
    self.visible = math.max(1, math.min(#self.rows, math.floor((self.panel:GetHeight() - top - bottom) / step)))
    local edges = recipes and recipeEdges or memberEdges
    for i, row in ipairs(self.rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -(i - 1) * step)
        row:SetSize(width, step - 1)
        local iconSize = recipes and 20 or 16
        row.icons[1]:SetSize(iconSize, iconSize)
        row.cells[1]:SetFontObject(recipes and "GameFontHighlight" or "GameFontHighlightSmall")
        for col, cell in ipairs(row.cells) do
            local pad = (col == 1 and (recipes and 46 or 12)) or (self.view == "members" and (col == 2 or col == 3) and 20 or 0)
            cell:ClearAllPoints(); cell:SetPoint("LEFT", 8 + edges[col] * width + pad, 0)
            cell:SetWidth(width * (edges[col+1] - edges[col]) - 10 - pad)
        end
        for col, icon in ipairs(row.icons) do
            icon:ClearAllPoints(); icon:SetPoint("LEFT", 8 + (recipes and 22 or col * width / 4), 0)
        end
        if recipes then
            for col, link in ipairs(row.links) do
                link:ClearAllPoints(); link:SetPoint("LEFT", width * edges[col+1], 0)
                link:SetSize(width * (edges[col+2] - edges[col+1]), step - 1)
                link.label:SetWidth(link:GetWidth() - 21)
            end
        end
    end
    for i, header in ipairs(self.headers) do
        local pad = i == 1 and (recipes and 46 or 12) or 0
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", 20 + pad + width * edges[i], -top + 16)
    end
end
function P:FilterRecipes(skill)
    if skill and ((self.recipeCategory == "alchemy" and skill ~= 171) or (self.recipeCategory == "raid" and skill == 171)) then
        self.recipeCategory = "all"; self.recipeFilter:SetDefaultText("All recipes")
    end
    self.recipeSkill, self.expanded, self.offset = skill, nil, 0
    self:Refresh()
end
function P:SetView(view, service)
    if view == self.view and view == "recipes" then return end
    if self.focusGuid or view == "recipes" or self.view == "recipes" then self.search:SetText("") end
    self.focusGuid, self.offset = nil, 0
    self.recipeDraft, self.recipeSkill, self.expanded = nil, nil, nil
    if view ~= "members" then self:CloseEditor() end
    self.view = view
    if view == "recipes" then D.Request() end
    if service then self.cooldownService = service end
    self:Refresh()
end
function P:RefreshCooldownSummary()
    local now = C:CooldownTime()
    for index, card in ipairs(self.cooldownCards) do
        local ready, reports = 0, 0
        for _, member in ipairs(C.ordered) do
            local r = C.db and C.db.cooldowns[member.guid]
            local state = M.CooldownState(r, index, now, member.online)
            if state == "ready" then ready = ready + 1 end
            if r and r[index + 2] >= 0 then reports = reports + 1 end
        end
        card.ready, card.reports = ready, reports
        card.count:SetText(reports > 0 and (ready .. " ready") or "No reports")
        card.count:SetTextColor(reports > 0 and 0.55 or 0.65, reports > 0 and 0.9 or 0.65, reports > 0 and 0.65 or 0.65)
        local chosen = self.view == "cooldowns" and index == self.cooldownService
        card:SetBackdropColor(chosen and 0.055 or 0.075, chosen and 0.16 or 0.09, chosen and 0.23 or 0.10, 1)
        card:SetBackdropBorderColor(chosen and 0.3 or 0.32, chosen and 0.75 or 0.29, chosen and 1 or 0.22, 1)
    end
end
function P:StartCooldownTick()
    if self.cooldownTick or not self.active then return end
    self.cooldownTick = C_Timer.NewTimer(30, function()
        self.cooldownTick = nil
        if not self.active then return end
        if self.view == "cooldowns" then self:Refresh() else self:RefreshCooldownSummary() end
        self:StartCooldownTick()
    end)
end
function P:RefreshMyCooldowns()
    if not addon.Cooldowns then self.status:SetText("Restart WoW to load cooldown tracking"); return end
    self.status:SetText("Reading your crafting cooldowns...")
    addon.Cooldowns:Request(function(message)
        if self.active then self.status:SetText(message); self:Refresh() end
    end)
end
local priorities = {ready = 1, waiting = 2, estimated = 3, unknown = 4, unavailable = 5}
function P:CooldownMatches(q)
    local matches, service = {}, M.cooldownServices[self.cooldownService]
    local now = C:CooldownTime()
    for _, member in ipairs(C.ordered) do
        local r = C.db and C.db.cooldowns[member.guid]
        local profession = C.db and C.db.professions[member.guid]
        local value = r and r[self.cooldownService + 2]
        local eligible = value ~= nil and value ~= -2
        if not eligible and profession then
            for _, field in ipairs({3, 5}) do
                if profession[field] == service.profession and (profession[field + 1] == 0 or profession[field + 1] >= service.skill) then eligible = true end
            end
        end
        local state = M.CooldownState(r, self.cooldownService, now, member.online)
        if eligible and (self.offline or member.online) and (not self.readyOnly or state == "ready")
            and (q == "" or member.name:lower():find(q, 1, true)) then matches[#matches + 1] = member end
    end
    table.sort(matches, function(a, b)
        local sa, ta = M.CooldownState(C.db.cooldowns[a.guid], self.cooldownService, now, a.online)
        local sb, tb = M.CooldownState(C.db.cooldowns[b.guid], self.cooldownService, now, b.online)
        if priorities[sa] ~= priorities[sb] then return priorities[sa] < priorities[sb] end
        if sa == "waiting" and ta ~= tb then return ta < tb end
        return a.name:lower() < b.name:lower()
    end)
    return matches
end
function P:FillCooldownRow(row, member)
    local now = C:CooldownTime()
    local r = C.db.cooldowns[member.guid]
    local state, left, estimate = M.CooldownState(r, self.cooldownService, now, member.online)
    local labels = {ready = "Ready", estimated = "Due / estimated", unknown = "Unknown", unavailable = "Not learned / unavailable"}
    row.cells[2]:SetText(state == "waiting" and (M.CooldownDuration(left) .. (estimate and " / est." or "")) or labels[state])
    row.cells[2]:SetTextColor(state == "ready" and 0.55 or (state == "waiting" and 1 or 0.65),
        state == "ready" and 0.9 or (state == "waiting" and 0.8 or 0.65), state == "ready" and 0.65 or 0.55)
    local age = r and math.max(0, now - r[2])
    row.cells[3]:SetText(not age and "Not reported" or (age < 60 and "Just now" or M.CooldownDuration(age) .. " ago"))
    row.cells[4]:SetText(onlineText(member.online))
    for _, icon in ipairs(row.icons) do icon:Hide() end
end
local function setMemberColor(label, member)
    local info = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
    local color = info and RAID_CLASS_COLORS[info.classFile]
    label:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
end
local function validIcon(id)
    return (not issecretvalue or not issecretvalue(id)) and type(id) == "number"
        and id > 0 and id ~= 134400 -- uncached question mark
end
local function itemTexture(item, fallback)
    local get = C_Item and C_Item.GetItemIconByID or GetItemIcon
    if get then
        local ok, icon = pcall(get, item)
        if ok and validIcon(icon) then return icon end
    end
    local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if instant then
        local ok, _, _, _, _, icon = pcall(instant, item)
        if ok and validIcon(icon) then return icon end
    end
    return fallback
end
-- Use the output's quality, never the quality of the plans or pattern.
-- The catalogue supplies a first-frame value without preloading the item list.
local function itemColor(item, fallback)
    if not item then return 1, 0.855, 0.525 end
    local quality = fallback
    if C_Item and C_Item.GetItemQualityByID then
        local ok, value = pcall(C_Item.GetItemQualityByID, item)
        if ok and (not issecretvalue or not issecretvalue(value)) and type(value) == "number" then
            quality = value
        end
    end
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color then return color.r, color.g, color.b end
    local get = C_Item and C_Item.GetItemQualityColor or GetItemQualityColor
    if get then
        local ok, r, g, b = pcall(get, quality)
        if ok and r and g and b then return r, g, b end
    end
    return 1, 1, 1
end
local function colorRecipe(row)
    local recipe = row.recipe
    local r, g, b = itemColor(recipe.item, recipe.quality)
    row.cells[1]:SetTextColor(r, g, b)
    row.qualityBorder:SetColorTexture(r, g, b, 0.9)
    row.qualityBorder:SetShown(recipe.item ~= nil and row.icons[1]:IsShown())
end
local function recipeTexture(r)
    if r.item then return itemTexture(r.item, r.texture) end
    -- Permanent enchants modify an existing item. Only these use spell art.
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, icon = pcall(C_Spell.GetSpellTexture, r.spell)
        if ok and validIcon(icon) then return icon end
    end
    return r.prof.icon
end
local function recipeRequest(r)
    local getItem = C_Item and C_Item.GetItemInfo or GetItemInfo
    local getSpell = C_Spell and C_Spell.GetSpellLink or GetSpellLink
    local link
    if r.item and getItem then
        local ok, _, value = pcall(getItem, r.item)
        if ok then link = value end
    elseif not r.item and getSpell then
        local ok, value = pcall(getSpell, r.spell)
        if ok then link = value end
    end
    if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" or link == "" then
        link = "[" .. r.name .. "]"
    end
    if r.item then return "Hey, could you craft " .. link .. " for me?" end
    return "Hey, could you apply " .. link .. " for me?"
end

-- Fall back to the link window for items without a wearable appearance.
local function inspectLink(link)
    local tip = ItemRefTooltip
    if not tip then return false end
    local setLink = tip.ItemRefSetHyperlink or tip.SetHyperlink
    if not setLink then return false end
    if ShowUIPanel then ShowUIPanel(tip) end
    if not tip:IsShown() then tip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
    return setLink(tip, link) ~= false
end

local function previewClick(button, item, spell)
    if button and button ~= "LeftButton" then return false end
    if not (IsControlKeyDown and IsControlKeyDown()) then return false end
    local link = item and ("item:" .. item) or ("spell:" .. spell)
    if item and DressUpItemLink then
        local ok, dressed = pcall(DressUpItemLink, link)
        if ok and dressed then return true end
    end
    local ok, opened = pcall(inspectLink, link)
    if not ok or not opened then P.status:SetText("Item preview is unavailable right now.") end
    return true
end

local function materialWithIcon(count, name)
    local reagent = D.reagents[name]
    if not reagent then return count .. " " .. name end
    local icon = itemTexture(reagent[1]) or ("Interface\\Icons\\" .. reagent[2])
    return "|T" .. icon .. ":15:15:0:0:64:64:4:60:4:60|t " .. count .. " " .. name
end

local function addRecipeDetails(tip, row, r)
    if tip.NumLines and tip:NumLines() == 0 then tip:AddLine(r.name, itemColor(r.item, r.quality)) end
    local tag = r.kind == "raid" and "  /  Raid gear" or r.kind and "  /  New in Forever" or ""
    tip:AddLine(r.prof.name .. " " .. r.rank .. tag, 1, 0.82, 0.36)
    if tip.AddDoubleLine then
        local hint = "Ctrl-click to inspect"
        if r.item and DressUpItemLink and C_Item and C_Item.IsDressableItemByID then
            local ok, wearable = pcall(C_Item.IsDressableItemByID, r.item)
            if ok and (not issecretvalue or not issecretvalue(wearable)) and wearable then hint = "Ctrl-click to try on" end
        end
        tip:AddDoubleLine("Materials per craft", hint, 0.5, 0.85, 1, 0.72, 0.72, 0.72)
    else
        tip:AddLine("Materials per craft", 0.5, 0.85, 1)
    end
    -- Format only the hovered recipe. Keep the count and name together on each line.
    local materials = r.materials:gsub(", ", "\n"):gsub("(%d+x) ([^\n]+)", materialWithIcon)
    tip:AddLine(materials, 0.95, 0.95, 0.95, true)
    if P.recipeDraft then tip:AddLine("Click to toggle", 0.4, 0.87, 0.53)
    elseif row.more then tip:AddLine("Click to expand or collapse crafters", 0.5, 0.85, 1) end
end

local function showRecipeTooltip(row, loaded)
    local r, ok = row.recipe
    P.pendingTooltipItem = nil
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    local uncached = false
    if r.item and not loaded and C_Item and C_Item.IsItemDataCachedByID and C_Item.RequestLoadItemDataByID then
        local success, cached = pcall(C_Item.IsItemDataCachedByID, r.item)
        uncached = success and (not issecretvalue or not issecretvalue(cached)) and cached == false
    end
    -- TOOLTIP_DATA_UPDATE clears the native lines and replays this info.
    -- Keep the extra lines in the recipe's own draw pass, including rebuilds.
    if not uncached and GameTooltip.ProcessInfo then
        local info = {
            getterName = r.item and "GetItemByID" or "GetSpellByID",
            getterArgs = {r.item or r.spell},
            tooltipPostCall = function(tip)
                if P.hovered == row and row.recipe == r and (not tip.IsOwned or tip:IsOwned(row)) then
                    addRecipeDetails(tip, row, r)
                end
            end,
        }
        local success, shown = pcall(GameTooltip.ProcessInfo, GameTooltip, info)
        if success and shown then return end
        -- A missing native data record can hide the tooltip and release its owner.
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    end
    if r.item and not uncached then
        if GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, r.item) end
        if not ok and GameTooltip.SetHyperlink then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. r.item) end
    elseif not r.item and GameTooltip.SetSpellByID then
        ok = pcall(GameTooltip.SetSpellByID, GameTooltip, r.spell)
    end
    local fallback = not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0)
    if fallback then
        if GameTooltip.IsOwned and not GameTooltip:IsOwned(row) then GameTooltip:SetOwner(row, "ANCHOR_RIGHT") end
        GameTooltip:AddLine(r.name, itemColor(r.item, r.quality))
    end
    addRecipeDetails(GameTooltip, row, r)
    GameTooltip:Show()
    -- Completion can run inside the request. Finish the fallback first so
    -- the callback can replace it without the outer call appending more lines.
    if fallback and r.item and not loaded and C_Item and C_Item.RequestLoadItemDataByID then
        P.pendingTooltipItem = r.item
        if not pcall(C_Item.RequestLoadItemDataByID, r.item) then P.pendingTooltipItem = nil end
    end
end
-- Rows are recycled without another OnEnter when the pointer stays still.
local function showCrafterTooltip(link)
    local m, r = link.member, link.row.recipe
    GameTooltip:SetOwner(link, "ANCHOR_RIGHT")
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    GameTooltip:AddLine(m.name)
    GameTooltip:AddLine(onlineText(m.online))
    GameTooltip:AddLine(r.name, itemColor(r.item, r.quality))
    GameTooltip:AddLine("Click to draft a whisper", 0.4, 0.87, 0.53)
    GameTooltip:Show()
end
function P:UpdateHover(loaded)
    local owner = self.hovered
    if not owner then return end
    if GameTooltip.IsOwned and not GameTooltip:IsOwned(owner) then
        -- A failed data refresh may hide the tooltip without a mouse leave.
        -- Recover on the next scroll, but never replace another visible tooltip.
        if GameTooltip:IsShown() or not owner:IsMouseOver() then return end
    end
    if owner.recipe then showRecipeTooltip(owner, loaded)
    elseif owner.row and owner.member then showCrafterTooltip(owner)
    else self.hovered = nil; GameTooltip:Hide() end
end
function P:RecipeControls()
    local active, draft = self.view == "recipes", self.recipeDraft
    if draft and (not C.me or C.me.guid ~= draft.guid or C.guild ~= draft.guild) then
        self.recipeDraft, draft = nil, nil
    end
    if not draft and addon.AutoRecipes then addon.AutoRecipes:ResumeEditor() end
    for _, tab in ipairs(self.nav) do
        local chosen = self.view == tab.view
        tab.line:SetShown(chosen)
        tab.label:SetTextColor(chosen and 1 or 0.8, chosen and 0.82 or 0.8, chosen and 0.26 or 0.8)
    end
    self.refreshCooldowns:SetShown(self.view == "cooldowns")
    self.editButton:SetShown(self.view == "members")
    self.detectButton:SetShown(self.view == "members")
    self.offlineButton:SetShown(not active)
    self.recipeBar:SetShown(active)
    self.recipeEdit:SetShown(active)
    self.recipeAll:SetShown(active)
    self.recipeFilter:SetShown(active)
    self.recipeSort:SetShown(active)
    if not active then self.recipeCache = nil end
    if not active or self.sort ~= "level" then self:ClearLevels() end
    self.onlineOnly:SetShown(active and not draft)
    self.recipeCancel:SetShown(draft ~= nil)
    self.recipeScan:SetShown(draft ~= nil)
    if not active then return end
    self.recipeEdit:SetEnabled(C.me ~= nil)
    self.recipeEdit:SetText(draft and "Save & share" or "My recipes")
    self.recipeAll:SetEnabled(self.sort ~= "relevance" or self.recipeSkill ~= nil or self.recipeCategory ~= "all" or self.search:GetText() ~= "" or self.onlineOnly:GetChecked() == true)
end
-- Only item-level sorting needs uncached item data. Read small batches of
-- matching outputs and re-sort once after each batch of replies settles.
function P:ClearLevels()
    if self.levelTimer then self.levelTimer:Cancel() end
    self.levelTimer, self.levels, self.levelQueue = nil, nil, nil
end
local function itemLevel(item)
    local ok, _, _, _, level = pcall(C_Item and C_Item.GetItemInfo or GetItemInfo, item)
    if ok and (not issecretvalue or not issecretvalue(level)) and type(level) == "number" then return level end
end
function P:LoadLevels(matches)
    if not (C_Item and C_Item.GetItemInfo or GetItemInfo) then return end
    self.levels = self.levels or {}
    local queue = {}
    for _, entry in ipairs(matches) do
        local id = entry.recipe.item
        if id and not entry.first and not self.levels[id] then queue[#queue+1] = id end
    end
    self.levelQueue = queue
    if #queue == 0 or self.levelTimer then return end
    local function batch()
        local ids = self.levelQueue
        for i = 1, math.min(16, #ids) do
            local id = table.remove(ids)
            self.levels[id] = itemLevel(id) or 0
        end
        if #ids > 0 then self.levelTimer = C_Timer.NewTimer(0.04, batch)
        else
            self.levelTimer, self.levelQueue, self.recipeCache = nil, nil, nil
            self:QueueRefresh()
        end
    end
    self.levelTimer = C_Timer.NewTimer(0.04, batch)
end
function P:RecipeMatches(q)
    -- Reuse the sorted list when the scroll position or a checkbox in
    -- the draft changes. Roster refreshes replace C.ordered.
    local cache, online = self.recipeCache, self.onlineOnly:GetChecked()
    if not cache or cache.roster ~= C.ordered or cache.revision ~= D.revision or cache.q ~= q
        or cache.skill ~= self.recipeSkill or cache.category ~= self.recipeCategory or cache.sort ~= self.sort
        or cache.online ~= online or cache.draft ~= self.recipeDraft or cache.expanded ~= self.expanded then
        cache = {roster = C.ordered, revision = D.revision, q = q, skill = self.recipeSkill,
            category = self.recipeCategory, online = online, draft = self.recipeDraft, expanded = self.expanded}
        cache.sort = self.sort
        cache.matches, cache.reported, cache.count = D.Find(q, cache.skill, online, cache.draft, cache.expanded, cache.category, self.sort, self.levels)
        if self.sort == "level" then self:LoadLevels(cache.matches) end
        self.recipeCache = cache
    end
    local matches, reported, count = cache.matches, cache.reported, cache.count
    for _, tile in ipairs(self.tiles) do
        local chosen = tile.skill == self.recipeSkill
        tile.title:SetTextColor(1, chosen and 0.83 or 0.95, chosen and 0.34 or 0.88)
        tile.line:SetShown(chosen)
        tile.bg:SetColorTexture(chosen and 0.19 or 0.09, chosen and 0.15 or 0.11, chosen and 0.08 or 0.14, 1)
    end
    self.count:SetText(count .. (count == 1 and " recipe" or " recipes"))
    self.empty:SetText(not self.recipeDraft and self.onlineOnly:GetChecked() and "No matching crafters online." or "No matching recipes.")
    if self.levelTimer then self.status:SetText("Loading item levels...")
    elseif self.recipeDraft then self.status:SetText(self.recipeDraft.note or "Click to select recipes, then save to share.")
    elseif not reported then self.status:SetText("Open your profession to scan, or use My recipes.")
    else self.status:SetText("Click a name to whisper. Click + to see more crafters.") end
    return matches
end
function P:FillRecipeRow(row, entry)
    local r, list, first = entry.recipe, entry.crafters, entry.first or 1
    row.recipe, row.more = r, #list > 2
    row.star:SetShown(first == 1)
    row.star.center:SetShown(not entry.favorite)
    row.star.outer:SetAlpha(entry.favorite and 1 or 0.65)
    row.icons[1]:SetShown(first == 1); row.icons[2]:Hide()
    if first == 1 then row.icons[1]:SetTexture(recipeTexture(r)) end
    for i, cell in ipairs(row.cells) do cell:SetText(""); cell:SetTextColor(1, 1, 1) end
    row.cells[1]:SetText(r.name)
    colorRecipe(row)
    if self.recipeDraft then
        local selected = self.recipeDraft.selected[r.id]
        row.selection:SetShown(not not selected)
        row.cells[2]:SetText(r.prof.name)
        row.cells[4]:SetText(selected and "|cff62e890Yes|r" or "|cff9db3c7+ Add|r")
        return
    end
    if #list == 0 then
        row.cells[2]:SetText("|cff89939eNo reports|r")
    else
        for i, link in ipairs(row.links) do
            local member = list[first+i-1]
            if member then
                link.member = member
                link.label:SetText(member.name)
                setMemberColor(link.label, member)
                link.label:SetAlpha(member.online and 1 or 0.65)
                if member.online then link.dot:SetColorTexture(0.3, 0.9, 0.45, 1)
                else link.dot:SetColorTexture(0.48, 0.48, 0.48, 1) end
                link:Show()
            end
        end
        if row.more and not entry.first then
            row.cells[4]:SetText(self.expanded == r.id and "|cff80ceffLess|r" or ("|cff80ceff+" .. (#list - 2) .. "|r"))
        end
    end
end
function P:Refresh()
    if not self.active or not self.panel or not self.panel:IsVisible() then return end
    self:RefreshCooldownSummary()
    self:RecipeControls()
    local recipes = self.view == "recipes"
    self.professionFilter:SetShown(self.view == "members"); self.readyButton:SetShown(self.view == "cooldowns")
    local titles = self.view == "members" and {"Guild member", "Primary profession", "Primary profession", "Status / updated"}
        or {"Guild member", "Cooldown", "Last report", "Status"}
    if recipes then
        titles = self.recipeDraft and {"Recipe", "Profession", "", "Known"}
            or {"Recipe", "Guild crafters", "", ""}
    end
    for i, header in ipairs(self.headers) do header:SetText(titles[i]) end
    self:Layout()
    local q = self.search:GetText():lower():match("^%s*(.-)%s*$")
    local matches, withoutProfessions, known = {}, {}, 0
    if recipes then matches = self:RecipeMatches(q)
    elseif self.view == "cooldowns" then matches = self:CooldownMatches(q)
    else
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
    end
    self.matches = matches
    self.offset = math.max(0, math.min(self.offset, math.max(0, #matches - self.visible)))
    self.setting = true
    self.scroll:SetMinMaxValues(0, math.max(0, #matches - self.visible)); self.scroll:SetValue(self.offset)
    self.scroll:SetShown(#matches > self.visible); self.setting = false
    local hovered = self.hovered
    local oldRecipe = hovered and (hovered.row or hovered).recipe
    local oldMember = hovered and hovered.member
    for i, row in ipairs(self.rows) do
        local item = i <= self.visible and matches[self.offset + i] or nil
        local member = not recipes and item or nil
        row.member, row.recipe, row.more = member, nil, nil
        row.qualityBorder:Hide()
        for _, link in ipairs(row.links) do link.member = nil end
        if not recipes or not item then row.star:Hide() end
        row:SetShown(item ~= nil)
        row.online:SetShown(member ~= nil)
        row.selection:SetShown(member ~= nil and member.guid == self.focusGuid)
        if recipes and item then
            self:FillRecipeRow(row, item)
        elseif member then
            if member.online then row.online:SetColorTexture(0.3, 0.9, 0.45, 1)
            else row.online:SetColorTexture(0.48, 0.48, 0.48, 1) end
            local r = C.db.professions[member.guid] or emptyProfile
            local editable = M.CanSetRole(C.me, member.guid)
            row.cells[1]:SetText(member.name)
            setMemberColor(row.cells[1], member)
            for col = 2, 4 do row.cells[col]:SetTextColor(1, 1, 1) end
            if self.view == "cooldowns" then self:FillCooldownRow(row, member)
            else
                local first, second = M.ProfessionOrder(r)
                row.cells[2]:SetText(profession(r, first, editable)); row.cells[3]:SetText(profession(r, second, editable))
                for col, icon in ipairs(row.icons) do
                    local prof = M.professionByID[r[col == 1 and first or second]]
                    icon:SetShown(prof ~= nil); if prof then icon:SetTexture(prof.icon) end
                end
                local days = math.floor(math.max(0, C:WallTime() - r[2]) / 86400)
                row.cells[4]:SetText(onlineText(member.online) .. " / "
                    .. (r[2] == 0 and "Not shared" or (days == 0 and "today" or days .. "d ago")))
            end
        end
        for _, link in ipairs(row.links) do if not link.member then link:Hide() end end
    end
    if hovered and (oldRecipe ~= (hovered.row or hovered).recipe or oldMember ~= hovered.member) then self:UpdateHover() end
    if not recipes then
        self.count:SetText(self.view == "cooldowns" and (#matches .. " crafters / " .. self.cooldownCards[self.cooldownService].ready .. " ready online")
            or (#matches .. " shown / " .. known .. " shared profiles"))
        self.empty:SetText(self.view == "cooldowns" and "No matching cooldown reports yet." or "No matching shared profiles. Use My professions to add yours.")
        if self.wasRecipes then self.status:SetText(self.view == "cooldowns" and "Click a crafter to whisper." or "Click a profile to edit / officers can edit everyone") end
    end
    self.empty:SetShown(#matches == 0)
    self.editButton:SetEnabled(C.me ~= nil and C.db ~= nil)
    self.wasRecipes = recipes
end
function P:Edit(name)
    if not C.me or not C.db or not self.panel then return end
    local member = C.me
    if name then member = C:Resolve(name) end
    if not member or not M.CanSetRole(C.me, member.guid) then return end
    self.view, self.recipeDraft, self.recipeSkill, self.expanded = "members", nil, nil, nil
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
    self.panel:UnregisterAllEvents()
    self:ClearLevels()
    self.hovered, self.pendingTooltipItem, self.sort = nil, nil, "relevance"
    self.recipeSort:SetDefaultText("Relevance")
    self.recipeDraft, self.recipeSkill, self.expanded = nil, nil, nil
    if addon.AutoRecipes then addon.AutoRecipes:ResumeEditor() end
    self.recipeCategory, self.recipeCache = "all", nil
    self.recipeFilter:SetDefaultText("All recipes")
    self.onlineOnly:SetChecked(false)
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.cooldownTick then self.cooldownTick:Cancel(); self.cooldownTick = nil end
    self:CloseEditor()
    self.matches, self.focusGuid, self.offset, self.filter, self.view, self.readyOnly = nil, nil, 0, 0, "recipes", false
    self.readyButton:SetChecked(false)
    self.search:SetText(""); self.search:ClearFocus(); self.professionFilter:SetDefaultText("All professions")
    for _, row in ipairs(self.rows) do
        row.member, row.recipe, row.more = nil, nil, nil
        for _, link in ipairs(row.links) do link.member = nil; link.label:SetText(""); link:Hide() end
        row.online:Hide(); row.selection:Hide(); row:Hide()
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
    if addon.Armory and addon.Armory.active then addon.Armory:Close() end
    local frame = CommunitiesFrame
    local guild = C_Club.GetGuildClubId()
    if not guild or frame:GetSelectedClubId() ~= guild then return end
    if addon.UI.active then addon.UI:CloseTeams() end
    C:RefreshGuild()
    self.active, self.nativeMode, self.nativeClub = true, frame:GetDisplayMode(), guild
    self.panel:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    for _, card in ipairs(self.cooldownCards) do
        card.title:SetTextColor(itemColor(card.output, card.quality))
    end
    addon.UI.RaisePanel(self); self.panel:Show(); self:Tabs(); self:Refresh()
    self:StartCooldownTick()
    if C.sync then C.sync:Hello(true) end
    if self.view == "recipes" then D.Request() end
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
    button(p, "Sync", 70, function()
        if C.sync then C.sync:Hello(true) end
        if self.view == "recipes" then D.Request() end
    end):SetPoint("TOPRIGHT", -14, -9)
    self.nav = {}
    local function nav(view, title, x)
        local tab = CreateFrame("Button", nil, p)
        tab:SetSize(78, 28); tab:SetPoint("TOPLEFT", x, -7)
        tab.view = view; self.nav[#self.nav + 1] = tab
        tab.label = text(tab, title, "GameFontHighlight"); tab.label:SetPoint("CENTER")
        tab.line = tab:CreateTexture(nil, "ARTWORK"); tab.line:SetColorTexture(1, 0.76, 0.18, 1)
        tab.line:SetPoint("BOTTOMLEFT", 5, 0); tab.line:SetPoint("BOTTOMRIGHT", -5, 0); tab.line:SetHeight(2)
        tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        tab:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self:SetView(view) end)
        return tab
    end
    self.recipesView = nav("recipes", "Recipes", 125)
    self.membersView = nav("members", "Members", 204)
    self.refreshCooldowns = button(p, "Refresh my CDs", 130, function() self:RefreshMyCooldowns() end)
    self.refreshCooldowns:SetPoint("TOPRIGHT", -94, -9)
    self.recipeEdit = button(p, "My recipes", 118, function()
        if self.recipeDraft then
            if not D.Save(self.recipeDraft) then self.status:SetText("Unable to share. Check guild membership."); return end
            self.recipeDraft = nil
        else self.recipeDraft = D.Draft() end
        self.search:SetText(""); self:FilterRecipes(self.recipeSkill)
    end)
    self.recipeEdit:SetPoint("TOPRIGHT", -94, -9)
    self.recipeScan = button(p, "Scan", 60, function()
        local draft = self.recipeDraft
        if draft then
            local n = D.Scan(draft)
            draft.note = n > 0 and (n .. " detected / check the list before sharing")
                or "Open your profession and scan again, or select crafts below."
            self:Refresh()
        end
    end)
    self.recipeScan:SetPoint("RIGHT", self.recipeEdit, "LEFT", -5, 0)
    self.recipeCancel = button(p, "Cancel", 68, function()
        self.recipeDraft = nil; self.search:SetText(""); self:FilterRecipes(self.recipeSkill)
    end)
    self.recipeCancel:SetPoint("RIGHT", self.recipeScan, "LEFT", -5, 0)
    local bar = CreateFrame("Frame", nil, p); self.recipeBar = bar
    bar:SetPoint("TOPLEFT", 14, -104); bar:SetPoint("TOPRIGHT", -14, -104); bar:SetHeight(50)
    self.tiles = {}
    for i, id in ipairs(D.skills) do
        local tile = CreateFrame("Button", nil, bar)
        self.tiles[i], tile.skill = tile, id
        local prof = M.professionByID[id]
        tile.bg = fill(tile, 0.09, 0.11, 0.14, 1)
        tile.icon = tile:CreateTexture(nil, "ARTWORK")
        tile.icon:SetTexture(prof.icon); tile.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        tile.icon:SetPoint("TOP", 0, -4)
        tile.title = text(tile, prof.name, "GameFontHighlightSmall")
        tile.title:SetPoint("BOTTOM", 0, 5); tile.title:SetJustifyH("CENTER")
        tile.line = tile:CreateTexture(nil, "ARTWORK"); tile.line:SetColorTexture(1, 0.76, 0.18, 1)
        tile.line:SetPoint("BOTTOMLEFT", 0, 0); tile.line:SetPoint("BOTTOMRIGHT", 0, 0); tile.line:SetHeight(2)
        tile:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        tile:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            local skill = tile.skill
            if self.recipeSkill == skill then skill = nil end
            self:FilterRecipes(skill)
        end)
        tile:SetScript("OnEnter", function()
            GameTooltip:SetOwner(tile, "ANCHOR_TOP"); GameTooltip:AddLine(prof.name)
            GameTooltip:AddLine(self.recipeSkill == tile.skill and "Click to show all professions" or "Click to filter recipes", 0.5, 0.85, 1)
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    self.cooldownCards = {}
    for index, service in ipairs(M.cooldownServices) do
        local choice = index
        local card = CreateFrame("Button", nil, p, "BackdropTemplate"); self.cooldownCards[index] = card
        card:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10})
        local icon = card:CreateTexture(nil, "ARTWORK"); icon:SetSize(20, 20); icon:SetPoint("TOPLEFT", 9, -9)
        card.output, card.quality = ({12360, 14342, 15407})[index], ({2, 1, 1})[index]
        icon:SetTexture(itemTexture(card.output, "Interface\\Icons\\" .. service.icon))
        card.title = text(card, service.name, "GameFontHighlight"); card.title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        card.count = text(card, "No reports", "GameFontNormal"); card.count:SetPoint("BOTTOMLEFT", 10, 9)
        local note = text(card, service.item and "Salt Shaker" or M.professionByID[service.profession].name, "GameFontDisableSmall")
        note:SetPoint("BOTTOMRIGHT", -10, 9)
        card:SetScript("OnClick", function(_, button)
            if previewClick(button, card.output) then return end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self:SetView("cooldowns", choice)
        end)
        card:SetScript("OnEnter", function()
            GameTooltip:SetOwner(card, "ANCHOR_TOP"); GameTooltip:AddLine(service.name .. (service.item and " / Salt Shaker" or ""))
            GameTooltip:AddLine("Click to see crafters. Ctrl-click to inspect.", 1, 1, 1, true)
            GameTooltip:AddLine("Ready counts use online reports from the last two hours.", 1, 1, 1, true)
            GameTooltip:AddLine("Offline timers are estimates. Cooldowns are reported hourly and after use.", 0.7, 0.7, 0.7, true); GameTooltip:Show()
        end)
        card:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    self.search = CreateFrame("EditBox", nil, p, "SearchBoxTemplate")
    self.search:SetSize(215, 22); self.search:SetPoint("TOPLEFT", 14, -139); self.search:SetAutoFocus(false)
    self.search:SetMaxLetters(96); self.search:HookScript("OnTextChanged", function()
        self.focusGuid, self.expanded, self.offset = nil, nil, 0; self:QueueRefresh()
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
    self.readyButton = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    self.readyButton:SetPoint("LEFT", self.search, "RIGHT", 12, 0); self.readyButton.Text:SetText("Ready only")
    self.readyButton:SetScript("OnClick", function() self.readyOnly = self.readyButton:GetChecked(); self.offset = 0; self:Refresh() end)
    self.recipeCategory = "all"
    local categories = {{"all", "All recipes"}, {"forever", "New in Forever"}, {"raid", "Raid gear"}, {"alchemy", "Flasks & elixirs"}}
    local category = CreateFrame("DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    self.recipeFilter = category
    category:SetSize(154, 24); category:SetPoint("LEFT", self.search, "RIGHT", 10, 0)
    category:SetDefaultText("All recipes")
    category:SetupMenu(function(_, root)
        for _, option in ipairs(categories) do
            local key, title = option[1], option[2]
            root:CreateRadio(title, function(value) return self.recipeCategory == value end, function(value)
                self.recipeCategory = value
                category:SetDefaultText(title)
                local skill = self.recipeSkill
                if value == "alchemy" then skill = 171
                elseif value == "raid" and skill == 171 then skill = nil end
                self:FilterRecipes(skill)
            end, key)
        end
    end)
    local sort = CreateFrame("DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    self.recipeSort, self.sort = sort, "relevance"
    sort:SetSize(139, 24); sort:SetPoint("LEFT", category, "RIGHT", 8, 0)
    sort:SetDefaultText("Relevance")
    sort:SetupMenu(function(_, root)
        for _, option in ipairs({{"relevance", "Relevance"}, {"rarity", "Rarity"}, {"level", "Item level"},
            {"skill", "Skill required"}, {"crafters", "Most crafters"}}) do
            local id, title = option[1], option[2]
            root:CreateRadio(title, function(value) return self.sort == value end, function(value)
                self.sort = value; sort:SetDefaultText(title); self:FilterRecipes(self.recipeSkill)
            end, id)
        end
    end)
    self.recipeAll = button(p, "Reset", 72, function()
        self.sort = "relevance"; sort:SetDefaultText("Relevance")
        self.recipeCategory = "all"; category:SetDefaultText("All recipes")
        self.onlineOnly:SetChecked(false); self.search:SetText(""); self:FilterRecipes(nil)
    end)
    self.recipeAll:SetPoint("TOPRIGHT", -14, -161)
    self.onlineOnly = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    self.onlineOnly:SetPoint("LEFT", sort, "RIGHT", 8, 0)
    self.onlineOnly.Text:SetText("Online only")
    self.onlineOnly:SetScript("OnClick", function() self:FilterRecipes(self.recipeSkill) end)
    self.headers = {}
    for _, title in ipairs({"Guild member", "Primary profession", "Primary profession", "Status / updated"}) do self.headers[#self.headers + 1] = text(p, title, "GameFontNormalSmall") end
    self.body = CreateFrame("Frame", nil, p); self.body:SetClipsChildren(true)
    self.empty = text(self.body, "No matching shared profiles. Use My professions to add yours.", "GameFontDisableSmall"); self.empty:SetPoint("CENTER")
    for i = 1, 16 do
        local row = CreateFrame("Button", nil, self.body); self.rows[i] = row
        row.online = row:CreateTexture(nil, "ARTWORK"); row.online:SetSize(6, 6); row.online:SetPoint("LEFT", 8, 0)
        local mask = row:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(row.online); row.online:AddMaskTexture(mask); row.online:Hide()
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(_, button)
            if row.recipe then
                if previewClick(button, row.recipe.item, row.recipe.spell) then return end
                if self.recipeDraft then
                    local selected, id = self.recipeDraft.selected, row.recipe.id
                    selected[id] = not selected[id]
                elseif row.more then
                    if self.expanded == row.recipe.id then self.expanded = nil
                    else
                        self.expanded = row.recipe.id
                        if i == self.visible then self.offset = self.offset + 1 end
                    end
                else return end
                self:Refresh()
            elseif row.member and self.view == "members" then self:Edit(row.member.name)
            elseif row.member and addon.Roster then addon.Roster:Whisper(row.member.name) end
        end)
        local star = CreateFrame("Button", nil, row); row.star = star
        star:SetSize(26, 23); star:SetPoint("LEFT", 1, 0)
        -- Cut out the middle of Blizzard's star when this character hasn't pinned it.
        local function starTexture(layer, size)
            local icon = star:CreateTexture(nil, layer)
            icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
            icon:SetSize(size, size); icon:SetPoint("CENTER")
            return icon
        end
        star.outer, star.center = starTexture("ARTWORK", 21), starTexture("OVERLAY", 14)
        star.center:SetVertexColor(0.06, 0.06, 0.06)
        star:SetScript("OnEnter", function()
            star.outer:SetAlpha(1)
            GameTooltip:SetOwner(star, "ANCHOR_RIGHT")
            GameTooltip:AddLine(star.center:IsShown() and "Add to favorites" or "Remove from favorites")
            GameTooltip:AddLine("Only for this character", 0.65, 0.8, 1)
            GameTooltip:Show()
        end)
        star:SetScript("OnLeave", function()
            star.outer:SetAlpha(star.center:IsShown() and 0.65 or 1)
            GameTooltip:Hide()
        end)
        star:SetScript("OnClick", function()
            if not row.recipe then return end
            D.ToggleFavorite(row.recipe)
            GameTooltip:Hide()
            self.recipeCache, self.offset = nil, 0
            self:Refresh()
        end)
        row.links = {}
        for j = 1, 2 do
            local link = CreateFrame("Button", nil, row); row.links[j] = link
            link.label = text(link, "", "GameFontHighlight"); link.label:SetPoint("LEFT", 18, 0)
            link.dot = link:CreateTexture(nil, "ARTWORK"); link.dot:SetSize(6, 6); link.dot:SetPoint("LEFT", 6, 0)
            local dotMask = link:CreateMaskTexture()
            dotMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            dotMask:SetAllPoints(link.dot); link.dot:AddMaskTexture(dotMask)
            link:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            link:SetScript("OnClick", function()
                if link.member and row.recipe and addon.Roster then
                    self.search:ClearFocus()
                    addon.Roster:Whisper(link.member.name, recipeRequest(row.recipe))
                end
            end)
            link.row = row
            link:SetScript("OnEnter", function()
                if link.member then self.hovered = link; showCrafterTooltip(link) end
            end)
            link:SetScript("OnLeave", function()
                if self.hovered == link then self.hovered = nil; GameTooltip:Hide() end
            end)
            link:Hide()
        end
        fill(row, 1, 1, 1, i % 2 == 0 and 0.025 or 0.055)
        row.selection = fill(row, 1, 0.8, 0.35, 0.12, "BORDER"); row.selection:Hide()
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight"); row.cells = {}
        row.icons = {}
        for col = 1, 2 do row.icons[col] = row:CreateTexture(nil, "ARTWORK"); row.icons[col]:SetSize(16, 16) end
        row.icons[1]:SetTexCoord(0.05, 0.95, 0.05, 0.95)
        row.qualityBorder = row:CreateTexture(nil, "BORDER")
        row.qualityBorder:SetPoint("TOPLEFT", row.icons[1], "TOPLEFT", -1, 1)
        row.qualityBorder:SetPoint("BOTTOMRIGHT", row.icons[1], "BOTTOMRIGHT", 1, -1)
        row.qualityBorder:Hide()
        for col = 1, 4 do row.cells[col] = text(row, "") end
        row:SetScript("OnEnter", function()
            if row.recipe then
                self.hovered = row; showRecipeTooltip(row); return
            end
            if not row.member then return end
            local r = C:ProfessionFor(row.member.name)
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:AddLine(row.member.name)
            if self.view == "cooldowns" then
                GameTooltip:AddLine("Click to whisper this crafter", 0.4, 0.87, 0.53)
                GameTooltip:AddLine("Ready means the reported cooldown expired; materials and crafting locations may still be required.", 1, 1, 1, true)
                GameTooltip:AddLine("Unknown means no readable report. Carry your Salt Shaker to report its cooldown.", 0.7, 0.7, 0.7, true)
                GameTooltip:Show(); return
            end
            GameTooltip:AddLine(r and M.ProfessionText(r) or "No professions shared", 1, 1, 1, true)
            if r then GameTooltip:AddLine("Last updated " .. date("%Y-%m-%d %H:%M", r[2]), 0.7, 0.7, 0.7) end
            if M.CanSetRole(C.me, row.member.guid) then GameTooltip:AddLine("Click to edit professions", 0.4, 0.87, 0.53) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function()
            if self.hovered == row then self.hovered, self.pendingTooltipItem = nil, nil end
            GameTooltip:Hide()
        end)
    end
    self.scroll = CreateFrame("Slider", "ForeverProfessionsScrollBar", p, "UIPanelScrollBarTemplate")
    self.scroll:SetPoint("TOPRIGHT", -10, -206); self.scroll:SetPoint("BOTTOMLEFT", self.body, "BOTTOMRIGHT", 12, 16)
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
    p:SetScript("OnEvent", function(_, _, item, success)
        if issecretvalue and (issecretvalue(item) or issecretvalue(success)) then return end
        if not success or not item or not self.active then return end
        for _, card in ipairs(self.cooldownCards) do
            if card.output == item then card.title:SetTextColor(itemColor(item, card.quality)) end
        end
        if self.view ~= "recipes" then return end
        if self.levels and self.levels[item] == 0 then
            local level = itemLevel(item)
            if level and level > 0 then
                self.levels[item] = level
                if not self.levelTimer then self.recipeCache = nil; self:QueueRefresh() end
            end
        end
        if self.pendingTooltipItem == item then
            self.pendingTooltipItem = nil
            if self.hovered and self.hovered.recipe and self.hovered.recipe.item == item then self:UpdateHover(true) end
        end
        for _, row in ipairs(self.rows) do
            if row.recipe and row.recipe.item == item then colorRecipe(row) end
        end
    end)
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
