local ctx = ...
local C, M, UI, cf = ctx.C, ctx.M, ctx.addon.UI, ctx.cf
local checks = 0
local function check(v, why) checks = checks + 1; assert(v, why) end
cf.SetDisplayMode = ctx.nativeGuard(cf.SetDisplayMode)
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show(); UI:OpenTeams()
UI.browser.search:SetText("Guest Friend"); UI.browser.addGuest:Click()
local f = UI.guestDialog
check(f:IsVisible() and f.edit:GetText() == "Guest Friend" and f.edit.focus, "Add guest opens a focused form prefilled from the guild search")
f.edit:SetText("  Guest Friend  "); f.save:Click()
check(f:IsShown() and f.error:GetText():find("class", 1, true) and M.Count(C.db, 1) == 0, "guest class must be chosen without guessing Warrior")
f.class:Choose(1); f.save:Click()
local name = "Guest Friend-Realm"
check(C.db.records[101][3] == name and C.db.records[101][4] == 1 and not C:Resolve(name),
    "manual guest is saved without inserting a fake guild member")
check(not f:IsShown() and not f.db and f.edit:GetText() == "" and UI.draft and UI.inspector.name:GetText():find("Guest", 1, true),
    "adding drops the form's temporary context and opens that guest's assignment editor")
check(UI.inspector.role.enabled and not UI.inspector.auto, "officers can edit guest roles without a spec-request button")
UI.inspector.role.buttons[3]:Click(); UI.inspector.spec.buttons[2]:Click()
check(C.db.records[101][5] == 3 and C.db.records[101][6] == 2 and UI.rows[1].icon:GetTexture() == M.SpecIcon(1, 2),
    "guest role and specialization save and display through the normal inspector")
check(UI.rows[1]:GetAlpha() == 1, "a guest row is fully readable")
UI:Move(3)
check(C.db.records[101][3] == "" and C.db.records[111][3] == name, "moving a guest clears the previous slot")
check(C:SaveSlot(2, 1, name, 1, 0, 0, true) and C:SetRole(name, 2), "the same guest can raid in another team and have a shared role")
check(C.db.records[111][5] == 2 and C.db.records[201][5] == 2 and C:RoleFor(name) == 2,
    "guest role edits update all their existing assignments using ordinary roster sync")
