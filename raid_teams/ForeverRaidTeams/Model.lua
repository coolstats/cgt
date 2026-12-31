local _, addon = ...
local M = {}
addon.Model = M
M.SLOTS, M.GROUPS, M.TEAMS = 20, 4, 4
M.BENCH, M.ROSTER_SLOTS = M.GROUPS + 1, M.SLOTS + 5
-- Positions 21-40 are archived from the old 40-player layout. Never
-- restore those into the bench or overwrite them when clearing a team.
function M.SlotKey(team,slot)
    return team*100 + (slot>M.SLOTS and 40+slot-M.SLOTS or slot)
end
M.EDIT_RANK = 1
M.PREFIX = "ForeverTeams2"
-- Stable IDs in the team header's unused fourth field. The first four
-- swatches are also the defaults for teams with no saved color.
M.teamColors = {
    {name = "Gold", hex = "FFD152"}, {name = "Sky", hex = "55C1FF"}, {name = "Mint", hex = "58EBAC"}, {name = "Violet", hex = "C399FF"},
    {name = "Coral", hex = "FF7777"}, {name = "Orange", hex = "FF9A48"}, {name = "Rose", hex = "FF88C6"}, {name = "Ice", hex = "BDEAFF"},
    {name = "Lemon", hex = "FFF487"}, {name = "Blue", hex = "839EFF"}, {name = "Lime", hex = "A8E957"}, {name = "Orchid", hex = "EA82FF"},
    {name = "Peach", hex = "FFBE96"}, {name = "Turquoise", hex = "43E1E3"}, {name = "Silver", hex = "B7C4D5"}, {name = "White", hex = "FFFFFF"},
}
for id, color in ipairs(M.teamColors) do
    local hex = color.hex
    color.id = id
    color.r, color.g, color.b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5), 16) / 255
end
function M.TeamColor(db, team)
    local header = db and db.records[team * 100]
    return M.teamColors[header and header[4]] or M.teamColors[team]
end
M.roles = {"Unset", "Tank", "Healer", "Melee", "Ranged"}
M.classes = {1, 2, 3, 4, 5, 7, 8, 9, 11}
M.specs = {
    [1] = {"Arms", "Fury", "Protection"}, [2] = {"Holy", "Protection", "Retribution"},
    [3] = {"Beast Mastery", "Marksmanship", "Survival"}, [4] = {"Assassination", "Combat", "Subtlety"},
    [5] = {"Discipline", "Holy", "Shadow"}, [7] = {"Elemental", "Enhancement", "Restoration"},
    [8] = {"Arcane", "Fire", "Frost"}, [9] = {"Affliction", "Demonology", "Destruction"},
    [11] = {"Balance", "Feral", "Restoration"},
}
-- Specialization icons, in the same order as the saved spec indexes above.
M.specIcons = {
    [1] = {"Ability_Warrior_SavageBlow", "Ability_Warrior_InnerRage", "Ability_Warrior_DefensiveStance"},
    [2] = {"Spell_Holy_HolyBolt", "Spell_Holy_DevotionAura", "Spell_Holy_AuraOfLight"},
    [3] = {"Ability_Hunter_BeastTaming", "Ability_Marksmanship", "Ability_Hunter_SwiftStrike"},
    [4] = {"Ability_Rogue_Eviscerate", "Ability_BackStab", "Ability_Stealth"},
    [5] = {"Spell_Holy_WordFortitude", "Spell_Holy_GuardianSpirit", "Spell_Shadow_ShadowWordPain"},
    [7] = {"Spell_Nature_Lightning", "Spell_Nature_LightningShield", "Spell_Nature_MagicImmunity"},
    [8] = {"Spell_Holy_MagicalSentry", "Spell_Fire_FireBolt02", "Spell_Frost_FrostBolt02"},
    [9] = {"Spell_Shadow_DeathCoil", "Spell_Shadow_Metamorphosis", "Spell_Shadow_RainOfFire"},
    [11] = {"Spell_Nature_StarFall", "Ability_Racial_BearForm", "Spell_Nature_HealingTouch"},
}
function M.SpecIcon(classID, spec)
    local icon = M.specIcons[classID] and M.specIcons[classID][spec]
    return icon and ("Interface\\Icons\\" .. icon) or nil
