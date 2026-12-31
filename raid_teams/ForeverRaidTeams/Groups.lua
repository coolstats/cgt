local _, addon = ...
local C, M = addon.Core, addon.Model
local Groups = {}
addon.Groups = Groups

function Groups.New(core, api, schedule, now)
    return setmetatable({core = core, api = api, schedule = schedule, now = now, status = "Auto groups off"}, {__index = Groups})
end
function Groups:Publish(message)
    if self.status == message then return end
    self.status = message
    if self.changed then self.changed(message) end
end
function Groups:Stop(message)
    if self.timer then self.timer:Cancel(); self.timer = nil end
    local active = self.run ~= nil
    self.run = nil
    if active then self:Publish(message or "Auto groups off") end
end
function Groups:Schedule(delay)
    if not self.run or self.timer then return end
    self.timer = self.schedule(delay, function() self.timer = nil; self:Tick() end)
end
function Groups:Wake()
    if not self.run then return end
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self:Schedule(0.05)
end
function Groups:PlanChanged()
    local r = self.run
    if not r then return end
    if self.core.db ~= r.db or self.core.guild ~= r.guild then self:Stop("Auto groups stopped / guild changed")
    elseif r.clock ~= self.core.db.clock or r.members ~= self.core.members then
        r.clock, r.members = self.core.db.clock, self.core.members
        self:Wake()
    end
end
function Groups:Start(team)
    if not self.core:CanEdit() then return false, "Only team editors can enable Auto groups" end
    if not M.Integer(team, 1, M.TEAMS) then return false, "Invalid team" end
    if M.Count(self.core.db, team) == 0 then return false, "Add players to this roster first" end
    if not self.api.available() then return false, "Raid grouping APIs are unavailable" end
    local state = self.api.state()
    if state.blocked then return false, "Enable Auto groups after combat or restrictions end" end
    if not state.canManage or state.instance then return false, "You need raid leader or assistant permission in a regular group" end
    self:Stop()
    self.run = {team = team, guild = self.core.guild, db = self.core.db, author = self.core.me.guid,
        clock = self.core.db.clock, members = self.core.members}
    self:Publish("Auto groups on / " .. M.TeamName(self.core.db, team))
    if addon.Assisting then addon.Assisting:Select(team) end
    self:Schedule(0.05)
    return true
end

-- Select one move from a fresh server snapshot. Never move an unplanned member
-- or swap out someone already in the right group. Swaps resolve full-group cycles.
function Groups.Plan(wanted, entries)
    local counts = {}
    for _, e in ipairs(entries) do counts[e.group] = (counts[e.group] or 0) + 1 end
    local misplaced = false
    for _, e in ipairs(entries) do
        local target = wanted[e.guid]
        if target and e.group ~= target then
            misplaced = true
            if (counts[target] or 0) < 5 then return {first = e, target = target} end
            for _, other in ipairs(entries) do
                if other.group == target and wanted[other.guid] and wanted[other.guid] ~= target then
                    return {first = e, second = other, target = target}
                end
            end
        end
    end
    return nil, misplaced
end
function Groups:Tick()
    local r, c = self.run, self.core
    if not r then return end
    if c.db ~= r.db or c.guild ~= r.guild then self:Stop("Auto groups stopped / guild changed"); return end
    if not self.api.available() then self:Stop("Raid grouping APIs are unavailable"); return end
    local state = self.api.state()
    if state.blocked then self:Publish("Auto groups paused for combat or restrictions"); return end
    if not c:CanEdit() or not c.me or c.me.guid ~= r.author or not state.canManage or state.instance then
        self:Stop("Auto groups stopped / permission or group changed"); return
    end
    r.clock = c.db.clock
    if not state.raid then
        if r.sawRaid then self:Stop("Auto groups off / raid ended"); return end
        r.pending = nil; self:Publish("Auto groups on / waiting for raid formation"); return
    end
    r.sawRaid = true
    if state.unavailable then
        r.notReady = (r.notReady or 0) + 1
        if r.notReady <= 3 then self:Schedule(0.1) end
        self:Publish("Auto groups waiting for readable raid data"); return
    end
    r.notReady = nil
    local current = {}
    for _, e in ipairs(state.entries) do current[e.guid] = e end
    if r.pending then
        local p = r.pending
        local a, b = current[p.guid], p.other and current[p.other]
        if not a or (p.other and not b) or (a.group == p.target and (not b or b.group == p.source)) then
            r.pending = nil
        elseif self.now() - p.at >= 2 then
            self:Stop("Auto groups stopped / the client did not confirm the move; try again"); return
        else self:Schedule(0.2); return end
    end
    local wanted, assigned, plannedNames, liveNames = {}, 0, {}, {}
    local missingGuests = 0
    for _, e in ipairs(state.entries) do
        if e.name then
            local key = (c.Canonical and c:Canonical(e.name) or e.name):lower()
            if liveNames[key] ~= nil then liveNames[key] = false else liveNames[key] = e end
        end
    end
    for slot = 1, M.SLOTS do
        local record = c.db.records[r.team * 100 + slot]
        local member = record and record[3] ~= "" and c:Resolve(record[3])
        if record and record[3] ~= "" then
            local nameKey = (c.Canonical and c:Canonical(record[3]) or record[3]):lower()
            if plannedNames[nameKey] then self:Stop("Resolve duplicate players in this team before grouping"); return end
            plannedNames[nameKey], assigned = true, assigned + 1
            if not member and liveNames[nameKey] == false then
                self:Stop("Auto groups stopped / ambiguous guest name: " .. record[3]); return
            end
            local guid = member and member.guid or (liveNames[nameKey] and liveNames[nameKey].guid)
            if not guid then missingGuests = missingGuests + 1 end
            if guid then
                if wanted[guid] then self:Stop("Resolve duplicate players in this team before grouping"); return end
                wanted[guid] = math.ceil(slot / 5)
            end
        end
    end
    if assigned == 0 then self:Stop("Auto groups stopped / roster is empty"); return end
    local move, blocked = Groups.Plan(wanted, state.entries)
    if not move then
        if blocked then self:Publish("Auto groups waiting / a target group is full")
        elseif missingGuests > 0 then self:Publish("Auto groups watching / unmatched guests: " .. missingGuests)
        else self:Publish("Groups match / Auto groups watching for joins") end
        return -- No idle timer: joins and plan changes wake the controller.
    end
    if r.lastAction and self.now() - r.lastAction < 0.199 then
        self:Schedule(math.max(0.01, 0.2 - (self.now() - r.lastAction))); return
    end
    r.lastAction = self.now()
    r.pending = {guid = move.first.guid, target = move.target, source = move.first.group,
        other = move.second and move.second.guid, at = self.now()}
    local ok
    if move.second then ok = self.api.swap(move.first.index, move.second.index)
    else ok = self.api.move(move.first.index, move.target) end
    if not ok then self:Stop("Auto groups stopped / client rejected the move"); return end
    self:Publish("Arranging " .. M.TeamName(c.db, r.team) .. " / Group " .. move.target)
    self:Schedule(0.2)
