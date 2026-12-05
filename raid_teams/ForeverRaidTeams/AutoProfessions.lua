local _, addon = ...
local C, M = addon.Core, addon.Model
local A = {awaitGuild = true}
addon.AutoProfessions = A
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function add(found, id, rank)
    if not safe(id) or not safe(rank) then return false end
    if not M.professionByID[id] then return true end
    if not M.Integer(rank, 1, 300) then return false end
    if found[id] and found[id] ~= rank then return false end
    found[id] = rank
    return true
end
local function readSkill(found, id, get)
    local ok, info = pcall(get, id)
    if not ok or not safe(info) then return false end
    if info == nil then return true end
    if type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then return false end
    if not safe(info.skillID) or not safe(info.rank) or not safe(info.isHeader) then return false end
    if info.skillID ~= id then return false end
    if info.isHeader then return true end
    if info.rank == 0 then return safe(info.maxRank) and info.maxRank == 0 end
    return add(found, id, info.rank)
end
local function readIndexed()
    local found = {}
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local ok, p1, p2, arch, fish, cook, aid = pcall(GetProfessions)
        if not ok then return nil end
        local slots = {p1, p2, arch, fish, cook, aid}
        -- Fixed indexes retain secondary professions after nil primary slots.
        for i = 1, 6 do
            local index = slots[i]
            if not safe(index) then return nil end
            if index ~= nil then
                if not M.Integer(index, 1, 100000) then return nil end
                local success, _, _, rank, _, _, _, id = pcall(GetProfessionInfo, index)
                if not success or not safe(id) or not safe(rank) or not M.Integer(id, 1, 10000000) then return nil end
                local profession = M.professionByID[id]
                if (i <= 2 and not (profession and profession.primary)) or not add(found, id, rank) then return nil end
            end
        end
    end
    return next(found) and found or nil
end
function A.Read(previous)
    local found, unknown = {}, {}
    local skills = C_SkillInfo
    if skills and type(skills.GetSkillLineInfoByID) == "function" then
        -- Query known IDs directly: no dependency on profession slot indexes,
        -- skill-list counts, collapsed headers or an opened profession window.
        for _, p in ipairs(M.professions) do
            if not readSkill(found, p[1], skills.GetSkillLineInfoByID) then unknown[p[1]] = true end
        end
    else
        for _, p in ipairs(M.professions) do unknown[p[1]] = true end
    end
    local primaryRead = false
    for id in pairs(found) do if M.professionByID[id].primary then primaryRead = true end end
    if not primaryRead then
        local indexed = readIndexed()
        if indexed then
            for id, rank in pairs(indexed) do found[id], unknown[id] = found[id] or rank, nil end
            -- A complete indexed read also knows which primary slots are empty.
            for i = 1, 9 do unknown[M.professions[i][1]] = nil end
        end
    end
    if not next(found) then return nil, "no readable profession skills; try opening your Skills window" end
    -- One unavailable lookup must not discard every other readable skill.
    -- Preserve only that unreadable skill's cached value, never a secret value.
    if previous then
        for _, field in ipairs({3, 5}) do
            local id = previous[field]
            if unknown[id] then found[id] = previous[field + 1] end
        end
        for i, id in ipairs(M.secondaryProfessions) do
            if unknown[id] and previous[i + 6] > 0 then found[id] = previous[i + 6] end
        end
    end
    local r, primary = {1, 0, 0, 0, 0, 0, found[185] or 0, found[129] or 0, found[356] or 0}, 0
    for _, p in ipairs(M.professions) do
        if p[1] and M.professionByID[p[1]].primary and found[p[1]] then
            primary = primary + 1
            if primary > 2 then return nil end
            local field = primary * 2 + 1
            r[field], r[field + 1] = p[1], found[p[1]]
        end
    end
    if M.ProfessionOrder(r) == 5 then r[3], r[4], r[5], r[6] = r[5], r[6], r[3], r[4] end
    return r
