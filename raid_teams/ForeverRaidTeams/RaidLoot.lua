local _, addon = ...
local C, M = addon.Core, addon.Model
local L = {LIMIT = 500}
addon.RaidLoot = L
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function plain(v, max)
    return safe(v) and type(v) == "string" and #v <= max and not v:find("[%c|]")
end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...); if ok and safe(value) then return value end
end
function L.Item(link)
    if not safe(link) or type(link) ~= "string" or #link > 768 or link:find("%c") then return nil end
    local raw = link:gsub("^|c%x%x%x%x%x%x%x%x", ""):gsub("|r$", "")
    local payload, name = raw:match("^|H(item:[%d:%-]+)|h(%b[])|h$")
    local id = payload and tonumber(payload:match("^item:(%d+)"))
    if not M.Integer(id, 1, 20000000) or name:find("|", 1, true) then return nil end
    local colors = {['0070dd'] = 3, a335ee = 4, ff8000 = 5, e6cc80 = 6, ['00ccff'] = 7}
    return id, payload, name, colors[(link:match("^|c%x%x(%x%x%x%x%x%x)") or ""):lower()]
end
function L.Valid(r)
    return type(r) == "table" and M.Integer(r[1], 0, 4102444800) and L.Item(r[2])
        and plain(r[3], 96) and M.Integer(r[4], 1, 100000) and plain(r[5], 96)
        and plain(r[6], 96) and plain(r[7], 128) and M.Integer(r[8], 1, 7) and M.Integer(r[9], 3, 7)
        and (r[10] == nil or M.Integer(r[10], 0, 4102444800))
