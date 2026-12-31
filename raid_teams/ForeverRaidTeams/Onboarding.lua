local _, addon = ...
local C, M = addon.Core, addon.Model
local O = {}
-- Independent of addon releases. Only a deliberate change repeats the review.
local roleSpecRevision = 2
addon.Onboarding = O
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok and safe(a) and safe(b) and safe(c) then return a, b, c end
end
local function blocked()
    return read(InCombatLockdown) ~= false or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and read(C_ChatInfo.InChatMessagingLockdown) ~= false)
end
local function primary(id) return id == 0 or (M.professionByID[id] and M.professionByID[id].primary == true) end
function O.Valid(d)
    return type(d) == "table" and d.setupComplete == 1 and M.specs[d.classID] ~= nil
        and M.Integer(d.role, 1, 3) and M.Integer(d.spec, 0, 3)
        and (d.offSpec == nil or M.Integer(d.offSpec, 0, 3))
        and primary(d.p1) and primary(d.p2) and (d.p1 == 0 or d.p1 ~= d.p2)
end
function O:Data()
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete = 0} end
    local d = CoolGuildToolsCharacterDB
    if not O.Valid(d) then d.setupComplete = 0 end
    return d
end
function O:Preference(classID)
    local d = self:Data()
    return O.Valid(d) and d.classID == classID and d or nil
end
function O:ProfessionValues(d)
    local old = C.me and C.db and C.db.professions[C.me.guid]
    local current = addon.AutoProfessions and addon.AutoProfessions.Read(old) or old
    current = current or old
    local skills = {}
    if current then for _, field in ipairs({3, 5}) do skills[current[field]] = current[field + 1] end end
    return {d.p1, skills[d.p1] or 0, d.p2, skills[d.p2] or 0,
        current and current[7] or 0, current and current[8] or 0, current and current[9] or 0}
end
function O:CanShare()
    local guid = read(UnitGUID, "player")
    return self.worldReady and not blocked() and C.guild and C.db and C.sync and C.me and M.Guid(guid) and C.me.guid == guid
end
function O:Apply(d, force)
    if not self:CanShare() then return false, "Waiting for your guild roster" end
    if force or not C.db.roles[C.me.guid] then
        local ok, why = C:SetRole(C.me.name, d.role); if not ok then return false, why end
    end
    if not d.roleOnly and (force or not C.db.professions[C.me.guid]) then
        local values = self:ProfessionValues(d)
        local ok, why = C:SetProfessions(unpack(values)); if not ok then return false, why end
    end
    local old = C.db.offSpecs[C.me.name:lower()]
    if d.offSpec ~= nil and (force or not old) and (old or d.offSpec > 0)
        and (not old or old[3] ~= d.classID or old[4] ~= d.offSpec) then
        local ok, why = C:SetOwnOffSpec(d.classID, d.offSpec)
        if not ok then return false, why end
    end
    return true
end
function O:FinishStartupScan()
    local a = addon.AutoProfessions
    if a and a.pending and not a.report and not a.onComplete then
        a:Cancel(); a:Finish("Professions confirmed in character setup", true)
    end
end
function O:Publish()
    if self.busy or not self:CanShare() then return end
    local d = self:Preference(C.me.classID)
    if not d or (self.publishedGuild == C.guild and d.sharePending ~= 1) then return end
    self.busy = true
    local pending = d.sharePending == 1
    local ok = self:Apply(d, pending)
    if ok then
        d.sharePending = 0; self.publishedGuild = C.guild
        if pending and not d.roleOnly then self:FinishStartupScan() end
        d.roleOnly = nil
        C.sync:ShareProfile()
    end
    self.busy = false
end
function O:CancelTimer()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end
function O:Close(later)
    self.snoozed = later or false; self.manual = false; self.draft = nil
    if self.frame then
        self.closing = true; self.frame:Hide(); self.closing = false
        self.frame.status:SetText("")
    end
    GameTooltip:Hide()
end
function O:Pause()
    if self.frame and self.frame:IsShown() then
        self.closing = true; self.frame:Hide(); self.closing = false; GameTooltip:Hide()
    end
