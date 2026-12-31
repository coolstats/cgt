local _, addon = ...
local C, M = addon.Core, addon.Model
local R = {offset = 0, rows = {}}
addon.RaidLeader = R
local PREFIX = "CGTRaid1"
local B = addon.Consumables
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok and safe(a) and safe(b) then return a, b end
end
local function number(n) return safe(n) and type(n) == "number" and n == n and n >= 0 and n < 4102444800 end
local function short(name) return name:match("^(.-)%-") or name end
-- Combat protects raid actions and scans. Group messages have their own lock.
local function messagesBlocked()
    return R.worldReady == false or not C_ChatInfo or
        (C_ChatInfo.InChatMessagingLockdown and read(C_ChatInfo.InChatMessagingLockdown) ~= false)
end
R.MessagesBlocked = messagesBlocked
local function blocked()
    return read(InCombatLockdown) ~= false or messagesBlocked()
end
-- A premade party stays on PARTY inside a dungeon. Matchmade groups can
-- coexist with a home group and have their own leader and chat channel.
local function instanceCategory()
    local category = LE_PARTY_CATEGORY_INSTANCE
    if category and read(IsInGroup, category) == true then return category end
end
R.InstanceCategory = instanceCategory
local function leader(unit)
    local category = instanceCategory()
    return read(UnitIsGroupLeader, unit, category) == true
        or (read(IsInRaid, category) == true and read(UnitIsGroupAssistant, unit) == true)
end
R.IsLeader = leader
-- Forever's second UnitFullName result is a surname. Chat and whisper
-- targets need both names, without a realm appended by Core:Canonical.
local function groupName(unit, regional)
    local first, second = read(UnitFullName, unit)
    if type(first) ~= "string" or first == "" then return end
    local hasSecond = type(second) == "string" and second ~= ""
    local full = read(GetUnitName, unit, true)
    local joined = hasSecond and (first .. " " .. second)
    if regional or (joined and full == joined) then
        local name = first:find(" ", 1, true) and first or joined
        if not name and type(full) == "string" and full:find(" ", 1, true) then name = full end
        if not name then return end -- Wait for the surname instead of matching a first name.
        return name, name:match("^%S+"), true
    end
    local name = C:Canonical(hasSecond and (first .. "-" .. second) or first)
    return name, name and short(name)
end
function R.SenderMatches(member, sender)
    if type(sender) ~= "string" or sender == "" then return false end
    if member.regional then
        local name = member.name:lower()
        local incoming = sender:lower()
        if incoming == name or incoming == name .. "-" or incoming == name:gsub(" ", "-", 1) then return true end
        local realm = read(GetNormalizedRealmName)
        if type(realm) == "string" and realm ~= "" and incoming == name .. "-" .. realm:lower() then return true end
        local localName = read(Ambiguate, sender, "none")
        return type(localName) == "string" and localName:lower() == name
    end
    local canonical = C:Canonical(sender)
    if canonical and canonical:lower() == member.name:lower() then return true end
    local localName, rosterName = read(Ambiguate, sender, "none"), read(Ambiguate, member.name, "none")
    return type(localName) == "string" and localName ~= "" and type(rosterName) == "string"
        and localName:lower() == rosterName:lower()
