local ctx = ...
date = date or os.date
local C, M, UI, A, cf = ctx.C, ctx.M, ctx.UI, ctx.addon.Attendance, ctx.cf
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local function rowFor(name)
    for _, row in ipairs(A.rows) do if row.player and row.player.name:find(name, 1, true) then return row end end
    error("No visible player: " .. name)
end
local function cellFor(name, day)
    for _, cell in ipairs(rowFor(name).cells) do if cell.day == day then return cell end end
    error("No date cell")
end
local function create(day) A.frame.create:Click(); A.frame.input:SetText(day); A.frame.saveRaid:Click() end
local function toggle(name, day, value) local cell = cellFor(name, day); cell:SetChecked(value); cell:Click() end
local function action(title)
    A.frame.actions:GenerateMenu()
    for _, option in ipairs(A.frame.actions.options) do if option.text == title then option.callback(); return end end
    error("Missing raid action: " .. title)
end
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show(); UI.tab:Click()
assert(C:SaveSlot(1, 1, "Master", 1, 1, 2)); assert(C:SaveSlot(1, 8, "Officer", 2, 2, 1))
assert(C:SaveSlot(1, 14, "Guest-Other", 8, 4, 3, true))
check(UI.attendanceButton and not A.frame, "attendance does not allocate a hidden ledger")
UI.attendanceButton:Click()
local f = A.frame
check(f.create:GetFrameLevel() > f.header:GetFrameLevel() and f.delete:GetFrameLevel() > f.header:GetFrameLevel(),
    "header drag region cannot intercept New Raid or Delete clicks")
check(A.team == 1 and f:IsVisible() and C.attendanceTeam == 1 and not A.day and f.empty:IsShown(),
    "empty history shows onboarding and requests only that team's catch-up")
check(not f.input:IsVisible() and not f.createShade:IsShown(), "date entry stays outside the main ledger")
create("2026-02-30")
check(not C.db.attendance[1] and f.createError:GetText():find("valid", 1, true) and f.createPane:IsVisible(), "invalid dates retain the draft with inline feedback")
f.cancelRaid:Click()
check(not f.createShade:IsShown() and f.input:GetText() == "", "cancel releases the creation draft")
create("2026-12-09")
check(A.day == 20261209 and C:AttendanceComplete(1, A.day) and not f.createPane:IsShown(), "create snapshots all twenty positions")
check(#A.data.days == 1 and #A.data.players == 3 and f.metrics[2].value:GetText() == "0 / 3" and f.metrics[3].value:GetText() == "3",
    "raid summaries include guests")
check(cellFor("Officer", A.day).slot == 8 and rowFor("Guest").name:GetText():find("ext.", 1, true), "sorted rows retain saved positions and mark guests")
local lastSlot = C.db.attendance[1][A.day][20]
check(rowFor("Master").rate.color[2] < 0.4 and f.metrics[4].value.color[1] == 1, "zero attendance is red")
C.db.attendance[1][A.day][20] = nil; A:Refresh()
check(rowFor("Master").rate.color[1] < 0.8 and not rowFor("Master").progress:IsShown(), "no recorded dates stay neutral")
check(not cellFor("Master", A.day).record and cellFor("Master", A.day).missing:GetText() == "?"
    and not f.mark:IsEnabled() and A.data.expected == 0 and not C:SetAttendance(1, A.day, 1, true),
    "incomplete snapshots show syncing cells and cannot affect rates or accept edits")