end
function O:NewDraft()
    local _, _, classID = read(UnitClass, "player")
    local guid = read(UnitGUID, "player")
    if not M.Guid(guid) or not M.specs[classID] then return nil end
    local saved = self:Preference(classID)
    local profile = C:OwnProfile(true)
    local ledger = C.me and C.db and C.db.roles[guid]
    local role = ledger and ledger[3] or (saved and saved.role or (profile and profile[3] or 0))
    if role == 4 then role = 3 end
    local talents = addon.Armory and addon.Armory.TalentSpec and addon.Armory.TalentSpec(guid)
    local record = C.me and C.db and C.db.offSpecs[C.me.name:lower()]
    local off = record and C:OffSpecFor(C.me.name,classID) or (saved and saved.offSpec or 0)
    if saved and not self.manual then
        local class, planned = C:SpecFor(C.me and C.me.name or "")
        local spec = talents or (class == classID and planned > 0 and planned) or saved.spec
        return {guid=guid, classID=classID, role=role, spec=spec, offSpec=off, p1=saved.p1, p2=saved.p2, review=true}
    end
    local previous = C.me and C.db and C.db.professions[guid]
    local professions = addon.AutoProfessions and addon.AutoProfessions.Read(previous) or previous
    professions = professions or previous
    local p1, p2 = professions and professions[3] or (saved and saved.p1 or 0), professions and professions[5] or (saved and saved.p2 or 0)
    return {guid = guid, classID = classID, role = role, spec = saved and saved.spec or talents or (profile and profile[2] or 0), offSpec=off, p1 = p1, p2 = p2}
end
function O:TryShow()
    if not self.elapsed or not self.worldReady or self.snoozed or self.busy or blocked() then return end
    local _, _, classID = read(UnitClass, "player")
    local saved = self:Preference(classID)
    if not self.manual and saved and saved.roleSpecRevision == roleSpecRevision then return end
    if not self.draft then self.draft = self:NewDraft() end
    if not self.draft then return end
    self:CreateFrame(); self:Refresh(); self.frame:Show()
end
function O:Start()
    if self.started then return end
    self.started, self.worldReady, self.snoozed, self.publishedGuild = true, true, false, nil
    self:CancelTimer()
    local _, _, classID = read(UnitClass, "player")
    local saved = self:Preference(classID)
    if saved and saved.roleSpecRevision == roleSpecRevision then self.elapsed = true; self:Publish(); return end
    self.elapsed = false
    self.timer = C_Timer.NewTimer(5, function()
        self.timer = nil; self.elapsed = true; self:Publish(); self:TryShow()
    end)
end
function O:Open()
    self:CancelTimer(); self.elapsed, self.worldReady, self.manual, self.snoozed = true, true, true, false
    self.draft = nil; self:TryShow()
end
function O:ChooseProfession(id)
    local d = self.draft; if not d then return end
    if d.p1 == id then d.p1, d.p2 = d.p2, 0
    elseif d.p2 == id then d.p2 = 0
    elseif d.p1 == 0 then d.p1 = id
    elseif d.p2 == 0 then d.p2 = id
    else self.frame.status:SetText("Choose up to two primary professions. Click one again to remove it."); return end
    self.frame.status:SetText(""); self:Refresh()
end
function O:Save()
    local d = self.draft
    if not d or not self.worldReady or blocked() or read(UnitGUID, "player") ~= d.guid then return false end
    local candidate = {setupComplete = 1, classID = d.classID, role = d.role, spec = d.spec, p1 = d.p1, p2 = d.p2, sharePending = 1}
    candidate.offSpec = d.offSpec
    candidate.roleSpecRevision = roleSpecRevision
    candidate.roleOnly = d.review
    if not O.Valid(candidate) then self.frame.status:SetText("Choose Tank, Healer or DPS before saving."); return false end
    self.busy = true
    local shared = self:CanShare()
    if shared then
        local ok, why = self:Apply(candidate, true)
        if not ok then self.busy = false; self.frame.status:SetText(why or "Could not save your profile. Try again."); return false end
        candidate.sharePending = 0
    end
    -- Completion is character-local and independent of guild membership.
    -- A guildless save remains queued locally until a guild roster is available.
    local data = self:Data()
    for key,value in pairs(candidate) do data[key] = value end
    data.roleOnly = not shared and d.review or nil
    if not d.review then self:FinishStartupScan() end
    if shared then self.publishedGuild = C.guild; C.sync:ShareProfile(); C:Changed() end
    self.busy = false; self:Close(true)
    return true
