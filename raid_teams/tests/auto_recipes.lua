local addon, advance = ...
local A, D, C = addon.AutoRecipes, addon.Recipes, addon.Core
local function fire(event, ...)
    assert(A.events.events[event], event)
    A.events.scripts.OnEvent(A.events, event, ...)
end
local me = C.me.guid
local profile = {1, 0, 171, 300, 333, 300, 0, 0, 0}
C.db.professions[me] = profile
local sent, reads, opened, busy = 0, 0, 0, false
local known, book, secret = {[17187] = true}, {}, {}
local changing, foreign = false, false
function issecretvalue(value) return value == secret end
function InCombatLockdown() return busy end
C_SpellBook = {IsSpellKnown = function(id)
    reads = reads + 1
    if id == 22749 then return secret end
    return known[id] or false
end}
C_TradeSkillUI = {
    IsTradeSkillLinked = function() return foreign end,
    IsDataSourceChanging = function() return changing end,
    GetRecipeInfo = function(id)
        if id == 22749 then return {learned = secret} end
        if id == 17635 then error("unavailable") end
        if id == 17580 then return {learned = true, recipeID = 9999} end
        return book[id] and {recipeID = id, learned = true}
    end,
    OpenTradeSkill = function(skill)
        opened = opened + 1
        assert(skill == 333)
        changing = true
        fire("TRADE_SKILL_SHOW")
        return true
    end
}
D.Share = function(sync, force)
    if force then sent = sent + 1 end
end
local function selected(id) return D.Draft().selected[id] end
local function visible() return A.frame and A.frame:IsShown() end
-- No interaction at startup. Combat and a missing guild roster defer all work.
busy = true
fire("PLAYER_ENTERING_WORLD"); advance(2)
assert(reads == 0 and not visible())
busy = false
local member = C.me
C.me = nil; fire("PLAYER_REGEN_ENABLED"); advance(1)
assert(reads == 0)
C.me = member; fire("GUILD_ROSTER_UPDATE"); advance(0.205)
assert(reads > 0 and reads < #D.list and sent == 0, "bounded first batch")
advance(1)
assert(sent == 1 and C.db.recipes[me] == "11479" and opened == 0 and not visible(), "spell mapping, automatic sharing")
local setup = CreateFrame("Frame", nil, UIParent)
addon.Onboarding.frame = setup
setup:Show(); advance(5)
assert(not visible(), "wait for character setup")
setup:Hide(); advance(1)
assert(visible() and A.frame.buttons[1].skill == 333 and not A.frame.buttons[2] and opened == 0)
A.frame.buttons[1]:Click(); advance(1)
assert(opened == 1 and sent == 1 and visible(), "wait for actual data")
book[20034] = true; changing = false; foreign = true
fire("TRADE_SKILL_DATA_SOURCE_CHANGED"); advance(1)
assert(not selected(20034) and sent == 1, "ignore another character's book")
foreign = false
local old = reads
for i = 1, 20 do fire("TRADE_SKILL_LIST_UPDATE") end
advance(1)
assert(reads == old + #D.list and selected(20034) and sent == 2 and not visible(), "one scan for burst, one report")
local draft = {selected = {}}
assert(D.Scan(draft) == 2 and draft.selected[20034] and draft.selected[11479], "manual scan uses both sources")
fire("TRADE_SKILL_SHOW"); advance(1)
assert(sent == 2)
old = reads
fire("PLAYER_LEAVING_WORLD"); fire("PLAYER_ENTERING_WORLD"); fire("GUILD_ROSTER_UPDATE"); advance(5)
assert(reads == old, "no repeat scan on zoning")
known, book = {}, {}
fire("NEW_RECIPE_LEARNED", 1244436)
fire("NEW_RECIPE_LEARNED", secret, nil, 17637)
advance(1)
assert(sent == 3 and selected(17556) and selected(17637) and selected(11479) and selected(20034), "learn event before data, preserve earlier reports")
if visible() then A.frame:Hide() end
fire("TRADE_SKILL_SHOW"); advance(1)
assert(sent == 3 and not visible(), "empty scan never clears data or nags again")
SlashCmdList.CGTRECIPES(); advance(1)
assert(visible() and A.frame.buttons[2]:IsShown(), "explicit retry can prompt again")
A.frame:Hide()
addon.Professions = {recipeDraft = D.Draft()}
fire("NEW_RECIPE_LEARNED", 17636); advance(1)
assert(not selected(17636) and not addon.Professions.recipeDraft.selected[17636])
addon.Professions.recipeDraft = nil; A:ResumeEditor(); advance(1)
assert(selected(17636) and sent == 4)
C_ChatInfo.InChatMessagingLockdown = function() return secret end
fire("NEW_RECIPE_LEARNED", 17576); advance(1)
assert(not selected(17576))
C_ChatInfo.InChatMessagingLockdown = nil
fire("ADDON_RESTRICTION_STATE_CHANGED"); advance(1)
assert(selected(17576) and sent == 5)
C.db.professions[me] = {1, 0, 171, 1, 202, 300, 0, 10, 0}
C_TradeSkillUI, C_SpellBook = nil, nil
SlashCmdList.CGTRECIPES(); advance(1)
assert(not visible() and sent == 5, "no prompt for unsupported or low skill professions")
local edit = D.Draft()
edit.selected[11479] = false
assert(D.Save(edit))
IsPlayerSpell = function(id) return id == 17187 end
fire("TRADE_SKILL_SHOW"); advance(1)
assert(not selected(11479) and sent == 6, "honor manual removal")
edit = D.Draft(); edit.selected[11479] = true
assert(D.Save(edit) and not CoolGuildToolsCharacterDB.recipeHidden[11479], "can restore a craft")
profile[3], profile[4], profile[5], profile[6] = 164, 300, 0, 0
C.db.professions[me] = profile
fire("TRADE_SKILL_SHOW"); advance(1)
assert(visible() and A.frame.buttons[1].skill == 164)
A.frame.buttons[1]:Click()
assert(A.frame.body:GetText():find("spellbook"), "client without an opener explains manual steps")
A.frame:Hide()
fire("TRADE_SKILL_SHOW"); advance(1)
assert(not visible(), "dismissed profession stays quiet")
fire("TRADE_SKILL_SHOW"); advance(0.21)
fire("PLAYER_LEAVING_WORLD"); old = reads; advance(1)
assert(not A.timer and not A.listTimer and not A.promptTimer)
fire("PLAYER_ENTERING_WORLD"); advance(1)
assert(not visible() and sent == 7)
print("Automatic recipes passed")
