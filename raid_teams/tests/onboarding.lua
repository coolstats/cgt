local ctx = ...
local C, M, O = ctx.C, ctx.M, ctx.addon.Onboarding
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local function event(name, ...) O.events.scripts.OnEvent(O.events, name, ...) end
CoolGuildToolsCharacterDB = nil
local combat, restricted = false, false
InCombatLockdown = function() return combat end
C_ChatInfo.InChatMessagingLockdown = function() return restricted end
local detected = {1, C:WallTime(), 202, 270, 186, 300, 225, 0, 0}
local oldAuto = ctx.addon.AutoProfessions
ctx.addon.AutoProfessions = {Read = function() return detected end}
event("PLAYER_LOGIN"); ctx.advance(4.99)
check(not O.frame and O.timer and CoolGuildToolsCharacterDB.setupComplete == 0, "first login keeps the popup and its controls unallocated for five seconds")
event("GUILD_ROSTER_UPDATE"); ctx.advance(0.01)
check(O.frame and O.frame:IsShown() and O.frame:GetParent() == UIParent and O.frame.point[1] == "CENTER", "the setup popup opens in the centre at the five-second deadline")
check(O.draft.p1 == 202 and O.draft.p2 == 186 and O.draft.spec == 2, "current skills and available spec prefill the icon choices")
local count = #ctx.frames
O.frame.professions[171]:Click()
check(O.draft.p1 == 202 and O.draft.p2 == 186 and O.frame.status:GetText():find("two", 1, true), "a third primary profession cannot silently replace the first two")
O.frame.professions[186]:Click(); O.frame.professions[171]:Click()
check(O.draft.p1 == 202 and O.draft.p2 == 171, "profession icons toggle a selected skill off and let another be chosen")
O.frame.roles[2]:Click(); O.frame.specs[1]:Click()
check(O.draft.role == 2 and O.draft.spec == 1, "role and spec icons update only the draft before Save")
O.frame.later:Click()
check(not O.frame:IsShown() and not O.draft and CoolGuildToolsCharacterDB.setupComplete == 0, "Later clears the draft without setting the completion flag")
event("GUILD_ROSTER_UPDATE"); event("PLAYER_ENTERING_WORLD"); ctx.advance(30)
check(not O.frame:IsShown(), "dismissal cannot reopen the popup on guild, zone or repeated events in the same login")
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN"); ctx.advance(5)
check(O.frame:IsShown() and #ctx.frames == count, "an incomplete character is prompted next login using the same controls")
O.draft.role = 0
check(not O:Save() and CoolGuildToolsCharacterDB.setupComplete == 0, "saving without a role cannot mark setup complete")
O.frame.roles[3]:Click(); O.frame.specs[3]:Click()
O.frame.offSpecs[3]:Click()
check(O.draft.offSpec==3 and O.draft.spec==3, "full setup accepts matching specs")
O.frame.offSpecs[1]:Click()
check(O.draft.offSpec==1 and not C.db.offSpecs[C.me.name:lower()], "off-spec remains a draft until save")
local oldSet = C.SetProfessions
C.SetProfessions = function() return false, "simulated failure" end
check(not O:Save() and CoolGuildToolsCharacterDB.setupComplete == 0 and O.frame:IsShown(), "a failed guild profile save leaves setup incomplete and editable")
C.SetProfessions = oldSet
local foreignRole = C.db.roles[C:Resolve("Officer").guid]
CoolGuildToolsCharacterDB.recipeFavorites = {[1248805] = true}
check(O:Save(), "Save succeeds for the logged-in character")
check(CoolGuildToolsCharacterDB.recipeFavorites[1248805], "setup preserves private recipe favorites")
local firstData = CoolGuildToolsCharacterDB
check(firstData.offSpec==1 and C:OffSpecFor(C.me.name,1)==1, "full setup shares off-spec")
check(firstData.setupComplete == 1 and firstData.sharePending == 0 and firstData.spec == 3 and firstData.role == 3,
    "successful save persists a numeric completion flag and compact choices per character")
check(C:RoleFor(C.me.name) == 3 and C.db.professions[C.me.guid][3] == 202
    and C.db.professions[C.me.guid][4] == 270 and C.db.professions[C.me.guid][5] == 186
    and C.db.professions[C.me.guid][7] == 225, "existing personal ledgers receive choices while preserving known ranks and secondary skills")
check(C.db.roles[C:Resolve("Officer").guid] == foreignRole, "onboarding cannot change someone else's personal records")
check(not O.frame:IsShown() and not O.draft and not O.timer, "completion closes the popup and drops temporary data")
local profile = C:OwnProfile()
check(profile[2] == 3 and profile[3] == 3, "chosen spec and personal role survive subsequent owner reports instead of being overwritten by automatic detection")
local roleRecord, professionRecord = C.db.roles[C.me.guid], C.db.professions[C.me.guid]
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN"); ctx.advance(6)
check(not O.frame:IsShown() and not O.timer and CoolGuildToolsCharacterDB == firstData, "a completed character never schedules or shows the automatic prompt again")
check(C.db.roles[C.me.guid] == roleRecord and C.db.professions[C.me.guid] == professionRecord,
    "completed logins do not rewrite existing ledger records")
assert(C:SetRole(C.me.name, 1)); roleRecord = C.db.roles[C.me.guid]
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN")
check(C.db.roles[C.me.guid] == roleRecord and C:OwnProfile()[3] == 1, "later role edits remain authoritative over the one-time setup preference")

-- Unguilded characters complete locally and share once a guild is ready.
local guild, db, me, sync = C.guild, C.db, C.me, C.sync
local originalGUID, originalClass = UnitGUID, UnitClass
UnitGUID = function() return "Player-2-ALT" end
UnitClass = function() return "Priest", "PRIEST", 5 end
C.guild, C.db, C.me, C.sync = nil, nil, nil, nil
CoolGuildToolsCharacterDB = nil
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN")
combat = true; ctx.advance(5)
check(not O.frame:IsShown() and O.elapsed and not O.timer, "combat defers the prompt without polling after the five-second deadline")
combat = false; event("PLAYER_REGEN_ENABLED")
check(O.frame:IsShown() and O.draft.guid == "Player-2-ALT" and O.draft.classID == 5, "a second character has independent setup and the correct class icons")
O.frame.roles[2]:Click(); O.frame.specs[2]:Click(); O.frame.none:Click()
O.frame.offSpecs[3]:Click()
event("PLAYER_LEAVING_WORLD")
check(not O.frame:IsShown() and O.draft.role == 2, "loading screens hide the popup while retaining the current draft")
event("PLAYER_ENTERING_WORLD")
check(O.frame:IsShown() and O.draft.role == 2, "returning to the world resumes the unsaved choices")
restricted = true; event("ADDON_RESTRICTION_STATE_CHANGED")
check(not O.frame:IsShown() and not O:Save(), "restrictions hide the dialog and prevent writes or sends")
restricted = false; event("ADDON_RESTRICTION_STATE_CHANGED")
check(O:Save() and CoolGuildToolsCharacterDB.setupComplete == 1 and CoolGuildToolsCharacterDB.sharePending == 1,
    "an unguilded character can finish with sharing queued locally")
local altData = CoolGuildToolsCharacterDB
check(firstData.setupComplete == 1 and firstData.classID == 1 and altData.classID == 5, "per-character variables cannot overwrite another character's completion")
-- Point the fixture guild at the alt to exercise deferred sharing.
local alt = {name = "Alt-Realm", guid = "Player-2-ALT", classID = 5, rank = 4}
C.guild, C.db, C.me, C.sync = guild, M.New(), alt, sync
C.members[alt.name:lower()] = alt; C.byGuid[alt.guid] = alt
event("GUILD_ROSTER_UPDATE")
check(altData.sharePending == 0 and C.db.roles[alt.guid][3] == 2 and C.db.professions[alt.guid][3] == 0
    and C.db.profiles[alt.name][2] == 2, "joining a guild shares the queued role, spec and professions once identity is ready")
local altRole = C.db.roles[alt.guid]
check(C:OffSpecFor(alt.name,5)==3 and not C:SetOwnOffSpec(4,2), "ordinary member shares own queued off-spec only for their class")
for i = 1, 10 do event("GUILD_ROSTER_UPDATE") end
check(C.db.roles[alt.guid] == altRole, "repeated guild updates cannot repeatedly save or rebroadcast setup")
UnitGUID, UnitClass = originalGUID, originalClass
C.guild, C.db, C.me, C.sync = guild, db, me, sync
CoolGuildToolsCharacterDB = firstData
check(SLASH_CGTSETUP1 == "/cgtsetup" and type(SlashCmdList.CGTSETUP) == "function"
    and O.events.events.PLAYER_GUILD_UPDATE and ctx.coreEvents.events.PLAYER_GUILD_UPDATE,
    "Forever's supported guild event allows setup and its real slash command to register")
SlashCmdList.CGTSETUP()
check(O.frame:IsShown() and not O.timer, "manual /cgtsetup reopening bypasses the login delay without clearing completion")
O.frame.close:Click()
check(firstData.setupComplete == 1 and not O.draft, "closing a manual edit preserves the already completed profile")
-- Existing installs receive one compact review, without replacing unrelated character data.
event("PLAYER_LOGOUT")
firstData.roleSpecRevision=1
local options = {scale=1.2}
firstData.cooldownBar=options
local armory=ctx.addon.Armory
ctx.addon.Armory={TalentSpec=function(guid) if guid==C.me.guid then return 2 end end}
local oldProf=C.db.professions[C.me.guid]
event("PLAYER_LOGIN"); ctx.advance(4.99)
check(not O.frame:IsShown(), "returning players get the same five-second delay")
ctx.advance(.01)
check(O.frame:IsShown() and O.draft.review and O.draft.spec==2 and not O.frame.professionPanel:IsShown(),
    "returning character gets a compact review prefilled with active talents")
O.frame.later:Click(); event("GUILD_ROSTER_UPDATE"); ctx.advance(6)
check(not O.frame:IsShown() and firstData.roleSpecRevision==1, "Later leaves the review pending until next login")
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN"); ctx.advance(5)
O.frame.roles[3]:Click(); O.frame.specs[1]:Click()
check(O.draft.offSpec==1, "changing main spec leaves off-spec unchanged")
check(O:Save() and firstData.roleSpecRevision==2 and C.db.profiles[C.me.name][2]==1
    and C:OffSpecFor(C.me.name,1)==1 and firstData.offSpec==1
    and C:RoleFor(C.me.name)==3, "review saves and shares the selected role and spec")
check(C.db.professions[C.me.guid]==oldProf and firstData.cooldownBar==options and firstData.recipeFavorites[1248805],
    "review does not overwrite professions, cooldown preferences or recipe favorites")
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN"); ctx.advance(6)
check(not O.timer and not O.frame:IsShown(), "updated setup revision suppresses future automatic prompts")
O:Open()
check(O.frame.professionPanel:IsShown() and O.frame:GetHeight()==452 and O.draft.offSpec==1, "manual setup retains matching specs after review")
O.frame.offSpecs[0]:Click()
check(O:Save() and C:OffSpecFor(C.me.name,1)==0 and firstData.offSpec==0, "clearing off-spec saves a removal")
O:Close(true)
ctx.addon.Armory=armory
CoolGuildToolsCharacterDB = {setupComplete = 1, classID = 1, role = 99, spec = 9, p1 = 202, p2 = 202}
event("PLAYER_LOGOUT"); event("PLAYER_LOGIN"); ctx.advance(5)
check(CoolGuildToolsCharacterDB.setupComplete == 0 and O.frame:IsShown(), "corrupt completion data is not trusted as a configured character")
event("PLAYER_LOGOUT")
check(not O.timer and not O.draft and not O.frame:IsShown(), "logout cancels delayed work and clears popup state")
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "the one-time prompt adds no per-frame polling") end
ctx.addon.AutoProfessions = oldAuto
print(("PASS per-character onboarding: %d checks"):format(checks))
