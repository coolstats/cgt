local _, addon = ...
local M = addon.Model
local C = {members = {}, ordered = {}, status = "Waiting for guild roster"}
addon.Core = C
local events = CreateFrame("Frame")
local function now() return GetTime() end
local function later(delay, fn) return C_Timer.NewTimer(delay, fn) end
local classIDs
function C:WallTime() return time() end
function C:Canonical(name)
    if type(name) ~= "string" or name == "" then return nil end
    -- Forever may have no realm suffix. Accept an empty suffix so passing an
    -- already-normalized name through here never adds a second separator.
    local character, realm = name:match("^(.-)%-(.*)$")
    if not character then character, realm = name, GetNormalizedRealmName() end
    if character == "" then return nil end
    if realm == "" then realm = GetNormalizedRealmName() end
    realm = (realm or ""):gsub("%s", "")
    if realm == "" then return character end
    return character .. "-" .. realm
end
function C:Resolve(name)
    if type(name) == "string" then
        local direct = self.members[name:lower()]
        if direct then return direct end
    end
    local canonical = self:Canonical(name)
    return canonical and self.members[canonical:lower()]
end
function C:GuestName(name)
    if type(name) ~= "string" then return nil end
    name = name:match("^%s*(.-)%s*$")
    name = name:gsub("%s*%-%s*", "-"):gsub(" +", " ")
    -- Forever supports display names with spaces. Keep those, apostrophes and
    -- UTF-8 letters, and allow Name-Realm without accepting links or controls.
    if name == "" or not M.CleanText(name, 96) or not name:match("^[%a\128-\255][%a\128-\255 '%-]*$")
        or name:sub(-1) == "-" or name:find("%-%-") then return nil end
    local canonical = self:Canonical(name)
    return canonical and M.CleanText(canonical, 96) and canonical or nil
end
function C:IsGuestAssigned(name)
    if not self.db or self:Resolve(name) then return false end
    local canonical = self:Canonical(name)
    if not canonical then return false end
    self:IndexRosters()
    return self.indexNames[canonical:lower()] ~= nil
end
function C:CanEdit(member)
    member = member or self.me
    return self.db ~= nil and member ~= nil and member.rank <= M.EDIT_RANK
end
function C:IsLeader() return self.me and self.me.rank == 0 or false end
function C:ResolveGuid(guid)
    return self.byGuid and self.byGuid[guid]
