-- Two independent Lua environments exercise both ends of the wire. The
-- observer never receives a cast or buff event in the first two scenarios.
local base, advance = ...
local checks, clients, lost, requests, replies = 0, {}, true, 0, 0
local function check(ok, why) checks = checks + 1; assert(ok, why) end
local function fire(c, event, ...)
    if event == "PLAYER_LEAVING_WORLD" then c.RaidLeader.worldReady = false end
    if event == "PLAYER_ENTERING_WORLD" then c.RaidLeader.worldReady = true end
    local f = c.RaidCooldowns.events
    assert(f.events[event], "no listener for "..event)
    f.scripts.OnEvent(f, event, ...)
end
local function client(i, name, class, raid)
    local c = {name=name, class=class, guid="Player-1-0000000"..i, Model=base.Model, Core=base.Core}
    clients[i] = c
    local function unit(token)
        if token == "player" then return c end
        if raid then return clients[tonumber(token:match("^raid(%d+)$"))] end
        return clients[3-i]
    end
    local env = setmetatable({
        SlashCmdList={}, CoolGuildToolsCharacterDB={}, C_Secrets={}, C_SpellBook={},
        issecretvalue=function(value) return value == c or (issecretvalue and issecretvalue(value)) end,
        C_Spell={}, C_SpecializationInfo={}, C_ChatInfo={},
        UnitFullName=function(token)
            if c.forever then return unit(token).name:match("^(%S+) (.+)$") end
            return unit(token).name, "Realm"
        end,
        GetUnitName=function(token) return unit(token).name end,
        RegionalUniqueNamesEnabled=function() return c.forever and not c.noFlag end,
        UnitGUID=function(token) return unit(token).guid end,
        UnitClass=function(token)
            if c.noPeerClass and token ~= "player" then return end
            return unit(token).class, unit(token).class
        end,
        UnitIsConnected=function(token) return not unit(token).offline end,
        GetRaidRosterInfo=function(index) return clients[index].name, 0, clients[index].group end,
        UnitIsDeadOrGhost=function() return c.ghost == true end,
        IsInInstance=function() return c.zone ~= nil, c.zone or "none" end,
        IsInGroup=function(category) return category ~= LE_PARTY_CATEGORY_INSTANCE end,
        GetNumGroupMembers=function() return raid and #clients or 2 end,
        IsInRaid=function() return raid == true end,
        UnitIsGroupLeader=function() return c.leader == true end,
        C_PartyInfo={DoCountdown=function() return true end},
        IsPlayerSpell=function(id)
            return not c.loading and ((class == "PALADIN" and (id == 10278 or (c.forever and id == 1020)))
                or (class == "SHAMAN" and id == 17359))
        end,
        GetTotemInfo=function() return true, c.totem, c.totemStart, nil, nil, nil, c.totemID end,
        IsSpellKnown=function() return false end,
        InCombatLockdown=function() return c.combat == true end,
    }, {__index=_G})
    env.C_ChatInfo.InChatMessagingLockdown = function() return c.locked == true end
    c.chat, c.filters = {}, {}
    env.ChatFrameUtil = {AddMessageEventFilter=function(event, filter) c.filters[event] = filter end}
    env.C_Spell.GetSpellTexture = function(key) return key+100000 end
    env.C_ChatInfo.SendChatMessage = function(text, channel, _, target)
        if channel=="SAY" and c.refuseSay then return false end
        c.chat[#c.chat+1] = {text=text, channel=channel, target=target, locked=c.locked}
    end
    c.log = {}
    c.command = function(args) env.SlashCmdList.CGTCD(args) end
    c.traits = function(points)
        c.points = points
        env.C_SpecializationInfo.GetTalentInfo = nil
        env.C_ClassTalents = {GetActiveConfigID=function() return 7 end}
        env.C_Traits = {
            GetConfigInfo=function(id) if id == 7 then return {treeIDs={12}} end end,
            GetTreeNodes=function(id) if id == 12 then return {8, 9} end end,
            GetNodeInfo=function(id, node)
                if id == 7 then return {ranksPurchased=node == 9 and c.points or 0, entryIDs={node+1}} end
            end,
            GetEntryInfo=function(id, entry) if id == 7 then return {definitionID=entry+1} end end,
            GetDefinitionInfo=function(def) return {spellID=def == 11 and 20174 or 123} end,
        }
    end
    c.db = env.CoolGuildToolsCharacterDB
    c.status = function() env.SlashCmdList.CGTCD("status"); return table.concat(c.log, "\n") end
    env.print = function(line) c.log[#c.log+1] = line end
    env.C_ChatInfo.IsAddonMessagePrefixRegistered = function() return c.registered end
    env.C_ChatInfo.RegisterAddonMessagePrefix = function(prefix) c.registered = prefix == "CGTRaid1" end
    env.C_SpecializationInfo.GetTalentInfo = function(query)
        if query.specializationIndex == 2 and query.talentIndex == 1 then
            return {spellID=20174, rank=c.points or 2}
        end
    end
    env.C_Secrets.ShouldSpellCooldownBeSecret = function() return c.hidden == true end
    env.C_Spell.GetSpellCooldown = function(id)
        if id == 17359 then
            if c.hidden then return {isActive=c.active, isOnGCD=c.gcd, isEnabled=true} end
            return {startTime=c.start or 0, duration=c.duration or 0, isEnabled=true}
        end
        if id == 1020 then return {startTime=0, duration=0, isEnabled=true} end
        if id == 10278 then
            if c.hidden then
                return {isActive=c.active, isOnGCD=c.gcd, isEnabled=true}
            end
            return {startTime=c.start or 0, duration=c.duration or 0, isEnabled=true, modRate=1}
        end
    end
    env.GetSpellBaseCooldown = function() return 300000 end
    env.C_ChatInfo.SendAddonMessage = function(prefix, msg, channel, target)
        local peer = clients[3-i]
        assert(not c.locked and #msg <= 255)
        if channel == "WHISPER" then
            assert(target == (c.forever and peer.name or peer.name.."-Realm"))
            if msg:sub(1,2) == "Q2" then requests = requests + 1 else replies = replies + 1 end
        else
            assert(channel == (raid and "RAID" or "PARTY"))
            c.sends = (c.sends or 0) + 1
            if c.refuse then return 7 end
            if c.class == "PALADIN" and lost then return 0 end
        end
        C_Timer.NewTimer(0.02, function()
            for _, receiver in ipairs(clients) do
                if receiver == peer or channel == "RAID" then
                    local f = receiver.RaidLeader.events
                    local sender = c.forever and name or name.."-Realm"
                    f.scripts.OnEvent(f, "CHAT_MSG_ADDON", prefix, msg, channel, sender)
                end
            end
        end)
        return 0
    end
    env._G = env
    for _, file in ipairs({"RaidLeader", "RaidCooldowns", "Commands"}) do
        local chunk = assert(loadfile("raid_teams/ForeverRaidTeams/"..file..".lua"))
        setfenv(chunk, env)("ForeverRaidTeams", c)
    end
    return c
end
local viewer = client(1, "Group Member", "ROGUE")
local paladin = client(2, "Holy Knight", "PALADIN")
viewer.db.cooldownBar = {enabled=true, selected={[1022]=true}}
viewer.RaidCooldownBar = {frame=CreateFrame("Frame"), Refresh=function() end}
viewer.RaidCooldownBar.frame.cells = {{member=true}}
local function bop() return viewer.RaidCooldowns:Rows("protection")[1] end
fire(viewer, "PLAYER_ENTERING_WORLD"); fire(paladin, "PLAYER_ENTERING_WORLD")
advance(1)
check(not bop(), "group broadcast dropped before first use")
advance(2)
check(requests == 1 and replies == 1 and bop().label == "Ready" and bop().timer.full == 180,
    "ordinary member recovers ready talented BoP from owner with tracker closed")
check(bop().timer.source == "Private reply", "private reply source is distinguishable")
viewer.RaidLeader:Receive("CGTRaid1","P2|"..paladin.guid.."|"..time().."|1022:300:300:c","WHISPER","Holy Knight-Realm")
check(bop().label == "Ready", "unsolicited private response rejected")
lost = false
paladin.start, paladin.duration = GetTime(), 180
fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(0.6)
check(bop().label == "3:00" and not bop().estimate and bop().timer.source == "Group report",
    "out of range, only the owner's measured cooldown starts the receiver's timer")
fire(viewer, "UNIT_SPELLCAST_SUCCEEDED", "party1", "delayed", 10278)
check(not bop().estimate, "late visible cast cannot downgrade the measured report")
advance(6)
paladin.start, paladin.duration, paladin.points = nil, nil, 1
fire(paladin, "PLAYER_TALENT_UPDATE"); advance(1)
check(bop().label == "Ready" and bop().timer.full == 240, "talent change updates ready baseline")
paladin.locked, viewer.locked = true, true
fire(viewer, "ADDON_RESTRICTION_STATE_CHANGED"); fire(paladin, "ADDON_RESTRICTION_STATE_CHANGED")
fire(viewer, "UNIT_SPELLCAST_SUCCEEDED", "party1", "seen", 10278)
advance(2)
check(bop().estimate and math.abs(bop().timer.finish - GetTime() - 238) < 0.01 and requests == 1,
    "cached talent informs the estimate without sending while locked: "..bop().label.." requests "..requests)
paladin.locked, viewer.locked = false, false
paladin.start, paladin.duration = GetTime()-2, 170
fire(viewer, "ADDON_RESTRICTION_STATE_CHANGED"); fire(paladin, "ADDON_RESTRICTION_STATE_CHANGED")
advance(1)
check(not bop().estimate and bop().timer.full == 170, "actual owner duration wins after unlock")
advance(6)
lost = true
paladin.start, paladin.duration = GetTime(), 180
fire(paladin, "SPELL_UPDATE_COOLDOWN")
fire(viewer, "UNIT_SPELLCAST_SUCCEEDED", "party1", "seen again", 10278)
check(bop().estimate and bop().timer.source == "Visible cast", "local cast is labeled as an estimate")
advance(3)
check(requests == 2 and replies == 2 and not bop().estimate and bop().timer.full == 180
    and bop().timer.source == "Private reply", "private owner correction replaces local duration if group send was lost")
paladin.RaidLeader:Receive("CGTRaid1","Q2|"..viewer.guid.."|"..paladin.guid,"WHISPER","Group Member-Realm")
check(replies == 2, "repeat private requests are throttled")
advance(5)
paladin.RaidLeader:Receive("CGTRaid1","Q2|"..viewer.guid.."|"..paladin.guid,"WHISPER","Stranger-Realm")
paladin.RaidLeader:Receive("CGTRaid1","Q2|"..viewer.guid.."|"..viewer.guid,"WHISPER","Group Member-Realm")
check(replies == 2, "private requests must come from the right member and target the right character")
lost, paladin.hidden = false, true
fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(1)
check(bop().estimate and bop().timer.source == "Group report (owner estimate)", "owner estimates remain unconfirmed")
paladin.hidden = false
fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(1)
check(not bop().estimate and bop().timer.source == "Group report", "readable measurements replace estimates")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

-- A premade party loads the same dungeon at different speeds. Neither
-- player is a leader, has opened a window, or receives a cast event.
viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
fire(paladin, "PLAYER_ENTERING_WORLD"); advance(8)
fire(viewer, "PLAYER_ENTERING_WORLD"); advance(4)
check(bop() and bop().label == "Ready" and bop().timer.full == 180 and bop().timer.source == "Group report",
    "late arrival gets talented BoP before first cast with both trackers closed")
local sent = paladin.sends + viewer.sends
advance(6)
check(sent == paladin.sends + viewer.sends and sent <= 7, "entry requests settle without an echo loop")
fire(viewer, "PLAYER_LEAVING_WORLD"); fire(paladin, "PLAYER_LEAVING_WORLD")
fire(paladin, "PLAYER_ENTERING_WORLD"); advance(6)
fire(viewer, "PLAYER_ENTERING_WORLD"); advance(4)
check(bop().label == "Ready" and GetTime()-bop().timer.observed < 4, "same party refreshes stale readiness on zoning")
local before = paladin.sends
local function hello(name)
    paladin.RaidLeader:Receive("CGTRaid1","H1|"..viewer.guid,"PARTY",name)
end
hello("Imposter-Realm"); advance(3)
check(paladin.sends == before, "ignore forged entry requests")
for i=1,40 do hello("Group Member-Realm") end
advance(1)
check(paladin.sends == before+1, "coalesce simultaneous requests into a single answer")
paladin.combat, viewer.combat, paladin.hidden, paladin.loading = true, true, true, true
paladin.active, paladin.gcd = true, true
fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(1)
check(not bop().timer.finish, "GCD does not trigger a phantom cooldown")
paladin.gcd = nil
fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(1)
check(not bop().timer.finish, "missing GCD flag is inconclusive")
paladin.gcd = false
advance(1)
check(not bop().timer.finish, "a flag outside the cooldown event cannot prove a cast")
fire(paladin, "SPELL_UPDATE_COOLDOWN")
paladin.gcd = nil -- no longer reliable outside the event callback
advance(1)
check(bop().estimate and bop().timer.full == 180 and bop().timer.finish > GetTime()+178
    and bop().timer.source == "Group report (owner estimate)", "owner flags alone start talented BoP on a peer with no visible cast")
local finish = bop().timer.finish
advance(2); fire(paladin, "SPELL_UPDATE_COOLDOWN"); advance(1)
check(bop().timer.finish == finish, "ongoing active flag does not restart the estimate")
paladin.combat, viewer.combat, paladin.hidden, paladin.loading = false, false, false, false
paladin.start, paladin.duration = GetTime()-10, 180
fire(paladin, "PLAYER_REGEN_ENABLED"); advance(1)
check(not bop().estimate and bop().timer.finish < finish, "owner measurement replaces the active flag estimate")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

do
    local watcher = client(1, "Group Member", "ROGUE", true)
    local shaman = client(2, "Tide Caster", "SHAMAN", true)
    local function tide(c) return c.RaidCooldowns:Rows("mana tide")[1] end
    fire(watcher,"PLAYER_ENTERING_WORLD"); fire(shaman,"PLAYER_ENTERING_WORLD"); advance(6)
    check(tide(watcher).label == "Ready", "shaman reports Mana Tide before pull")
    shaman.combat, shaman.hidden, shaman.locked, watcher.locked = true,true,true,true
    shaman.command("debug")
    fire(shaman,"ENCOUNTER_START"); fire(watcher,"ENCOUNTER_START"); advance(4)
    local sends = shaman.sends
    shaman.totem, shaman.totemID = "Healing Stream Totem", 5394
    fire(shaman,"PLAYER_TOTEM_UPDATE",3)
    check(not tide(shaman).timer.finish, "another water totem cannot start Mana Tide")
    shaman.totem, shaman.totemID = nil, 17359
    fire(shaman,"PLAYER_TOTEM_UPDATE",3); advance(2)
    local deadline = tide(shaman).timer.finish
    check(shaman.status():find("Mana Tide Totem / Totem slot / chat locked",1,true), "debug distinguishes a detected totem from missing communication")
    check(deadline and tide(shaman).estimate and shaman.sends == sends and not tide(watcher).timer.finish,
        "readable totem ID starts only the owner's timer during boss chat lockdown")
    fire(shaman,"PLAYER_TOTEM_UPDATE",3); advance(4)
    check(tide(shaman).timer.finish == deadline, "duplicate totem events never extend Mana Tide")
    shaman.locked, watcher.locked = false,false
    advance(1.2)
    check(tide(watcher).estimate and math.abs(tide(watcher).timer.finish - deadline) < 1.1,
        "silent unlock sends the remaining Mana Tide timer during combat")
    shaman.hidden, shaman.combat = false,false
    shaman.start, shaman.duration = GetTime()-8, 240
    fire(shaman,"ENCOUNTER_END"); advance(1)
    check(tide(watcher).timer.full == 240 and not tide(watcher).estimate, "owner timing corrects the estimate after the encounter")
    shaman.start, shaman.duration = nil,nil
    fire(shaman,"SPELL_UPDATE_COOLDOWN"); advance(1)
    shaman.hidden, shaman.combat, shaman.totemID, shaman.totem = true,true,nil,"Mana Tide Totem"
    fire(shaman,"PLAYER_TOTEM_UPDATE",3); advance(1)
    check(tide(watcher).estimate and tide(watcher).timer.full == 240 and tide(watcher).timer.finish > GetTime()+238,
        "readable totem name alone starts a peer timer while messages are allowed")
    fire(watcher,"PLAYER_LOGOUT"); fire(shaman,"PLAYER_LOGOUT")
end

viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
paladin.loading = true
fire(viewer, "PLAYER_ENTERING_WORLD"); fire(paladin, "PLAYER_ENTERING_WORLD"); advance(1)
check(not bop(), "empty spellbook cannot prove readiness")
paladin.loading = false; advance(4)
check(bop() and bop().label == "Ready", "recheck an initially empty spellbook without waiting for a cast")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
viewer.locked, paladin.locked = true, true
fire(viewer, "PLAYER_ENTERING_WORLD"); fire(paladin, "PLAYER_ENTERING_WORLD"); advance(3)
check(not viewer.sends and not paladin.sends, "no entry traffic during lockdown")
viewer.locked, paladin.locked = false, false
advance(5)
check(bop() and bop().label == "Ready", "short lockdown ends without a notification")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
paladin.refuse, viewer.registered = true, false
fire(viewer, "PLAYER_ENTERING_WORLD"); fire(paladin, "PLAYER_ENTERING_WORLD"); advance(2)
check(viewer.registered and viewer.status():find("0 of 1 peers reported",1,true), "recover prefix and exclude self from receipts")
check(paladin.status():find("group send failed (7)",1,true), "send failure code visible only in local diagnostics")
paladin.refuse = false
advance(3)
check(bop() and bop().label == "Ready" and viewer.status():find("1 of 1 peers reported",1,true),
    "failed send retried on entry and receiver confirms peer")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
viewer.noPeerClass = true
fire(viewer, "PLAYER_ENTERING_WORLD"); fire(paladin, "PLAYER_ENTERING_WORLD"); advance(1)
check(not bop(), "reject spell until the class is known")
viewer.noPeerClass = false; advance(3)
check(bop() and bop().label == "Ready", "late class data no longer prevents readiness")
fire(viewer, "PLAYER_LOGOUT"); fire(paladin, "PLAYER_LOGOUT")

viewer = client(1, "Group Member", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
local function both(event, ...)
    fire(viewer, event, ...); fire(paladin, event, ...)
end
both("PLAYER_ENTERING_WORLD", true, false); advance(5)
check(bop().label == "Ready", "login reports before first cast")
before = paladin.sends
paladin.ghost = true
fire(paladin, "PLAYER_ALIVE"); advance(1)
check(paladin.sends == before, "releasing as a ghost is not resurrection")
paladin.ghost, paladin.start, paladin.duration = false, GetTime(), 180
fire(paladin, "PLAYER_UNGHOST"); fire(paladin, "PLAYER_ALIVE"); advance(1)
check(paladin.sends == before+1 and bop().timer.full == 180 and bop().timer.finish
    and not bop().estimate, "revival shares a running cooldown once without resetting it")
paladin.start, paladin.duration = nil, nil
fire(paladin, "PLAYER_ALIVE"); advance(1)
check(bop().label == "Ready", "resurrection before releasing also reports")
before = paladin.sends
both("ZONE_CHANGED_NEW_AREA"); advance(1)
check(paladin.sends == before, "ordinary outdoor zone changes stay quiet")
paladin.zone, viewer.zone = "raid", "raid"
both("ZONE_CHANGED_NEW_AREA"); advance(1)
check(paladin.sends == before+1 and GetTime()-bop().timer.observed < 1, "raid entry without a loading event")
both("PLAYER_ENTERING_WORLD", false, true); both("ZONE_CHANGED_NEW_AREA"); advance(3)
check(paladin.sends == before+2 and bop().label == "Ready", "reload and zone event give one fresh report")
before = paladin.sends
fire(paladin, "UNIT_CONNECTION", "player", true); advance(1)
check(paladin.sends == before+1, "reconnect refreshes even when roster is unchanged")
advance(3)
before = paladin.sends
both("ENCOUNTER_START"); advance(1)
check(paladin.sends == before+1, "boss pull refreshes unchanged abilities")
paladin.locked = true
paladin.start, paladin.duration = GetTime(), 180
fire(paladin, "PLAYER_ALIVE"); advance(1)
check(paladin.sends == before+1, "revival respects addon message lockdown")
paladin.locked = false
advance(4)
check(bop().timer.finish and not bop().estimate, "revival report resumes after a silent chat unlock")
before = paladin.sends
both("START_PLAYER_COUNTDOWN", viewer.guid, 10, 10)
advance(1)
check(paladin.sends == before+1 and bop().timer.finish, "report at countdown start")
paladin.start, paladin.duration = nil, nil
advance(6)
check(bop().timer.finish, "no cast or cooldown event before the final scan")
advance(2)
check(paladin.sends == before+2 and bop().label == "Ready", "final pre-pull scan catches a silent reset")
both("START_PLAYER_COUNTDOWN", viewer.guid, 6, 6)
advance(1)
both("CANCEL_PLAYER_COUNTDOWN", viewer.guid)
before = paladin.sends
advance(5)
check(paladin.sends == before, "cancelled countdown skips final report")
both("START_PLAYER_COUNTDOWN", viewer.guid, 10, 10)
advance(1)
both("ENCOUNTER_START")
advance(1)
before = paladin.sends
advance(7)
check(paladin.sends == before, "early boss pull cancels final countdown report")
before = paladin.sends
both("START_PLAYER_COUNTDOWN", viewer.guid, 3, 3)
advance(3)
check(paladin.sends == before+1, "short countdown reports once")
paladin.leader = true
before = paladin.sends
paladin.RaidLeader:Pull()
advance(1)
check(paladin.sends == before+1 and paladin.RaidCooldowns.prePull, "CGT button reports without a native echo")
paladin.RaidLeader:Pull()
check(not paladin.RaidCooldowns.prePull, "CGT cancel clears the deadline without a native echo")
advance(2)
before = paladin.sends
paladin.RaidLeader:Pull()
fire(paladin, "START_PLAYER_COUNTDOWN", paladin.guid, 6, 10)
advance(9)
check(paladin.sends == before+2, "server-corrected deadline replaces fallback without extra reports")
both("PLAYER_LOGOUT")

-- Forever returns first name and surname separately. Chat uses the
-- complete name. The observer enters first and no casts are visible.
viewer = client(1, "Holy Mage", "ROGUE")
paladin = client(2, "Holy Knight", "PALADIN")
viewer.forever, paladin.forever = true, true
viewer.noFlag = true
paladin.traits(2)
viewer.zone, paladin.zone = "party", "party"
viewer.command("debug")
paladin.command("debug on")
fire(viewer, "PLAYER_ENTERING_WORLD"); advance(6)
fire(paladin, "PLAYER_ENTERING_WORLD"); advance(3)
check(bop() and bop().label == "Ready" and bop().timer.full == 180,
    "Forever split surname matches sender before first cast / "..tostring(viewer.RaidCooldowns.drop))
check(viewer.RaidCooldowns:Rows("divine")[1].label == "Ready", "Divine Shield ready on entry")
check(paladin.status():find("180s / trait tree", 1, true) and viewer.status():find("Group report, 180s", 1, true),
    "diagnostics identify actual talent source and received baseline")
check(bop().member.display == "Holy Knight", "shared first names remain distinct")
paladin.points = 1
fire(paladin, "TRAIT_CONFIG_UPDATED", 7); advance(1)
check(bop().timer.full == 240, "refresh active trait rank")
paladin.points = 2
fire(paladin, "TRAIT_CONFIG_UPDATED", 7); advance(1)
local function spoof(sender)
    viewer.RaidLeader:Receive("CGTRaid1","D1|"..paladin.guid.."|"..time().."|1022:300:300:c","PARTY",sender)
end
spoof("Holy"); spoof("Holy Pretender"); spoof("Holy Knight-OtherRealm")
check(bop().label == "Ready", "first name, wrong surname and foreign suffix cannot claim a party GUID")
check(viewer.status():find("3 ignored (sender mismatch)", 1, true), "diagnostics explain rejected packets")
lost = true
viewer.db.cooldownBar = {enabled=true, selected={[1022]=true}}
viewer.RaidCooldownBar = {frame=CreateFrame("Frame"), Refresh=function() end}
viewer.RaidCooldownBar.frame.cells = {{member=true}}
paladin.start, paladin.duration = GetTime(), 180
fire(viewer, "UNIT_SPELLCAST_SUCCEEDED", "party1", "seen", 10278)
check(bop().label == "~3:00", "visible cast uses owner talent")
advance(3)
check(bop().timer.source == "Private reply" and not bop().estimate, "native Forever whisper target recovers owner timer")
check(viewer.RaidCooldowns.debug.replies == 1, "debug distinguishes private replies")
lost = false
viewer.locked, paladin.locked = true, true
both("ADDON_RESTRICTION_STATE_CHANGED")
advance(179)
check(bop().label == "~Ready" and viewer.status():find("chat locked",1,true), "lockdown does not erase an elapsed timer")
viewer.locked, paladin.locked = false, false
paladin.start, paladin.duration = nil, nil
both("ADDON_RESTRICTION_STATE_CHANGED"); advance(1)
check(bop().label == "Ready" and not bop().estimate, "owner confirms after chat unlock")
viewer.command("debug off"); paladin.command("debug off")
both("PLAYER_LOGOUT")
do
    clients = {}
    lost = false
    local druid = client(1, "Tree Healer", "DRUID")
    local peer = client(2, "Holy Mage", "MAGE")
    druid.forever, peer.forever, druid.zone, druid.combat = true, true, "party", true
    fire(druid, "PLAYER_ENTERING_WORLD"); advance(2)
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "aborted", 20748)
    check(#druid.chat == 0, "starting Rebirth alone never announces it")
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "different", 20748)
    check(#druid.chat == 1 and druid.chat[1].channel == "SAY" and not druid.chat[1].text:find(peer.name),
        "an interrupted attempt never supplies the target for a later cast")
    druid.chat = {}
    advance(6)
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "good", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "good", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "good", 20748)
    check(#druid.chat == 2 and druid.chat[1].channel == "SAY" and druid.chat[1].text:find(peer.name:upper(),1,true)
        and druid.chat[2].channel == "WHISPER" and druid.chat[2].target == peer.name,
        "prefer one say and full-name whisper per confirmed Rebirth")
    druid.chat = {}
    advance(6)
    druid.db.cooldownBar = {castAlerts=false,castSay=false}
    fire(druid, "UNIT_SPELLCAST_SENT", "player", "Holy", "partial", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "partial", 20748)
    check(#druid.chat == 0, "never whisper a guessed first name")
    advance(6)
    fire(druid, "UNIT_SPELLCAST_SENT", "player", druid, "hidden", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "hidden", 20748)
    check(#druid.chat == 0, "hidden cast target cannot trigger a whisper")
    advance(6)
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "private", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "private", 20748)
    check(#druid.chat == 1 and druid.chat[1].target == peer.name, "private Rebirth with group notices disabled")
    advance(6)
    druid.db.cooldownBar = {}
    druid.locked = true
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "locked", 20748)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "locked", 20748)
    druid.locked = false
    advance(6)
    check(#druid.chat == 1, "no chat attempts or delayed Rebirth whispers during lockdown")
    druid.db.cooldownBar = {castWhispers=false, extraAlerts=true, castSay=false}
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "buff", 29166)
    check(#druid.chat == 1, "disabling whispers keeps Innervate silent even with extra calls")
    advance(6)
    druid.db.cooldownBar = {castAlerts=false}
    druid.chat = {}
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "mana", 29166)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "mana", 29166)
    local function buff(c, id, source)
        fire(c, "UNIT_AURA", "party1", {addedAuras={{spellId=id, isHelpful=true, sourceUnit=source,
            duration=20, expirationTime=GetTime()+20}}})
    end
    buff(druid, 29166, "player")
    check(#druid.chat == 1 and druid.chat[1].channel=="WHISPER" and druid.chat[1].target==peer.name
        and druid.chat[1].text=="INNERVATE used on HOLY MAGE", "only one private Innervate")
    advance(6)
    druid.zone = nil
    fire(druid, "UNIT_SPELLCAST_SENT", "player", peer.name, "outside", 29166)
    fire(druid, "UNIT_SPELLCAST_SUCCEEDED", "player", "outside", 29166)
    check(#druid.chat == 2 and druid.chat[2].channel == "WHISPER", "no automatic outdoor SAY")
    fire(druid, "PLAYER_LOGOUT")

    local warlock = client(1, "Purple Mage", "WARLOCK")
    warlock.forever, warlock.zone = true, "party"
    fire(warlock, "PLAYER_ENTERING_WORLD"); advance(2)
    fire(warlock, "UNIT_SPELLCAST_SUCCEEDED", "player", "create", 20757)
    check(#warlock.chat == 0, "making a Soulstone does not announce an application")
    fire(warlock, "UNIT_SPELLCAST_SENT", "player", peer.name, "stone", 20765)
    fire(warlock, "UNIT_SPELLCAST_SUCCEEDED", "player", "stone", 20765)
    buff(warlock, 20765, "player")
    check(#warlock.chat == 1 and warlock.chat[1].channel=="WHISPER" and warlock.chat[1].target==peer.name
        and warlock.chat[1].text=="SOULSTONE used on HOLY MAGE", "private stone only")
    advance(6)
    fire(warlock, "UNIT_SPELLCAST_SUCCEEDED", "player", "item", 20707)
    buff(warlock, 20707, "party1")
    check(#warlock.chat == 1, "no guessed target")
    buff(warlock, 20707, "player")
    buff(warlock, 20707, "player")
    check(#warlock.chat == 2 and warlock.chat[2].target==peer.name, "one late whisper")
    fire(warlock, "PLAYER_LOGOUT")

    local holy = client(1, "White Pill", "PALADIN")
    holy.forever, holy.zone = true, "party"
    fire(holy, "PLAYER_ENTERING_WORLD"); advance(2)
    fire(holy, "UNIT_SPELLCAST_SENT", "player", peer.name, "sacrifice", 19752)
    fire(holy, "UNIT_SPELLCAST_SUCCEEDED", "player", "sacrifice", 19752)
    buff(holy, 19752, "player")
    check(#holy.chat == 2 and holy.chat[1].channel=="SAY" and holy.chat[1].text:find(peer.name:upper(),1,true)
        and holy.chat[2].channel=="WHISPER" and holy.chat[2].target==peer.name
        and holy.chat[2].text=="DIVINE INTERVENTION CAST on YOU", "Divine Intervention has one say and one verified whisper")
    for _, msg in ipairs(holy.chat) do
        local event = "CHAT_MSG_"..msg.channel
        local hidden, decorated, sender, language = holy.filters[event](nil,event,msg.text,holy.name,"Common")
        local pair = string.rep("|T119752:14:14|t",2)
        check(not hidden and decorated==pair.." "..msg.text.." "..pair
            and sender==holy.name and language=="Common" and not msg.text:find("|",1,true),
            "spell texture is local and preserves chat data for "..event)
    end
    local filter = holy.filters.CHAT_MSG_WHISPER_INFORM
    check(not select(2,filter(nil,"CHAT_MSG_WHISPER_INFORM",holy))
        and not select(2,filter(nil,"CHAT_MSG_WHISPER_INFORM","Please invite me.")), "leave hidden and unrelated text alone")
    local d = holy.RaidCooldowns
    local mage = d.byGuid[peer.guid]
    local ice = d.abilities[14]
    check(not d:RequestSpell(mage, ice) and holy.chat[3].target==peer.name and #holy.chat==3
        and holy.chat[3].text=="WHITE PILL has requested ICE BLOCK", "request only whispers")
    local _, decorated = filter(nil,"CHAT_MSG_WHISPER_INFORM",holy.chat[3].text)
    check(decorated:find("|T111958:",1,true)==1, "request displays the actual spell icon locally")
    advance(3)
    holy.locked = true
    check(d:RequestSpell(mage,ice) and #holy.chat==3, "no request during chat lockdown")
    holy.locked,peer.offline = false,true
    check(d:RequestSpell(mage,ice) and #holy.chat==3, "no whisper to an offline player")
    peer.offline = nil
    holy.db.cooldownBar = {castSay=false}
    check(not d:RequestSpell(mage,ice) and #holy.chat==4 and holy.chat[4].channel=="WHISPER", "private requests with say disabled")
    holy.db.cooldownBar = {}
    for _,condition in ipairs({"outdoors", "ghost", "refuseSay"}) do
        advance(6)
        holy.chat = {}
        holy.zone = "party"
        if condition=="outdoors" then holy.zone=nil else holy[condition]=true end
        fire(holy, "UNIT_SPELLCAST_SENT", "player", peer.name, condition, 19752)
        fire(holy, "UNIT_SPELLCAST_SUCCEEDED", "player", condition, 19752)
        check(#holy.chat==2 and holy.chat[1].channel=="PARTY" and holy.chat[1].text:find(peer.name:upper(),1,true)
            and holy.chat[2].target==peer.name, "Divine Intervention group fallback and whisper / "..condition)
        holy[condition]=nil
    end
    fire(holy, "PLAYER_LOGOUT")

    clients = {}
    local shaman = client(1, "Water Totem", "SHAMAN", true)
    for i=2,6 do client(i, "Holy Mage"..i, "MAGE", true) end
    for _, m in ipairs(clients) do m.forever, m.group = true, 3 end
    clients[3].group, clients[5].offline = 2, true
    shaman.zone, shaman.combat = "raid", true
    fire(shaman, "PLAYER_ENTERING_WORLD"); advance(2)
    shaman.totemID, shaman.totemStart = 17359, GetTime()
    fire(shaman, "PLAYER_TOTEM_UPDATE", 3)
    fire(shaman, "UNIT_SPELLCAST_SUCCEEDED", "player", "tide", 17359)
    advance(0.55)
    advance(6)
    check(#shaman.chat==2 and shaman.chat[1].channel=="RAID" and shaman.chat[1].text=="WATER TOTEM used MANA TIDE TOTEM"
        and shaman.chat[2].channel=="PARTY" and shaman.chat[2].text==shaman.chat[1].text,
        "one raid and one subgroup line for cast and totem together, no whispers")
    shaman.db.cooldownBar={castAlerts=false}
    fire(shaman,"UNIT_SPELLCAST_SUCCEEDED","player","quiet",17359)
    advance(4)
    check(#shaman.chat==2,"disabled group chat suppresses both Mana Tide lines")
    fire(shaman,"UNIT_SPELLCAST_SUCCEEDED","player","quietGround",8177)
    check(#shaman.chat==2,"disabled group chat suppresses Grounding")
    shaman.db.cooldownBar.castAlerts=true
    advance(6)
    shaman.totemID,shaman.totemStart=8177,GetTime()
    fire(shaman,"PLAYER_TOTEM_UPDATE",4)
    check(#shaman.chat==3 and shaman.chat[3].channel=="RAID" and shaman.chat[3].text=="WATER TOTEM used GROUNDING TOTEM","fresh Grounding slot announces to raid")
    fire(shaman,"UNIT_SPELLCAST_SUCCEEDED","player","ground",8177)
    check(#shaman.chat==3 and not shaman.RaidCooldowns.me.spells[8177],"no duplicate Grounding message or timer")
    advance(16)
    fire(shaman,"PLAYER_TOTEM_UPDATE",4)
    check(#shaman.chat==3,"old Grounding slot is silent")
    fire(shaman,"UNIT_SPELLCAST_SUCCEEDED","player","ground2",8177)
    check(#shaman.chat==4 and shaman.chat[4].channel=="RAID","Grounding cast without slot update")
    fire(shaman, "PLAYER_LOGOUT")
    clients={}
    local partyShaman=client(1,"Water Totem","SHAMAN")
    local peer=client(2,"Daxts Rotten","WARRIOR")
    partyShaman.forever,peer.forever,partyShaman.zone=true,true,"party"
    fire(partyShaman,"PLAYER_ENTERING_WORLD"); advance(2)
    fire(partyShaman,"UNIT_SPELLCAST_SUCCEEDED","player","partyCast",17359)
    fire(partyShaman,"UNIT_SPELLCAST_SUCCEEDED","player","partyGround",8177)
    advance(3)
    check(#partyShaman.chat==1 and partyShaman.chat[1].channel=="PARTY","only one Mana Tide line in a dungeon party")
    fire(partyShaman,"PLAYER_LOGOUT")
    clients={}
    local priest=client(1,"Holy Priest","PRIEST",true)
    local tank=client(2,"Daxts Rotten","WARRIOR",true)
    priest.forever,tank.forever,priest.zone=true,true,"raid"
    fire(priest,"PLAYER_ENTERING_WORLD"); advance(2)
    fire(priest,"UNIT_SPELLCAST_SENT","player",tank.name,"ward",6346)
    fire(priest,"UNIT_SPELLCAST_SUCCEEDED","player","ward",6346)
    fire(priest,"UNIT_SPELLCAST_SUCCEEDED","player","ward",6346)
    check(#priest.chat==1 and priest.chat[1].text=="FEAR WARD used on DAXTS ROTTEN" and priest.chat[1].channel=="RAID","ward group only")
    advance(6)
    fire(priest,"UNIT_SPELLCAST_SUCCEEDED","player","unknown",6346)
    check(#priest.chat==1,"wait for confirmed Ward target")
    fire(priest,"UNIT_AURA","raid2",{addedAuras={{spellId=6346,isHelpful=true,sourceUnit="player",duration=60,expirationTime=GetTime()+60}}})
    check(#priest.chat==2 and priest.chat[2].text==priest.chat[1].text,"late ward target")
    fire(tank,"PLAYER_ENTERING_WORLD"); advance(2)
    fire(tank,"UNIT_SPELLCAST_SUCCEEDED","player","stand",12975)
    fire(tank,"UNIT_SPELLCAST_SUCCEEDED","player","stand",12975)
    check(#tank.chat==1 and tank.chat[1].channel=="RAID" and tank.chat[1].text=="DAXTS ROTTEN used LAST STAND","one Last Stand raid message")
    tank.chat={}
    local cd = tank.RaidCooldowns
    for _, spell in ipairs(cd.abilities) do
        if spell.label=="Power Infusion" then cd:RequestSpell(cd.byGuid[priest.guid],spell) end
    end
    check(#tank.chat==1 and tank.chat[1].channel=="WHISPER" and tank.chat[1].target==priest.name
        and tank.chat[1].text=="DAXTS ROTTEN has requested POWER INFUSION","private Power Infusion request")
    fire(priest,"UNIT_SPELLCAST_SENT","player",tank.name,"pi",10060)
    fire(priest,"UNIT_SPELLCAST_SUCCEEDED","player","pi",10060)
    fire(priest,"UNIT_AURA","raid2",{addedAuras={{spellId=10060,isHelpful=true,sourceUnit="player",duration=15,expirationTime=GetTime()+15}}})
    check(#priest.chat==3 and priest.chat[3].channel=="WHISPER" and priest.chat[3].target==tank.name
        and priest.chat[3].text=="POWER INFUSION used on DAXTS ROTTEN","one private Power Infusion confirmation")
    fire(tank,"PLAYER_LOGOUT")
    fire(priest,"PLAYER_LOGOUT")
end
print("PASS paired cooldown clients: "..checks.." checks")

-- A loading screen drops every message until that client enters the world.
clients = {}
for i=1,40 do
    local c = client(i, "Raider"..i.." Knight", "PALADIN", true)
    c.forever = true
    c.RaidLeader.worldReady = false
end
for _, c in ipairs(clients) do fire(c, "PLAYER_ENTERING_WORLD"); advance(0.13) end
advance(8)
local traffic = 0
for _, c in ipairs(clients) do
    traffic = traffic + c.sends
    local rows = c.RaidCooldowns:Rows("protection")
    assert(#rows == 40, c.name.." got only "..#rows.." BoP reports")
    for _, row in ipairs(rows) do assert(row.label == "Ready" and row.timer.full == 180) end
end
assert(traffic < 200, "excessive entry traffic")
print("PASS staggered 40-player raid: 1,560 peer timers, "..traffic.." group messages")
-- Server stamps are whole seconds. Keep the 20ms delivery interval away
-- from a second boundary so this freshness check measures this wipe.
advance(math.ceil(GetTime()) - GetTime())
for _, c in ipairs(clients) do
    c.before = c.sends
    fire(c, "ENCOUNTER_END"); fire(c, "PLAYER_REGEN_ENABLED")
    fire(c, "PLAYER_ALIVE"); fire(c, "PLAYER_UNGHOST")
end
advance(2)
for _, c in ipairs(clients) do
    assert(c.sends == c.before + 1, "duplicate post-wipe reports from "..c.name)
    for _, row in ipairs(c.RaidCooldowns:Rows("protection")) do
        assert(row.label == "Ready" and GetTime()-row.timer.observed < 2, "stale after resurrection")
    end
    fire(c, "PLAYER_LOGOUT")
end
print("PASS simultaneous recovery: one fresh report per player")
