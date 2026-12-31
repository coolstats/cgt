local _, addon = ...
local C, M = addon.Core, addon.Model
local B = {fields = {"flask", "food", "elixir", "firewater", "weapon"}}
B.readyFields = {"flask", "food", "elixir", "firewater"}
function B.CheckFields(rows)
    return rows and rows.readyCheck and B.readyFields or B.fields
end
addon.Consumables = B
-- Successful use spell IDs only. Advice is independent of the usage grid
-- and does not infer a player's desired stats from their class or role.
local upgrades = {}
B.upgrades = upgrades
local function potionRanks(name, ids)
    local ranks = {"Minor ", "Lesser ", "", "Greater ", "Superior "}
    for i, id in ipairs(ids) do upgrades[id] = {ranks[i] .. name, "Major " .. name} end
end
potionRanks("Mana Potion", {437,438,2023,11903,17530})
potionRanks("Healing Potion", {439,440,441,2024,4042})
potionRanks("Frenzy Potion", {1251933,1251935,1251936,1251937,1251938})
potionRanks("Spellblasting Potion", {1251919,1251922,1251923,1251924,1251931})
potionRanks("Mender's Potion", {1251942,1251944,1251945,1251946,1251947})
for id, school in pairs({[7245]="Holy",[7242]="Shadow",[7239]="Frost",[7233]="Fire",[7254]="Nature"}) do
    local name = school .. " Protection Potion"
    upgrades[id] = {name, "Greater " .. name}
end
upgrades[6612] = {"Rage Potion", "Mighty Rage Potion"}
upgrades[6613] = {"Great Rage Potion", "Mighty Rage Potion"}
upgrades[4941] = {"Lesser Stoneshield Potion", "Greater Stoneshield Potion"}
upgrades[3160] = {"Elixir of Lesser Agility", "Elixir of the Mongoose"}
upgrades[11328] = {"Elixir of Agility", "Elixir of the Mongoose"}
upgrades[11334] = {"Elixir of Greater Agility", "Elixir of the Mongoose"}
upgrades[1250984] = {"Elixir of Strength", "Elixir of Greater Strength"}
upgrades[1250979] = {"Elixir of Greater Spirit", "Elixir of the Whale"}
upgrades[11390] = {"Arcane Elixir", "Greater Arcane Elixir"}
upgrades[24363] = {"Mageblood Elixir", "Greater Mageblood Elixir"}
upgrades[1250925] = {"Cleric's Elixir", "Greater Cleric's Elixir"}

local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function readable(t)
    return safe(t) and type(t) == "table" and (not canaccesstable or canaccesstable(t))
end
local function valid(n) return safe(n) and M.Integer(n, 1, 10000000) end

-- Forever shares Well Fed IDs between dishes. Compare the active stat bonus
-- with the level-45 cooking tier, never the default value of the base spell.
local scaled = {
    [1248406] = {20, "Stamina"}, [1248420] = {20, "Agility"}, [1248421] = {20, "Intellect"},
    [1248422] = {20, "Strength"}, [1249519] = {40, "Attack Power"}, [1249520] = {28, "Spell Damage"},
    [1249926] = {20, "Spirit"}, [1249927] = {44, "Healing Power"},
}
local fixed = {
    [15852] = "Dragonbreath Chili",
    [24799] = "+20 Strength", [25661] = "+25 Stamina",
    [1225778] = "Strength + Stamina", [1225779] = "Agility + Stamina",
    [1225780] = "Spell damage + healing + Stamina", [1225782] = "Mixed raid food",
}
local low = {
    [19705] = true, [19706] = true, [19708] = true, [19709] = true, [19710] = true,
    [19711] = true, [24870] = true, [1248688] = true, [1249521] = true, [1249907] = true,
    [1283082] = true, [1294007] = true,
}
local ungraded = {
    [18192] = true, [18194] = true, [22730] = true, [18125] = true, [18141] = true,
    [25694] = true, [25941] = true, [1249523] = true, [1302064] = true, [1319310] = true,
}
local function foodAmount(unit, aura)
    if readable(aura.points) and valid(aura.points[1]) then return aura.points[1] end
    local get = C_TooltipInfo and C_TooltipInfo.GetUnitBuffByAuraInstanceID
    if not get or not valid(aura.auraInstanceID) then return end
    local ok, info = pcall(get, unit, aura.auraInstanceID)
    if not ok or not readable(info) or not readable(info.lines) then return end
    local line = info.lines[2]
    if not readable(line) or not safe(line.leftText) or type(line.leftText) ~= "string" then return end
    -- Only a plain, single bonus on the effect line. Ignore XP percentages,
    -- time remaining, colour markup and multi-effect text.
    local text = line.leftText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if text:find("%%") or text:find("%d+%D+%d") or text:find(":") then return end
    return tonumber(text:match("%d+"))