end
function C:IndexRosters()
    if self.indexDB == self.db and self.indexClock == (self.db and self.db.clock) and self.indexMembers == self.members then return end
    local index, byName = {}, {}
    if self.db then
        for team = 1, M.TEAMS do
            local seen = {}
            local tag, fullName = M.TeamTag(self.db, team)
            local colored = "|cff" .. M.TeamColor(self.db, team).hex .. tag .. "|r"
            for slot = 1, M.ROSTER_SLOTS do
                local r = self.db.records[M.SlotKey(team,slot)]
                local name = r and r[3] ~= "" and self:Canonical(r[3])
                if name then
                    local key = name:lower()
                    local member = self.members[key]
                    local entry = byName[key]
                    if not entry then entry = {role = 0, spec = 0, tags = {}, teams = {}, colored = {}}; byName[key] = entry end
                    if member then index[member.guid] = entry end
                    if entry.role == 0 then entry.role = math.min(r[5], 3) end
                    if entry.spec == 0 and r[6] > 0 then entry.class, entry.spec = r[4], r[6] end
                    if not seen[key] then
                        entry.tags[#entry.tags + 1], entry.teams[#entry.teams + 1] = tag, fullName
                        entry.colored[#entry.colored + 1] = colored
                        seen[key] = true
                    end
                end
            end
        end
    end
    for _, entry in pairs(byName) do
        -- Compact three or four initials to keep even wide letters inside the column.
        local separator = #entry.tags > 2 and "" or "/"
        entry.tags = table.concat(entry.tags, separator)
        entry.colored = table.concat(entry.colored, separator)
        entry.teams = table.concat(entry.teams, ", ")
    end
    self.index, self.indexNames, self.indexDB, self.indexClock, self.indexMembers = index, byName, self.db, self.db and self.db.clock, self.members
end
function C:RoleFor(name)
    local member = self:Resolve(name)
    if not self.db then return 0 end
    local r = member and self.db.roles[member.guid]
    if r then return r[3] end -- An explicit Unset is also authoritative.
    self:IndexRosters()
    local canonical = not member and self:Canonical(name)
    local entry = member and self.index[member.guid] or (canonical and self.indexNames[canonical:lower()])
    return entry and entry.role or 0
end
function C:SpecFor(name)
    local member = self:Resolve(name)
    if not self.db then return nil, 0 end
    self:IndexRosters()
    local canonical = not member and self:Canonical(name)
    local entry = member and self.index[member.guid] or (canonical and self.indexNames[canonical:lower()])
    if entry and entry.spec > 0 then return entry.class, entry.spec end
    local profile = member and self.db.profiles[member.name]
    if profile and profile[1] == member.classID then return member.classID, profile[2] end
    return member and member.classID, 0
end
function C:SetRole(name, role)
    local member = self:Resolve(name)
    if not M.Integer(role, 0, 3) then return false, "Choose tank, healer, DPS or Unset" end
    if not member and self:CanEdit() and self:IsGuestAssigned(name) then
        local keyName, keys = self:Canonical(name):lower(), {}
        for team = 1, M.TEAMS do
            for slot = 1, M.ROSTER_SLOTS do
                local key = M.SlotKey(team,slot)
                local r = self.db.records[key]
                if r and r[3] ~= "" and self:Canonical(r[3]):lower() == keyName then keys[#keys + 1] = key end
            end
        end
        if self.db.clock > 2000000000 - #keys then return false, "Roster revision limit reached" end
        for _, key in ipairs(keys) do
            local r = self.db.records[key]
            M.Edit(self.db, self.me.guid, key, r[3], r[4], role, r[6])
        end
        for _, key in ipairs(keys) do self.sync:Record(key, self.db.records[key]) end
        self:Changed(); return true
    end
    if not self.db or not member or not M.CanSetRole(self.me, member.guid) then
        return false, "You can change only your own role; officers can change anyone's"
    end
    local previous = self.db.roles[member.guid]
    local r = {(previous and previous[1] or 0) + 1, self.me.guid, role}
    if not M.MergeRole(self.db, member.guid, r) then return false, "Could not save this role" end
    self.sync:Role(member.guid, r)
    self:Changed()
    return true
end
function C:TeamsFor(name)
    local member = self:Resolve(name)
    self:IndexRosters()
    local canonical = not member and self:Canonical(name)
    local entry = member and self.index[member.guid] or (canonical and self.indexNames[canonical:lower()])
    return entry and entry.tags or "", entry and entry.teams or "", entry and entry.colored or ""
end
function C:Changed()
    self.indexClock = nil
    if addon.RaidCooldowns and addon.RaidCooldowns.UpdateStones then addon.RaidCooldowns:UpdateStones() end
    if addon.Grouping then addon.Grouping:PlanChanged() end
    if addon.Assisting then addon.Assisting:Wake() end
    if addon.UI then addon.UI:Refresh() end
    if addon.Roster then addon.Roster:Refresh() end
    if addon.Professions then addon.Professions:QueueRefresh() end
    if self.listeners then for callback in pairs(self.listeners) do callback() end end
end
function C:ProfessionFor(name)
    local member = self:Resolve(name)
    return self.db and member and self.db.professions[member.guid] or nil
end
function C:CooldownTime()
    if GetServerTime then
        local ok, value = pcall(GetServerTime)
        if ok and (not issecretvalue or not issecretvalue(value)) and M.Integer(value, 0, 4102444800) then return value end
    end
    return self:WallTime()
end
function C:CooldownChanged()
    -- Cooldowns belong only to our Professions view. Do not refresh native
    -- member rows, rank menus, raid grouping or selection for these reports.
    if addon.Professions then addon.Professions:QueueRefresh() end
end
function C:SetOwnCooldowns(arcanite, mooncloth, salt, force)
    if not self.db or not self.me or not self.sync then return false, "Wait for the guild roster" end
    local old, now = self.db.cooldowns[self.me.guid], self:CooldownTime()
    local values = {arcanite, mooncloth, salt}
    local same = old ~= nil
    for i = 1, 3 do
        if (issecretvalue and issecretvalue(values[i])) or not M.Integer(values[i], -2, 4102444800) then return false, "Unreadable cooldown state" end
        if old and values[i] > 0 and old[i + 2] > 0 and math.abs(values[i] - old[i + 2]) <= 2 then values[i] = old[i + 2] end
        if not old or old[i + 2] ~= values[i] then same = false end
    end
    if same and not force and now - old[2] < 3600 then return true, "Cooldowns already up to date" end
    local r = {(old and old[1] or 0) + 1, math.max(now, old and old[2] or 0), unpack(values)}
    if not M.MergeCooldown(self.db, self.me.guid, r, now) then return false, "Could not save this cooldown report" end
    self.sync:ShareCooldowns(self.me.guid); self:CooldownChanged()
    return true, "Your cooldown report is shared with the guild"
end
function C:SetProfessions(p1, s1, p2, s2, cook, aid, fish, name)
    if not self.db or not self.me then return false, "Wait for the guild roster" end
    local member = self.me
    if name then member = self:Resolve(name) end
    if not member or not M.CanSetRole(self.me, member.guid) then
        return false, "You can change only your own professions; officers can change anyone's"
    end
    local old = self.db.professions[member.guid]
    local r = {(old and old[1] or 0) + 1, math.max(self:WallTime(), old and old[2] or 0), p1, s1, p2, s2, cook, aid, fish}
    if not M.ValidProfession(member.guid, r) then return false, "Choose different primary professions and skill levels from 0 to 300" end
    if not M.MergeProfession(self.db, member.guid, r) then return false, "Could not save this profession profile" end
    self.sync:ShareProfessions(member.guid)
    self:Changed()
    return true
end
function C:Transport(prefix, text, channel)
    if not self.guild or not self.me then return false end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, text, channel)
    local success = Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and (result == nil or result == true or result == (success or 0))
end
local function hidden(value) return issecretvalue and issecretvalue(value) end
function C:RefreshGuild()
    local club = C_Club.GetGuildClubId()
    if hidden(club) or (not club and self.guild and IsInGuild()) then self.me = nil; return end
    local guild = club and tostring(club)
    if guild ~= self.guild then
        if self.sync then self.sync:Stop() end
        self.guild, self.db, self.me = guild, nil, nil
        self.introduced, self.displayGuid = nil, nil
        self.members, self.ordered, self.byGuid = {}, {}, {}
        if guild then
            local root = ForeverRaidTeamsDB
            if type(root) ~= "table" or root.schema ~= 1 or type(root.guilds) ~= "table" then
                root = {schema = 1, guilds = {}}
                ForeverRaidTeamsDB = root
            end
            self.db = M.Load(root.guilds[guild])
            root.guilds[guild] = self.db
            self.sync = addon.Sync.New(self,
                function(...) return self:Transport(...) end, later, now)
        else self.sync = nil end
    end
    if not guild then self.status = "Join a guild to use Raid Rosters"; self:Changed(); return end
    local members, ordered, byGuid, me = {}, {}, {}, nil
    local ownGuid = UnitGUID("player")
    if not classIDs then
        classIDs = {}
        for _, id in ipairs(M.classes) do
            local info = C_CreatureInfo.GetClassInfo(id)
            if info then classIDs[info.classFile] = id end
        end
    end
    local count = GetNumGuildMembers()
    local blocked = hidden(count) or hidden(ownGuid)
    for i = 1, blocked and 0 or count do
        local name, rankName, rank, level, _, _, _, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(i)
        if hidden(name) or hidden(guid) or hidden(rank) then blocked = true; break end
        if hidden(rankName) then rankName = nil end
        if hidden(level) then level = nil end
        if hidden(online) then
            local previous = guid and self:ResolveGuid(guid)
            online = previous and previous.online
        end
        if hidden(classFile) then classFile = nil end
        name = self:Canonical(name)
        if name and guid and M.Integer(rank, 0, 9) then
            local classID = classIDs[classFile]
            local member = {name = name, guid = guid, rank = rank, rankName = rankName,
                classID = classID, level = level, online = not not online}
            members[name:lower()] = member
            byGuid[guid] = member
            ordered[#ordered + 1] = member
            if guid == ownGuid then me = member end
        end
    end
    -- Keep the last same-guild directory for display only. Never authorize
    -- edits or incoming sync using an old officer rank during a blocked read.
    if blocked or (#ordered == 0 and self.displayGuid) or (#ordered == 0 and C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()) then
        self.me, self.status = nil, "Guild roster unavailable / last known members"
        self:Changed()
        return
    end
    local recovered = me and not self.me
    self.members, self.ordered, self.byGuid, self.me = members, ordered, byGuid, me
    if me then self.displayGuid = me.guid end
    for name in pairs(self.sync.lastProfile) do
        if not self:Resolve(name) then self.sync.lastProfile[name] = nil end
    end
    table.sort(ordered, function(a, b) return a.name:lower() < b.name:lower() end)
    self.status = me and (self:CanEdit() and "Everyone can view / officer editing enabled" or "View only / officers edit")
        or "Waiting for complete guild roster"
    if me and not self.introduced then
        self.introduced = true
        self.sync:Hello(true)
        self.sync:ShareProfile()
        self.sync:Enqueue("ph|" .. self.guild, "profilehello")
        if addon.Armory then addon.Armory.Schedule(true); addon.Armory.CatchUp() end
    elseif recovered and addon.Armory then
        addon.Armory.CatchUp()
        addon.Armory.pending = nil
        addon.Armory.Schedule()
    end
    self:Changed()
end
local function stoneMember(db,team,name,class)
    if name and name ~= "" then
        for i=1,M.SLOTS do
            local r = db.records[team*100+i]
            if r and (not class or r[4] == class) and r[3]:lower() == name:lower() then return r[3] end
        end
    end
end
function C:StoneTarget(team, caster)
    if not self.db or not stoneMember(self.db,team,caster,9) then return end
    local best, bucket
    for i=1,M.SLOTS do
        local id = team*100+i
        local r = self.db.stones[id]
        if r and r[3]:lower() == caster:lower() and M.Newer(r,best) then best,bucket = r,id end
        if not bucket and (not r or r[3] == "") then bucket = id end
    end
    return best and stoneMember(self.db,team,best[4]), bucket
end
local function writeStone(c,id,caster,target)
    local r = {c.db.clock+1,c.me.guid,caster,target}
    if not id or #M.StoneMessage(c.guild,id,r)>255 or not M.MergeStone(c.db,id,r) then return false end
    c.sync:StoneRecord(id,r)
    return true
end
function C:SetStone(team,caster,target)
    if not self:CanEdit() or not self.sync or not M.Integer(team,1,M.TEAMS) then return false end
    caster = stoneMember(self.db,team,caster,9)
    if not caster then return false end
    local old,id = self:StoneTarget(team,caster)
    if target then
        target = stoneMember(self.db,team,target)
        if not target then return false end
    end
    if old == target then return true end
    if not writeStone(self,id,target and caster or "",target or "") then return false end
    self:Changed()
    return true
end
local function pruneStones(c,team)
    for id,r in pairs(c.db.stones) do
        if math.floor(id/100)==team and r[3] ~= "" and
            (not stoneMember(c.db,team,r[3],9) or not stoneMember(c.db,team,r[4])) then
            writeStone(c,id,"","")
        end
    end
end
function C:SaveSlot(team, slot, name, classID, role, spec, addGuest)
    if not self:CanEdit() then return false, "Only authorized guild ranks can edit" end
    if not M.Integer(team, 1, M.TEAMS) or not M.Integer(slot, 1, M.ROSTER_SLOTS) then return false, "Invalid position" end
    local member = self:Resolve(name)
    local canonical = member and member.name or self:GuestName(name)
    if not member and not addGuest and not self:IsGuestAssigned(name) then return false, "Use Add guest for players outside the guild" end
    if not canonical then return false, "Enter a player name, optionally followed by -Realm" end
    local key = M.SlotKey(team,slot)
    local candidate = {self.db.clock + 1, self.me.guid, canonical, classID, role, spec}
    if not M.ValidRecord(key, candidate) then return false, "Choose a valid class, role and spec" end
    local missingAssistants = self:MissingAssistants(team, slot, canonical)
    local writes = 1 + #missingAssistants + (self:WouldClearTeamLeader(team, slot, canonical) and 1 or 0)
    for other = 1, M.ROSTER_SLOTS do
        local r = self.db.records[M.SlotKey(team,other)]
        if other ~= slot and r and r[3] ~= "" and self:Canonical(r[3]):lower() == canonical:lower() then writes = writes + 1 end
    end
    if self.db.clock > 2000000000 - writes then return false, "Roster revision limit reached" end
    -- Moving a player removes all currently known duplicates in this team.
    for other = 1, M.ROSTER_SLOTS do
        local otherKey = M.SlotKey(team,other)
        local r = self.db.records[otherKey]
        if otherKey ~= key and r and r[3] ~= "" and self:Canonical(r[3]):lower() == canonical:lower() then
            local removed = M.Edit(self.db, self.me.guid, otherKey, "", 0, 0, 0)
            self.sync:Record(otherKey, removed)
        end
    end
    local r = M.Edit(self.db, self.me.guid, key, canonical, classID, role, spec)
    if not r then return false, "Could not save this assignment" end
    self.sync:Record(key, r)
    self:ClearMissingTeamLeader(team)
    self:ClearAssistantKeys(missingAssistants)
    pruneStones(self,team)
    self.status = "Saved locally / sending update"
    self:Changed()
    return true
end
function C:RemoveSlot(team, slot)
    if not self:CanEdit() or not M.Integer(team, 1, M.TEAMS) or not M.Integer(slot, 1, M.ROSTER_SLOTS) then return false end
    local key = M.SlotKey(team,slot)
    local missingAssistants = self:MissingAssistants(team, slot, nil)
    if self.db.clock > 2000000000 - #missingAssistants - (self:WouldClearTeamLeader(team, slot, nil) and 2 or 1) then return false end
    local r = M.Edit(self.db, self.me.guid, key, "", 0, 0, 0)
    if not r then return false end
    self.sync:Record(key, r)
    self:ClearMissingTeamLeader(team)
    self:ClearAssistantKeys(missingAssistants)
    pruneStones(self,team)
    self.status = "Player removed / sending update"
    self:Changed()
    return true
end
function C:ClearTeam(team)
    if not self:CanEdit() then return false, "Only officers and the guild master can clear a roster" end
    if not M.Integer(team, 1, M.TEAMS) then return false, "Invalid team" end
    if self.db.clock > 2000000000 - M.ROSTER_SLOTS - M.SLOTS * 2 - 1 then return false, "Roster revision limit reached" end
    -- Commit every slot before sending or refreshing. Empty slots also need
    -- versioned removals so older cached assignments cannot reappear on sync.
    for slot = 1, M.ROSTER_SLOTS do M.Edit(self.db, self.me.guid, M.SlotKey(team,slot), "", 0, 0, 0) end
    for slot = 1, M.ROSTER_SLOTS do
        local key = M.SlotKey(team,slot)
        self.sync:Record(key, self.db.records[key])
    end
    self:SetTeamLeader(team, nil)
    local assistantKeys = {}
    for bucket = 1, M.SLOTS do assistantKeys[bucket] = team * 100 + bucket end
    self:ClearAssistantKeys(assistantKeys)
    pruneStones(self,team)
    self.status = "Team roster cleared / sending update"
    self:Changed()
    return true
end
function C:MoveSlot(team, source, target, expected)
    if not self:CanEdit() then return false, "Only authorized guild ranks can move players" end
    if not M.Integer(team, 1, M.TEAMS) or not M.Integer(source, 1, M.ROSTER_SLOTS)
        or not M.Integer(target, 1, M.ROSTER_SLOTS) then return false, "Invalid position" end
    local fromKey, toKey = M.SlotKey(team,source), M.SlotKey(team,target)
    local from, to = self.db.records[fromKey], self.db.records[toKey]
    if not from or from[3] == "" then return false, "The source position is empty" end
    if expected and (from[1] ~= expected[1] or from[2] ~= expected[2]) then
        return false, "Assignment changed during the drag. Try again."
    end
    if source == target then return true end
    if self.db.clock > 1999999998 then return false, "Roster revision limit reached" end
    if to and (to[3] == "" or self:Canonical(to[3]) == self:Canonical(from[3])) then to = nil end
    -- Commit both positions before refreshing UI or sending either update.
    local first = M.Edit(self.db, self.me.guid, fromKey, to and to[3] or "", to and to[4] or 0,
        to and to[5] or 0, to and to[6] or 0)
    local second = M.Edit(self.db, self.me.guid, toKey, from[3], from[4], from[5], from[6])
    self.sync:Record(fromKey, first)
    self.sync:Record(toKey, second)
    if (source>M.SLOTS) ~= (target>M.SLOTS) then
        self:ClearMissingTeamLeader(team)
        self:ClearAssistantKeys(self:MissingAssistants(team))
        pruneStones(self,team)
    end
    self.status = to and "Players swapped / sending update" or "Player moved / sending update"
    self:Changed()
    return true
end
function C:Rename(team, text, colorID)
    if not self:CanEdit() or not M.Integer(team, 1, 4) or not M.CleanText(text, 32) or text:match("^%s*$") then
        return false, "Use a team name of 1-32 bytes, without | or %"
    end
    if colorID == nil then colorID = M.TeamColor(self.db, team).id end
    if not M.Integer(colorID, 1, #M.teamColors) then return false, "Choose a team color" end
    local r = M.Edit(self.db, self.me.guid, team * 100, text, colorID)
    if not r then return false, "Could not rename team" end
    self.sync:Record(team * 100, r)
    self:Changed()
    return true
end
function C:ScheduleChanged()
    if addon.UI then addon.UI:Refresh() end
end
function C:OffSpecFor(name, classID)
    local canonical = self:Canonical(name)
    local r = self.db and canonical and self.db.offSpecs[canonical:lower()]
    return r and r[3] == classID and r[4] or 0
end
function C:OffSpecChanged()
    if addon.UI then addon.UI:Refresh() end
    if addon.Statistics then addon.Statistics:QueueRefresh() end
end
local function writeOffSpec(self, canonical, classID, spec)
    canonical = canonical:lower()
    local old = self.db.offSpecs[canonical]
    local r = {(old and old[1] or 0) + 1, self.me.guid, classID, spec}
    if not M.MergeOffSpec(self.db, canonical, r) then return false, "Could not save this off-spec" end
    self.sync:OffSpecRecord(canonical, r); self:OffSpecChanged(); return true
end
function C:SetOwnOffSpec(classID, spec)
    if not self.db or not self.sync or not self.me or self.me.classID ~= classID then
        return false, "Wait for your guild profile."
    end
    return writeOffSpec(self, self.me.name, classID, spec)
end
function C:SetOffSpec(name, classID, spec)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can set off-specs" end
    local member = self:Resolve(name)
    local canonical = member and member.name or (self:IsGuestAssigned(name) and self:Canonical(name))
    if not canonical then return false, "Choose a guild member or assigned guest" end
    return writeOffSpec(self, canonical, classID, spec)
end
function C:TeamLeader(team)
    if not self.db or not M.Integer(team, 1, M.TEAMS) then return nil end
    local r = self.db.teamLeaders[team]
    if not r or r[3] == "" then return nil end
    local canonical = self:Canonical(r[3]); if not canonical then return nil end
    local wanted = canonical:lower()
    for slot = 1, M.SLOTS do
        local member = self.db.records[team * 100 + slot]
        local name = member and self:Canonical(member[3])
        if name and name:lower() == wanted then return member[3], slot end
    end
end
function C:TeamLeaderChanged()
    -- This is a saved plan designation. Do not initialize native guild rank
    -- controls or change the current group's actual leadership.
    if addon.UI then addon.UI:Refresh() end
end
function C:SetTeamLeader(team, name)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can assign a team leader" end
    if not M.Integer(team, 1, M.TEAMS) then return false, "Invalid team" end
    local canonical = ""
    if name and name ~= "" then
        if not M.CleanText(name, 96) then return false, "Choose a player in this team" end
        local normalized = self:Canonical(name)
        if not normalized then return false, "Choose a player in this team" end
        local wanted = normalized:lower()
        for slot = 1, M.SLOTS do
            local r = self.db.records[team * 100 + slot]
            local memberName = r and self:Canonical(r[3])
            if memberName and memberName:lower() == wanted then canonical = r[3]; break end
        end
        if canonical == "" then return false, "Choose a player in this team" end
    end
    if self.db.clock >= 2000000000 then return false, "Roster revision limit reached" end
    local r = {self.db.clock + 1, self.me.guid, canonical}
    if not M.MergeTeamLeader(self.db, team, r) then return false, "Could not save this team leader" end
    self.sync:TeamLeaderRecord(team, r); self:TeamLeaderChanged(); return true
end
function C:ClearMissingTeamLeader(team)
    local r = self.db and self.db.teamLeaders[team]
    if r and r[3] ~= "" and not self:TeamLeader(team) then return self:SetTeamLeader(team, nil) end
end
function C:WouldClearTeamLeader(team, slot, replacement)
    local leader = self.db.teamLeaders[team]
    if not leader or leader[3] == "" then return false end
    local wanted = self:Canonical(leader[3])
    if not wanted then return true end
    wanted = wanted:lower()
    for position = 1, M.SLOTS do
        local r = self.db.records[team * 100 + position]
        local name = r and r[3]
        if position == slot then name = replacement end
        local canonical = name and self:Canonical(name)
        if canonical and canonical:lower() == wanted then return false end
    end
    return true
end
function C:SetSchedule(team, days, minutes)
    if not self:CanEdit() or not self.me or not self.sync then return false, "Only officers can set raid times" end
    if self.db.clock >= 2000000000 then return false, "Roster revision limit reached" end
    local r = {self.db.clock + 1, self.me.guid, days, minutes}
    if not M.MergeSchedule(self.db, team, r) then return false, "Choose raid days and a valid time (00:00-23:59)" end
    self.sync:ScheduleRecord(team, r); self:ScheduleChanged(); return true
end
function C:StoreProfile(name, profile)
    local count, oldestName, oldestTime = 0, nil, math.huge
    for key, p in pairs(self.db.profiles) do
        count = count + 1
        if p[4] < oldestTime then oldestName, oldestTime = key, p[4] end
    end
    if not self.db.profiles[name] and count >= 500 then self.db.profiles[oldestName] = nil end
    self.db.profiles[name] = profile
end
function C:OwnProfile(readOnly)
    local _, _, classID = UnitClass("player")
    if hidden(classID) or not M.specs[classID] then return nil end
    local spec = 0
    local api = C_SpecializationInfo
    local getIndex = api and api.GetSpecialization or GetSpecialization
    local getInfo = api and api.GetSpecializationInfo or GetSpecializationInfo
    if getIndex and getInfo then
        local ok, index = pcall(getIndex)
        if ok and not hidden(index) and type(index) == "number" and index > 0 then
            local success, _, name = pcall(getInfo, index)
            if success and not hidden(name) and name then
                for i, label in ipairs(M.specs[classID]) do if label == name then spec = i end end
                if classID == 4 and name == "Outlaw" then spec = 2 end
                if classID == 11 and name == "Guardian" then spec = 2 end
            end
        end
    end
    if spec == 0 and GetTalentTabInfo then
        local best, tied = 0, false
        for i = 1, 3 do
            local result = {pcall(GetTalentTabInfo, i)}
            local points = type(result[2]) == "string" and result[4] or result[6]
            if result[1] and not hidden(points) and type(points) == "number" then
                if points > best then best, spec, tied = points, i, false
                elseif points == best then tied = true end
            end
        end
        if tied or best == 0 then spec = 0 end
    end
    local preference = addon.Onboarding and addon.Onboarding:Preference(classID)
    if preference and preference.spec > 0 then spec = preference.spec end
    local role = M.DefaultRole(classID, spec)
    if classID == 11 and spec == 2 and UnitGroupRolesAssigned then
        local assigned = UnitGroupRolesAssigned("player")
        if not hidden(assigned) then role = assigned == "TANK" and 1 or (assigned == "DAMAGER" and 3 or 0) end
    end
    local ledger = self.me and self.db and self.db.roles[self.me.guid]
    if ledger then role = ledger[3] elseif preference then role = preference.role end
    local p = {classID, spec, role, self:WallTime()}
    if not readOnly and self.me and self.db then self:StoreProfile(self.me.name, p) end
    return p
end
local function Heartbeat()
    if C.sync and C.me then C.sync:Hello(false) end
    C.heartbeat = later(120, Heartbeat)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        if C.sync and C.me then C.sync:Receive(...) end
    elseif event == "PLAYER_LOGOUT" then
        if C.sync then C.sync:Stop() end
        if C.heartbeat then C.heartbeat:Cancel() end
    elseif event == "PLAYER_LOGIN" then
        C_ChatInfo.RegisterAddonMessagePrefix(M.PREFIX)
        C:RefreshGuild()
        if IsInGuild() then C_GuildInfo.GuildRoster() end
        Heartbeat()
    elseif event == "PLAYER_TALENT_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED"
        or event == "PLAYER_SPECIALIZATION_CHANGED" then
        if C.sync and C.me then C.sync:ShareProfile() end
    elseif event == "PLAYER_GUILD_UPDATE" then
        C.introduced = nil; C:RefreshGuild(); if IsInGuild() then C_GuildInfo.GuildRoster() end
    elseif event == "CLUB_ADDED" or event == "CLUB_UPDATED" then
        local club = C_Club.GetGuildClubId()
        if not hidden(club) and club and (not C.db or tostring(club) ~= C.guild) then C:RefreshGuild() end
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if not C.me and C.db and not C.pendingGuildRead then
            C.pendingGuildRead = later(0, function() C.pendingGuildRead = nil; C:RefreshGuild() end)
        end
    else C:RefreshGuild() end
end)
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_LOGOUT", "GUILD_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ADDON_RESTRICTION_STATE_CHANGED",
    "CHAT_MSG_ADDON", "PLAYER_GUILD_UPDATE", "CLUB_ADDED", "CLUB_UPDATED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED"}) do
    pcall(events.RegisterEvent, events, event)
end
