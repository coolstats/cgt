local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
local M, checks = addon.Model, 0
local function check(value, why) checks = checks + 1; assert(value, why) end
-- Input IDs/skills followed by expected display IDs/skills. Unequal skill
-- values catch accidentally moving an icon without its associated skill.
local cases = {
    {186, 300, 202, 225, 202, 225, 186, 300},
    {182, 280, 197, 125, 197, 125, 182, 280},
    {165, 200, 171, 275, 171, 275, 165, 200},
    {202, 200, 333, 250, 333, 250, 202, 200},
    {186, 150, 182, 175, 182, 175, 186, 150},
    {393, 0, 186, 300, 186, 300, 393, 0},
    {0, 0, 333, 290, 333, 290, 0, 0},
    {202, 0, 0, 0, 202, 0, 0, 0},
    {0, 0, 0, 0, 0, 0, 0, 0},
}
local guid, db = "Player-1-00000001", M.New()
for _, case in ipairs(cases) do
    local normalText
    for reverse = 0, 1 do
        local r = {1, 1800000000, case[1], case[2], case[3], case[4], 200, 175, 125}
        if reverse == 1 then r[3], r[4], r[5], r[6] = r[5], r[6], r[3], r[4] end
        check(M.ValidProfession(guid, r), "gathering and crafting both remain valid primary profile selections")
        db.professions[guid] = r
        local before, packet = M.ProfessionDigest(db), M.ProfessionMessage("guild", guid, r)
        local first, second = M.ProfessionOrder(r)
        check(r[first] == case[5] and r[first + 1] == case[6] and r[second] == case[7] and r[second + 1] == case[8],
            "display ordering is independent of entered slot order and preserves each profession's skill")
        local text = M.ProfessionText(r)
        if reverse == 0 then normalText = text else check(text == normalText, "reversed input produces identical search/tooltip text") end
        check(text:find("Cooking 200, First Aid 175, Fishing 125", 1, true), "secondary skills retain their own values and placement")
        check(M.ProfessionDigest(db) == before and M.ProfessionMessage("guild", guid, r) == packet,
            "rendering never mutates the saved record or wire message")
    end
end
local first, second = M.ProfessionOrder(nil)
check(first == 3 and second == 5 and M.ProfessionText(nil) == "", "missing profiles remain empty")
print(("PASS profession ordering/data integrity: %d checks"):format(checks))
