local _, addon = ...
local C, M = addon.Core, addon.Model
local Invites = {}
addon.Invites = Invites
local function present(state, name, guid)
    return (guid and state.guids[guid]) or state.names[name] or state.names[name:lower()]
end
local function assigned(core, team, name)
    local function key(value) return (core.Canonical and core:Canonical(value) or value):lower() end
    name = key(name)
    for slot = 1, M.SLOTS do
        local r = core.db.records[team * 100 + slot]
        if r and r[3] ~= "" and key(r[3]) == name then return true end
    end
    return false
end

-- A small injectable state machine: timers exist only while a user-requested
-- batch is active. API acceptance is counted as a sent attempt, not a join.
function Invites.New(core, api, schedule, now)
    return setmetatable({core = core, api = api, schedule = schedule, now = now,
        status = "Invite the selected team's online players"}, {__index = Invites})
end
function Invites:Publish(text)
    self.status = text
    if self.changed then self.changed(text) end
end
function Invites:Stop(reason)
    local run = self.run
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.run = nil
    if run then
        self:Publish(("%s / %d invite attempts sent, %d skipped"):format(reason, run.sent, run.skipped))
    end
end
function Invites:Permission()
    if not self.core:CanEdit() then return false, "Only team editors can invite the roster" end
    local state = self.api.state()
    if state.combat then return false, "Invite the team after combat" end
    if state.instance then return false, "Leave the instance matchmaking group before inviting" end
    if not state.canInvite then return false, "You need group leader or invite permission" end
    return true, state