end
local classRoles = {
    [1] = {3, 3, 1}, [2] = {2, 1, 3}, [3] = {4, 4, 4}, [4] = {3, 3, 3},
    [5] = {2, 2, 4}, [7] = {4, 3, 2}, [8] = {4, 4, 4}, [9] = {4, 4, 4}, [11] = {4, 0, 2},
}
function M.DefaultRole(classID, spec)
    return classRoles[classID] and classRoles[classID][spec] or 0
end
function M.DamageRole(classID, spec, current)
    local role = M.DefaultRole(classID, spec)
    if role == 3 or role == 4 then return role end
    if current == 3 or current == 4 then return current end
    return (classID == 1 or classID == 2 or classID == 4 or (classID == 11 and spec == 2)) and 3 or 4
end
function M.Integer(value, low, high)
    return type(value) == "number" and value == math.floor(value) and value >= low and value <= high
end
function M.CleanText(value, length)
    return type(value) == "string" and #value <= length and not value:find("[%c|%%]")
end
function M.ValidKey(key)
    return M.Integer(key, 100, 420) and math.floor(key / 100) <= M.TEAMS and key % 100 <= M.SLOTS
end
function M.ValidRecord(key, r, legacy)
    local valid = M.ValidKey(key)
    if legacy then valid = M.Integer(key, 100, 440) and key % 100 <= 40 end
    if M.Integer(key,141,M.SlotKey(M.TEAMS,M.ROSTER_SLOTS)) and key%100>=41 and key%100<=45 then valid=true end
    if not valid or type(r) ~= "table" or not M.Integer(r[1], 1, 2000000000)
        or not M.CleanText(r[2], 48) or not r[2]:match("^Player%-%w+%-%w+$") then return false end
    if key % 100 == 0 then
        return M.CleanText(r[3], 32) and #r[3] > 0
            and (r[4] == nil or M.Integer(r[4], 0, #M.teamColors))
    end
    if not M.CleanText(r[3], 96) then return false end
    if r[3] == "" then return r[4] == 0 and r[5] == 0 and r[6] == 0 end
    return M.specs[r[4]] ~= nil and M.Integer(r[5], 0, 4) and M.Integer(r[6], 0, 3)
end
function M.Newer(a, b)
    return not b or a[1] > b[1] or (a[1] == b[1] and a[2] > b[2])
end
function M.New()
    return {clock = 0, records = {}, profiles = {}, roles = {}, professions = {}, recipes = {}, cooldowns = {}, schedules = {}, teamLeaders = {}, teamAssistants = {}, stones = {}, offSpecs = {}, attendance = {}, policy = {0, "", 1}}
end
function M.Load(db)
    if type(db) ~= "table" then return M.New() end
    local clean = M.New()
    if type(db.stones) == "table" then
        for id, r in pairs(db.stones) do M.MergeStone(clean, id, r) end
    end
    if addon.Recipes then addon.Recipes.Load(clean, db.recipes) end
    if addon.Armory then addon.Armory.Load(clean, db.armory, db.armoryTalents, db.armoryTrees) end
    if M.Integer(db.clock, 0, 2000000000) then clean.clock = db.clock end
    if type(db.records) == "table" then
        for key, r in pairs(db.records) do
            -- Preserve old positions 21-40 locally without showing, syncing or
            -- accepting new writes to them in the 20-player roster.
            if M.ValidRecord(key, r, true) then
                clean.records[key] = {r[1], r[2], r[3], r[4], r[5], r[6]}
                clean.clock = math.max(clean.clock, r[1])
            end
        end
    end
    -- Editing is fixed to guild master + first officer rank. Ignore old saved
    -- access overrides while preserving the roster records themselves.
    -- Keep a bounded, compact cache only for player-provided class/spec reports.
    if type(db.profiles) == "table" then
        local count = 0
        for name, profile in pairs(db.profiles) do
            if count < 500 and M.CleanText(name, 96) and type(profile) == "table"
                and M.specs[profile[1]] and M.Integer(profile[2], 0, 3)
                and M.Integer(profile[3], 0, 4) and M.Integer(profile[4], 0, 4102444800) then
                clean.profiles[name] = {profile[1], profile[2], profile[3], profile[4]}
                count = count + 1
            end
        end
    end
    if type(db.roles) == "table" then
        local count = 0
        for guid, record in pairs(db.roles) do
            if count < 1000 and M.ValidRole(guid, record) then
                clean.roles[guid] = {record[1], record[2], record[3]}
                count = count + 1
            end
        end
    end
    if type(db.professions) == "table" then
        local count = 0
        for guid, r in pairs(db.professions) do
            if count < 1000 and M.ValidProfession(guid, r) then
                clean.professions[guid] = {unpack(r, 1, 9)}; count = count + 1
            end
        end
    end
    if type(db.cooldowns) == "table" then
        local count = 0
        for guid, r in pairs(db.cooldowns) do
            if count < 1000 and M.ValidCooldown(guid, r) then
                clean.cooldowns[guid] = {unpack(r, 1, 5)}; count = count + 1
            end
        end
    end
    if type(db.schedules) == "table" then
        for team = 1, M.TEAMS do
            local r = db.schedules[team]
            if M.ValidSchedule(team, r) then
                clean.schedules[team] = {unpack(r, 1, 4)}
                clean.clock = math.max(clean.clock, r[1])
            end
        end
    end
    if type(db.teamLeaders) == "table" then
        for team = 1, M.TEAMS do
            local r = db.teamLeaders[team]
            if M.ValidTeamLeader(team, r) then
                clean.teamLeaders[team] = {unpack(r, 1, 3)}; clean.clock = math.max(clean.clock, r[1])
            end
        end
    end
    if type(db.teamAssistants) == "table" then
        for team = 1, M.TEAMS do
            for bucket = 1, M.SLOTS do
                local key = team * 100 + bucket
                local r = db.teamAssistants[key]
                if M.ValidTeamAssistant(key, r) then
                    clean.teamAssistants[key] = {unpack(r, 1, 3)}; clean.clock = math.max(clean.clock, r[1])
                end
            end
        end
    end
    if type(db.offSpecs) == "table" then
        local count = 0
        for name, r in pairs(db.offSpecs) do
            if count < 1000 and M.ValidOffSpec(name, r) then
                clean.offSpecs[name] = {unpack(r, 1, 4)}; count = count + 1
            end
        end
    end
    if type(db.attendance) == "table" then
        for team = 1, M.TEAMS do
            local dates = db.attendance[team]
            if type(dates) == "table" then
                for day, rows in pairs(dates) do
                    if M.AttendanceDate(day) and type(rows) == "table" then
                        if rows.state then M.MergeAttendanceState(clean, team, day, rows.state) end
                        for slot = 0, M.ATTENDANCE_SLOTS do
                            if M.ValidAttendance(team, day, slot, rows[slot]) then M.MergeAttendance(clean, team, day, slot, rows[slot], rows.state) end
                        end
                    end
                end
            end
        end
    end
    return clean
end
M.ATTENDANCE_LIMIT = 12
-- The original 20 rows define a complete snapshot. Extra rows are optional.
M.ATTENDANCE_SLOTS = 40
function M.AttendanceDate(day)
    if not M.Integer(day, 20200101, 21001231) then return false end
    local year, month, date = math.floor(day / 10000), math.floor(day / 100) % 100, day % 100
    local leap = year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
    local days = {31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
    return days[month] ~= nil and date >= 1 and date <= days[month]
end
function M.AttendanceDays(db, team)
    local days = {}
    for day in pairs(db.attendance[team] or {}) do days[#days + 1] = day end
    table.sort(days, function(a, b) return a > b end); return days
end
function M.ValidAttendance(team, day, slot, r)
    if not M.Integer(team, 1, M.TEAMS) or not M.AttendanceDate(day) or not M.Integer(slot, 0, M.ATTENDANCE_SLOTS)
        or type(r) ~= "table" or not M.Integer(r[1], 1, 2000000000) or not M.Guid(r[2]) or not M.CleanText(r[3], 96) then return false end
    -- Slot zero carries the date lock with the same revision and generation as attendance.
    if slot == 0 then return r[3] == "" and r[4] == 0 and M.Integer(r[5], 0, 1) end
    if r[3] == "" then return r[4] == 0 and r[5] == 0 end
    return not r[3]:match("^%s*$") and M.specs[r[4]] ~= nil and M.Integer(r[5], 0, 1)
end
function M.AttendanceLocked(rows)
    return rows and rows[0] and rows[0][5] == 1 or false
end
function M.ValidAttendanceState(team, day, state)
    return M.Integer(team, 1, M.TEAMS) and M.AttendanceDate(day) and type(state) == "table"
        and M.Integer(state[1], 1, 2000000000) and M.Guid(state[2]) and M.Integer(state[3], 0, 1)
end
function M.AttendanceDeleted(rows) return rows and rows.state and rows.state[3] == 0 end
local function attendanceRows(db, team, day)
    local dates = db.attendance[team] or {}
    local rows = dates[day]
    if not rows then
        local days = M.AttendanceDays(db, team)
        if #days >= M.ATTENDANCE_LIMIT then
            if day < days[#days] then return nil end
            dates[days[#days]] = nil
        end
        rows = {}; dates[day] = rows; db.attendance[team] = dates
    end
    return rows
end
function M.MergeAttendanceState(db, team, day, state)
    if not M.ValidAttendanceState(team, day, state) then return false end
    local rows = attendanceRows(db, team, day); if not rows then return false end
    local prior = rows.state
    local deletionWins = prior and state[1] == prior[1] and state[2] == prior[2] and state[3] < prior[3]
    if not M.Newer(state, prior) and not deletionWins then return false end
    -- A new generation replaces the complete lineup. Old or delayed packets can
    -- never restore a deleted date or mix an earlier lineup into a recreated raid.
    db.attendance[team][day] = {state = {unpack(state, 1, 3)}}
    db.clock = math.max(db.clock, state[1]); return true
end
function M.MergeAttendance(db, team, day, slot, r, state)
    if not M.ValidAttendance(team, day, slot, r) then return false end
    local rows = db.attendance[team] and db.attendance[team][day]
    if state then
        if not M.ValidAttendanceState(team, day, state) or state[3] ~= 1 or r[1] < state[1] then return false end
        local prior = rows and rows.state
        if not prior or state[1] ~= prior[1] or state[2] ~= prior[2] then
            if not M.MergeAttendanceState(db, team, day, state) then return false end
            rows = db.attendance[team][day]
        end
        if rows.state[3] ~= 1 then return false end
    elseif rows and rows.state then return false end
    rows = rows or attendanceRows(db, team, day); if not rows then return false end
    if not M.Newer(r, rows[slot]) then return false end
    rows[slot] = {unpack(r, 1, 5)}; db.clock = math.max(db.clock, r[1]); return true
end
function M.AttendanceStateMessage(guild, team, day, state)
    return table.concat({"k", guild, team, day, unpack(state, 1, 3)}, "|")
end
function M.AttendanceMessage(guild, team, day, slot, r, state)
    if state then
        -- Strip the fixed Player- prefix from the generation author on the wire
        -- to keep even maximum-length records inside the 255-byte packet limit.
        return table.concat({"j", guild, team, day, slot, r[1], r[2], r[3], r[4], r[5], state[1], state[2]:sub(8)}, "|")
    end
    return table.concat({"g", guild, team, day, slot, unpack(r, 1, 5)}, "|")
end
function M.AttendanceDigest(db, team)
    local hash = 5381
    for _, day in ipairs(M.AttendanceDays(db, team)) do
        local rows = db.attendance[team][day]
        if rows.state then
            local message = M.AttendanceStateMessage("", team, day, rows.state)
            for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
        end
        for slot = 0, M.ATTENDANCE_SLOTS do
            local r = rows[slot]
            if r then
                local message = M.AttendanceMessage("", team, day, slot, r, rows.state)
                for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
            end
        end
    end
    return tostring(hash)
end
function M.ValidOffSpec(name, r)
    return M.CleanText(name, 96) and name ~= "" and name == name:lower() and not name:match("^%s*$")
        and type(r) == "table" and M.Integer(r[1], 1, 2000000000) and M.Guid(r[2])
        and M.specs[r[3]] ~= nil and M.Integer(r[4], 0, 3)
end
function M.OwnOffSpec(member, name, author, classID)
    return member and member.guid == author and member.name:lower() == name and member.classID == classID
end
function M.MergeOffSpec(db, name, r)
    if not M.ValidOffSpec(name, r) or not M.Newer(r, db.offSpecs[name]) then return false end
    if not db.offSpecs[name] then
        local count = 0; for _ in pairs(db.offSpecs) do count = count + 1 end
        if count >= 1000 then return false end
    end
    -- Self-reports advance only this character's revision, never the guild roster clock.
    db.offSpecs[name] = {unpack(r, 1, 4)}
    return true
end
function M.OffSpecMessage(guild, name, r) return table.concat({"d", guild, name, unpack(r, 1, 4)}, "|") end
function M.OffSpecDigest(db)
    local names, hash = {}, 5381
    for name in pairs(db.offSpecs) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local message = M.OffSpecMessage("", name, db.offSpecs[name])
        for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
    end
    return tostring(hash)
end
-- Twenty bounded name registers per team, independent of the player's current
-- position. Empty names are versioned removals; moving a player keeps assist.
function M.ValidTeamAssistant(key, r)
    return M.ValidKey(key) and key % 100 > 0 and M.ValidTeamLeader(math.floor(key / 100), r)
end
function M.MergeStone(db, key, r)
    if not M.ValidTeamAssistant(key,r) or not M.CleanText(r[4],96)
        or (r[3] == "") ~= (r[4] == "") or not M.Newer(r,db.stones[key]) then return false end
    db.stones[key] = {r[1], r[2], r[3], r[4]}
    db.clock = math.max(db.clock,r[1])
    return true
end
function M.StoneMessage(guild, id, r)
    return table.concat({"SS",guild,id,r[1],r[2],r[3],r[4]}, "|")
end
function M.StoneDigest(db)
    local hash = 5381
    for team = 1,M.TEAMS do
        for slot = 1,M.SLOTS do
            local id = team*100+slot
            local r = db.stones[id]
            if r then
                local s = M.StoneMessage("",id,r)
                for j = 1,#s do hash = (hash*33+s:byte(j)) % 2147483647 end
            end
        end
    end
    return tostring(hash)
end
function M.MergeTeamAssistant(db, key, r)
    if not M.ValidTeamAssistant(key, r) or not M.Newer(r, db.teamAssistants[key]) then return false end
    db.teamAssistants[key] = {unpack(r, 1, 3)}; db.clock = math.max(db.clock, r[1]); return true
end
function M.TeamAssistantMessage(guild, key, r) return table.concat({"a", guild, key, unpack(r, 1, 3)}, "|") end
function M.TeamAssistantDigest(db)
    local hash = 5381
    for team = 1, M.TEAMS do
        for bucket = 1, M.SLOTS do
            local key = team * 100 + bucket
            local r = db.teamAssistants[key]
            if r then
                local message = M.TeamAssistantMessage("", key, r)
                for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
            end
        end
    end
    return tostring(hash)
end
function M.ValidTeamLeader(team, r)
    return M.Integer(team, 1, M.TEAMS) and type(r) == "table" and M.Integer(r[1], 1, 2000000000)
        and M.Guid(r[2]) and M.CleanText(r[3], 96) and (r[3] == "" or not r[3]:match("^%s*$"))
end
function M.MergeTeamLeader(db, team, r)
    if not M.ValidTeamLeader(team, r) or not M.Newer(r, db.teamLeaders[team]) then return false end
    db.teamLeaders[team] = {unpack(r, 1, 3)}; db.clock = math.max(db.clock, r[1]); return true
end
function M.TeamLeaderMessage(guild, team, r) return table.concat({"G", guild, team, unpack(r, 1, 3)}, "|") end
function M.TeamLeaderDigest(db)
    local hash = 5381
    for team = 1, M.TEAMS do
        local r = db.teamLeaders[team]
        if r then
            local message = M.TeamLeaderMessage("", team, r)
            for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
        end
    end
    return tostring(hash)
end
M.weekdays = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"}
function M.ValidSchedule(team, r)
    return M.Integer(team, 1, M.TEAMS) and type(r) == "table" and M.Integer(r[1], 1, 2000000000)
        and M.Guid(r[2]) and M.Integer(r[3], 0, 127) and M.Integer(r[4], 0, 1439)
        and (r[3] ~= 0 or r[4] == 0)
end
function M.MergeSchedule(db, team, r)
    if not M.ValidSchedule(team, r) or not M.Newer(r, db.schedules[team]) then return false end
    db.schedules[team] = {unpack(r, 1, 4)}; db.clock = math.max(db.clock, r[1]); return true
end
function M.ScheduleMessage(guild, team, r) return table.concat({"S", guild, team, unpack(r, 1, 4)}, "|") end
function M.ScheduleDigest(db)
    local hash = 5381
    for team = 1, M.TEAMS do
        local r = db.schedules[team]
        if r then
            local message = M.ScheduleMessage("", team, r)
            for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
        end
    end
    return tostring(hash)
end
function M.ScheduleText(db, team)
    local r = db and db.schedules[team]
    if not r or r[3] == 0 then return "Raid time not set" end
    local days = {}
    for i, day in ipairs(M.weekdays) do if math.floor(r[3] / 2 ^ (i - 1)) % 2 == 1 then days[#days + 1] = day end end
    return (r[3] == 127 and "Daily" or table.concat(days, "/")) .. (" %02d:%02d CET"):format(math.floor(r[4] / 60), r[4] % 60)
end
function M.Guid(guid)
    return M.CleanText(guid, 48) and guid:match("^Player%-%w+%-%w+$") ~= nil
end
function M.ValidRole(guid, r)
    return M.Guid(guid) and type(r) == "table" and M.Integer(r[1], 1, 2000000000)
        and M.Guid(r[2]) and M.Integer(r[3], 0, 3)
end
function M.CanSetRole(member, guid)
    return member ~= nil and (member.rank <= M.EDIT_RANK or member.guid == guid)
end
function M.CanRelayRole(member, guid, r)
    return member ~= nil and (member.rank <= M.EDIT_RANK or (member.guid == guid and r[2] == member.guid))
end
function M.MergeRole(db, guid, r)
    if not M.ValidRole(guid, r) or not M.Newer(r, db.roles[guid]) then return false end
    if not db.roles[guid] then
        local count = 0
        for _ in pairs(db.roles) do count = count + 1 end
        if count >= 1000 then return false end
    end
    db.roles[guid] = {r[1], r[2], r[3]}
    return true
end
function M.RoleMessage(guild, guid, r)
    return table.concat({"L", guild, guid, r[1], r[2], r[3]}, "|")
end
function M.RoleDigest(db)
    local keys, hash = {}, 5381
    for guid in pairs(db.roles) do keys[#keys + 1] = guid end
    table.sort(keys)
    for _, guid in ipairs(keys) do
        local text = M.RoleMessage("", guid, db.roles[guid])
        for i = 1, #text do hash = (hash * 33 + text:byte(i)) % 2147483647 end
    end
    return tostring(hash)
end
M.professions = {
    {171, "Alchemy", "Trade_Alchemy"}, {164, "Blacksmithing", "Trade_BlackSmithing"},
    {333, "Enchanting", "Trade_Engraving"}, {202, "Engineering", "Trade_Engineering"},
    {182, "Herbalism", "Trade_Herbalism"}, {165, "Leatherworking", "Trade_LeatherWorking"},
    {186, "Mining", "Trade_Mining"}, {393, "Skinning", "INV_Misc_Pelt_Wolf_01"},
    {197, "Tailoring", "Trade_Tailoring"}, {185, "Cooking", "INV_Misc_Food_15"},
    {129, "First Aid", "Spell_Holy_SealOfSacrifice"}, {356, "Fishing", "Trade_Fishing"},
}
M.professionByID = {}
M.secondaryProfessions = {185, 129, 356}
for index, p in ipairs(M.professions) do
    M.professionByID[p[1]] = {name = p[2], icon = "Interface\\Icons\\" .. p[3], primary = index <= 9,
        gathering = p[1] == 182 or p[1] == 186 or p[1] == 393}
end
-- Display crafting before gathering, then alphabetically within each group.
-- Return source fields so the skill stays with its profession. Never rewrite a
-- shared record or allocate a reordered table just to render two icons.
function M.ProfessionOrder(r)
    local first = r and M.professionByID[r[3]]
    local second = r and M.professionByID[r[5]]
    if second and (not first or (first.gathering and not second.gathering)
        or (first.gathering == second.gathering and second.name < first.name)) then return 5, 3 end
    return 3, 5
end
function M.ValidProfession(guid, r)
    if not M.Guid(guid) or type(r) ~= "table" or not M.Integer(r[1], 1, 2000000000)
        or not M.Integer(r[2], 0, 4102444800) then return false end
    for i = 3, 5, 2 do
        local p = M.professionByID[r[i]]
        if r[i] ~= 0 and not (p and p.primary) then return false end
        if not M.Integer(r[i + 1], 0, 300) or (r[i] == 0 and r[i + 1] ~= 0) then return false end
    end
    return (r[3] == 0 or r[3] ~= r[5]) and M.Integer(r[7], 0, 300)
        and M.Integer(r[8], 0, 300) and M.Integer(r[9], 0, 300)
end
function M.MergeProfession(db, guid, r)
    if not M.ValidProfession(guid, r) then return false end
    local old = db.professions[guid]
    if old then
        if r[2] < old[2] or (r[2] == old[2] and r[1] < old[1]) then return false end
        if r[2] == old[2] and r[1] == old[1] then
            -- Equal-time concurrent edits converge without growing the compact
            -- nine-number record or changing the existing wire format.
            local newer = false
            for i = 3, 9 do
                if r[i] ~= old[i] then newer = r[i] > old[i]; break end
            end
            if not newer then return false end
        end
    end
    if not old then
        local count = 0; for _ in pairs(db.professions) do count = count + 1 end
        if count >= 1000 then return false end
    end
    db.professions[guid] = {unpack(r, 1, 9)}
    return true
end
function M.ProfessionMessage(guild, guid, r)
    return table.concat({"F", guild, guid, unpack(r, 1, 9)}, "|")
end
function M.ProfessionDigest(db)
    local keys, hash = {}, 5381
    for guid in pairs(db.professions) do keys[#keys + 1] = guid end
    table.sort(keys)
    for _, guid in ipairs(keys) do
        local text = M.ProfessionMessage("", guid, db.professions[guid])
        for i = 1, #text do hash = (hash * 33 + text:byte(i)) % 2147483647 end
    end
    return tostring(hash)
end
function M.ProfessionText(r)
    if not r then return "" end
    local parts = {}
    local first, second = M.ProfessionOrder(r)
    for pass = 1, 2 do
        local i = pass == 1 and first or second
        local p = M.professionByID[r[i]]
        if p then parts[#parts + 1] = p.name .. " " .. r[i + 1] end
    end
    for i, id in ipairs(M.secondaryProfessions) do
        if r[i + 6] > 0 then parts[#parts + 1] = M.professionByID[id].name .. " " .. r[i + 6] end
    end
    return table.concat(parts, ", ")
end
-- Fixed service indexes keep the ledger and packets small. -2 = unavailable,
-- -1 = unreadable, 0 = reported ready, positive = server-time expiry.
M.cooldownServices = {
    {name = "Arcanite Bar", profession = 171, skill = 275, spell = 17187, icon = "INV_Misc_StoneTablet_05"},
    {name = "Mooncloth", profession = 197, skill = 250, spell = 18560, icon = "INV_Fabric_MoonRag_01"},
    {name = "Cured Rugged Hide", profession = 165, skill = 250, item = 15846, spell = 19566, icon = "INV_Misc_Pelt_Bear_03"},
}
function M.ValidCooldown(guid, r)
    if not M.Guid(guid) or type(r) ~= "table" or not M.Integer(r[1], 1, 2000000000)
        or not M.Integer(r[2], 0, 4102444800) then return false end
    for i = 3, 5 do
        if not M.Integer(r[i], -2, 4102444800)
            or (r[i] > 0 and (r[i] < r[2] - 300 or r[i] > r[2] + 2678400)) then return false end
    end
    return true
end
function M.CanRelayCooldown(member, guid)
    return member ~= nil and (member.guid == guid or member.rank <= M.EDIT_RANK)
end
function M.MergeCooldown(db, guid, r, now)
    if not M.ValidCooldown(guid, r) or (now and r[2] > now + 300) then return false end
    local old = db.cooldowns[guid]
    if old then
        if r[2] < old[2] or (r[2] == old[2] and r[1] < old[1]) then return false end
        if r[2] == old[2] and r[1] == old[1] then
            local newer = false
            for i = 3, 5 do if r[i] ~= old[i] then newer = r[i] > old[i]; break end end
            if not newer then return false end
        end
    else
        local count = 0; for _ in pairs(db.cooldowns) do count = count + 1 end
        if count >= 1000 then return false end
    end
    db.cooldowns[guid] = {unpack(r, 1, 5)}
    return true
end
function M.CooldownMessage(guild, guid, r)
    return table.concat({"C", guild, guid, unpack(r, 1, 5)}, "|")
end
function M.CooldownDigest(db)
    local keys, hash = {}, 5381
    for guid in pairs(db.cooldowns) do keys[#keys + 1] = guid end
    table.sort(keys)
    for _, guid in ipairs(keys) do
        local message = M.CooldownMessage("", guid, db.cooldowns[guid])
        for i = 1, #message do hash = (hash * 33 + message:byte(i)) % 2147483647 end
    end
    return tostring(hash)
end
function M.CooldownState(r, index, now, online)
    local value = r and r[index + 2]
    if value == -2 then return "unavailable", 0 end
    if value == nil or value == -1 then return "unknown", 0 end
    local estimated = not online or now - r[2] > 7200 or r[2] > now + 300
    if value > now then return "waiting", value - now, estimated end
    return estimated and "estimated" or "ready", 0, estimated
end
function M.CooldownDuration(seconds)
    if seconds >= 86400 then return math.floor(seconds / 86400) .. "d " .. math.floor(seconds % 86400 / 3600) .. "h" end
    if seconds >= 3600 then return math.floor(seconds / 3600) .. "h " .. math.floor(seconds % 3600 / 60) .. "m" end
    if seconds >= 60 then return math.floor(seconds / 60) .. "m" end
    return "<1m"
end
function M.TeamTag(db, team)
    local fullName = M.TeamName(db, team)
    local name = fullName:match("^%s*(.-)%s*$")
    name = name:match("^[Tt][Ee][Aa][Mm]%s+(.+)") or name
    return (strupper or string.upper)(name:match("^([%z\1-\127\194-\244][\128-\191]*)") or tostring(team)), fullName
end
function M.Merge(db, key, record)
    if not M.ValidRecord(key, record) then return false end
    db.clock = math.max(db.clock, record[1])
    if not M.Newer(record, db.records[key]) then return false end
    db.records[key] = record
    return true
end
function M.Edit(db, author, key, name, classID, role, spec)
    local r = {db.clock + 1, author, name, classID, role, spec}
    if not M.ValidRecord(key, r) then return nil end
    M.Merge(db, key, r)
    return r
end
function M.TeamName(db, team)
    local r = db.records[team * 100]
    return r and r[3] or ("Team " .. team)
end
function M.RecordMessage(guild, key, r)
    return table.concat({"R", guild, key, r[1], r[2], r[3], r[4] or "", r[5] or "", r[6] or ""}, "|")
end
function M.Split(text)
    local result = {}
    for field in (text .. "|"):gmatch("(.-)|") do
        if #result >= 12 then return nil end
        result[#result + 1] = field
    end
    return result
end
local function rosterDigest(db, first, last)
    local hash = 5381
    local function add(text)
        for i = 1, #text do hash = (hash * 33 + text:byte(i)) % 2147483647 end
    end
    add("0::" .. M.EDIT_RANK) -- Same digest as the original default access.
    for team = 1, 4 do
        for slot = first, last do
            local key = M.SlotKey(team,slot)
            local r = db.records[key]
            if r then add(M.RecordMessage("", key, r)) end
        end
    end
    return tostring(hash)
end
-- Keep the active roster handshake compatible with clients without a bench.
function M.Digest(db) return rosterDigest(db, 0, M.SLOTS) end
function M.BenchDigest(db) return rosterDigest(db, M.SLOTS + 1, M.ROSTER_SLOTS) end
function M.Count(db, team, roleFor)
    local count, roles, seen, duplicates = 0, {0, 0, 0, 0, 0}, {}, 0
    for slot = 1, M.SLOTS do
        local r = db.records[team * 100 + slot]
        if r and r[3] ~= "" then
            count = count + 1
            local role = roleFor and roleFor(r[3]) or r[5]
            roles[role + 1] = roles[role + 1] + 1
            local nameKey = r[3]:lower()
            if seen[nameKey] then duplicates = duplicates + 1 end
            seen[nameKey] = true
        end
    end
    return count, roles, duplicates
end