end
local function food(unit, aura, wellFed)
    local id = aura.spellId
    if fixed[id] then return "present", fixed[id] end
    if low[id] then return "low", "Low tier or non-combat food" end
    if scaled[id] then
        local amount = foodAmount(unit, aura)
        if amount and amount > 0 and amount < 200 then
            local min, stat = unpack(scaled[id])
            return amount >= min and "present" or "low", ("+%d %s (target +%d)"):format(amount, stat, min)
        end
    end
    if scaled[id] or ungraded[id] or (wellFed and safe(aura.name) and aura.name == wellFed) then
        return "unknown", "Food active, tier unavailable (spell " .. id .. ")"
    end
end

-- Any raid-tier aura qualifies, including mixed physical and spell buffs.
local elixirs = {
    [17538] = true, [1250985] = true, [1250918] = true, [11405] = true,
    [1250986] = true, [17537] = true,
    [1250920] = true, [1250931] = true, [11348] = true,
    [1250926] = true, [1250979] = true,
    [1250948] = true, [1250932] = true,
    [1250940] = true, [1250941] = true, [1250981] = true,
    [17539] = true,
    [1250972] = true, [11474] = true, [26276] = true, [21920] = true, [1310077] = true,
}
-- Keep lower ranks visible without letting them satisfy the raid check.
local lowElixirs = {
    [3160] = true, [11328] = true, [11334] = true, -- Lesser, regular and Greater Agility
    [1250984] = true, [1250988] = true, -- Strength and Lesser Intellect
    [11390] = true, [1250925] = true, [24363] = true, -- Arcane, Cleric's and Mageblood
}
local function legacyEffect(id)
    return not lowElixirs[id] or id == 11390 or id == 1250925 or id == 24363
end
-- The profile determines whether to require Firewater.
local function profile(member)
    local known = member.guid and C:ResolveGuid(member.guid)
    local name = known and known.name or member.name
    local ok, _, _, class = pcall(UnitClass, member.unit)
    if not ok or not safe(class) or not M.specs[class] then class = known and known.classID end
    local role, spec = 0, 0
    if name and C.db then
        local planned, index = C:SpecFor(name)
        class = class or planned
        role = C:RoleFor(name)
        local report = C.db.profiles[name]
        if report and report[1] == class then
            spec = report[2]
            if role == 0 then role = report[3] end
        end
        if spec == 0 and planned == class then spec = index end
    end
    local assigned
    if UnitGroupRolesAssigned then
        local assignedOK, value = pcall(UnitGroupRolesAssigned, member.unit)
        if assignedOK and safe(value) then assigned = value end
    end
    if assigned == "TANK" then role = 1
    elseif assigned == "HEALER" then role = 2
    elseif assigned == "DAMAGER" then role = 3 end
    if role == 0 then role = M.DefaultRole(class, spec) end
    if role == 1 then return "tank", class end
    if role == 2 then return "heal", class end
    if class == 1 or class == 4 or (class == 2 and role >= 3)
        or ((class == 7 or class == 11) and spec == 2) then return "melee", class end
    if class == 3 then return "hunter", class end
    if class == 8 or class == 9 or (class == 5 and role >= 3)
        or ((class == 7 or class == 11) and spec == 1) then return "caster", class end
    return nil, class
