-- Geometry preparation and secure-pick lifecycle. This is not a client taint VM.
local ctx = ...
local B, box, list, check = ctx.addon.Native, ctx.list.ScrollBox, ctx.list, ctx.check
local oldEach, oldSize, oldRoster = box.ForEachFrame, box.SetSize, list.sortedMemberList
local oldCombat, oldCursor, oldAttribute = InCombatLockdown, GetCursorPosition, ctx.Frame.SetAttribute
local locked, driver = false, false
InCombatLockdown = function() return locked end
GetCursorPosition = function() return 200, 12 end
ctx.Frame.SetAttribute = function(frame, key, value)
    check(not locked or driver, "addon code must not write protected attributes in combat")
    oldAttribute(frame, key, value)
end
ctx.query("")
local nativeRow = CreateFrame("Button", nil, box)
nativeRow:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
local nativePoint = nativeRow.point
local records = {}
for i = 1, 180 do records[i] = {name = ("Native%03d"):format(i), classID = 8, level = 60} end
list.sortedMemberList = records
function box:ForEachFrame(fn) if nativeRow.memberInfo then fn(nativeRow) end end
local sizes, previous = 0, box:GetHeight()
function box:SetSize(width, height)
    check(not locked, "combat defers native viewport restoration")
    if B.parked then
        check(height - previous <= B.step * 24 + 24, "one preparation step cannot allocate the whole guild")
        check(height <= #records * 24 + 24, "preparation never grows past the native provider")
    end
    previous, sizes = height, sizes + 1
    oldSize(self, width, height)
end
list:RefreshListDisplay()
local source = box:GetDataProvider()
ctx.query("Native170")
local owner = ctx.addon.Results.rows[1]
owner:SetSize(650, 24)
check(B.parked and B.saved and B.timer and not B.pick:IsShown(), "missing offscreen target starts bounded deferred preparation")
check(box.point[2] == UIParent and box.point[3] == "TOPRIGHT", "only native viewport geometry is parked outside the screen")
for i = 1, 30 do
    -- Stand in for the engine's next-frame native initialization, outside addon code.
    if B.rows and B.rows >= 170 then nativeRow.memberInfo = records[170] end
    ctx.flush()
    if B.target then break end
end
check(B.target == nativeRow and B.pick:IsShown() and not B.timer, "pick becomes ready as soon as the engine supplies the original row")
check(sizes > 1 and B.rows < #records, "growth is incremental and stops when the target appears")
check(box:GetDataProvider() == source and nativeRow.point == nativePoint, "preparation never replaces native data or moves native member rows")
check(ctx.edit:GetText() == "Native170" and ctx.addon.Results:IsShown(), "deferred preparation retains the filtered view")
nativeRow.memberInfo = records[171]
B:Prepare(owner, owner.member, 86)
check(not B.target and B.pick:GetAttribute("clickbutton1") == nil,
    "re-entering the same result revalidates the native binding before arming")
B:CancelPick(); nativeRow.memberInfo = records[170]
B:Prepare(owner, owner.member, 86)
owner.member = records[171]
B.pick.scripts.OnUpdate()
check(not B.pick:IsShown() and B.pick:GetAttribute("clickbutton1") == nil, "recycled result identity cannot click the previous player")
owner.member = records[170]
B:Prepare(owner, owner.member, 86)
nativeRow.memberInfo = ctx.secret
B.pick.scripts.OnUpdate()
check(not B.pick:IsShown() and B.target == nil, "a secret native binding is released without reading its fields")
nativeRow.memberInfo = records[170]
B:Prepare(owner, owner.member, 86)
locked, driver = true, true
assert(loadstring("local self, newstate = ...; " .. B.pick:GetAttribute("_onstate-combat")))(B.pick, "1")
driver = false
check(not B.pick:IsShown() and B.pick:GetAttribute("clickbutton1") == nil
    and B.pick:GetAttribute("clickbutton2") == nil, "secure combat state removes the pick and both click targets")
local before = sizes
ctx.query("")
check(B.restorePending and B.saved and sizes == before and B.owner == nil, "combat cleanup drops player references and defers geometry changes")
locked = false
for _, frame in ipairs(ctx.frames) do
    if frame.events.PLAYER_REGEN_ENABLED and not frame.events.PLAYER_REGEN_DISABLED then
        frame.scripts.OnEvent(frame, "PLAYER_REGEN_ENABLED")
    end
end
ctx.flush()
check(not B.saved and not B.parked and not B.restorePending and not B.resume,
    "combat end restores native geometry and releases preparation tables")
ctx.Frame.SetAttribute, InCombatLockdown, GetCursorPosition = oldAttribute, oldCombat, oldCursor
box.ForEachFrame, box.SetSize, list.sortedMemberList = oldEach, oldSize, oldRoster
list:RefreshListDisplay()
print("Secure-pick preparation, recycling, secret-data and combat lifecycle regression passed")