end
local function equal(a, b)
    if not a or not b then return false end
    local a1, a2 = M.ProfessionOrder(a)
    local b1, b2 = M.ProfessionOrder(b)
    return a[a1] == b[b1] and a[a1 + 1] == b[b1 + 1] and a[a2] == b[b2] and a[a2 + 1] == b[b2 + 1]
        and a[7] == b[7] and a[8] == b[8] and a[9] == b[9]
end
function A:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.candidate, self.candidateKey = nil, nil
end
function A:Finish(status, success)
    self.pending, self.awaitGuild = false, false
    self.status = status
    if self.report then
        self.report = nil
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("Cool Guild Tools professions: " .. status) end
    end
    local callback = self.onComplete
    self.onComplete = nil
    if callback then callback(status, success) end
end
function A:Request(callback)
    self.onComplete, self.report = callback, true
    if not self.worldReady then self:Finish("Detector not started; restart WoW once", false); return end
    self.pending = true
    self:Queue(0.05, true)
end
function A:Queue(delay, reset)
    if not self.worldReady or not self.pending then return end
    if reset then self:Cancel(); self.retries = 0 end
    if self.timer then return end
    self.timer = C_Timer.NewTimer(delay, function() self.timer = nil; self:Scan() end)
end
function A:Scan()
    if not self.worldReady or not self.pending then return end
    if not C.db or not C.me or not C.guild then
        self.awaitGuild = true; self.candidate = nil
        self:Finish("Waiting for your guild roster; try again shortly", false)
        self.pending, self.awaitGuild = true, true; return
    end
    local ok, guid = pcall(UnitGUID, "player")
    if not ok or not safe(guid) or not M.Guid(guid) or guid ~= C.me.guid then
        self:Finish("Waiting for your current character's guild identity", false)
        self.pending, self.awaitGuild = true, true; return
    end
    self.awaitGuild = false
    if (InCombatLockdown and InCombatLockdown()) or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        self:Cancel(); self:Finish("Detection paused during combat or chat restrictions", false)
        self.pending = true; return
    end
    local snapshot, why = self.Read(C.db.professions[guid])
    if not snapshot then
        self.candidate, self.candidateKey = nil, nil
        self.retries = (self.retries or 0) + 1
        if self.retries < 4 then self:Queue(self.retries)
        else self:Finish(why or "Profession API returned incomplete data", false) end
        return
    end
    self.retries = 0
    if equal(C.db.professions[guid], snapshot) then
        self.candidate, self.candidateKey = nil, nil
        self:Finish("Up to date: " .. M.ProfessionText(snapshot), true); return
    end
    local key = C.guild .. "/" .. guid
    if self.candidateKey ~= key or not equal(self.candidate, snapshot) then
        self.candidate, self.candidateKey = snapshot, key
        self:Queue(0.5); return
    end
    self.candidate, self.candidateKey = nil, nil
    -- No target argument: only the logged-in character's profile can be changed.
    local saved, reason = C:SetProfessions(unpack(snapshot, 3, 9))
    self:Finish(saved and ("Detected: " .. M.ProfessionText(snapshot)) or (reason or "Could not save your professions"), saved)
end
local events = CreateFrame("Frame")
A.events = events
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
    "GUILD_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        A.worldReady = false; A:Cancel(); A.onComplete, A.report = nil, nil
        if event == "PLAYER_LOGOUT" then A.started, A.pending, A.awaitGuild = false, false, false end
    elseif event == "PLAYER_ENTERING_WORLD" then
        A.worldReady = true
        if not A.started then
            A.started, A.pending, A.awaitGuild = true, true, true
            A:Queue(0.5, true)
        elseif A.pending then A:Queue(0.25, true) end
    elseif event == "GUILD_ROSTER_UPDATE" then
        if A.pending and A.awaitGuild then A:Queue(0.25, true) end
    elseif event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        -- Only finish an already requested startup/manual scan. These events
        -- cannot start a fresh read after detection has completed.
        if A.pending then A:Queue(0.25, true) end
    end
end)
if SlashCmdList then
    SLASH_CGTPROFESSIONS1 = "/cgtprof"
    SlashCmdList.CGTPROFESSIONS = function() A:Request() end
end
