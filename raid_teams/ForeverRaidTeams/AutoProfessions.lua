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
function A.Read()
    local found, indexed = {}, false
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
                indexed = true
            end
        end
    end
    local skills = C_SkillInfo
    if skills and type(skills.GetSkillLineInfoByID) == "function" then
        if not indexed then
            if type(skills.GetNumSkillLines) ~= "function" then return nil end
            local ok, count = pcall(skills.GetNumSkillLines)
            if not ok or not safe(count) or not M.Integer(count, 1, 1000) then return nil end
            for _, p in ipairs(M.professions) do
                if not readSkill(found, p[1], skills.GetSkillLineInfoByID) then return nil end
            end
        else
            -- First Aid may be absent from older GetProfessions slot layouts.
            for _, id in ipairs(M.secondaryProfessions) do
                if not found[id] and not readSkill(found, id, skills.GetSkillLineInfoByID) then return nil end
            end
        end
    end
    if not next(found) then return nil end -- Cold/empty API reads never erase a saved profile.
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
function A:Queue(delay, reset)
    if not self.worldReady then return end
    if reset then self:Cancel(); self.retries = 0 end
    if self.timer then return end
    self.timer = C_Timer.NewTimer(delay, function() self.timer = nil; self:Scan() end)
end
function A:Scan()
    if not self.worldReady then return end
    if not C.db or not C.me or not C.guild then self.awaitGuild = true; self.candidate = nil; return end
    local ok, guid = pcall(UnitGUID, "player")
    if not ok or not safe(guid) or not M.Guid(guid) or guid ~= C.me.guid then self.awaitGuild = true; return end
    self.awaitGuild = false
    if (InCombatLockdown and InCombatLockdown()) or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        self:Cancel(); return
    end
    local snapshot = self.Read()
    if not snapshot then
        self.candidate, self.candidateKey = nil, nil
        self.retries = (self.retries or 0) + 1
        if self.retries < 4 then self:Queue(self.retries) end
        return
    end
    self.retries = 0
    if equal(C.db.professions[guid], snapshot) then
        self.candidate, self.candidateKey = nil, nil; return
    end
    local key = C.guild .. "/" .. guid
    if self.candidateKey ~= key or not equal(self.candidate, snapshot) then
        self.candidate, self.candidateKey = snapshot, key
        self:Queue(0.5); return
    end
    self.candidate, self.candidateKey = nil, nil
    -- No target argument: only the logged-in character's profile can be changed.
    C:SetProfessions(unpack(snapshot, 3, 9))
end
local events = CreateFrame("Frame")
A.events = events
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
    "SKILL_LINES_CHANGED", "GUILD_ROSTER_UPDATE", "UNIT_GUILD", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        A.worldReady = false; A:Cancel()
    elseif event == "PLAYER_ENTERING_WORLD" then
        A.worldReady = true; A.awaitGuild = true; A:Queue(0.5, true)
    elseif event == "GUILD_ROSTER_UPDATE" then
        if A.awaitGuild then A:Queue(0.25, true) end
    elseif event == "UNIT_GUILD" then
        if unit == "player" then A.awaitGuild = true; A:Queue(0.25, true) end
    else A:Queue(0.25, true) end
end)
