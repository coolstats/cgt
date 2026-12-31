-- Load the shipped manifest, then exercise the actual slash strings.
local addon, advance = ...
local handlers, messages, checks = {}, {}, 0
local function check(ok, text) checks = checks + 1; assert(ok, text) end
-- Capture commands on assignment so a shortcut cannot rely on its handler
-- remaining readable from the registration table after the chat UI binds it.
SlashCmdList = setmetatable({}, {__newindex=function(_, key, fn)
    local slash = _G["SLASH_" .. key .. "1"]
    check(slash and type(fn) == "function" and not handlers[slash], "missing or duplicate shortcut for "..key)
    handlers[slash] = fn
end})
local root = "raid_teams/ForeverRaidTeams/"
for line in io.lines(root.."ForeverRaidTeams.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then assert(loadfile(root..file))("ForeverRaidTeams", addon) end
end
local log = print
print = function(s) messages[#messages+1] = s end
DEFAULT_CHAT_FRAME = {AddMessage=function(_, s) print(s) end}
local function run(line)
    local cmd, args = line:match("^(%S+)%s*(.*)$")
    local before = #messages
    assert(handlers[cmd:lower()], "unregistered "..cmd)(args)
    return table.concat(messages, "\n", before+1)
end
local r, bar = addon.RaidLeader, addon.RaidCooldownBar
do
    local originalChat, originalSpell = ChatFrameUtil, C_Spell
    local registry, calls, sends = {}, 0, 0
    ChatFrameUtil = {
        GetMessageEventFilters=function() return registry end,
        AddMessageEventFilter=function(event, filter)
            calls = calls+1
            registry[event] = filter
        end,
    }
    C_Spell = {}
    local send = C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage = function() sends = sends+1 end
    local function enter()
        local events = addon.RaidCooldowns.events
        events.scripts.OnEvent(events,"PLAYER_ENTERING_WORLD")
    end
    enter(); enter()
    check(calls==9 and registry.CHAT_MSG_SAY and registry.CHAT_MSG_WHISPER and registry.CHAT_MSG_WHISPER_INFORM
        and registry.CHAT_MSG_RAID and registry.CHAT_MSG_PARTY_LEADER and registry.CHAT_MSG_INSTANCE_CHAT,
        "late chat API registers once per event")
    local log = run("/cgt cd test")
    local _, icons = log:gsub("|TInterface\\Icons\\","")
    check(log:find("9 of 9") and icons==11*4 and sends==0 and calls==9, "four icons per preview without sending")
    check(log:find("FUZED used GROUNDING TOTEM") and log:find("ELDIOR used LAST STAND"), "raid announcement previews")
    check(log:find("JUMP SCARED has requested POWER INFUSION"), "Power Infusion request preview")
    check(log:find("DIVINE INTERVENTION CAST on YOU") and log:find("WHITE PILL used BOP") and log:find("SOULSTONE used on JUMP SCARED"), "compact cast labels")
    local _, line = registry.CHAT_MSG_RAID(nil,"CHAT_MSG_RAID","INNARA XD used MANA TIDE TOTEM", "Innara XD")
    check(log:find(line,1,true), "live raid and test use identical icon markup")
    registry = {}
    enter()
    check(calls==18 and registry.CHAT_MSG_SAY, "chat filter registry replacement after login")
    C_Spell.GetSpellTexture = function(id)
        if id==29166 then return 0, 136048 end
        if id==17359 then return 136053 end
    end
    C_Spell.GetSpellInfo = function(id) if id==19752 then return {iconID=135896} end end
    local function filtered(text)
        local _, result = registry.CHAT_MSG_WHISPER(nil, "CHAT_MSG_WHISPER", text, "Fuzed")
        return result or ""
    end
    check(filtered(" I cast Innervate on you! "):find("|T136048:14:14|t",1,true), "original icon")
    check(filtered("Mana Tide Totem down in group 3!"):find("|T136053:14:14|t",1,true), "higher rank")
    check(filtered("I cast Divine Intervention on you!"):find("|T135896:14:14|t",1,true), "spell info")
    local request = "JUMP SCARED has requested INNERVATE"
    local pair = string.rep("|T136048:14:14|t",2)
    check(filtered(request)==pair.." "..request.." "..pair, "single line request between pairs")
    check(filtered(line)=="" and filtered("Innervate")=="" and sends==0, "no double icons or unrelated chat edits")
    ChatFrameUtil, C_Spell, C_ChatInfo.SendChatMessage = originalChat, originalSpell, send
end
run("/cgt")
check(r.frame:IsShown() and r.view=="checks", "base command opens Raid Tools")
run("/cgtrl")
check(not r.frame:IsShown(), "legacy toggle")
run("/cgtparty")
check(r.frame:IsShown() and r.view=="usage", "usage shortcut")
run("/CGT    CD    ")
check(bar.options:IsShown() and bar.frame:IsShown() and not r.frame:IsShown(), "spaced form opens bar")
bar.options:Hide()
run("/cgtcd")
check(bar.options:IsShown(), "compact form opens bar")
run("/cgtbar   HIDE  ")
check(not bar.frame:IsShown(), "hide with extra spaces")
run("/cgt bar SHOW")
check(bar.frame:IsShown(), "show spaced form")
check(run("/cgtcd STATUS  "):find("peers reported") and run("/cgt cd status"):find("peers reported"), "status aliases")
check(run("/cgt cd debug"):find("debug on") and run("/cgtcd status"):find("peer packets"), "local diagnostics")
check(run("/cgtcd debug off"):find("debug off") and not addon.RaidCooldowns.debugSummary, "stop diagnostics")
check(run("/cgt CD sync"):find("Join a group"), "no-group feedback")
local originalSound, originalStop, chimes, active = PlaySound, StopSound, 0
StopSound = function(handle) check(handle == active, "stop only the popup sound"); active = nil end
PlaySound = function(id)
    check(id == 47615 and not active, "previous applicant chime released before replay")
    chimes = chimes + 1
    active = chimes
    return true, active
end
run("/cgt stone")
run("/cgt stone")
check(chimes == 1, "refreshing the same visible notice does not repeat the sound")
check(addon.RaidCooldowns.stonePopup:IsVisible() and addon.RaidCooldowns.stonePopup.detail:GetText():find("Preview"), "local Soulstone preview")
local popup = addon.RaidCooldowns.stonePopup
advance(2)
check(chimes == 1, "no early repeat")
advance(0.5)
check(chimes == 2, "independent halfway replay")
advance(2.5)
PlaySound, StopSound = originalSound, originalStop
check(chimes == 2 and not active and not popup.scripts.OnUpdate, "two chimes ending with the popup")
check(run("/cgt help"):find("/cgt setup") and run("/cgt typo"):find("/cgt help"), "help and unknown commands")
check(run("/cgtbar typo"):find("/cgt bar") and run("/cgtassist apply nope"):find("/cgt assist"), "invalid subcommands")
check(run("/cgtsync"):find("guild roster"), "guild wait feedback")
check(run("/cgt armory status"):find("guild roster") and run("/cgtarmory sync"):find("guild roster"), "armory diagnostics")
check(run("/cgtcraftcd"):find("world"), "crafting command distinct from raid cooldowns")
check(#run("/cgtprof")>0 and #run("/cgtrecipes")>0, "profession commands give feedback before login")
check(#run("/cgtassist")>0 and #run("/guildlookup")>0, "diagnostics registered")
run("/cgtsetup")
check(addon.Onboarding.frame and addon.Onboarding.frame:IsShown(), "setup shortcut")
InCombatLockdown = function() return true end
check(run("/cgtready"):find("outside combat"), "preview explains combat restriction")
log("PASS slash commands: "..checks.." checks")
