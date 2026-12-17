local addon, advance = ...
local D, R = addon.RaidCooldowns, addon.RaidLeader
local checks = 0
local function check(ok, why) checks = checks + 1; assert(ok, why) end
local function event(event, ...) D.events.scripts.OnEvent(D.events, event, ...) end
local combat, locked, instance, raid, leader = false, false, false, false, true
local secret, packets = {}, {}
local me, other = "Player-1-00000001", "Player-1-00000002"
local count, online, class = 2, true, "DRUID"
local function own(unit) return unit == "player" or unit == "raid1" end
function UnitGUID(unit) return own(unit) and me or other end
function UnitFullName(unit) return own(unit) and "Master" or "Officer", "Realm" end
function UnitClass(unit) return "class", own(unit) and class or "PALADIN" end
function UnitIsConnected(unit) return own(unit) or online end
function GetNumGroupMembers() return count end
function UnitIsGroupLeader(unit) return own(unit) == leader end
function IsInRaid() return raid end
function IsInGroup(category) return instance or not category end
LE_PARTY_CATEGORY_INSTANCE = 2
function InCombatLockdown() return combat end
function issecretvalue(v) return v == secret end
function canaccesstable(v) return v ~= secret end
function GetServerTime() return time() end
C_ChatInfo.InChatMessagingLockdown = function() return locked end
C_ChatInfo.SendAddonMessage = function(prefix, msg, ch)
    assert(not locked and #msg <= 255 and prefix == "CGTRaid1")
    packets[#packets + 1] = {msg, ch}
    return 0
end
local known = {[20748] = true, [29166] = true, [9863] = true}
function GetSpellBaseCooldown(id) if id == 9863 then return 300000 end end
C_SpellBook = {IsSpellKnown = function(id) return known[id] == true end}
local values = {[20748] = {startTime = 0, duration = 0, isEnabled = true},
    [29166] = {startTime = 1, duration = 1.5, isEnabled = true}}
C_Spell = {GetSpellTexture = function(id) return id end, GetSpellCooldown = function(id) return values[id] end}
local function receive(data, channel, sender, guid, stamp)
    R:Receive("CGTRaid1", "D1|" .. (guid or other) .. "|" .. (stamp or time()) .. "|" .. data,
        channel or D.members.channel, sender or "Officer-Realm")
end
local function row(query) return D:Rows(query)[1] end
advance(3)
event("PLAYER_ENTERING_WORLD"); advance(1)
check(packets[1][2] == "PARTY" and packets[1][1]:find("20484:0:0:r,29166:0:0:r", 1, true), "learned ranks and GCD")
check(row("officer").label == "No report", "unreported member")
event("UNIT_SPELLCAST_SUCCEEDED", "player", "first", 9863)
advance(1.5)
check(row("tranquility").label == "~4:59", "first cast can use the readable client baseline")
values[9863] = {startTime = GetTime(), duration = 240, isEnabled = true}
event("READY_CHECK"); advance(1)
check(row("tranquility").timer.full == 240 and not row("tranquility").estimate, "measured duration replaces baseline")
SlashCmdList.CGTCD()
local f = R.frame
check(f:IsShown() and R.view == "cooldowns" and f.cdSearch:IsVisible() and not R.buffs:IsShown(), "shortcut and tab")
check(R.rows[1].first:GetText() == "Rebirth" and R.rows[1].second:GetText() == "Ready", "confirmed cooldown")
f.cdSearch:SetText("divine"); R:RefreshRows()
check(f.empty:IsShown(), "search empty")
combat = true; R:RefreshControls()
check(not R:CanAct() and not R.ready:IsEnabled() and f.cdSync:IsEnabled(), "protected actions remain blocked")
receive("642:19:180:c", "WHISPER")
receive("642:19:180:c", nil, "Stranger-Realm")
receive("642:19:180:c", nil, nil, me)
receive("642:19:180:c,642:0:0:r")
receive("642:19:180:c,20484:0:0:r")
receive("642:200:180:c")
receive("642:19:180:c", nil, nil, nil, time() - 11)
check(not row("divine"), "reject forged, wrong channel, stale, malformed or duplicate rows atomically")
receive("642:19:180:c", nil, nil, nil, time() - 2)
check(row("divine").label == "0:17", "age adjustment")
receive("642:0:180:r", nil, nil, nil, time() - 3)
advance(1)
check(R.rows[1].progress:IsShown() and R.rows[1].second:GetText() == "0:16", "countdown in combat and old packet rejected")
local n = #packets
f.cdSync:Click(); f.cdSync:Click(); advance(1)
check(#packets == n + 2 and packets[n+1][1] == "Q1|" .. me, "sync coalescing")
values[20748] = {startTime = GetTime(), duration = 120, modRate = 2, isEnabled = true}
event("UNIT_SPELLCAST_SUCCEEDED", "player", "abc", 20748)
advance(0.3)
check(packets[#packets][1]:find("20484:60:60:c", 1, true), "send in combat using effective duration")
locked = true; event("ADDON_RESTRICTION_STATE_CHANGED"); n = #packets
receive("642:0:180:r")
event("UNIT_SPELLCAST_SUCCEEDED", secret, secret, secret)
event("UNIT_SPELLCAST_SUCCEEDED", "party1", secret, secret)
advance(2)
check(#packets == n and row("divine").label:match("^~") and row("innervate").label == "Last ready", "chat lockdown and stale ready")
event("UNIT_SPELLCAST_SUCCEEDED", "party1", "abc", 1020)
advance(3)
check(row("divine").label == "~2:57", "cast uses same player's actual last duration")
local realCount = GetNumGroupMembers
GetNumGroupMembers = function() return secret end
event("GROUP_ROSTER_UPDATE"); advance(1)
check(row("divine").label == "~2:56", "a hidden roster does not drop the last reported timers")
GetNumGroupMembers = realCount; event("GROUP_ROSTER_UPDATE")
locked = false; event("ADDON_RESTRICTION_STATE_CHANGED")
values[20748].duration = secret
values[29166] = secret
advance(1)
check(packets[#packets][1]:find("20484:0:60:u,29166:0:0:u", 1, true) and row("rebirth").estimate, "hidden data preserves countdown")
receive("642:2:180:c")
advance(2.1)
check(row("divine").label == "Unknown", "expiry cannot imply ready")
receive("642:0:180:r")
check(row("divine").label == "Ready", "owner correction")
event("UNIT_SPELLCAST_SUCCEEDED", "player", "b", 20748); advance(0.5)
check(packets[#packets][1]:find("20484:60:60:e", 1, true), "readable cast with hidden duration is an estimate")
combat = false; values[20748] = {startTime = 0, duration = 0, isEnabled = true}
advance(1.5); event("ENCOUNTER_END"); event("PLAYER_REGEN_ENABLED"); advance(1)
check(row("rebirth").label == "Ready", "fresh post-combat report")
f.tabs.checks:Click()
check(not R.cdTimer and not R.rows[1].progress:IsShown() and not f.cdSearch:IsShown(), "tab cleanup")
f.tabs.cooldowns:Click(); R:Close()
check(not R.cdTimer and not R.rows[1].cooldown, "close releases UI references")
leader = false; n = #packets
D:Sync(); advance(1)
check(#packets == n, "members cannot request a group refresh")
R:Receive("CGTRaid1", "Q1|" .. other, "PARTY", "Officer-Realm"); advance(1)
check(#packets == n + 1, "members respond to their leader even with the window closed")
raid = true; event("GROUP_ROSTER_UPDATE"); advance(1)
check(packets[#packets][2] == "RAID", "raid scope")
instance = true; event("GROUP_ROSTER_UPDATE"); advance(1)
check(packets[#packets][2] == "INSTANCE_CHAT", "instance scope")
advance(46)
check(row("divine").label == "Last ready", "old readiness goes stale")
online = false; event("UNIT_CONNECTION"); advance(1)
check(row("officer").label == "Offline", "offline member")
class = "WARLOCK"; known = {[20757] = true}
C_Item = {GetItemCount = function() return 0 end}
C_Container = {GetItemCooldown = function() return 0, 0, 1 end}
event("GROUP_ROSTER_UPDATE"); advance(1)
check(row("soulstone").label == "Unknown", "a missing stone is never ready")
C_Item.GetItemCount = function(id) return id == 16896 and 1 or 0 end
event("READY_CHECK"); advance(1)
check(row("soulstone").label == "Ready", "a stone in inventory")
n = #packets
event("BAG_UPDATE_COOLDOWN"); advance(2)
check(#packets == n, "unchanged item state does not generate extra traffic")
C_Container.GetItemCooldown = function(id) if id == 16896 then return GetTime(), 500, 1 end end
event("BAG_UPDATE_COOLDOWN"); advance(2)
check(row("soulstone").label == "8:20", "item cooldown")
count = 0; event("GROUP_LEFT"); advance(1); n = #packets; advance(60)
check(not D.me and not D.heartbeat and #packets == n and not next(D.byGuid), "no solo timer or stale roster")
print("PASS raid cooldowns: " .. checks .. " checks")
