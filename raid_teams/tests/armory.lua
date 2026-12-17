local ctx = ...
local C, M, UI, cf = ctx.C, ctx.M, ctx.addon.UI, ctx.cf
local checks = 0
local function check(v, why) checks = checks + 1; assert(v, why) end
assert(loadfile("raid_teams/ForeverRaidTeams/Professions.lua"))("ForeverRaidTeams", ctx.addon)
local P = ctx.addon.Professions
cf.SetDisplayMode = ctx.nativeGuard(cf.SetDisplayMode)
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show(); UI:OpenTeams()
assert(C:SaveSlot(1, 1, "Raider", 8, 3, 1))
assert(C:SaveSlot(1, 2, "Jump Scared", 4, 3, 2, true))
local digest = M.Digest(C.db)
GetCurrentRegion = function() return 3 end
local function open(slot) UI:Edit(slot); UI.inspector.armory:Click() end
open(1)
local f = UI.armoryDialog
check(f:IsVisible() and f.name == C:Canonical("Raider") and f.edit.focus and f.edit.highlighted,
    "an assigned player's button opens their selected, copyable link")
check(f.url == "https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character/raider", "EU is detected from the client region")
UI:ShowArmory("Okare Castro-Realm")
check(f.edit:GetText() == "https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character/okare-castro",
    "the selected EU link omits the realm and ends exactly at the character slug")
UI:ShowArmory("Raider-Realm")
check(M.Digest(C.db) == digest and UI.selectedSlot == 1, "the inspector armory button never changes the selected assignment")
f.region:Choose("us")
check(f.url == "https://worldofwarcraft.blizzard.com/en-us/forever/us/armory/character/raider", "region selection immediately changes the copied link")
f.fallback:Click()
check(f.url:find("?q=Raider", 1, true) and f.fallback:GetText() == "Profile link", "the fallback links to Blizzard's character-name search")
f.fallback:Click()
check(f.url:match("/raider$"), "a normal name can return to its direct profile link")
f.close:Click()
check(not f:IsShown() and not f.name and not f.url and f.edit:GetText() == "" and not f.edit.focus, "close clears the copied player's URL, name and focus")
open(2)
check(f.url == "https://worldofwarcraft.blizzard.com/en-us/forever/us/armory/character/jump-scared", "Forever two-part guest names use the official hyphenated profile format")
f.close:Click()
UI.armoryRegion = nil; GetCurrentRegion = function() return 110 end
open(2)
check(not f.url and f.edit:GetText() == "" and f.region.defaultText == "Choose region", "unknown Forever region IDs do not silently generate a link for the wrong region")
f.region:Choose("eu")
check(f.url:find("/forever/eu/", 1, true) and f.edit.focus and f.edit.highlighted, "an explicit region choice activates the copy field")
check(UI:ArmoryURL("O'Neil Gray-Realm", "eu") == "https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character?q=O%27Neil%20Gray",
    "apostrophes are encoded in a reliable name search instead of guessing the website's slug")
check(UI:ArmoryURL("Papa Päven", "eu"):find("Papa%20P%C3%A4ven", 1, true), "UTF-8 names are percent encoded byte-correctly")
check(not UI:ArmoryURL("Name", "unknown") and not UI:ArmoryURL("Bad|link", "eu"), "unsupported regions and unsafe text cannot produce a link")
UI:ShowArmory("O'Neil Gray-Realm")
check(f.searchOnly and not f.fallback.enabled and f.url:find("?q=O%27Neil%20Gray", 1, true), "special-character names clearly use the search fallback")
f.close:Click()
assert(C:SaveSlot(1, 1, "Master", 1, 1, 2))
open(1)
check(f.name == C:Canonical("Master") and f.url:match("/master$"), "reused slot buttons resolve the current player rather than a captured old name")
f.close:Click(); assert(C:RemoveSlot(1, 1)); UI.inspector.armory:Click()
check(not f:IsShown() and not UI.inspector:IsShown(), "empty slots have no armory control or stale click target")
UI.browser.search:SetText("Raider")
local before = M.Digest(C.db)
check(not UI.browser.rows[1].armory and not UI.rows[2].armory and UI.browser.search:GetText() == "Raider",
    "group and candidate rows have no per-player armory buttons")