end

local function plain(v) return not issecretvalue or not issecretvalue(v) end
local function raidName(unit, rosterName, regional)
    if not plain(rosterName) or type(rosterName) ~= "string" then rosterName = nil end
    local first, second
    if UnitFullName then first, second = UnitFullName(unit) end
    if not plain(first) or type(first) ~= "string" or first == "" then first = nil end
    if not plain(second) or type(second) ~= "string" or second == "" then second = nil end
    -- Forever can split a character's first name and surname. On other
    -- clients the second field really is a realm and must stay distinct.
    if first and first:find(" ", 1, true) then
        if not second or (regional and first:sub(-#second-1) == " " .. second) then return C:Canonical(first) end
        return C:Canonical(first .. "-" .. second)
    end
    local joined = first and second and (first .. " " .. second)
    if joined and (regional or (rosterName and rosterName:lower() == joined:lower())) then return C:Canonical(joined) end
    local display = GetUnitName and GetUnitName(unit, true)
    if not plain(display) or type(display) ~= "string" then display = nil end
    if joined and display and display:lower() == joined:lower() then return C:Canonical(joined) end
    if not second or not first then
        if rosterName and rosterName:find(" ", 1, true) then return C:Canonical(rosterName) end
        if display and display:find(" ", 1, true) then return C:Canonical(display) end
        if regional then return nil end
    end
    return C:Canonical(first and second and (first .. "-" .. second) or first or rosterName)
end
local function liveState()
    if InCombatLockdown() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        return {blocked = true}
    end
    local raid, grouped = IsInRaid(), IsInGroup()
    local state = {raid = raid, canManage = not grouped or UnitIsGroupLeader("player") or (raid and UnitIsGroupAssistant("player")),
        instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or false, entries = {}}
    if not raid then return state end
    local size = GetNumGroupMembers()
    if not plain(size) or not M.Integer(size, 1, 40) then state.unavailable = true; return state end
    local flag = RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()
    local regional = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18) or (plain(flag) and flag == true)
    for index = 1, size do
        local name, _, group = GetRaidRosterInfo(index)
        local guid = UnitGUID("raid" .. index)
        if not plain(group) or not plain(guid) or not M.Integer(group, 1, 8) or not M.Guid(guid) then
            state.unavailable = true; return state
        end
        local fullName = raidName("raid" .. index, name, regional)
        state.entries[#state.entries + 1] = {index = index, guid = guid, group = group, name = fullName}
    end
    return state
end
local function call(fn, ...)
    if not fn then return false end
    local ok, result = pcall(fn, ...)
    return ok and result ~= false
end
addon.Grouping = Groups.New(C, {available = function()
        return type(GetRaidRosterInfo) == "function" and type(SetRaidSubgroup) == "function" and type(SwapRaidSubgroup) == "function"
    end, state = liveState,
    move = function(index, group) return call(SetRaidSubgroup, index, group) end,
    swap = function(a, b) return call(SwapRaidSubgroup, a, b) end},
    function(delay, fn) return C_Timer.NewTimer(delay, fn) end, function() return GetTime() end)
local events = CreateFrame("Frame")
for _, event in ipairs({"GROUP_ROSTER_UPDATE", "UNIT_NAME_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT", "ADDON_RESTRICTION_STATE_CHANGED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_NAME_UPDATE" and (not addon.Grouping.run or not plain(unit) or type(unit) ~= "string" or not unit:match("^raid%d+$")) then return end
    if event == "PLAYER_LOGOUT" then addon.Grouping:Stop("Auto groups stopped / logged out")
    elseif event == "PLAYER_REGEN_DISABLED" then
        if addon.Grouping.timer then addon.Grouping.timer:Cancel(); addon.Grouping.timer = nil end
        if addon.Grouping.run then addon.Grouping:Publish("Auto groups paused for combat") end
    else addon.Grouping:Wake() end
end)
