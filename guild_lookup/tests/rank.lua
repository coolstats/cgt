-- Optional regression with unmodified Forever GuildRoster.lua AND member-list
-- code. Exercises the stock selection/rank callback path; this is not a taint VM.
local ctx = ...
local check, list, addon = ctx.check, ctx.list, ctx.addon
assert(CommunitiesMemberListMixin and CommunitiesMemberListEntryMixin,
    "Pass native CommunitiesMemberList.lua as the first argument")
assert(loadfile(ctx.nativePath))()
local detail = CreateFrame("Frame")
for key, value in pairs(CommunitiesGuildMemberDetailMixin) do detail[key] = value end
for _, key in ipairs({"Name", "Level", "ZoneText", "RankText", "OnlineText", "NoteBackground",
    "RankLabel", "RankDropdown", "OfficerNoteBackground", "OfficerNoteLabel", "RemoveButton", "GroupInviteButton"}) do
    detail[key] = CreateFrame("Frame", nil, detail)
end
detail.NoteBackground.PersonalNoteText = CreateFrame("FontString", nil, detail)
detail.OfficerNoteBackground.OfficerNoteText = CreateFrame("FontString", nil, detail)
function detail.RemoveButton:SetEnabled(enabled) self.enabled = enabled end
function detail.GroupInviteButton:Enable() self.enabled = true end
function detail.GroupInviteButton:Disable() self.enabled = false end
InputUtil = {IsGamepadUIEnabled = function() return false end}
FRIENDS_LEVEL_TEMPLATE, GUILD_ONLINE_LABEL, GUILD_NOTE_EDITLABEL = "%d %s", "Online", "Note"
Enum.ClubMemberPresence = {OnlineMobile = 3}
function CanEditPublicNote() return true end
function CanGuildPromote() return true end
function CanGuildDemote() return true end
function CanGuildRemove() return true end
function GuildControlGetNumRanks() return 5 end
function GuildControlGetRankName(index) return "Rank " .. index end
local target = list.sortedMemberList[7]
target.memberId, target.guid, target.guildRankOrder = 7, "Player-1-00000007", 4
local oldLookup, oldSelf, oldGuild = C_Club.GetMemberInfo, C_Club.GetMemberInfoForSelf, C_GuildInfo
C_Club.GetMemberInfo = function(clubId, memberId)
    check(clubId == 1 and memberId == 7, "stock dropdown reads the native selected member")
    return target
end
C_Club.GetMemberInfoForSelf = function(clubId)
    check(clubId == 1, "stock rank permissions use native club selection")
    return {guildRankOrder = 1}