local master = C.me; C.me = C:Resolve("Raider"); UI:Refresh()
open(2)
check(f:IsVisible() and M.Digest(C.db) == before, "ordinary guild members can read public armory links without gaining edit permissions")
f.close:Click(); C.me = master; UI:Refresh()
local frames = #ctx.frames
for i = 1, 50 do open(2); f.close:Click() end
check(#ctx.frames == frames, "all players share one reusable copy window")
assert(C:SaveSlot(1, 1, "Raider", 8, 3, 1))
assert(C:SaveSlot(1, 3, "Master", 1, 1, 2))
assert(C:SaveSlot(2, 1, "Officer", 5, 2, 1))
assert(C:SetProfessions(186, 300, 202, 275, 0, 0, 0, "Raider"))
assert(C:SetProfessions(164, 300, 202, 0, 0, 0, 0, "Master"))
assert(C:SetProfessions(202, 300, 186, 300, 0, 0, 0, "Officer"))
UI:Edit(1)
local details = UI.inspector.details
check(#details == 3 and details[3] == UI.inspector.armory
    and details[1].icon:GetTexture() == M.professionByID[202].icon
    and details[2].icon:GetTexture() == M.professionByID[186].icon,
    "selection displays both shared primary professions alongside the single armory button")
local tooltip, addLine = {}, GameTooltip.AddLine
GameTooltip.AddLine = function(_, text) tooltip[#tooltip + 1] = text end
details[1].scripts.OnEnter()
check(tooltip[1] == "Engineering" and tooltip[2] == "Skill: 275 / 300",
    "the first sorted circle shows the correct crafting profession skill in its tooltip")
tooltip = {}; details[2].scripts.OnEnter()
check(tooltip[1] == "Mining" and tooltip[2] == "Skill: 300 / 300",
    "the gathering circle retains its own skill after reordering")
tooltip = {}; details[3].scripts.OnEnter()
check(tooltip[1] == "Armory", "the armory tooltip uses a concise title without repeating the player's name")
GameTooltip.AddLine = addLine
check(details[1].icon.mask and details[2].icon.mask and details[3].icon.mask,
    "all three icons use native circular portrait masks")
check(UI.engineers.count == 2 and UI.engineers.missing == 1
    and UI.summary:GetText():find("|T" .. M.professionByID[202].icon .. ":12:12:0:0|t 2", 1, true),
    "engineer total includes either primary slot and unknown skill, excludes other teams and flags the guest's missing data")
assert(M.Edit(C.db, C.me.guid, 104, C:Canonical("Raider"), 8, 3, 1)); C:Changed()
check(UI.engineers.count == 2, "temporary duplicate assignments from synchronization never double-count an engineer")
assert(C:RemoveSlot(1, 4))
assert(C:SetProfessions(197, 250, 186, 300, 0, 0, 0, "Raider"))
check(UI.engineers.count == 1 and details[1].icon:GetTexture() == M.professionByID[197].icon,
    "profession changes refresh the selected icons and team total immediately without scrolling")
UI:Edit(2)
check(not details[1].icon:IsShown() and details[1].empty:IsShown() and not details[1].icon:GetTexture()
    and not details[2].icon:IsShown(), "selecting an unknown guest clears the previous player's profession icons")
details[1]:Click()
check(not P.active, "guest placeholders do not open an unrelated guild profession profile")
UI:Edit(1); details[1]:Click()
check(P.active and P.editGuid == C:Resolve("Raider").guid and not UI.active,
    "officers can open the exact selected player's existing profession editor")
UI:OpenTeams()
C.me = C:Resolve("Raider"); UI:Edit(3); details[1]:Click()
check(not P.active and UI.active, "ordinary members cannot edit another player's professions through the circles")
C.me = master
for _, size in ipairs({{500, 325}, {580, 360}, {700, 420}, {800, 540}}) do
    UI.panel:SetSize(size[1], size[2]); UI:Layout()
    local form = UI.inspector
    local previous
    for _, b in ipairs(details) do
        local _, y, width, height = b:GetRect()
        check(not previous or b.point[4] - previous == math.floor(form:GetWidth() / 4), "circle centers are evenly spaced")
        previous = b.point[4]
        check(width == height and -b.point[5] + height < -form.class.point[3], "circular controls fit above class and role fields")
    end
    check(-form.spec.point[3] + form.spec:GetHeight() <= -form.offSpec.point[3]
        and -form.offSpec.point[3] + form.offSpec:GetHeight() < form:GetHeight(),
        "both spec icon rows fit without overlap at every supported size")
    local ax, ay, aw, ah = form.assist:GetRect()
    local px, py, pw, ph = details[3]:GetRect()
    check(ax + aw <= px + 0.1 or px + pw <= ax + 0.1 or ay + ah <= py + 0.1 or py + ph <= ay + 0.1,
        "the stacked assist control clears the armory circle at every supported size")
end
open(2); UI.teamButtons[2]:Click()
check(not f:IsShown() and not f.name, "switching teams closes the copy window")
UI.teamButtons[1]:Click(); open(2); cf:Hide()
check(not f:IsShown() and not f.name and not f.url and not f.edit.focus, "closing the guild UI drops player-specific armory data")
check(not details[1].icon:GetTexture() and not details[2].icon:GetTexture(), "closing clears selected profession textures")
print(("PASS selected-player details/armory/engineers: %d checks"):format(checks))