C.db.attendance[1][A.day][20] = lastSlot; A:QueueRefresh(1); ctx.advance(0.1)
check(cellFor("Master", A.day).record and f.mark:IsEnabled(), "snapshot completion refreshes without reopening")
toggle("Officer", A.day, true)
check(C.db.attendance[1][A.day][8][5] == 1 and f.metrics[2].value:GetText() == "1 / 3" and f.undo:IsShown(), "checkbox edits save and expose Undo")
local checked = C.db.attendance[1][A.day][8]; f.undo:Click()
check(C.db.attendance[1][A.day][8][5] == 0 and not M.MergeAttendance(C.db, 1, A.day, 8, checked) and not f.undo:IsShown(), "Undo writes a fresh absence")
toggle("Officer", A.day, true)
assert(C:SetAttendance(1, A.day, 8, false, A.undo.after)); f.undo:Click()
check(C.db.attendance[1][A.day][8][5] == 0 and not A.undo, "Undo refuses newer concurrent edits")
local prior = C.db.attendance[1][A.day]; create("2026-12-09")
check(C.db.attendance[1][A.day] == prior and f.status:GetText():find("preserved", 1, true), "opening an existing date never resets attendance")
assert(C:MoveSlot(1, 8, 2)); assert(C:RemoveSlot(1, 14)); ctx.advance(0.1)
check(cellFor("Officer", A.day).slot == 8 and cellFor("Guest", A.day).record and rowFor("Guest").badge:GetText() == "Past", "history preserves moves/removals")
local combat, units = false, {{"Master", "Realm", true}, {"Officer", "Realm", false}, {"Guest", "Other", true}}
InCombatLockdown = function() return combat end
IsInRaid = function() return true end
GetNumGroupMembers = function() return #units end
UnitFullName = function(unit) local u = units[tonumber(unit:match("raid(%d+)"))]; return u and u[1], u and u[2] end
UnitIsConnected = function(unit) local u = units[tonumber(unit:match("raid(%d+)"))]; return u and u[3] end
f.mark:Click()
check(cellFor("Master", A.day).record[5] == 1 and cellFor("Officer", A.day).record[5] == 0 and cellFor("Guest", A.day).record[5] == 1, "mark includes connected guests, excludes offline players")
units = {{"Officer", "Realm", true}}; f.mark:Click()
check(f.metrics[2].value:GetText() == "3 / 3" and f.metrics[4].value:GetText() == "100%", "later arrivals do not clear earlier attendees")
for _, label in ipairs({f.metrics[4].value, f.dates[1].count, rowFor("Guest").rate, rowFor("Guest").progress}) do
    check(label.color[1]==0 and label.color[2]==1 and label.color[3]==0, "perfect attendance uses pure green")
end
combat = true; check(not C:MarkAttendanceRaid(1, A.day), "automatic checks defer during combat"); combat = false
local stale = cellFor("Master", A.day).record
assert(C:SetAttendance(1, A.day, 1, false, stale))
check(not C:SetAttendance(1, A.day, 1, true, stale), "stale edits cannot overwrite concurrent changes")
local master = C.me; C.me = C:Resolve("Raider"); A:Refresh()
local denied = cellFor("Master", A.day); denied:SetChecked(true); denied.scripts.OnClick()
check(not denied:IsEnabled() and not f.create:IsEnabled() and C.db.attendance[1][A.day][1][5] == 0 and not C:CreateAttendance(1, 20261210), "members are view-only")
C.me = master; A:Refresh(); create("2026-12-10")
check(A.day == 20261210 and cellFor("Officer", A.day).slot == 2 and not cellFor("Guest", A.day).record, "new dates use the current lineup")
do
    local old = A.data.days[2]
    local day = old.day
    local lock = f.dates[2].lock
    lock:Click()
    local snapshot = C:AttendanceSnapshot(1, day)
    check(lock.closed and M.AttendanceLocked(M.Load(C.db).attendance[1][day]), "date lock survives reload")
    check(not C:ToggleAttendanceLock(1, old) and not f.delete:IsEnabled() and not f.actions:IsEnabled()
        and not f.mark:IsEnabled() and not f.addPlayer:IsEnabled(), "stale and bulk actions blocked")
    check(cellFor("Master", 20261209):IsEnabled() and not cellFor("Master", day):IsEnabled()
        and not cellFor("Guest", day):IsEnabled(), "only selected date is locked")
    check(not C:SetAttendance(1, day, 1, true) and not C:MarkAttendanceRaid(1, day)
        and not C:SetAllAttendance(1, day, true, snapshot) and not C:AddAttendancePlayer(1, day, "Guest-Other", 8, snapshot)
        and not C:CopyAttendance(1, day, 20261211, true, snapshot) and not C:DeleteAttendance(1, day, snapshot),
        "locked date refuses all mutations")
    C.me = C:Resolve("Raider"); A:Refresh()
    check(not lock:IsEnabled() and not C:ToggleAttendanceLock(1, A.data.days[2]), "members cannot unlock")
    C.me = master; A:Refresh(); lock:Click()
    check(not lock.closed and cellFor("Master", day):IsEnabled() and not C:AttendanceMatches(1, day, snapshot), "unlock restores editing and invalidates previous forms")