end
function L:Data()
    if self.data and self.root == ForeverRaidTeamsDB then return self.data end
    local root = ForeverRaidTeamsDB
    if type(root) ~= "table" then root = {schema = 1, guilds = {}}; ForeverRaidTeamsDB = root end
    local old = type(root.localData) == "table" and root.localData or {}
    local clean = {loot = {}, panel = {}}
    if type(old.loot) == "table" then
        for i = math.max(1, #old.loot - self.LIMIT + 1), math.min(#old.loot, 100000) do
            local r = old.loot[i]
            if L.Valid(r) then clean.loot[#clean.loot + 1] = {unpack(r, 1, 10)} end
        end
    end
    for _, key in ipairs({"panel", "usagePanel"}) do
        clean[key] = {}
        if type(old[key]) == "table" then
            for i = 1, 5 do
                local value = old[key][i]
                if type(value) == "number" and value == value and math.abs(value) < 32768 then clean[key][i] = value end
            end
        end
    end
    root.localData = clean; self.root, self.data = root, clean
    return clean
end
function L:Changed()
    local R = addon.RaidLeader
    if R and R.frame and R.frame:IsShown() and R.view == "loot" then R:QueueLootRefresh() end
end
function L:Add(r)
    if not L.Valid(r) then return nil end
    local rows = self:Data().loot
    if #rows >= self.LIMIT then table.remove(rows, 1) end
    rows[#rows + 1] = r; self:Changed(); return r
end
function L:Clear() self:Data().loot = {}; self.lines = nil; self:Changed() end
function L:Grouped() return call(IsInRaid) == true or call(IsInGroup) == true end
function L:Instance() local name = call(GetInstanceInfo); return plain(name, 96) and name or "" end
function L:Quality(link)
    local id, _, _, color = L.Item(link)
    if not id then return nil end
    if color then return color end
    local api = C_Item and C_Item.GetItemInfo or GetItemInfo
    if api then
        local ok, _, _, quality = pcall(api, link)
        if ok and safe(quality) and M.Integer(quality, 3, 7) then return quality end
    end
end
local function has(flags, bit) return math.floor(flags / bit) % 2 == 1 end
function L:Receive(link, recipient, quantity, bit, encounter)
    local quality = self:Quality(link)
    if not quality or not plain(recipient, 96) or recipient == "" or not M.Integer(quantity, 1, 100000) then return end
    local canonical = C:Canonical(recipient)
    if not canonical then return end
    local rows, now, instance = self:Data().loot, C:WallTime(), self:Instance()
    local _, key = L.Item(link)
    local boss = encounter and self.encounter and self.encounter.id == encounter and self.encounter.name or (encounter and ("Encounter " .. encounter) or "")
    -- Pair the two distinct receipt events once; two receipts from the same
    -- event source can legitimately mean two identical copies of an item.
    for i = #rows, math.max(1, #rows - 49), -1 do
        local r = rows[i]
        local _, existing = L.Item(r[2])
        if now - (r[10] or r[1]) <= 4 and r[3] == canonical and existing == key and r[4] == quantity and r[6] == instance and not has(r[8], bit) then
            r[8] = r[8] + bit; if boss ~= "" then r[5] = boss end; self:Changed(); return
        end
    end
    for i = #rows, 1, -1 do
        local r = rows[i]
        if now - r[1] > 900 then break end
        local _, existing = L.Item(r[2])
        if r[3] == "" and r[6] == instance and existing == key and r[4] >= quantity then
            if r[4] > quantity then
                r[4] = r[4] - quantity
                return self:Add({now, link, canonical, quantity, boss ~= "" and boss or r[5], instance, "", bit, quality, now})
            end
            r[3], r[8], r[10] = canonical, r[8] + bit, now
            if boss ~= "" then r[5] = boss end
            self:Changed(); return
        end
    end
    self:Add({now, link, canonical, quantity, boss, instance, "", bit, quality, now})
end
function L:Observe()
    if not self:Grouped() then return end
    local count = call(GetNumLootItems)
    if not M.Integer(count, 0, 100) then return end
    local instance, now, rows, occurrences = self:Instance(), C:WallTime(), self:Data().loot, {}
    for slot = 1, count do
        local link = call(GetLootSlotLink, slot)
        local id, key = L.Item(link)
        local quality = id and self:Quality(link)
        if quality and type(GetLootSourceInfo) == "function" then
            local sources = {pcall(GetLootSourceInfo, slot)}
            if sources[1] then
                for n = 2, math.min(#sources, 81), 2 do
                    local guid, quantity = sources[n], sources[n + 1]
                    if plain(guid, 96) and guid ~= "" and safe(quantity) and M.Integer(quantity, 1, 100000) then
                        local hash = 5381; for j = 1, #key do hash = (hash * 33 + key:byte(j)) % 2147483647 end
                        local source = guid .. ":" .. hash
                        occurrences[source] = (occurrences[source] or 0) + 1
                        source = source .. ":" .. occurrences[source]
                        local found = false
                        for _, r in ipairs(rows) do if r[7] == source then found = true; break end end
                        if not found then
                            local boss = ""
                            if call(UnitGUID, "target") == guid then local name = call(UnitName, "target"); if plain(name, 96) then boss = name end end
                            self:Add({now, link, "", quantity, boss, instance, source, 1, quality})
                        end
                    end
                end
            end
        end
    end
end
local function escape(s) return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")) end
local function compile(format, own)
    if type(format) ~= "string" then return nil end
    local parts, fields, cursor, index = {}, {}, 1, 0
    while true do
        local a, b, positional, kind = format:find("%%(%d*%$?)([sd])", cursor)
        if not a then parts[#parts + 1] = escape(format:sub(cursor)); break end
        parts[#parts + 1] = escape(format:sub(cursor, a - 1)); parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
        index = index + 1; fields[index] = tonumber(positional:match("%d+")) or index; cursor = b + 1
    end
    return {pattern = "^" .. table.concat(parts) .. "$", fields = fields, own = own}
end
function L:Chat(message, lineID)
    if not self:Grouped() or not safe(message) or type(message) ~= "string" or #message > 1600 then return end
    if not self.formats then
        self.formats = {}
        -- Match quantity formats first: a generic %s in the singular format
        -- would otherwise also swallow the trailing quantity suffix.
        for _, spec in ipairs({{LOOT_ITEM_MULTIPLE, false}, {LOOT_ITEM_SELF_MULTIPLE, true}, {LOOT_ITEM, false}, {LOOT_ITEM_SELF, true}}) do
            local format = compile(spec[1], spec[2]); if format then self.formats[#self.formats + 1] = format end
        end
    end
    for _, format in ipairs(self.formats) do
        local captures = {message:match(format.pattern)}
        if #captures > 0 then
            local args = {}; for i, value in ipairs(captures) do args[format.fields[i]] = value end
            local link = format.own and args[1] or args[2]
            local name = format.own and call(UnitFullName, "player") or args[1]
            if not plain(name, 96) then return end
            local canonical, member = C:Canonical(name), false
            local R = addon.RaidLeader
            if R then for _, current in ipairs(R:Members()) do if current.name == canonical then member = true; break end end end
            if not member then return end
            if safe(lineID) and M.Integer(lineID, 1, 2000000000) then
                self.lines = self.lines or {}
                for _, value in ipairs(self.lines) do if value == lineID then return end end
                if #self.lines >= 50 then table.remove(self.lines, 1) end
                self.lines[#self.lines + 1] = lineID
            end
            self:Receive(link, name, tonumber(args[format.own and 2 or 3]) or 1, 2)
            return
        end
    end
end
local events = CreateFrame("Frame"); L.events = events
for _, event in ipairs({"PLAYER_LOGIN", "LOOT_OPENED", "CHAT_MSG_LOOT", "ENCOUNTER_LOOT_RECEIVED", "ENCOUNTER_END", "PLAYER_LEAVING_WORLD"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then L:Data()
    elseif event == "PLAYER_LEAVING_WORLD" then L.encounter, L.lines = nil, nil
    elseif event == "LOOT_OPENED" then L:Observe()
    elseif event == "CHAT_MSG_LOOT" then L:Chat(select(1, ...), select(11, ...))
    elseif event == "ENCOUNTER_END" then
        local id, name, _, _, success = ...
        if safe(id) and safe(success) and M.Integer(id, 1, 10000000) and plain(name, 96) and success == 1 then L.encounter = {id = id, name = name} end
    elseif event == "ENCOUNTER_LOOT_RECEIVED" and L:Grouped() then
        local encounter, _, link, quantity, name = ...
        if safe(encounter) and safe(quantity) and M.Integer(encounter, 1, 10000000) then L:Receive(link, name, quantity, 4, encounter) end
    end
end)
