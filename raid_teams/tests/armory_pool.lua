-- Isolated addon instances sharing only a simulated guild channel.
local now,timers,clients,byName,byGuid=0,{},{},{},{}
local blocked,drop,count,bytes=false,true,0,0
function CreateFrame() return {SetScript=function() end,RegisterEvent=function() end} end
function GetTime() return now end
function InCombatLockdown() return false end
C_ChatInfo={InChatMessagingLockdown=function() return blocked end}
local function later(delay,fn)
    local t={at=now+delay,fn=fn,Cancel=function(self) self.cancel=true end}
    timers[#timers+1]=t
    return t
end
C_Timer={NewTimer=later}
local function run(seconds)
    local finish=now+seconds
    while true do
        local best
        for i,t in ipairs(timers) do
            if t.at<=finish and (not best or t.at<timers[best].at) then best=i end
        end
        if not best then break end
        local t=table.remove(timers,best)
        now=t.at
        if not t.cancel then t.fn() end
    end
    now=finish
end
local function person(i)
    local name="Player"..i
    local m={name=name,guid=("Player-1234-%08X"):format(i),classID=1,rank=4}
    byName[name],byGuid[m.guid]=m,m
    return m
end
local function client(i)
    local c={me=person(i),guild="123456789",db={armory={},armoryTalents={},armoryTrees={}}}
    function c:Resolve(name) return byName[name] end
    function c:ResolveGuid(id) return byGuid[id] end
    function c:CooldownTime() return 1800000000+math.floor(now) end
    local addon={Core=c}
    for _,file in ipairs({"Model","Sync","Armory"}) do
        assert(loadfile("raid_teams/ForeverRaidTeams/"..file..".lua"))("CGT",addon)
    end
    c.A=addon.Armory
    c.sync=addon.Sync.New(c,function(prefix,text,channel)
        assert(not blocked and #text<=255)
        if c.rejectUntil and now<c.rejectUntil then return false end
        count,bytes=count+1,bytes+#text
        if drop and text:sub(1,3)=="Zp|" then drop=false; return true end
        later(.05,function()
            for _,p in ipairs(clients) do p.sync:Receive(prefix,text,channel,c.me.name) end
        end)
        return true
    end,later,GetTime)
    clients[#clients+1]=c
    return c
end
local a,b=client(1),client(2)
local function encode(n)
    local digits="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    local i=n%62+1
    return (n>=62 and encode(math.floor(n/62)) or "")..digits:sub(i,i)
end
local stamp=encode(1799999000)
local raw=stamp..":"..string.rep("abc.X,",18).."abc:"..string.rep("1A,",29).."1A:2,3,4"
local build=stamp..":0009.000A.000D"
assert(a.A.Decode(raw) and a.A.DecodeTalents(build))
for i=3,12 do
    local guid=person(i).guid
    local db=(i%2==0 and a or b).db
    db.armory[guid],db.armoryTalents[guid]=raw,build
end
local function verify(c)
    for i=3,12 do
        local guid=byName["Player"..i].guid
        assert(c.db.armory[guid]==raw and c.db.armoryTalents[guid]==build,"missing "..i)
    end
end
blocked=true; a.A.CatchUp(); run(3); assert(count==0)
blocked=false; a.A.OnEvent(nil,"ADDON_RESTRICTION_STATE_CHANGED")
run(16); verify(a); verify(b); assert(not drop)
local c=client(13)
local newer=raw:gsub("^%w+",encode(1799999500))
local guid=byName.Player3.guid
c.db.armory[guid]=newer
c.A.CatchUp(); run(15)
assert(c.db.armory[guid]==newer and a.db.armory[guid]==newer)
assert(c.db.armoryTalents[guid]==build)
assert(c.db.armory[byName.Player12.guid]==raw)
assert(not c.sync.armoryTick and not a.sync.armoryTick and not b.sync.armoryTick)
print("PASS pooled Armory, disjoint reports, loss, recovery and late join",count,bytes)
local d=client(14)
d.rejectUntil=now+20
d.A.CatchUp()
run(14)
assert(d.A.SyncStatus():find("retry scheduled") and not next(d.db.armory))
run(50)
assert(d.db.armory[guid]==newer and d.db.armory[byName.Player12.guid]==raw)
assert(not d.sync.armoryRecovery and not d.sync.armoryFailures)
local e=client(15)
e.rejectUntil=math.huge
e.A.CatchUp()
run(150)
assert(e.sync.armoryFailures==3 and not e.sync.armoryRecovery and not e.sync.armoryTick)
assert(e.A.SyncStatus():find("use /cgt armory sync"))
local f=client(16)
f.rejectUntil=math.huge
f.A.CatchUp(); run(4)
assert(f.sync.armoryRecovery)
f.sync:Stop()
assert(f.sync.armoryRecovery.cancel)
print("PASS silent send failure, bounded recovery and cancellation")
local g=client(17)
g.A.OnEvent(nil,"ADDON_RESTRICTION_STATE_CHANGED")
blocked=true
run(.1)
assert(g.A.catchPending and not g.sync.lastCatch)
blocked=false
g.A.OnEvent(nil,"ADDON_RESTRICTION_STATE_CHANGED")
run(16)
assert(not g.A.catchPending and g.db.armory[guid]==newer)
print("PASS restriction activation after event dispatch")
