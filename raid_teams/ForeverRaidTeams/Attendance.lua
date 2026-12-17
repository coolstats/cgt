local _, addon = ...
local C, M = addon.Core, addon.Model
local A = {}
addon.Attendance = A
function C:AttendanceChanged(team, day)
    if addon.Attendance then addon.Attendance:QueueRefresh(team, day) end
end
function C:AttendanceComplete(team, day)
    local rows = self.db and self.db.attendance[team] and self.db.attendance[team][day]
    if not rows then return false end
    for slot = 1, M.SLOTS do if not rows[slot] then return false end end
    return true
end
function C:AttendanceSnapshot(team, day)
    local rows = self.db and self.db.attendance[team] and self.db.attendance[team][day]
    if not rows or M.AttendanceDeleted(rows) then return nil end
    local snapshot = {rows = rows, state = rows.state}
    for slot = 1, M.SLOTS do snapshot[slot] = rows[slot] end
    return snapshot
end
function C:AttendanceMatches(team, day, snapshot)
    local rows = self.db and self.db.attendance[team] and self.db.attendance[team][day]
    if not snapshot or rows ~= snapshot.rows or rows.state ~= snapshot.state then return false end
    for slot = 1, M.SLOTS do if rows[slot] ~= snapshot[slot] then return false end end
    return true
end
local function writeRaid(core, team, day, source, copyPresent)
    local revision, seen = core.db.clock + 1, {}
    local state = {revision, core.me.guid, 1}
    if not M.MergeAttendanceState(core.db, team, day, state) then return false, "Could not create this raid date" end
    for slot = 1, M.SLOTS do
        local planned = source and source[slot] or core.db.records[team * 100 + slot]
        local name, class = planned and planned[3] or "", planned and planned[4] or 0
        local canonical = name ~= "" and core:Canonical(name)
        if not canonical or seen[canonical:lower()] then name, class = "", 0
        else name = canonical; seen[canonical:lower()] = true end
        local present = name ~= "" and copyPresent and planned[5] or 0
        M.MergeAttendance(core.db, team, day, slot, {revision, core.me.guid, name, class, present}, state)
    end
    core.sync:AttendanceState(team, day, state)
    for slot = 1, M.SLOTS do core.sync:AttendanceRecord(team, day, slot, core.db.attendance[team][day][slot]) end
    core:AttendanceChanged(team, day); return true
end
function C:CreateAttendance(team, day)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can record attendance" end
    if not M.Integer(team, 1, M.TEAMS) or not M.AttendanceDate(day) then return false, "Use a valid date: YYYY-MM-DD" end
    local existing = self.db.attendance[team] and self.db.attendance[team][day]
    if existing and not M.AttendanceDeleted(existing) then return false, "That date already has attendance" end
    local days = M.AttendanceDays(self.db, team)
    if #days >= M.ATTENDANCE_LIMIT and day < days[#days] then return false, "Choose a date within the latest twelve raids" end
    if M.Count(self.db, team) == 0 then return false, "Add players to this team first" end
    if self.db.clock >= 2000000000 then return false, "Roster revision limit reached" end
    return writeRaid(self, team, day)
end
function C:DeleteAttendance(team, day, expected)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can delete raids" end
    if not M.Integer(team, 1, M.TEAMS) or not M.AttendanceDate(day) or not self:AttendanceSnapshot(team, day) then return false, "Choose an existing raid" end
    if expected and not self:AttendanceMatches(team, day, expected) then return false, "Raid changed; review it before deleting" end
    if self.db.clock >= 2000000000 then return false, "Roster revision limit reached" end
    local state = {self.db.clock + 1, self.me.guid, 0}
    if not M.MergeAttendanceState(self.db, team, day, state) then return false, "Could not delete raid" end
    self.sync:AttendanceState(team, day, state); self:AttendanceChanged(team, day); return true
end
function C:CopyAttendance(team, sourceDay, targetDay, move, expected)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can manage raids" end
    if not M.Integer(team, 1, M.TEAMS) or not M.AttendanceDate(targetDay) or sourceDay == targetDay then return false, "Choose a different valid date" end
    if not self:AttendanceComplete(team, sourceDay) or (expected and not self:AttendanceMatches(team, sourceDay, expected)) then return false, "Raid changed or is still syncing; open the form again" end
    local target = self.db.attendance[team] and self.db.attendance[team][targetDay]
    if target and not M.AttendanceDeleted(target) then return false, "That date already has attendance; nothing was overwritten" end
    if self.db.clock > 2000000000 - (move and 2 or 1) then return false, "Roster revision limit reached" end
    local source = self:AttendanceSnapshot(team, sourceDay)
    local ok, why = writeRaid(self, team, targetDay, source, move)
    if not ok then return false, why end
    if move and self.db.attendance[team][sourceDay] then self:DeleteAttendance(team, sourceDay) end
    return true
end
function C:SetAllAttendance(team, day, present, expected)
    if not self:CanEdit() or not self.sync or type(present) ~= "boolean" then return false, "Only officers can change attendance" end
    if not self:AttendanceComplete(team, day) or not self:AttendanceMatches(team, day, expected) then return false, "Raid changed; open the confirmation again" end
    if self.db.clock > 2000000000 - M.SLOTS then return false, "Roster revision limit reached" end
    for slot = 1, M.SLOTS do
        if expected[slot][3] ~= "" then self:SetAttendance(team, day, slot, present, expected[slot]) end
    end
    return true
end
function C:SetAttendance(team, day, slot, present, expected)
    if not self:CanEdit() or not self.sync then return false, "Only officers and the guild master can change attendance" end
    if not M.Integer(team, 1, M.TEAMS) or not M.AttendanceDate(day) or not M.Integer(slot, 1, M.SLOTS)
        or type(present) ~= "boolean" or not self:AttendanceComplete(team, day) then return false, "Wait for attendance to finish syncing" end
    local r = self.db.attendance[team][day][slot]
    if r[3] == "" or (expected and r ~= expected) then return false, "Attendance changed; refresh and click again" end
    if r[5] == (present and 1 or 0) then return true end
    if self.db.clock >= 2000000000 then return false, "Roster revision limit reached" end
    local changed = {self.db.clock + 1, self.me.guid, r[3], r[4], present and 1 or 0}
    if not M.MergeAttendance(self.db, team, day, slot, changed, self.db.attendance[team][day].state) then return false, "Could not save attendance" end
    self.sync:AttendanceRecord(team, day, slot, changed, true); self:AttendanceChanged(team, day); return true
