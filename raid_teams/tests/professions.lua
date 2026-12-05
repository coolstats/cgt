local ctx = ...
local P, C, M, cf = ctx.addon.Professions, ctx.C, ctx.M, ctx.cf
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
cf.SetDisplayMode = ctx.nativeGuard(cf.SetDisplayMode)
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show()
check(P.tab:IsVisible() and P.tab.Icon:GetTexture() == "Interface\\Icons\\Trade_Alchemy", "profession tab inherits the native frame with its own icon")
local nativeMode = cf:GetDisplayMode()
P.tab:Click()
check(P.active and P.panel:IsVisible() and cf:GetDisplayMode() == nativeMode and cf.MemberList:IsShown(),
    "profession overlay opens without changing or hiding native view state")
check(P.panel:GetFrameStrata() == "HIGH" and not ctx.addon.UI.active, "profession content covers the original roster at the correct strata")
check(#P.matches == 4, "officers can find and edit guild members who have not shared professions")
P.rows[2]:Click()
check(P.draft and P.editGuid == C:Resolve("Officer").guid and P.editorTitle:GetText():find("Officer", 1, true),
    "clicking an empty profession profile opens the named player's editor")
check(#P.matches == 1 and P.rows[1].member.guid == P.editGuid and P.rows[1].selection:IsShown()
    and P.search:GetText() == C:Resolve("Officer").name and not P.timer,
    "the clicked player is immediately visible and highlighted without waiting for a refresh timer")
P:CloseEditor()
P:Edit()
P.primary[1]:Choose(171); P.primary[2]:Choose(182)
P.skills[1]:SetText("300"); P.skills[2]:SetText("250"); P.skills[3]:SetText("225")
P:Save()
local own = C:ProfessionFor(C.me.name)
check(own and own[3] == 171 and own[4] == 300 and own[5] == 182 and own[7] == 225,
    "self editor persists both primary professions and secondary skill")
check(not P.draft and not P.editor:IsShown() and #P.matches == 1 and P.matches[1].guid == C.me.guid,
    "saving closes the editor while keeping the selected player's profile visible")
P.search:SetText("")
local raider = C:Resolve("Raider")
assert(M.MergeProfession(C.db, raider.guid, {1, C:WallTime(), 333, 300, 197, 200, 0, 0, 0}))
local sleeper = C:Resolve("Sleeper")
assert(M.MergeProfession(C.db, sleeper.guid, {1, C:WallTime(), 171, 275, 0, 0, 0, 0, 300}))
C:Changed(); ctx.advance(0.06)
check(#P.matches == 4, "directory includes known offline reports and unknown editable guild members")
check(not P.focusGuid, "clearing the search restores normal directory browsing")
P.professionFilter:Choose(333); P.offlineButton:SetChecked(false); P.offlineButton.scripts.OnClick()
P.search:SetText("nobody"); P.offset = 40
P:Edit(sleeper.name)
check(#P.matches == 1 and P.matches[1].guid == sleeper.guid and P.editGuid == sleeper.guid and P.offset == 0
    and P.filter == 0 and P.offline and P.offlineButton:GetChecked() and P.rows[1].selection:IsShown(),
    "an offline player shortcut overrides conflicting directory filters and a stale scroll offset")
check(P.editor:IsVisible() and P.primary[1].defaultText == "Alchemy" and P.skills[1]:GetText() == "275",
    "the focused offline profile's saved profession values are already open for editing")
C.ordered[#C.ordered + 1] = {name = sleeper.name .. " Jr", guid = "Player-1-00009999", rank = 4, classID = 5, online = false}
P:Refresh()
check(#P.matches == 1 and P.matches[1].guid == sleeper.guid, "player shortcuts select an exact identity even when another name contains theirs")
table.remove(C.ordered)
P:CloseEditor(); P.search:SetText(""); ctx.advance(0.06)
P.professionFilter:Choose(171)
check(#P.matches == 2, "profession filter uses declared IDs")
P.offlineButton:SetChecked(false); P.offlineButton.scripts.OnClick()
check(#P.matches == 1 and P.matches[1].guid == C.me.guid, "online filtering excludes cached offline characters")
P.professionFilter:Choose(0); P.search:SetText("Enchanting"); ctx.advance(0.06)
check(#P.matches == 1 and P.matches[1].guid == raider.guid, "directory searches by profession name")
P.search:SetText("Raider"); ctx.advance(0.06)
check(#P.matches == 1, "directory searches by player name")
P:Edit(); P.primary[1]:Choose(171); P.primary[2]:Choose(171); P:Save()
check(P.draft and C:ProfessionFor(C.me.name)[5] == 182, "duplicate primary selection is rejected without modifying saved data")
P.primary[2]:Choose(182); P.skills[1]:SetText("999"); P:Save()
check(P.draft and C:ProfessionFor(C.me.name)[4] == 300, "invalid skill levels keep the editor and saved profile intact")
P.skills[1]:SetText("299"); C:Changed(); ctx.advance(0.06)
check(P.skills[1]:GetText() == "299", "incoming updates do not overwrite an unsaved draft")
ctx.addon.UI:OpenTeams()
check(not P.active and not P.panel:IsShown() and ctx.addon.UI.active and not P.draft,
    "raid tab closes the profession overlay and drops unsaved edits")
P:Open()
check(P.active and not ctx.addon.UI.active and not ctx.addon.UI.panel:IsShown(), "profession tab closes Raid Rosters before drawing")
cf.ChatTab:Click()
check(not P.active and not P.panel:IsShown(), "native tabs close the profession overlay")
local master = C.me
C.me = raider
check(not C:CanEdit() and C:SetProfessions(333, 299, 197, 200, 0, 0, 0),
    "a non-officer can publish their own professions")
check(C:ProfessionFor(master.name)[4] == 300 and C:ProfessionFor(raider.name)[4] == 299,
    "self-profile edits never modify someone else's saved professions")
C.me = master
P:Open(); P.search:SetText(""); ctx.advance(0.06)
local officer = C:Resolve("Officer")
C.me = officer
check(C:SetRole(master.name, 2) and C:SetProfessions(333, 280, 197, 250, 0, 0, 0, raider.name),
    "the officer rank can edit other guild members' roles and professions")
check(C:ProfessionFor(raider.name)[4] == 280, "officer editing updates the target's shared ledger")
P:Edit(raider.name); P.skills[1]:SetText("279")
C.me = C:Resolve("Sleeper")
P:Save()
check(P.draft and C:ProfessionFor(raider.name)[4] == 280, "an editor opened before permission loss cannot save another player's professions")
P:CloseEditor(); P:Edit(master.name)
check(not P.draft and not C:SetProfessions(164, 300, 0, 0, 0, 0, 0, master.name),
    "members cannot open an editor or directly edit another player's professions")
C.me = master
local ownBefore = M.ProfessionDigest(C.db)
check(not C:SetProfessions(164, 300, 0, 0, 0, 0, 0, "Missing-Realm") and M.ProfessionDigest(C.db) == ownBefore,
    "an invalid target never falls back to changing the caller's own profile")
P:Edit(raider.name); P.primary[1]:Choose(202); P.skills[1]:SetText("275"); P:Save()
check(not P.draft and C:ProfessionFor(raider.name)[3] == 202 and C:ProfessionFor(master.name)[3] == 171,
    "GM can use the profession editor for another player without changing their own profile")
assert(C:SetProfessions(165, 200, 171, 275, 0, 0, 0, raider.name))
assert(C:SetProfessions(182, 280, 197, 125, 0, 0, 0, officer.name))
P:CloseEditor(); P.search:SetText(""); P:Refresh()
local raiderRow, officerRow
for _, row in ipairs(P.rows) do
    if row.member and row.member.guid == raider.guid then raiderRow = row end
    if row.member and row.member.guid == officer.guid then officerRow = row end
end
check(raiderRow.cells[2]:GetText() == "Alchemy 275" and raiderRow.cells[3]:GetText() == "Leatherworking 200"
    and raiderRow.icons[1]:GetTexture() == M.professionByID[171].icon, "two crafts render alphabetically with their correct skills and icons")
check(officerRow.cells[2]:GetText() == "Tailoring 125" and officerRow.cells[3]:GetText() == "Herbalism 280",
    "crafting takes priority over an alphabetically earlier gathering profession")
local beforeEditor = M.ProfessionDigest(C.db)
P:Edit(raider.name)
check(P.draft[3] == 171 and P.draft[4] == 275 and P.draft[5] == 165 and P.draft[6] == 200
    and P.skills[1]:GetText() == "275" and P.skills[2]:GetText() == "200",
    "the editor opens in the same display order without detaching skill fields")
check(M.ProfessionDigest(C.db) == beforeEditor and C:ProfessionFor(raider.name)[3] == 165,
    "opening a sorted editor does not rewrite or resync the underlying profile")
P.skills[1]:SetText("276"); P:Save()
local savedOrder = C:ProfessionFor(raider.name)
check(savedOrder[3] == 171 and savedOrder[4] == 276 and savedOrder[5] == 165 and savedOrder[6] == 200,
    "saving a reordered editor applies each skill to the displayed profession")
P:CloseEditor()
P:Open(); P:Edit(); P.search:SetText("pending")
cf:Hide()
check(not P.active and not P.timer and not P.matches and not P.draft and P.search:GetText() == "",
    "closing the guild window drops temporary results, draft, query and timer")
check(not P.focusGuid and not P.editGuid, "closing releases the focused player and editor identity")
for _, row in ipairs(P.rows) do check(row.member == nil, "close clears per-row member references") end
check(C:ProfessionFor(C.me.name)[4] == 300, "close retains the shared saved profession ledger")
local before = #ctx.frames
for i = 1, 50 do cf:Show(); P:Open(); cf:Hide() end
check(#ctx.frames == before, "reopening reuses the profession tab and all directory controls")
-- Exercise real Core + detector + editor together, including the reported
-- startup-only scheduling and explicit detection after clearing to None.
-- The indexed API deliberately fails as on clients
-- where only direct skill-line reads are usable.
GetProfessions = function() error("indexed professions unavailable") end
GetProfessionInfo = function() error("indexed professions unavailable") end
C_SkillInfo = {GetSkillLineInfoByID = function(id)
    if id == 202 then return {skillID = 202, rank = 270, maxRank = 300, isHeader = false} end
    if id == 186 then return {skillID = 186, rank = 300, maxRank = 300, isHeader = false} end
end}
assert(loadfile("raid_teams/ForeverRaidTeams/AutoProfessions.lua"))("ForeverRaidTeams", ctx.addon)
local A = ctx.addon.AutoProfessions
A.events.scripts.OnEvent(A.events, "PLAYER_ENTERING_WORLD")
cf:Show(); P:Open(); ctx.advance(1.5)
check(not A.timer and C:ProfessionFor(C.me.name)[3] == 202, "startup detection has finished before testing a later clear")
local read, scans = A.Read, 0
A.Read = function(...) scans = scans + 1; return read(...) end
P:Edit()
P.primary[1]:Choose(0); P.primary[2]:Choose(0)
for _, skill in ipairs(P.skills) do skill:SetText("") end
P:Save()
check(C:ProfessionFor(C.me.name)[3] == 0, "clearing own profile initially saves the requested None values")
ctx.advance(1.5)
check(C:ProfessionFor(C.me.name)[3] == 0 and scans == 0 and not A.timer,
    "clearing own professions no longer schedules automatic detection")
P:Open(); ctx.advance(1)
check(C:ProfessionFor(C.me.name)[3] == 0 and scans == 0 and not A.timer,
    "opening the Professions tab cannot start another scan after startup")
P:Edit(); P.primary[1]:Choose(0); P.primary[2]:Choose(0)
P.detectButton:Click(); ctx.advance(1)
check(P.editGuid == C.me.guid and P.primary[1].defaultText == "Engineering" and P.skills[1]:GetText() == "270",
    "Detect mine explicitly refreshes an open own editor instead of leaving a stale None draft")
check(P.rows[1].cells[2]:GetText() == "Engineering 270" and scans == 2,
    "explicit manual detection still confirms changed skills and redraws the shared directory")
local raiderBefore = M.ProfessionMessage(C.guild, raider.guid, C.db.professions[raider.guid])
P:Edit(raider.name); P.skills[1]:SetText("123")
P.detectButton:Click(); ctx.advance(1)
check(P.editGuid == raider.guid and P.skills[1]:GetText() == "123"
    and M.ProfessionMessage(C.guild, raider.guid, C.db.professions[raider.guid]) == raiderBefore,
    "Detect mine cannot overwrite another person's data or unsaved editor draft")
P:CloseEditor(); P.detectButton:Click(); cf:Hide(); ctx.advance(1)
check(not P.active and not P.draft and not P.matches and not A.onComplete,
    "closing the guild UI during detection cannot reopen it or retain the completion callback")
print(("PASS professions UI: %d checks"):format(checks))
