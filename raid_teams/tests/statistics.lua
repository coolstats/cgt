local ctx = ...
local C, M, S, P, UI, cf = ctx.C, ctx.M, ctx.addon.Statistics, ctx.addon.Professions, ctx.UI, ctx.cf
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local function selectClass(id)
    if S.classID == id then return end
    for _, row in ipairs(S.cards[1].rows) do
        if row.entry and row.entry.classID == (id == 0 and S.classID or id) then row:Click(); return end
    end
    error("Class bar missing")
end
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show()
local A = ctx.addon.Armory
local function openStatistics()
    A.tab:Click()
    A.statisticsButton:Click()
end
check(not S.panel and not S.tab, "statistics does not allocate a separate tab or hidden dashboard")
A.tab:Click()
S:CreatePanel(); S.panel:SetSize(700, 460)
check(A.tab:IsVisible() and A.tab.point[2] == P.tab and A.tab.tooltip == "Guild Armory", "Armory follows Professions")
C.db.profiles = {}; C.db.roles = {}; C.db.professions = {}
local master, officer, raider, sleeper = C:Resolve("Master"), C:Resolve("Officer"), C:Resolve("Raider"), C:Resolve("Sleeper")
local mode, clock = cf:GetDisplayMode(), C.db.clock
A.statisticsButton:Click()
check(S.active and S.panel:IsVisible() and not P.active and not UI.active and cf:GetDisplayMode() == mode,
    "statistics opens without invoking native display setters")
check(S.data.total == 4 and S.data.online == 3 and S.data.guild == 4 and S.data.classes[5] == 1,
    "offline non-addon characters are included in guild classes by default")
check(S.data.specKnown == 0 and S.data.roleKnown == 0 and S.data.profKnown == 0 and S.cards[3].count == 3
    and S.cards[3].rows[1].entry.count == 0 and not S.kpis and not S.subtitle,
    "unreported data is not inferred, and the dashboard has no summary counters or unknown categories")
check(C.db.clock == clock, "reading statistics does not write saved roster records")
assert(C:SaveSlot(1, 1, "Master", 1, 1, 1)); assert(C:SaveSlot(2, 1, "Master", 1, 1, 3))
assert(C:SaveSlot(1, 2, "Guest-Other", 8, 4, 3, true))
C.db.profiles[master.name] = {1, 2, 3, C:WallTime()}
C.db.profiles[raider.name] = {8, 3, 4, C:WallTime()}
C.db.profiles["Former-Realm"] = {5, 1, 2, C:WallTime()}
C.db.professions[master.guid] = {1, C:WallTime(), 202, 300, 186, 300, 100, 0, 0}
C.db.professions[raider.guid] = {1, C:WallTime(), 171, 300, 171, 300, 0, 0, 0} -- Defensive duplicate counting.
C.db.professions["Player-1-FORMER"] = {1, C:WallTime(), 202, 300, 0, 0, 0, 0, 0}
C:Changed(); ctx.advance(0.1)
check(S.data.total == 4 and S.data.specKnown == 2 and S.data.reports == 2 and S.data.specs[12] == 1 and not S.data.specs[11],
    "owner spec reports take precedence over planned specs; multiple teams count only once")
check(S.data.profKnown == 2 and S.data.professions[202] == 1 and S.data.professions[171] == 1 and not S.data.professions[185],
    "profession totals deduplicate each craft and exclude reported secondary skills below 275")
local savedProfessions, savedRoster = C.db.professions, C.ordered
C.db.professions = {
    [master.guid] = {1, C:WallTime(), 202, 275, 186, 274, 275, 274, 0},
    [raider.guid] = {1, C:WallTime(), 171, 274, 171, 300, 0, 0, 0},
    [officer.guid] = {1, C:WallTime(), 202, 0, 186, 274, 0, 0, 0},
    [sleeper.guid] = {1, C:WallTime(), 0, 0, 0, 0, 0, 300, 275},
}
S:Refresh()
check(S.data.profKnown == 3 and S.data.professions[202] == 1 and not S.data.professions[186]
    and S.data.professions[171] == 1 and S.data.professions[185] == 1 and S.data.professions[129] == 1 and S.data.professions[356] == 1,
    "275 qualifies inclusively for both primary slots and all secondary skills; 274 and unknown skill do not count")
