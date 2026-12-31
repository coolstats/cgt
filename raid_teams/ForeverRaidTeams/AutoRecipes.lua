local _, addon = ...
local C, D, M = addon.Core, addon.Recipes, addon.Model
local A = {events = CreateFrame("Frame"), learned = {}, confirmed = {}}
addon.AutoRecipes = A

local function identity()
    if not C.me or not C.db or not C.sync or not C.guild then return end
    local ok, guid = pcall(UnitGUID, "player")
    if ok and (not issecretvalue or not issecretvalue(guid)) and guid == C.me.guid then return guid end
end

local function cancel(key)
    if A[key] then A[key]:Cancel(); A[key] = nil end
end

local function say(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("Cool Guild Tools recipes  " .. text) end
end

local function reminders()
    local db = addon.Onboarding:Data()
    if type(db.recipeReminders) ~= "table" then db.recipeReminders = {} end
    return db.recipeReminders
end

local function openBook(button)
    if D.ScanBlocked() or not identity() then return end
    local open = C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill
    local ok, opened = pcall(open, button.skill)
    if ok and (not issecretvalue or not issecretvalue(opened)) and opened == true then
        A.opened = button.skill
        A.frame.body:SetText("Checking your recipes. Keep the profession window open for a moment.")
        A:Queue(0.35)
    else
        A.frame.body:SetText("Open " .. M.professionByID[button.skill].name .. " from your spellbook to scan it. You can also select crafts under My recipes.")
    end
end

function A:CreatePrompt()
    local f = CreateFrame("Frame", "CoolGuildToolsRecipePrompt", UIParent, "BackdropTemplate")
    self.frame = f
    f:Hide(); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    f:SetBackdropColor(0.025, 0.045, 0.065, 0.99); f:SetBackdropBorderColor(0.15, 0.6, 0.9, 1)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18); title:SetText("Share your guild recipes")
    f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.body:SetPoint("TOP", 0, -48); f.body:SetWidth(338); f.body:SetJustifyH("CENTER")
    f.buttons = {}
    local later = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    later:SetSize(110, 24); later:SetPoint("BOTTOM", 0, 15); later:SetText("Later")
    later:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnHide", function() self.opened = nil end)
    if UISpecialFrames then table.insert(UISpecialFrames, "CoolGuildToolsRecipePrompt") end
end

function A:Prompt()
    cancel("promptTimer")
    if not self.world or D.ScanBlocked() or self.guild ~= C.guild or self.guid ~= identity() then
        self.pending = true
        return
    end
    if addon.Professions and addon.Professions.recipeDraft then self.editing = true; return end
    local setup = addon.Onboarding
    if setup.frame and setup.frame:IsShown() then
        if not self.hooked then
            self.hooked = true
            setup.frame:HookScript("OnHide", function()
                if self.missing then self:Queue(0.4) end
            end)
        end
        return
    end
    local seen, count = reminders(), 0
    local visible = self.frame and self.frame:IsShown()
    for _, skill in ipairs(self.missing or {}) do
        if self.manual or visible or not seen[skill] then
            if not self.frame then self:CreatePrompt() end
            count = count + 1
            local b = self.frame.buttons[count]
            if not b then
                b = CreateFrame("Button", nil, self.frame, "UIPanelButtonTemplate")
                b:SetPoint("TOP", 0, -96 - (count - 1) * 36); b:SetSize(230, 29)
                b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 8, 0)
                b:SetScript("OnClick", openBook)
                self.frame.buttons[count] = b
            end
            local p = M.professionByID[skill]
            b.skill = skill; b.icon:SetTexture(p.icon); b:SetText("Scan " .. p.name); b:Show()
            seen[skill] = true
        end
    end
    if count > 0 then
        local f = self.frame
        for i = count + 1, #f.buttons do f.buttons[i]:Hide() end
        if self.opened then
            f.body:SetText("No matches yet for " .. M.professionByID[self.opened].name .. ". If you know a listed craft, select it in My recipes and click Save & share.")
        else
            f.body:SetText("Open each profession below to scan and share learned recipes. If nothing appears, select crafts in My recipes.")
        end
        f:SetSize(376, 146 + count * 36); f:Show()
    elseif visible then self.frame:Hide() end
    self.manual, self.missing = nil, nil
end

