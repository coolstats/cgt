local _, addon = ...
local C, M = addon.Core, addon.Model
local A = {}
addon.Armory = A

-- Only read the player's own character sheet. Secret or absent values stay unknown.
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function read(fn, ...)
    if not fn then return end
    local ok, a, b, c = pcall(fn, ...)
    if ok and safe(a) and safe(b) and safe(c) then return a, b, c end
end
local function total(fn)
    local a, b, c = read(fn, "player")
    if a and b then return a + b + (c or 0) end
end
-- Match Forever's PaperDollFrameStats. The modifier includes passive
-- bonuses, so never add ranks from the talent catalog a second time.
local function hit(modifier, rating)
    local bonus = read(modifier)
    if type(bonus) ~= "number" then return end
    if not GetCombatRatingBonus or not rating then return bonus end
    local gear = read(GetCombatRatingBonus, rating)
    if type(gear) == "number" then return gear + bonus end
end
local function defense()
    local base, modifier = read(UnitDefenseSkill or UnitDefense, "player")
    if type(base)=="number" and type(modifier)=="number" then return math.max(0,base+modifier) end
end
-- Wire order is stable. Percentages use hundredths of a percentage point.
A.stats = {
    {"Strength", UnitStat, "player", 1}, {"Agility", UnitStat, "player", 2},
    {"Stamina", UnitStat, "player", 3}, {"Intellect", UnitStat, "player", 4},
    {"Spirit", UnitStat, "player", 5},
    {"Attack Power", total, UnitAttackPower}, {"Melee Hit", hit, GetHitModifier, CR_HIT_MELEE, pct=true},
    {"Melee Crit", GetCritChance, pct=true}, {"Ranged Power", total, UnitRangedAttackPower},
    {"Ranged Crit", GetRangedCritChance, pct=true}, {"Spell Hit", hit, GetSpellHitModifier, CR_HIT_SPELL, pct=true},
    {"Healing Power", GetSpellBonusHealing},
    {"Health", UnitHealthMax, "player"}, {"Armor", UnitArmor, "player"},
    {"Defense", defense}, {"Dodge", GetDodgeChance, pct=true},
    {"Parry", GetParryChance, pct=true}, {"Block", GetBlockChance, pct=true},
}
A.schools = {"Holy","Fire","Nature","Frost","Shadow","Arcane"}
for i, name in ipairs(A.schools) do
    A.stats[#A.stats+1] = {name.." Crit", GetSpellCritChance, i+1, pct=true}
    A.stats[#A.stats+1] = {name.." Damage", GetSpellBonusDamage, i+1}
end
-- Keep the original 30 fields intact for clients with the older decoder.
A.stats[31] = {"Expertise", GetExpertisePercent or GetExpertise, pct=true}
A.stats[32] = {"Haste", GetMeleeHaste or GetHaste, pct=true}
A.stats[33] = {"Max Mana", UnitPowerMax, "player", Enum and Enum.PowerType and Enum.PowerType.Mana or 0}
A.stats[34] = {"MP5 in Combat", GetManaRegen}
A.stats[35] = {"MP5 out of Combat", GetManaRegen}
A.stats[36] = {"Spell Haste", UnitSpellHaste, "player", pct=true}
A.stats[37] = {"Spell Penetration", GetSpellPenetration}
A.stats[38] = {"Ranged Hit", hit, GetHitModifier, CR_HIT_RANGED, pct=true}
local digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
local function encode(n)
    if not n then return "" end
    local out = ""
    local v = math.abs(n)
    repeat
        local i = v % 62 + 1
        out = digits:sub(i,i) .. out
        v = math.floor(v / 62)
    until v == 0
    return n < 0 and "-" .. out or out
end
local function decode(s)
    local neg = s:sub(1,1) == "-"
    local start = neg and 2 or 1
    if #s < start or #s > 7 then return end
    local n = 0
    for i = start, #s do
        local d = digits:find(s:sub(i,i), 1, true)
        if not d then return end
        n = n * 62 + d - 1
    end
    return neg and -n or n
end
-- Leave the original gear and melee packets intact for older clients.
local function splitReport(raw)
    local base,melee,caster = raw:match("^([^:]+:[^:]*:[^:]*):([^:]*):([^:]*)$")
    if not base then base,melee = raw:match("^([^:]+:[^:]*:[^:]*):([^:]*)$") end
    return base or raw,melee,caster
end
local function decodeExtra(stats,block,first,last)
    if not block then return true end
    local i=first
    for field in (block..","):gmatch("(.-),") do
        if i>last then return false end
        if field~="" then
            local n=decode(field)
            if not M.Integer(n,-10000,9999999) then return false end
            stats[i]=n/(A.stats[i].pct and 100 or 1)
        end
        i=i+1
    end
    return i==last+1
end
function A.Decode(raw)
    if type(raw) ~= "string" or #raw > 305 then return end
    local melee,caster
    raw,melee,caster = splitReport(raw)
    if #raw > 249 then return end
    local stamp, gear, stats = raw:match("^(%w+):([%w.,%-]*):([%w,=%-]*)$")
    if not stamp then return end
    local r = {time=decode(stamp), gear={}, stats={}}
    if not M.Integer(r.time, 1, 4102444800) then return end
    local i = 0
    for field in (gear .. ","):gmatch("(.-),") do
        i = i + 1
        if i > 19 then return end
        if field ~= "" then
            local item, enchant, suffix = field:match("^(%w+)%.?(%w*)%.?(%-?%w*)$")
            if not item then return end
            item, enchant, suffix = decode(item), enchant == "" and 0 or decode(enchant), suffix == "" and 0 or decode(suffix)
            if not M.Integer(item,1,9999999) or not M.Integer(enchant,0,999999) or not M.Integer(suffix,-999999,999999) then return end
            r.gear[i] = {item, enchant, suffix}
        end
    end
    if i ~= 19 then return end
    i = 0
    for field in (stats .. ","):gmatch("(.-),") do
        i = i + 1
        if i > 30 then return end
        if field == "=" and i > 20 and r.stats[i-2] then
            r.stats[i] = r.stats[i-2]
        elseif field ~= "" then
            local n = decode(field)
            if not M.Integer(n,-999999,9999999) then return end
            r.stats[i] = n / (A.stats[i].pct and 100 or 1)
        end
    end
    if melee then
        local pair,ranged=melee:match("^([^,]*,[^,]*),(%w+)$")
        if pair then
            melee=pair
            if not decodeExtra(r.stats,ranged,38,38) then return end
        end
    end
    if not decodeExtra(r.stats,melee,31,32) or not decodeExtra(r.stats,caster,33,37) then return end
    return r
end
-- Four base-62 digits per learned talent, including its rank. The three
-- trees travel independently of the equipment report so older CGT still works.
-- Each shared tree is a sequence of five-character records: spell, max
-- rank and a zero-based cell in the four-column Classic talent grid.
local function catalogTree(data)
    if type(data)~="string" or #data==0 or #data>140 or #data%5~=0 then return end
    local tree, occupied = {}, {}
    for i=1,#data,5 do
        local n = decode(data:sub(i,i+4))
        if not n or n<256 then return end
        local cell, max, spell = n%32, math.floor(n/32)%8, math.floor(n/256)
        if cell>=28 or max==0 or occupied[cell] or spell>1847041 then return end
        occupied[cell] = true
        tree[#tree+1] = {spell=spell,max=max,cell=cell,rank=0}
    end
    return tree
end
local function unpackRanks(raw,db)
    local class,stamp,ranks = raw:match("^!(%d+):(%w+):([0-7]+)$")
    local catalog = class and db and db.armoryTrees and db.armoryTrees[tonumber(class)]
    if not catalog then return end
    local blocks, offset = {"","",""},0
    for i=1,3 do
        local tree = catalogTree(catalog[i])
        if not tree then return end
        for _,n in ipairs(tree) do
            offset = offset+1
            local rank = tonumber(ranks:sub(offset,offset))
            if not rank or rank>n.max then return end
            if rank>0 then
                local code = encode(n.spell*8+rank)
                blocks[i] = blocks[i] .. string.rep("0",4-#code) .. code
            end
        end
    end
    if #ranks==offset then return stamp..":"..table.concat(blocks,".") end
end
function A.DecodeTalents(raw,db)
    if type(raw) ~= "string" or #raw > 240 then return end
    if raw:sub(1,1)=="!" then
        raw = unpackRanks(raw,db or C.db)
        if not raw then return end
    end
    local stamp, a, b, c = raw:match("^(%w+):(%w*)%.(%w*)%.(%w*)$")
    if not stamp then return end
    local build = {time=decode(stamp)}
    if not M.Integer(build.time,1,4102444800) then return end
    local total = 0
    for i, block in ipairs({a,b,c}) do
        if #block % 4 ~= 0 or #block > 96 then return end
        local tree = {points=0}
        for j=1,#block,4 do
            local code = decode(block:sub(j,j+3))
            if not code or code < 8 or code%8 == 0 then return end
            local rank = code%8
            tree[#tree+1] = {spell=math.floor(code/8),rank=rank}
            tree.points = tree.points + rank
        end
        build[i] = tree
        total = total + tree.points
    end
    if total <= 51 then return build end
end
-- Keep self-contained spell IDs when the catalog is missing or differs.
local function compact(raw,class)
    local catalog = C.db.armoryTrees and C.db.armoryTrees[class]
    if not catalog or raw:sub(1,1)=="!" then return raw end
    local build = A.DecodeTalents(raw)
    local ranks = {}
    for i=1,3 do
        local tree = catalogTree(catalog[i])
        if not tree then return raw end
        local j=1
        for _,n in ipairs(tree) do
            local learned = build[i][j]
            local rank = 0
            if learned and learned.spell==n.spell then rank=learned.rank; j=j+1 end
            if rank>n.max then return raw end
            ranks[#ranks+1] = rank
        end
        if j<=#build[i] then return raw end
    end
    local packed = "!"..class..":"..encode(build.time)..":"..table.concat(ranks)
    return #packed < #raw and packed or raw
end
function A.TreeFor(class,i,learned)
    local catalog = C.db and C.db.armoryTrees and C.db.armoryTrees[class]
    local tree = catalog and catalogTree(catalog[i])
    if not tree or not learned then return learned end
    local j=1
    for _,n in ipairs(tree) do
        if learned[j] and n.spell==learned[j].spell then n.rank=learned[j].rank; j=j+1 end
    end
    if j<=#learned then return learned end
    return tree
end
-- One pair of cell numbers per prerequisite, shared by every build of the class.
local function validEdges(data,tree)
    if not tree or type(data)~="string" or #data>56 or #data%2~=0 then return end
    local cells,seen={},{}
    for _,node in ipairs(tree) do cells[node.cell]=true end
    for j=1,#data,2 do
        local pair=data:sub(j,j+1)
        local a,b=decode(pair:sub(1,1)),decode(pair:sub(2))
        if not cells[a] or not cells[b] or a==b or seen[pair] then return end
        seen[pair]=true
    end
    return true
end
local function storeEdges(class,data,own)
    local catalog=C.db.armoryTrees and C.db.armoryTrees[class]
    if not catalog or type(data)~="string" then return end
    local a,b,c=data:match("^(%w*)%.(%w*)%.(%w*)$")
    if not a then return end
    local changed=false
    for i,edges in ipairs({a,b,c}) do
        if edges~="" and (own or not catalog[i+3]) and catalog[i+3]~=edges
            and validEdges(edges,catalogTree(catalog[i])) then
            catalog[i+3]=edges
            changed=true
        end
    end
    if changed and A.active and A.classID==class and A.talentPanel and A.talentPanel:IsShown() then A:DrawTalents() end
end
function A.TreeEdges(class,i)
    local catalog=C.db and C.db.armoryTrees and C.db.armoryTrees[class]
    return catalog and catalog[i+3] or ""
end
function A.EdgeCells(edges,j)
    return decode(edges:sub(j,j)),decode(edges:sub(j+1,j+1))
end
local function storeTree(class,i,data)
    if not M.specs[class] or not M.Integer(i,1,3) or not catalogTree(data) then return end
    local db = C.db
    db.armoryTrees = db.armoryTrees or {}
    local catalog = db.armoryTrees[class] or {}
    db.armoryTrees[class] = catalog
    if catalog[i] then return end
    catalog[i] = data
    if catalog[1] and catalog[2] and catalog[3] then
        for guid,raw in pairs(db.armoryTalents or {}) do
            local member = C.byGuid and C.byGuid[guid]
            if member and member.classID==class then db.armoryTalents[guid]=compact(raw,class) end
        end
    end
    if A.active and A.classID==class and A.talentPanel and A.talentPanel:IsShown() then A:DrawTalents() end
end
local function captureTalents()
    local api = C_Traits
    local id = read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    local config = api and id and read(api.GetConfigInfo,id)
    if not config or not config.treeIDs then return end
    local nodes, purchased, idsByNode = {}, 0, {}
    for _, tree in ipairs(config.treeIDs) do
        local ids = read(api.GetTreeNodes, tree)
        if not ids then return end
        for _, uid in ipairs(ids) do
            local n = read(api.GetNodeInfo,id,uid)
            if not n then return end
            if n.posX and n.posY and (n.maxRanks or 0)>0 and n.entryIDs and n.entryIDs[1] then
                nodes[#nodes+1] = n
                idsByNode[n] = uid
            end
        end
    end
    if #nodes < 3 then return end
    -- Ignore off-grid helper nodes so they cannot move a tree boundary.
    for _,axis in ipairs({"posX","posY"}) do
        table.sort(nodes,function(a,b) return a[axis] < b[axis] end)
        local lo, hi = nodes[math.ceil(#nodes*.25)][axis], nodes[math.ceil(#nodes*.75)][axis]
        if hi > lo then
            local margin = 1.5*(hi-lo)
            for i=#nodes,1,-1 do
                local v = nodes[i][axis]
                if v < lo-margin or v > hi+margin then table.remove(nodes,i) end
            end
        end
    end
    for _,n in ipairs(nodes) do purchased = purchased + (n.ranksPurchased or 0) end
    -- Forever exposes the three specializations on a shared coordinate plane.
    table.sort(nodes,function(a,b) return a.posX < b.posX end)
    local gaps = {}
    for i=2,#nodes do
        local gap = nodes[i].posX - nodes[i-1].posX
        if gap > 0 then gaps[#gaps+1] = {x=nodes[i].posX, width=gap} end
    end
    table.sort(gaps,function(a,b) return a.width>b.width end)
    if not gaps[2] then return end
    local left, right = math.min(gaps[1].x,gaps[2].x), math.max(gaps[1].x,gaps[2].x)
    table.sort(nodes,function(a,b)
        if a.posY == b.posY then return a.posX < b.posX end
        return a.posY < b.posY
    end)
    local blocks, catalog = {"","",""},{"","",""}
    local cells,edges={},{"","",""}
    local rows, cols = {}, {{},{},{}}
    -- Treat small offsets in the client artwork as the same row/column.
    local function axis(t,v,tolerance)
        if not t.last or v-t.last>tolerance then
            t.last,t.count=v,(t.count or 0)+1
        end
        t[v]=t.count-1
    end
    local dy = (nodes[#nodes].posY-nodes[1].posY)/24
    for _,n in ipairs(nodes) do axis(rows,n.posY,dy) end
    local xs={}
    for _,n in ipairs(nodes) do xs[#xs+1]=n.posX end
    table.sort(xs)
    for _,x in ipairs(xs) do axis(cols[x<left and 1 or x<right and 2 or 3],x,(xs[#xs]-xs[1])/50) end
    for _, n in ipairs(nodes) do
        local rank = purchased > 0 and (n.ranksPurchased or 0) or math.max(n.activeRank or 0,n.currentRank or 0)
        local tree = n.posX < left and 1 or n.posX < right and 2 or 3
        local entry = read(api.GetEntryInfo,id,n.activeEntry and n.activeEntry.entryID or n.entryIDs[1])
        local def = entry and entry.definitionID and read(api.GetDefinitionInfo,entry.definitionID)
        local valid = def and M.Integer(def.spellID,1,1847041)
        if valid and rows.count<=7 and cols[tree].count<=4 and M.Integer(n.maxRanks,1,7) then
            local cell = rows[n.posY]*4+cols[tree][n.posX]
            local code = encode(def.spellID*256+n.maxRanks*32+cell)
            catalog[tree] = catalog[tree]..string.rep("0",5-#code)..code
            cells[idsByNode[n]]={tree=tree,cell=cell}
        end
        if rank > 0 then
            if not valid or not M.Integer(rank,1,7) then return end
            local code = encode(def.spellID*8+rank)
            blocks[tree] = blocks[tree] .. string.rep("0",4-#code) .. code
        end
    end
    for _,n in ipairs(nodes) do
        local from=cells[idsByNode[n]]
        if from and type(n.visibleEdges)=="table" then
            for _,edge in ipairs(n.visibleEdges) do
                local to=cells[edge.targetNode]
                if to and from.tree==to.tree and from.cell~=to.cell then
                    edges[from.tree]=edges[from.tree]..encode(from.cell)..encode(to.cell)
                end
            end
        end
    end
    local raw = encode(C:CooldownTime()) .. ":" .. table.concat(blocks,".")
    if A.DecodeTalents(raw) then return raw,catalog,table.concat(edges,".") end
end
function A.Load(db, saved, talents, trees)
    db.armory, db.armoryTalents, db.armoryTrees = {}, {}, {}
    for _,class in ipairs(M.classes) do
        local catalog = type(trees)=="table" and trees[class]
        if type(catalog)=="table" then
            local clean={}
            for i=1,3 do
                local tree=catalogTree(catalog[i])
                if tree then clean[i]=catalog[i] end
                if validEdges(catalog[i+3],tree) then clean[i+3]=catalog[i+3] end
            end
            db.armoryTrees[class]=clean
        end
    end
    if type(saved) ~= "table" then saved = {} end
    local now = C:CooldownTime()
    for guid, raw in pairs(saved) do
        local r = M.Guid(guid) and A.Decode(raw)
        if r and r.time <= now + 60 and now - r.time < 90 * 86400 then db.armory[guid] = raw end
    end
    if type(talents) == "table" then
        for guid, data in pairs(talents) do
            local build = M.Guid(guid) and A.DecodeTalents(data,db)
            if build and build.time <= now + 60 and now-build.time < 90*86400 then db.armoryTalents[guid] = data end
        end
    end
end
function A.Capture()
    local gear, stats = {}, {}
    for i = 1, 19 do
        local ok, id = pcall(GetInventoryItemID, "player", i)
        if not ok or not safe(id) then return end
        gear[i] = ""
        if id and id > 0 then
            local link = read(GetInventoryItemLink, "player", i)
            if not link then return end -- Wait for the item cache.
            local fields = link:match("item:([^|]+)")
            if not fields then return end
            local item, enchant, suffix = (fields .. ":::::::"):match("^(%d+):(%d*):[^:]*:[^:]*:[^:]*:[^:]*:([%-0-9]*):")
            if tonumber(item) ~= id then return end
            enchant, suffix = tonumber(enchant) or 0, tonumber(suffix) or 0
            gear[i] = encode(id)
            if enchant > 0 or suffix ~= 0 then gear[i] = gear[i] .. "." .. encode(enchant) end
            if suffix ~= 0 then gear[i] = gear[i] .. "." .. encode(suffix) end
        end
    end
    local baseRegen,combatRegen
    for i, s in ipairs(A.stats) do
        local v, effective
        if i==38 then
            if CR_HIT_RANGED and GetCombatRatingBonus then v=hit(GetHitModifier,CR_HIT_RANGED) end
        elseif i==34 or i==35 then
            if i==34 and stats[33]~="" and stats[33]~="0" then
                baseRegen,combatRegen = read(GetManaRegen)
            end
            if i==34 then v=combatRegen else v=baseRegen end
            if type(v)=="number" then v=math.floor(v*5) end
        elseif s[4] then v, effective = read(s[2], s[3], s[4])
        elseif s[3] then v, effective = read(s[2], s[3])
        else v, effective = read(s[2]) end
        if s[2] == UnitStat or s[2] == UnitArmor then v = effective end
        stats[i] = type(v) == "number" and encode(math.floor(v * (s.pct and 100 or 1) + 0.5)) or ""
    end
    local melee = stats[31]..","..stats[32]
    if stats[38]~="" then melee=melee..","..stats[38] end
    local caster = stats[33]=="0" and ",,,," or table.concat(stats,",",33,37)
    for i=38,31,-1 do stats[i]=nil end
    -- Many spell schools share the same reported values.
    for i = #stats, 21, -1 do
        if stats[i] ~= "" and stats[i] == stats[i-2] then stats[i] = "=" end
    end
    local base = encode(C:CooldownTime()) .. ":" .. table.concat(gear, ",") .. ":"
    local raw = base .. table.concat(stats,",")
    while #raw + #C.guild + 3 > 255 and #stats > 0 do
        table.remove(stats)
        raw = base .. table.concat(stats,",")
    end
    if #raw + #C.guild + 3 <= 255 then
        if melee~="," or caster~=",,,," then raw=raw..":"..melee end
        if caster~=",,,," then raw=raw..":"..caster end
        if A.Decode(raw) then return raw end
    end
end
-- Never replace a complete snapshot with a partial instance read, including
-- reports from clients that still transmit hidden stats as empty fields.
local function usable(r,old)
    if not r or not r.stats[13] or r.stats[13] <= 0 or not r.stats[1] or r.stats[1] <= 0 then return false end
    if not old then return true end
    if old.time > r.time or (next(old.gear) and not next(r.gear)) then return false end
    for i=1,18 do
        if old.stats[i] and not r.stats[i] then return false end
    end
    return true
end
local function store(member, raw)
    C.db.armory = C.db.armory or {}
    C.db.armory[member.guid] = raw
    if A.active then A:QueueRefresh() end
end
function A.Publish(force,refresh)
    if not C.me or not C.sync or not C.db or InCombatLockdown() then return end
    local raw = A.Capture()
    local old = C.db.armory and C.db.armory[C.me.guid]
    local current,previous = A.Decode(raw), old and A.Decode(old)
    if not usable(current,previous) then return end
    -- Only the sender knows whether a missing value is a restricted read.
    -- Receivers get the base snapshot first, then matching optional stats.
    if previous then
        for i=31,38 do
            if A.stats[i][2] and previous.stats[i] and not current.stats[i] then return end
        end
    end
    if force or A.talentsDirty then
        local ok, build, catalog, edges = pcall(captureTalents)
        if ok and build then
            local send = not C.sync.treeSent or (force and GetTime()-C.sync.treeSent>60)
            for i,data in ipairs(catalog) do
                if catalogTree(data) then
                    storeTree(C.me.classID,i,data)
                    if send then C.sync:Enqueue("y|"..C.guild.."|"..i.."|"..data,"armory:tree"..i) end
                end
            end
            if edges and edges~=".." then
                storeEdges(C.me.classID,edges,true)
                if send then C.sync:Enqueue("y|"..C.guild.."|0|"..edges,"armory:edges") end
            end
            if send then C.sync.treeSent=GetTime() end
            C.db.armoryTalents = C.db.armoryTalents or {}
            local oldBuild = C.db.armoryTalents[C.me.guid]
            if oldBuild and oldBuild:sub(1,1)=="!" then oldBuild=unpackRanks(oldBuild,C.db) end
            if force or not oldBuild or oldBuild:match(":(.*)") ~= build:match(":(.*)") then
                C.db.armoryTalents[C.me.guid] = compact(build,C.me.classID)
                C.sync:Enqueue("Y|"..C.guild.."|"..build,"armory:talents",true)
                if A.active then A:QueueRefresh() end
            end
            A.talentsDirty = nil
        elseif C_Traits and C_ClassTalents then
            A.talentsDirty = true
        end
    end
    local due = refresh and GetTime() - (C.sync.armorySent or -60) >= 60
    if force or due or not old or raw:match(":(.*)") ~= old:match(":(.*)") then
        store(C.me, raw)
        local base,melee,caster = splitReport(raw)
        local prefix = "Z|"..C.guild.."|"
        if not C.sync:Enqueue(prefix..base, "armory:own", true) then return end
        local extra = prefix..base:match("^%w+").."|"
        if melee then
            local pair,ranged=melee:match("^([^,]*,[^,]*),(%w+)$")
            pair=pair or melee
            if pair~="," then C.sync:Enqueue(extra..pair,"armory:melee") end
            if ranged then C.sync:Enqueue(extra.."R|"..ranged,"armory:ranged") end
        end
        if caster then C.sync:Enqueue(extra.."C|"..caster,"armory:caster") end
        C.sync.armorySent = GetTime()
    end
    return true
end
-- Reconcile compact version lists after a gap. All packets use the existing
-- throttled guild queue. Only the named peer responds to a cache request.
local function blocked()
    if not C.me then return true end
    local check=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    return check and read(check)~=false
end
local function versions(guid)
    local gear=C.db.armory and C.db.armory[guid]
    local talents=C.db.armoryTalents and C.db.armoryTalents[guid]
    local stamp=talents and (talents:match("^!%d+:(%w+):") or talents:match("^(%w+):"))
    return gear and decode(gear:match("^(%w+):")) or 0,gear and #gear or 0,stamp and decode(stamp) or 0
end
local function needs(guid,offer)
    local t,size,talent=versions(guid)
    return offer.time>t or (offer.time==t and offer.size>size) or offer.talent>talent
end
local function armoryTick(s)
    s.armoryTick=nil
    if not s.active or s~=C.sync then return end
    if blocked() then
        A.catchPending=true
        s.indexList,s.wanted,s.heard,s.legacy=nil,nil,nil,nil
        return
    end
    local now=s.now()
    if s.recheck and now>=s.recheck then
        s.recheck=nil
        s:Enqueue("Zh|"..C.guild,"armory:hello",true)
    end
    if #s.queue<18 then
        if s.indexList and now>=s.indexAt then
            local page="Zi|"..C.guild.."|"
            local start=#page
            while #s.indexList>0 do
                local guid=s.indexList[#s.indexList]
                local t,size,talent=versions(guid)
                local seen=s.heard[guid]
                if t>0 and (not seen or t>seen.time or (t==seen.time and size>seen.size) or talent>seen.talent) then
                    local item=guid:sub(8)..":"..encode(t)..":"..encode(size)..":"..encode(talent)..","
                    if #page+#item>255 then break end
                    page=page..item
                end
                table.remove(s.indexList)
            end
            if #page>start then s:Enqueue(page) end
            if #s.indexList==0 then s.indexList,s.heard=nil,nil end
        end
        for guid,w in pairs(s.wanted or {}) do
            if not needs(guid,w) or now>w.expires or not C:ResolveGuid(guid) then
                s.wanted[guid]=nil
            elseif now>=w.due then
                if w.tries>=3 then s.wanted[guid]=nil
                else
                    s:Enqueue("Zq|"..C.guild.."|"..w.peer.."|"..guid,"armory:want"..guid)
                    w.due,w.tries=now+7,w.tries+1
                    break
                end
            end
        end
        -- 0.9.141 and earlier understand only direct requests. Give the
        -- pooled replies time to arrive before asking a missing owner.
        for guid,due in pairs(s.legacy or {}) do
            if now>=due then
                s.legacy[guid]=nil
                if versions(guid)<C:CooldownTime()-900 and not (s.wanted and s.wanted[guid]) then
                    s:Enqueue("z|"..C.guild.."|"..guid,"armory:legacy"..guid)
                    break
                end
            end
        end
    end
    if s.indexList or s.recheck or next(s.wanted or {}) or next(s.legacy or {}) then
        s.armoryTick=s.schedule(.35,function() armoryTick(s) end)
    else s.wanted,s.legacy=nil,nil end
end
local function wake(s)
    if not s.armoryTick then s.armoryTick=s.schedule(.15,function() armoryTick(s) end) end
end
function A.PeerOnline(s,member)
    if not C.me or versions(member.guid)>=C:CooldownTime()-900 then return end
    s.legacy=s.legacy or {}
    s.legacy[member.guid]=s.now()+4+math.random()*2
    wake(s)
end
local function advertise(s)
    local now=s.now()
    if s.indexList then return end
    s.indexAt=math.max(now,(s.lastIndex or -10)+5)+.25+math.random()*2
    s.lastIndex=s.indexAt
    s.indexList,s.heard={},{}
    for guid in pairs(C.db.armory or {}) do
        if C:ResolveGuid(guid) then s.indexList[#s.indexList+1]=guid end
    end
    table.sort(s.indexList)
    wake(s)
end
-- The transport can reject a send even when the chat flag appears clear.
-- Rebuild the comparison after backoff instead of replaying stale fragments.
function A.HelloResult(s,sent)
    if sent then
        if s.armoryRecovery then s.armoryRecovery:Cancel() end
        s.armoryRecovery,s.armoryFailures=nil,nil
        return
    end
    if s.armoryRecovery or (s.armoryFailures or 0)>=3 then return end
    s.armoryFailures=(s.armoryFailures or 0)+1
    s.armoryRecovery=s.schedule(15*2^(s.armoryFailures-1),function()
        s.armoryRecovery=nil
        if not s.active or s~=C.sync then return end
        if blocked() then A.catchPending=true; return end
        s:Enqueue("Zh|"..C.guild,"armory:hello",true)
        advertise(s)
    end)
end
function A.CatchUp(force)
    local s=C.sync
    if not s or blocked() then A.catchPending=true; return end
    local now=s.now()
    if not A.catchPending and now-(s.lastCatch or -60)<(force and 5 or 30) then return end
    A.catchPending=nil
    if s.lastCatch and now-(s.lastProfileCatch or s.lastCatch)>30 then
        s:Enqueue("ph|"..C.guild,"profilehello")
        s.lastProfileCatch=now
    end
    s.lastCatch=now
    s.recheck=now+9
    s:Enqueue("Zh|"..C.guild,"armory:hello",true)
    advertise(s)
    wake(s)
end
function A.SyncStatus()
    local s=C.sync
    if not s or not C.db then return "Waiting for guild roster" end
    local count,bytes,builds,waiting=0,0,0,0
    for guid,raw in pairs(C.db.armory or {}) do
        if C:ResolveGuid(guid) then
            count,bytes=count+1,bytes+#raw
            local talent=C.db.armoryTalents and C.db.armoryTalents[guid]
            if talent then builds,bytes=builds+1,bytes+#talent end
        end
    end
    for _ in pairs(s.wanted or {}) do waiting=waiting+1 end
    local state=not C.me and "waiting for roster" or blocked() and "chat restricted or unreadable"
        or s.armoryRecovery and "send failed, retry scheduled" or s.armoryFailures and "send failed, use /cgt armory sync"
        or "no chat lockdown detected"
    return ("Armory / %d gear / %d builds / %d bytes per profile (data only) / %d pending / %d pooled / %s"):format(
        count,builds,math.floor(bytes/math.max(count,1)+.5),waiting,s.pooled or 0,state)
end
local function offerIndex(s,peer,page)
    local now,wall=s.now(),C:CooldownTime()
    for id,a,b,c in page:gmatch("(%w+%-%w+):(%w+):(%w+):(%w+),") do
        local guid="Player-"..id
        local t,size,talent=decode(a),decode(b),decode(c)
        if guid~=C.me.guid and C:ResolveGuid(guid) and M.Integer(t,wall-90*86400,wall+60)
            and M.Integer(size,1,305) and M.Integer(talent,0,wall+60) then
            s.recheck=nil
            local offer={time=t,size=size,talent=talent,peer=peer.guid}
            if s.heard then s.heard[guid]=offer end
            if needs(guid,offer) then
                s.wanted=s.wanted or {}
                local w=s.wanted[guid]
                if not w or t>w.time or (t==w.time and (size>w.size or talent>w.talent)) then
                    offer.due,offer.expires,offer.tries=now+math.random()*.5,now+120,0
                    s.wanted[guid]=offer
                    wake(s)
                end
            end
        end
    end
end
local function relay(s,guid)
    if not C:ResolveGuid(guid) or #s.queue>=24 then return end
    local raw=C.db.armory and C.db.armory[guid]
    if not raw then return end
    local now=s.now()
    s.relayed=s.relayed or {}
    if now-(s.relayed[guid] or -5)<4 then return end
    s.relayed[guid]=now
    local build=C.db.armoryTalents and C.db.armoryTalents[guid]
    if build and build:sub(1,1)=="!" then build=unpackRanks(build,C.db) end
    local body=raw.."/"..(build or "")
    local parts=math.ceil(#body/160)
    local prefix="Zp|"..C.guild.."|"..guid.."|"..raw:match("^%w+").."|"
    for i=1,parts do
        s:Enqueue(prefix..i.."|"..parts.."|"..body:sub((i-1)*160+1,i*160),"armory:part"..guid..i)
    end
end
local function acceptPart(s,peer,f)
    local guid=f[3]
    local w=s.wanted and s.wanted[guid]
    local member=C:ResolveGuid(guid)
    local i,n=tonumber(f[5]),tonumber(f[6])
    local stamp=decode(f[4])
    if not w or not member or w.peer~=peer.guid or not M.Integer(stamp,w.time,C:CooldownTime()+60)
        or not M.Integer(n,1,4) or not M.Integer(i,1,n) or #f[7]>160 then return end
    -- The peer can receive a fresher report after advertising its index.
    if w.stamp~=stamp or w.count~=n then w.stamp,w.count,w.parts=stamp,n,{} end
    w.parts=w.parts or {}
    w.parts[i]=f[7]
    for j=1,n do if not w.parts[j] then return end end
    local raw,build=table.concat(w.parts,"",1,n):match("^([^/]+)/([^/]*)$")
    w.parts=nil
    if not raw or (stamp==w.time and #raw<w.size) then return end
    local r=A.Decode(raw)
    if not r or r.time~=stamp then return end
    local t,size,talent=versions(guid)
    local old=C.db.armory and C.db.armory[guid]
    local previous=A.Decode(old)
    local extends=r.time==t and #raw>size and splitReport(raw)==splitReport(old)
    if extends then
        for k,v in pairs(previous.stats) do
            if r.stats[k]~=v then extends=false; break end
        end
    end
    if (r.time>t or extends) and usable(r,previous) then
        store(member,raw)
        s.pooled=(s.pooled or 0)+1
    end
    if w.talent>talent and build:sub(1,1)~="!" then
        local decoded=A.DecodeTalents(build)
        if decoded and decoded.time>=w.talent and decoded.time<=C:CooldownTime()+60 and decoded.time>C:CooldownTime()-90*86400 then
            C.db.armoryTalents=C.db.armoryTalents or {}
            C.db.armoryTalents[guid]=compact(build,member.classID)
            if A.active then A:QueueRefresh() end
        end
    end
    s.wanted[guid]=nil
end

function A.Schedule(force)
    A.force = A.force or force
    if A.timer then return end
    A.timer = C_Timer.NewTimer(A.retries and math.min(15,2^A.retries) or .5, function()
        A.timer = nil
        if blocked() or InCombatLockdown() then A.pending = true; return end
        local published = A.Publish(A.force,A.refresh)
        if published then A.force,A.refresh,A.pending = nil,nil,nil end
        if published and not A.talentsDirty then A.retries = nil
        elseif C.me and (A.retries or 0) < 5 then
            A.retries = (A.retries or 0) + 1
            A.Schedule()
        elseif not published then
            A.pending = true
        end
    end)
end
function A.Receive(sync, member, f)
    if not C.me or sync ~= C.sync then return end
    if f[1]=="Zh" and #f==2 then return advertise(sync) end
    if f[1]=="Zi" and #f==3 then return offerIndex(sync,member,f[3]) end
    if f[1]=="Zq" and #f==4 then
        if f[3]==C.me.guid then return relay(sync,f[4]) end
        local w=sync.wanted and sync.wanted[f[4]]
        if w and w.peer==f[3] then w.due=sync.now()+6 end
        return
    end
    if f[1]=="Zp" and #f==7 then return acceptPart(sync,member,f) end
    if f[1]=="Z" and (#f==4 or (#f==5 and (f[4]=="C" or f[4]=="R"))) then
        local saved = C.db.armory and C.db.armory[member.guid]
        if not saved then return end
        local base,melee,caster = splitReport(saved)
        if base:match("^%w+")~=f[3] or (f[5] or f[4]):find(":",1,true) then return end
        local pair,ranged=(melee or ","):match("^([^,]*,[^,]*),(%w+)$")
        if #f==4 then melee=f[4]..(ranged and ","..ranged or "")
        elseif f[4]=="R" then melee=(pair or melee or ",")..","..f[5]
        else caster=f[5] end
        local raw = base..":"..(melee or ",")..(caster and ":"..caster or "")
        if A.Decode(raw) and saved~=raw then store(member,raw) end
        return
    end
    if f[1]=="y" and #f==4 then
        if f[3]=="0" then return storeEdges(member.classID,f[4]) end
        return storeTree(member.classID,tonumber(f[3]),f[4])
    end
    if #f ~= 3 then return end
    if f[1] == "Y" then
        if f[3]:sub(1,1)=="!" then return end
        local build = A.DecodeTalents(f[3])
        if not build or math.abs(C:CooldownTime()-build.time)>300 then return end
        C.db.armoryTalents = C.db.armoryTalents or {}
        local old = A.DecodeTalents(C.db.armoryTalents[member.guid])
        if not old or build.time >= old.time then
            C.db.armoryTalents[member.guid] = compact(f[3],member.classID)
            if A.active and (not A.selected or A.selected == member.guid) then A:QueueRefresh() end
        end
        return
    end
    if f[1] == "z" then
        if sync.legacy then sync.legacy[f[3]]=nil end
        if f[3] == C.me.guid and GetTime() - (sync.armoryReply or -30) >= 10 then
            sync.armoryReply = GetTime()
            A.Schedule(true)
        end
        return
    end
    local r = A.Decode(f[3])
    if not r or math.abs(C:CooldownTime() - r.time) > 300 then return end
    local old = C.db.armory and A.Decode(C.db.armory[member.guid])
    if usable(r,old) then
        if old and old.time==r.time and splitReport(C.db.armory[member.guid])==f[3] then return end
        store(member, f[3])
    end
end
function A.Request(member)
    if not C.me or not C.sync then return end
    if member.guid == C.me.guid then A.Schedule(true); return true end
    if not member.online then return end
    return C.sync:Enqueue("z|" .. C.guild .. "|" .. member.guid, "armory:request", true)
end
local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_EQUIPMENT_CHANGED","PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","ADDON_RESTRICTION_STATE_CHANGED"}) do
    pcall(events.RegisterEvent, events, event)
end
function A.OnEvent(_, event)
    local retry = event=="PLAYER_REGEN_ENABLED" or event=="ADDON_RESTRICTION_STATE_CHANGED"
    -- Activation may be announced before the new restriction is enforced.
    if event=="ADDON_RESTRICTION_STATE_CHANGED" and not A.restrictionTimer then
        A.restrictionTimer=C_Timer.NewTimer(0,function()
            A.restrictionTimer=nil
            if blocked() then A.catchPending=true
            elseif A.catchPending then A.CatchUp(true) end
        end)
    end
    if event=="PLAYER_ENTERING_WORLD" or (retry and A.catchPending) then A.CatchUp(true) end
    if retry and not A.pending then return end
    if event=="PLAYER_ENTERING_WORLD" then A.refresh=true
    elseif not retry and event ~= "PLAYER_EQUIPMENT_CHANGED" then A.talentsDirty = true end
    A.pending, A.retries = nil, nil
    if C.me then A.Schedule() else A.pending=true end
end
events:SetScript("OnEvent", A.OnEvent)