end
local guest = A.data.byName["guest-other"]
check(guest.expected == 1 and guest.present == 1 and guest.rate == 100 and A.data.byName["officer-realm"].rate == 50, "not-rostered dates never count as absences")
do
    local dash = cellFor("Guest", A.day)
    check(dash:IsShown() and dash:IsEnabled(), "officers can edit a dash")
    dash:Click()
    check(cellFor("Guest", A.day).mark.texture:find("ReadyCheck-NotReady", 1, true), "manual absence shows red X")
    check(A.data.byName["guest-other"].rate == 50 and f.metrics[3].value:GetText()=="3", "manual absence counts a replaced player")
    local row = rowFor("Guest")
    check(row.rate.color[1]==1 and row.rate.color[2]==0.56 and row.progress.color[2]==row.rate.color[2], "absence immediately turns 50 percent orange")
    row.player.rate = 75; A:RenderRows()
    check(row.rate.color[1]==1 and row.rate.color[2]>0.9 and row.rate.color[3]<0.2, "75 percent is yellow")
    A:Refresh()
    toggle("Guest",A.day,true)
    check(A.data.byName["guest-other"].rate == 100, "manual entry can be marked present")
    local cell=cellFor("Guest",A.day)
    cell.scripts.OnClick(cell,"RightButton")
    check(A.data.byName["guest-other"].expected==1,"right click excludes this date")
    f.undo:Click()
    check(cellFor("Guest",A.day).record[5]==1,"undo restores excluded attendance")
    cell=cellFor("Guest",A.day);cell.scripts.OnClick(cell,"RightButton")
    cellFor("Guest",A.day):Click(); f.undo:Click()
    check(A.data.byName["guest-other"].expected==1,"undo removes a manual absence")