end
function B.New(member)
    local p = profile(member)
    return {profile = p,
        flask = "unknown", food = "unknown", elixir = "unknown", weapon = "unknown",
        firewater = (not p or p == "melee" or p == "tank") and "unknown" or "skip"}
end
local flasks = {[17626] = true, [17627] = true, [17628] = true, [17629] = true,
    [1293740] = true, [1293741] = true, [1293742] = true, [1293743] = true}
-- Count effects on the wire. An item ID is used only for the icon and the
-- native tooltip. Less common effects join the grid on their first use.
local columns, categories = {}, {}
local function column(spell, item, name, color, extra)
    local index = #columns + 1
    columns[index] = {spell = spell, item = item, name = name, color = color, extra = extra}
    categories[spell] = index
    return index
end
-- Group only the displayed column. Each effect keeps its own count,
-- item link and spell identity in both the raid log and the pull reports.
local function group(name, color, variants)
    local index = column(variants[1][1], variants[1][2], name, color)
    columns[index].variants = variants
    for _, variant in ipairs(variants) do categories[variant[1]] = index end
end
local flask, elixir, foodColor, potion, coating = "c9a7ff", "71d1ff", "73dfab", "ffbc67", "e6deab"
column(17626, 13510, "Flask of the Titans", flask)
column(17627, 13511, "Flask of Distilled Wisdom", flask)
column(17628, 13512, "Flask of Supreme Power", flask)
group("Hyjal / BD and Chromatic Resistance", flask, {
    {1293740, 274273, "Flask of Natural Accuracy"},
    {1293741, 274274, "Flask of Natural Aggression"},
    {1293742, 274275, "Flask of Natural Precision"},
    {1293743, 274276, "Flask of Natural Swiftness"},
    {17629, 13513, "Flask of Chromatic Resistance"},
})
B.foodColumn = column(1248406, 8932, "Food buffs", foodColor)
for _, list in ipairs({scaled, fixed, low, ungraded}) do
    for id in pairs(list) do categories[id] = B.foodColumn end
end

column(17538, 13452, "Elixir of the Mongoose", elixir)
column(11405, 9206, "Elixir of Greater Strength", elixir)
column(1250986, 250351, "Elixir of the Grizzly", elixir)
column(1250918, 250328, "Elixir of Cunning", elixir)
column(1250920, 250329, "Elixir of the Phalanx", elixir)
column(1250940, 250337, "Elixir of the Owl", elixir)
group("Whale / Sages", elixir, {
    {1250981, 250348, "Elixir of the Whale"},
    {1250941, 250338, "Elixir of Sages"},
})
column(1250926, 250333, "Greater Cleric's Elixir", elixir)
column(1250948, 250341, "Greater Mageblood Elixir", elixir)
column(17539, 13454, "Greater Arcane Elixir", elixir)
column(1250972, 250343, "Elixir of Nature Power", elixir)
column(1310077, 21546, "Elixir of Holy Power", elixir, true)
column(11474, 9264, "Elixir of Shadow Power", elixir, true)
column(21920, 17708, "Elixir of Frost Power", elixir, true)
column(26276, nil, "Greater Firepower", elixir, true)
column(17537, 13453, "Elixir of Brute Force", elixir, true)
column(1250931, 250335, "Elixir of Greater Fortitude", elixir)
column(11348, 13445, "Elixir of Greater Defense", elixir, true)
column(1250925, 250332, "Cleric's Elixir", elixir, true)
column(1250932, 250336, "Elixir of Wicked Regeneration", elixir, true)
column(24363, 20007, "Mageblood Elixir", elixir, true)
column(11390, 9155, "Arcane Elixir", elixir, true)
categories[17205] = column(17038, 12820, "Winterfall Firewater", potion)
column(25804, 21151, "Rumsey Rum Black Label", foodColor)
B.lastAuraColumn = #columns