-- Only offer professions with a tracked craft within the character's skill range.
-- A closed spellbook returning false alone cannot confirm an empty recipe list.
local function unresolved(profile, job)
    local missing = {}
    if profile then
        for _, field in ipairs({3, 5, 8}) do
            local skill = field == 8 and 129 or profile[field]
            local rank = field == 8 and profile[8] or profile[field + 1]
            local min = job.minimum[skill]
            if min and not A.confirmed[skill] and (rank >= min or (field ~= 8 and rank == 0)) then
                missing[#missing + 1] = skill
            end
        end
    end
    return missing
end

function A:Finish(job)
    -- Take a fresh copy so a partial scan cannot erase an earlier report.
    local draft, added = D.Draft(), 0
    local hidden = addon.Onboarding:Data().recipeHidden
    for id in pairs(job.matches) do
        if not draft.selected[id] and not (type(hidden) == "table" and hidden[id]) then
            draft.selected[id] = true; added = added + 1
        end
    end
    if added > 0 and D.Save(draft) then
        local p = addon.Professions
        if p and p.active and p.view == "recipes" then p:QueueRefresh() end
    end
    if not self.pending then self.learned = {} end
    self.guild, self.guid = job.guild, job.guid
    for skill in pairs(job.found) do self.confirmed[skill] = true end
    if job.found[self.opened] then self.opened = nil end
    self.missing = unresolved(C.db.professions[job.guid], job)
    if self.manual then
        say(job.total .. " detected, " .. added .. " new. Review your list under Professions > My recipes.")
    end
    cancel("promptTimer")
    local wait = self.afterLogin - GetTime()
    if #self.missing > 0 and not self.manual and wait > 0 then
        self.promptTimer = C_Timer.NewTimer(wait, function() self:Prompt() end)
    else self:Prompt() end
end

-- Spread catalogue reads over frames. Coalesce bursts of profession events into
-- one follow-up pass, even when the data source changes during a scan.
local function schedule(delay, job)
    A.timer = C_Timer.NewTimer(delay, function()
        A.timer = nil
        A:Step(job)
    end)
end

function A:Queue(delay)
    self.pending = true
    if self.world and not self.timer then schedule(delay or 0.2) end
end

function A:Step(job)
    local guid = identity()
    if not self.world or not guid or D.ScanBlocked() then self.pending = true; return end
    if addon.Professions and addon.Professions.recipeDraft then
        self.editing, self.pending = true, nil
        return
    end
    if not job then
        self.pending = nil
        job = {guid = guid, guild = C.guild, index = 1, total = 0, matches = {}, found = {}, minimum = {}}
    elseif job.guid ~= guid or job.guild ~= C.guild then
        self:Queue()
        return
    end
    local book = D.OwnBook()
    local last = math.min(job.index + 31, #D.list)
    for i = job.index, last do
        local r = D.list[i]
        local known = self.learned[r.spell] or D.Detect(r, book)
        if known == true then
            job.matches[r.id], job.found[r.skill] = true, true
            job.total = job.total + 1
        else
            job.minimum[r.skill] = math.min(job.minimum[r.skill] or r.rank, r.rank)
        end
    end
    job.index = last + 1
    if last < #D.list then schedule(0.01, job)
    else
        self:Finish(job)
        if self.pending then schedule(0.15) end
    end
end

function A:ResumeEditor()
    if self.editing then self.editing = nil; self:Queue() end
end

for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "GUILD_ROSTER_UPDATE",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED", "NEW_RECIPE_LEARNED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED"}) do
    pcall(A.events.RegisterEvent, A.events, event)
end
A.events:SetScript("OnEvent", function(_, event, id, _, base)
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        A.world = false
        if A.timer or A.promptTimer then A.pending = true end
        cancel("timer"); cancel("promptTimer"); cancel("listTimer")
        if A.frame then A.frame:Hide() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        A.world = true
        if not A.afterLogin then A.afterLogin = GetTime() + 6; A:Queue(1.5)
        elseif A.pending then A:Queue() end
    elseif event == "PLAYER_REGEN_DISABLED" or (event == "ADDON_RESTRICTION_STATE_CHANGED" and D.ScanBlocked()) then
        if A.frame then A.frame:Hide() end
        if A.promptTimer then cancel("promptTimer"); A.pending = true end
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if A.pending and not A.timer and identity() then A:Queue() end
    elseif event == "NEW_RECIPE_LEARNED" then
        -- The event may precede the spellbook update. Match craft spell IDs,
        -- never the legacy IDs used for saved reports.
        if (not issecretvalue or not issecretvalue(id)) and type(id) == "number" then A.learned[id] = true end
        if (not issecretvalue or not issecretvalue(base)) and type(base) == "number" then A.learned[base] = true end
        A:Queue()
    elseif event == "TRADE_SKILL_LIST_UPDATE" then
        -- Blizzard also rebuilds this list when filtering or crafting.
        -- Wait for the final update in a burst instead of scanning each one.
        cancel("listTimer")
        A.listTimer = C_Timer.NewTimer(0.12, function()
            A.listTimer = nil
            A:Queue(0.05)
        end)
    else
        A:Queue()
    end
end)
function A:Request()
    if not identity() then say("Waiting for your guild roster."); return end
    if addon.Professions and addon.Professions.recipeDraft then say("Use Scan in My recipes while editing."); return end
    if D.ScanBlocked() then say("Scan queued until restrictions end.") end
    A.manual, A.confirmed = true, {}
    A:Queue(0.01)
end