check(S.data.total == 4 and S.data.specKnown == 2 and S.data.roleKnown == 2 and S.cards[4].rows[1].entry.total == 3,
    "the profession denominator includes only qualifying members without changing class, role or spec populations")
local professionDrill = S.Build(C, {classID = 1})
check(professionDrill.profKnown == 1 and professionDrill.professions[202] == 1 and professionDrill.professions[185] == 1
    and not professionDrill.professions[186], "profession skill thresholds also apply inside class drill-downs")
C.db.professions[officer.guid][4] = 275; C:Changed(); ctx.advance(0.1)
check(S.data.profKnown == 4 and S.data.professions[202] == 2, "crossing the threshold updates an open chart through existing shared-data refreshes")
C.db.professions[officer.guid][4] = 274
C.ordered = {C:Resolve("Officer")}; S:Refresh()
check(S.data.total == 1 and S.data.profKnown == 0 and not next(S.data.professions) and S.cards[4].rows[1].entry.total == 0,
    "a population with only low or unknown skills has a defined empty profession chart")
C.db.professions, C.ordered = savedProfessions, savedRoster; S:Refresh()
master, officer, raider, sleeper = C:Resolve("Master"), C:Resolve("Officer"), C:Resolve("Raider"), C:Resolve("Sleeper")
master.level, raider.level, sleeper.level = 61, 59, nil
local capped = S.Build(C, {classID = 0})
check(capped.total == 1 and capped.guild == 1 and capped.classPopulation == 1 and capped.classTotals[2] == 1
    and not capped.classTotals[1] and not capped.classTotals[5] and not capped.classTotals[8]
    and capped.roleKnown == 0 and capped.specKnown == 0 and capped.profKnown == 0 and not next(capped.professions),
    "all charts and percentage denominators exclude lower, higher and unknown levels even when shared profiles exist")
local drill = S.Build(C, {classID = 8, offSpec = true})
check(drill.total == 0 and drill.classPopulation == 1 and drill.classTotals[2] == 1 and not next(drill.specs),
    "class drill-down and off-spec retain only the level 60 population")
master.level, raider.level, sleeper.level = 60, 60, 60
ctx.roster[1].level = 59; C:RefreshGuild(); ctx.advance(0.1)
check(C:Resolve("Master").level == 59 and #C.ordered == 4 and C:CanEdit()
    and S.data.total == 3 and S.data.roleKnown == 1 and S.data.specKnown == 1 and S.data.profKnown == 1,
    "native roster level updates refresh statistics without excluding lower-level members from guild tools or permissions")
ctx.roster[1].level = 60; C:RefreshGuild(); ctx.advance(0.1)
check(S.data.total == 4 and S.data.specKnown == 2 and S.data.profKnown == 2,
    "a character reaching level 60 enters the charts on the existing guild-roster update")
master, officer, raider, sleeper = C:Resolve("Master"), C:Resolve("Officer"), C:Resolve("Raider"), C:Resolve("Sleeper")
selectClass(8)
check(S.data.total == 1 and S.specClassShown == 8 and S.cards[3].count == 3 and S.cards[3].rows[3].entry.count == 1
    and S.cards[3].rows[3].entry.total == 1 and S.cards[3].title:GetText() == "Main specs / Mage"
    and not S.specFilter and not S.specSwitch, "class bars choose and label main specs without a separate selector or off-spec button")
selectClass(0)
check(S.data.roles[1] == 1 and S.data.roles[3] == 1 and S.data.roles[0] == 2,
    "planned roles and owner reports are used without including guests or former guild members")
check(S.cards[2].rows[1].entry.total == 2 and S.cards[2].count == 3
    and S.cards[4].rows[4].entry.total == 2 and S.cards[4].count == 12,
    "role and profession percentages use known members without extra absence categories")
