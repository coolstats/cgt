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
do
    assert(C:SaveSlot(1,4,"Raider",9,4,1))
    check(UI.summary:GetText():find("VioletGemHD.tga:14:14:0:0|t 1",1,true), "header counts unassigned warlocks")
    UI.teamButtons[2]:Click()
    check(UI.engineers.warlocks == 0, "warlock count is team specific")
    UI.teamButtons[1]:Click()
    UI:Edit(4)
    local ss = UI.inspector.stone
    check(ss:IsShown() and ss:IsEnabled(),"select a warlock before forming a raid")
    local function expectStone(name)
        check(ss:IsVisible() and not UI.stonePick and ss.text:GetText() == (name and name:match("^[^-]+") or "Assign Soulstone"),
            "gem reflects selected warlock immediately")
    end
    ss:Click()
    check(UI.stonePrompt:IsVisible() and not ss:IsVisible() and UI.rows[2].pick:IsShown()
        and not UI.rows[10].pick:IsShown(),"pick mode highlights occupied rows")
    UI.rows[10]:Click()
    UI.rows[2].scripts.OnMouseDown(nil,"LeftButton")
    UI.rows[2].scripts.OnDragStart()
    check(UI.stonePick and not UI.drag and not UI.pendingGrab,"empty slots and dragging cannot change the roster")
    UI.rows[2]:Click()
    UI.rows[2].scripts.OnDoubleClick(nil,"LeftButton")
    check(UI:Record(2) and UI.selectedSlot == 4 and not UI.rows[2].pick:IsShown(),"target double click preserves both players")
    expectStone("Officer-Realm")
    ss:Click(); UI.rows[1].scripts.OnClick(nil,"RightButton")
    expectStone("Officer-Realm")
    ss:Click(); UI.stonePrompt.cancel:Click()
    expectStone("Officer-Realm")
    assert(C:SaveSlot(1,5,"Another Warlock-Other",9,4,1,true))
    check(UI.engineers.warlocks == 2, "guest warlocks count alongside assigned warlocks")
    UI:Edit(5)
    expectStone(nil)
    ss:Click(); UI.rows[1]:Click()
    expectStone("Master-Realm")
    UI:Edit(4)
    expectStone("Officer-Realm")
    UI:Edit(5)
    expectStone("Master-Realm")
    ss:Click(); UI.stonePrompt.clear:Click()
    expectStone(nil)
    ss:Click(); C.me = raider; UI:Refresh()
    check(not UI.stonePick and not ss:IsEnabled(),"permission loss cancels assignment")
    C.me = owner
    UI:Edit(4)
    expectStone("Officer-Realm")
    assert(C:RemoveSlot(1,5))
    local recipient = UI.rows[2]
    check(recipient.stone:GetTexture() == "Interface\\AddOns\\ForeverRaidTeams\\VioletGemHD.tga"
        and recipient.stone:GetWidth() == 16, "target uses the custom Soulstone gem")
    check(recipient.stone:IsShown() and recipient.stone.point[2] == recipient.role
        and recipient.stoneCasters == "Raider" and not UI.rows[4].stone:IsShown(), "Soulstone is beside the target role")
    assert(C:SetTeamAssistant(1,"Officer-Realm",true))
    check(recipient.stone.point[2] == recipient.crown and recipient.crown:IsShown(), "Soulstone moves left of assist")
    assert(C:SetTeamAssistant(1,"Officer-Realm",false))
    assert(C:MoveSlot(1,2,9))
    check(UI.rows[9].stone:IsShown() and not recipient.stone:IsShown(), "marker follows the target")
    assert(C:MoveSlot(1,9,2))
    check(C:StoneTarget(1,"Raider-Realm")=="Officer-Realm" and not C:StoneTarget(2,"Raider-Realm"),"team specific Soulstone target")
    assert(C:MoveSlot(1,4,12))
    C.me = raider
    check(not C:SetStone(1,"Raider-Realm","Master-Realm") and C:StoneTarget(1,"Raider-Realm")=="Officer-Realm",
        "target follows a moving caster and members cannot edit")
    C.me = owner
    assert(C:RemoveSlot(1,12))
    check(not recipient.stone:IsShown() and not recipient.stoneCasters, "removing caster clears target icon and tooltip")
    assert(C:SaveSlot(1,4,"Raider",9,4,1))
    check(not C:StoneTarget(1,"Raider-Realm"),"removed warlock cannot inherit an old plan")
    assert(C:RemoveSlot(1,4))
end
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
check(automatic.nonce:match("^B1:RC:") and not R.frame.columns[6]:IsShown() and not R.rows[1].cells[5]:IsShown(),
    "automatic checks omit weapon coatings in the request and remote")
check(ctx.addon.ReadyCheck.answers[units[4].guid] == "offline", "offline players are not treated as declining")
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
    and posted == table.concat({
        "CGT Flask - Missing: Officer / Expires in <5 min: Master",
        "CGT Food - Missing: Officer",
        "CGT Elixir - Missing: Officer",
        "CGT Firewater - Missing: Officer",
        "CGT Unverified: Guest Friend, Raider",
    }, "\n"), "public checks separate consumables in order and label expiry without reporting unknown weapons as missing")