-- Jujus can target allies. Credit the caster, never the recipient.
column(16322, 12450, "Juju Flurry", elixir)
column(16329, 12460, "Juju Might", elixir)
local firstNew = column(16323, 12451, "Juju Power", elixir)
group("Other Jujus", elixir, {
    {16326, 12455, "Juju Ember"},
    {16325, 12457, "Juju Chill"},
    {16321, 12459, "Juju Escape"},
    {16327, 12458, "Juju Guile"},
})
column(11371, 9088, "Gift of Arthas", elixir)
group("Slaying potions", potion, {
    {1252559, 250955, "Potion of Beast Slaying"},
    {11406, 9224, "Potion of Demon Slaying"},
    {1252558, 250954, "Potion of Elemental Purging"},
})
group("Damage potions", potion, {
    {1252554, 250953, "Dragonfire Potion"},
    {1252525, 250951, "Caustic Smog Potion"},
    {1251986, 250950, "Potion of Venomous Blood"},
    {11350, 8956, "Oil of Immolation"},
})
-- Isolate these effects from counts understood by older raid leaders.
for i = firstNew, #columns do columns[i].reportBatch = 3 end

column(17531, 13444, "Major Mana Potion", "70baff")
column(17530, 13443, "Superior Mana Potion", "70baff", true)
column(27869, 20520, "Dark Rune", "c399ff")
column(16666, 12662, "Demonic Rune", "c399ff")
column(13241, 10646, "Goblin Sapper Charge", "ff994d")
group("Explosives / Crystal Charge", "ff994d", {
    {23063, 18641, "Dense Dynamite"},
    {15239, 11566, "Crystal Charge"},
    {19769, 15993, "Thorium Grenade"},
    {1317269, 284869, "Unsanctified Grenade"},
    {4068, 4390, "Iron Grenade"},
    {19784, 16005, "Dark Iron Bomb"},
    {19821, 16040, "Arcane Bomb"},
    {12543, 10562, "Hi-Explosive Bomb"},
    {12421, 10514, "Mithril Frag Bomb"},
    {5134, 4852, "Flash Bomb"},
    {4069, 4394, "Big Iron Bomb"},
    {4067, 4380, "Big Bronze Bomb"},
    {4066, 4374, "Small Bronze Bomb"},
    {4065, 4370, "Large Copper Bomb"},
    {4064, 4360, "Rough Copper Bomb"},
    {12419, 10507, "Solid Dynamite"},
    {4062, 4378, "Heavy Dynamite"},
    {4061, 4365, "Coarse Dynamite"},
    {4054, 4358, "Rough Dynamite"},
    {8331, 6714, "EZ-Thro Dynamite"},
    {23000, 18588, "EZ-Thro Dynamite II"},
    {1269155, 260792, "SAF-T Dynamite"},
    {1269161, 260793, "SAF-T Copper Bomb"},
    {1269192, 260795, "EZ-Thro Copper Bomb XL"},
    {1269216, 260797, "SAF-T Bronze Bomb"},
    {1269264, 260798, "SAF-T Jumbo Dynamite"},
    {1269270, 260803, "EZ-Thro Grenade"},
    {1269272, 260805, "SAF-T Bomb"},
    {1269278, 260809, "Tru-Trigger Frag Bomb"},
    {1269282, 260814, "SAF-T Clever Dynamite"},
    {1269330, 260816, "EZ-Thro Thorium Grenade"},
    {1269334, 260817, "EZ-Thro Dark Bomb"},
    {1269337, 260818, "EZ-Thro Mana Bomb"},
})
column(1251940, 250943, "Major Frenzy Potion", potion)
column(1251932, 250937, "Major Spellblasting Potion", potion)
column(1251948, 250949, "Major Mender's Potion", potion)
column(1251931, 250936, "Superior Spellblasting Potion", potion, true)
column(1251947, 250948, "Superior Mender's Potion", potion, true)
column(17528, 13442, "Mighty Rage Potion", potion)
group("Stoneshield potions", potion, {
    {17540, 13455, "Greater Stoneshield Potion"},
    {4941, 4623, "Lesser Stoneshield Potion"},
})
column(17546, 13458, "Greater Nature Protection Potion", potion)
group("Other Greater Protection Potions", potion, {
    {17543, 13457, "Greater Fire Protection Potion"},
    {17544, 13456, "Greater Frost Protection Potion"},
    {17545, 13460, "Greater Holy Protection Potion"},
    {17548, 13459, "Greater Shadow Protection Potion"},
    {17549, 13461, "Greater Arcane Protection Potion"},
})
column(22756, 18262, "Elemental Sharpening Stone", coating)
group("Weapon oils, sharpening stones and weightstones", coating, {
    {16138, 12404, "Dense Sharpening Stone"},
    {16622, 12643, "Dense Weightstone"},
    {25122, 20749, "Brilliant Wizard Oil"},
    {25123, 20748, "Brilliant Mana Oil"},
    {25121, 20750, "Wizard Oil"},
    {25120, 20747, "Lesser Mana Oil"},
    {25119, 20746, "Lesser Wizard Oil"},
    {25118, 20745, "Minor Mana Oil"},
    {25117, 20744, "Minor Wizard Oil"},
})
B.usageColumns, B.usageCategory = columns, categories
-- Temporary enchant ID -> application spell used by the existing raid protocol.
B.coatingSpells = {
    [2506] = 22756, [1643] = 16138, [1703] = 16622,
    [2623] = 25117, [2624] = 25118, [2625] = 25120, [2626] = 25119,
    [2627] = 25121, [2628] = 25122, [2629] = 25123,
}
B.coatingItems = {[22756] = 18262}
for _, v in ipairs(columns[categories[16138]].variants) do B.coatingItems[v[1]] = v[2] end
-- Earlier clients may include these alongside a valid raider's counts.
B.retiredUsage = {[17534]=true, [1244867]=true, [22729]=true, [11359]=true, [6615]=true, [24364]=true}
B.retiredUsage[1250985], B.retiredUsage[1250979] = true, true