end
function R:Members()
    local category = instanceCategory()
    local raid, count = read(IsInRaid, category), read(GetNumGroupMembers, category)
    local members = {category = category, kind = raid and "raid" or "party",
        channel = category and "INSTANCE_CHAT" or raid and "RAID" or "PARTY",
        expected = number(count) and count or 0}
    if not number(count) or count < 1 or count > 40 or type(raid) ~= "boolean" then return members end
    local regional = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)
        or read(RegionalUniqueNamesEnabled) == true
    local seen, keys = {}, {}
    local function add(unit)
        local guid = read(UnitGUID, unit)
        if type(guid) ~= "string" or not M.Guid(guid) or seen[guid] then return end
        local name, display, surname = groupName(unit, regional)
        if not display or not M.CleanText(name, 96) then return end
        seen[guid], keys[#keys + 1] = true, guid
        local connected = read(UnitIsConnected, unit)
        members[#members + 1] = {unit = unit, guid = guid, name = name, display = display, regional = surname, online = connected == true,
            connectionUnknown = connected == nil}
    end
    if not raid then add("player") end
    for i = 1, raid and count or math.min(4, count - 1) do add((raid and "raid" or "party") .. i) end
    table.sort(members, function(a, b) return a.name:lower() < b.name:lower() end)
    local names = {}
    for _, member in ipairs(members) do local name = member.display:lower(); names[name] = (names[name] or 0) + 1 end
    for _, member in ipairs(members) do if names[member.display:lower()] > 1 then member.display = member.name end end
    table.sort(keys); members.key = members.channel .. ":" .. members.kind .. ":" .. table.concat(keys, ",")
    return members
end
function R:CanAct()
    if self.worldReady == false then return false, "Waiting for the world to load" end
    if blocked() then return false, "Use raid tools outside combat and restrictions" end
    local count = read(GetNumGroupMembers, instanceCategory())
    if not leader("player") or not number(count) or count < 1 then return false, "Raid/group leader or assistant required" end
    return true
end
function R:Status(message)
    self.message = message
    if self.frame then self.frame.status:SetText(message) end
end
function R:ReadyEnabled()
    return not CoolGuildToolsCharacterDB or not CoolGuildToolsCharacterDB.disableReady
end
function R:SetReadyEnabled(on)
    CoolGuildToolsCharacterDB = CoolGuildToolsCharacterDB or {setupComplete=0}
    CoolGuildToolsCharacterDB.disableReady = not on
    if not on then
        addon.ReadyCheck:Close()
        if (self.results and self.results.readyCheck) or (self.chat and self.chat.readyCheck) then
            self:CancelWork()
            self.results = nil
            self:RefreshRows()
        end
    end
    self:RefreshControls()
end
function R:Ready()
    local allowed, why = self:CanAct()
    if not allowed then self:Status(why); return end
    local fn = C_PartyInfo and C_PartyInfo.DoReadyCheck or DoReadyCheck
    if not fn then self:Status("Ready check API unavailable"); return end
    self.lastReady = GetTime()
    local ok, accepted = pcall(fn)
    if ok and accepted ~= false then
        if self:ReadyEnabled() then self:CheckBuffs(true, true) end
    else self.lastReady = nil; self:Status("Ready check unavailable or already active") end
end
function R:RefreshPullButton()
    local active = self.pullState ~= nil and self.pullState.endsAt > GetTime()
    if not self.pull or not self.pull.SetLatched then return end
    self.pull:SetLatched(active)
    self.pull.caption:SetText(active and "Cancel pull" or "Pull 10")
    self.pull.detail:SetText(active and "Countdown active / click to cancel" or "Shared 10-second countdown")
end
function R:ResetPullState()
    if self.pullTimer then self.pullTimer:Cancel(); self.pullTimer = nil end
    self.pullState = nil; self:RefreshPullButton()
end
function R:ArmPullExpiry()
    if self.pullTimer then self.pullTimer:Cancel(); self.pullTimer = nil end
    local state = self.pullState
    if not state then self:RefreshPullButton(); return end
    local remaining = state.endsAt - GetTime()
    if remaining <= 0 then self:ResetPullState(); return end
    self:RefreshPullButton()
    -- One deadline timer while visible. A closed panel retains only the tiny
    -- deadline record, so reopening during the same pull still offers Cancel.
    if self.frame and self.frame:IsShown() then
        self.pullTimer = C_Timer.NewTimer(remaining, function()
            self.pullTimer = nil
            if self.pullState == state then
                self:ResetPullState()
                if self.message == "Pull in 10 seconds" then self:Status("Pull countdown complete") end
            end
        end)
    end
end
function R:TrackPull(remaining, initiatedBy)
    if not number(remaining) or remaining <= 0 or remaining > 3600 then return end
    local members = self:Members()
    if not members.key or #members == 0 then return end
    self.pullState = {endsAt = GetTime() + remaining, membersKey = members.key, initiatedBy = initiatedBy}
    self:ArmPullExpiry()
end
function R:Pull()
    local allowed, why = self:CanAct()
    if not allowed then self:Status(why); return end
    if not C_PartyInfo or not C_PartyInfo.DoCountdown then self:Status("Pull countdown API unavailable"); return end
    if self.pullState and (self.pullState.endsAt <= GetTime() or self.pullState.membersKey ~= self:Members().key) then self:ResetPullState() end
    local before = self.pullState
    local cancel = before ~= nil
    local success = read(C_PartyInfo.DoCountdown, cancel and 0 or 10)
    if success ~= true then self:Status(cancel and "The game could not cancel the pull countdown" or "The game could not start a pull countdown"); return end
    if cancel then
        if addon.RaidCooldowns then addon.RaidCooldowns:Countdown(nil) end
        self:ResetPullState(); self:Status("Pull countdown cancelled")
    else
        -- A synchronous native start event may already have supplied a more
        -- accurate remaining time. Keep that server-provided deadline.
        if self.pullState == before then
            self:TrackPull(10, read(UnitGUID, "player"))
            if addon.RaidCooldowns then addon.RaidCooldowns:Countdown(10) end
        end
        self:Status("Pull in 10 seconds")
    end
end
local function spellName(id)
    local name = read(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id)
    return type(name) == "string" and name ~= "" and name or nil
end
-- History only needs readable IDs and expiration times. Share the guarded
-- iterator without constructing class profiles or grading food on aura events.
function R:ScanAuras(member, visit, ownUsage)
    local unavailable = "Buffs unavailable or restricted"
    -- Own usage can still be readable when chat or raid controls are locked.
    -- Keep both the aura-level and per-index secret checks below.
    if ownUsage and member.unit == "player" then
        if self.worldReady == false then return false, unavailable end
    elseif blocked() then return false, unavailable end
    if not member.online then return false, "Offline or connection unknown" end
    if member.unit ~= "player" and read(UnitIsVisible, member.unit) ~= true then
        return false, "Outside visible range"
    end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and read(C_Secrets.ShouldAurasBeSecret) ~= false then return false, unavailable end
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return false, unavailable end
    local complete, partial, now = false, false, GetTime()
    for index = 1, 128 do
        if C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
            and read(C_Secrets.ShouldUnitAuraIndexBeSecret, member.unit, index, "HELPFUL") ~= false then
            partial = true
        else
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, member.unit, index, "HELPFUL")
            if not ok then break end
            if not safe(aura) then partial = true
            elseif aura == nil then complete = not partial; break
            elseif type(aura) ~= "table" or (canaccesstable and not canaccesstable(aura))
                or not safe(aura.spellId) or type(aura.spellId) ~= "number" then
                partial = true
            else
                local left
                if number(aura.expirationTime) and aura.expirationTime > 0 then left = aura.expirationTime - now end
                if not left or left > 0 then visit(aura, left) end
            end
        end
    end
    if complete then return true end
    return false, partial and "Some buffs were unreadable" or unavailable