local tooltip, addLine = {}, GameTooltip.AddLine
GameTooltip.AddLine = function(_, line) tooltip[#tooltip + 1] = line end
S.cards[2].rows[1].scripts.OnEnter(); GameTooltip.AddLine = addLine
check(tooltip[2] == "1 / 2 characters (50%)" and tooltip[3]:find("role set", 1, true),
    "tooltips state that hidden unassigned members are excluded from role percentages")
local unreportedRoster = C.ordered
C.ordered = {master, officer, raider, sleeper, {name = "UnreportedMage-Realm", guid = "Player-2-UNREPORTED", classID = 8, level = 60, online = false}}
S:Refresh()
check(S.data.classes[8] == 2 and S.cards[3].rows[3].entry.total == 1 and S.cards[3].count == 3,
    "an unreported classmate does not dilute the known-spec distribution or create an unknown bar")
local mageHeight = S.cards[1].rows[7].bar:GetHeight()
selectClass(1)
check(S.cards[1].rows[7].entry.count == 2 and S.cards[1].rows[7].bar:GetHeight() == mageHeight
    and S.cards[1].rows[7].entry.total == 5, "drill-down retains the whole class distribution and bar scale even when another class has more members")
selectClass(0)
C.ordered = unreportedRoster; S:Refresh()
assert(C:SetRole(master.name, 0)); ctx.advance(0.1)
check(S.data.roles[0] == 3, "an explicit Unset remains authoritative over planned/reported roles")
C.db.profiles[master.name] = nil; C:Changed(); ctx.advance(0.1)
check(S.data.planned == 1 and S.data.specs[11] == 1, "saved roster spec is used only when no valid owner report exists")
C.db.profiles[master.name] = {5, 2, 2, C:WallTime()}; C:Changed(); ctx.advance(0.1)
check(S.data.specs[11] == 1, "reports with a mismatched class cannot contaminate the statistics")
selectClass(8)
check(S.data.total == 1 and S.data.specKnown == 1 and S.data.professions[171] == 1 and S.data.online == 1,
    "class drill-down filters role, spec and profession data")
check(S.cards[1].rows[1].entry.count == 1 and S.cards[1].rows[2].entry.count == 1
    and S.cards[1].rows[1].entry.total == 4 and S.cards[1].rows[1].value:GetText() == "1",
    "other class counts and the class-chart percentage denominator remain visible during drill-down")
check(S.cards[1].rows[1].icon.desaturated and S.cards[1].rows[1].icon:GetAlpha() < 1
    and S.cards[1].rows[7].icon:GetAlpha() == 1 and not S.cards[1].rows[7].icon.desaturated,
    "unselected classes are muted while the selected class stays highlighted")
selectClass(0)
check(not S.cards[1].rows[1].icon.desaturated and S.cards[1].rows[1].icon:GetAlpha() == 1, "clearing the class selection restores every class's normal colours")
S.cards[1].rows[1]:Click()
check(S.classID == 1 and S.data.total == 1, "clicking a class bar filters the dashboard")
S.cards[1].rows[7]:Click()
check(S.classID == 8 and S.data.total == 1 and S.cards[1].rows[1].entry.count == 1,
    "clicking a muted bar switches the drill-down without losing the other class counts")
S.cards[1].rows[1]:Click()
S.cards[1].rows[1]:Click()
check(S.classID == 0 and S.data.total == 4, "clicking the class bar again clears its filter")
assert(C:SetOffSpec(master.name, 1, 3)); ctx.advance(0.1)
local offSpecs = S.Build(C, {classID = 0, offSpec = true})
check(offSpecs.specKnown == 1 and offSpecs.specs[13] == 1 and not offSpecs.specs[83]
    and S.data.specs[11] == 1 and S.data.specs[83] == 1,
    "off-spec ledger data remains independent while the dashboard stays on main specs")
assert(C:SetOffSpec(master.name, 1, 2)); ctx.advance(0.1)
check(S.data.specs[11] == 1 and not S.data.specs[12], "off-spec changes cannot replace main specs in the dashboard")
local previousRoster = C.ordered
C.ordered = {master, master, officer}; S:Refresh()
check(S.data.total == 2 and S.data.guild == 2 and S.data.professions[202] == 1, "temporary duplicate roster rows never double-count a character")
C.ordered = previousRoster
local savedProfiles, many = C.db.profiles, {}
C.db.profiles = {}
for _, class in ipairs(M.classes) do
    for spec = 1, 3 do
        local name = "Chart" .. class .. "Spec" .. spec .. "-Realm"
        many[#many + 1] = {name = name, guid = "Player-2-" .. class .. spec, classID = class, level = 60, online = true}
        C.db.profiles[name] = {class, spec, 0, C:WallTime()}
    end
end
C.ordered = many; S.classID = 0; S:Refresh()
check(S.data.specKnown == 27 and S.cards[3].count == 3, "a full 27-spec guild still fits the fixed three-column spec chart")
for _, class in ipairs(M.classes) do
    selectClass(class)
    check(S.specClassShown == class and S.cards[3].rows[1].entry.count == 1 and S.cards[3].rows[2].entry.count == 1
        and S.cards[3].rows[3].entry.count == 1
        and S.cards[3].rows[1].entry.total == 3, "every class remains accessible with the correct within-class denominator")
end
C.ordered, C.db.profiles = previousRoster, savedProfiles; selectClass(0); S:Refresh()
local count = #ctx.frames
for _, size in ipairs({{500, 325}, {700, 460}, {900, 600}}) do
    S.panel:SetSize(size[1], size[2]); S:Refresh()
    check(not S.scroll and not S.viewport and S.cards[2]:GetWidth() * 2 + 12 <= S.content:GetWidth() + 0.1,
        "the dashboard has no scrolling or horizontal overflow")
    local top = -S.content.point[3]
    check(top + S.cards[1]:GetHeight() * 2 + 8 <= size[2] - 10,
        "all four charts fit above the native bottom bar at every supported size")
    for _, card in ipairs(S.cards) do
        for i = 1, card.count do
            local row = card.rows[i]
            local x, y = row.point[2], -row.point[3]
            check(x >= 0 and x + row:GetWidth() <= card:GetWidth() and y + row:GetHeight() <= card:GetHeight(), "all bar hit areas remain inside their chart")
            check(row.bar:GetHeight() > 0 and row.value:GetWidth() > 0, "bars and numeric labels have usable dimensions")
        end
    end
end
check(#ctx.frames == count, "filters and resizing reuse every chart row")
for i = 1, 10 do S:QueueRefresh() end
local pending = S.timer
check(pending ~= nil, "bursts of guild changes share one short refresh timer")
cf:Hide()
check(not S.active and not S.data and not S.timer and pending.cancelled and not C.listeners[S.listener]
    and S.classID == 0 and not S.onlineOnly and not S.offSpec, "closing drops computed tables, subscriptions, timers and filters")
for _, card in ipairs(S.cards) do for _, row in ipairs(card.rows) do check(not row.entry and not row:IsShown(), "closing clears all chart row references") end end
ctx.advance(1); check(not S.timer, "closed dashboard never reschedules work")
cf:Show(); openStatistics(); P.tab:Click()
check(P.active and not S.active and not S.data, "Professions cleanly replaces Statistics")
openStatistics(); UI.tab:Click()
check(UI.active and not S.active, "Raid Rosters cleanly replaces Statistics")
openStatistics(); cf.RosterTab:Click()
check(not S.active and not S.panel:IsShown(), "native tabs close Statistics without editing native view state")
local me = C.me; C.me = raider; openStatistics()
check(S.active, "ordinary guild members can view statistics")
C.me = me
cf.selectedClubId = 999; UI:RefreshTabs()
check(not S.active and not A.tab:IsShown(), "switching communities closes and hides guild-only statistics")
cf.selectedClubId = 12345; UI:RefreshTabs(); openStatistics()
local old = C.ordered; C.ordered = {}; S:Refresh()
check(S.data.total == 0 and S.cards[2].rows[1].entry.total == 0 and S.cards[2].rows[1].value:GetText() == "0",
    "empty/waiting rosters have defined zero totals and percentages")
C.ordered = old; S:Close()
for i = 1, 15 do S:Open(); S:Close() end
check(#ctx.frames == count, "reopening does not leak frames or chart controls")
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "statistics adds no per-frame polling") end
print(("PASS guild statistics: %d checks"):format(checks))