function B.TimeLeft(left)
    local seconds = math.max(0, math.floor(left))
    return seconds < 60 and (seconds .. "s") or (math.floor(seconds / 60) .. "m")
end
local function knownEffect(id)
    return flasks[id] or id == 17038 or id == 17205 or id == 16329 or elixirs[id] or lowElixirs[id]
end
local function seconds(left)
    return left and math.min(86400, math.max(1, math.floor(left))) or 0
end
function B.Observe(r, aura, left, wellFed, unit)
    local id = aura.spellId
    if not knownEffect(id) then
        local state, info = food(unit, aura, wellFed)
        if state and (not r.foodInfo or state == "present" or (state == "unknown" and r.food == "low")) then
            r.food, r.foodInfo, r.foodLeft = state, info, left
        end
        return
    end
    if r.collect and (not r.legacy or legacyEffect(id)) then
        if r.collect < 10 then
            r.effects = (r.effects or "") .. "," .. id .. ":" .. seconds(left)
            r.collect = r.collect + 1
        else r.truncated = true end
    end
    local name = safe(aura.name) and M.CleanText(aura.name, 96) and aura.name or ("Spell " .. id)
    if flasks[id] then
        r.flask, r.flaskLeft, r.flaskInfo = "present", left, name
    elseif not elixirs[id] and not lowElixirs[id] then
        if r.firewater ~= "skip" then
            r.firewater, r.firewaterLeft, r.firewaterInfo = "present", left, name
        end
    else
        if lowElixirs[id] then
            r.lowElixir = true
        else
            r.elixir = "present"
            -- Show the first expiring match even when a second buff lasts longer.
            if left and (not r.elixirLeft or left < r.elixirLeft) then r.elixirLeft = left end
        end
        if not r.elixirInfo or #r.elixirInfo < 230 then
            local label = name
            if lowElixirs[id] then label = name .. " (low)"
            elseif left then label = name .. " " .. B.TimeLeft(left) end
            r.elixirInfo = r.elixirInfo and (r.elixirInfo .. ", " .. label) or label
        end
    end