end
local function text(parent, title, x, y, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetText(title); t:SetPoint("TOPLEFT", x, -y); t:SetWordWrap(false); t:SetJustifyH("LEFT"); return t
end
function O:Icon(parent, x, y, size, title, icon, atlas, fn)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(size, size); b:SetPoint("TOPLEFT", x, -y)
    b:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 5, -5); b.icon:SetPoint("BOTTOMRIGHT", -5, 5)
    if atlas then b.icon:SetAtlas(atlas) else b.icon:SetTexture(icon) end
    b.title = title
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end)
    b:SetScript("OnEnter", function() GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:AddLine(b.title); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
local function select(b, chosen)
    b:SetBackdropColor(chosen and .27 or .055, chosen and .17 or .043, chosen and .045 or .032, .97)
    b:SetBackdropBorderColor(chosen and 1 or .36, chosen and .79 or .28, chosen and .28 or .17, 1)
    b.icon:SetAlpha(chosen and 1 or .76)
    if b.label then
        b.label:SetTextColor(1,chosen and .84 or .95,chosen and .32 or .85)
    end
    if b.check then b.check:SetShown(chosen) end
end
function O:Refresh()
    local d, f = self.draft, self.frame
    if not d or not f then return end
    local height = d.review and 332 or 452
    f:SetHeight(height)
    f.title:SetText(d.review and "Confirm Your Raid Profile" or "Welcome to Cool Guild Tools")
    f.description:SetText(d.review and "Share your role and specializations with your guild. Your professions will stay the same."
        or "Choose your guild profile. You can change it later with /cgtsetup.")
    f.professionPanel:SetShown(not d.review)
    f.save:SetText(d.review and "Confirm and Save" or "Save Profile")
    for role, b in ipairs(f.roles) do select(b, d.role == role) end
    for _,field in ipairs({"spec","offSpec"}) do
        local buttons = field=="spec" and f.specs or f.offSpecs
        for spec=1,3 do
            local b = buttons[spec]
            b.title = M.specs[d.classID][spec]
            b.icon:SetTexture(M.SpecIcon(d.classID,spec))
            b.label:SetText(b.title)
            select(b,d[field]==spec)
        end
        buttons[0]:SetText(d[field]==0 and "None" or "Clear")
        buttons[0]:SetEnabled(d[field]~=0)
    end
    local names = {}
    for _, id in ipairs({d.p1, d.p2}) do if M.professionByID[id] then names[#names + 1] = M.professionByID[id].name end end
    f.professionNames:SetText(#names > 0 and table.concat(names, "  +  ") or "No primary professions selected")
    for id, b in pairs(f.professions) do select(b, d.p1 == id or d.p2 == id) end
    local scale = math.min(1, (UIParent:GetWidth()-40)/620, (UIParent:GetHeight()-40)/height)
    f:SetScale(math.max(.5,scale))
end
function O:CreateFrame()
    if self.frame then return end
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); self.frame = f
    f:Hide(); f:SetSize(620,452); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
    f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile="Interface\\DialogFrame\\UI-DialogBox-Gold-Border",tile=true,tileSize=32,edgeSize=32,
        insets={left=11,right=11,top=11,bottom=11}})
    local function centered(parent,title,y,font)
        local l=text(parent,title,30,y,font)
        l:SetWidth(560); l:SetJustifyH("CENTER")
        return l
    end
    local function rule(parent,y)
        local line=parent:CreateTexture(nil,"BORDER")
        line:SetColorTexture(.9,.65,.25,.35); line:SetSize(556,1); line:SetPoint("TOP",0,-y)
    end
    f.title=centered(f,"",25,"GameFontNormalLarge")
    f.description=centered(f,"",49)
    rule(f,69)
    f.roles, f.specs, f.offSpecs, f.professions = {}, {}, {}, {}
    local roleNames = {"Tank","Healer","DPS"}
    local atlases = {"roleicon-tiny-tank","roleicon-tiny-healer","roleicon-tiny-dps"}
    local function choose(field,id)
        local d=self.draft
        if not d then return end
        d[field]=id
        f.status:SetText(""); self:Refresh()
    end
    local function choices(field,title,y,buttons)
        local role=field=="role"
        text(f,title,34,y+(role and 16 or 3),"GameFontNormal")
        if not role then
            local clear=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
            clear:SetSize(74,20); clear:SetPoint("TOPLEFT",32,-y-23)
            clear:SetScript("OnClick",function() choose(field,0) end)
            buttons[0]=clear
        end
        for i=1,3 do
            local id=i
            local name=role and roleNames[id] or ""
            local b=self:Icon(f,129+(i-1)*155,y,46,name,nil,role and atlases[id],function()
                choose(field,id)
            end)
            b:SetWidth(149)
            b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT",7,0)
            local size=role and 28 or 32
            b.icon:SetSize(size,size)
            if not role then b.icon:SetTexCoord(.065,.935,.065,.935) end
            b.label=text(b,name,42,17); b.label:SetWidth(104); b.label:SetJustifyH("CENTER")
            b.check=b:CreateTexture(nil,"OVERLAY")
            b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            b.check:SetSize(20,20); b.check:SetPoint("BOTTOMLEFT",0,-2)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            buttons[id]=b
        end
    end
    choices("role","Raid Role",80,f.roles)
    choices("spec","Main Spec",139,f.specs)
    choices("offSpec","Off-Spec",198,f.offSpecs)
    local panel=CreateFrame("Frame",nil,f)
    panel:SetAllPoints(); f.professionPanel=panel
    rule(panel,257)
    text(panel,"Primary Professions",34,270,"GameFontNormal")
    for i=1,9 do
        local p,id=M.professions[i],M.professions[i][1]
        f.professions[id]=self:Icon(panel,35+(i-1)*63,298,46,p[2],"Interface\\Icons\\"..p[3],nil,function() self:ChooseProfession(id) end)
    end
    f.professionNames=centered(panel,"",354,"GameFontNormalSmall")
    f.status=text(f,"",32,0); f.status:SetWidth(556); f.status:SetTextColor(1,.65,.3)
    f.status:ClearAllPoints(); f.status:SetPoint("BOTTOMLEFT",32,60)
    local function button(title,width,x,fn)
        local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
        b:SetSize(width,26); b:SetPoint("BOTTOMLEFT",x,24); b:SetText(title)
        b:SetScript("OnClick",function() PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end)
        return b
    end
    f.later=button("Later",100,32,function() self:Close(true) end)
    f.save=button("Save Profile",166,422,function() self:Save() end)
    f.none=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    f.none:SetSize(74,22); f.none:SetPoint("TOPRIGHT",-32,-265); f.none:SetText("Clear")
    f.none:SetScript("OnClick", function()
        if self.draft then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self.draft.p1, self.draft.p2 = 0, 0; self:Refresh() end
    end)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.close:SetPoint("TOPRIGHT", -2, -2); f.close:SetScript("OnClick", function() self:Close(true) end)
    f:SetScript("OnHide", function()
        if not self.closing then self.snoozed, self.manual, self.draft = true, false, nil end
        GameTooltip:Hide()
    end)
end
O.events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "ADDON_RESTRICTION_STATE_CHANGED"}) do
    pcall(O.events.RegisterEvent, O.events, event)
end
O.events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then O:Start()
    elseif event == "PLAYER_LOGOUT" then O:CancelTimer(); O:Close(false); O.started, O.elapsed, O.worldReady = false, false, false
    elseif event == "PLAYER_LEAVING_WORLD" then O.worldReady = false; O:Pause()
    elseif event == "PLAYER_REGEN_DISABLED" then O:Pause()
    else
        if event == "PLAYER_ENTERING_WORLD" then O.worldReady = true end
        if blocked() then O:Pause() else O:Publish(); O:TryShow() end
    end
end)