end
function Invites:Start(team)
    if self.run then return false, "An invitation batch is already running" end
    if not M.Integer(team, 1, M.TEAMS) then return false, "Invalid team" end
    local ok, state = self:Permission()
    if not ok then return false, state end
    local run = {team = team, label = M.TeamName(self.core.db, team), guild = self.core.guild, author = self.core.me.guid, queue = {},
        index = 1, sent = 0, skipped = 0, pending = {}, started = self.now()}
    local seen = {}
    for slot = 1, M.SLOTS do
        local r = self.core.db.records[team * 100 + slot]
        if r and r[3] ~= "" then
            local member = self.core:Resolve(r[3])
            local name, guid = member and member.name or r[3], member and member.guid
            local key = guid or ("guest:" .. name:lower())
            if (member and not member.online) or guid == run.author or seen[key] or present(state, name, guid) then
                run.skipped = run.skipped + 1
            else
                seen[key] = true
                run.queue[#run.queue + 1] = {name = name, guid = guid, guest = member == nil}
            end
        end
    end
    if #run.queue == 0 then return false, "No online players to invite / self, grouped and offline players skipped" end
    if state.raid and state.size >= state.capacity then return false, "Your raid is full" end
    self.run = run
    if addon.Assisting then addon.Assisting:Select(team) end
    self:Publish("Inviting " .. M.TeamName(self.core.db, team))
    self:Tick()
    return true
end
function Invites:Wake()
    if not self.run then return end
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self:Tick()
end
function Invites:Wait(text, delay)
    self:Publish(text)
    if self.run then self.timer = self.schedule(math.max(0.05, delay or 1), function() self.timer = nil; self:Tick() end) end
end
function Invites:Tick()
    local run = self.run
    if not run then return end
    local ok, state = self:Permission()
    if not ok then self:Stop(state); return end
    if self.core.guild ~= run.guild or not self.core.me or self.core.me.guid ~= run.author then
        self:Stop("Guild or character changed"); return
    end
    if self.now() - run.started > 120 then self:Stop("Invite batch timed out; retry remaining players"); return end
    local pending = 0
    for name, request in pairs(run.pending) do
        if present(state, name, request.guid) then run.pending[name] = nil
        else pending = pending + 1 end
    end
    -- Convert through the regular API, preserving any native confirmation.
    if not state.raid and state.size >= 2 then
        if not state.canConvert then self:Stop("The party leader must convert this group to a raid"); return end
        if not run.converting then
            run.converting = self.now()
            local converted = self.api.convert()
            if not converted then self:Stop("Could not convert the party to a raid"); return end
        end
        if self.now() - run.converting > 30 then self:Stop("Raid conversion not completed; confirm or convert manually"); return end
        self:Wait("Waiting for raid conversion"); return
    end
    if run.index > #run.queue then
        if not state.raid and pending > 0 then
            run.waiting = run.waiting or self.now()
            if self.now() - run.waiting > 60 then self:Stop("Nobody joined before the formation timeout"); return end
            self:Wait("Invites sent / waiting for someone to join before raid conversion"); return
        end
        self:Stop("Invite batch complete"); return
    end
    if state.size + pending >= state.capacity then
        run.waiting = run.waiting or self.now()
        if self.now() - run.waiting > 60 then self:Stop("No group space opened; retry after players join"); return end
        self:Wait(state.raid and "Waiting for raid space" or "Waiting for a player to join so the party can become a raid")
        return
    end
    run.waiting = nil
    if run.lastSend and self.now() - run.lastSend < 1 then
        self:Wait("Sending team invitations", 1 - (self.now() - run.lastSend)); return
    end
    local entry = run.queue[run.index]
    run.index = run.index + 1
    local member = self.core:Resolve(entry.name)
    local name, guid = member and member.name or entry.name, member and member.guid or entry.guid
    if (not member and not entry.guest) or (member and (not member.online or (entry.guid and member.guid ~= entry.guid)))
        or present(state, name, guid) or not assigned(self.core, run.team, name) then
        run.skipped = run.skipped + 1
        self:Wait("Skipping an unavailable or grouped player", 0.05); return
    end
    run.lastSend = self.now()
    if not self.api.invite(name) then self:Stop("The client rejected an invite call; check the game error"); return end
    run.sent = run.sent + 1
    run.pending[name] = {guid = guid}
    self:Wait(("%s / sent %d / %d left"):format(run.label, run.sent, #run.queue - run.index + 1))
end

local function groupState()
    local raid, grouped = IsInRaid(), IsInGroup()
    local state = {raid = raid, size = math.max(1, GetNumGroupMembers()),
        capacity = raid and (MAX_RAID_MEMBERS or 40) or 5, guids = {}, names = {},
        combat = InCombatLockdown(), instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or false,
        canConvert = not grouped or UnitIsGroupLeader("player")}
    if C_PartyInfo and C_PartyInfo.CanInvite then state.canInvite = not grouped or C_PartyInfo.CanInvite()
    else state.canInvite = not grouped or UnitIsGroupLeader("player") or (raid and UnitIsGroupAssistant("player")) end
    local function add(unit)
        local guid = UnitGUID(unit)
        if guid then state.guids[guid] = true end
        local name, realm = UnitFullName(unit)
        if name then
            local canonical = C:Canonical(realm and realm ~= "" and (name .. "-" .. realm) or name)
            state.names[canonical], state.names[canonical:lower()] = true, true
        end
    end
    add("player")
    for index = 1, raid and state.size or (state.size - 1) do add((raid and "raid" or "party") .. index) end
    return state
end
local function guardedCall(fn, ...)
    if not fn then return false end
    local ok, result = pcall(fn, ...)
    return ok and result ~= false
end
addon.Inviter = Invites.New(C, {state = groupState,
    invite = function(name) return guardedCall((C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit, name) end,
    convert = function() return guardedCall((C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid) end},
    function(delay, fn) return C_Timer.NewTimer(delay, fn) end, function() return GetTime() end)
local events = CreateFrame("Frame")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
    if event == "GROUP_ROSTER_UPDATE" then addon.Inviter:Wake()
    else addon.Inviter:Stop(event == "PLAYER_LOGOUT" and "Logged out" or "Invites stopped for combat") end
end)