end
function B.Finish(r, complete, wellFed)
    r.complete = complete and not r.truncated
    if r.complete then
        if r.flask == "unknown" then r.flask = "missing" end
        if not r.foodInfo and wellFed then r.food = "missing" end
        if r.elixir == "unknown" then r.elixir = r.lowElixir and "low" or "missing" end
        if r.profile and r.firewater == "unknown" then r.firewater = "missing" end
    elseif r.food == "low" then r.food = "unknown" end
    return r
end

-- Respond to updated leaders with only recognized consumable effects.
-- The receiving client grades the reported aura IDs.
local foodCodes = {present = "P", missing = "M", low = "L", unknown = "U"}
local foodStates = {P = "present", M = "missing", L = "low", U = "unknown"}
function B.Pack(r)
    local grade = foodCodes[r.food]
    if not r.complete and grade ~= "P" then grade = "U" end
    local prefix = (r.complete and "1" or "0") .. grade .. seconds(r.foodLeft)
    return prefix .. (r.effects or "")
end
function B.MergeReport(r, packet, spellName)
    local complete, grade, foodTime, effects = packet:match("^([01])([PMLU])(%d+)(.*)$")
    if not complete or not M.Integer(tonumber(foodTime), 0, 86400) then return false end
    local other = {profile = r.profile,
        flask = "unknown", elixir = "unknown", firewater = r.firewater == "skip" and "skip" or "unknown",
        food = foodStates[grade], foodLeft = tonumber(foodTime) > 0 and tonumber(foodTime) or nil}
    if complete == "0" and (grade == "M" or grade == "L") then return false end
    if grade == "P" or grade == "L" then
        other.foodInfo = grade == "P" and "Level 45+ equivalent" or "Below raid tier"
    end
    local count = 0
    while effects ~= "" do
        local id, duration, rest = effects:match("^,(%d+):(%d+)(.*)$")
        id, duration = tonumber(id), tonumber(duration)
        if count >= 10 or not knownEffect(id) or not M.Integer(duration, 0, 86400) then return false end
        B.Observe(other, {spellId = id, name = spellName(id)}, duration > 0 and duration or nil)
        count, effects = count + 1, rest
    end
    B.Finish(other, complete == "1", false)
    for _, key in ipairs(B.readyFields) do
        -- A positive reading wins over an apparent absence. Keep richer
        -- local detail when both clients can see the same category.
        local state = other[key]
        if (state == "present" and (r[key] ~= "present" or (not r[key .. "Left"] and other[key .. "Left"])))
            or (r[key] ~= "present" and (state == "low" or (state == "missing" and r[key] ~= "low"
                and (other[key .. "Info"] or (r[key] == "unknown" and not r[key .. "Info"]))))) then
            r[key], r[key .. "Info"], r[key .. "Left"] = state, other[key .. "Info"], other[key .. "Left"]
        end
    end
    r.reported = true
    if complete == "1" then r.reason = nil end
    return true
end