end
check(A.data.days[1].day == 20261209 and A.data.days[2].day == 20261210, "dates run chronologically")
f.dates[1]:Click()
check(A.day == 20261209 and f.metrics[2].value:GetText() == "2 / 3", "headings select the correct snapshot")
f.search:SetText("guest")
check(#A.filtered == 1 and A.rows[1].player.name == "Guest-Other" and f.metrics[2].value:GetText() == "2 / 3", "search does not change raid totals")
f.search:SetText("Paladin")
check(#A.filtered == 1 and A.rows[1].player.name == "Officer-Realm", "search matches classes")
f.search:SetText(""); f.rosterOnly:SetChecked(true); f.rosterOnly:Click()
check(#A.filtered == 2, "current roster filter excludes former members")
f.rosterOnly:SetChecked(false); f.rosterOnly:Click(); f.rateSort:Click()
check(A.rows[1].player.name == "Guest-Other" and A.rows[1].player.rate == 100, "Attendance sorts descending")
f.rateSort:Click()
check(A.rows[1].player.name == "Master-Realm", "Attendance reverses sorting")
check(M.AttendanceDigest(M.Load(C.db), 1) == M.AttendanceDigest(C.db, 1), "saved schema remains unchanged")
for day = 20261211, 20261222 do assert(C:CreateAttendance(1, day)) end
ctx.advance(0.1)
check(A.day == 20261222 and not C.db.attendance[1][20261209] and #A.data.days == 12, "retiring a selected date chooses the latest raid")
local before = M.AttendanceDigest(C.db, 1); assert(C:ClearTeam(1)); ctx.advance(0.1)
check(M.AttendanceDigest(C.db, 1) == before and #A.filtered == 2, "clearing a roster preserves historical players")
-- Real raid actions: confirmation, current permissions, immutable source guards.
action("Mark all present...")
check(f.confirmPane:IsShown() and f.createShade:IsShown() and A.confirm.day == 20261222, "bulk actions identify the selected date and ask for confirmation")
f.confirmNo:Click()
check(f.metrics[2].value:GetText() == "0 / 2", "cancel bulk marking preserves attendance")
action("Mark all present..."); f.confirmYes:Click()
check(f.metrics[2].value:GetText() == "2 / 2", "confirmed marking checks the complete saved lineup")
action("Mark all absent..."); f.confirmYes:Click()
check(f.metrics[2].value:GetText() == "0 / 2", "confirmed clearing unchecks everyone without deleting their lineup")
f.delete:Click(); f.confirmNo:Click()
check(not M.AttendanceDeleted(C.db.attendance[1][20261222]), "cancel deletion does not change the raid")
f.delete:Click()
local protected = C.db.attendance[1][20261222][1]
assert(C:SetAttendance(1, 20261222, 1, true, protected)); f.confirmYes:Click()
check(not M.AttendanceDeleted(C.db.attendance[1][20261222]) and f.status:GetText():find("changed", 1, true), "a concurrent edit prevents stale destructive confirmation")
f.delete:Click(); f.confirmYes:Click()
check(M.AttendanceDeleted(C.db.attendance[1][20261222]) and A.day == 20261221 and #A.data.days == 11,
    "confirmed deletion removes the column and rates while retaining a shared anti-resurrection marker")
local retired = C.db.attendance[1][20261222].state
check(not M.MergeAttendance(C.db, 1, 20261222, 1, {20000, master.guid, "Master-Realm", 1, 1}), "legacy stale packets cannot bring back a deleted date")
action("Copy lineup to date..."); f.input:SetText("2026-12-22"); f.saveRaid:Click()
check(A.day == 20261222 and C:AttendanceComplete(1, A.day) and f.metrics[2].value:GetText() == "0 / 2"
    and C.db.attendance[1][A.day].state[1] > retired[1], "a deleted date can be recreated explicitly from a historical lineup")
action("Copy lineup to date..."); f.input:SetText("2026-12-23"); f.saveRaid:Click()
check(A.day == 20261223 and not M.AttendanceDeleted(C.db.attendance[1][20261222]), "copy keeps its source and works even after the current team roster was cleared")
toggle("Master", A.day, true)
action("Move raid to date..."); f.input:SetText("2026-12-24"); f.saveRaid:Click()
check(A.day == 20261224 and M.AttendanceDeleted(C.db.attendance[1][20261223]) and f.metrics[2].value:GetText() == "1 / 2", "move preserves checks and removes the old date")
action("Copy lineup to date..."); f.input:SetText("2026-12-22"); f.saveRaid:Click()
check(f.createPane:IsShown() and f.createError:GetText():find("already", 1, true) and A.day == 20261224, "copy/move never overwrite another active date")
f.cancelRaid:Click(); f.delete:Click(); C.me = C:Resolve("Raider"); f.confirmYes:Click()
check(not M.AttendanceDeleted(C.db.attendance[1][20261224]), "confirmation rechecks officer permissions")
C.me = master; A:Refresh()
local actual, stress = C.db, M.New()
for n = 1, 12 do
    for slot = 1, M.SLOTS do assert(M.MergeAttendance(stress, 1, 20261200 + n, slot,
        {n * 100 + slot, master.guid, "History" .. n .. "Player" .. slot .. "-Realm", 8, slot % 2})) end
end
C.db, A.db = stress, stress; A.offset = 0; A:Refresh()
check(#A.filtered == 240 and #A.data.days == 12 and #A.rows == 20 and f.next:IsEnabled(), "turnover pages 240 identities through a fixed row pool")
local first = A.rows[1].player.name
f.next:Click(); check(A.offset > 0 and A.rows[1].player.name ~= first, "next page reaches historical players")
f.previous:Click(); check(A.offset == 0 and A.rows[1].player.name == first, "previous restores rows")
f.search:SetText("History12Player20-")
check(#A.filtered == 1 and A.rows[1].player.expected == 1 and A.rows[1].player.rate == 0, "search reaches off-page players with accurate denominators")
f.search:SetText("")
for _, size in ipairs({{860, 540}, {1040, 760}, {1320, 900}}) do
    f:SetSize(size[1], size[2]); A:Layout(); A:RenderRows()
    check(A.columnWidth >= 40 and A.visible == math.floor((size[2]-272)/24), "columns and page size adapt at every supported size")
    for i = 1, A.visible do
        local _, bottom = A.rows[i]:GetRect(); local _, parentBottom = f:GetRect()
        check(bottom >= parentBottom + 52, "rows stay above the footer")
    end
end
check(A.visible==26 and A.rows[26]:IsShown(),"dragging past twenty rows reveals additional players")
local objects = #ctx.frames
f.resize.scripts.OnMouseUp(); f.header.scripts.OnDragStop()
local settings = A:Settings()
check(settings[1] == 1320 and settings[2] == 900 and type(settings[4]) == "number", "moving/resizing saves only five local layout numbers")
f.scaleDown:Click(); check(A:Settings()[3] == f:GetScale(), "scale controls persist the applied scale")
f.reset:Click(); check(f:GetWidth() <= 1040 and f:GetHeight() <= 760, "Reset fits the screen")
check(#ctx.frames == objects, "smaller layouts reuse existing rows")
do
    local screenshot = M.New()
    for slot = 1, 40 do
        assert(M.MergeAttendance(screenshot,1,20261212,slot,{slot,master.guid,"Player"..slot.."-Realm",8,slot%2}))
    end
    C.db,A.db=screenshot,screenshot
    A:Refresh(); f.next:Click(); f.fit:Click()
    check(A.offset==0 and A.visible>=40 and A.rows[40]:IsShown() and not f.next:IsEnabled(), "fit all includes all forty players from the top")
    check(f:GetHeight()>900 and f:GetHeight()*f:GetScale()<=UIParent:GetHeight()-39, "tall ledger fits on screen")
    local allocated=#ctx.frames
    f.search:SetText("Player1"); f.fit:Click()
    check(f:GetHeight()==540 and #A.filtered==11 and not A.rows[12]:IsShown(), "fit respects filters")
    f.search:SetText(""); f.fit:Click()
    check(#ctx.frames==allocated and A.rows[40]:IsShown(),"repeat screenshots reuse the row pool")
    C.db,A.db=stress,stress; A:Refresh(); f.fit:Click()
    check(A.visible<240 and f.next:IsEnabled() and f:GetScale()>=0.35,"very long histories keep paging at minimum scale")
    f.reset:Click()
end
do
    A:SelectDay(20261212)
    f.addPlayer:Click(); f.input:SetText("Officer"); f.saveRaid:Click()
    check(f.metrics[2].value:GetText()=="10 / 21" and cellFor("Officer",A.day).slot==21 and not C.db.records[121],
        "guild absence fits alongside 20 rostered players without changing the team")
    f.addPlayer:Click(); f.saveRaid:Click()
    check(f.createError:GetText():find("already") and f.createPane:IsShown(),"duplicate player rejected")
    f.input:SetText("Guest Visitor"); f.guestClass:GenerateMenu(); f.guestClass.options[1].callback(); f.saveRaid:Click()
    check(cellFor("Guest Visitor",A.day).slot==22 and A.filtered[1].rate==0,"non-guild absence with selected class")
    toggle("Guest Visitor",A.day,true)
    check(M.Load(stress).attendance[1][A.day][22][5]==1,"extra attendance survives reload")
    assert(C:CopyAttendance(1,A.day,20261213,true,C:AttendanceSnapshot(1,A.day)))
    check(stress.attendance[1][20261213][22][5]==1 and stress.attendance[1][20261213][21][5]==0,"move preserves extra rows")
    f.search:SetText("")
end
C.db, A.db = actual, actual; A:Refresh()
local count = #ctx.frames
UI.teamButtons[2]:Click()
check(not A.team and not f:IsShown() and not C.attendanceTeam and not A.timer, "team changes release attendance context")
UI.attendanceButton:Click()
check(A.team == 2 and not A.day and not C:CreateAttendance(2, 20261211), "empty teams cannot create raids")
local otherGuild = C.guild; C.guild = "other"; A:Refresh(); C.guild = otherGuild
check(not A.team and not f:IsShown(), "guild changes discard stale contexts")
UI.teamButtons[1]:Click(); UI.attendanceButton:Click(); A:QueueRefresh()
local pending = A.timer; cf:Hide()
check(not A.team and not A.data and not A.filtered and not A.timer and pending.cancelled and not C.listeners[A.listener]
    and f.input:GetText() == "" and f.search:GetText() == "" and not A.undo, "closing clears computed data, queries, subscriptions, timers and undo")
for _, row in ipairs(A.rows) do
    check(not row.player and not row:IsShown(), "closing releases player references")
    for _, cell in ipairs(row.cells) do check(not cell.record and not cell.player, "closing releases cell records") end
end
for _, header in ipairs(f.dates) do check(not header.raid, "closing releases raid summaries") end
for i = 1, 10 do cf:Show(); UI:OpenTeams(); UI.attendanceButton:Click(); cf:Hide() end
check(#ctx.frames == count, "reopening reuses the ledger and modal")
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "no per-frame attendance polling") end
print(("PASS team attendance ledger/UI/core: %d checks"):format(checks))