end
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...); if ok and safe(a) and safe(b) then return a, b end
end
function C:MarkAttendanceRaid(team, day)
    if not self:CanEdit() or not self:AttendanceComplete(team, day) then return false, "Officers can mark a fully synced attendance sheet" end
    if read(InCombatLockdown) ~= false or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and read(C_ChatInfo.InChatMessagingLockdown) ~= false) then
        return false, "Mark the raid outside combat and restrictions"
    end
    if read(IsInRaid) ~= true then return false, "Join a raid first" end
    local count = read(GetNumGroupMembers)
    if not M.Integer(count, 1, 40) then return false, "Raid data is unavailable" end
    local present, changes = {}, {}
    for i = 1, count do
        local unit = "raid" .. i
        local name, realm = read(UnitFullName, unit)
        if type(name) == "string" and read(UnitIsConnected, unit) == true then
            name = self:Canonical(type(realm) == "string" and realm ~= "" and (name .. "-" .. realm) or name)
            if name then present[name:lower()] = true end
        end
    end
    for slot = 1, M.SLOTS do
        local r = self.db.attendance[team][day][slot]
        if r[3] ~= "" and r[5] == 0 and present[r[3]:lower()] then changes[#changes + 1] = {slot, r} end
    end
    if self.db.clock > 2000000000 - #changes then return false, "Roster revision limit reached" end
    for _, change in ipairs(changes) do self:SetAttendance(team, day, change[1], true, change[2]) end
    return true, #changes .. " players marked present"
end
local MIN_W, MIN_H, MAX_W, MAX_H = 860, 540, 1320, 900
local DEFAULT_W, DEFAULT_H, ROW_Y, FOOTER, NAME_W, RATE_W = 1040, 760, 220, 52, 242, 88
local MONTHS = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}
local function dateText(day) return ("%04d-%02d-%02d"):format(math.floor(day / 10000), math.floor(day / 100) % 100, day % 100) end
local function longDate(day) return ("%02d %s %04d"):format(day % 100, MONTHS[math.floor(day / 100) % 100], math.floor(day / 10000)) end
local function short(name) return name:match("^(.-)%-") or name end
local function percent(n, total) return total > 0 and math.floor(n / total * 100 + 0.5) or nil end
local function complete(rows)
    if not rows then return false end
    for slot = 1, M.SLOTS do if not rows[slot] then return false end end
    return true
