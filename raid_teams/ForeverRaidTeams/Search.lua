local _, addon = ...
local Search = {}
addon.Search = Search

-- Latin-1 folding makes e.g. "paven" find "Páven". No roster cache is kept.
local accents = {
    ["À"] = "a", ["Á"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a", ["Å"] = "a",
    ["à"] = "a", ["á"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["å"] = "a",
    ["Æ"] = "ae", ["æ"] = "ae", ["Ç"] = "c", ["ç"] = "c",
    ["È"] = "e", ["É"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["è"] = "e", ["é"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["Ì"] = "i", ["Í"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i",
    ["Ð"] = "d", ["ð"] = "d", ["Ñ"] = "n", ["ñ"] = "n",
    ["Ò"] = "o", ["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o", ["Ø"] = "o",
    ["ò"] = "o", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o", ["ø"] = "o",
    ["Ù"] = "u", ["Ú"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["ü"] = "u",
    ["Ý"] = "y", ["ý"] = "y", ["ÿ"] = "y", ["Þ"] = "th", ["þ"] = "th", ["ß"] = "ss",
}

function Search.Normalize(text)
    return (text:gsub("\195[\128-\191]", accents):lower())
end

local unassigned = {
    unassigned = true, available = true, unrostered = true, teamless = true,
    noteam = true, ["no-team"] = true, ["non-rostered"] = true,
    ["no team"] = true, ["no roster"] = true, ["no raid team"] = true,
    ["not assigned"] = true, ["not rostered"] = true, ["without team"] = true,
    ["free agent"] = true,
}

function Search.Parse(text)
    local normalized = Search.Normalize(text):match("^%s*(.-)%s*$"):gsub("%s+", " ")
    if normalized == "" then
        return nil, ""
    end
    -- Recognize complete phrases once per query, regardless of filter order.
    local terms, words = {}, {}
    for term in normalized:gmatch("%S+") do words[#words + 1] = term end
    local i = 1
    while i <= #words do
        local length = math.min(3, #words - i + 1)
        while length > 0 and not unassigned[table.concat(words, " ", i, i + length - 1)] do
            length = length - 1
        end
        if length > 0 then
            terms.unassigned = true
            i = i + length
        else
            terms[#terms + 1] = words[i]
            i = i + 1
        end
    end
    return terms, normalized
end

local readableFields = {"name", "classID", "zone", "guildRank", "memberNote", "level", "professionHeaderId"}
function Search.CanRead(member)
    if issecretvalue and issecretvalue(member) then return false end
    if type(member) ~= "table" or (canaccesstable and not canaccesstable(member)) then return false end
    if issecretvalue then
        for _, key in ipairs(readableFields) do
            if issecretvalue(member[key]) then return false end
        end
    end
    return true
end

local roleTerms = {heal = 2, healer = 2, healers = 2, healing = 2,
    tank = 1, tanks = 1, dps = 3, damage = 3, damager = 3}
function Search.Matches(member, terms, roleFor, professionsFor, teamsFor)
    if not Search.CanRead(member) then return false end
    if terms.unassigned then
        -- A missing database or an unreadable name cannot prove availability.
        if type(teamsFor) ~= "function" or type(member.name) ~= "string" or member.name == ""
            or teamsFor(member.name) ~= "" then return false end
        if #terms == 0 then return true end
    end
    if type(roleFor) ~= "function" then roleFor = nil end
    if type(professionsFor) ~= "function" then professionsFor = nil end
    local classInfo = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
    local className = classInfo and classInfo.className or ""
    -- Separators stop a substring from accidentally spanning adjacent fields.
    local text = Search.Normalize((member.name or "") .. "\031" .. (className or "")
        .. "\031" .. (member.zone or "") .. "\031" .. (member.guildRank or "")
        .. "\031" .. (member.memberNote or "") .. "\031" .. tostring(member.level or ""))
    local professionText
    for i = 1, #terms do
        local role = roleTerms[terms[i]]
        if role and (not roleFor or roleFor(member.name) ~= role) then return false end
        if not role and not text:find(terms[i], 1, true) then
            if not professionText then professionText = Search.Normalize(professionsFor and professionsFor(member.name) or "") end
            if not professionText:find(terms[i], 1, true) then return false end
        end
    end
    return true
end