check(next(C.db.roles) == nil and next(C.db.professions) == nil, "guests do not pollute GUID-based guild ledgers")
UI:CloseEditor(); UI:Refresh(); UI.browser.search:SetText("guest friend"); UI.browser.addGuest:Click()
f.class:Choose(1); f.save:Click()
check(f:IsShown() and f.error:GetText():find("already", 1, true) and M.Count(C.db, 1) == 1, "guest entry detects duplicates case-insensitively without moving the existing assignment")
f.cancel:Click()
local frameCount = #ctx.frames
UI.browser.addGuest:Click(); check(#ctx.frames == frameCount, "the guest form is reused")
UI.teamButtons[2]:Click(); f.save:Click()
check(not f:IsShown() and not f.db and M.Count(C.db, 2) == 1, "switching teams cancels stale guest submission")
UI.teamButtons[1]:Click()
local before = M.Digest(C.db)
for _, bad in ipairs({"", "Bad|link", "Bad123", "Bad/Name", "Name-Realm-", "Name--Realm", "Bad\nName"}) do
    check(not C:SaveSlot(1, 2, bad, 1, 0, 0, true) and M.Digest(C.db) == before, "malformed guest input cannot change the roster")
end
check(C:GuestName(" Guest   Friend - Other Realm ") == "Guest Friend-OtherRealm", "display-name spaces and explicit realm formatting are normalized")
ctx.advance(8)
local receiving = M.New()
for _, message in ipairs(ctx.messages) do
    local fields = M.Split(message[2])
    if fields and fields[1] == "R" then
        M.Merge(receiving, tonumber(fields[3]), {tonumber(fields[4]), fields[5], fields[6], tonumber(fields[7]), tonumber(fields[8]), tonumber(fields[9])})
    end
end
check(receiving.records[111][3] == name and receiving.records[111][5] == 2 and receiving.records[201][3] == name,
    "a receiving guild client reconstructs guests with the existing packet format")
check(M.Load(receiving).records[111][3] == name, "guests survive saved-data validation and reload")
local duplicateCopy = M.Load(receiving)
M.Edit(duplicateCopy, C.me.guid, 112, name:lower(), 1, 2, 0)
local _, _, duplicates = M.Count(duplicateCopy, 1)
check(duplicates == 1, "concurrent case-only duplicate guest entries are flagged in the team summary")
local officer = C.me
C.me = C:Resolve("Raider"); UI:Refresh(); UI:RequestGuest()
check(not f:IsShown() and not UI.browser.addGuest.enabled and not C:SetRole(name, 1)
    and not C:SaveSlot(1, 2, "Intruder-Realm", 1, 0, 0, true), "non-officers cannot add or edit guests")
C.me = officer
UI.teamButtons[3]:Click()
for slot = 1, M.SLOTS do
    if slot ~= 14 and slot ~= 15 then M.Edit(C.db, C.me.guid, 300 + slot, "Existing" .. slot, 8, 3, 0) end
end
UI:SelectGroup(1); UI.browser.search:SetText("Outside Raider"); UI.browser.addGuest:Click()
f.class:Choose(8); f.save:Click()
check(C.db.records[314][3] == "Outside Raider-Realm" and UI.selectedGroup == 3 and UI.selectedSlot == 14,
    "guests use the closest available slot after full groups and open directly in their editor")
local globals = {"UnitGUID", "UnitFullName", "IsInRaid", "IsInGroup", "GetNumGroupMembers", "GetRaidRosterInfo", "SetRaidSubgroup", "SwapRaidSubgroup", "RegionalUniqueNamesEnabled", "GetUnitName"}
local originals, guestGroup, moves = {}, 1, 0
for _, key in ipairs(globals) do originals[key] = _G[key] end
UnitGUID = function(unit) return unit == "raid2" and "Player-9-GUEST" or officer.guid end
UnitFullName = function(unit)
    if unit == "raid2" then return "outside raider", "Realm" end
    return "Master", "Realm"
end
IsInRaid = function() return true end
IsInGroup = function(category) return not category end
GetNumGroupMembers = function() return 2 end
GetRaidRosterInfo = function(index) return "Fallback name", 0, index == 2 and guestGroup or 1 end
SetRaidSubgroup = function(index, group) assert(index == 2); guestGroup = group; moves = moves + 1 end
SwapRaidSubgroup = function() error("guest fixture has free destination slots") end
assert(ctx.addon.Grouping:Start(3)); ctx.advance(1)
check(guestGroup == 3 and moves == 1 and not C:Resolve("Outside Raider-Realm"),
    "production grouping matches an outside guest through raid UnitFullName, without fake guild membership")
ctx.addon.Grouping:Stop()
-- Forever supplies a surname in the second return, even when the first
-- name is shared with another player in the same raid.
local groups = {2,1,1}
local live = {{"Master","Guild",officer.guid}, {"Outside","Raider","Player-9-GUEST"}, {"Outside","Other","Player-9-OTHER"}}
M.Edit(C.db, officer.guid, 301, officer.name, 1, 3, 0)
local function entry(unit) return live[tonumber(unit:match("raid(%d+)")) or 1] end
UnitGUID = function(unit) return entry(unit)[3] end
UnitFullName = function(unit) local p = entry(unit); return p[1],p[2] end
GetNumGroupMembers = function() return #live end
GetRaidRosterInfo = function(index) return live[index][1],0,groups[index] end
SetRaidSubgroup = function(index, group) assert(index ~= 3); groups[index] = group end
RegionalUniqueNamesEnabled = function() return true end
local grouping = ctx.addon.Grouping
assert(grouping:Start(3)); ctx.advance(1)
check(groups[1] == 1 and groups[2] == 3 and groups[3] == 1, "mix guild GUIDs and split Forever guest names without moving a namesake")
RegionalUniqueNamesEnabled = nil
GetUnitName = function(unit) local p = entry(unit); return p[1].." "..p[2] end
groups[2] = 2; grouping:Wake(); ctx.advance(1)
check(groups[2] == 3, "full display name confirms the surname when the regional flag is unavailable")
GetUnitName = nil
GetRaidRosterInfo = function(index) return live[index][1].." "..live[index][2],0,groups[index] end
groups[2] = 2; grouping:Wake(); ctx.advance(1)
check(groups[2] == 3, "native roster can also confirm the split surname")
RegionalUniqueNamesEnabled = function() return true end
GetRaidRosterInfo = function(index) return live[index][1],0,groups[index] end
groups[2], live[2][2] = 2, nil
grouping:Wake(); ctx.advance(1)
check(groups[2] == 2 and grouping.status:find("unmatched guests",1,true), "incomplete guest name waits without claiming success")
live[2][2] = "Raider"
for _, frame in ipairs(ctx.frames) do
    if frame.events.UNIT_NAME_UPDATE and frame.events.GROUP_ROSTER_UPDATE and frame.events.PLAYER_LOGOUT then
        frame.scripts.OnEvent(frame,"UNIT_NAME_UPDATE","raid2")
    end
end
ctx.advance(1)
check(groups[2] == 3, "late surname wakes placement without a new raid join")
groups[2], live[3][2] = 2, "Raider"
grouping:Wake(); ctx.advance(1)
check(not grouping.run and groups[2] == 2 and groups[3] == 1 and grouping.status:find("ambiguous"), "duplicate live names never select a guest arbitrarily")
grouping:Stop()
for _, key in ipairs(globals) do _G[key] = originals[key] end
UI.rows[14]:Click(); UI.rows[14].scripts.OnDoubleClick(UI.rows[14], "LeftButton")
check(C.db.records[314][3] == "" and C.db.records[201][3] == name, "double-click removes only the selected team's guest assignment")
UI.browser.addGuest:Click(); f.edit:SetText("Unsaved Guest")
cf:Hide()
check(not f:IsShown() and not f.db and not f.author and not f.classID and f.edit:GetText() == "" and not f.edit.focus,
    "closing the guild UI clears unsaved guest input, focus and captured session references")
print(("PASS guest rosters/UI: %d checks"):format(checks))
