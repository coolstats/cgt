local ctx = ...
date = date or os.date
UISpecialFrames = {}
local C, M, UI, S, R, cf = ctx.C, ctx.M, ctx.UI, ctx.addon.Schedule, ctx.addon.RaidLeader, ctx.cf
local checks = 0
local function check(ok, why) checks = checks + 1; assert(ok, why) end
cf:Show(); UI.tab:Click()
local owner, raider = C.me, C:Resolve("Raider")
UI.scheduleButton:Click()
check(S.frame:IsVisible() and S.frame.time:GetText() == "20:00", "clock opens a raid-time editor with a useful default")
local changed = C.Changed
C.Changed = function() error("schedule updates must leave native roster and guild rank state alone") end
S.frame.days[1]:SetChecked(true); S.frame.days[3]:SetChecked(true); S.frame.time:SetText("20:30"); S.frame.save:Click()
C.Changed = changed
check(C.db.schedules[1][3] == 5 and C.db.schedules[1][4] == 1230 and not S.team,
    "officers can save multiple raid days with an exact CET start time")
check(UI.teamButtons[1].schedule:GetText() == "Mon/Wed 20:30 CET", "each team tab shows its own named schedule")
UI.scheduleButton:Click(); S.frame.time:SetText("24:00"); S.frame.save:Click()
check(S.frame:IsVisible() and C.db.schedules[1][4] == 1230, "invalid times cannot replace a saved schedule")
UI.teamButtons[2]:Click()
check(not S.team and not S.frame:IsShown() and S.frame.time:GetText() == "", "team switches discard schedule drafts and input focus")
UI.scheduleButton:Click(); S.frame.days[2]:SetChecked(true); S.frame.time:SetText("18:00")
C.me = raider; S.frame.save:Click()
check(not C.db.schedules[2] and not S.team, "losing officer permission closes the editor without saving")
C.me = owner; UI.teamButtons[1]:Click(); UI.scheduleButton:Click(); S.frame.clear:Click()
check(C.db.schedules[1][3] == 0 and M.ScheduleText(C.db, 1) == "Raid time not set", "clearing a schedule saves a synchronized tombstone")
UI.scheduleButton:Click(); cf:Hide()
check(not S.team and not S.frame:IsVisible(), "closing the guild UI releases schedule draft state")
cf:Show(); UI.tab:Click()
assert(C:SaveSlot(1, 1, "Master", 1, 1, 2))
assert(C:SaveSlot(1, 2, "Officer", 2, 2, 1))
assert(C:SaveSlot(1, 3, "Guest Friend-Other", 4, 3, 2, true))
UI:Edit(1)
local crown = UI.inspector.crown
local crownLines, addCrownLine = {}, GameTooltip.AddLine
GameTooltip.AddLine = function(_, line) crownLines[#crownLines + 1] = line end
crown.scripts.OnEnter(); GameTooltip.AddLine = addCrownLine
check(crownLines[1] == "Raid Leader" and not crownLines[2]:find("Master", 1, true), "leader tooltip describes the action without repeating the player's name")
check(not crown.selected and crown.icon:GetTexture():find("AssistantIcon", 1, true), "an unselected player has an empty native crown")
crown:Click()
check(crown.selected and C:TeamLeader(1) == "Master-Realm" and UI.rows[1].crown:IsShown()
    and crown.icon:GetTexture():find("LeaderIcon", 1, true), "officer clicks assign the crown to the selected player")
UI:Edit(2); crown:Click()
check(C:TeamLeader(1) == "Officer-Realm" and not UI.rows[1].crown:IsShown() and UI.rows[2].crown:IsShown(),
    "choosing another player replaces the team's single leader")
assert(C:MoveSlot(1, 2, 8))
check(C:TeamLeader(1) == "Officer-Realm" and UI.rows[8].crown:IsShown() and not UI.rows[2].crown:IsShown(), "the crown follows the player across groups")
assert(C:SaveSlot(1, 8, "Officer", 2, 2, 2))
check(C:TeamLeader(1) == "Officer-Realm", "editing a leader's role/spec retains their designation")
UI:Edit(8); crown:Click()
check(not C:TeamLeader(1) and not crown.selected and C.db.teamLeaders[1][3] == "", "clicking the selected crown publishes a clear tombstone")
UI:Edit(3); crown:Click()
check(C:TeamLeader(1) == "Guest Friend-Other", "officers can designate an external player already assigned to the team")
assert(C:SaveSlot(2, 1, "Master", 1, 1, 2)); assert(C:SetTeamLeader(2, "Master"))
local leaderBefore = C.db.teamLeaders[1]
C.me = raider; UI:Refresh(); crown.scripts.OnClick()
check(not crown:IsEnabled() and C.db.teamLeaders[1] == leaderBefore and not C:SetTeamLeader(1, "Master"),
    "ordinary members cannot toggle crowns through the UI or the core setter")
C.me = owner
assert(C:RemoveSlot(1, 3)); assert(C:SaveSlot(1, 3, "Guest Friend-Other", 4, 3, 2, true))
check(not C:TeamLeader(1), "removing and readding a player cannot resurrect their cleared crown")
assert(C:SetTeamLeader(1, "Officer")); assert(C:SaveSlot(1, 8, "Master", 1, 1, 2))
check(not C:TeamLeader(1), "replacing the leader's assignment clears their crown")
assert(C:SetTeamLeader(1, "Master"))
local beforeLimit, beforeLeaderLimit = C.db.clock, C.db.teamLeaders[1]
local _, currentLeaderSlot = C:TeamLeader(1)
C.db.clock = 1999999999
check(not C:RemoveSlot(1, currentLeaderSlot) and C.db.teamLeaders[1] == beforeLeaderLimit
    and C:TeamLeader(1) == "Master-Realm", "revision exhaustion refuses leader removal before partially clearing slots or crowns")
C.db.clock = beforeLimit
assert(C:SetTeamLeader(1, "Master")); assert(C:ClearTeam(1))
check(not C:TeamLeader(1) and C:TeamLeader(2) == "Master-Realm", "clearing one roster clears only its leader designation")
check(not C:SetTeamLeader(0, "Master") and not C:SetTeamLeader(1, "-") and not C:SetTeamLeader(1, "Missing"),
    "invalid teams and players outside the selected roster cannot be designated")
assert(C:SaveSlot(1, 1, "Master", 1, 1, 2)); assert(C:SaveSlot(1, 2, "Officer", 2, 2, 1))
UI:Edit(1)
local assist = UI.inspector.assist
check(not assist.selected and assist:IsEnabled(), "selected players expose an unassigned assistant toggle")
assist:Click(); UI:Edit(2); assist:Click()
check(C:TeamAssistant(1, "Master") and C:TeamAssistant(1, "Officer") and assist.selected
    and UI.rows[1].crown:IsShown() and UI.rows[2].crown:IsShown(), "multiple assistant badges show immediately after officer clicks")
check(assist.point[1] == "TOP" and assist.point[2] == crown and assist.point[3] == "BOTTOM"
    and UI.rows[2].crown:GetTexture() == "Interface\\GroupFrame\\UI-Group-AssistantIcon",
    "blue assist control sits beneath the crown while rows use Blizzard's silver outline assistant badge")
assert(C:MoveSlot(1, 2, 8)); assert(C:SaveSlot(1, 8, "Officer", 2, 2, 2))
check(C:TeamAssistant(1, "Officer") and UI.rows[8].crown:IsShown() and not UI.rows[2].crown:IsShown(), "assist follows player moves and spec changes")
UI:Edit(8); assist:Click()
check(not C:TeamAssistant(1, "Officer") and not assist.selected, "toggling assist off clears the saved designation")
assist:Click(); C.me = raider; UI:Refresh(); assist.scripts.OnClick()
check(not assist:IsEnabled() and C:TeamAssistant(1, "Officer") and not C:SetTeamAssistant(1, "Officer", false), "members can see assistants but cannot edit anyone's assignment")
C.me = owner
local assistantLimit = C.db.clock
C.db.clock = 1999999999
check(not C:RemoveSlot(1, 8) and C:TeamAssistant(1, "Officer"), "removal reserves space for the assistant tombstone before changing the roster")
C.db.clock = assistantLimit
assert(C:RemoveSlot(1, 8)); assert(C:SaveSlot(1, 8, "Officer", 2, 2, 2))
check(not C:TeamAssistant(1, "Officer"), "removing and readding a player cannot resurrect their assist")
assert(C:SetTeamAssistant(1, "Officer", true)); assert(C:SaveSlot(1, 8, "Guest Friend-Other", 4, 3, 2, true))
check(not C:TeamAssistant(1, "Officer") and not C:TeamAssistant(1, "Guest Friend-Other"), "replacing an assignment clears assist without passing it to the replacement")
assert(C:SetTeamAssistant(2, "Master", true)); assert(C:ClearTeam(1))
check(not C:TeamAssistant(1, "Master") and C:TeamAssistant(2, "Master"), "clearing a roster clears only that team's assistant designations")
local clearCount = 0
for bucket = 1, M.SLOTS do if C.db.teamAssistants[100 + bucket][3] == "" then clearCount = clearCount + 1 end end
check(clearCount == 20, "Clear roster tombstones all twenty assistant registers to prevent stale cache resurrection")
cf:Hide()

local units = {
    {name = "Master", realm = "Realm", guid = owner.guid, online = true, visible = true},
    {name = "Officer", realm = "Realm", guid = "Player-1-00000002", online = true, visible = true},
    {name = "Guest Friend", realm = "Other", guid = "Player-2-00000009", online = true, visible = false},
    {name = "Raider", realm = "Realm", guid = raider.guid, online = false, visible = true},
}
local combat, canLead, restricted, ready, pull, raid = false, true, false, 0, nil, true
local function unit(token)
    local party = tonumber(token:match("party(%d+)"))
    return token == "player" and units[1] or units[party and party + 1 or tonumber(token:match("raid(%d+)"))]
end
function IsInRaid() return raid end
function GetNumGroupMembers() return #units end
function UnitGUID(token) local u = unit(token); return u and u.guid end
function UnitFullName(token) local u = unit(token); if u then return u.name, u.realm end end
function UnitIsConnected(token) local u = unit(token); return u and u.online end
function UnitIsVisible(token) local u = unit(token); return u and u.visible end
function UnitIsGroupLeader(token) return canLead and (token == "player" or token == "raid1") end
function UnitIsGroupAssistant(token) return token == "raid2" end
function InCombatLockdown() return combat end
C_ChatInfo.InChatMessagingLockdown = function() return restricted end
C_PartyInfo.DoReadyCheck = function() ready = ready + 1 end
C_PartyInfo.DoCountdown = function(seconds) pull = seconds; return true end
function GetInventoryItemID() return nil end
local secret = {}
function issecretvalue(value) return rawequal(value, secret) end
function canaccesstable(value) return not issecretvalue(value) end
local auras = {raid1 = {}, raid2 = {}, raid3 = {}, raid4 = {}}
C_Spell = {GetSpellName = function(id) return (id == 1248406 or id == 19705) and "Localized Well Fed" or nil end}
C_UnitAuras = {GetAuraDataByIndex = function(token, index)
    if auras[token] == "error" then error("restricted") end
    return auras[token][index]
end}
C_Secrets = {ShouldAurasBeSecret = function() return restricted end}
local chat, packets, lastSent, reportChannel = {}, {}, nil, "RAID"
C_ChatInfo.SendChatMessage = function(line, channel)
    check(#line <= 240 and channel == reportChannel, "reports fit the correct group chat packets")
    check(not lastSent or GetTime() - lastSent >= 0.79, "multi-line reports are paced")
    lastSent = GetTime(); chat[#chat + 1] = line
end
C_ChatInfo.SendAddonMessage = function(prefix, message, channel, target)
    packets[#packets + 1] = {prefix, message, channel, target}; return true
end
R:Open(); R.ready:Click(); R.pull:Click()
local automatic = R.checkRun
R.events.scripts.OnEvent(nil, "READY_CHECK", "Master-Realm")
check(automatic and automatic.public and R.checkRun == automatic, "the native echo does not duplicate the ready check report")
check(ready == 1 and pull == 10, "real button actions invoke Blizzard ready check and 10-second countdown")
cf:Show(); UI.tab:Click(); UI.leaderTools:Click(); cf:Hide()
check(R.frame:IsVisible() and R.frame:GetParent() == UIParent, "the remote remains independently visible after closing the guild window")
local count = #ctx.frames
for i = 1, 10 do R:Close(); R:Open() end
check(#ctx.frames == count, "the floating remote reuses its buttons and result rows")

local B = ctx.addon.Consumables
function UnitClass(token)
    local u = unit(token)
    return "Class", "CLASS", u and u.class or 1
end
local offID, mainEnchants, offEnchants = nil, {}, {}
Enum.WeaponSlot = {MainHand = 0, OffHand = 1}
Enum.ItemEnchantType = {Permanent = 1, Temporary = 2, Imbue = 3}
local oldInventory = GetInventoryItemID
function GetInventoryItemID(token, slot)
    if token == "player" and slot == 16 then return 101 end
    if token == "player" and slot == 17 then return offID end
    return oldInventory(token, slot)
end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, id == 202 and 2 or 4 end
C_Item.GetWeaponEnchantInfo = function(slot) return slot == 0 and mainEnchants or offEnchants end
mainEnchants = {{hasEnchant = true, enchantType = 1, enchantID = 1643}, {hasEnchant = true, enchantType = 3, enchantID = 2628}}
local gear = {}
B.Weapons(gear, B.OwnWeapons())
check(gear.weapon == "missing", "permanent enchants and class imbues are not stone or oil evidence")
mainEnchants[3] = {hasEnchant = true, enchantType = 2, enchantID = 1643}
offID = 202
B.Weapons(gear, B.OwnWeapons())
check(gear.weapon == "missing" and gear.weaponInfo:find("Off: Missing"), "dual wield requires both weapons coated")
offEnchants = {{hasEnchant = true, enchantType = 2, enchantID = 2628}}
B.Weapons(gear, B.OwnWeapons())
check(gear.weapon == "present" and gear.weaponInfo:find("Wizard Oil"), "oil and sharpening stones are identified per hand")
offEnchants[1].enchantID = secret
B.Weapons(gear, B.OwnWeapons())
check(gear.weapon == "unknown", "restricted enchant IDs remain unverified")
offID = 203
B.Weapons(gear, B.OwnWeapons())
check(gear.weapon == "present" and not gear.weaponInfo:find("Off:"), "a shield does not require coating")
offID = nil
auras.raid1 = {{spellId = 17626, name = "Flask", expirationTime = GetTime() + 299},
    {spellId = 1248422, points = {20}, name = "Localized Well Fed", expirationTime = GetTime() + 800},
    {spellId = 17538, name = "Mongoose"}, {spellId = 17038, name = "Winterfall Firewater"}}
auras.raid2 = {}
local buffPackets = #packets
R.buffs:Click()
local request = R.checkRun
check(#packets == buffPackets + 1 and packets[#packets][2] == "W|" .. request.nonce and request.public,
    "one request for coatings and self-reported buffs")
check(R.frame.columns[6]:GetText() == "Weapon" and R.frame.columns[3]:GetText() == "Food 45+"
    and R.overview:IsShown() and R.overview:GetParent() == R.frame, "five consumable columns fit under inline totals")
local master, officer = R.results[2], R.results[3]
check(master.elixir == "present" and master.firewater == "present" and master.weapon == "present"
    and master.food == "present" and B.State(master, "flask") == "warning", "warrior covers all five checks with flask expiry warning")
check(officer.flask == "missing" and officer.food == "missing" and officer.elixir == "missing"
    and officer.firewater == "missing" and officer.weapon == "unknown", "visible missing buffs are separate from unreadable coatings")
local function reply(nonce, guid, main, off, sender)
    R:Receive("CGTRaid1", table.concat({"w", nonce, guid, main, off}, "|"), "WHISPER", sender)
end
reply("stale", units[2].guid, 2628, -2, "Officer-Realm")
reply(request.nonce, units[2].guid, 2628, -2, "Guest Friend-Other")
reply(request.nonce, units[2].guid, -2, -2, "Officer-Realm")
check(officer.weapon == "unknown" and request.pending == 2, "stale, invalid and mismatched reports rejected")
reply(request.nonce, units[2].guid, 2628, -2, "Officer-Realm")
reply(request.nonce, units[2].guid, 0, -2, "Officer-Realm")
check(officer.weapon == "present" and request.pending == 1, "only the first valid sender reply counts")
ctx.advance(12)
local posted = table.concat(chat, "\n")
check(not R.checkRun and not R.checkTimer and R.results[1].weapon == "unknown"
    and posted:find("Master (flask <5m)", 1, true) and posted:find("Officer (flask, food, elixir, Firewater)", 1, true)
    and posted:find("Unverified: Guest Friend, Raider", 1, true), "automatic names separate expiry, missing and unverified")
check(R.overview.title:GetText() == "Consumables overview" and R.overview.cards[1].stats:GetText():find("ReadyCheck-NotReady", 1, true)
    and R.overview.cards[1].stats:GetText():find("ReadyCheck-Ready", 1, true), "local overview shows checks and crosses")
check(R.results[1].flask == "unknown" and R.results[4].food == "unknown", "offline and out-of-range auras remain unknown")
R.rows[2].scripts.OnEnter(); R.rows[2].scripts.OnLeave()
local packetCount = #packets
R:Receive("CGTRaid1", "W|one", "RAID", "Guest Friend-Other")
check(#packets == packetCount, "ordinary players cannot request coatings")
R:Receive("CGTRaid1", "W|one", "RAID", "Officer-Realm")
R:Receive("CGTRaid1", "W|two", "RAID", "Officer-Realm")
check(#packets == packetCount + 1 and packets[#packets][2] == "w|one|" .. owner.guid .. "|1643|-2" and packets[#packets][3] == "WHISPER",
    "an assistant gets a private rate-limited coating reply")
local firstResults, equipped = R.results, GetInventoryItemID
GetInventoryItemID = oldInventory
R.buffs:Click()
check(R.results ~= firstResults and R.results[2].weapon == "missing", "repeat checks detect an unequipped weapon immediately")
GetInventoryItemID = equipped
local replaced = R.checkRun
R.buffs:Click()
reply(replaced.nonce, units[2].guid, 2628, -2, "Officer-Realm")
check(R.results[2].weapon == "present" and R.results[3].weapon == "unknown", "latest check wins without accepting old replies")
ctx.advance(4)
auras.raid1[1].expirationTime = GetTime() + 300
check(R:Buffs({unit = "raid1", online = true}).flaskLeft == 300, "exactly five minutes is not in the under-five warning bucket")
auras.raid1[1].expirationTime = secret
check(R:Buffs({unit = "raid1", online = true}).flask == "present"
    and not R:Buffs({unit = "raid1", online = true}).flaskLeft, "secret durations retain known presence with an unknown expiry")
auras.raid2 = {{spellId = secret, name = secret}}
check(R:Buffs({unit = "raid2", online = true}).flask == "unknown", "unreadable aura identities cannot become false missing reports")
auras.raid2 = {{spellId = secret}, {spellId = 17626, name = secret}, {spellId = 24799, name = "Well Fed"}}
local partial = R:Buffs({unit = "raid2", online = true})
check(partial.flask == "present" and partial.food == "present" and partial.elixir == "unknown",
    "hidden aura identities do not hide later readable IDs or imply missing buffs")
C_Secrets.ShouldUnitAuraIndexBeSecret = function(_, i) return i == 1 end
check(R:Buffs({unit = "raid2", online = true}).food == "present", "restricted indices do not hide the remaining buffs")
C_Secrets.ShouldUnitAuraIndexBeSecret = nil
auras.raid2 = "error"
check(R:Buffs({unit = "raid2", online = true}).food == "unknown", "an API failure cannot claim food is missing")
restricted = true
check(R:Buffs({unit = "raid1", online = true}).flask == "unknown", "restricted auras are not inspected")
restricted = false
units[3].visible = true
auras.raid3 = {{spellId = 17626, name = "Flask", expirationTime = GetTime() + 600}, {spellId = 24799, name = "Well Fed", expirationTime = GetTime() + 900}}
local noAddonPackets = #packets
local noAddonResult = R:Buffs({unit = "raid3", online = true})
check(not C:Resolve("Guest Friend-Other") and noAddonResult.flask == "present" and noAddonResult.food == "present"
    and math.abs(noAddonResult.flaskLeft - 600) < 0.01 and #packets == noAddonPackets,
    "a visible guest without any guild profile or addon reply has flask, food and expiry read directly")
units[3].visible = false; auras.raid3 = {}
auras.raid2 = {}
for i = 1, 128 do auras.raid2[i] = {spellId = 9999, name = "Other buff"} end
check(R:Buffs({unit = "raid2", online = true}).flask == "unknown", "hitting the bounded aura scan limit cannot claim absence")

local function scan(class, role, buffs)
    units[2].class = class
    UnitGroupRolesAssigned = function() return role end
    auras.raid2 = buffs
    return R:Buffs({unit = "raid2", online = true})
end
for id, target in pairs({[1248420] = 20, [1249519] = 40, [1249520] = 28, [1249927] = 44}) do
    local dish = {spellId = id, name = "Localized Well Fed", points = {target - 1}}
    check(scan(8, "DAMAGER", {dish}).food == "low", "weaker food is below the level-45 strength threshold")
    dish.points[1] = target
    check(scan(8, "DAMAGER", {dish}).food == "present", "exact level-45 strength qualifies")
    dish.points[1] = secret
    check(scan(8, "DAMAGER", {dish}).food == "unknown", "hidden food strength cannot pass as raid food")
end
local dish = {spellId = 1248422, name = "Localized Well Fed", auraInstanceID = 33}
local bonus = "Your Strength is increased by 20."
C_TooltipInfo = {GetUnitBuffByAuraInstanceID = function(token, id)
    assert(token == "raid2" and id == 33)
    return {lines = {{}, {leftText = bonus}, {leftText = "15 minutes remaining"}}}
end}
check(scan(4, "DAMAGER", {dish}).food == "present", "readable food tooltip supplements missing points")
bonus = secret
check(scan(4, "DAMAGER", {dish}).food == "unknown", "secret tooltip lines remain unreadable")
bonus = "5% experience"
check(scan(4, "DAMAGER", {dish}).food == "unknown", "XP percentages are not buff amounts")
check(scan(4, "DAMAGER", {{spellId = 99999, name = "Localized Well Fed"}}).food == "unknown", "unmapped Well Fed is ungraded")
check(scan(4, "DAMAGER", {{spellId = 19705, name = "Localized Well Fed"}}).food == "low", "low-level food gets a distinct warning")
local function buff(id) return {spellId = id, name = "Buff " .. id, expirationTime = GetTime() + 1800} end
local mage = scan(8, "DAMAGER", {buff(17538), buff(17038)})
check(mage.profile == "caster" and mage.elixir == "missing" and mage.firewater == "skip", "Mongoose cannot satisfy a mage")
check(scan(8, "DAMAGER", {buff(17539)}).elixir == "present", "Greater Arcane qualifies for a mage")
for _, role in ipairs({"DAMAGER", "TANK"}) do
    local paladin = scan(2, role, {buff(17539)})
    check(paladin.elixir == "present" and paladin.expected:find("Greater Arcane", 1, true)
        and paladin.firewater == "missing", "spell power counts for melee and tank paladins independently of Firewater")
    local both = scan(2, role, {buff(17538), buff(11390), buff(1310077), buff(17038)})
    check(both.elixir == "present" and both.firewater == "present" and both.elixirInfo:find("17538")
        and both.elixirInfo:find("11390") and both.elixirInfo:find("1310077") and not both.elixirInfo:find("other"),
        "physical, Arcane and Holy Power can all qualify on the same paladin")
    check(scan(2, role, {buff(17538)}).elixir == "present", "spell power remains optional")
end
check(scan(1, "TANK", {buff(17539)}).elixir == "missing", "warrior tanks still need a qualifying physical or defensive elixir")
check(scan(2, "HEALER", {buff(1250926)}).elixir == "present", "healing paladins retain healer eligibility")
check(scan(2, "DAMAGER", {buff(11474)}).elixir == "missing", "unrelated spell schools do not qualify for paladins")
local shortArcane = buff(17539)
shortArcane.expirationTime = GetTime() + 120
local mixed = scan(2, "TANK", {shortArcane, buff(17538)})
check(B.State(mixed, "elixir") == "warning" and mixed.elixirInfo:find("17539 2m") and mixed.elixirInfo:find("17538 30m"),
    "a long physical buff cannot hide an expiring spell buff")
units[2].class = 7
UnitGroupRolesAssigned = function() return "DAMAGER" end
local shamanName = "Hybrid-Realm"
C.db.profiles[shamanName] = {7, 2, 3, 0}
auras.raid2 = {buff(17539), buff(1250972), buff(17538)}
local enhancement = R:Buffs({name = shamanName, unit = "raid2", online = true})
check(enhancement.profile == "melee" and enhancement.elixir == "present" and not enhancement.elixirInfo:find("other"),
    "Enhancement shamans can combine physical, Arcane and Nature elixirs")
C.db.profiles[shamanName] = nil
check(scan(3, "DAMAGER", {buff(1250918)}).elixir == "present", "Cunning qualifies for hunters")
check(scan(1, "TANK", {buff(1250920)}).elixir == "present", "Phalanx qualifies for tanks")
check(scan(5, "HEALER", {buff(1250926)}).elixir == "present", "Greater Cleric's qualifies for healers")
check(scan(7, "DAMAGER", {buff(17538)}).elixir == "unknown", "an ambiguous hybrid remains ungraded")
local fighter = scan(1, "DAMAGER", {buff(1293742), buff(1250986), buff(24799)})
check(fighter.elixir == "present" and fighter.firewater == "missing", "Grizzly alone does not satisfy the AP check")
B.Weapons(fighter, 1643, -2)
check(B.Summary({fighter}, 1).attention == 1, "missing AP counts once")
fighter = scan(1, "DAMAGER", {buff(1293742), buff(1250985), buff(24799), buff(16329)})
check(B.Summary({fighter}, 1).unknown == 1, "unverified weapons prevent a false ready")
B.Weapons(fighter, 1703, -2)
check(B.Summary({fighter}, 1).ready == 1, "Ferocity, Juju Might and weightstone qualify")
units[2].class, UnitGroupRolesAssigned = nil, nil

local packetCount = #packets
R:Receive("CGTRaid1", "N|old-request", "RAID", "Officer-Realm")
check(not R.necks and not R.CheckNecks and #packets == packetCount, "retired necklace requests are ignored")
R:Receive(secret, secret, secret, secret)
auras.player = {buff(17538), buff(17038), buff(17626), buff(24799), buff(99999)}
ctx.advance(16)
R:Receive("CGTRaid1", "W|B1:test", "RAID", "Officer-Realm")
local reply = packets[#packets]
check(#packets == packetCount + 1 and reply[3] == "WHISPER" and reply[4] == "Officer-Realm"
    and #reply[2] <= 255 and not reply[2]:find("99999") and reply[2]:find("17538"), "only consumables are returned privately")
local data = M.Split(reply[2])[6]
auras.raid2 = {buff(17538), buff(17038), buff(17626), buff(24799)}
R.buffs:Click()
local run = R.checkRun
local function reportFrom(index, payload)
    local u = units[index]
    R:Receive("CGTRaid1", table.concat({"w", run.nonce, u.guid, 1643, -2, payload}, "|"), "WHISPER", u.name .. "-" .. u.realm)
end
reportFrom(3, "1P1600,99999:500")
check(not R.results[1].reported and R.results[1].weapon == "unknown", "malformed reports cannot partially update a player")
reportFrom(3, data)
check(R.results[1].reported and not R.results[1].reason and R.results[1].food == "present" and R.results[1].elixir == "present"
    and R.results[1].flask == "present" and R.results[1].firewater == "present", "a remote guest can fill unreadable buffs")
local beforeChat = #chat
ctx.advance(0.06)
check(R.checkRun and not R.paintTimer and R.rows[1].buff.reported, "a partial reply repaints while another client is pending")
ctx.advance(1.25)
check(not R.checkRun and #chat > beforeChat, "public check starts reporting within 1.3 seconds")
ctx.advance(10)
local named = table.concat(chat, "\n", beforeChat + 1)
check(named:find("Consumes ready: Guest Friend", 1, true) and named:find("Buffs OK (weapon unverified): Officer", 1, true)
    and named:find("Unverified: Master, Raider", 1, true), "unknown flask expiry and offline players stay unverified")
ctx.advance(16)
R.private:Click()
local silent = #chat
ctx.advance(10)
check(#chat == silent and not R.checkRun, "private check never posts names or totals")
ctx.advance(16)
R.buffs:Click()
local previousChat = #chat
units[4] = nil; R:RefreshControls(); ctx.advance(9)
check(not R.checkRun and #chat == previousChat, "changing raid membership cancels pending reports instead of announcing stale results")
do
    local U = ctx.addon.RaidUsage
    local function event(...) U.events.scripts.OnEvent(nil, ...) end
    local function receive(text, sender, channel) R:Receive("CGTRaid1", text, channel or "WHISPER", sender or "Officer-Realm") end
    local before = #chat
    R:Close()
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Officer-Realm")
    check(not R.checkRun, "another initiator cannot make the assistant spam chat")
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Master")
    ctx.advance(8)
    check(#chat > before and not R.checkRun and not R.results, "native ready check posts even with the remote closed")
    local oldIcon = C_Item.GetItemIconByID
    C_Item.GetItemIconByID = function(item) return item + 50000 end
    local function slot(spell)
        for i, t in ipairs(R.frame.itemTips) do
            if t.id == B.usageCategory[spell] then return i end
        end
    end
    local function header(spell) return R.frame.itemTips[slot(spell)] end
    R:Open()
    local originalWidth = R.frame:GetWidth()
    R.frame.tabs.usage:Click(); R.frame.session:Click()
    check(header(24799).icon:GetTexture() == 58932 and header(27869).icon:GetTexture() == 70520,
        "cheese and Dark Rune always have columns, without spell lookup")
    check(R.frame:GetWidth() > originalWidth and not header(17537), "usage expands independently and omits unused secondary items")
    C_Item.GetItemIconByID = oldIcon
    check(R.view == "usage" and U.active and #U.rows == 3 and not R.buffs:IsShown()
        and packets[#packets][2] == "U|" .. U.id, "start creates one row per member and a group request")
    local officer = U.byGuid[units[2].guid]
    local prefix = "u|" .. U.id .. "|" .. officer.guid .. "|"
    local totalChat = #chat
    event("UNIT_AURA", "raid2"); ctx.advance(0.4)
    check(U.total == 0 and not next(officer.counts), "existing effects are baseline only")
    auras.raid2[#auras.raid2+1] = {spellId = 17537, expirationTime = GetTime() + 200}
    event("UNIT_AURA", "raid2"); event("UNIT_AURA", "raid2"); ctx.advance(0.4)
    check(U.total == 1 and officer.totals[B.usageCategory[17537]] == 1 and header(17537), "coalesced new buffs get their own column")
    auras.raid2[#auras.raid2].expirationTime = GetTime() + 300
    event("UNIT_AURA", "raid2"); ctx.advance(0.4)
    check(U.total == 2, "a genuine renewal is counted")
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "cast1", 17531)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "cast1", 17531)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", secret, 17531)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "cast2", secret)
    event("UNIT_SPELLCAST_SUCCEEDED", secret, "cast2", 17531)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "cast2", 99999)
    check(U.total == 3 and officer.totals[B.usageCategory[17531]] == 1, "duplicate, unrelated and hidden casts ignored")
    receive(prefix .. "17531:3", "Guest Friend-Other")
    receive(prefix .. "17531:3,123:2")
    receive(prefix .. "17531:3", nil, "RAID")
    receive(prefix .. "17531:10000")
    check(U.total == 3 and not officer.peer, "invalid and mismatched totals rejected atomically")
    receive(prefix .. "17531:2,17537:2")
    receive(prefix .. "17531:2,17537:2")
    receive(prefix .. "17531:1")
    ctx.advance(0.2)
    check(U.total == 4 and officer.peer and R.rows[3].first:GetText():find("4|r", 1, true), "local and remote counts merge once")
    local f = R.frame
    check(f.gridSize > 25 and not f.prev and not f.nextPage and not f.paging, "granular one-page grid")
    check(slot(17626) == 1 and slot(17627) == 2 and slot(17628) == 3 and slot(1293740) == 4 and slot(24799) == 5,
        "three main flasks, shared specialty flasks, then food")
    for _, spell in ipairs({1293741,1293742,1293743,17629}) do
        check(slot(spell) == 4, "no separate Chromatic Resistance or natural flask columns")
    end
    for _, spell in ipairs({16622,25122,25123,25121,25120,25119,25118,25117}) do
        check(header(spell) == header(16138) and header(spell) ~= header(22756), "coatings share a column except Elemental")
    end
    local expected = {[1293740]=274273,[17626]=13510,[17627]=13511,[17628]=13512,[1250985]=250350,[1250986]=250351,
        [17537]=13453,[16138]=12404,[22756]=18262,[17038]=12820,[25804]=21151,[16329]=12460,[16322]=12450,
        [17540]=13455,[17546]=13458,[17548]=13459,[17549]=13461,
        [1251940]=250943,[1251932]=250937,[1251948]=250949,[27869]=20520,[13241]=10646}
    local item, oldTooltip, oldCursor = nil, GameTooltip.SetItemByID, GetCursorPosition
    GameTooltip.SetItemByID = function(_, id) item = id end
    for spell, id in pairs(expected) do
        item = nil
        local tip = header(spell)
        tip.scripts.OnEnter()
        check(tip:IsShown() and item == id, "native item tooltip matches " .. spell)
        tip.scripts.OnLeave()
    end
    check(header(17038) == header(17205) and header(24799) == header(1248420), "food and Firewater retain their shared columns")
    local oldItem, cached, pending = Item, C_Item.IsItemDataCachedByID
    C_Item.IsItemDataCachedByID = function(_, _) return false end
    Item = {CreateFromItemID = function() return {ContinueOnItemLoad = function(_, fn) pending = fn end} end}
    header(17537).scripts.OnEnter()
    local firstItem = pending
    header(17537).scripts.OnLeave()
    header(17531).scripts.OnEnter()
    firstItem()
    check(item == 13444, "late cache completion never replaces another item's tooltip")
    item = nil; pending()
    check(item == 13444, "uncached item refreshes under the cursor")
    header(17531).scripts.OnLeave()
    Item, C_Item.IsItemDataCachedByID = oldItem, cached
    f.body.GetLeft = function() return 0 end
    GetCursorPosition = function() return (f.gridLeft + (slot(17537) - 0.5) * f.gridStep) * f:GetEffectiveScale() end
    R.rows[3].scripts.OnEnter()
    check(item == 13453, "hovering the player cell shows the actual elixir")
    GetCursorPosition = function() return 5 end
    R.rows[3].scripts.OnUpdate(R.rows[3]); R.rows[3].scripts.OnLeave()
    check(not R.rows[3].scripts.OnUpdate, "hover tracking stops when the mouse leaves")
    GameTooltip.SetItemByID, GetCursorPosition = oldTooltip, oldCursor
    f.mode:Click()
    check(slot(17537) == 1 and slot(17531) == 2 and not f.itemTips[3]:IsShown()
        and R.rows[3].cells[1]:GetText():find("2|r", 1, true), "used filter keeps cells under matching icons")
    f.mode:Click()
    for _, width in ipairs({440,900,560}) do
        f:SetSize(width,600); R:Layout(); R:RefreshRows()
        check(f.gridLeft >= 142 and f.gridStep >= 21 and f.gridLeft + f.gridSize * f.gridStep <= f:GetWidth() - 48, "responsive item grid fits")
    end
    check(#UISpecialFrames == 1 and UISpecialFrames[1] == "CoolGuildToolsRaidCommand", "registered once for native Escape")
    _G[UISpecialFrames[1]]:Hide()
    check(not f:IsShown() and U.active, "Escape hides the frame without ending the raid")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "stone", 16138)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid1", "stone", 16138)
    check(U.active and U.total == 5, "recording survives closing and deduplicates unit aliases")
    units[4] = {name = "New", realm = "Realm", guid = raider.guid, online = true, visible = true}
    event("GROUP_ROSTER_UPDATE"); ctx.advance(0.5)
    check(U.byGuid[raider.guid] and #U.rows == 4, "new members join the session")
    units[4] = nil; event("GROUP_ROSTER_UPDATE"); ctx.advance(0.5)
    check(not U.byGuid[raider.guid].member, "departed rows remain in history")
    R:Open(); check(R.frame:GetWidth() == originalWidth, "closing the wider grid restores Checks width")
    R:SetView("usage"); R.frame.session:Click()
    receive(prefix .. "17531:5")
    check(not U.active and U.total == 5 and not next(U.events.events) and #chat == totalChat, "stop freezes private log and drops event subscriptions")
    local id = units[2].guid .. ":100:2"
    receive("U|" .. units[3].guid .. ":100:2", "Guest Friend-Other", "RAID")
    check(not next(U.events.events), "ordinary members cannot request a log")
    receive("U|" .. id, nil, "RAID")
    combat = true
    local previous = #packets
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "a", 1251940)
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "b", 17531)
    ctx.advance(1)
    check(#packets > previous and packets[#packets][2] == "u|" .. id .. "|" .. owner.guid .. "|1251940:1",
        "combat alone permits private usage totals")
    restricted = true; previous = #packets
    event("PLAYER_REGEN_ENABLED"); ctx.advance(1)
    check(#packets == previous, "chat lockdown prevents private usage totals")
    restricted = false
    combat = false; event("PLAYER_REGEN_ENABLED"); ctx.advance(1)
    check(packets[#packets][2] == "u|" .. id .. "|" .. owner.guid .. "|1251940:1" and packets[#packets][4] == "Officer-Realm",
        "client sends only own cumulative totals privately after combat")
    receive("X|" .. id, nil, "RAID")
    check(not next(U.events.events) and U.total == 5, "responding never replaces the local log")
    receive("U|" .. id, nil, "RAID"); ctx.advance(181)
    check(not next(U.events.events), "responders expire after missed stop")
    f.session:Click()
    event("ENCOUNTER_START", 321, "Aura boss", 1, 20)
    local p = U.pull
    combat = true; ctx.advance(2)
    auras.raid2[#auras.raid2+1] = {spellId = 1250985, expirationTime = GetTime() + 200, duration = 200}
    auras.raid2[#auras.raid2+1] = {spellId = 1250986, expirationTime = GetTime() + 200, duration = secret}
    event("UNIT_AURA", "raid2"); ctx.advance(4)
    event("ENCOUNTER_END", 321, "Aura boss", 1, 20, 1)
    combat = false; event("PLAYER_REGEN_ENABLED"); ctx.advance(1)
    check(p.total == 1 and p.items[1250985] == 1 and U.total == 2, "only reliably timed buffs count towards a pull after combat")
    f.session:Click(); f.session:Click()
    local headerPacket = "u|" .. U.id .. "|" .. units[2].guid .. "|"
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "before", 17531)
    event("ENCOUNTER_START", secret, secret)
    event("ENCOUNTER_START", 123, "First boss", 1, 20)
    event("ENCOUNTER_START", 123, "First boss", 1, 20)
    local p1 = U.pull
    check(#U.pulls == 1 and p1.total == 0 and U.total == 1, "prepull uses stay in whole raid")
    combat = true
    event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "during", 17531)
    ctx.advance(12)
    event("ENCOUNTER_END", 234, "Wrong boss", 1, 20, 1)
    check(U.pull == p1 and p1.total == 1, "only matching encounter can end a pull")
    event("ENCOUNTER_END", 123, "First boss", 1, 20, 0)
    combat = false
    event("PLAYER_REGEN_ENABLED"); ctx.advance(1)
    event("ENCOUNTER_START", 123, "First boss", 1, 20)
    local p2 = U.pull
    receive(headerPacket .. "17531:3")
    receive(headerPacket .. "17531:2|123:" .. (p1.stamp + 1))
    receive(headerPacket .. "17531:2|123:" .. p1.stamp)
    receive(headerPacket .. "17531:99|124:" .. p1.stamp)
    receive(headerPacket .. "17531:99|123:" .. (p1.stamp - 10))
    check(p1.total == 2 and p1.result == "Wipe" and p2.total == 0 and U.total == 3, "late, duplicate and invalid pull reports are isolated")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "stone", 16138)
    event("ENCOUNTER_END", 123, "First boss", 1, 20, 1)
    check(p2.attempt == 2 and p2.result == "Kill" and p2.total == 1, "repeat attempt keeps its own result")
    f.pullMenu:GenerateMenu()
    check(#f.pullMenu.options == 3 and f.pullMenu.options[2].text:find("Kill"), "newest pull first")
    f.pullMenu.options[3].callback(); f.mode:Click()
    check(U.selected == p1 and not f.itemTips[2]:IsShown() and slot(17531) == 1
        and R.rows[3].cells[1]:GetText():find("2|r", 1, true), "selected pull filters both headers and counts")
    f.pullMenu.options[1].callback()
    check(not U.selected and slot(16138) == 2 and not f.itemTips[3]:IsShown() and U.total == 4, "whole raid restored")
    f.mode:Click()
    event("ENCOUNTER_START", 888, "Test", 1, 20)
    local testPull = U.pull
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "rune", 27869)
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "heal", 17534)
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "heal2", 1244867)
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "world", 22888)
    receive(headerPacket .. "17534:3,17038:1,17205:2,1248420:1,24799:2|888:" .. testPull.stamp)
    ctx.advance(0.2)
    check(testPull.total == 7 and U.total == 11 and header(17038).count == 3 and header(1248420).count == 3
        and header(27869).count == 1, "combined raid totals ignore healing potions and world buffs, count runes and accept mixed older packets")
    receive(headerPacket .. "1293740:1,1293741:2,1250985:2,1250986:1,16138:1,22756:2|888:" .. testPull.stamp)
    f.pullMenu:GenerateMenu(); f.pullMenu.options[2].callback()
    check(U.selected == testPull and R.rows[3].cells[slot(17038)]:GetText():find("3|r", 1, true)
        and R.rows[3].cells[slot(24799)]:GetText():find("3|r", 1, true) and R.rows[2].cells[slot(27869)]:GetText():find("1|r", 1, true),
        "Firewater, food and rune totals match each pull")
    check(header(1293740).count == 3 and header(1250985).count == 2
        and header(1250986).count == 1 and header(16138).count == 1 and header(22756).count == 2, "grouped flasks and separate Elemental totals")
    receive(headerPacket .. "17629:1,16622:1,25122:4,17540:1,4941:2|888:" .. testPull.stamp)
    ctx.advance(0.2)
    check(header(1293740).count == 4 and header(16138).count == 6 and header(22756).count == 2 and header(17540).count == 3,
        "shared columns add different items once per pull")
    local lines, oldLine = {}, GameTooltip.AddLine
    GameTooltip.SetItemByID = function(_, id) item = id end
    GameTooltip.AddLine = function(_, line) lines[line] = true end
    header(1293740).scripts.OnEnter(); header(1293740).scripts.OnLeave()
    check(item == 274274 and lines["1 x Flask of Chromatic Resistance"] and lines["2 x Flask of Natural Aggression"],
        "combined flask tooltip links the most used item and lists each variant")
    header(16138).scripts.OnEnter(); header(16138).scripts.OnLeave()
    check(item == 20749 and lines["4 x Brilliant Wizard Oil"] and lines["1 x Dense Weightstone"], "coating tooltip retains item detail")
    GameTooltip.SetItemByID, GameTooltip.AddLine = oldTooltip, oldLine
    local observed, oldSpellTip = nil, GameTooltip.SetSpellByID
    GameTooltip.SetSpellByID = function(_, spell) observed = spell end
    header(24799).scripts.OnEnter(); header(24799).scripts.OnLeave()
    check(observed == 24799, "food uses a real observed buff instead of the cheese's use effect")
    GameTooltip.SetSpellByID = oldSpellTip
    event("ENCOUNTER_END", 888, "Test", 1, 20, 1)
    f.pullMenu.options[1].callback()
    check(header(16138).count == 7 and header(1293740).count == 4, "whole-raid totals include other attempts")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "flurry", 16322)
    for _, id in ipairs({17540,17546,17548,17549}) do event("UNIT_SPELLCAST_SUCCEEDED", "player", "potion" .. id, id) end
    for _, id in ipairs({16322,16329,25804}) do
        auras.raid2[#auras.raid2+1] = {spellId = id, expirationTime = GetTime() + 60}
    end
    event("UNIT_AURA", "raid2"); ctx.advance(0.4)
    check(header(16322).count == 1 and U.byGuid[owner.guid].counts[16322] == 1 and not U.byGuid[officer.guid].counts[16322],
        "Juju Flurry counts the caster once even if targeted at another raider")
    check(header(16329).count == 1 and header(25804).count == 1 and header(17540).count == 4
        and header(17546).count == 1 and header(17548).count == 1 and header(17549).count == 1, "rum, Juju and requested potions are tracked")
    f.session:Click()
    receive("U|" .. id, nil, "RAID")
    event("ENCOUNTER_START", 321, "Second boss", 1, 20)
    local stamp = C:CooldownTime()
    combat = true
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "inside", 17531)
    event("ENCOUNTER_END", 321, "Second boss", 1, 20, 0)
    ctx.advance(1); combat = false; event("PLAYER_REGEN_ENABLED")
    check(packets[#packets][2] == "u|" .. id .. "|" .. owner.guid .. "|17531:1|321:" .. stamp, "post-combat whispers tag the right attempt")
    receive("X|" .. id, nil, "RAID")
    R:SetView("checks")
    check(not f.itemTips[1]:IsShown() and not f.itemTips[1].line:IsShown() and not R.rows[1].cells[6]:IsShown(), "usage columns cleared on tab switch")
end
canLead = false; R:RefreshControls(); R.ready:Click(); R.pull:Click()
check(ready == 1 and pull == 10 and not R.ready:IsEnabled(), "loss of leadership disables controls and blocks actions")
canLead = true; combat = true; R:RefreshControls()
check(not R.buffs:IsEnabled() and not R.chatTimer and not R.checkTimer, "combat cancels pending report work and disables prep scans")
combat = false; R:RefreshControls()
check(R.buffs:IsEnabled(), "controls recover after restrictions end")
local originalUnits = units
units = {}
for i = 1, 40 do
    units[i] = {name = "Very Long Raiding Character " .. i .. " " .. string.rep("x", 20), realm = "Realm",
        guid = ("Player-1-%08d"):format(i), online = true, visible = true}
    auras["raid" .. i] = {}
end
ctx.advance(16); local beforeForty = #chat; R.buffs:Click(); ctx.advance(61)
check(#R.results == 40 and R.frame.scroll.max == 40 - R.visible and not R.chatTimer,
    "a full 40-player raid renders through the fixed row pool")
check(#chat > beforeForty and table.concat(chat, "\n", beforeForty + 1):find(units[40].name, 1, true), "long-name reports include every player")
units[2].name, units[2].realm = units[1].name, "Other"
local identities = R:Members()
check(identities[1].display:find("-Other", 1, true) or identities[1].display:find("-Realm", 1, true),
    "same-name characters from different realms retain their realm in reports")
units = originalUnits
raid, reportChannel = false, "PARTY"
local party = R:Members()
check(#party == #units and party.channel == "PARTY" and party[1].guid ~= party[2].guid,
    "party enumeration includes the player once and each party unit once")
auras.player, auras.party1, auras.party2 = {}, {}, {}
local partyLines = #chat
ctx.advance(16); R.buffs:Click(); ctx.advance(10)
check(#chat > partyLines and not R.chat and R.message:find("party", 1, true), "party reports go to party chat")
do
    local U, f = ctx.addon.RaidUsage, R.frame
    local function event(...) U.events.scripts.OnEvent(nil, ...) end
    local oldGroup, oldCategory, oldLeader = IsInGroup, LE_PARTY_CATEGORY_INSTANCE, UnitIsGroupLeader
    local instance = false
    LE_PARTY_CATEGORY_INSTANCE = 2
    IsInGroup = function(category) return category ~= 2 or instance end
    UnitIsGroupLeader = function(token, category)
        if instance and category ~= 2 then return false end
        return canLead and (token == "player" or token == "raid1") or not canLead and token == "party1"
    end
    units = {originalUnits[1], originalUnits[2]}
    R:Close(); SlashCmdList.CGTPARTY()
    check(R.view == "usage" and not U.active and f.tabs.usage.caption:GetText() == "Party usage"
        and f.session.caption:GetText() == "Start log", "party shortcut opens directly without starting a log")
    f.session:Click()
    check(U.active and #U.rows == 2 and U.members.channel == "PARTY" and packets[#packets][3] == "PARTY"
        and packets[#packets][2] == "U|" .. U.id, "two-player parties start a private log")
    local logID = U.id
    units[3] = originalUnits[3]
    for i = 4, 5 do
        units[i] = {name = "Guest " .. i, realm = "Realm", guid = "Player-1-0000000" .. i, online = true, visible = true}
        auras["party" .. (i - 1)] = {}
    end
    event("GROUP_ROSTER_UPDATE"); ctx.advance(0.5)
    check(#U.rows == 5 and U.byGuid[units[5].guid].member.unit == "party4", "party expands to all five members")
    event("ENCOUNTER_START", 123, "Dungeon boss", 1, 5)
    event("UNIT_SPELLCAST_SUCCEEDED", "party4", "party-stone", 16138)
    event("UNIT_SPELLCAST_SUCCEEDED", "party4", "sapper", 13241)
    event("UNIT_SPELLCAST_SUCCEEDED", "party4", "sapper", 13241)
    check(U.byGuid[units[5].guid].counts[13241] == 1, "sapper counts once per successful cast")
    local prefix = "u|" .. U.id .. "|" .. units[2].guid .. "|17531:2"
    R:Receive("CGTRaid1", prefix, "WHISPER", "Officer-Realm")
    R:Receive("CGTRaid1", prefix .. "|123:" .. U.pull.stamp, "WHISPER", "Officer-Realm")
    event("ENCOUNTER_END", 123, "Dungeon boss", 1, 5, 1)
    f.pullMenu:GenerateMenu()
    check(U.total == 4 and U.pulls[1].total == 4 and U.pulls[1].result == "Kill"
        and f.pullMenu.options[1].text == "Whole party", "party casts and peer totals feed the same dungeon boss pull")
    raid = true; event("GROUP_ROSTER_UPDATE"); R:RefreshControls(); ctx.advance(0.5)
    check(U.id == logID and U.total == 4 and U.kind == "raid" and U.members.channel == "RAID"
        and U.byGuid[units[5].guid].member.unit == "raid5" and packets[#packets][3] == "RAID",
        "converting a party to a raid retains counts and updates the request channel")
    raid = false; event("GROUP_ROSTER_UPDATE"); R:RefreshControls(); ctx.advance(0.5)
    local before = #packets
    instance, reportChannel = true, "INSTANCE_CHAT"
    event("GROUP_ROSTER_UPDATE"); R:RefreshControls(); ctx.advance(0.5)
    check(not U.active and U.total == 4 and #packets == before, "switching to a separate instance group ends the old log silently")
    f.session:Click()
    check(U.active and U.members.channel == "INSTANCE_CHAT" and packets[#packets][3] == "INSTANCE_CHAT"
        and f.session.caption:GetText() == "End log", "instance party leader can start tracking")
    event("GROUP_LEFT", 1)
    check(U.active, "leaving an unrelated home group preserves the instance log")
    f.session:Click(); R:SetView("checks")
    ctx.advance(16); local lines = #chat
    R.ready:Click()
    check(R.checkRun and packets[#packets][3] == "INSTANCE_CHAT", "instance ready check requests consumables in instance chat")
    ctx.advance(12)
    check(#chat > lines and R.message:find("instance chat"), "named reports stay in instance chat")
    canLead = false; R:RefreshControls()
    check(not R:CanAct(), "party members cannot start leader checks")
    local request = units[2].guid .. ":123:1"
    before = #packets
    R:Receive("CGTRaid1", "W|wrong", "PARTY", "Officer-Realm")
    R:Receive("CGTRaid1", "U|" .. request, "PARTY", "Officer-Realm")
    ctx.advance(0.5)
    check(#packets == before, "instance members ignore home-channel requests")
    R:Receive("CGTRaid1", "W|instance", "INSTANCE_CHAT", "Officer-Realm")
    check(#packets == before + 1 and packets[#packets][3] == "WHISPER" and packets[#packets][4] == "Officer-Realm",
        "instance member responds privately to the current leader")
    R:Receive("CGTRaid1", "U|" .. request, "INSTANCE_CHAT", "Officer-Realm")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "self-potion", 17531); ctx.advance(1)
    check(packets[#packets][2] == "u|" .. request .. "|" .. owner.guid .. "|17531:1"
        and packets[#packets][4] == "Officer-Realm", "instance members share usage with their party leader")
    R:Receive("CGTRaid1", "X|" .. request, "INSTANCE_CHAT", "Officer-Realm")
    check(not next(U.events.events), "instance log stop releases responder events")
    IsInGroup, LE_PARTY_CATEGORY_INSTANCE, UnitIsGroupLeader = oldGroup, oldCategory, oldLeader
    units, canLead = originalUnits, true
end
raid, reportChannel = true, "RAID"
R:RefreshControls()
ctx.advance(16); auras.raid2 = {}; R.buffs:Click(); local sentBeforeClose = #chat; R:Close(); ctx.advance(30)
check(not R.results and not R.chat and not R.chatTimer and not R.checkTimer and not R.checkRun and not R.buffMembers and not R.rows[1].buff and not next(R.frame.events)
    and #chat == sentBeforeClose, "closing drops results and all checks/report timers without later chat sends")
R:Open(); ctx.advance(16); R.buffs:Click()
R.events.scripts.OnEvent(R.events, "PLAYER_LEAVING_WORLD")
check(R.frame:IsShown() and not R.checkRun and not R.results and not R.ready:IsEnabled(),
    "zoning preserves the floating panel but cancels stale scans and disables actions")
R.events.scripts.OnEvent(R.events, "PLAYER_ENTERING_WORLD")
check(R.frame:IsVisible() and R.ready:IsEnabled() and not R.message:find("Waiting", 1, true), "the remote recovers when the destination world is ready")
R:Close()
-- The redesigned view keeps checks functional while layouts and loot are local.
local loot = ctx.addon.RaidLoot
R:Open()
for _, size in ipairs({{440, 430}, {560, 600}, {900, 900}}) do
    R.frame:SetSize(size[1], size[2]); R:Layout(); R:RefreshRows()
    local visibleChecks = R.visible
    check(R.ready:GetWidth() * 2 + 46 == size[1] and visibleChecks >= 2 and visibleChecks <= #R.rows,
        "check tiles and row capacity follow supported resize bounds")
    R:SetView("loot")
    check(R.visible > visibleChecks and not R.ready:IsShown() and R.frame.search:IsShown(),
        "the Loot tab uses the freed action area and hides only the check controls")
    R:SetView("checks")
end
R:ResetLayout(); R.frame:SetSize(680, 650); R:Layout()
R.frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 150, 100)
R.frame.scaleDown:Click()
check(R.frame:GetScale() == 0.95 and R.frame.scaleText:GetText() == "95%", "scale controls update the real frame scale and visible percentage")
R:ScaleBy(-10); check(R.frame:GetScale() == 0.65, "scale has a usable lower bound")
R:ScaleBy(10); check(R.frame:GetScale() == 1.5, "scale has a usable upper bound")
R:SaveLayout(); local settings = {unpack(loot:Data().panel)}
R.frame:SetSize(440, 430); R.frame:SetScale(1); R:RestoreLayout(); R:Layout()
check(R.frame:GetWidth() == 680 and R.frame:GetHeight() == 650 and R.frame:GetScale() == 1.5
    and loot:Data().panel[4] == settings[4], "stored dimensions, scale and screen position restore together")
R:ResetLayout()
check(R.frame:GetWidth() == 560 and R.frame:GetHeight() == 600 and R.frame:GetScale() == 1,
    "Reset size restores the default layout and scale")
local item = "|cffa335ee|Hitem:17064::::::::60:::::::::|h[Shard of the Scale]|h|r"
loot:Clear()
loot:Add({C:WallTime(), item, "", 1, "Onyxia", "Onyxia's Lair", "drop-1", 1, 4})
loot:Add({C:WallTime() + 1, item, "Officer-Realm", 1, "Onyxia", "Onyxia's Lair", "", 2, 4})
R.frame.tabs.loot:Click()
check(#R.matches == 2 and R.rows[1].first:GetText() == "Officer" and R.rows[2].first:GetText() == "Unassigned",
    "loot rows show confirmed recipients separately from observed unassigned drops")
check(R.frame.columns[1]:GetText() == "ITEM" and R.frame.columns[2]:GetText() == "RECIPIENT" and R.rows[1].icon:IsShown(),
    "loot has named columns and item icons")
R.frame.search:SetText("officer"); ctx.advance(0.1)
check(#R.matches == 1 and R.matches[1][3] == "Officer-Realm", "loot lookup filters by recipient")
R.frame.search:SetText("Shard"); ctx.advance(0.1)
check(#R.matches == 2, "loot lookup filters by item name")
R.frame.search:SetText(""); ctx.advance(0.1)
R.frame.clear:Click(); R.frame.confirm.no:Click()
check(#loot:Data().loot == 2 and not R.frame.confirm:IsShown(), "cancelling clear history preserves all loot")
R.frame.clear:Click(); R.frame.confirm.yes:Click()
check(#loot:Data().loot == 0 and R.frame.empty:IsShown(), "confirmed clear updates the empty history view")
local objects = #ctx.frames
for i = 1, 20 do R:SetView("checks"); R:SetView("loot") end
check(#ctx.frames == objects, "tab switches reuse the same result pool and controls")
R.frame.search:SetText("queued"); R:Close(); ctx.advance(1)
check(not R.matches and not R.lootTimer and R.frame.search:GetText() == "" and not R.rows[1].record,
    "closing clears temporary loot queries, row identities and queued refreshes")
loot:Add({C:WallTime(), item, "Officer-Realm", 1, "Onyxia", "Onyxia's Lair", "", 2, 4})
check(#loot:Data().loot == 1 and not R.lootTimer, "loot history can update while the view is closed without scheduling UI work")
R:Open()
local localChatBefore, beforeOverviewObjects = #chat, #ctx.frames
local members = R:Members()
R.results = {}
R:ShowBuffOverview(members)
check(#chat == localChatBefore and R.overview:IsShown() and R.overview.cards[1].stats:GetText():find("unknown", 1, true),
    "the local overview writes no chat messages and keeps missing separate from unknown")
R.overview.view:Click()
check(not R.overview:IsShown() and not R.overviewTimer and R.view == "checks", "Hide summary clears the overview while leaving detailed results available")
R:ShowBuffOverview(members); ctx.advance(21)
check(R.overview:IsShown() and R.overviewActive and not R.overviewTimer, "an inline summary remains readable until it is hidden or replaced")
R:SetView("loot")
check(not R.overview:IsShown() and R.overviewActive, "the loot view hides the check summary without dropping its snapshot")
R:SetView("checks")
check(R.overview:IsShown(), "returning to Checks restores the inline overview")
R.frame:SetScale(0.8); R:Layout()
check(R.overview:GetEffectiveScale() == R.frame:GetEffectiveScale(), "the embedded summary inherits scale once instead of doubling it")
R.frame:SetScale(1)
R:ShowBuffOverview(members)
for _, size in ipairs({{440, 430}, {560, 600}, {900, 900}}) do
    R.frame:SetSize(size[1], size[2]); R:Layout(); R:RefreshRows()
    local top = -R.frame.body.points.TOPLEFT[3]
    check(R.visible >= 2 and top + 28 + R.visible * 26 <= size[2] - 42,
        "inline totals and the detailed table fit together at every supported size")
end
R:ResetLayout(); R:CloseOverview()
check(not R.overviewActive and R.overview.title:GetText() == "" and R.frame.status:IsShown(),
    "hiding clears summary text and restores the normal table layout")
for i = 1, 10 do R:ShowBuffOverview(members); R:CloseOverview() end
check(#ctx.frames == beforeOverviewObjects, "repeated inline summaries reuse a single frame and card pool")
R:ShowBuffOverview(members); R:Close()
check(not R.overviewTimer and not R.overview:IsShown() and R.overview.details[1]:GetText() == "", "closing the leader panel cancels the local notice and clears player names")
R:Open()
local countdownCalls, countdownOK = {}, true
C_PartyInfo.DoCountdown = function(seconds) countdownCalls[#countdownCalls + 1] = seconds; return countdownOK end
R.pull:Click()
check(countdownCalls[#countdownCalls] == 10 and R.pull.latched and R.pull.caption:GetText() == "Cancel pull"
    and R.pull.caption.point[3] == -9 and R.pull.caption.color[2] == 0.83,
    "starting a pull latches the button down with gold styling and a cancel label")
R.pull.scripts.OnLeave(); R.pull.scripts.OnMouseUp()
check(R.pull.latched and R.pull.caption.point[3] == -9, "hover exit and mouse release preserve the active pressed appearance")
R.pull:Click()
check(countdownCalls[#countdownCalls] == 0 and not R.pullState and not R.pullTimer and not R.pull.latched
    and R.pull.caption:GetText() == "Pull 10", "a second click cancels the shared countdown and releases the button")
countdownOK = false; R.pull:Click()
check(not R.pullState and not R.pull.latched, "a failed countdown request cannot leave a false gold active state")
countdownOK = true; R.pull:Click(); countdownOK = false; R.pull:Click()
check(countdownCalls[#countdownCalls] == 0 and R.pullState and R.pull.latched, "a failed cancellation preserves the actual running countdown state")
countdownOK = true; R.pull:Click(); R.pull:Click(); ctx.advance(10.1)
check(not R.pullState and not R.pullTimer and not R.pull.latched, "the active state resets on its deadline without frame polling")
R.events.scripts.OnEvent(R.events, "START_PLAYER_COUNTDOWN", units[2].guid, 6, 10)
check(R.pull.latched and math.abs(R.pullState.endsAt - GetTime() - 6) < 0.01, "native countdown events use the server's actual remaining time")
R.events.scripts.OnEvent(R.events, "CANCEL_PLAYER_COUNTDOWN", units[2].guid)
check(not R.pull.latched and not R.pullTimer, "a cancellation by another authorized group member clears the active state")
R.events.scripts.OnEvent(R.events, "START_PLAYER_COUNTDOWN", secret, secret, secret)
check(not R.pullState, "secret native countdown payloads are not compared or formatted")
C_PartyInfo.DoCountdown = function(seconds)
    countdownCalls[#countdownCalls + 1] = seconds
    if seconds == 10 then R.events.scripts.OnEvent(R.events, "START_PLAYER_COUNTDOWN", owner.guid, 12, 10) end
    return true
end
R.pull:Click(); ctx.advance(10.5)
check(R.pull.latched, "a synchronous native start can extend the fallback deadline with the real countdown duration")
ctx.advance(1.6)
check(not R.pull.latched, "the corrected native deadline eventually releases the button")
C_PartyInfo.DoCountdown = function(seconds) countdownCalls[#countdownCalls + 1] = seconds; return true end
R.pull:Click(); local deadline = R.pullState.endsAt; R:Close(); ctx.advance(2)
check(not R.pullTimer and R.pullState.endsAt == deadline, "closing drops the UI timer while retaining only the active deadline")
R:Open()
check(R.pull.latched and R.pullTimer and R.pullState.endsAt == deadline, "reopening during an active pull restores Cancel without starting another countdown")
R:Close(); ctx.advance(11); R:Open()
check(not R.pullState and not R.pull.latched, "a countdown that expired while closed cannot appear active on reopening")
R.pull:Click(); local previousUnits = units; units = {units[1]}; R:RefreshControls()
check(not R.pullState and not R.pullTimer and not R.pull.latched, "a group change discards the old group's active-button state")
units = previousUnits; R:RefreshControls(); R:Close()
-- Raid command is independent of guild membership and team-edit permissions.
local guildMember, guildDB, guildID = C.me, C.db, C.guild
C.me, C.db, C.guild = nil, nil, nil
local beforeUnguildedReady = ready
R:Open(); R.ready:Click(); R.pull:Click()
check(R.ready:IsEnabled() and ready == beforeUnguildedReady + 1 and R.pull.latched,
    "an unguilded raid leader can open and operate the remote without a guild database")
R.pull:Click(); R:Close()
C.me, C.db, C.guild = raider, guildDB, guildID
raid = false; R:Open()
check(R:CanAct() and R.ready:IsEnabled(), "an ordinary guild member who leads a party has raid-tool access")
C.me = owner; canLead = false; R:RefreshControls()
check(not R:CanAct() and not R.ready:IsEnabled(), "guild-master rank alone cannot grant group-leader actions")
local oldAssistant = UnitIsGroupAssistant
UnitIsGroupAssistant = function(token) return token == "player" end
raid = true; C.me, C.db, C.guild = nil, nil, nil; R:RefreshControls()
check(R:CanAct() and R.ready:IsEnabled(), "unguilded raid assistants retain the supported leader-tool permissions")
UnitIsGroupAssistant = oldAssistant; C.me, C.db, C.guild = guildMember, guildDB, guildID; canLead = true
R:Close()
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "the redesign adds no per-frame polling") end
print(("PASS raid schedules/leader remote: %d checks"):format(checks))
