local _, addon = ...
local C, M = addon.Core, addon.Model
local Assist = {}
addon.Assistants = Assist

local function key(core, name)
    local canonical = name and core:Canonical(name)
    return canonical and canonical:lower()
end
function C:TeamContains(team, name, replacing, replacement)
    local wanted = key(self, name)
    if not wanted or not self.db or not M.Integer(team, 1, M.TEAMS) then return false end
    for slot = 1, M.SLOTS do
        local r = self.db.records[team * 100 + slot]
        local value = r and r[3]
        if slot == replacing then value = replacement end
        if key(self, value) == wanted then return true end
    end
    return false
end
function C:TeamAssistant(team, name)
    local wanted = key(self, name)
    if not wanted or not self:TeamContains(team, name) then return false end
    for bucket = 1, M.SLOTS do
        local r = self.db.teamAssistants[team * 100 + bucket]
        if r and r[3] ~= "" and key(self, r[3]) == wanted then return true end
    end
    return false
end
function C:MissingAssistants(team, replacing, replacement)
    local missing = {}
    for bucket = 1, M.SLOTS do
        local id = team * 100 + bucket
        local r = self.db.teamAssistants[id]
        if r and r[3] ~= "" and not self:TeamContains(team, r[3], replacing, replacement) then missing[#missing + 1] = id end
    end
    return missing
end
function C:ClearAssistantKeys(keys)
    for _, id in ipairs(keys) do
        local r = {self.db.clock + 1, self.me.guid, ""}
        if M.MergeTeamAssistant(self.db, id, r) then self.sync:TeamAssistantRecord(id, r) end
    end
end
function C:TeamAssistantChanged(id, record)
    if addon.Assisting then
        if id and record and record[3] ~= "" then addon.Assisting:AssignmentChanged(math.floor(id / 100), record[3]) end
        addon.Assisting:Wake()
    end
    if addon.UI then addon.UI:Refresh() end
end
function C:SetTeamAssistant(team, name, enabled)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can assign assistants" end
    if not M.Integer(team, 1, M.TEAMS) or type(enabled) ~= "boolean" or not self:TeamContains(team, name) then
        return false, "Choose a player in this team"
    end
    local wanted, matches, free = key(self, name), {}, nil
    for bucket = 1, M.SLOTS do
        local id = team * 100 + bucket
        local r = self.db.teamAssistants[id]
        if r and r[3] ~= "" and key(self, r[3]) == wanted then matches[#matches + 1] = id end
        if not free and (not r or r[3] == "" or not self:TeamContains(team, r[3])) then free = id end
    end
    if enabled and #matches > 0 then return true end
    if not enabled and #matches == 0 then return true end
    if enabled and not free then return false, "All assistant assignments are occupied" end
    local writes = enabled and 1 or #matches
    if self.db.clock > 2000000000 - writes then return false, "Roster revision limit reached" end
    local updated
    if enabled then
        local r = {self.db.clock + 1, self.me.guid, self:Canonical(name)}
        if not M.MergeTeamAssistant(self.db, free, r) then return false, "Could not save this assistant" end
        self.sync:TeamAssistantRecord(free, r)
        updated = r
    else self:ClearAssistantKeys(matches) end
    self:TeamAssistantChanged(free, updated)
    return true
end

-- One explicitly selected team, at most one in-flight promotion. No idle poll,
-- no roster-index caching, no leadership transfer and no automatic demotions.
function Assist.New(core, api, schedule, now)
    return setmetatable({core = core, api = api, schedule = schedule, now = now, status = "Saved assists idle"}, {__index = Assist})
end
function Assist:Publish(message) self.status = message end
function Assist:Stop(message)
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.run = nil
    if message then self:Publish(message) end
end
function Assist:Schedule(delay)
    if self.run and not self.timer then self.timer = self.schedule(delay, function() self.timer = nil; self:Tick() end) end
end
function Assist:Select(team)
    local c = self.core
    if not c.db or not c.guild or not M.Integer(team, 1, M.TEAMS) then return end
    if not self.run or self.run.team ~= team or self.run.db ~= c.db or self.run.guild ~= c.guild then
        self:Stop(); self.run = {team = team, db = c.db, guild = c.guild}
    end
    self.selectedTeam = team
    self:Wake()
end
function Assist:Wake()
    if not self.run then return end
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.run.notReady = nil
    self:Schedule(0.05)
end
function Assist:Pause()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.run and self.run.pending and not self.run.pausedAt then self.run.pausedAt = self.now() end
    if self.run then self:Publish("Saved assists paused for combat or restrictions") end
end
function Assist:LeadershipChanged()
    if self.run and self.run.pending then
        if self.run.attemptedNames then self.run.attemptedNames[self.run.pending.name] = nil end
        self.run.pending, self.run.pausedAt = nil, nil
    end
    self:Wake()
end
function Assist:Apply(team)
    if not self.core.db or not self.core.guild or not M.Integer(team, 1, M.TEAMS) then return false, "Select a saved team first" end
    if not self.api.available() then return false, "Assist promotion API unavailable" end
    local state = self.api.state()
    if state.blocked then return false, "Apply saved assists outside combat and restrictions" end
    if not state.raid then return false, "Join a raid first" end
    if not state.leader then return false, "Only the actual raid leader can grant assist" end
    if state.instance then return false, "Saved assists are unavailable in matchmaking groups" end
    self:Stop(); self:Select(team); return true
end
function Assist:RosterNotReady()
    local r = self.run
    r.notReady = (r.notReady or 0) + 1
    self:Publish("Saved assists waiting for readable raid data")
    if r.notReady <= 5 then self:Schedule(0.2) end
end
function Assist:AssignmentChanged(team, name)
    local r = self.run
    if r and r.team == team and r.attemptedNames then
        local nameKey = key(self.core, name)
        if nameKey then r.attemptedNames[nameKey] = nil end
    end
end
function Assist:Tick()
    local r, c = self.run, self.core
    if not r then return end
    if c.db ~= r.db or c.guild ~= r.guild then self:Stop("Saved assists stopped / guild changed"); return end
    if not self.api.available() then self:Publish("Assist promotion API unavailable"); return end
    local state = self.api.state()
    if state.blocked then self:Pause(); return end
    if r.pausedAt then
        if r.pending then r.pending.at = r.pending.at + self.now() - r.pausedAt end
        r.pausedAt = nil
    end
    if not state.raid then
        if r.sawRaid then self:Stop("Saved assists stopped / raid ended")
        else self:Publish("Saved assists waiting for raid formation") end
        return
    end
    r.sawRaid = true
    -- Saved guild assignments never confer actual group authority.
    if not state.leader then self:Publish("Saved assists waiting for the actual raid leader"); return end
    if state.instance then self:Publish("Saved assists unavailable in matchmaking groups"); return end
    if state.unavailable then self:RosterNotReady(); return end
    local present = {}
    for _, e in ipairs(state.entries) do
        local nameKey = key(c, e.name)
        if not nameKey or not M.Integer(e.rank, 0, 2) then self:RosterNotReady(); return end
        present[nameKey] = e
    end
    r.notReady = nil
    if r.pending then
        local p = r.pending
        local e = present[p.name]
        if not e or e.rank > 0 or not c:TeamAssistant(r.team, e.name) then r.pending = nil
        elseif self.now() - p.at >= 4 then
            -- One failed attempt ends this watch; do not fight manual demotions
            -- or retry a restricted API endlessly on roster events.
            self:Stop("Assist promotion not confirmed / use /cgtassist apply to retry"); return
        else self:Schedule(0.2); return end
    end
    for _, e in ipairs(state.entries) do
        local nameKey = key(c, e.name)
        if e.rank > 0 and c:TeamAssistant(r.team, e.name) then
            r.attemptedNames = r.attemptedNames or {}; r.attemptedNames[nameKey] = true
        end
        if e.rank == 0 and c:TeamAssistant(r.team, e.name) and not (r.attemptedNames and r.attemptedNames[nameKey]) then
            if r.lastAction and self.now() - r.lastAction < 0.3 then self:Schedule(0.3); return end
            r.attemptedNames = r.attemptedNames or {}
            r.attemptedNames[nameKey] = true
            r.lastAction = self.now(); r.pending = {name = nameKey, at = self.now()}
            self:Publish("Applying saved assist to " .. e.name)
            if not self.api.promote(e.target or e.name) then self:Stop("Client rejected assist promotion / use /cgtassist apply to retry"); return end
            self:Schedule(0.2); return
        end
    end
    -- Forget departed players, allowing re-promotion when they rejoin the raid.
    for name in pairs(r.attemptedNames or {}) do if not present[name] then r.attemptedNames[name] = nil end end
    local saved, demoted = 0, 0
    for bucket = 1, M.SLOTS do
        local assigned = c.db.teamAssistants[r.team * 100 + bucket]
        if assigned and assigned[3] ~= "" and c:TeamAssistant(r.team, assigned[3]) then saved = saved + 1 end
    end
    for name, e in pairs(present) do
        if e.rank == 0 and c:TeamAssistant(r.team, e.name) and r.attemptedNames and r.attemptedNames[name] then demoted = demoted + 1 end
    end
    self:Publish(demoted > 0 and (demoted .. " saved assists remain manually demoted / /cgtassist apply to reapply")
        or (saved > 0 and "Saved assists checked / watching for joins" or "No assistants saved for this team"))
end

local function plain(v) return not issecretvalue or not issecretvalue(v) end
local function liveState()
    if InCombatLockdown() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then return {blocked = true} end
    local raid, leader = IsInRaid(), UnitIsGroupLeader("player")
    if not plain(raid) or not plain(leader) then return {blocked = true} end
    local state = {raid = raid, leader = leader, entries = {},
        instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or false}
    if not raid or not leader or state.instance then return state end
    local size = GetNumGroupMembers()
    if not plain(size) or not M.Integer(size, 1, 40) then state.unavailable = true; return state end
    for index = 1, size do
        local name, rank = GetRaidRosterInfo(index)
        local character, realm = UnitFullName("raid" .. index)
        if not plain(rank) or not M.Integer(rank, 0, 2) then
            state.unavailable = true; return state
        end
        local fullName
        if plain(character) and plain(realm) and type(character) == "string" and character ~= "" then
            fullName = type(realm) == "string" and realm ~= "" and (character .. "-" .. realm) or character
        end
        if not fullName and plain(name) and type(name) == "string" then fullName = name end
        local target = plain(name) and type(name) == "string" and name ~= "" and name or fullName
        if not M.CleanText(target, 96) or target == "" then state.unavailable = true; return state end
        local matched = C:Canonical(fullName)
        if not matched then state.unavailable = true; return state end
        -- Group placement uses GUIDs. Use the same authoritative guild identity
        -- for matching saved assists when Forever omits/changes a realm suffix.
        -- The promotion itself still targets the freshly read native raid name.
        if UnitGUID and C.ResolveGuid then
            local ok, guid = pcall(UnitGUID, "raid" .. index)
            if ok and plain(guid) and M.Guid(guid) then
                local member = C:ResolveGuid(guid)
                if member then matched = member.name end
            end
        end
        state.entries[#state.entries + 1] = {name = matched, target = target, rank = rank}
    end
    return state
end
local function promoteAPI() return C_PartyInfo and C_PartyInfo.PromoteToAssistant or PromoteToAssistant end
addon.Assisting = Assist.New(C, {state = liveState, available = function()
        return type(promoteAPI()) == "function" and type(GetRaidRosterInfo) == "function" and type(UnitFullName) == "function"
    end,
    promote = function(name)
        local fn = promoteAPI(); if not fn then return false end
        local ok, result = pcall(fn, name, true)
        return ok and result ~= false
    end}, function(delay, fn) return C_Timer.NewTimer(delay, fn) end, function() return GetTime() end)
local events = CreateFrame("Frame")
addon.Assisting.events = events
for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT", "ADDON_RESTRICTION_STATE_CHANGED"}) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then addon.Assisting:Stop("Saved assists idle"); addon.Assisting.selectedTeam = nil
    elseif event == "PLAYER_REGEN_DISABLED" then addon.Assisting:Pause()
    elseif event == "PARTY_LEADER_CHANGED" then addon.Assisting:LeadershipChanged()
    else addon.Assisting:Wake() end
end)
if SlashCmdList then
    SLASH_CGTASSIST1 = "/cgtassist"
    SlashCmdList.CGTASSIST = function(input)
        local command, teamText = (input or ""):lower():match("^%s*(%a*)%s*(%d*)%s*$")
        local watcher = addon.Assisting
        if command == "apply" then
            local team = teamText ~= "" and tonumber(teamText) or watcher.selectedTeam or (addon.UI and addon.UI.team)
            local ok, why = watcher:Apply(team)
            if not ok then watcher:Publish(why) else watcher:Publish("Applying saved assists / waiting for raid confirmation") end
        end
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("Cool Guild Tools / " .. watcher.status .. " / /cgtassist apply [team] to reapply") end
    end
end
