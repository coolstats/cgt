local _, addon = ...
local M = {}
addon.Model = M
M.SLOTS, M.GROUPS, M.TEAMS = 20, 4, 4
M.EDIT_RANK = 1
M.PREFIX = "ForeverTeams2"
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
    if not valid or type(r) ~= "table" or not M.Integer(r[1], 1, 2000000000)
        or not M.CleanText(r[2], 48) or not r[2]:match("^Player%-%w+%-%w+$") then return false end
    if key % 100 == 0 then return M.CleanText(r[3], 32) and #r[3] > 0 end
    if not M.CleanText(r[3], 96) then return false end
    if r[3] == "" then return r[4] == 0 and r[5] == 0 and r[6] == 0 end
    return M.specs[r[4]] ~= nil and M.Integer(r[5], 0, 4) and M.Integer(r[6], 0, 3)
end
function M.Newer(a, b)
    return not b or a[1] > b[1] or (a[1] == b[1] and a[2] > b[2])
end
function M.New()
    return {clock = 0, records = {}, profiles = {}, roles = {}, professions = {}, policy = {0, "", 1}}
end
function M.Load(db)
    if type(db) ~= "table" then return M.New() end
    local clean = M.New()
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
    return clean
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
function M.TeamTag(db, team)
    local name = M.TeamName(db, team):match("^%s*(.-)%s*$")
    name = name:match("^[Tt][Ee][Aa][Mm]%s+(.+)") or name
    return "T" .. (name:match("^([%z\1-\127\194-\244][\128-\191]*)") or tostring(team)):upper()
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
function M.Digest(db)
    local hash = 5381
    local function add(text)
        for i = 1, #text do hash = (hash * 33 + text:byte(i)) % 2147483647 end
    end
    add("0::" .. M.EDIT_RANK) -- Same digest as the original default access.
    for team = 1, 4 do
        for slot = 0, M.SLOTS do
            local key = team * 100 + slot
            local r = db.records[key]
            if r then add(M.RecordMessage("", key, r)) end
        end
    end
    return tostring(hash)
end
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
