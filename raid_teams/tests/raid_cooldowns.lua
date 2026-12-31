local addon, advance = ...
local D, R = addon.RaidCooldowns, addon.RaidLeader
RAID_CLASS_COLORS.PALADIN = {r=0.96, g=0.55, b=0.73}
RAID_CLASS_COLORS.DRUID = {r=1, g=0.49, b=0.04}
RAID_CLASS_COLORS.SHAMAN = {r=0, g=0.44, b=0.87}
RAID_CLASS_COLORS.PRIEST = {r=1, g=1, b=1}
local function paladinFill(cell)
    local r, g, b = unpack(cell.fill.color)
    return r > b and b > g and math.abs(g/r - 0.55/0.96) < 0.001 and math.abs(b/r - 0.73/0.96) < 0.001
end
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
local zone = "raid"
function IsInInstance() return zone ~= "none", zone end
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
R:Open()
local f = R.frame
local bar = addon.RaidCooldownBar
f.tabs.cooldowns:Click()
check(not f:IsShown() and bar.options:IsShown() and bar.frame:IsShown(), "one click opens bar and options directly")
check(not f.cdSearch and not f.cdBar and not f.cdSync and not R.rows[1].progress, "no intermediate cooldown table")
check(bar.frame.cells[1].status == "Ready", "confirmed cooldown")
check(packets[#packets][1] == "Q1|" .. me, "opening cooldowns requests missing reports")
bar.options:Hide()
check(bar.frame:IsShown(), "closing options keeps the live bar")
R:Open()
advance(5)
combat = true; R:RefreshControls()
check(not R:CanAct() and not R.ready:IsEnabled(), "protected actions remain blocked")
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
check(row("divine").label == "0:16", "countdown in combat and old packet rejected")
local n = #packets
SlashCmdList.CGTCD("sync"); SlashCmdList.CGTCD("sync"); advance(1)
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
local projected = tonumber(packets[#packets][1]:match("20484:(%d+):60:e,29166:0:0:u"))
check(projected and projected > 0 and projected < 60 and row("rebirth").estimate, "hidden data shares elapsed countdown")
receive("642:2:180:c")
advance(2.1)
check(row("divine").label == "~Ready" and row("divine").estimate, "expiry projects readiness without confirming it")
receive("642:0:180:r")
check(row("divine").label == "Ready", "owner correction")
event("UNIT_SPELLCAST_SUCCEEDED", "player", "b", 20748); advance(0.5)
check(packets[#packets][1]:find("20484:60:60:e", 1, true), "readable cast with hidden duration is an estimate")
combat = false; values[20748] = {startTime = 0, duration = 0, isEnabled = true}
advance(1.5); event("ENCOUNTER_END"); event("PLAYER_REGEN_ENABLED"); advance(1)
check(row("rebirth").label == "Ready", "fresh post-combat report")
SlashCmdList.CGTBAR("hide")
R:Open()
R.chat = {"pending report"}
f.tabs.cooldowns:Click()
check(R.chat and f:IsShown() and bar.options:IsShown(), "opening cooldowns preserves a pending consumable report")
R.chat = nil
bar.options:Hide()
SlashCmdList.CGTBAR("hide")
f.tabs.cooldowns:Click()
check(bar.options:IsShown() and bar.frame:IsShown() and not f:IsShown(), "button re-enables a hidden bar")
bar.options:Hide()
SlashCmdList.CGTBAR("hide")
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
leader = true
check(not D:AssignRez(D.me, 20707) and D.me.rezTarget == other, "assign Soulstone to another group member")
check(not D:AssignRez(D.me, 20707) and not D.me.rezTarget, "repeat assignment clears Soulstone")
leader = false
n = #packets
event("BAG_UPDATE_COOLDOWN"); advance(2)
check(#packets == n, "unchanged item state does not generate extra traffic")
C_Container.GetItemCooldown = function(id) if id == 16896 then return GetTime(), 500, 1 end end
event("BAG_UPDATE_COOLDOWN"); advance(2)
check(row("soulstone").label == "8:20", "item cooldown")
do
    D.me.liveRez = nil
    local C = addon.Core
    local saved = C.db
    C.db = addon.Model.New()
    C.db.records[101] = {1,me,"Master-Realm",9,4,1}
    C.db.records[102] = {2,me,"Officer-Realm",2,2,1}
    assert(addon.Model.MergeStone(C.db,101,{3,me,"Master-Realm","Officer-Realm"}))
    D:UpdateStones()
    check(D.me.rezTarget == other,"saved plan maps to live group")
    online = true; event("UNIT_CONNECTION"); advance(1)
    local popup = D.stonePopup
    check(popup and popup:IsShown() and popup.target:GetText()=="Officer", "target coming online shows a private assignment")
    check(popup.drain.width == 314, "countdown starts full")
    advance(2); popup.scripts.OnUpdate(popup)
    check(popup.drain.width > 120 and popup.drain.width < 190, "countdown drains with time")
    advance(3)
    check(not popup:IsShown() and not D.stoneHide and not popup.scripts.OnUpdate, "popup expires without frame polling")
    event("READY_CHECK")
    check(not popup:IsShown(),"no ready check reminder on cooldown")
    C_Container.GetItemCooldown = function() return 0,0,1 end
    event("BAG_UPDATE_COOLDOWN"); advance(2)
    local timer = D.stoneHide
    event("BAG_UPDATE_COOLDOWN"); advance(2)
    check(popup:IsShown() and timer == D.stoneHide and popup.detail:GetText():find("ready to use"),"one brief reminder when the item returns")
    advance(3)
    local oldVisible, oldAuras = UnitIsVisible,C_UnitAuras
    UnitIsVisible = function() return true end
    C_UnitAuras = {GetAuraDataByIndex=function(_,i) if i==1 then return {spellId=20765} end end}
    event("READY_CHECK")
    check(not popup:IsShown(),"visible Soulstone suppresses ready check reminder")
    event("START_PLAYER_COUNTDOWN", other, 10); advance(0.25)
    check(not popup:IsShown(), "no pull reminder if the assigned target is covered")
    C_UnitAuras.GetAuraDataByIndex = function(unit,i)
        if unit=="raid1" and i==1 then return {spellId=20765,sourceUnit="player"} end
    end
    event("START_PLAYER_COUNTDOWN", other, 10); advance(0.25)
    check(not popup:IsShown(), "own active stone on someone else suppresses a pull reminder")
    C_UnitAuras.GetAuraDataByIndex = function() end
    event("START_PLAYER_COUNTDOWN", other, 10)
    event("CANCEL_PLAYER_COUNTDOWN"); advance(0.25)
    check(not popup:IsShown(), "cancelled pull cannot fire a delayed stone warning")
    event("START_PLAYER_COUNTDOWN", other, 10); advance(0.25)
    check(popup:IsShown() and popup.pull and popup.target:GetText()=="Officer" and popup.detail:GetText():find("Apply"),
        "pull reminds the warlock about the assigned target before combat")
    event("CANCEL_PLAYER_COUNTDOWN")
    check(not popup:IsShown(), "cancellation dismisses the active pull notice")
    D.me.rezTarget = nil
    D:Countdown(10); advance(0.25)
    check(popup:IsShown() and popup.target:GetText()=="No target assigned", "unassigned warlock receives a pull reminder too")
    D:Countdown(nil)
    D.me.rezTarget = other
    local countItem = C_Item.GetItemCount
    C_Item.GetItemCount = function() return 0 end
    D:Countdown(10); advance(0.25)
    check(not popup:IsShown(), "no pull notice without an item")
    D:Countdown(nil)
    C_Item.GetItemCount = countItem
    event("BAG_UPDATE_COOLDOWN"); advance(1.5)
    local config = CoolGuildToolsCharacterDB.cooldownBar
    config.enabled, config.layout = true, "bars"
    bar:Redraw()
    local cell = bar.frame.cells[1]
    check(cell.ability.key == 20707 and cell.recipient:IsVisible() and cell.recipient:GetText():find("Officer")
        and cell.name:GetText()=="Master" and cell.check:IsVisible(), "Soulstone assignment has its own label beside the timer")
    config.barHeight = 22
    bar:Redraw()
    check(cell.recipient:IsVisible() and cell.recipient:GetWidth() > 0 and cell.recipient:GetPoint()=="RIGHT"
        and cell.name:GetWidth()>cell.recipient:GetWidth(), "compact bars put the target by the timer and reserve more space for the warlock")
    cell.recipient.GetUnboundedStringWidth = function() return 48 end
    bar:Redraw()
    check(cell.recipient:GetWidth()==51 and cell.name:GetWidth()>100, "short target leaves remaining width to the caster")
    cell.recipient.GetUnboundedStringWidth = nil
    D.me.rezTarget = nil; bar:Refresh()
    check(not cell.recipient:IsShown(), "clearing assignment releases the recipient label on an unchanged timer")
    D.me.rezTarget = other
    config.barHeight,config.layout,config.enabled = 30,"horizontal",false
    bar:Redraw()
    UnitIsVisible,C_UnitAuras = oldVisible,oldAuras
    event("READY_CHECK")
    check(popup:IsShown() and popup.detail:GetText():find("ready"),"ready check uses a fresh stone reading")
    advance(4.9); check(popup:IsShown(),"popup stays up for five seconds")
    advance(0.1); check(not popup:IsShown(),"popup hides at five seconds")
    C.db = saved
    D:UpdateStones()
end
class, online = "DRUID", true
C_SpellBook.IsSpellKnown = function(id) if id == 20748 then return secret end return false end
C_SpellBook.IsSpellKnownOrInSpellBook = function(id) return id == 20747 end
values[20747] = {startTime = 0, duration = 0}
event("GROUP_ROSTER_UPDATE"); advance(1)
check(row("rebirth").label == "Ready", "an unreadable higher rank does not hide a lower spellbook match")
values[20747] = {startTime = GetTime(), duration = 1800, isEnabled = true}
n = #packets
for i = 1, 25 do event("SPELL_UPDATE_COOLDOWN") end
advance(0.5)
check(#packets == n+1 and row("rebirth").label == "30:00", "cooldown event recovers a hidden cast")
event("SPELL_UPDATE_COOLDOWN"); advance(1)
check(#packets == n+1, "unchanged cooldown updates are silent")
event("UNIT_SPELLCAST_SUCCEEDED", "raid2", "visible", 10278)
check(row("protection").label == "~5:00", "first visible cast from a player with no addon report")
receive("")
check(row("protection").label == "~5:00", "empty spell snapshot cannot erase a running estimate")
advance(1.1); receive("1022:75:90:c")
check(row("protection").label == "1:15" and not row("protection").estimate, "owner report replaces the estimated duration")
SlashCmdList.CGTCD()
check(not f:IsShown() and bar.options:IsShown() and bar.frame:IsShown(), "shortcut opens the settings and bar directly")
local hud, opts = bar.frame, bar.options
local config = CoolGuildToolsCharacterDB.cooldownBar
check(hud and opts:IsShown() and #opts.choices == 20 and hud.count == 2, "bar settings show all abilities and core defaults")
check(opts.alerts.castAlerts:GetChecked() and opts.alerts.castWhispers:GetChecked() and opts.alerts.castSay:GetChecked()
    and not opts.alerts.extraAlerts:GetChecked(), "say and whisper enabled independently of extra group messages")
opts.alerts.castSay:Click()
check(config.castSay == false and opts.alerts.castWhispers:GetChecked(), "disabling say keeps whispers")
opts.alerts.castSay:Click()
opts.alerts.castAlerts:Click()
check(config.castAlerts == false and not opts.alerts.extraAlerts:IsEnabled() and opts.alerts.castWhispers:GetChecked(),
    "whispers independent of group announcement setting")
opts.alerts.castAlerts:Click()
opts.alerts.castWhispers:Click()
check(config.castWhispers == false and opts.alerts.extraAlerts:IsEnabled(), "character can silence whispers")
opts.alerts.castWhispers:Click()
check(hud.cells[1].ability.key == 20484 and hud.cells[2].ability.key == 1022 and hud.cells[2].clock:GetText() == "75",
    "stable player and ability identity with timer inside the icon")
check(not hud.cells[2].shade and hud.cells[2].clock.fontSize == 26 and hud.cells[2].clock.fontFlags == "THICKOUTLINE",
    "icon countdown is large and outlined without a background strip")
check(hud.cells[1].clock:GetText() == "30m" and hud.cells[1].clock.fontSize == 17, "long timers use compact minutes")
do
    local function assign()
        R:Receive("CGTRaid1", "A1|" .. other .. "|" .. me .. "|" .. other, D.members.channel, "Officer-Realm")
    end
    leader = true
    assign()
    check(not D.me.rezTarget, "nonleader assignment ignored")
    leader = false
    assign()
    check(D.me.rezTarget == other and hud.cells[1].assigned:IsShown(), "leader assignment marks Rebirth")
    R:Receive("CGTRaid1", "A1|" .. other .. "|" .. me .. "|-", D.members.channel, "Officer-Realm")
    check(not D.me.rezTarget and not hud.cells[1].assigned:IsShown(), "leader can clear Rebirth")
end
opts.toggles.names:Click()
check(not hud.cells[1].name:IsShown() and not config.names, "icon-only mode")
opts.choices[7]:Click()
check(hud.count == 1 and not config.selected[1022], "toggle a single spell")
opts.choices[7]:Click()
hud.cells[1].scripts.OnMouseWheel(nil, 2)
check(config.size == 48 and hud:GetScale() > 1, "wheel resizing")
check(opts.size:GetValue() == 48 and opts.size.valueLabel:GetText() == "109%", "scale slider follows the wheel")
opts.size:SetValue(66)
check(hud:GetScale() == 1.5 and opts.size.valueLabel:GetText() == "150%", "scale slider applies immediately")
opts.gap:SetValue(0)
local function offsets(i)
    local _, x, y = hud.cells[i]:GetPoint()
    return x, y
end
check(offsets(2) - offsets(1) == 44 and not opts.gap.fill:IsShown(), "zero spacing makes icons touch")
opts.layouts.vertical:Click()
check(hud.cols == 1 and hud.rows == 2 and select(2, offsets(2)) == -44, "vertical fills from the top")
check(hud.cells[2].clock:GetText() == "75" and hud.cells[2].clock.fontSize == 26, "vertical icons also show large seconds")
opts.columns:SetValue(1)
check(hud.cols == 2 and config.verticalRows == 1, "vertical respects per-column setting")
config.layout, config.listRows = "list", 11
bar:Redraw()
check(not opts.layouts.list and config.layout == "bars" and config.barRows == 11 and not config.listRows
    and hud.rows == 2 and not hud.cells[1].name:IsShown(), "list migrates to bars with wrap and name preferences")
local bop = hud.cells[2]
do
    local chat, oldSend = {}, C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage = function(text, channel, _, target) chat[#chat+1] = {text,channel,target} end
    local function click(cell)
        cell.scripts.OnMouseDown(cell,"LeftButton")
        cell.scripts.OnMouseUp(cell,"LeftButton")
    end
    click(hud.cells[1])
    bop.scripts.OnMouseDown(bop,"LeftButton")
    bop.scripts.OnLeave(bop)
    bop.scripts.OnMouseUp(bop,"LeftButton")
    check(#chat == 0, "self and cancelled clicks stay quiet")
    click(bop); click(bop)
    check(#chat == 1 and chat[1][1]:find("has requested BOP$") and chat[1][2]=="WHISPER"
        and chat[1][3]==bop.member.name, "normal click only whispers once")
    C_ChatInfo.SendChatMessage = oldSend
end
check(bop.track:IsShown() and bop.track:GetWidth() == 208 and bop.edge:IsShown(), "migrated bar shows progress")
check(paladinFill(bop) and bop.edge.color[1] > bop.edge.color[3]
    and hud.cells[1].fill.color[2] > hud.cells[1].fill.color[3], "BoP uses paladin pink and Rebirth uses druid orange")
opts.toggles.names:Click()
check(bop.name.color[2] == 1 and bop.clock.color[1] == 1, "white text contrasts with class fill")
check(hud.cells[1].name:GetPoint() == "LEFT" and hud.cells[1].name:GetText() == hud.cells[1].member.display
    and hud.cells[2].clock:GetPoint() == "RIGHT" and hud.cells[2].clock:GetText() == "1:15"
    and hud.cells[2].clock.fontSize == 12 and hud.cells[2].clock.fontFlags == "", "bars restore original font and exact timers")
do
    local member, lines, addLine = bop.member, {}, GameTooltip.AddLine
    local name, display = member.name, member.display
    member.name, member.display = "Elin Moon", "Elin Moon"
    bar:Redraw()
    check(bop.name:GetText() == "Elin", "bars keep the first name when the roster disambiguates a player")
    GameTooltip.AddLine = function(_, line) lines[#lines+1] = line end
    bop.scripts.OnEnter()
    bop.scripts.OnLeave()
    GameTooltip.AddLine = addLine
    check(lines[1] == "Blessing of Protection" and lines[2]:find("Elin Moon", 1, true),
        "hover keeps the full player and spell name")
    member.name, member.display = name, display
    bar:Redraw()
end
opts.barHeight:SetValue(40); opts.timerSize:SetValue(17); opts.fillOpacity:SetValue(50)
check(bop:GetHeight() == 40 and bop.track:GetWidth() == 198 and bop.icon:GetHeight() == 36 and bop.fill:GetHeight() == 36
    and select(2, offsets(2)) == -40 and bop.clock.fontSize == 17 and bop.fill.color[4] == 0.5,
    "bar height, timer size and opacity apply together at 150%")
opts.barHeight:SetValue(30); opts.timerSize:SetValue(12); opts.fillOpacity:SetValue(72)
opts.layouts.bars:Click()
check(opts.length:IsVisible() and bop:GetWidth() == 240 and bop:GetHeight() == 30
    and hud.rows == 2 and bop.fill:IsShown() and bop.fill:GetHeight() == 26 and bop.edge:GetHeight() == 26,
    "bars use stacked rows with a separate width control")
receive("1022:239:240:c"); bar:Refresh()
check(bop.clock:GetText() == "3:59" and bop.track:IsVisible() and bop.edge:IsVisible() and bop.fill:GetWidth() >= 2,
    "four-minute cooldown has a visible leading edge at 3:59")
receive("1022:120:240:c"); bar:Refresh()
check(bop.fill:GetWidth() == 104, "halfway through four-minute cooldown")
receive("1022:75:90:c"); bar:Refresh()
opts.length:SetValue(302)
check(bop:GetWidth() == 302 and math.abs(bop.fill:GetWidth() - 45) < 0.001 and hud:GetScale() == 1.5
    and bop.clock:GetText() == "1:15", "75 seconds left of 90 fills one sixth without rescaling text")
opts.drain:Click()
check(bop.fill:GetWidth() == 225 and config.drain, "drain shows the remaining five sixths")
opts.columns:SetValue(1)
check(hud.cols == 2 and offsets(2)-offsets(1) == 302 and config.verticalRows == 1, "bar wrapping is independent")
opts.toggles.names:Click()
check(bop:GetWidth() == 302 and not bop.name:IsShown() and bop.fill:IsShown(), "icon and timer retain the chosen length")
opts.toggles.names:Click()
opts.fill:Click()
local originalTime = GetTime
GetTime = function() return originalTime() + 1/60 end
hud.scripts.OnUpdate(hud)
check(math.abs(bop.fill:GetWidth() - 45.05) < 0.001, "a single 60 Hz frame advances a fractional pixel")
GetTime = function() return originalTime() + 0.4 end
hud.scripts.OnUpdate(hud)
check(math.abs(bop.fill:GetWidth() - 46.2) < 0.001 and bop.clock:GetText() == "1:15", "progress moves between whole-second labels")
GetTime = originalTime
opts.layouts.horizontal:Click()
check(not opts.barHeight:IsShown() and not opts.timerSize:IsShown() and not opts.fillOpacity:IsShown(), "icon settings hide bar controls")
check(not bop.fill:IsShown() and not bop.track:IsShown() and not bop.edge:IsShown() and not hud.scripts.OnUpdate,
    "icons release progress and animation")
check(opts.columns:GetValue() == 16 and hud.cells[2].clock:GetPoint() == "CENTER"
    and hud.cells[2].clock:GetText() == "75" and hud.cells[2].clock.fontSize == 26, "restores horizontal wrapping and overlay timers")
opts.reset:Click()
check(config.gap == 2 and config.names and config.verticalRows == 40 and config.selected[1022], "reset preserves spells")
check(config.length == 240 and config.barRows == 10 and not config.drain, "reset also restores bar controls")
opts.toggles.names:Click()
opts.size:SetValue(48)
local cursor, rootScale = GetCursorPosition, UIParent:GetScale()
UIParent:SetScale(0.77)
local function topLeft()
    local x, y, _, h = hud:GetRect()
    return x * hud:GetEffectiveScale(), (y+h) * hud:GetEffectiveScale()
end
local startX, startY = topLeft()
local x, y = startX + 54, startY - 13
GetCursorPosition = function() return x, y end
hud.cells[1].scripts.OnDragStart()
x, y = x + 120, y - 70
hud.scripts.OnUpdate(hud)
local function at(dx, dy)
    local a, b = topLeft()
    return math.abs(a-startX-dx) < 0.001 and math.abs(b-startY-dy) < 0.001
end
check(at(120,-70), "physical movement preserves grab offset under fractional UI and bar scaling")
local held = D.members[2]
held.online = false
bar:Refresh()
check(at(120,-70) and hud.count == 2, "roster refresh cannot pull the bar away during a drag")
x, y = x - 11, y + 23
hud.cells[1].scripts.OnDragStop()
check(at(109,-47) and hud.count == 1 and not hud.scripts.OnUpdate and config.x and config.y,
    "release saves the final cursor position, applies roster changes and stops animation")
held.online = true
bar:Refresh()
check(at(109,-47) and hud.count == 2, "refresh keeps the saved anchor")
GetCursorPosition = cursor
UIParent:SetScale(rootScale)
bar:Adjust("columns", -15)
check(hud.cols == 1 and hud:GetHeight() == 90, "bar wraps to a vertical stack without a trailing gap")
opts.toggles.locked:Click()
check(not hud.grip:IsShown() and config.locked, "click-through lock removes the handle")
opts:Hide(); R:Close()
check(hud:IsShown() and bar.timer and not f:IsShown(), "independent of the raid panel")
opts.layouts.bars:Click()
online = secret
event("UNIT_CONNECTION"); advance(1)
check(hud.count == 2 and bop.estimated and bop.clock:GetText() == "1:14" and not R:Members()[2].online,
    "hidden connection data keeps the known cooldown on screen without authorizing live actions")
locked = true; combat = true; event("ADDON_RESTRICTION_STATE_CHANGED")
online = true
advance(9)
check(hud.cells[2].clock:GetText() == "1:05" and hud.cells[2].estimated, "frozen reports count down rather than resetting")
check(paladinFill(bop) and bop.edge.color[2] == 0.78 and bop.clock.color[2] == 0.74
    and math.abs(bop.fill:GetWidth() - 208*25/90) < 0.01, "estimates keep class fill with amber edge and timer")
event("UNIT_AURA", "raid1", {addedAuras = {{spellId = 10278, sourceUnit = "raid2", isHelpful = true, expirationTime = GetTime()+8, duration = 10}}})
check(row("protection").label == "~1:28", "a visible aura belongs to its caster and uses elapsed time")
event("UNIT_AURA", "raid1", {addedAuras = {{spellId = secret, sourceUnit = "raid2", isHelpful = true}, secret}})
check(row("protection").label == "~1:28", "restricted aura is ignored")
event("PLAYER_LOGOUT")
check(CoolGuildToolsCharacterDB.raidTimers[other][1022] and not bar.timer and not hud:IsShown(), "save running cooldowns only on logout")
advance(5)
event("PLAYER_ENTERING_WORLD"); advance(1)
local restored = row("protection")
check(restored.estimate and math.abs(restored.timer.finish - GetTime() - 82) <= 1 and hud:IsShown() and hud.cols == 1,
    "restore a running estimate within one server tick and retain bar layout after reload")
locked = false; combat = false; event("ADDON_RESTRICTION_STATE_CHANGED")
receive("1022:0:90:r"); advance(1)
check(hud.cells[2].check:IsShown() and hud.cells[2].status == "Ready", "fresh report replaces restored estimate")
check(bop.fill:IsShown() and bop.fill:GetWidth() == 208 and paladinFill(bop) and not bop.edge:IsShown(),
    "confirmed ready retains class color under the green check")
receive("1022:1:90:e"); bar:Refresh()
advance(2); bar:Refresh()
check(not bop.fill:IsShown() and not bop.check:IsShown() and bop.clock:GetText() == "~Ready",
    "expired estimate remains distinct from confirmed green readiness")
receive("1022:0:90:r"); bar:Refresh()
check(bop.check:IsShown() and bop.fill:IsShown(), "fresh readiness restores the bar after expiry")
opts.layouts.vertical:Click()
check(bop.check:IsShown() and bop.clock:GetText() == "", "confirmed readiness shows only the check")
receive("1022:100:300:c"); bar:Refresh()
check(bop.clock:GetText() == "2m", "100 seconds rounds up to compact minutes")
receive("1022:99:300:e"); bar:Refresh()
check(bop.clock:GetText() == "99" and bop.estimated and bop.clock.color[2] == 0.74, "estimated seconds retain amber")
receive("1022:0:300:r"); receive("1022:0:0:u"); bar:Refresh()
check(bop.clock:GetText() == "~OK" and bop.estimated and not bop.check:IsShown() and not bop.shade,
    "unreadable update preserves last-known availability without a green check")
local oldUnitClass = UnitClass
UnitClass = function(unit) if own(unit) then return oldUnitClass(unit) end return "Druid", "DRUID" end
event("GROUP_ROSTER_UPDATE"); advance(1)
receive("20484:0:1800:r")
R:Receive("CGTRaid1","D2|"..other.."|"..time().."|5209:210:600:c", D.members.channel, "Officer-Realm")
advance(1)
check(hud.cells[1].ability.key == 20484 and hud.cells[2].ability.key == 20484 and
    hud.cells[1].member.guid ~= hud.cells[2].member.guid and hud.cells[1].check:IsShown() ~= hud.cells[2].check:IsShown(),
    "each druid has a separate Rebirth icon and readiness")
check(row("roar").label == "3:29", "supplemental timers are received")
receive("20484:0:1800:r")
check(row("roar").label == "3:29", "base report preserves additional spells")
do
    local peer = hud.cells[1].member.guid == other and hud.cells[1] or hud.cells[2]
    receive("20484:0:1200:r")
    combat, locked = true, true
    event("ADDON_RESTRICTION_STATE_CHANGED"); bar:Refresh()
    check(peer.clock:GetText() == "~OK" and not peer.icon.desaturated and peer.estimated, "combat retains reported Rebirth")
    opts.layouts.bars:Click()
    check(peer.clock:GetText() == "~Ready" and peer.fill:IsShown() and not peer.check:IsShown(), "bars distinguish last ready from unknown")
    local oldAlt, oldLock = IsAltKeyDown, config.locked
    IsAltKeyDown, config.locked = function() return true end, false
    local before = #packets
    peer.scripts.OnMouseUp(peer,"LeftButton")
    check(peer.clock:GetText() == "20:00" and peer.estimated and #packets == before, "manual use is local and uses the player's duration")
    IsAltKeyDown, config.locked = oldAlt, oldLock
    locked = false
    receive("20484:0:1200:r")
    receive("20484:0:1800:u")
    receive(""); bar:Refresh()
    check(peer.status == "Last ready", "partial combat spellbook keeps last ready")
    locked = true
    event("UNIT_SPELLCAST_SUCCEEDED","raid2","rebirth",20748); bar:Refresh()
    check(peer.clock:GetText() == "20:00" and peer.estimated, "visible Rebirth starts the last reported duration while chat is locked")
    combat, locked = false, false
    opts.layouts.vertical:Click()
end
SlashCmdList.CGTBAR("hide")
check(not bar.timer and not hud:IsShown(), "hide releases bar timer")
SlashCmdList.CGTBAR("show")
check(hud:IsShown() and config.locked, "show restores preferences")
local activeTimer = D.byGuid[me].spells[20484]
event("PLAYER_LEAVING_WORLD")
check(not hud:IsShown() and not bar.timer and not hud.scripts.OnUpdate, "loading screen stops the floating display")
zone = "none"; event("PLAYER_ENTERING_WORLD"); advance(1)
check(not hud:IsShown() and not bar.timer and config.enabled and D.byGuid[me].spells[20484] == activeTimer,
    "outdoor raid hides the bar without clearing the cooldown or preference")
SlashCmdList.CGTBAR("show")
check(not hud:IsShown() and not bar.timer, "show arms the bar for the next instance")
SlashCmdList.CGTBAR()
check(hud:IsShown() and not hud.cells[1].member and not bar.timer and hud.scripts.OnUpdate
    and hud.cells[1].clock:GetText() == "10" and hud.cells[1].icon.desaturated,
    "outdoor icon preview shows a timed grayscale sample even in a raid")
opts:Hide()
check(not hud:IsShown(), "outdoor preview ends immediately when settings close")
zone = "pvp"; event("ZONE_CHANGED_NEW_AREA")
check(hud:IsShown() and bar.timer and hud.cells[1].member, "battleground entry restores the live bar")
opts.zones.bgs:Click()
check(not hud:IsShown() and not bar.timer, "disable battlegrounds independently")
zone = secret; event("ZONE_CHANGED_NEW_AREA")
check(not hud:IsShown() and not bar.timer, "unreadable instance type cannot expose the bar")
zone = "party"; instance = false; raid = false
event("PLAYER_ENTERING_WORLD"); advance(1)
check(hud:IsShown() and bar.timer and D.members.channel == "PARTY", "premade dungeon uses location rather than matchmaking")
opts.zones.dungeons:Click()
check(not hud:IsShown(), "disable dungeons")
opts.zones.dungeons:Click()
zone = "none"; event("ZONE_CHANGED_NEW_AREA")
check(not hud:IsShown() and not bar.timer and not hud.cells[1].member, "grouped outdoor party releases display state")
SlashCmdList.CGTBAR("hide")
zone = "raid"; instance = true; raid = true
event("PLAYER_ENTERING_WORLD"); advance(1)
check(not hud:IsShown() and not bar.timer and not config.enabled, "manual hide still wins on instance entry")
SlashCmdList.CGTBAR("show")
check(hud:IsShown() and bar.timer and config.locked, "raid instance shows the enabled bar with saved settings")
opts.zones.raids:Click()
check(not hud:IsShown(), "disable raids")
opts.zones.raids:Click()
known[5209] = true
C_SpellBook.IsSpellKnownOrInSpellBook = function(id) return id == 20747 or id == 5209 end
values[5209] = {startTime=GetTime(),duration=600,isEnabled=true}
n = #packets
event("SPELLS_CHANGED"); advance(1)
local main, extra = D.me.lastMessage
for i = n+1, #packets do
    local data = packets[i][1]
    if data:match("^D1|") then main = data elseif data:match("^D2|") then extra = data end
end
check(extra and extra:match("^D2|.+|5209:%d+:600:c$") and main and not main:find("5209:",1,true),
    "new spells use a separate packet so older clients can read the original set")
SlashCmdList.CGTBAR()
local original = D.members
D.members = {}
for i = 1, 40 do
    D.members[i] = {online=true, class="DRUID", display="Druid" .. i, spells={}}
end
bar:Adjust("size", 80)
check(hud.count == 80 and hud:GetHeight() * hud:GetScale() <= UIParent:GetHeight()
    and hud:GetWidth()*hud:GetScale() <= UIParent:GetWidth(), "large raid automatically wraps within screen bounds")
opts.layouts.bars:Click()
opts.length:SetValue(182)
opts.toggles.names:Click()
opts.gap:SetValue(20)
check(hud.count == 80 and hud:GetHeight()*hud:GetScale() <= UIParent:GetHeight()
    and hud:GetWidth()*hud:GetScale() <= UIParent:GetWidth(), "oversized named bars fit on screen")
check(offsets(hud.rows+1) == offsets(1) + 202 and select(2,offsets(hud.rows+1)) == 0,
    "bars wrap from top to bottom like successive raid columns")
opts.length:SetValue(440)
check(hud.cells[1]:GetWidth() == 440 and hud:GetWidth()*hud:GetScale() <= UIParent:GetWidth()
    and hud:GetHeight()*hud:GetScale() <= UIParent:GetHeight() and not hud.scripts.OnUpdate,
    "unreported players at maximum bar length fit without idle animation")
opts:Hide()
D.members = original
bar:Refresh()
check(not hud.cells[80]:IsShown() and not hud.cells[80].member, "unused cell releases player references")
count = 0; event("GROUP_LEFT"); advance(1); n = #packets; advance(60)
check(not D.me and not D.heartbeat and #packets == n and not next(D.byGuid), "no solo timer or stale roster")
check(not bar.timer and not hud:IsShown(), "leaving the group hides the standalone bar")
SlashCmdList.CGTBAR()
check(hud:IsShown() and hud.count == 5 and not hud.cells[1].check:IsShown() and hud.cells[1].icon.desaturated
    and hud.cells[1].clock:GetText() == "0:10" and hud.cells[2].check:IsShown() and not hud.cells[2].icon.desaturated
    and opts.title:GetText():find("Preview"), "preview distinguishes cooldowns and readiness")
check(hud.scripts.OnUpdate and opts.length:GetValue() == 440 and not bar.timer, "solo preview animates without live scans")
local sample = GetTime() + 1
GetTime = function() return sample end
hud.scripts.OnUpdate(hud)
check(math.abs(hud.cells[1].fill:GetWidth()-40.8) < 0.001 and hud.cells[1].clock:GetText() == "0:09", "preview matches one second of fill")
opts.drain:Click()
check(math.abs(hud.cells[1].fill:GetWidth()-367.2) < 0.001, "preview reverses without restarting")
sample = sample + 1
hud.scripts.OnUpdate(hud)
check(math.abs(hud.cells[1].fill:GetWidth()-326.4) < 0.001 and hud.cells[2].clock:GetText() == "0:10"
    and hud.cells[2].icon.desaturated, "drain moves toward empty and ready icons cycle to gray")
local selections = config.selected
config.selected = {[642]=true, [1022]=true, [10060]=true}
opts.fillOpacity:SetValue(100)
bar:Redraw()
check(paladinFill(hud.cells[1]) and paladinFill(hud.cells[2]) and hud.cells[1].fill.color[4] == 1,
    "Divine Shield and BoP have matching pink preview fills at full opacity")
check(hud.cells[1].name:GetText() == "Whitepill" and hud.cells[2].name:GetText() == "Whitepill"
    and hud.cells[3].name:GetText() == "Zamba", "preview groups spells under commemorative names by class")
check(hud.cells[3].fill.color[1] < 0.5 and hud.cells[3].fill.color[1] == hud.cells[3].fill.color[3],
    "priest fill is shaded for text contrast")
config.selected = {[20608]=true}
bar:Redraw()
check(hud.cells[1].fill.color[1] == 0 and hud.cells[1].fill.color[3] > hud.cells[1].fill.color[2],
    "reused paladin row repaints with shaman blue")
check(hud.cells[1].inset[1]:IsVisible() and hud.cells[1].inset[1].color[3] == 1 and #hud.cells[1].inset == 4
    and opts.choices[17].inset[1]:IsVisible(), "Reincarnation gets blue inset on tracker and choice")
do
    local names = {DRUID="Tunasalad", PALADIN="Whitepill", ROGUE="Jumpscared",
        SHAMAN="Fuzed", WARRIOR="Eldior", WARLOCK="Zekali", MAGE="Derane", HUNTER="Device", PRIEST="Zamba"}
    for _, ability in ipairs(D.abilities) do config.selected[ability.key] = true end
    for _, layout in ipairs({"horizontal", "vertical", "bars"}) do
        opts.layouts[layout]:Click()
        for i, ability in ipairs(D.abilities) do
            check(hud.cells[i].name:GetText() == names[ability.class] and not hud.cells[i].member,
                layout .. " preview name for " .. ability.label)
        end
    end
    opts.alpha:Click()
    check(hud.cells[1].ability.key == 1022 and D.abilities[1].key == 20484, "alphabetical display leaves protocol unchanged")
    local oldCursor, oldSet = GetCursorPosition, SetCursor
    local x, cursor = 10
    GetCursorPosition = function() return x, 20 end
    SetCursor = function(v) cursor = v end
    local source, target = opts.choices[1], opts.choices[8]
    local swapped = hud.cells[8].ability.key
    check(not source.scripts.OnMouseWheel, "scrolling cannot change spell order")
    source.scripts.OnMouseDown(source,"LeftButton")
    x = 12; opts.scripts.OnUpdate(opts)
    check(not cursor and not opts.ghost, "normal click stays armed")
    x = 13; target.hover = true; opts.scripts.OnUpdate(opts)
    check(cursor == "UI_MOVE_CURSOR" and opts.ghost:IsShown() and target.drop:IsShown()
        and source:GetAlpha() < 0.5 and config.order[1] == 1022, "suspended spell and target preview")
    source.scripts.OnDragStop(source); source:Click()
    check(hud.cells[8].ability.key == 1022 and config.order[1] == swapped and config.selected[swapped]
        and not cursor and not opts.scripts.OnUpdate and not target.drop:IsShown(), "swap preserves selection")
    target.hover = false
    source.scripts.OnMouseDown(source,"LeftButton")
    x = 40; opts.scripts.OnUpdate(opts); source.scripts.OnMouseUp(source,"LeftButton")
    check(not opts.ghost:IsShown() and not cursor and config.order[1] == swapped, "outside drop cancels")
    source.scripts.OnMouseDown(source,"LeftButton")
    x = 60; opts.scripts.OnUpdate(opts); opts:Hide()
    check(not opts.scripts.OnUpdate and not cursor and source:GetAlpha() == 1, "closing cancels spell drag")
    opts:Show()
    GetCursorPosition, SetCursor = oldCursor, oldSet
    config.order = nil
    for _, b in pairs(opts.styles) do b:Click() end
    check(hud.cells[1].clock.fontPath:find("ARIALN") and hud.cells[1].fill.texture:find("StatusBar"), "style controls update pooled cells")
    config.face, config.surface, config.ink, config.back, config.outline = nil,nil,nil,nil,nil
end
config.selected = selections
bar:Redraw()
check(hud.cells[1].ability.key == 20484 and not hud.cells[1].inset[1]:IsShown(), "Rebirth clears recycled blue border")
GetTime = originalTime
opts:Hide()
check(not hud.scripts.OnUpdate and not hud:IsShown(), "closing preview stops animation")
SlashCmdList.CGTBAR()
config.layout, config.columns, config.gap = nil, 1, nil
bar:Redraw()
check(config.layout == "vertical" and config.gap == 2 and config.locked, "legacy one-column layout migrates to vertical")
opts.toggles.locked:Click()
hud.grip.scripts.OnDragStart()
opts:Hide()
check(not hud:IsShown() and not hud.scripts.OnUpdate and not hud.grabX, "closing preview mid-drag releases tracking")
print("PASS raid cooldowns: " .. checks .. " checks")
assert(loadfile("raid_teams/tests/cooldown_peers.lua"))(addon, advance)