end
function R:Buffs(member, collect, legacy)
    local result = B.New(member)
    result.legacy = legacy
    if collect then result.collect = 0 end
    local wellFed = spellName(1248406) or spellName(19705)
    local complete, reason = self:ScanAuras(member, function(aura, left)
        B.Observe(result, aura, left, wellFed, member.unit)
    end)
    result.reason = reason
    return B.Finish(result, complete, wellFed)
end
function R:CancelWork(replacing)
    if self.CloseOverview then self:CloseOverview(replacing) end
    for _, key in ipairs({"chatTimer", "checkTimer", "paintTimer"}) do if self[key] then self[key]:Cancel(); self[key] = nil end end
    self.checkRun, self.buffMembers = nil, nil
    self.chat, self.chatIndex, self.chatMembers = nil, nil, nil
end
function R:BeginCheck()
    local allowed, why = self:CanAct()
    if not allowed then self:Status(why); return nil end
    local members = self:Members()
    if #members == 0 then self:Status("No readable group members"); return nil end
    self:CancelWork(true); if self.view == "checks" then self.offset = 0 end
    return members
end
-- Keep each consumable on its own line. Repeat both labels when a
-- long raid needs a continuation so every message stands on its own.
local function addNames(lines, category, groups)
    local prefix = category and ("CGT " .. category .. " - ") or "CGT "
    local line
    for _, group in ipairs(groups) do
        local label = group[1] .. ": "
        for i, name in ipairs(group[2]) do
            local separator = i == 1 and (" / " .. label) or ", "
            if line and #line + #separator + #name > 240 then
                lines[#lines + 1] = line
                line = nil
            end
            line = (line and line .. separator or prefix .. label) .. name
        end
    end
    if line then lines[#lines + 1] = line end
end
local warned = {}
-- Pace chat sends, but reserve the per-player throttle for ready checks.
function R:WhisperUpgrade(member, category, text)
    if category ~= instanceCategory() or read(IsInRaid, category) ~= true
        or read(UnitIsGroupLeader, "player", category) ~= true
        or not member or not member.online or read(UnitGUID, member.unit) ~= member.guid
        or read(UnitIsConnected, member.unit) ~= true then return end
    local now = GetTime()
    if blocked() then return false end
    if self.chat then return false, 1 end
    local wait = (self.nextLine or 0) - now
    if wait > 0 then return false, wait end
    local send = C_ChatInfo.SendChatMessage or SendChatMessage
    local ok, result = pcall(send, text, "WHISPER", nil, member.name)
    self.nextLine = now + 0.8
    if ok and safe(result) and result ~= false then return true end
end
local expiryFields = {"flask", "food", "elixir"}
local function consumableReminder(r)
    local issues = {}
    if r.food == "low" then issues[#issues+1] = "low-level food" end
    if r.elixir == "low" then issues[#issues+1] = "low-tier elixir" end
    local expiring = {}
    for _, key in ipairs(expiryFields) do
        local left = r[key .. "Left"]
        if B.State(r, key) == "warning" and left > 0 then
            local seconds = math.max(1, math.floor(left))
            expiring[#expiring+1] = ("%s %d:%02d"):format(key, math.floor(seconds / 60), seconds % 60)
        end
    end
    local message = ""
    if #issues > 0 then message = "Please replace " .. table.concat(issues, " and ") .. ". " end
    if #expiring > 0 then message = message .. "Expiring soon: " .. table.concat(expiring, ", ") .. ". Please refresh." end
    if message ~= "" then return "CGT: " .. message end
end
local function appendWarnings(lines, rows, members)
    if members.kind ~= "raid" or read(UnitIsGroupLeader, "player", members.category) ~= true then return end
    local now, own = GetTime(), read(UnitGUID, "player")
    if not own then return end
    for guid, untilTime in pairs(warned) do if untilTime <= now then warned[guid] = nil end end
    for i, member in ipairs(members) do
        local r = rows[i]
        if member.online and member.guid ~= own and not warned[member.guid] and r and r.name == member.name then
            local message = consumableReminder(r)
            if message then lines[#lines+1] = {member=member, text=message} end
        end
    end
end
function R:Report(lines, members)
    self.chat, self.chatIndex, self.chatMembers = lines, 1, members
    self:SendReport()
end
function R:SendReport()
    self.chatTimer = nil
    if not self.chat then return end
    local allowed = self:CanAct()
    if not allowed or self:Members().key ~= self.chatMembers.key then
        if self.CloseOverview then self:CloseOverview() end
        self.chat, self.chatMembers = nil, nil; self:Status("Report stopped / group, permissions or restrictions changed"); return
    end
    local line = self.chat[self.chatIndex]
    if not line then
        local channel = self.chatMembers.channel:lower():gsub("_", " ")
        self.chat, self.chatMembers, self.chatIndex = nil, nil, nil
        self:Status("Check complete / report sent to " .. channel .. " / run again for a fresh snapshot"); return
    end
    local wait = (self.nextLine or 0) - GetTime()
    if wait > 0.001 then self.chatTimer = C_Timer.NewTimer(wait, function() self:SendReport() end); return end
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    local ok, result = false, nil
    if type(line) == "table" then
        local m = line.member
        if send and read(UnitIsGroupLeader, "player", self.chatMembers.category) == true
            and read(UnitGUID, m.unit) == m.guid and read(UnitIsConnected, m.unit) == true then
            ok, result = pcall(send, line.text, "WHISPER", nil, m.name)
            if ok and safe(result) and result ~= false then warned[m.guid] = GetTime() + 60 end
        end
    elseif send then ok, result = pcall(send, line, self.chatMembers.channel) end
    if type(line) ~= "table" and (not ok or (safe(result) and result == false)) then
        self:CloseOverview()
        self.chat, self.chatMembers = nil, nil; self:Status("The game could not send the raid report"); return
    end
    self.nextLine = GetTime() + 0.8
    self.chatIndex = self.chatIndex + 1
    self.chatTimer = C_Timer.NewTimer(0.8, function() self:SendReport() end)
end
local function addonSend(message, channel, target)
    if messagesBlocked() or not C_ChatInfo.SendAddonMessage then return false end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, channel, target)
    if not ok or not safe(result) then return false, "unavailable" end
    local accepted = result == nil or result == true or result == 0 or
        (Enum and Enum.SendAddonMessageResult and result == Enum.SendAddonMessageResult.Success)
    if accepted then return true end
    return false, type(result) == "number" and tostring(result) or "refused"
end
function R.PrefixRegistered()
    return read(C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered, PREFIX)
end
function R.RegisterPrefix()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    end
end
local function requestID(self, guid)
    self.serial = (self.serial or 0) + 1
    return guid .. ":" .. math.floor(GetTime()) .. ":" .. self.serial
end
R.SendAddon, R.RequestID = addonSend, requestID
local reportLabels = {flask="Flask", food="Food", elixir="Elixir", firewater="Firewater", weapon="Weapon buff"}
function R:ReportBuffs(members)
    local ready, issues, buffsOnly, unknown = {}, {}, {}, {}
    local fields = B.CheckFields(self.results)
    for _, key in ipairs(fields) do
        issues[key] = {missing={}, low={}, warning={}}
    end
    for _, r in ipairs(self.results) do
        local attention, unverified = false, false
        for _, key in ipairs(fields) do
            local state = B.State(r, key)
            local names = issues[key][state]
            if names then
                names[#names + 1] = r.display
                attention = true
            elseif key ~= "weapon" and (state == "unknown" or (key == "flask" and not r.flaskLeft)) then
                unverified = true
            end
        end
        if not attention then
            if unverified then unknown[#unknown + 1] = r.display
            elseif issues.weapon and r.weapon == "unknown" then buffsOnly[#buffsOnly + 1] = r.display
            else ready[#ready + 1] = r.display end
        end
    end
    if members.expected > #self.results then unknown[#unknown + 1] = (members.expected - #self.results) .. " unreadable names" end
    local lines = {}
    for _, key in ipairs(fields) do
        local group = issues[key]
        addNames(lines, reportLabels[key], {
            {"Missing", group.missing}, {"Low tier", group.low}, {"Expires in <5 min", group.warning},
        })
    end
    addNames(lines, nil, {{"Consumes ready", ready}})
    addNames(lines, nil, {{"Buffs OK (weapon unverified)", buffsOnly}})
    addNames(lines, nil, {{"Unverified", unknown}})
    lines.readyCheck = self.results.readyCheck
    appendWarnings(lines, self.results, members)
    self:Report(lines, members)
end
function R:FinishCheck()
    local run = self.checkRun
    self.checkRun = nil
    if self.paintTimer then self.paintTimer:Cancel(); self.paintTimer = nil end
    if self.checkTimer then self.checkTimer:Cancel(); self.checkTimer = nil end
    if not run then return end
    if not self:CanAct() or self:Members().key ~= run.members.key then
        self.results, self.buffMembers = nil, nil
        self:RefreshControls(); return
    end
    self:Status(run.public and "Sending consumable report..." or "Private snapshot / hover a player for details")
    if self.overviewActive then self:ShowBuffOverview(run.members) else self:RefreshRows() end
    if run.public then self:ReportBuffs(run.members) end
    if not self.frame or not self.frame:IsShown() then self.results, self.buffMembers = nil, nil end
end
function R:CheckBuffs(public, readyCheck)
    local members = self:BeginCheck(); if not members then return end
    local guid = read(UnitGUID, "player")
    local run = {members = members, byGuid = {}, pending = 0, public = public == true}
    self.results, self.buffMembers, self.checkRun = {readyCheck = readyCheck}, members, run
    for _, member in ipairs(members) do
        local r = self:Buffs(member)
        r.name, r.display = member.name, member.display
        self.results[#self.results + 1] = r
        if member.guid == guid then
            if not readyCheck then B.Weapons(r, B.OwnWeapons()) end
        elseif member.online then
            run.byGuid[member.guid], run.pending = r, run.pending + 1
        end
    end
    self:Status("Checking consumables...")
    if readyCheck then addon.ReadyCheck:Show(members, self.results) end
    self:ShowBuffOverview(members)
    if run.pending > 0 and M.Guid(guid) then
        -- The versioned nonce retains the W/w handshake for 0.9.44-45 clients.
        run.nonce = (readyCheck and "B1:RC:" or "B1:") .. "E2:" .. requestID(self, guid)
        if addonSend("W|" .. run.nonce, members.channel) then
            self.checkTimer = C_Timer.NewTimer(1.25, function()
                if self.checkRun == run then self:FinishCheck() end
            end)
            return
        end
    end
    self:FinishCheck()
end
function R:Receive(prefix, text, channel, sender)
    if not safe(prefix) or prefix ~= PREFIX then return end
    if not safe(channel) or not safe(text) or not safe(sender) or messagesBlocked() then
        local debug = addon.RaidCooldowns and addon.RaidCooldowns.debug
        if debug then debug.hidden = debug.hidden + 1 end
        return
    end
    if type(text) ~= "string" or #text > 255 or type(sender) ~= "string" or #sender > 96 then return end
    if channel ~= "RAID" and channel ~= "PARTY" and channel ~= "INSTANCE_CHAT" and channel ~= "WHISPER" then return end
    local f = M.Split(text)
    if not f then return end
    if f[1] == "A1" or f[1] == "D1" or f[1] == "D2" or f[1] == "H1" or f[1] == "Q1" or f[1] == "Q2" or f[1] == "P2" then
        if addon.RaidCooldowns then addon.RaidCooldowns:Receive(f, channel, sender) end
        return
    end
    if (f[1] == "W" or f[1] == "w") and blocked() then return end
    local usage = addon.RaidUsage
    local members
    if f[1] == "w" then
        if not self.checkRun or self.checkRun.nonce ~= f[2] then return end
        members = self.checkRun.members
    elseif f[1] == "u" then
        if not usage or not usage.active or not usage.members or usage.id ~= f[2] then return end
        members = usage.members
    elseif f[1] == "W" or f[1] == "U" or f[1] == "X" then members = self:Members()
    else return end
    local source
    for _, member in ipairs(members) do if R.SenderMatches(member, sender) then source = member; break end end
    if members.category ~= instanceCategory() or not source or not source.online or read(UnitGUID, source.unit) ~= source.guid then return end
    if usage and (f[1] == "U" or f[1] == "X" or f[1] == "u") then
        usage:Receive(f, channel, source, members, leader(source.unit)); return
    end
    if f[1] == "W" and #f == 2 and channel == members.channel and leader(source.unit)
        and M.CleanText(f[2], 80) and f[2] ~= "" and source.guid ~= read(UnitGUID, "player") then
        local guid = read(UnitGUID, "player")
        if not M.Guid(guid) then return end
        -- Coalesce rapid clicks to the latest nonce, taking a fresh reading when sent.
        if self.replyTimer then self.replyTimer:Cancel(); self.replyTimer = nil end
        local wait = (self.lastReply or -1) + 0.2 - GetTime()
        if wait > 0.001 then
            self.replyTimer = C_Timer.NewTimer(wait, function()
                self.replyTimer = nil; self:Receive(prefix, text, channel, sender)
            end)
            return
        end
        self.lastReply = GetTime()
        -- Keep the two legacy coating fields on the wire for older clients.
        local main, off = -1, -1
        if f[2]:sub(1, 6) ~= "B1:RC:" then main, off = B.OwnWeapons() end
        local reply = table.concat({"w", f[2], guid, main, off}, "|")
        if f[2]:sub(1, 3) == "B1:" then
            -- Earlier leaders reject a whole report containing an unfamiliar effect.
            local own = self:Buffs({unit = "player", online = true, guid = guid}, true, not f[2]:find(":E2:", 1, true))
            local data = B.Pack(own)
            if #reply + 1 + #data <= 255 then reply = reply .. "|" .. data end
        end
        addonSend(reply, "WHISPER", source.name)
    elseif f[1] == "w" and (#f == 5 or #f == 6) and channel == "WHISPER" and self.checkRun and self:CanAct()
        and source.guid == f[3] then
        local run = self.checkRun
        local r = run.byGuid[source.guid]
        local main, off = tonumber(f[4]), tonumber(f[5])
        if r and M.Integer(main, -1, 10000000) and M.Integer(off, -2, 10000000)
            and (#f == 5 or B.MergeReport(r, f[6], spellName)) then
            if not self.results.readyCheck then B.Weapons(r, main, off) end
            addon.ReadyCheck:Reply(self.results, r)
            run.byGuid[source.guid], run.pending = nil, run.pending - 1
            if run.pending == 0 then self:FinishCheck()
            elseif not self.paintTimer then
                self.paintTimer = C_Timer.NewTimer(0.04, function()
                    self.paintTimer = nil
                    if self.checkRun == run and self.overviewActive then self:ShowBuffOverview(members)
                    elseif self.checkRun == run then self:RefreshRows() end
                end)
            end
        end
    end
end
function R:RefreshControls()
    if not self.frame or not self.frame:IsShown() then return end
    self.ready.detail:SetText(self:ReadyEnabled() and "Also post consumables" or "Blizzard check only")
    local members = self:Members()
    if self.pullState and (self.pullState.membersKey ~= members.key or self.pullState.endsAt <= GetTime()) then self:ResetPullState() end
    if self.membersKey and self.membersKey ~= members.key then
        self:CancelWork(); self.results, self.offset = nil, 0; self:RefreshRows()
        self:Status("Group changed / run a fresh check")
    end
    self.membersKey = members.key
    self.groupKind = members.expected > 0 and members.kind or "raid"
    local title = self.groupKind == "party" and "Party" or "Raid"
    self.frame.title:SetText(title .. " command")
    self.frame.tabs.usage.caption:SetText(title .. " usage")
    local scope = members.expected == 0 and "No group" or (members.category and "Instance " or "Current ") .. members.kind
    self.frame.scope:SetText(scope .. " / " .. members.expected .. " players")
    local allowed, why = self:CanAct()
    for _, button in ipairs(self.buttons) do button:SetEnabled(allowed) end
    if self.view == "usage" then self:RefreshRows() end
    if not allowed then self.controlBlocked = true; self:CancelWork(); self:Status(why)
    elseif self.controlBlocked then self.controlBlocked = nil; self:Status("Raid tools ready / run a fresh check") end
end
function R:Close()
    if self.pullTimer then self.pullTimer:Cancel(); self.pullTimer = nil end
    if self.frame and self.frame:IsShown() and self.SaveLayout then self:SaveLayout() end
    if self.lootTimer then self.lootTimer:Cancel(); self.lootTimer = nil end
    self.matches, self.view = nil, "checks"
    self:CancelWork(); self.results, self.message, self.offset, self.membersKey = nil, nil, 0, nil
    self.controlBlocked = nil
    GameTooltip:Hide()
    if self.frame then
        self.changingSearch = true; self.frame.search:SetText(""); self.frame.search:ClearFocus(); self.changingSearch = nil
        self.frame.confirm:Hide()
        self.frame:UnregisterAllEvents(); self.frame:StopMovingOrSizing(); self.frame:Hide()
        for _, row in ipairs(self.rows) do
            row.record, row.buff, row.usage = nil, nil, nil
            row.name:SetText(""); row.first:SetText(""); row.second:SetText(""); row.icon:Hide(); row:Hide()
            for _, cell in ipairs(row.cells) do cell:SetText("") end
        end
        self.frame.status:SetText("")
    end
end
local events = CreateFrame("Frame")
R.events = events
for _, event in ipairs({"READY_CHECK", "PLAYER_LOGIN", "CHAT_MSG_ADDON", "PLAYER_LOGOUT", "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", "START_PLAYER_COUNTDOWN", "CANCEL_PLAYER_COUNTDOWN"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then R.RegisterPrefix()
    elseif event == "CHAT_MSG_ADDON" then R:Receive(...)
    elseif event == "READY_CHECK" then
        if not R:ReadyEnabled() then return end
        local initiator = ...
        -- A native echo may be synchronous or arrive after our button handler.
        if R.lastReady and GetTime() - R.lastReady <= 2 then
            addon.ReadyCheck:ReadAnswers()
            return
        end
        local members = R:Members()
        if safe(initiator) and type(initiator) == "string" and R:CanAct() then
            local me = read(UnitGUID, "player")
            for _, member in ipairs(members) do
                if me == member.guid and (initiator == member.display or R.SenderMatches(member, initiator)
                    or read(UnitIsUnit, initiator, "player") == true) then
                    R.lastReady = GetTime(); R:CheckBuffs(true, true)
                    addon.ReadyCheck:ReadAnswers()
                    return
                end
            end
        end
        addon.ReadyCheck:Show(members, nil, false, initiator)
    elseif event == "START_PLAYER_COUNTDOWN" then
        local initiatedBy, remaining = ...
        if R.worldReady ~= false and not blocked() and safe(initiatedBy) and M.Guid(initiatedBy) and safe(remaining) then R:TrackPull(remaining, initiatedBy) end
    elseif event == "CANCEL_PLAYER_COUNTDOWN" then
        local active = R.pullState ~= nil
        R:ResetPullState()
        if active and R.frame and R.frame:IsShown() then R:Status("Pull countdown cancelled") end
    elseif event == "PLAYER_LEAVING_WORLD" then
        R.worldReady = false; R:ResetPullState(); R:CancelWork(); R.results, R.offset = nil, 0; R:RefreshRows(); R:RefreshControls()
    elseif event == "PLAYER_ENTERING_WORLD" then R.worldReady = true; R:RefreshControls()
    else R.worldReady = false; R:ResetPullState(); R:Close() end
end)