do
    local function format(results)
        local report = {results = results, Report = function(self, lines) self.lines = lines end}
        R.ReportBuffs(report, {expected=#results})
        return report.lines
    end
    local lines = format({
        {display="Conta", flask="missing", food="missing", elixir="missing", firewater="missing", weapon="unknown"},
        {display="Jump", flask="missing", food="missing", elixir="missing", firewater="missing", weapon="missing"},
    })
    check(#lines == 5 and lines[1] == "CGT Flask - Missing: Conta, Jump"
        and lines[2] == "CGT Food - Missing: Conta, Jump" and lines[3] == "CGT Elixir - Missing: Conta, Jump"
        and lines[4] == "CGT Firewater - Missing: Conta, Jump" and lines[5] == "CGT Weapon buff - Missing: Jump",
        "a party member appears once under each affected category")
    local rows = {}
    for i, state in ipairs({"missing", "low", "present"}) do
        rows[i] = {display="Player"..i, flask="present", flaskLeft=300, food=state, foodLeft=299,
            elixir="present", firewater="skip", weapon="present"}
    end
    lines = format(rows)
    check(#lines == 1 and lines[1] == "CGT Food - Missing: Player1 / Low tier: Player2 / Expires in <5 min: Player3",
        "one food message distinguishes all three problems and omits healthy or exempt categories")
    for i=4,40 do
        rows[i] = {display="Long player name "..i, food="present", foodLeft=200}
    end
    lines = format(rows)
    check(#lines > 1, "long categories wrap")
    for i=2,#lines do
        check(#lines[i] <= 240 and lines[i]:find("CGT Food - Expires in <5 min: Long player name ",1,true) == 1,
            "continuations repeat the category and reason without splitting a name")
    end
end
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
do
    check(scan(1,"DAMAGER",{buff(15852)}).food=="present" and B.usageCategory[15852]==B.foodColumn,"Chili counts as food")
    check(scan(1,"DAMAGER",{buff(19705),buff(15852)}).food=="present","Chili overrides weak Well Fed")
    for _,id in ipairs({3160,11328,11334,1250984,1250988,11390,1250925,24363}) do
        check(scan(1,"DAMAGER",{buff(id)}).elixir=="low","low elixir "..id)
        check(scan(1,"DAMAGER",{buff(id),buff(17538)}).elixir=="present","Mongoose wins over low elixir")
    end
    local remote=scan(1,"DAMAGER",{})
    check(B.MergeReport(remote,"1P300,11334:1800",C_Spell.GetSpellName) and remote.elixir=="low" and remote.food=="present","grade reported elixir")
    check(B.MergeReport(remote,"1M0,17538:800",C_Spell.GetSpellName) and remote.elixir=="present","confirmed report overrides low")
    check(scan(1,"DAMAGER",{buff(11334),secret}).elixir=="unknown","partial scan avoids false warning")
    scan(1,"DAMAGER",{buff(11334),buff(19705)})
    local member={unit="raid2",online=true}
    check(B.Pack(R:Buffs(member,true)):find(",11334:",1,true) and not B.Pack(R:Buffs(member,true,true)):find(",11334:",1,true),"compatible reports for old leaders")
    local original, whispers = C_ChatInfo.SendChatMessage, {}
    C_ChatInfo.SendChatMessage=function(line,channel,_,target)
        if channel=="WHISPER" then whispers[#whispers+1]={line,target} end
    end
    R:CheckBuffs(false); ctx.advance(12)
    check(#whispers==0,"private checks stay private")
    R:CheckBuffs(true,true); ctx.advance(12)
    check(#whispers==1 and whispers[1][2]=="Officer-Realm" and whispers[1][1]:find("low-level food",1,true)
        and whispers[1][1]:find("low-tier elixir",1,true),"one combined ready check whisper")
    R:CheckBuffs(true); ctx.advance(12)
    check(#whispers==1,"repeat checks are throttled")
    ctx.advance(61)
    scan(1,"DAMAGER",{buff(17539)})
    R:CheckBuffs(true); ctx.advance(12)
    check(#whispers==1,"raid-tier spell power on a warrior never triggers a whisper")
    local function timed(id, seconds)
        return {spellId=id, expirationTime=GetTime()+seconds}
    end
    scan(1,"DAMAGER",{timed(17626,320),buff(15852),timed(17538,0)})
    R:CheckBuffs(true,true); ctx.advance(12)
    check(#whispers==1,"long and expired buffs do not trigger whispers")
    scan(1,"DAMAGER",{timed(17626,240),timed(15852,180),timed(17538,90),buff(17539)})
    R:CheckBuffs(false); ctx.advance(12)
    check(#whispers==1,"private expiry scan stays silent")
    R:CheckBuffs(true,true); ctx.advance(12)
    check(#whispers==2 and whispers[2][2]=="Officer-Realm" and whispers[2][1]:match("flask %d:%d%d, food %d:%d%d, elixir %d:%d%d"),
        "all three expiry timers share a single whisper")
    R:CheckBuffs(true,true); ctx.advance(12)
    check(#whispers==2,"expiry warnings respect the per-player throttle")
    ctx.advance(61)
    scan(1,"DAMAGER",{timed(17626,210),buff(19705),buff(11334)})
    R:CheckBuffs(true,true); ctx.advance(12)
    check(#whispers==3 and whispers[3][1]:find("low-level food and low-tier elixir",1,true) and whispers[3][1]:find("flask "),
        "quality and expiry warnings share one whisper")
    C_ChatInfo.SendChatMessage=original
end
local mage = scan(8, "DAMAGER", {buff(17538), buff(17038)})
check(mage.profile == "caster" and mage.elixir == "present" and mage.firewater == "skip", "Mongoose qualifies independently of class")
check(scan(8, "DAMAGER", {buff(17539)}).elixir == "present", "Greater Arcane qualifies for a mage")
for _, role in ipairs({"DAMAGER", "TANK"}) do
    local paladin = scan(2, role, {buff(17539)})
    check(paladin.elixir == "present"
        and paladin.firewater == "missing", "spell power counts for melee and tank paladins independently of Firewater")
    local both = scan(2, role, {buff(17538), buff(17539), buff(1310077), buff(17038)})
    check(both.elixir == "present" and both.firewater == "present" and both.elixirInfo:find("17538")
        and both.elixirInfo:find("17539") and both.elixirInfo:find("1310077") and not both.elixirInfo:find("other"),
        "physical, Arcane and Holy Power can all qualify on the same paladin")
    check(scan(2, role, {buff(17538)}).elixir == "present", "spell power remains optional")
end
check(scan(1, "TANK", {buff(17539)}).elixir == "present", "spell power qualifies for tanks")
check(scan(2, "HEALER", {buff(1250926)}).elixir == "present", "healing paladins retain healer eligibility")
check(scan(2, "DAMAGER", {buff(11474)}).elixir == "present", "any raid-tier school qualifies for paladins")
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
check(scan(7, "DAMAGER", {buff(17538)}).elixir == "present", "hybrids qualify without a known spec")
do
    local hybrid = scan(7, "DAMAGER", {buff(11334)})
    check(hybrid.elixir == "low", "unknown spec still receives tier checks")
    check(B.MergeReport(hybrid, "1P300,11474:600,17538:800", C_Spell.GetSpellName)
        and hybrid.elixir=="present" and hybrid.elixirLeft==600, "mixed remote buffs qualify without a spec")
end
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
ctx.advance(0.3)
local savedWeapons = B.OwnWeapons
B.OwnWeapons = function() error("ready check must not inspect weapons") end
R:Receive("CGTRaid1", "W|B1:RC:test", "RAID", "Officer-Realm")
check(packets[#packets][2]:find("w|B1:RC:test|" .. units[1].guid .. "|-1|-1|", 1, true) == 1
    and packets[#packets][2]:find("17538"), "ready replies retain the legacy packet shape without coating data")
B.OwnWeapons = savedWeapons
auras.raid2 = {buff(17538), buff(17038), buff(17626), buff(24799)}
R.buffs:Click()
local run = R.checkRun
check(R.frame.columns[6]:IsShown() and R.rows[1].cells[5]:IsShown(), "manual checks restore the coating column")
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
    local P = ctx.addon.ReadyCheck
    P:Close()
    local sent = #packets
    SlashCmdList.CGTREADY("off")
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Master")
    check(not P.frame:IsShown() and not R.checkRun and #packets == sent, "automatic ready checks can be disabled")
    SlashCmdList.CGTREADY("on")
    SlashCmdList.CGTREADY()
    check(P.frame:IsShown() and #packets == sent and #chat == before and not R.checkRun, "popup preview is local only")
    P:Close()
    canLead = false
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Officer-Realm", 2)
    local function answer(name)
        for _, row in ipairs(P.frame.rows) do
            if row.data and row.data.display == name then return row.cells[5]:GetText() end
        end
        return ""
    end
    check(P.frame:IsShown() and #P.rows == 3 and not R.checkRun and P.frame.rows[1].data.display == "Master",
        "non-leaders see their own buffs first and the full roster without opening raid tools")
    check(answer("Officer"):find("Yes") and answer("Master"):find("Waiting"), "native initiator starts ready")
    local width = P.frame.bar:GetWidth()
    local first = P.frame.rows[1]
    check(first.cells[5].point[2] + first.cells[5]:GetWidth() <= first.name.point[2]
        and first.name.point[2] + first.name:GetWidth() <= first.cells[1].point[2],
        "ready answer, player and consumables fit left to right")
    local track = P.frame.bar.point[2]
    check(track.point[1] == "TOPLEFT" and track.point[3] == -1 and track:GetWidth() == width
        and width == P.frame:GetWidth() - 2 and P.frame.bar:GetHeight() == 5, "countdown starts full at the top")
    local cheese
    for _, child in ipairs(P.frame.children) do
        if child:GetTexture() == "Interface\\Icons\\INV_Misc_Food_01" then cheese = child end
    end
    check(cheese and cheese.point[2] == first.cells[2].point[2] + 23, "Well Fed cheese sits over the food column")
    ctx.advance(0.017); P.frame.scripts.OnUpdate(P.frame)
    check(P.frame.bar:GetWidth() < width and P.frame.bar:GetWidth() > width - 1 and P.frame.time:GetText() == "20s",
        "fractional bar movement between buff ticks")
    P.frame.scripts.OnEvent(nil, "READY_CHECK_CONFIRM", "player", false)
    P:Event("READY_CHECK_CONFIRM", secret, true)
    P:Event("READY_CHECK_CONFIRM", "raid3", secret)
    local prior = auras.player
    auras.player = {}
    P:Event("UNIT_AURA", "player"); ctx.advance(0.3)
    check(P.frame.rows[1].cells[1]:GetText():find("NotReady"), "personal missing flask shows a red cross")
    auras.player = {buff(17626)}
    P:Event("UNIT_AURA", "player"); ctx.advance(0.3)
    check(P.frame.rows[1].cells[1]:GetText():find("Check-Ready", 1, true) and answer("Master"):find("No")
        and answer("Guest Friend"):find("Waiting"), "aura changes keep a real decline separate from unverified answers")
    P:Event("READY_CHECK_FINISHED"); ctx.advance(0.3)
    check(answer("Guest Friend"):find("No reply") and answer("Officer"):find("Yes"), "native completion preserves confirmations and leaves nonresponders distinct")
    auras.player = prior
    ctx.advance(19)
    check(P.frame:IsShown() and P.frame.time:GetText() == "1s", "short native check still leaves 20 seconds to read")
    ctx.advance(0.2)
    check(not P.frame:IsShown() and not P.timer and not P.rows and not next(P.frame.events) and #chat == before,
        "20-second timeout removes temporary listeners without reporting in chat")
    check(not P.frame.scripts.OnUpdate and not P.byGuid and not P.answers, "timeout releases animation and reply state")
    canLead = true
    GetReadyCheckStatus = function(token) return token == "raid3" and "ready" or secret end
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Officer-Realm")
    check(not R.checkRun, "another initiator cannot make the assistant spam chat")
    check(P.frame:IsShown() and #P.rows == 3 and answer("Guest Friend"):find("Yes") and answer("Master"):find("Waiting"),
        "a fresh check reads native status and forgets the previous check")
    GetReadyCheckStatus = nil
    P.frame.close:Click()
    check(not P.frame:IsShown() and not P.timer, "dismissal cancels timeout")
    R.events.scripts.OnEvent(nil, "READY_CHECK", "Master")
    check(P.frame:IsShown() and P.rows[1].weapon == "unknown", "leader gets a popup even with raid command closed")
    run = R.checkRun
    P:Event("READY_CHECK_CONFIRM", "raid3", true)
    reportFrom(3, data)
    ctx.advance(0.3)
    check(P.rows[1].reported and not P.rows[1].weaponInfo and answer("Guest Friend"):find("Yes"),
        "a fully buffed player remains visible and a legacy private report cannot overwrite their answer")
    P:Event("READY_CHECK_FINISHED")
    ctx.advance(9.7); P.frame.scripts.OnUpdate(P.frame)
    check(math.abs(P.frame.bar:GetWidth() - width / 2) < 0.01 and track:GetWidth() == width,
        "the fill drains to half at ten seconds while the track stays full width")
    ctx.advance(9.9)
    check(P.frame:IsShown(), "leader popup remains visible until 20 seconds")
    ctx.advance(0.2)
    check(not P.frame:IsShown(), "leader popup closes after 20 seconds")
    local report = table.concat(chat, "\n", before + 1)
    check(not report:lower():find("weapon") and report:find("Consumes ready: Guest Friend, Officer", 1, true),
        "ready chat ignores both missing and unknown weapons")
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
    do
        local getCount, oldMain, oldOff = C_Item.GetItemCount, mainEnchants, offEnchants
        local stock = 5
        C_Item.GetItemCount = function(item, bank, uses)
            if item == 18262 and not bank and uses then return stock end
        end
        local function temp(id, left)
            return {{hasEnchant = true, enchantType = 2, enchantID = id, timeLeft = left}}
        end
        local function changed()
            event("WEAPON_ENCHANT_CHANGED"); event("WEAPON_ENCHANT_CHANGED"); ctx.advance(0.25)
        end
        mainEnchants, offID, offEnchants = temp(1643, 125), 202, {}
        do
            local oldInstance, oldInfo = IsInInstance, GetInstanceInfo
            local kind = "party"
            IsInInstance = function() return true, kind end
            GetInstanceInfo = function() return "Hyjal" end
            local function enter(reload)
                local fire = U.entryEvents.scripts.OnEvent
                fire(nil, "PLAYER_LEAVING_WORLD")
                fire(nil, "PLAYER_ENTERING_WORLD", false, reload)
                ctx.advance(0.4)
            end
            enter(false)
            check(not U.entryPrompt, "no dungeon tracking prompt")
            kind, canLead = "raid", false
            enter(false)
            check(not U.entryPrompt, "only the raid leader gets the prompt")
            canLead, combat = true, true
            enter(false)
            check(not U.entryPrompt, "wait for combat to end")
            combat = false
            U.entryEvents.scripts.OnEvent(nil, "PLAYER_REGEN_ENABLED"); ctx.advance(0.4)
            local prompt = U.entryPrompt
            check(prompt:IsShown() and prompt.detail:GetText()=="Hyjal" and not U.active, "offer tracking before starting")
            prompt.skip:Click(); enter(true)
            check(not prompt:IsShown() and not U.active, "reload preserves the decline")
            kind = "party"; enter(false)
            kind = "raid"; enter(false)
            check(prompt:IsShown(), "new visit offers tracking again")
            canLead = false; prompt.start:Click()
            check(not U.active, "leadership rechecked on accept")
            canLead = true; enter(false); prompt.start:Click()
            local id = U.id
            enter(false)
            check(U.active and U.id == id and not prompt:IsShown(), "start once and keep the live log")
            IsInInstance, GetInstanceInfo = oldInstance, oldInfo
        end
        changed()
        check(U.active and U.total == 0, "pre-existing coatings establish a baseline")
        event("ENCOUNTER_START", 998, "Weapon test")
        mainEnchants, offEnchants = temp(2506, 1800), temp(2506, 1800)
        event("UNIT_SPELLCAST_SUCCEEDED", "player", "first-stone", 22756)
        changed()
        event("UNIT_SPELLCAST_SUCCEEDED", "raid1", "second-stone", 22756)
        check(U.items[22756] == 2 and U.pull.total == 2, "dual wield, both cast orders, one per hand")
        mainEnchants = temp(2506, 600); changed()
        mainEnchants = temp(2506, 1800); changed()
        check(U.items[22756] == 3, "timer refresh counts, decay does not")
        mainEnchants = temp(2506, secret); changed()
        stock = 4; event("BAG_UPDATE_DELAYED"); changed(); changed()
        check(U.items[22756] == 4, "stack decrease confirms a refresh with hidden duration exactly once")
        offEnchants = temp(2628, 1200)
        event("WEAPON_ENCHANT_CHANGED"); event("PLAYER_EQUIPMENT_CHANGED", 17); ctx.advance(0.25)
        check(U.total == 4, "equipping an already coated weapon is free")
        offEnchants = {}; changed()
        mainEnchants = temp(secret, secret); changed()
        check(U.total == 4, "expiry and restricted reads are silent")
        offEnchants = temp(2628, 1800)
        event("WEAPON_ENCHANT_CHANGED"); event("ENCOUNTER_END", 998, "Weapon test", 1, 10, 1)
        check(U.pulls[1].items[25122] == 1 and U.total == 5, "pending oil belongs to the ending pull")
        mainEnchants = temp(1703, 1800); event("WEAPON_ENCHANT_CHANGED"); U:Stop()
        check(U.items[16622] == 1 and not U.weaponTimer and not U.hands, "stop flushes weightstone and releases state")
        C_Item.GetItemCount, mainEnchants, offEnchants, offID = getCount, oldMain, oldOff, nil
    end
    R.frame.tabs.usage:Click(); R.frame.session:Click()
    check(header(16666).icon:GetTexture()==62662 and slot(16666)==slot(27869)+1, "Demonic Rune next to Dark Rune")
    check(R.frame.totalTitle:GetWidth()==36 and tonumber(R.frame.totalCount:GetText())==0, "drawn sum and separate total")
    check(header(24799).icon:GetTexture() == "Interface\\Icons\\INV_Misc_Food_01" and header(27869).icon:GetTexture() == 70520,
        "cheese and Dark Rune always have columns, without spell lookup")
    check(R.frame:GetWidth() > originalWidth and not header(17537), "usage expands independently and omits unused secondary items")
    C_Item.GetItemIconByID = oldIcon
    check(R.view == "usage" and U.active and #U.rows == 3 and not R.buffs:IsShown()
        and packets[#packets][2] == "U|" .. U.id, "start creates one row per member and a group request")
    local officer = U.byGuid[units[2].guid]
    do
        local frame = R.frame
        frame.history:GenerateMenu()
        check(#frame.history.options == 2, "previous session appears in history")
        frame.history.options[2].callback()
        check(U.review and U.review.total == 6 and U.active and U.total == 0
            and frame.session.caption:GetText() == "Back to live", "separate live and historical totals")
        frame.pullMenu:GenerateMenu()
        frame.pullMenu.options[2].callback()
        check(U.review.selected.total == 5 and not U.selected and header(22756).count == 4,
            "history exposes individual pulls and variant counts")
        frame.session:Click()
        check(U.active and not U.review and U.total == 0, "back to live cannot terminate recording")
    end
    local prefix = "u|" .. U.id .. "|" .. officer.guid .. "|"
    receive(prefix .. "s" .. officer.classID .. ":2"); ctx.advance(0.2)
    check(officer.spec==2 and U.total==0, "private spec report is separate from totals")
    receive(prefix .. "s99:1")
    check(officer.spec==2, "invalid spec refused")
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
    check(slot(23063)==slot(13241)+1 and header(1250941)==header(1250981) and not B.usageCategory[1250979]
        and not B.usageCategory[1250985], "explosives next to sapper and updated elixir columns")
    local expected = {[1293740]=274273,[17626]=13510,[17627]=13511,[17628]=13512,[11405]=9206,[1250986]=250351,
        [17537]=13453,[16138]=12404,[22756]=18262,[17038]=12820,[25804]=21151,[16329]=12460,[16322]=12450,
        [17540]=13455,[17546]=13458,[17543]=13457,
        [1251940]=250943,[1251932]=250937,[1251948]=250949,[27869]=20520,[16666]=12662,[13241]=10646}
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
    check(#packets > previous and packets[previous+1][2] == "u|" .. id .. "|" .. owner.guid .. "|1251940:1",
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
    auras.raid2[#auras.raid2+1] = {spellId = 11405, expirationTime = GetTime() + 200, duration = 200}
    auras.raid2[#auras.raid2+1] = {spellId = 1250986, expirationTime = GetTime() + 200, duration = secret}
    event("UNIT_AURA", "raid2"); ctx.advance(4)
    event("ENCOUNTER_END", 321, "Aura boss", 1, 20, 1)
    combat = false; event("PLAYER_REGEN_ENABLED"); ctx.advance(1)
    check(p.total == 1 and p.items[11405] == 1 and U.total == 2, "only reliably timed buffs count towards a pull after combat")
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
    receive(headerPacket .. "1293740:1,1293741:2,11405:2,1250986:1,16138:1,22756:2|888:" .. testPull.stamp)
    f.pullMenu:GenerateMenu(); f.pullMenu.options[2].callback()
    check(U.selected == testPull and R.rows[3].cells[slot(17038)]:GetText():find("3|r", 1, true)
        and R.rows[3].cells[slot(24799)]:GetText():find("3|r", 1, true) and R.rows[2].cells[slot(27869)]:GetText():find("1|r", 1, true),
        "Firewater, food and rune totals match each pull")
    check(header(1293740).count == 3 and header(11405).count == 2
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
    event("UNIT_SPELLCAST_SUCCEEDED","player","demonic",16666)
    receive(headerPacket .. "16666:2|888:" .. testPull.stamp)
    ctx.advance(0.3)
    check(header(16666).count==3 and header(27869).count==1, "Demonic and Dark Runes count separately per pull")
    receive(headerPacket .. "1250985:3,1250979:1,1250941:2,1250981:1,15239:1,4068:2,1317269:1,13241:1|888:" .. testPull.stamp)
    event("UNIT_SPELLCAST_SUCCEEDED","player","dynamite",23063)
    ctx.advance(0.3)
    check(header(23063).count==5 and header(13241).count==1 and header(1250981).count==3
        and not testPull.items[1250985] and not testPull.items[1250979], "mixed explosives, sapper, whale and retired elixirs")
    event("ENCOUNTER_END", 888, "Test", 1, 20, 1)
    f.pullMenu.options[1].callback()
    check(header(16138).count == 7 and header(1293740).count == 4, "whole-raid totals include other attempts")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "flurry", 16322)
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "might", 16329)
    for _, id in ipairs({17540,17546,17548,17549}) do event("UNIT_SPELLCAST_SUCCEEDED", "player", "potion" .. id, id) end
    for _, id in ipairs({16322,16329,25804}) do
        auras.raid2[#auras.raid2+1] = {spellId = id, expirationTime = GetTime() + 60}
    end
    event("UNIT_AURA", "raid2"); ctx.advance(0.4)
    check(header(16322).count == 1 and U.byGuid[owner.guid].counts[16322] == 1 and not U.byGuid[officer.guid].counts[16322],
        "Juju Flurry counts the caster once even if targeted at another raider")
    check(header(16329).count == 1 and header(25804).count == 1 and header(17540).count == 4
        and header(17546).count == 1 and header(17548) == header(17549) and header(17548).count == 2
        and U.byGuid[owner.guid].counts[16329] == 1 and not U.byGuid[officer.guid].counts[16329],
        "targeted Might credits caster and Nature stays separate from grouped protection potions")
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
    do
        -- Reload the module with a serialized copy. No closures or shared
        -- table references from the previous Lua session may be required.
        local oldDB = CoolGuildToolsCharacterDB
        CoolGuildToolsCharacterDB = {}
        local function copy(value)
            if type(value) ~= "table" then
                assert(type(value) ~= "function" and type(value) ~= "userdata")
                return value
            end
            local result = {}
            for k, v in pairs(value) do result[k] = copy(v) end
            return result
        end
        local function loadLog()
            assert(loadfile("raid_teams/ForeverRaidTeams/RaidUsage.lua"))("ForeverRaidTeams", ctx.addon)
            return ctx.addon.RaidUsage
        end
        local function fire(log, ...)
            log.events.scripts.OnEvent(nil, ...)
        end
        local function reload(log, fresh)
            local sent = #packets
            log.lifecycle.scripts.OnEvent(nil, "PLAYER_LOGOUT")
            check(#packets == sent, "reload never sends a stop packet")
            local saved = copy(CoolGuildToolsCharacterDB)
            log:Stop() -- discard old timers like the client does
            CoolGuildToolsCharacterDB = saved
            local nextLog = loadLog()
            nextLog.lifecycle.scripts.OnEvent(nil, "PLAYER_ENTERING_WORLD", fresh == true, not fresh)
            return nextLog
        end
        local log = loadLog()
        log:Start()
        local key, start = log.id, log.started
        local peer = log.byGuid[units[2].guid]
        receive("u|" .. key .. "|" .. peer.guid .. "|s" .. peer.classID .. ":3", nil, "WHISPER")
        fire(log, "ENCOUNTER_START", 456, "Reload boss")
        fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "a", 17531)
        fire(log, "ENCOUNTER_END", 456, "Reload boss", 1, 10, 0)
        fire(log, "ENCOUNTER_START", 456, "Reload boss")
        fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "b", 17531)
        -- Simulate pre-update totals where the same index meant a different item.
        log.byGuid[owner.guid].totals = {[1]=99}
        log.byGuid[owner.guid].counts[1250985] = 4
        log.pull.rows[owner.guid].totals = {[1]=99}
        log.selected, log.usedOnly = log.pulls[1], true
        receive("u|" .. key .. "|" .. units[2].guid .. "|22756:2", nil, "WHISPER")
        local savedUnits = units
        units = {}
        log = reload(log)
        check(not log.active and log.total == 4 and log.error, "keep results while waiting for roster")
        units = savedUnits
        ctx.advance(1)
        check(log.active and log.id == key and log.started == start and log.total == 4
            and log.pull == log.pulls[2] and log.pull.attempt == 2 and log.selected == log.pulls[1]
            and log.selected.result == "Wipe" and log.usedOnly, "continued session with selected and current pulls")
        check(packets[#packets][2] == "U|" .. key, "renew original session")
        check(log.byGuid[owner.guid].totals[B.usageCategory[17531]]==2 and not log.items[1250985]
            and log.pull.rows[owner.guid].totals[B.usageCategory[17531]]==1, "restore uses spell IDs instead of old column positions")
        receive("u|" .. key .. "|" .. units[2].guid .. "|22756:2", nil, "WHISPER")
        fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "c", 17531)
        check(log.total == 5 and log.pull.total == 2 and log.items[17531] == 3, "replays do not duplicate counts")
        fire(log, "ENCOUNTER_END", 456, "Reload boss", 1, 10, 1)
        log:Stop()
        log = reload(log)
        check(not log.active and log.ended and log.total == 5 and log.pulls[2].result == "Kill", "ended log stays ended")
        log:Start()
        log = reload(log, true)
        check(not log.active and log.ended, "ordinary login does not restart a raid")
        check(#log:History() == 1 and log:History()[1].total == 5, "archived log survives login")
        log:Review(log:History()[1])
        local foundSpec = false
        for _, row in ipairs(log.review.rows) do
            if row.display == peer.display and row.spec == 3 then foundSpec = true end
        end
        check(foundSpec, "reported spec survives reload and archived review")
        check(log.review.pulls[2].result == "Kill" and log.review.items[17531] == 3,
            "archived pull results and player totals survive serialization")
        log:Review(nil)
        log:Start()
        fire(log, "ENCOUNTER_START", 123, "Interrupted boss")
        units = {savedUnits[1], {guid = "Player-1-0000FFFF", name = "Other", realm = "Realm", online = true}}
        log = reload(log); ctx.advance(31)
        check(not log.active and log.ended and not log.error and log.pulls[1].result == "Interrupted",
            "an unrelated group cannot inherit the prior session")
        units = savedUnits
        for i = 1, 12 do
            log:Start()
            fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "stone", 16138)
            log:Stop()
        end
        check(#log:History() == 10, "history is bounded")
        receive("U|" .. id, nil, "RAID")
        fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "first", 17531)
        log = reload(log)
        fire(log, "UNIT_SPELLCAST_SUCCEEDED", "player", "second", 17531)
        ctx.advance(1)
        check(packets[#packets][2] == "u|" .. id .. "|" .. owner.guid .. "|17531:2", "member resumes cumulative replies")
        log:Stop()
        CoolGuildToolsCharacterDB, ctx.addon.RaidUsage = oldDB, U
    end
    do
        local oldPlayer, visible = auras.player, units[2].visible
        units[2].visible = false
        auras.player = {{spellId=17538, expirationTime=GetTime()+500}}
        R:SetView("usage"); U:Start()
        local start = #packets
        ctx.advance(3.2)
        check(#packets > start and packets[#packets][2]=="U|"..U.id, "missed enrollment is retried promptly")
        local packet = "u|"..U.id.."|"..units[2].guid.."|17531:3,17538:2"
        receive(packet); receive(packet); ctx.advance(0.2)
        check(U.total==5 and R.frame.summary:GetText():find("1/2 reporting",1,true),
            "out-of-range member supplies cumulative totals once")
        ctx.advance(90)
        check(R.frame.summary:GetText():find("0/2 reporting",1,true), "stale report distinct from current coverage")
        receive(packet); ctx.advance(0.2)
        check(U.total==5 and R.frame.summary:GetText():find("1/2 reporting",1,true),"heartbeat restores coverage without extra uses")
        U:Stop()
        local originalSend = R.SendAddon
        local attempts, delivered = 0, {}
        R.SendAddon = function(msg,channel,target)
            attempts=attempts+1
            check(channel=="WHISPER" and target=="Officer-Realm" and #msg<=250,"private bounded self-report")
            if attempts==1 then return false end
            delivered[#delivered+1]=msg
            return true
        end
        receive("U|"..id,nil,"RAID")
        ctx.advance(0.6)
        check(attempts==1 and #delivered==0,"simulate refused first send")
        ctx.advance(2.1)
        check(delivered[1]=="u|"..id.."|"..owner.guid.."|","retry acknowledges even zero uses without counting baseline")
        check(#delivered==2 and delivered[2]:match("|s%d+:[123]$"),"spec follows a successful report")
        combat=true
        event("ENCOUNTER_START", 654, "Remote")
        ctx.advance(0.5)
        local at=GetTime()
        event("UNIT_SPELLCAST_SUCCEEDED","player","elixir",17539)
        auras.player[2]={spellId=17539,expirationTime=at+300,duration=300}
        auras.player[3]={spellId=17546,expirationTime=at+120,duration=120}
        auras.player[4]={spellId=15852,expirationTime=at+600,duration=600}
        event("UNIT_AURA","player"); ctx.advance(0.25)
        event("UNIT_SPELLCAST_SUCCEEDED","player","potion",17546)
        ctx.advance(1)
        local pull=delivered[#delivered]
        check(pull:find("|654:",1,true) and pull:find("17539:1",1,true) and pull:find("17546:1",1,true)
            and pull:find("15852:1",1,true) and not pull:find("17538:",1,true),"readable combat buffs and casts pair in both orders")
        local sent=#delivered
        restricted=true
        event("UNIT_SPELLCAST_SUCCEEDED","player",secret,17531)
        event("UNIT_SPELLCAST_SUCCEEDED","player","locked",17531)
        event("UNIT_SPELLCAST_SUCCEEDED","player","hidden",secret)
        event("ENCOUNTER_END",654,"Remote",1,20,1); ctx.advance(4)
        check(#delivered==sent,"hold private totals during restrictions")
        restricted,combat=false,false
        ctx.advance(5)
        check(delivered[#delivered]:find("17531:1",1,true) and delivered[#delivered]:find("|654:",1,true),
            "retry delivers saved pull even without an unlock event")
        receive("U|"..id,nil,"RAID"); ctx.advance(1)
        check(delivered[#delivered]:find("|654:",1,true),"next request recovers a silently dropped pull")
        event("ENCOUNTER_START",655,"Second")
        event("UNIT_SPELLCAST_SUCCEEDED","player","new",17531)
        ctx.advance(1)
        sent=#delivered
        receive("U|"..id,nil,"RAID"); ctx.advance(1)
        check(#delivered==sent+2 and delivered[sent+1]:find("17531:2",1,true)
            and delivered[sent+2]:find("17531:1|655:",1,true),"resend the active pull separately from cumulative totals")
        local firstUse = C:CooldownTime()
        restricted=true
        event("UNIT_SPELLCAST_SUCCEEDED","player","weak",1251938)
        ctx.advance(4)
        event("UNIT_SPELLCAST_SUCCEEDED","player","weak2",1251938)
        event("UNIT_SPELLCAST_SUCCEEDED","player","weak2",1251938)
        restricted=false
        event("PLAYER_REGEN_ENABLED")
        ctx.advance(1)
        local notices={}
        for _, line in ipairs(delivered) do if line:find("|w1251938:",1,true) then notices[#notices+1]=line end end
        local prefix = "u|"..id.."|"..owner.guid.."|w1251938:"
        check(#notices==2 and notices[1]==prefix..firstUse and notices[2]==prefix..(firstUse+4),
            "two uses during restrictions are reported distinctly after unlock")
        event("ENCOUNTER_END",655,"Second",1,20,1)
        ctx.advance(1)
        receive("X|"..id,nil,"RAID")
        sent=#delivered; ctx.advance(35)
        check(#delivered==sent and not next(U.events.events),"stop cancels every retry")
        R.SendAddon, auras.player, units[2].visible = originalSend, oldPlayer, visible
        R:SetView("checks")
    end
    do
        local original, tips, old = C_ChatInfo.SendChatMessage, {}, auras.raid2
        C_ChatInfo.SendChatMessage=function(line,channel,_,target)
            tips[#tips+1]={line,channel,target}
        end
        auras.raid2={buff(1250984)}
        U:Start()
        local prefix = "u|" .. U.id .. "|" .. units[2].guid .. "|w"
        event("UNIT_AURA","raid2")
        event("UNIT_SPELLCAST_SUCCEEDED","player","self",1251938)
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","hidden",secret)
        receive(prefix.."17531"); receive(prefix.."999999")
        receive(prefix.."11334","Guest Friend-Other")
        ctx.advance(2)
        check(#tips==0 and U.total==0,"baseline, self, hidden, mismatched and unknown uses are silent")
        combat, restricted = true, true
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","weak",1251938)
        ctx.advance(2)
        check(#tips==0,"combat and chat restrictions hold tips")
        combat, restricted = false, false
        event("PLAYER_REGEN_ENABLED")
        receive(prefix.."1251938")
        ctx.advance(2)
        check(#tips==1 and tips[1][2]=="WHISPER" and tips[1][3]=="Officer-Realm"
            and tips[1][1]:find("Superior Frenzy Potion",1,true) and tips[1][1]:find("Major Frenzy Potion",1,true)
            and U.total==0,"one targeted upgrade for local cast and self-report without inflating usage")
        receive(prefix.."1251936")
        auras.raid2[2]=buff(11334)
        event("UNIT_AURA","raid2"); ctx.advance(3)
        check(#tips==3 and tips[3][1]:find("Mongoose",1,true),"same upgrade family and different buffs each get a whisper within a minute")
        combat=true
        local at=C:CooldownTime()
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","again",1251938)
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","again",1251938)
        ctx.advance(4)
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","again2",1251938)
        ctx.advance(5)
        check(#tips==3,"both uses wait for combat to end")
        combat=false; event("PLAYER_REGEN_ENABLED")
        receive(prefix.."1251938:"..at); receive(prefix.."1251938:"..at)
        receive(prefix.."1251938:"..(at+4))
        ctx.advance(3)
        check(#tips==5,"two distinct casts get two whispers despite delayed and repeated reports")
        event("UNIT_SPELLCAST_SUCCEEDED","raid2","agi",11334)
        auras.raid2[2]=buff(11334)
        event("UNIT_AURA","raid2"); receive(prefix.."11334:"..C:CooldownTime())
        ctx.advance(3)
        check(#tips==6,"cast, refreshed aura and private report produce one additional whisper")
        receive(prefix.."11903"); units[2].online=false; ctx.advance(2); units[2].online=true
        canLead=false; receive(prefix.."7233"); ctx.advance(2); canLead=true
        check(#tips==6,"offline target and non-leader stay silent")
        receive(prefix.."7233"); U:Stop(); ctx.advance(2)
        check(#tips==6,"ending tracking cancels queued tips")
        auras.raid2, C_ChatInfo.SendChatMessage = old, original
    end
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
    local function selfReport()
        for i = #packets, before + 1, -1 do
            local packet = packets[i]
            if packet[2]:sub(1, 2) == "u|" and packet[4] == "Officer-Realm" and not packet[2]:match("|s%d+:%d$") then return packet[2] end
        end
    end
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "self-potion", 17531); ctx.advance(1)
    check(selfReport() == "u|" .. request .. "|" .. owner.guid .. "|17531:1", "instance members share usage with their party leader")
    mainEnchants = {{hasEnchant = true, enchantType = 2, enchantID = 2506, timeLeft = 1800}}
    event("WEAPON_ENCHANT_CHANGED"); ctx.advance(1)
    check(selfReport():find("22756:1", 1, true),
        "party responder privately reports a stone without a cast")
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
ctx.addon.ReadyCheck:Close()
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "the redesign adds no per-frame polling") end
print(("PASS raid schedules/leader remote: %d checks"):format(checks))