end
-- Build a small, disposable view of the existing records. A raid only affects a
-- player's rate when its complete snapshot includes that player.
function A.Build(core, team)
    local data = {days = {}, players = {}, byName = {}, present = 0, expected = 0, complete = 0}
    local function player(name, class)
        local key = name:lower()
        if not data.byName[key] then
            local p = {key = key, name = name, classID = class, present = 0, expected = 0, cells = {}}
            data.byName[key] = p; data.players[#data.players + 1] = p
        end
        return data.byName[key]
    end
    for slot = 1, M.SLOTS do
        local r = core.db.records[team * 100 + slot]
        if r and r[3] ~= "" then
            local p = player(r[3], r[4]); p.current, p.classID = true, r[4]
        end
    end
    local days = M.AttendanceDays(core.db, team)
    for i = #days, 1, -1 do
        local day = days[i]
        local rows = core.db.attendance[team][day]
        if not M.AttendanceDeleted(rows) then
            local raid = {day = day, complete = complete(rows), present = 0, total = 0}
            data.days[#data.days + 1] = raid
            if raid.complete then
                data.complete = data.complete + 1
                local seen = {}
                for slot = 1, M.SLOTS do
                    local r = rows[slot]
                    if r[3] ~= "" and not seen[r[3]:lower()] then
                        seen[r[3]:lower()] = true
                        local p = player(r[3], r[4])
                        if not p.current then p.classID = r[4] end
                        p.cells[day] = {record = r, slot = slot}
                        p.expected, p.present = p.expected + 1, p.present + r[5]
                        raid.total, raid.present = raid.total + 1, raid.present + r[5]
                    end
                end
                data.expected, data.present = data.expected + raid.total, data.present + raid.present
            end
        end
    end
    for _, p in ipairs(data.players) do p.rate = percent(p.present, p.expected) end
    return data
end
local function text(parent, title, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetText(title); t:SetWordWrap(false); t:SetJustifyH("LEFT"); return t
end
local function backdrop(f, r, g, b)
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f:SetBackdropColor(r, g, b, 1); f:SetBackdropBorderColor(0.16, 0.24, 0.31, 1)
end
local function fill(f, r, g, b, a)
    local t = f:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(r, g, b, a); return t
end
local function tip(owner, title, detail)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP"); GameTooltip:AddLine(title)
    if detail then GameTooltip:AddLine(detail, 0.72, 0.8, 0.86, true) end
    GameTooltip:Show()
end
local function button(parent, title, width, fn, primary)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate"); b:SetSize(width, 26)
    b.caption = text(b, title); b.caption:SetPoint("CENTER"); b.caption:SetJustifyH("CENTER")
    backdrop(b, primary and 0.07 or 0.065, primary and 0.24 or 0.1, primary and 0.37 or 0.14)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end)
    local function paint()
        local enabled = b:IsEnabled()
        b:SetAlpha(enabled and 1 or 0.35)
        b:SetBackdropBorderColor(b.hovered and enabled and 0.3 or 0.16, b.hovered and enabled and 0.62 or 0.24, b.hovered and enabled and 0.85 or 0.31, 1)
        b.caption:ClearAllPoints(); b.caption:SetPoint("CENTER", 0, b.pressed and enabled and -1 or 0)
    end
    b:SetScript("OnEnter", function() b.hovered = true; paint() end)
    b:SetScript("OnLeave", function() b.hovered, b.pressed = nil, nil; paint() end)
    b:SetScript("OnMouseDown", function(_, mouse) if mouse == "LeftButton" then b.pressed = true; paint() end end)
    b:SetScript("OnMouseUp", function() b.pressed = nil; paint() end)
    b:SetScript("OnEnable", paint); b:SetScript("OnDisable", paint)
    return b
end
function A:QueueRefresh(team)
    if not self.team or (team and team ~= self.team) or self.timer then return end
    self.timer = C_Timer.NewTimer(0.06, function() self.timer = nil; self:Refresh() end)
end
function A:CloseCreate()
    if not self.frame then return end
    self.formMode, self.formSource, self.confirm = nil, nil, nil
    self.frame.createPane:Hide(); self.frame.confirmPane:Hide(); self.frame.createShade:Hide(); self.frame.input:SetText(""); self.frame.input:ClearFocus(); self.frame.createError:SetText("")
end
function A:Close()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if C.listeners and self.listener then C.listeners[self.listener] = nil end
    C.attendanceTeam = nil
    self.team, self.day, self.db, self.guild, self.data, self.filtered, self.undo = nil, nil, nil, nil, nil, nil, nil
    self.offset, self.sort, self.desc, self.rosterOnly = 0, "name", false, false
    if not self.frame then return end
    self:CloseCreate(); self.frame:StopMovingOrSizing()
    self.changingSearch = true; self.frame.search:SetText(""); self.frame.search:ClearFocus(); self.changingSearch = nil
    for _, row in ipairs(self.rows) do
        row.player = nil; row.name:SetText(""); row:Hide()
        for _, cell in ipairs(row.cells) do cell.record, cell.slot, cell.day, cell.player = nil, nil, nil, nil; cell:Hide() end
    end
    for _, header in ipairs(self.frame.dates) do header.raid = nil; header:Hide() end
    self.frame.subtitle:SetText(""); self.frame.status:SetText(""); self.frame:Hide(); GameTooltip:Hide()
end
function A:Context()
    return self.team and C.db == self.db and C.guild == self.guild
end
function A:SelectDay(day)
    if not self:Context() then self:Close(); return end
    self.day, self.undo = day, nil; self.frame.status:SetText(""); self:Refresh()
end
function A:Toggle(cell)
    if not self:Context() or not cell.record or not cell.player then self:Refresh(); return end
    local previous, value = cell.record, not not cell:GetChecked()
    local ok, why = C:SetAttendance(self.team, cell.day, cell.slot, value, previous)
    if ok and previous[5] ~= (value and 1 or 0) then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        self.undo = {day = cell.day, slot = cell.slot, before = previous[5], after = C.db.attendance[self.team][cell.day][cell.slot]}
        self.day = cell.day
    end
    self.frame.status:SetText(ok and "Attendance saved" or why); self:Refresh()
end
function A:Undo()
    if not self:Context() or not self.undo then return end
    local u = self.undo
    local ok, why = C:SetAttendance(self.team, u.day, u.slot, u.before == 1, u.after)
    self.undo = nil; self.frame.status:SetText(ok and "Last change undone" or why); self:Refresh()
end
function A:RequestCreate(mode)
    if not self:Context() or not C:CanEdit() then return end
    mode = mode or "create"
    local source = mode ~= "create" and C:AttendanceSnapshot(self.team, self.day)
    if mode ~= "create" and (not source or not C:AttendanceComplete(self.team, self.day)) then return end
    self:CloseCreate(); self.formMode = mode
    self.formSource = source and {day = self.day, snapshot = source}
    self.frame.formTitle:SetText(mode == "move" and "Move raid to another date" or (mode == "copy" and "Copy lineup to a new raid" or "New raid"))
    self.frame.saveRaid.caption:SetText(mode == "move" and "Move raid" or (mode == "copy" and "Copy lineup" or "Create raid"))
    self.frame.input:SetText(date("%Y-%m-%d", C:WallTime())); self.frame.createError:SetText("")
    local days = M.AttendanceDays(C.db, self.team)
    self.frame.retention:SetText(#days >= M.ATTENDANCE_LIMIT and ("Keeps 12 dates. Oldest retained date: " .. longDate(days[#days])) or "Saves the current team lineup. Past raids keep their original players.")
    if source then self.frame.retention:SetText(mode == "move" and "Keeps the saved lineup and attendance. The old date is removed." or "Copies the saved lineup, including guests. All attendance starts unchecked.") end
    self.frame.createShade:Show(); self.frame.createPane:Show(); self.frame.input:SetFocus(); self.frame.input:HighlightText()
end
function A:NewRaid()
    if not self:Context() then self:Close(); return end
    if not C:CanEdit() then self:CloseCreate(); return end
    local y, m, d = self.frame.input:GetText():match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)%s*$")
    local day = y and tonumber(y) * 10000 + tonumber(m) * 100 + tonumber(d)
    if not day or not M.AttendanceDate(day) then self.frame.createError:SetText("Enter a valid date: YYYY-MM-DD"); return end
    local dates = C.db.attendance[self.team]
    local existed = dates and dates[day] and not M.AttendanceDeleted(dates[day])
    local mode, source = self.formMode or "create", self.formSource
    if mode ~= "create" then
        local ok, why
        if source then ok, why = C:CopyAttendance(self.team, source.day, day, mode == "move", source.snapshot) end
        if not ok then self.frame.createError:SetText(why or "Source raid changed; open the form again"); return end
    elseif not existed then
        local ok, why = C:CreateAttendance(self.team, day)
        if not ok then self.frame.createError:SetText(why); return end
    end
    self.day, self.undo = day, nil
    self:CloseCreate(); self.frame.status:SetText(mode == "move" and "Raid moved / attendance preserved" or (mode == "copy" and "Lineup copied / attendance starts unchecked" or (existed and "Opened existing raid / attendance preserved" or "Raid created / check players who attended")))
    self:Refresh()
end
function A:RequestConfirm(action)
    if not self:Context() or not C:CanEdit() then return end
    local snapshot = C:AttendanceSnapshot(self.team, self.day); if not snapshot then return end
    if action ~= "delete" and not C:AttendanceComplete(self.team, self.day) then return end
    self:CloseCreate(); self.confirm = {action = action, day = self.day, snapshot = snapshot}
    local f = self.frame
    f.confirmTitle:SetText(action == "delete" and "Delete this raid?" or (action == "present" and "Mark everyone present?" or "Clear all attendance checks?"))
    f.confirmDetail:SetText(M.TeamName(C.db, self.team) .. " / " .. longDate(self.day) .. "\n\n" .. (action == "delete" and "Removes this raid's saved lineup and attendance for addon users. Your team roster stays unchanged." or "Updates every player in this raid. This change is shared with other addon users."))
    f.confirmYes.caption:SetText(action == "delete" and "Delete raid" or "Confirm")
    f.createShade:Show(); f.confirmPane:Show()
end
function A:Confirm()
    if not self:Context() or not self.confirm then self:CloseCreate(); return end
    local request = self.confirm
    local ok, why
    if request.action == "delete" then ok, why = C:DeleteAttendance(self.team, request.day, request.snapshot)
    else ok, why = C:SetAllAttendance(self.team, request.day, request.action == "present", request.snapshot) end
    self:CloseCreate(); self.undo = nil
    self.frame.status:SetText(ok and (request.action == "delete" and "Raid deleted" or "Attendance updated") or why)
    self:Refresh()
end
function A:Refresh()
    if not self.team or not self.frame then return end
    if not self:Context() then self:Close(); return end
    local f, editable = self.frame, C:CanEdit()
    self.data = A.Build(C, self.team)
    local selected
    for _, raid in ipairs(self.data.days) do if raid.day == self.day then selected = raid end end
    if not selected then selected = self.data.days[#self.data.days]; self.day = selected and selected.day end
    f.title:SetText("Attendance"); f.subtitle:SetText(M.TeamName(C.db, self.team) .. "  /  last 12 raid dates")
    f.access:SetText(editable and "|cff6bbff5Officer editing|r" or "|cff8899aaView only|r")
    f.metrics[1].value:SetText(selected and longDate(selected.day) or "No raid selected")
    f.metrics[2].value:SetText(selected and selected.complete and (selected.present .. " / " .. selected.total) or "--")
    f.metrics[3].value:SetText(selected and selected.complete and tostring(selected.total - selected.present) or "--")
    local rate = percent(self.data.present, self.data.expected)
    f.metrics[4].value:SetText(rate and rate .. "%" or "--")
    f.metrics[4].detail:SetText(self.data.complete .. " recorded raids")
    f.create:SetEnabled(editable); f.empty.create:SetShown(editable and #self.data.days == 0)
    f.delete:SetEnabled(editable and selected ~= nil)
    f.actions:SetEnabled(editable and selected and selected.complete)
    f.mark:SetEnabled(editable and selected and selected.complete and selected.total > 0)
    if not editable then self:CloseCreate() end
    local u = self.undo
    if u and (not editable or not C.db.attendance[self.team] or not C.db.attendance[self.team][u.day]
        or C.db.attendance[self.team][u.day][u.slot] ~= u.after) then self.undo = nil end
    f.undo:SetShown(self.undo ~= nil)
    self:Filter()
end
function A:Filter()
    if not self.data or not self.frame then return end
    local q = self.frame.search:GetText():lower():gsub("^%s+", ""):gsub("%s+$", "")
    self.filtered = {}
    for _, p in ipairs(self.data.players) do
        local info = C_CreatureInfo.GetClassInfo(p.classID)
        if (not self.rosterOnly or p.current) and (q == "" or p.name:lower():find(q, 1, true)
            or (info and info.className:lower():find(q, 1, true))) then self.filtered[#self.filtered + 1] = p end
    end
    table.sort(self.filtered, function(a, b)
        if self.sort == "rate" then
            if (a.rate == nil) ~= (b.rate == nil) then return a.rate ~= nil end
            if a.rate ~= b.rate then return self.desc and a.rate > b.rate or not self.desc and a.rate < b.rate end
        else
            if a.current ~= b.current then return not not a.current end
            if short(a.name):lower() ~= short(b.name):lower() then
                return self.desc and short(a.name):lower() > short(b.name):lower() or not self.desc and short(a.name):lower() < short(b.name):lower()
            end
        end
        return a.key < b.key
    end)
    self.frame.rosterOnly:SetChecked(self.rosterOnly)
    self.frame.nameSort.caption:SetText(self.sort == "name" and ("Player " .. (self.desc and "v" or "^")) or "Player")
    self.frame.rateSort.caption:SetText(self.sort == "rate" and ("Rate " .. (self.desc and "v" or "^")) or "Attendance")
    self:Layout(); self:RenderRows()
end
function A:Layout()
    local f = self.frame; if not f then return end
    local w, h = f:GetSize()
    f.status:SetWidth(math.max(80, w - 502))
    local gridWidth, dateStart = w - 40, NAME_W + RATE_W
    self.columnWidth = (gridWidth - dateStart) / math.max(6, self.data and #self.data.days or 0)
    self.visible = math.max(1, math.min(M.SLOTS, math.floor((h - FOOTER - ROW_Y) / 24)))
    self.rowHeight = math.min(28, (h - FOOTER - ROW_Y) / self.visible)
    local metricWidth = (w - 64) / 4
    for i, card in ipairs(f.metrics) do
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", 20 + (i - 1) * (metricWidth + 8), -72); card:SetSize(metricWidth, 58)
    end
    f.nameSort:ClearAllPoints(); f.nameSort:SetPoint("TOPLEFT", 20, -182); f.nameSort:SetSize(NAME_W, 36)
    f.rateSort:ClearAllPoints(); f.rateSort:SetPoint("TOPLEFT", 20 + NAME_W, -182); f.rateSort:SetSize(RATE_W, 36)
    for i, header in ipairs(f.dates) do
        local raid = self.data and self.data.days[i]; header.raid = raid; header:SetShown(raid ~= nil)
        if raid then
            header:ClearAllPoints(); header:SetPoint("TOPLEFT", 20 + dateStart + (i - 1) * self.columnWidth, -182)
            header:SetSize(self.columnWidth, 36)
            header.label:SetText(("%02d/%02d"):format(raid.day % 100, math.floor(raid.day / 100) % 100))
            header.count:SetText(raid.complete and (raid.present .. "/" .. raid.total) or "...")
            header.bg:SetColorTexture(raid.day == self.day and 0.1 or 0.055, raid.day == self.day and 0.23 or 0.09, raid.day == self.day and 0.32 or 0.12, 1)
            header.line:SetShown(raid.day == self.day)
        end
    end
    for i, row in ipairs(self.rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 20, -ROW_Y - (i - 1) * self.rowHeight); row:SetSize(gridWidth, self.rowHeight)
        for j, cell in ipairs(row.cells) do
            cell:ClearAllPoints(); cell:SetPoint("CENTER", row, "LEFT", dateStart + (j - 0.5) * self.columnWidth, 0)
            cell.missing:ClearAllPoints(); cell.missing:SetPoint("CENTER", row, "LEFT", dateStart + (j - 0.5) * self.columnWidth, 0)
        end
    end
    f.scaleText:SetText(math.floor(f:GetScale() * 100 + 0.5) .. "%")
end
function A:RenderRows()
    if not self.data or not self.filtered then return end
    local f, total = self.frame, #self.filtered
    self.offset = math.max(0, math.min(self.offset or 0, math.max(0, total - self.visible)))
    for i, row in ipairs(self.rows) do
        local p = i <= self.visible and self.filtered[self.offset + i]
        row.player = p; row:SetShown(p ~= nil)
        if p then
            local info = C_CreatureInfo.GetClassInfo(p.classID)
            local color = info and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.classFile]
            local guest = p.current and not C:Resolve(p.name)
            row.name:SetText(short(p.name) .. (guest and " (ext.)" or ""))
            row.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
            row.badge:SetText(not p.current and "Past" or "")
            row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
            local coords = info and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info.classFile]
            row.icon:SetTexCoord(unpack(coords or {0, 1, 0, 1}))
            row.icon:SetDesaturated(not p.current)
            row.rate:SetText(p.rate and (p.rate .. "%") or "--")
            row.rate:SetTextColor(p.rate and p.rate < 50 and 1 or 0.5, p.rate and p.rate < 50 and 0.62 or 0.85, 0.65)
            row.track:SetShown(p.expected > 0); row.progress:SetShown(p.expected > 0 and p.present > 0)
            row.progress:SetWidth(math.max(1, (RATE_W - 24) * (p.rate or 0) / 100))
        else row.name:SetText(""); row.rate:SetText("") end
        for j, cell in ipairs(row.cells) do
            local raid = p and self.data.days[j]
            local saved = raid and p.cells[raid.day]
            cell.record, cell.slot, cell.day, cell.player = saved and saved.record, saved and saved.slot, raid and raid.day, p
            cell:SetShown(saved ~= nil)
            cell.missing:SetShown(p ~= nil and raid ~= nil and saved == nil)
            if raid then cell.missing:SetText(raid.complete and "-" or "?") end
            if saved then
                cell:SetChecked(saved.record[5] == 1); cell:SetEnabled(C:CanEdit() and raid.complete)
                cell:SetBackdropColor(0.04, saved.record[5] == 1 and 0.17 or 0.065, 0.085, 1)
                cell:SetBackdropBorderColor(saved.record[5] == 1 and 0.25 or 0.24, saved.record[5] == 1 and 0.58 or 0.31, 0.34, 1)
            end
        end
    end
    f.previous:SetEnabled(self.offset > 0); f.next:SetEnabled(self.offset + self.visible < total)
    f.page:SetText(total > 0 and ((self.offset + 1) .. "-" .. math.min(total, self.offset + self.visible) .. " of " .. total) or "0 players")
    local empty = #self.data.days == 0
    f.empty:SetShown(empty or total == 0)
    f.empty.title:SetText(empty and "Start your team's attendance history" or "No matching players")
    f.empty.detail:SetText(empty and "Create a raid to save the current lineup, then check who attended.\nRaid dates and attendance rates appear here." or "Try another name or class, or turn off Current roster only.")
    if empty then for _, row in ipairs(self.rows) do row:Hide() end end
end
function A:Settings()
    local root = ForeverRaidTeamsDB
    if type(root) ~= "table" then return {} end
    if self.layoutRoot ~= root then
        local clean = {}
        for i = 1, 5 do
            local v = type(root.attendanceLayout) == "table" and root.attendanceLayout[i]
            if type(v) == "number" and v == v and math.abs(v) < 32768 then clean[i] = v end
        end
        root.attendanceLayout = clean; self.layoutRoot, self.layoutSettings = root, clean
    end
    return self.layoutSettings
end
function A:SaveLayout()
    local f = self.frame
    local left, bottom, w, h = f:GetRect()
    if type(left) ~= "number" or type(bottom) ~= "number" then return end
    local settings, scale = self:Settings(), f:GetEffectiveScale()
    settings[1], settings[2], settings[3], settings[4], settings[5] = w, h, f:GetScale(), (left + w / 2) * scale, (bottom + h / 2) * scale
end
function A:ApplyLayout(w, h, scale, x, y)
    local f = self.frame
    local maximumScale = math.min(1.25, (UIParent:GetWidth() - 40) / MIN_W, (UIParent:GetHeight() - 40) / MIN_H)
    scale = math.max(0.35, math.min(maximumScale, scale))
    local maxW = math.max(MIN_W, math.min(MAX_W, (UIParent:GetWidth() - 40) / scale))
    local maxH = math.max(MIN_H, math.min(MAX_H, (UIParent:GetHeight() - 40) / scale))
    self.settingLayout = true
    f:SetScale(scale); f:SetResizeBounds(MIN_W, MIN_H, maxW, maxH); f:SetSize(math.max(MIN_W, math.min(maxW, w)), math.max(MIN_H, math.min(maxH, h)))
    f:ClearAllPoints()
    if x and y then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / f:GetEffectiveScale(), y / f:GetEffectiveScale()) else f:SetPoint("CENTER") end
    self.settingLayout = nil; self:Layout()
    if self.data then self:RenderRows() end
end
function A:RestoreLayout(reset)
    local settings = reset and {} or self:Settings()
    local scale = settings[3] or math.min(1, (UIParent:GetWidth() - 40) / DEFAULT_W, (UIParent:GetHeight() - 40) / DEFAULT_H)
    self:ApplyLayout(settings[1] or DEFAULT_W, settings[2] or DEFAULT_H, scale, settings[4], settings[5])
end
function A:ScaleBy(delta)
    local f = self.frame; self:ApplyLayout(f:GetWidth(), f:GetHeight(), f:GetScale() + delta)
    self:SaveLayout()
end
function A:Open(team)
    if not C.db or not M.Integer(team, 1, M.TEAMS) then return end
    if addon.Schedule then addon.Schedule:Close() end
    if addon.UI then
        addon.UI:CancelDrag(); addon.UI:CloseGuest(); addon.UI:CloseClearConfirmation(); addon.UI:CloseArmory()
        if addon.UI.browser then addon.UI.browser.search:ClearFocus() end
    end
    self:CreateFrame(); self:Close()
    self.team, self.db, self.guild = team, C.db, C.guild; C.attendanceTeam = team
    self.offset, self.sort, self.desc, self.rosterOnly = 0, "name", false, false
    C.listeners = C.listeners or {}; C.listeners[self.listener] = true
    self:RestoreLayout(); self.frame:Show(); self:Refresh()
    if C.sync then C.sync:AttendanceHello(team) end
end
function A:CreateFrame()
    if self.frame then return end
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); self.frame = f
    f:Hide(); f:SetSize(DEFAULT_W, DEFAULT_H); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:SetResizable(true)
    backdrop(f, 0.025, 0.04, 0.055)
    local accent = f:CreateTexture(nil, "ARTWORK"); accent:SetColorTexture(0.15, 0.6, 0.85, 0.7)
    accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1); accent:SetHeight(1)
    f.header = CreateFrame("Frame", nil, f); f.header:SetPoint("TOPLEFT", 1, -2); f.header:SetPoint("TOPRIGHT", -1, -2); f.header:SetHeight(60)
    fill(f.header, 0.055, 0.08, 0.11, 1); f.header:EnableMouse(true); f.header:RegisterForDrag("LeftButton")
    f.header:SetScript("OnDragStart", function() f:StartMoving() end)
    f.header:SetScript("OnDragStop", function() f:StopMovingOrSizing(); self:SaveLayout() end)
    f.title = text(f.header, "Attendance", "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 19, -12)
    f.subtitle = text(f.header, "", "GameFontDisableSmall"); f.subtitle:SetPoint("TOPLEFT", 20, -36); f.subtitle:SetWidth(500)
    f.access = text(f.header, ""); f.access:SetPoint("TOPRIGHT", -310, -20)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -3, -3); x:SetScript("OnClick", function() self:Close() end)
    x:SetFrameLevel(f.header:GetFrameLevel() + 2)
    f.create = button(f, "+  New raid", 128, function() self:RequestCreate() end, true); f.create:SetPoint("TOPRIGHT", -44, -18)
    -- Header dragging must never intercept these buttons, including after hide/show.
    f.create:SetFrameLevel(f.header:GetFrameLevel() + 2)
    f.delete = button(f, "Delete raid", 100, function() self:RequestConfirm("delete") end)
    f.delete:SetPoint("RIGHT", f.create, "LEFT", -10, 0); f.delete:SetFrameLevel(f.header:GetFrameLevel() + 2)
    f.delete:SetBackdropColor(0.2, 0.075, 0.075, 1)
    f.metrics = {}
    for i, label in ipairs({"SELECTED RAID", "PRESENT", "ABSENT", "ATTENDANCE RATE"}) do
        local card = CreateFrame("Frame", nil, f, "BackdropTemplate"); f.metrics[i] = card; backdrop(card, 0.045, 0.065, 0.085)
        card.label = text(card, label, "GameFontDisableSmall"); card.label:SetPoint("TOPLEFT", 12, -9)
        card.value = text(card, "", "GameFontHighlight"); card.value:SetPoint("TOPLEFT", 12, -29)
        card.value:SetTextColor(i == 2 and 0.4 or (i == 3 and 1 or 0.85), i == 3 and 0.6 or 0.86, i == 3 and 0.48 or 0.95)
        card.detail = text(card, "", "GameFontDisableSmall"); card.detail:SetPoint("BOTTOMRIGHT", -10, 10)
        card:EnableMouse(true); card:SetScript("OnEnter", function()
            tip(card, label, i == 4 and "Present player-raids / rostered player-raids across complete saved dates. Only raids that listed a player count toward their rate."
                or (i == 3 and "Unchecked players in the selected raid are counted as absent." or "Select a date heading below to view that raid."))
        end); card:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    f.search = CreateFrame("EditBox", nil, f, "SearchBoxTemplate"); f.search:SetPoint("TOPLEFT", 24, -146); f.search:SetSize(250, 24)
    f.search:SetAutoFocus(false); f.search:SetMaxLetters(80)
    f.search:HookScript("OnTextChanged", function() if not self.changingSearch then self.offset = 0; self:Filter() end end)
    f.search:SetScript("OnEscapePressed", function() f.search:SetText(""); f.search:ClearFocus() end)
    f.rosterOnly = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate"); f.rosterOnly:SetSize(22, 22); f.rosterOnly:SetPoint("TOPLEFT", 290, -146)
    f.rosterOnly.Text:SetText("Current roster only")
    f.rosterOnly:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self.rosterOnly = not not f.rosterOnly:GetChecked(); self.offset = 0; self:Filter() end)
    f.mark = button(f, "Mark current raid", 144, function()
        if not self:Context() then return end
        local ok, why = C:MarkAttendanceRaid(self.team, self.day)
        f.status:SetText(why or ""); if ok then self.undo = nil; self:Refresh() end
    end); f.mark:SetPoint("TOPRIGHT", -20, -145)
    f.mark:HookScript("OnEnter", function() tip(f.mark, "Mark current raid", "Checks connected players from the selected date's lineup. Previously checked players stay present. Other players do not need the addon.") end)
    f.mark:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.actions = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate"); f.actions:SetSize(120, 26); f.actions:SetPoint("TOPRIGHT", -176, -145); f.actions:SetDefaultText("Raid actions")
    f.actions:SetupMenu(function(_, root)
        if not self:Context() or not C:CanEdit() or not C:AttendanceComplete(self.team, self.day) then return end
        root:CreateButton("Copy lineup to date...", function() self:RequestCreate("copy") end)
        root:CreateButton("Move raid to date...", function() self:RequestCreate("move") end)
        root:CreateButton("Mark all present...", function() self:RequestConfirm("present") end)
        root:CreateButton("Clear all checks...", function() self:RequestConfirm("absent") end)
    end)
    local function sort(field)
        if self.sort == field then self.desc = not self.desc else self.sort, self.desc = field, field == "rate" end
        self.offset = 0; self:Filter()
    end
    f.nameSort = button(f, "Player", NAME_W, function() sort("name") end)
    f.rateSort = button(f, "Attendance", RATE_W, function() sort("rate") end)
    f.dates = {}
    for i = 1, M.ATTENDANCE_LIMIT do
        local b = CreateFrame("Button", nil, f); f.dates[i] = b
        b.bg = fill(b, 0.055, 0.09, 0.12, 1)
        b.label = text(b, ""); b.label:SetPoint("TOP", 0, -4); b.label:SetJustifyH("CENTER")
        b.count = text(b, "", "GameFontDisableSmall"); b.count:SetPoint("BOTTOM", 0, 4); b.count:SetJustifyH("CENTER")
        b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(0.3, 0.7, 1, 0.8); b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(1)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        b:SetScript("OnClick", function() if b.raid then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self:SelectDay(b.raid.day) end end)
        b:SetScript("OnEnter", function() if b.raid then tip(b, longDate(b.raid.day), b.raid.complete and (b.raid.present .. " / " .. b.raid.total .. " present. Click to select this raid.") or "Waiting for the complete attendance snapshot.") end end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    self.rows = {}
    for i = 1, M.SLOTS do
        local row = CreateFrame("Frame", nil, f); self.rows[i] = row
        fill(row, 0.09, 0.13, 0.17, i % 2 == 0 and 0.4 or 0.16)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(16, 16); row.icon:SetPoint("LEFT", 7, 0)
        row.name = text(row, ""); row.name:SetPoint("LEFT", 31, 0); row.name:SetWidth(NAME_W - 76)
        row.badge = text(row, "", "GameFontDisableSmall"); row.badge:SetPoint("LEFT", NAME_W - 37, 0)
        row.rate = text(row, ""); row.rate:SetPoint("CENTER", row, "LEFT", NAME_W + RATE_W / 2, 1); row.rate:SetJustifyH("CENTER")
        row.track = row:CreateTexture(nil, "BACKGROUND"); row.track:SetColorTexture(0.15, 0.22, 0.27, 0.5); row.track:SetSize(RATE_W - 24, 2); row.track:SetPoint("BOTTOMLEFT", NAME_W + 12, 3)
        row.progress = row:CreateTexture(nil, "ARTWORK"); row.progress:SetColorTexture(0.3, 0.72, 0.6, 0.65); row.progress:SetHeight(2); row.progress:SetPoint("BOTTOMLEFT", NAME_W + 12, 3)
        row:SetScript("OnEnter", function()
            local p = row.player; if not p then return end
            tip(row, p.name, (p.current and "Current team roster" or "Past team member") .. "\n" .. p.present .. " / " .. p.expected .. " rostered raids attended. Not rostered dates do not count as absences.")
        end); row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.cells = {}
        for j = 1, M.ATTENDANCE_LIMIT do
            local cell = CreateFrame("CheckButton", nil, row, "BackdropTemplate"); row.cells[j] = cell
            cell:SetSize(16, 16); backdrop(cell, 0.04, 0.065, 0.085)
            cell:SetHitRectInsets(-6, -6, -4, -4)
            cell:SetCheckedTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            cell:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
            cell.missing = text(row, "", "GameFontDisableSmall"); cell.missing:SetWidth(18); cell.missing:SetJustifyH("CENTER")
            cell:SetScript("OnClick", function() self:Toggle(cell) end)
            cell:SetScript("OnEnter", function()
                if not cell.record or not cell.player then return end
                tip(cell, short(cell.player.name) .. " / " .. longDate(cell.day),
                    (cell.record[5] == 1 and "Present" or "Absent") .. (C:CanEdit() and "\nClick to change. Saves and shares automatically." or "\nOfficers and the guild master can edit attendance."))
            end); cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        row:Hide()
    end
    f.empty = CreateFrame("Frame", nil, f); f.empty:SetPoint("CENTER", 0, -24); f.empty:SetSize(500, 140)
    f.empty.title = text(f.empty, "", "GameFontHighlight"); f.empty.title:SetPoint("TOP", 0, -12); f.empty.title:SetJustifyH("CENTER")
    f.empty.detail = text(f.empty, "", "GameFontDisableSmall"); f.empty.detail:SetPoint("TOP", 0, -40); f.empty.detail:SetSize(460, 40); f.empty.detail:SetWordWrap(true); f.empty.detail:SetJustifyH("CENTER")
    f.empty.create = button(f.empty, "+  Create first raid", 160, function() self:RequestCreate() end, true); f.empty.create:SetPoint("TOP", 0, -95)
    f.legend = text(f, "Checked: present    Empty: absent    -: not rostered    ?: syncing", "GameFontDisableSmall"); f.legend:SetPoint("BOTTOMLEFT", 20, 35)
    f.status = text(f, "", "GameFontDisableSmall"); f.status:SetPoint("BOTTOMLEFT", 230, 14); f.status:SetWidth(400)
    f.undo = button(f, "Undo", 52, function() self:Undo() end); f.undo:SetPoint("LEFT", f.status, "RIGHT", 8, 0); f.undo:Hide()
    f.scaleDown = button(f, "-", 24, function() self:ScaleBy(-0.05) end); f.scaleDown:SetPoint("BOTTOMLEFT", 20, 8)
    f.scaleText = text(f, "", "GameFontDisableSmall"); f.scaleText:SetPoint("LEFT", f.scaleDown, "RIGHT", 5, 0); f.scaleText:SetWidth(34)
    f.scaleUp = button(f, "+", 24, function() self:ScaleBy(0.05) end); f.scaleUp:SetPoint("LEFT", f.scaleText, "RIGHT", 5, 0)
    f.reset = button(f, "Reset", 60, function() self:RestoreLayout(true); self:SaveLayout() end); f.reset:SetPoint("LEFT", f.scaleUp, "RIGHT", 8, 0)
    f.previous = button(f, "<", 26, function() self.offset = self.offset - self.visible; self:RenderRows() end); f.previous:SetPoint("BOTTOMRIGHT", -176, 8)
    f.page = text(f, "", "GameFontDisableSmall"); f.page:SetPoint("LEFT", f.previous, "RIGHT", 6, 0); f.page:SetWidth(100); f.page:SetJustifyH("CENTER")
    f.next = button(f, ">", 26, function() self.offset = self.offset + self.visible; self:RenderRows() end); f.next:SetPoint("BOTTOMRIGHT", -32, 8)
    f.resize = CreateFrame("Button", nil, f); f.resize:SetSize(20, 20); f.resize:SetPoint("BOTTOMRIGHT", -1, 1)
    f.resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); f.resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    f.resize:SetScript("OnMouseDown", function(_, mouse) if mouse == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end end)
    f.resize:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); self:Layout(); if self.data then self:RenderRows() end; self:SaveLayout() end)
    f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", function(_, delta) if self.filtered then self.offset = self.offset - delta * 3; self:RenderRows() end end)
    f.createShade = CreateFrame("Frame", nil, f); f.createShade:SetAllPoints(); f.createShade:SetFrameLevel(f:GetFrameLevel() + 20); f.createShade:EnableMouse(true); fill(f.createShade, 0, 0, 0, 0.65); f.createShade:Hide()
    f.createShade:SetScript("OnMouseDown", function() self:CloseCreate() end)
    f.createPane = CreateFrame("Frame", nil, f.createShade, "BackdropTemplate"); f.createPane:SetSize(420, 230); f.createPane:SetPoint("CENTER"); f.createPane:EnableMouse(true); backdrop(f.createPane, 0.045, 0.075, 0.1); f.createPane:Hide()
    f.formTitle = text(f.createPane, "New raid", "GameFontNormalLarge"); f.formTitle:SetPoint("TOPLEFT", 20, -18)
    text(f.createPane, "Raid date (YYYY-MM-DD)", "GameFontDisableSmall"):SetPoint("TOPLEFT", 20, -53)
    f.input = CreateFrame("EditBox", nil, f.createPane, "InputBoxTemplate"); f.input:SetPoint("TOPLEFT", 25, -77); f.input:SetSize(210, 26); f.input:SetAutoFocus(false); f.input:SetMaxLetters(10)
    f.input:SetScript("OnEnterPressed", function() self:NewRaid() end); f.input:SetScript("OnEscapePressed", function() self:CloseCreate() end)
    f.today = button(f.createPane, "Today", 100, function() f.input:SetText(date("%Y-%m-%d", C:WallTime())); f.createError:SetText("") end); f.today:SetPoint("TOPRIGHT", -20, -76)
    f.retention = text(f.createPane, "", "GameFontDisableSmall"); f.retention:SetPoint("TOPLEFT", 20, -119); f.retention:SetSize(380, 30); f.retention:SetWordWrap(true)
    f.createError = text(f.createPane, ""); f.createError:SetPoint("TOPLEFT", 20, -153); f.createError:SetWidth(380); f.createError:SetTextColor(1, 0.6, 0.4)
    f.saveRaid = button(f.createPane, "Create raid", 180, function() self:NewRaid() end, true); f.saveRaid:SetPoint("BOTTOMLEFT", 20, 18)
    f.cancelRaid = button(f.createPane, "Cancel", 180, function() self:CloseCreate() end); f.cancelRaid:SetPoint("BOTTOMRIGHT", -20, 18)
    f.confirmPane = CreateFrame("Frame", nil, f.createShade, "BackdropTemplate"); f.confirmPane:SetSize(420, 230); f.confirmPane:SetPoint("CENTER"); f.confirmPane:EnableMouse(true); backdrop(f.confirmPane, 0.045, 0.075, 0.1); f.confirmPane:Hide()
    f.confirmTitle = text(f.confirmPane, "", "GameFontNormalLarge"); f.confirmTitle:SetPoint("TOPLEFT", 20, -20)
    f.confirmDetail = text(f.confirmPane, ""); f.confirmDetail:SetPoint("TOPLEFT", 20, -58); f.confirmDetail:SetSize(380, 100); f.confirmDetail:SetWordWrap(true)
    f.confirmYes = button(f.confirmPane, "Confirm", 180, function() self:Confirm() end); f.confirmYes:SetPoint("BOTTOMLEFT", 20, 18)
    f.confirmNo = button(f.confirmPane, "Cancel", 180, function() self:CloseCreate() end); f.confirmNo:SetPoint("BOTTOMRIGHT", -20, 18)
    self.listener = function() self:QueueRefresh() end
    f:SetScript("OnSizeChanged", function() if not self.settingLayout and self.rows then self:Layout(); if self.data then self:RenderRows() end end end)
    f:SetScript("OnHide", function() if self.team then self:Close() end end)
end
