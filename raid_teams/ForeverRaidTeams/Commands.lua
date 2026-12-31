local _, addon = ...

-- Register each shortcut once. The spaced forms call the same handlers
-- directly, independent of how the chat frame caches slash commands.
local commands = {}
local function say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffCGT|r " .. message)
    else print("CGT " .. message) end
end
local function clean(input)
    return (input or ""):lower():match("^%s*(.-)%s*$")
end
local function register(key, name, fn, acceptsArgs)
    local function run(input)
        local args = clean(input)
        if args ~= "" and not acceptsArgs then
            say("Use /cgt " .. name .. " without arguments. See /cgt help.")
            return
        end
        fn(args)
    end
    commands[name] = run
    _G["SLASH_" .. key .. "1"] = name == "lookup" and "/guildlookup" or "/cgt" .. name
    SlashCmdList[key] = run
end

register("CGTRAIDLEADER", "rl", function()
    local r = addon.RaidLeader
    if r.frame and r.frame:IsShown() then r:Close() else r:Open() end
end)
register("CGTPARTY", "party", function()
    local r = addon.RaidLeader
    if not r.frame or not r.frame:IsShown() then r:Open() end
    r:SetView("usage")
end)
register("CGTCD", "cd", function(args)
    if args == "status" then addon.RaidCooldowns:PrintStatus()
    elseif args == "test" then addon.RaidCooldowns:PreviewChatIcons(say)
    elseif args == "debug" or args == "debug on" then addon.RaidCooldowns:Debug(true)
    elseif args == "debug off" then addon.RaidCooldowns:Debug(false)
    elseif args == "sync" then say(addon.RaidCooldowns:Sync())
    elseif args == "" then addon.RaidCooldownBar:Open()
    else say("Use /cgt cd, /cgt cd test, /cgt cd status, /cgt cd debug [on/off] or /cgt cd sync.") end
end, true)
register("CGTBAR", "bar", function(args)
    local bar = addon.RaidCooldownBar
    if args == "" then bar:Configure()
    elseif args == "hide" or args == "show" then
        bar:SetEnabled(args == "show")
        say(args == "show" and "Cooldown bar enabled for instanced groups." or "Cooldown bar hidden.")
    else say("Use /cgt bar, /cgt bar show or /cgt bar hide.") end
end, true)
register("CGTSTONE", "stone", function()
    addon.RaidCooldowns:StoneNotice("Tunasalad", "Preview / Soulstone is ready to use.")
end)
register("CGTREADY", "ready", function(args)
    if args == "on" or args == "off" then
        addon.RaidLeader:SetReadyEnabled(args == "on")
        say("Automatic ready checks " .. args)
        return
    elseif args ~= "" then say("Use /cgt ready [on/off]"); return end
    -- Local preview only. Never initiate a ready check or send chat.
    local preview = addon.ReadyCheck
    preview:Show(nil, nil, true)
    if not preview.frame or not preview.frame:IsShown() then say("Ready check preview unavailable. Try again outside combat.") end
end, true)
register("CGTSETUP", "setup", function()
    local setup = addon.Onboarding
    setup:Open()
    if not setup.frame or not setup.frame:IsShown() then say("Setup is waiting for character data or restrictions to clear.") end
end)
register("CGTPROFESSIONS", "prof", function() addon.AutoProfessions:Request() end)
register("CGTRECIPES", "recipes", function() addon.AutoRecipes:Request() end)
register("CGTCOOLDOWNS", "craftcd", function()
    local reason = addon.Cooldowns:Request()
    if reason then say(reason) end
end)
register("CGTARMORY","armory",function(args)
    if args=="sync" then addon.Armory.CatchUp(true)
    elseif args~="" and args~="status" then say("Use /cgt armory status or /cgt armory sync."); return end
    say(addon.Armory.SyncStatus())
end,true)
register("CGTSYNC", "sync", function()
    local sync = addon.Core.sync
    if not sync then say("Guild sync needs a loaded guild roster.")
    elseif sync:Hello(true) then say("Guild sync requested.")
    else say("Guild sync is not ready yet. Try again in a few seconds.") end
end)
register("CGTASSIST", "assist", function(args)
    local watcher = addon.Assisting
    local team = args:match("^apply%s+(%d+)$")
    if args == "apply" or team then
        local ok, why = watcher:Apply(tonumber(team) or watcher.selectedTeam or (addon.UI and addon.UI.team))
        watcher:Publish(ok and "Applying saved assists / waiting for raid confirmation" or why)
    elseif args ~= "" and args ~= "status" then
        say("Use /cgt assist or /cgt assist apply [team].")
        return
    end
    say(watcher.status .. " / /cgtassist apply [team] to reapply")
end, true)
register("GUILDLOOKUP", "lookup", function()
    local native = addon.Native
    local roster = addon.Roster and (" / " .. addon.Roster:Status()) or ""
    say("Cool Guild Tools 0.9.143 / " .. native.status .. " / " .. native.panel
        .. " / secure clicks " .. native.clicks .. " / addon clicks " .. native.attempts .. roster)
end)

commands.raid, commands.tools = commands.rl, commands.rl
commands.cooldowns, commands.professions = commands.cd, commands.prof
local function help()
    say("/cgt opens Raid Tools. You can also use shortcuts like /cgtcd.")
    say("Raid tools   /cgt party   /cgt ready [on/off]   /cgt stone   /cgt assist [apply 1-4]")
    say("Player cooldowns   /cgt cd [test, status, debug or sync]   /cgt bar [show or hide]")
    say("Character   /cgt setup   /cgt prof   /cgt recipes   /cgt craftcd")
    say("Guild   /cgt sync   /cgt lookup   /cgt armory [status or sync]")
end
SLASH_CGT1 = "/cgt"
SlashCmdList.CGT = function(input)
    local name, args = clean(input):match("^(%S*)%s*(.*)$")
    if name == "" then addon.RaidLeader:Open()
    elseif name == "help" or name == "?" then help()
    elseif commands[name] then commands[name](args)
    else say("Unknown command. Type /cgt help for the command list.") end
end