end
local rankChanges, radios, nativeClick = {}, {}, false
C_GuildInfo = {
    CanViewOfficerNote = function() return false end,
    IsGuildRankAssignmentAllowed = function() return true end,
    SetGuildRankOrder = function(guid, rank)
        check(nativeClick, "only the real stock member-selection path creates rank actions")
        rankChanges[#rankChanges + 1] = {guid = guid, rank = rank}
    end,
}
local root = {}
function root:SetTag(tag) check(tag == "MENU_GUILD_RANKS", "rank menu retains its stock tag") end
function root:CreateRadio(text, selected, callback, data)
    radios[#radios + 1] = {selected = selected, callback = callback, data = data}
    return {}
end
local builds, details = 0, 0
function detail.RankDropdown:SetupMenu(callback)
    builds = builds + 1; radios = {}; callback(self, root)
end
local oldOpen = CommunitiesFrame.OpenGuildMemberDetailFrame
function CommunitiesFrame:OpenGuildMemberDetailFrame(clubId, member)
    check(nativeClick, "search must not open the protected member-details frame")
    details = details + 1
    detail:DisplayMember(clubId, member)
end

local targetFrame = CreateFrame("Frame", nil, list.ScrollBox)
local entry = CreateFrame("Button", nil, targetFrame)
entry.memberInfo = target
entry.GetMemberInfo = CommunitiesMemberListEntryMixin.GetMemberInfo
entry.GetMemberList = CommunitiesMemberListEntryMixin.GetMemberList
entry.GetProfessionId = CommunitiesMemberListEntryMixin.GetProfessionId or function() end
entry:SetSize(650, 24); entry:SetPoint("TOPLEFT", targetFrame, "TOPLEFT", 0, 0)
local originalParent = entry:GetParent()
local originalPoint = entry.point
local oldClick = list.OnClubMemberButtonClicked
list.OnClubMemberButtonClicked = CommunitiesMemberListMixin.OnClubMemberButtonClicked
entry:SetScript("OnClick", CommunitiesMemberListEntryMixin.OnClick)
local oldFrames = list.ScrollBox.ForEachFrame
function list.ScrollBox:ForEachFrame(callback) callback(entry) end
function entry:HasAccessConstraints() return false end
function entry:HasAnyForbiddenAspects() return false end
function entry:Click(button)
    check(nativeClick, "only the native secure action can delegate the physical click")
    self.scripts.OnClick(self, button)
end
-- Execute the unmodified stock click action, not an addon-built click shim.
local file = assert(io.open(".reference/SecureTemplates.lua", "rb"))
local source = file:read("*a"); file:close()
local action = assert(source:match("(SECURE_ACTIONS%.click =.-)\nSECURE_ACTIONS%.attribute"))
SECURE_ACTIONS = {}
assert(loadstring(action))()
Enum.ForbiddenAspect = {ScriptedInput = 1}
function SecureButton_GetModifiedAttribute(button, name, mouse)
    return button:GetAttribute(name .. (mouse == "RightButton" and "2" or "1"))
end
local function hardwareClick(button)
    nativeClick = true
    SECURE_ACTIONS.click(addon.Native.pick, nil, button)
    addon.Native.pick.scripts.PostClick(addon.Native.pick, button, false)
    nativeClick = false
end
CommunitiesFrame.GuildMemberDetailFrame = detail

ctx.query("mage 7")
local result = addon.Results.rows[1]
check(result.member == target, "search finds the rank-edit target")
check(entry:GetParent() == originalParent and entry.point == originalPoint and entry:GetAlpha() == 1,
    "secure pick leaves native parent, geometry and opacity unchanged")
check(details == 0 and builds == 0 and detail.memberId == nil, "preparation never calls a native selection/details handler")
check(ctx.edit:GetText() == "mage 7" and addon.Results:IsShown() and addon.Native.pick:IsShown(),
    "query and filtered view remain active with a secure click target")

hardwareClick("LeftButton")
check(details == 1 and builds == 1 and detail.memberId == 7, "original native click opens the original Blizzard member panel")
check(ctx.edit:GetText() == "mage 7" and addon.Results:IsShown(), "stock selection retains the filtered view")
check(addon.Native.panel == "Blizzard panel open / rank IDs secure", "post-click audit identifies the original clean panel")
check(#radios == 4 and radios[3].selected(4), "stock rank choices and current rank are preserved")
radios[3].callback(4)
check(#rankChanges == 0, "choosing the existing rank performs no mutation")
nativeClick = true -- The user clicks the native rank dropdown separately.
radios[1].callback(2)
check(#rankChanges == 1 and rankChanges[1].guid == target.guid and rankChanges[1].rank == 2,
    "the unchanged Blizzard dropdown changes the intended player's rank")
nativeClick = false
if ctx.removalXML and ctx.dialogDefinitions then
    local function readFile(path)
        local file = assert(io.open(path, "rb")); local source = file:read("*a"); file:close(); return source
    end
    local xml = readFile(ctx.removalXML)
    local removeBody = assert(xml:match('<Button parentKey="RemoveButton".-<OnClick>(.-)</OnClick>'),
        "stock Remove button handler missing from GuildRoster.xml")
    local removeClick = assert(loadstring("return function(self)\n" .. removeBody .. "\nend", "@" .. ctx.removalXML))()
    local definitions = readFile(ctx.dialogDefinitions)
    local definition = assert(definitions:match('(StaticPopupDialogs%["REMOVE_GUILDMEMBER"%] = {.-\n};)'),
        "stock removal confirmation missing from popup definitions")
    local oldDialogs, oldPopup, oldFormat, oldLabel = StaticPopupDialogs, StaticPopup_Show, format, REMOVE_GUILDMEMBER_LABEL
    local oldClose = CommunitiesFrame.CloseGuildMemberDetailFrame
    StaticPopupDialogs, format, REMOVE_GUILDMEMBER_LABEL = {}, string.format, "Remove %s?"
    assert(loadstring(definition, "@" .. ctx.dialogDefinitions))()
    local confirmation, removed, closed = nil, {}, 0
    StaticPopup_Show = function(which, _, _, data)
        check(nativeClick and which == "REMOVE_GUILDMEMBER", "only Blizzard's physical Remove click opens the native confirmation")
        confirmation = CreateFrame("Frame"); confirmation.data = data
        StaticPopupDialogs[which].OnShow(confirmation, data)
        confirmation:Show(); return confirmation
    end
    C_GuildInfo.RemoveFromGuild = function(guid)
        check(nativeClick, "only the player's native confirmation can remove a guild member")
        removed[#removed + 1] = guid
    end
    CommunitiesFrame.CloseGuildMemberDetailFrame = function()
        check(nativeClick, "only the native removal confirmation closes member details")
        closed = closed + 1; detail:Hide()
    end
    detail.RemoveButton:SetScript("OnClick", removeClick)
    nativeClick = true; detail.RemoveButton.scripts.OnClick(detail.RemoveButton); nativeClick = false
    check(#removed == 0 and closed == 0 and confirmation.data.guid == target.guid
        and confirmation.data.name == target.name and confirmation:GetText():find(target.name, 1, true),
        "Remove opens the stock confirmation for the selected member without removing anyone yet")
    confirmation:Hide()
    check(#removed == 0 and detail:IsShown(), "cancelling removal leaves the guild member and details intact")
    nativeClick = true; detail.RemoveButton.scripts.OnClick(detail.RemoveButton); nativeClick = false
    nativeClick = true
    StaticPopupDialogs.REMOVE_GUILDMEMBER.OnAccept(confirmation, confirmation.data)
    nativeClick = false
    check(#removed == 1 and removed[1] == target.guid and closed == 1 and not detail:IsShown(),
        "the unmodified Blizzard confirmation removes exactly the selected GUID")
    check(ctx.edit:GetText() == "mage 7" and addon.Results:IsShown(), "confirming removal never clears the search")
    StaticPopupDialogs, StaticPopup_Show, format, REMOVE_GUILDMEMBER_LABEL = oldDialogs, oldPopup, oldFormat, oldLabel
    CommunitiesFrame.CloseGuildMemberDetailFrame = oldClose
    print("Stock Remove button and confirmation regression passed: " .. ctx.removalXML)
end
local oldMenu, oldCommunity, oldRoles = UnitPopup_OpenMenu, list.GetCommunitiesFrame, C_Club.GetAssignableRoles
function list:GetCommunitiesFrame() return CommunitiesFrame end
function CommunitiesFrame:GetPrivilegesForClub() return {} end
C_Club.GetAssignableRoles = function() return {} end
local context
UnitPopup_OpenMenu = function(_, data)
    check(nativeClick, "only the native secure row creates a native member-menu context")
    context = data
end
hardwareClick("RightButton")
check(context.clubMemberInfo == target and context.guid == target.guid, "right-click uses Blizzard's original member identity")
check(details == 1 and builds == 1 and ctx.edit:GetText() == "mage 7", "right-click preserves query and does not rebuild the rank menu")
UnitPopup_OpenMenu, list.GetCommunitiesFrame, C_Club.GetAssignableRoles = oldMenu, oldCommunity, oldRoles
addon.Native:CancelPick()
local oldSecure = issecurevariable
function issecurevariable(object, key)
    if object == entry and key == "memberInfo" then return false, "simulated-taint" end
    return true
end
addon.Native:Prepare(result, target, 86)
check(not addon.Native.pick:IsShown() and addon.Native.target == nil
    and addon.Native.status:find("unsafe native binding", 1, true), "tainted bindings never arm a secure click")
issecurevariable = oldSecure
list.ScrollBox.ForEachFrame = oldFrames
CommunitiesFrame.GuildMemberDetailFrame = nil

list.OnClubMemberButtonClicked = oldClick
CommunitiesFrame.OpenGuildMemberDetailFrame = oldOpen
C_Club.GetMemberInfo, C_Club.GetMemberInfoForSelf, C_GuildInfo = oldLookup, oldSelf, oldGuild
print("Stock member-details and guild-rank dropdown regression passed: " .. ctx.nativePath)
