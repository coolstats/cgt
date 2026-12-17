local addon, checks = {}, 0
local function check(ok, why) checks = checks + 1; assert(ok, why) end
local now, grouped = 1800000000, true
function CreateFrame()
    return {RegisterEvent = function() end, SetScript = function(self, _, fn) self.callback = fn end}
end
function IsInRaid() return grouped end
function IsInGroup() return grouped end
local secret = {}
function issecretvalue(v) return rawequal(v, secret) end
addon.Core = {WallTime = function() return now end, Canonical = function(_, name) return name:find("-", 1, true) and name or name .. "-Realm" end}
function GetInstanceInfo() return "Onyxia's Lair" end
function UnitFullName() return "Master", "Realm" end
function UnitName() return "Onyxia" end
local source = "Creature-0-1-2-3-10184-00000001"
function UnitGUID() return source end
LOOT_ITEM = "%1$s receives loot: %2$s."
LOOT_ITEM_MULTIPLE = "%1$s receives loot: %2$s x%3$d."
LOOT_ITEM_SELF = "Vous recevez du butin : %s."
LOOT_ITEM_SELF_MULTIPLE = "Vous recevez du butin : %s x%d."
local a = "|cffa335ee|Hitem:17064::::::::60:::::::::|h[Shard of the Scale]|h|r"
local b = "|cff0070dd|Hitem:12345::::::::60:::::::::|h[Blue item]|h|r"
local green = "|cff1eff00|Hitem:12346::::::::60:::::::::|h[Green item]|h|r"
local slots = {{a, 1}, {b, 2}}
function GetNumLootItems() return #slots end
function GetLootSlotLink(index) return slots[index][1] end
function GetLootSourceInfo(index) return source, slots[index][2] end
addon.RaidLeader = {Members = function() return {{name = "Master-Realm"}, {name = "Officer-Realm"}} end}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/RaidLoot.lua"))("ForeverRaidTeams", addon)
local L = addon.RaidLoot
local function event(name, ...) L.events.callback(L.events, name, ...) end
event("PLAYER_LOGIN"); local rows = L:Data().loot
check(ForeverRaidTeamsDB.schema == 1 and type(ForeverRaidTeamsDB.guilds) == "table", "the local recorder preserves the existing saved-variable root layout")
event("LOOT_OPENED")
check(#rows == 2 and rows[1][3] == "" and rows[1][5] == "Onyxia" and rows[2][4] == 2, "observed drops have known source evidence and remain unassigned")
event("LOOT_OPENED")
check(#rows == 2, "reopening a corpse does not duplicate its loot")
now = now + 120
event("ENCOUNTER_END", 1084, "Onyxia", 9, 20, 1)
L:Chat("Master receives loot: " .. a .. ".", 1)
check(#rows == 2 and rows[1][3] == "Master-Realm" and rows[1][8] == 3, "a localized positional receipt confirms a pending drop's recipient")
event("ENCOUNTER_LOOT_RECEIVED", 1084, 17064, a, 1, "Master", "WARRIOR")
check(#rows == 2 and rows[1][8] == 7, "chat and encounter receipts deduplicate even when the drop was observed minutes earlier")
L:Chat("Master receives loot: " .. a .. ".", 1)
check(#rows == 2, "a repeated chat line ID is ignored")
L:Chat("Officer receives loot: " .. b .. ".", 2)
check(#rows == 3 and rows[2][3] == "" and rows[2][4] == 1 and rows[3][3] == "Officer-Realm", "partial stack receipts leave the remaining dropped quantity unassigned")
now = now + 1
L:Chat("Officer receives loot: " .. b .. ".", 3)
check(#rows == 3 and rows[2][3] == "Officer-Realm", "two identical same-source receipts remain two legitimate copies")
event("ENCOUNTER_LOOT_RECEIVED", 1084, 12345, b, 1, "Officer", "PALADIN")
event("ENCOUNTER_LOOT_RECEIVED", 1084, 12345, b, 1, "Officer", "PALADIN")
check(#rows == 3 and rows[2][8] == 7 and rows[3][8] == 6, "two encounter echoes pair once with each corresponding receipt")
event("LOOT_OPENED")
check(#rows == 3, "confirmed items are not reintroduced as unassigned on a stale loot-window snapshot")
L:Chat("Outsider receives loot: " .. a .. ".", 4)
check(#rows == 3, "formatted loot messages do not record players outside the current group")
L:Chat("Master receives loot: " .. green .. ".", 5)
check(#rows == 3, "the lightweight history skips uncommon and lower quality items")
grouped = false
event("LOOT_OPENED"); event("ENCOUNTER_LOOT_RECEIVED", 1084, 17064, a, 1, "Master", "WARRIOR")
check(#rows == 3, "solo events do not populate the group loot log")
grouped = true
L:Chat(secret, secret); event("ENCOUNTER_LOOT_RECEIVED", secret, 17064, secret, secret, secret, secret)
check(#rows == 3 and not L.Item(secret) and not L.Item("|Hplayer:Someone|h[Fake]|h"), "secret event fields and non-item hyperlinks cannot enter the log")
now = now + 10
L:Chat("Vous recevez du butin : " .. b .. " x3.", 6)
check(rows[#rows][3] == "Master-Realm" and rows[#rows][4] == 3, "self-loot and quantity parsing use the client's own localized formats")
local saved = ForeverRaidTeamsDB
L.data, L.root = nil, nil
local reloaded = L:Data().loot
check(#reloaded == 4 and reloaded ~= rows and reloaded[1] ~= rows[1] and ForeverRaidTeamsDB == saved, "validated loot records survive a reload without sharing temporary record tables")
for i = 1, 600 do L:Add({now + i, a, "Master-Realm", 1, "Onyxia", "Onyxia's Lair", "", 2, 4}) end
check(#L:Data().loot == 500 and L:Data().loot[1][1] == now + 101, "saved history evicts the oldest entries at its strict 500-record bound")
L:Clear()
check(#L:Data().loot == 0 and not L.lines, "explicit clear removes local history and temporary receipt identities")
event("PLAYER_LEAVING_WORLD")
check(not L.encounter and not L.lines, "zoning releases temporary encounter and receipt state")
print(("PASS local group loot recorder: %d checks"):format(checks))
