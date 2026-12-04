local _, addon = ...
local M = addon.Model
local C = {members = {}, ordered = {}, status = "Waiting for guild roster"}
addon.Core = C
local events = CreateFrame("Frame")
local function now() return GetTime() end
local function later(delay, fn) return C_Timer.NewTimer(delay, fn) end
local classIDs
function C:WallTime() return time() end
function C:OwnOnyxiaStatus()
    local getCount = C_Item and C_Item.GetItemCount or GetItemCount
    if not getCount then return 2 end
    local ok, count = pcall(getCount, 16309, false, false, false, false)
    if not ok or (issecretvalue and issecretvalue(count)) or type(count) ~= "number" then return 2 end
    return count > 0 and 1 or 0
end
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
            local tag, fullName = M.TeamTag(self.db, team), M.TeamName(self.db, team)
            for slot = 1, M.SLOTS do
                local r = self.db.records[team * 100 + slot]
                local name = r and r[3] ~= "" and self:Canonical(r[3])
                if name then
                    local key = name:lower()
                    local member = self.members[key]
                    local entry = byName[key]
                    if not entry then entry = {role = 0, spec = 0, tags = {}, teams = {}}; byName[key] = entry end
                    if member then index[member.guid] = entry end
                    if entry.role == 0 then entry.role = math.min(r[5], 3) end
                    if entry.spec == 0 and r[6] > 0 then entry.class, entry.spec = r[4], r[6] end
                    if not seen[key] then
                        entry.tags[#entry.tags + 1], entry.teams[#entry.teams + 1] = tag, fullName
                        seen[key] = true
                    end
                end
            end
        end
    end
    for _, entry in pairs(byName) do entry.tags, entry.teams = table.concat(entry.tags, "/"), table.concat(entry.teams, ", ") end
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
    return member and member.classID, 0
end
function C:SetRole(name, role)
    local member = self:Resolve(name)
    if not M.Integer(role, 0, 3) then return false, "Choose tank, healer, DPS or Unset" end
    if not member and self:CanEdit() and self:IsGuestAssigned(name) then
        local keyName, keys = self:Canonical(name):lower(), {}
        for team = 1, M.TEAMS do
            for slot = 1, M.SLOTS do
                local key = team * 100 + slot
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
    return entry and entry.tags or "", entry and entry.teams or ""
end
function C:Changed()
    self.indexClock = nil
    if addon.Grouping then addon.Grouping:PlanChanged() end
    if addon.UI then addon.UI:Refresh() end
    if addon.Roster then addon.Roster:Refresh() end
    if addon.Professions then addon.Professions:QueueRefresh() end
    if self.listeners then for callback in pairs(self.listeners) do callback() end end
end
function C:ProfessionFor(name)
    local member = self:Resolve(name)
    return self.db and member and self.db.professions[member.guid] or nil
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
function C:RefreshGuild()
    local club = C_Club.GetGuildClubId()
    local guild = club and tostring(club)
    if guild ~= self.guild then
        if self.sync then self.sync:Stop() end
        self.guild, self.db, self.me = guild, nil, nil
        self.introduced = nil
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
    for i = 1, GetNumGuildMembers() do
        local name, rankName, rank, _, _, _, _, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(i)
        name = self:Canonical(name)
        if name and guid and M.Integer(rank, 0, 9) then
            local classID = classIDs[classFile]
            local member = {name = name, guid = guid, rank = rank, rankName = rankName,
                classID = classID, online = not not online}
            members[name:lower()] = member
            byGuid[guid] = member
            ordered[#ordered + 1] = member
            if guid == ownGuid then me = member end
        end
    end
    self.members, self.ordered, self.byGuid, self.me = members, ordered, byGuid, me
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
    end
    self:Changed()
end
function C:SaveSlot(team, slot, name, classID, role, spec, addGuest)
    if not self:CanEdit() then return false, "Only authorized guild ranks can edit" end
    if not M.Integer(team, 1, M.TEAMS) or not M.Integer(slot, 1, M.SLOTS) then return false, "Invalid position" end
    local member = self:Resolve(name)
    local canonical = member and member.name or self:GuestName(name)
    if not member and not addGuest and not self:IsGuestAssigned(name) then return false, "Use Add guest for players outside the guild" end
    if not canonical then return false, "Enter a player name, optionally followed by -Realm" end
    local key = team * 100 + slot
    local candidate = {self.db.clock + 1, self.me.guid, canonical, classID, role, spec}
    if not M.ValidRecord(key, candidate) then return false, "Choose a valid class, role and spec" end
    -- Moving a player removes all currently known duplicates in this team.
    for other = 1, M.SLOTS do
        local otherKey = team * 100 + other
        local r = self.db.records[otherKey]
        if otherKey ~= key and r and r[3] ~= "" and self:Canonical(r[3]):lower() == canonical:lower() then
            local removed = M.Edit(self.db, self.me.guid, otherKey, "", 0, 0, 0)
            self.sync:Record(otherKey, removed)
        end
    end
    local r = M.Edit(self.db, self.me.guid, key, canonical, classID, role, spec)
    if not r then return false, "Could not save this assignment" end
    self.sync:Record(key, r)
    self.status = "Saved locally / sending update"
    self:Changed()
    return true
end
function C:RemoveSlot(team, slot)
    if not self:CanEdit() or not M.Integer(team, 1, M.TEAMS) or not M.Integer(slot, 1, M.SLOTS) then return false end
    local key = team * 100 + slot
    local r = M.Edit(self.db, self.me.guid, key, "", 0, 0, 0)
    if not r then return false end
    self.sync:Record(key, r)
    self.status = "Player removed / sending update"
    self:Changed()
    return true
end
function C:ClearTeam(team)
    if not self:CanEdit() then return false, "Only officers and the guild master can clear a roster" end
    if not M.Integer(team, 1, M.TEAMS) then return false, "Invalid team" end
    if self.db.clock > 2000000000 - M.SLOTS then return false, "Roster revision limit reached" end
    -- Commit every slot before sending or refreshing. Empty slots also need
    -- versioned removals so older cached assignments cannot reappear on sync.
    for slot = 1, M.SLOTS do M.Edit(self.db, self.me.guid, team * 100 + slot, "", 0, 0, 0) end
    for slot = 1, M.SLOTS do
        local key = team * 100 + slot
        self.sync:Record(key, self.db.records[key])
    end
    self.status = "Team roster cleared / sending update"
    self:Changed()
    return true
end
function C:MoveSlot(team, source, target, expected)
    if not self:CanEdit() then return false, "Only authorized guild ranks can move players" end
    if not M.Integer(team, 1, M.TEAMS) or not M.Integer(source, 1, M.SLOTS)
        or not M.Integer(target, 1, M.SLOTS) then return false, "Invalid position" end
    local fromKey, toKey = team * 100 + source, team * 100 + target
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
    self.status = to and "Players swapped / sending update" or "Player moved / sending update"
    self:Changed()
    return true
end
function C:Rename(team, text)
    if not self:CanEdit() or not M.Integer(team, 1, 4) or not M.CleanText(text, 32) or text:match("^%s*$") then
        return false, "Use a team name of 1-32 bytes, without | or %"
    end
    local r = M.Edit(self.db, self.me.guid, team * 100, text)
    if not r then return false, "Could not rename team" end
    self.sync:Record(team * 100, r)
    self:Changed()
    return true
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
function C:OwnProfile()
    local _, _, classID = UnitClass("player")
    if not M.specs[classID] then return nil end
    local spec = 0
    local api = C_SpecializationInfo
    local getIndex = api and api.GetSpecialization or GetSpecialization
    local getInfo = api and api.GetSpecializationInfo or GetSpecializationInfo
    if getIndex and getInfo then
        local ok, index = pcall(getIndex)
        if ok and type(index) == "number" and index > 0 then
            local success, _, name = pcall(getInfo, index)
            if success and name then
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
            if result[1] and type(points) == "number" then
                if points > best then best, spec, tied = points, i, false
                elseif points == best then tied = true end
            end
        end
        if tied or best == 0 then spec = 0 end
    end
    local role = M.DefaultRole(classID, spec)
    if classID == 11 and spec == 2 and UnitGroupRolesAssigned then
        local assigned = UnitGroupRolesAssigned("player")
        role = assigned == "TANK" and 1 or (assigned == "DAMAGER" and 3 or 0)
    end
    local p = {classID, spec, role, self:WallTime()}
    if self.me and self.db then self:StoreProfile(self.me.name, p) end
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
    elseif event == "UNIT_GUILD" then
        local unit = ...
        if unit == "player" then C.introduced = nil; C:RefreshGuild(); if IsInGuild() then C_GuildInfo.GuildRoster() end end
    elseif event == "CLUB_ADDED" or event == "CLUB_UPDATED" then
        local club = C_Club.GetGuildClubId()
        if club and (not C.db or tostring(club) ~= C.guild) then C:RefreshGuild() end
    else C:RefreshGuild() end
end)
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_LOGOUT", "GUILD_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD",
    "CHAT_MSG_ADDON", "UNIT_GUILD", "CLUB_ADDED", "CLUB_UPDATED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED"}) do
    pcall(events.RegisterEvent, events, event)
end