-- The Forever slot API reads only this character. Send just the two temporary
-- enchant IDs. -2 means no applicable off hand, -1 unreadable, 0 bare.
local coatings = {
    [13] = "Sharpening Stone", [14] = "Sharpening Stone", [40] = "Sharpening Stone",
    [483] = "Solid Sharpening Stone", [1643] = "Dense Sharpening Stone", [2506] = "Elemental Sharpening Stone",
    [19] = "Weightstone", [20] = "Weightstone", [21] = "Weightstone",
    [484] = "Solid Weightstone", [1703] = "Dense Weightstone",
    [25] = "Shadow Oil", [26] = "Frost Oil", [2623] = "Minor Wizard Oil",
    [2624] = "Minor Mana Oil", [2625] = "Lesser Mana Oil", [2626] = "Lesser Wizard Oil",
    [2627] = "Wizard Oil", [2628] = "Brilliant Wizard Oil", [2629] = "Brilliant Mana Oil",
}
local function hand(off)
    if not C_Item or not C_Item.GetWeaponEnchantInfo or not Enum or not Enum.WeaponSlot
        or not Enum.ItemEnchantType or not Enum.ItemEnchantType.Temporary then return -1 end
    local ok, item = pcall(GetInventoryItemID, "player", off and 17 or 16)
    if not ok or not safe(item) then return -1 end
    if not item then return off and -2 or 0 end
    if off then
        local success, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, item)
        if not success or not safe(class) or type(class) ~= "number" then return -1 end
        if class ~= 2 then return -2 end -- Shield or held-in-offhand item.
    end
    local slot = off and Enum.WeaponSlot.OffHand or Enum.WeaponSlot.MainHand
    local success, list = pcall(C_Item.GetWeaponEnchantInfo, slot)
    if not success or not readable(list) then return -1 end
    local id = 0
    for _, entry in ipairs(list) do
        if not readable(entry) or not safe(entry.enchantType) or not safe(entry.hasEnchant)
            or type(entry.enchantType) ~= "number" or type(entry.hasEnchant) ~= "boolean" then return -1 end
        if entry.hasEnchant and entry.enchantType == Enum.ItemEnchantType.Temporary then
            if not valid(entry.enchantID) then return -1 end
            id = entry.enchantID
            if coatings[id] then
                local left = entry.timeLeft
                return id, safe(left) and type(left) == "number" and left >= 0 and left or nil
            end
        end
    end
    return id
end
B.WeaponHand = hand
function B.OwnWeapons() return hand(false), (hand(true)) end
local function describe(id)
    return coatings[id] or (id == 0 and "Missing" or id == -1 and "Unknown" or ("Unverified enchant #" .. id))
end
function B.Weapons(r, main, off)
    if not M.Integer(main, -1, 10000000) or not M.Integer(off, -2, 10000000) then return false end
    r.weaponInfo = "Main: " .. describe(main) .. (off ~= -2 and (" / Off: " .. describe(off)) or "")
    if main == 0 or off == 0 then r.weapon = "missing"
    elseif coatings[main] and (off == -2 or coatings[off]) then r.weapon = "present"
    else r.weapon = "unknown" end
    return true
end
function B.State(r, key)
    local state, left = r[key], r[key .. "Left"]
    if state == "present" and left and left < 300 then return "warning" end
    return state
end
function B.Summary(rows, expected)
    local totals = {ready = 0, attention = 0, unknown = math.max(0, expected - #rows), expiring = 0}
    local fields = B.CheckFields(rows)
    for _, key in ipairs(fields) do totals[key] = 0 end
    for _, r in ipairs(rows) do
        local bad, unknown = false, false
        for _, key in ipairs(fields) do
            local state = B.State(r, key)
            if state == "missing" or state == "low" then
                totals[key], bad = totals[key] + 1, true
            elseif state == "warning" then
                totals.expiring, bad = totals.expiring + 1, true
            elseif state == "unknown" or (key == "flask" and not r.flaskLeft) then unknown = true end
        end
        if bad then totals.attention = totals.attention + 1
        elseif unknown then totals.unknown = totals.unknown + 1
        else totals.ready = totals.ready + 1 end
    end
    return totals
end
