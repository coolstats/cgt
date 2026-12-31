local _, addon = ...
local A, C = addon.Armory, addon.Core
local native = {ChatTab="CHAT", RosterTab="ROSTER", GuildInfoTab="GUILD_INFO",
    GuildBenefitsTab="GUILD_BENEFITS", GuildPreferredPlaySettingsTab="GUILD_PREFERRED_PLAY_SETTINGS"}
local slots = {"Head","Neck","Shoulder","Shirt","Chest","Waist","Legs","Feet","Wrist","Hands",
    "Finger","Finger","Trinket","Trinket","Back","MainHand","SecondaryHand","Ranged","Tabard"}
local order = {1,2,3,15,5,4,19,9,10,6,7,8,11,12,13,14,16,17,18}
local function label(p,x,y,w,font,align)
    local t = p:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT",x,-y); t:SetWidth(w); t:SetJustifyH(align or "LEFT"); t:SetWordWrap(false)
    return t
end
local function box(parent,x,y,w,h,kind)
    local b = CreateFrame(kind or "Frame",nil,parent,"BackdropTemplate")
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,h)
    b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    b:SetBackdropColor(0.058,0.054,0.049,1); b:SetBackdropBorderColor(0.32,0.265,0.18,1)
    return b
end
local function button(p,x,y,w,title,click)
    local template = GameMenuFrame and GameMenuFrame.buttonTemplate
    local b = CreateFrame("Button",nil,p,template or "UIPanelButtonTemplate")
    -- Keep Blizzard's native corner artwork and press states at one scale.
    local height = b:GetHeight()
    local scale = template and height>28 and height<=60 and 28/height or 1
    b:SetScale(scale)
    b:SetPoint("TOPLEFT",x/scale,-y/scale); b:SetSize(w/scale,28/scale)
    if b.SetNormalFontObject then
        b:SetNormalFontObject(scale<.85 and GameFontNormalLarge or GameFontNormal)
    end
    b:SetText(title)
    b:SetScript("OnClick",click)
    return b
end
local function parchment(panel,opacity)
    local bg = panel:CreateTexture(nil,"BACKGROUND",nil,1)
    bg:SetPoint("TOPLEFT",1,-1); bg:SetPoint("BOTTOMRIGHT",-1,1)
    bg:SetTexture("Interface\\CharacterFrame\\UI-Party-Background"); bg:SetAlpha(opacity or .38)
    local w,h = panel:GetWidth()-2,panel:GetHeight()-2
    local side = math.max(w,h)
    bg:SetTexCoord(.5-w/(2*side),.5+w/(2*side),.5-h/(2*side),.5+h/(2*side))
end
local function display(m)
    local info = m.classID and C_CreatureInfo.GetClassInfo(m.classID)
    local color = info and RAID_CLASS_COLORS[info.classFile]
    return "|c"..(color and color.colorStr or "ffced8df")..m.name:gsub("%-.*$","").."|r", info and info.className or ""
end
local function atlasAvailable(key)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(key)
end
local function fitAtlas(t,key,size)
    local info = key and atlasAvailable(key)
    if not info then return false end
    t:SetAtlas(key)
    local w,h = info.width,info.height
    local scale = size/math.max(w,h)
    t:SetSize(w*scale,h*scale)
    return true
end
local function talentArt(b)
    -- Match TalentButtonSquareTemplate without attaching its interactive scripts.
    if atlasAvailable("talents-node-square-shadow") then
        local shadow = b:CreateTexture(nil,"BACKGROUND")
        shadow:SetPoint("CENTER"); shadow:SetAtlas("talents-node-square-shadow",true)
    end
    b.icon = b:CreateTexture(nil,"BORDER")
    b.icon:SetPoint("CENTER"); b.icon:SetSize(36,36)
    b.rim = b:CreateTexture(nil,"ARTWORK")
    b.rim:SetPoint("CENTER")
    if b.rim.SetSnapToPixelGrid then b.rim:SetSnapToPixelGrid(false) end
    if b.rim.SetTexelSnappingBias then b.rim:SetTexelSnappingBias(0) end
    b.rank = b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.rank:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"THICKOUTLINE")
    b.rank:SetPoint("BOTTOMRIGHT",b.icon,"BOTTOMRIGHT",-3,2)
end
local function chatLink(link)
    local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
    if link and insert then insert(link) end
end
local function linkClick()
    if IsModifiedClick then return IsModifiedClick("CHATLINK") end
    return IsShiftKeyDown and IsShiftKeyDown()
end
-- Query just the hovered item. Never guess which green tooltip line is the enchant.
local function enchantCaption(b)
    if b.enchant<=0 then return "" end
    local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent
    if kind and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local info = C_TooltipInfo.GetHyperlink(b.link)
        for _,line in ipairs(info and info.lines or {}) do
            if line.type==kind and (not issecretvalue or not issecretvalue(line.leftText)) and line.leftText then
                return line.leftText
            end
        end
    end
    return b.title.."  /  Enchanted"
end
-- The native item tooltip counts the viewer's equipment. Reconcile only
-- this hovered tooltip with the selected snapshot, never the character sheet.
local function setBonuses(b)
    if not GameTooltip.NumLines or not A.raw then return end
    local header,total,title
    local function line(i)
        local font=_G["GameTooltipTextLeft"..i]
        local text=font and font:GetText()
        if (not issecretvalue or not issecretvalue(text)) and text then
            return font,(text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""))
        end
    end
    local lines=GameTooltip:NumLines()
    if issecretvalue and issecretvalue(lines) then return end
    for i=2,lines do
        local _,text=line(i)
        if text then
            title,total=text:match("^(.-)%s*%(%d+%s*/%s*(%d+)%)%s*$")
            if title then header=i; total=tonumber(total); break end
        end
    end
    if not header or total<2 or total>19 or header+total>lines then return end
    local names,sets={},{}
    local current
    for _,slot in ipairs(A.slots) do
        if slot.link then
            local name,_,_,_,_,_,_,_,_,_,_,_,_,_,_,setID=C_Item.GetItemInfo(slot.link)
            if not name then return end
            names[name]=true
            if slot==b then current=setID end
            if setID and setID>0 then sets[setID]=(sets[setID] or 0)+1 end
        end
    end
    local count=0
    for i=header+1,header+total do
        local _,piece=line(i)
        if not piece then return end
        if names[piece:match("^%s*(.-)%s*$")] then count=count+1 end
    end
    count=sets[current] or count
    if count==0 then return end
    local heading=line(header)
    heading:SetText(("%s (%d/%d)"):format(title,count,total))
    for i=header+1,header+total do
        local font,piece=line(i)
        local c=names[piece:match("^%s*(.-)%s*$")] and 1 or .52
        font:SetText(piece); font:SetTextColor(c,c,c)
    end
    local active=0
    for i=header+total+1,lines do
        local font,text=line(i)
        local need=text and tonumber(text:match("^%s*%((%d+)%)"))
        if need then
            font:SetText(text)
            if count>=need then active=active+1; font:SetTextColor(0,1,0)
            else font:SetTextColor(.52,.52,.52) end
        elseif text and text:match("%S") then break end
    end
    if active>0 then GameTooltip:AddLine("Active set bonuses  "..active,.3,1,.45) end
end
local function tooltip(b)
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    A.enchantCaption:SetText(enchantCaption(b))
    if b.link then
        GameTooltip:SetHyperlink(b.link)
        setBonuses(b)
        if b.points then GameTooltip:AddLine("GearScore  "..b.points,1,.84,.51) end
        GameTooltip:AddLine("Shift-click to link  /  Ctrl-click to try on",0.6,0.74,0.86)
    else
        GameTooltip:SetText(b.title)
        GameTooltip:AddLine(A.raw and "Empty slot" or "No equipment report",0.65,0.72,0.8)
    end
    GameTooltip:Show()
end
local paired = {[11]="Finger0",[12]="Finger1",[13]="Trinket0",[14]="Trinket1"}
local function fitBronzeRim(rim,iconSize)
    if not fitAtlas(rim,"UI-Character-Info-GearSlot",iconSize*48/36) then
        local size = iconSize*68/36
        rim:SetTexture("Interface\\Buttons\\UI-Quickslot2"); rim:SetSize(size,size)
    end
end
local function makeSlot(p,index,id)
    local iconSize = 36
    local x = index <= 8 and 10 or index <= 16 and 406 or 162 + (index-17)*46
    local y = 5 + (index <= 16 and (index-1)%8 or 7)*44
    local b = CreateFrame("Button",nil,p)
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(42,42)
    -- The native slot has an opaque center. Draw it first, then inset the
    -- icon and its effects so they leave the bronze perimeter exposed.
    b.icon = b:CreateTexture(nil,"ARTWORK",nil,0); b.icon:SetPoint("CENTER"); b.icon:SetSize(iconSize,iconSize)
    local rim = b:CreateTexture(nil,"ARTWORK",nil,-1); rim:SetPoint("CENTER")
    b.rim = rim
    fitBronzeRim(rim,iconSize)
    -- Blizzard's item quality overlay is separate from the bronze slot.
    -- Keep it above both the inner glow and the hover highlight.
    b.qualityBorder = b:CreateTexture(nil,"ARTWORK",nil,3)
    b.qualityBorder:SetAllPoints(b.icon)
    b.qualityBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
    b.qualityBorder:Hide()
    b.edges = {}
    for _,side in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local edge = b:CreateTexture(nil,"ARTWORK",nil,1)
        edge:SetPoint(side,b.icon,side)
        local vertical = side=="LEFT" or side=="RIGHT"
        edge:SetSize(vertical and 5 or iconSize,vertical and iconSize or 5)
        edge:SetTexture("Interface\\Buttons\\WHITE8X8")
        edge:SetBlendMode("ADD")
        b.edges[side] = edge
    end
    b.title = slots[id]:gsub("(%l)(%u)","%1 %2")
    local _, _, empty = pcall(GetInventorySlotInfo,(paired[id] or slots[id]).."Slot")
    b.empty = empty or "Interface\\PaperDoll\\UI-PaperDoll-Slot-"..slots[id]
    b.scoreText = b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.scoreText:SetPoint("CENTER",b.icon,"CENTER",0,0)
    b.scoreText:SetSize(b.icon:GetSize())
    b.scoreText:SetJustifyH("CENTER"); b.scoreText:SetJustifyV("MIDDLE")
    b.scoreText:SetWordWrap(false)
    b.scoreText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"OUTLINE")
    b.scoreText:SetShadowOffset(0,0)
    b.enchantLine = b:CreateTexture(nil,"OVERLAY")
    b.enchantLine:SetPoint("TOPRIGHT",-4,-4); b.enchantLine:SetSize(7,3)
    b.enchantLine:SetColorTexture(.38,1,.65,1)
    local hover = b:CreateTexture(nil,"ARTWORK",nil,2)
    hover:SetAllPoints(b.icon); hover:SetColorTexture(1,.93,.74,.12); hover:Hide()
    b:SetScript("OnEnter",function(self) hover:Show(); tooltip(self) end)
    b:SetScript("OnLeave",function() hover:Hide(); A.enchantCaption:SetText(""); GameTooltip:Hide() end)
    b:SetScript("OnHide",function() hover:Hide() end)
    b:SetScript("OnClick",function(self)
        if not self.link then return end
        if linkClick() then
            local _,link = C_Item.GetItemInfo(self.link)
            chatLink(link)
        elseif IsControlKeyDown() and DressUpItemLink then DressUpItemLink(self.link) end
    end)
    return b
end
local function readGear(b, item)
    b.link, b.enchant = nil, 0
    b.level, b.quality, b.twoHand = nil,nil,nil
    if item then
        local id = item[1]
        b.enchant = item[2]
        b.link = ("item:%d:%d:::::%d"):format(id,item[2],item[3])
        local _, _, quality, level, _, _, _, _, loc = C_Item.GetItemInfo(id)
        b.quality, b.level, b.twoHand = quality, level, loc=="INVTYPE_2HWEAPON"
        if level and C_Item.GetDetailedItemLevelInfo then
            local ok, effective = pcall(C_Item.GetDetailedItemLevelInfo,b.link)
            if ok and type(effective)=="number" and effective>0 then b.level=effective end
        end
    end
end
local function drawSlot(b, item)
    readGear(b,item)
    local icon, color
    if item then
        local id,quality = item[1],b.quality
        icon = C_Item.GetItemIconByID(id)
        if quality then
            if ColorManager and ColorManager.GetColorDataForBagItemQuality then
                color = ColorManager.GetColorDataForBagItemQuality(quality)
            elseif quality>=2 then
                color = ITEM_QUALITY_COLORS[quality]
            end
        end
        if not quality and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    end
    b.icon:SetTexture(item and (icon or "Interface\\Icons\\INV_Misc_QuestionMark") or b.empty)
    b.icon:SetAlpha(item and 1 or 0.45)
    b.enchantLine:SetShown(b.enchant > 0)
    b.qualityBorder:SetShown(color~=nil)
    if color then b.qualityBorder:SetVertexColor(color.r,color.g,color.b) end
    local glow = color and b.quality>=2 and b.edges.TOP.SetGradient and CreateColor
    local outer = glow and CreateColor(color.r,color.g,color.b,.32)
    local inner = glow and CreateColor(color.r,color.g,color.b,0)
    for side,edge in pairs(b.edges) do
        edge:SetShown(not not glow)
        if glow then
            local reverse = side=="TOP" or side=="RIGHT"
            edge:SetGradient((side=="LEFT" or side=="RIGHT") and "HORIZONTAL" or "VERTICAL",
                reverse and inner or outer,reverse and outer or inner)
        end
    end
end
-- GearScoreLite compatibility for offline snapshots. Slot weights follow
-- the order of inventory slots, with a separate two-handed adjustment.
local weight = {1,.5625,.75,0,1,.75,1,.75,.5625,.75,.5625,.5625,.5625,.5625,.5625,1,1,.3164,0}
local function points(slot, quality, level, twoHand)
    local scale = 1
    if quality <= 1 then scale,quality = .005,2
    elseif quality == 5 or quality == 6 then scale,quality = 1.3,4
    elseif quality == 7 then quality = 3 end
    local offset, divisor
    if quality == 4 then
        if level < 100 then offset,divisor = .25,1.6275
        elseif level < 168 then offset,divisor = 26,1.2
        else offset,divisor = 91.45,.65 end
    elseif quality == 3 then
        if level < 148 then offset,divisor = .75,1.8 else offset,divisor = 81.375,.8125 end
    elseif quality == 2 then
        if level < 138 then offset,divisor = 8,2 else offset,divisor = 73,1 end
    else return 0 end
    return math.max(0,math.floor((level-offset)/divisor*1.8618*scale*(twoHand and 2 or weight[slot])))
end
-- Compare slots on a common scale so a ring isn't penalized for its weight.
local function scoreColor(n)
    if n >= 1200 then return 1,.55,.13 end
    if n >= 900 then return .84,.52,1 end
    if n >= 700 then return .35,.74,1 end
    if n >= 500 then return .38,1,.34 end
    if n >= 300 then return 1,1,1 end
    return .72,.72,.72
end
local function gearScore(gear,classID)
    local total, levels, count = 0,0,0
    local loading = false
    local both = gear[16].link and gear[17].link and (gear[16].twoHand or gear[17].twoHand)
    for i,b in ipairs(gear) do
        b.points = nil
        if b.link and weight[i] > 0 and (not b.level or not b.quality) then
            loading = true
        elseif b.link and weight[i] > 0 then
            local value = points(i,b.quality,b.level,b.twoHand)
            if i == 16 or i == 17 then value = value * (both and .5 or 1) * (classID == 3 and .3164 or 1)
            elseif i == 18 and classID == 3 then value = value * 5.3224 end
            total, levels, count = total+value, levels+b.level, count+1
            b.points = math.floor(value)
        end
    end
    return total, levels, count, loading
end
function A:UpdateScore()
    local total, levels, count, loading = gearScore(self.slots,self.classID)
    for _,b in ipairs(self.slots) do
        if b.points then b.scoreText:SetTextColor(scoreColor(points(1,b.quality,b.level,false)*12)) end
        b.scoreText:SetText(b.points and tostring(b.points) or "")
    end
    self.score:SetTextColor(scoreColor(loading and 0 or total))
    self.score:SetText(loading and "Loading..." or count > 0 and ("GS  %d"):format(math.floor(total)) or "GS  --")
    self.level:SetText(not loading and count > 0 and ("iLVL  %.1f"):format(levels/count) or "iLVL  --")
end
local treeArt = {
    [1]={"WarriorArms","WarriorFury","WarriorProtection"},
    [2]={"PaladinHoly","PaladinProtection","PaladinCombat"},
    [3]={"HunterBeastMastery","HunterMarksmanship","HunterSurvival"},
    [4]={"RogueAssassination","RogueCombat","RogueSubtlety"},
    [5]={"PriestDiscipline","PriestHoly","PriestShadow"},
    [7]={"ShamanElementalCombat","ShamanEnhancement","ShamanRestoration"},
    [8]={"MageArcane","MageFire","MageFrost"},
    [9]={"WarlockCurses","WarlockSummoning","WarlockDestruction"},
    [11]={"DruidBalance","DruidFeralCombat","DruidRestoration"},
}
-- The wider paperdoll fits entirely within the upper two talent tiles.
-- Crop vertically at one uniform scale, avoiding the dark lower tile edges.
local function dollBackground(p)
    local w,h=p:GetWidth()-2,p:GetHeight()-2
    local scale=w/301
    local inset=(256-h/scale)/2/256
    local left=p:CreateTexture(nil,"BACKGROUND",nil,2)
    local right=p:CreateTexture(nil,"BACKGROUND",nil,2)
    left:SetPoint("TOPLEFT",1,-1)
    left:SetSize(256*scale,h)
    right:SetPoint("TOPLEFT",left,"TOPRIGHT",0,0)
    right:SetSize(w-256*scale,h)
    left:SetTexCoord(0,1,inset,1-inset)
    right:SetTexCoord(0,45/64,inset,1-inset)
    left:SetAlpha(.30); right:SetAlpha(.30)
    return function(file)
        local path=file and ("Interface\\TalentFrame\\"..file)
        left:SetTexture(path and path.."-TopLeft")
        right:SetTexture(path and path.."-TopRight")
    end
end
local function treeBackground(p,x,y,w,h,alpha)
    local pieces = {}
    -- The four tiles have padding beyond the 301 x 330 image. Always
    -- show its full height, cropping only the sides on narrow tree cards.
    local scale = h/330
    local ox = (w-301*scale)/2
    for i,part in ipairs({"TopLeft","TopRight","BottomLeft","BottomRight"}) do
        local right, bottom = i%2==0,i>2
        local tx = ox+(right and 256*scale or 0)
        local tw = (right and 64 or 256)*scale
        local l,r = math.max(0,tx),math.min(w,ox+(right and 301 or 256)*scale)
        local u,d = bottom and 256*scale or 0,bottom and h or 256*scale
        if r>l then
            local t = p:CreateTexture(nil,"BACKGROUND",nil,2)
            t:SetPoint("TOPLEFT",x+l,-y-u); t:SetSize(r-l,d-u)
            t:SetTexCoord((l-tx)/tw,(r-tx)/tw,0,bottom and 74/128 or 1)
            t:SetAlpha(alpha); pieces[part]=t
        end
    end
    return function(file)
        for part,t in pairs(pieces) do
            t:SetTexture(file and ("Interface\\TalentFrame\\"..file.."-"..part) or nil)
        end
    end
end
local function actionIcon(p,x,texture,title,fn,sound)
    local b = CreateFrame("Button",nil,p)
    b:SetPoint("TOPLEFT",x,-315); b:SetSize(38,38)
    local atlas = texture and "UI-HUD-MicroMenu-Store-Up" or "UI-HUD-MicroMenu-SpecTalents-Up"
    if texture and not atlasAvailable(atlas) and StoreMicroButton and StoreMicroButton.GetNormalTexture then
        local normal = StoreMicroButton:GetNormalTexture()
        atlas = normal and normal:GetAtlas()
    end
    local function art(layer)
        local t = b:CreateTexture(nil,layer); t:SetPoint("CENTER")
        -- Micro menu artwork includes transparent space around the glyph.
        if not fitAtlas(t,atlas,50) then
            t:SetTexture(texture or "Interface\\Icons\\Ability_Marksmanship")
            t:SetSize(34,34)
        end
        return t
    end
    b.icon = art("ARTWORK")
    local glow = art("HIGHLIGHT")
    glow:SetBlendMode("ADD"); glow:SetAlpha(.4)
    local function press(y)
        b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER",0,y)
        glow:ClearAllPoints(); glow:SetPoint("CENTER",0,y)
    end
    b:SetScript("OnMouseDown",function() press(-2) end)
    b:SetScript("OnMouseUp",function() press(0) end)
    b:SetScript("OnHide",function() press(0) end)
    b:SetScript("OnEnter",function()
        GameTooltip:SetOwner(b,"ANCHOR_TOP"); GameTooltip:SetText(title); GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() press(0); GameTooltip:Hide() end)
    b:SetScript("OnClick",function() GameTooltip:Hide(); PlaySound(sound or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); fn() end)
    return b
end
local function drawArrows(g,edges)
    local buttons = {}
    for _,button in ipairs(g) do
        if button.node and button.node.cell then buttons[button.node.cell]=button end
    end
    local count=0
    for j=1,#edges,2 do
        local a,b=A.EdgeCells(edges,j)
        local from,to=buttons[a],buttons[b]
        if from and to then
            local color=from.node.rank==from.node.max and "yellow" or "gray"
            local lineAtlas,headAtlas="talents-arrow-line-"..color,"talents-arrow-head-"..color
            if atlasAvailable(lineAtlas) and atlasAvailable(headAtlas) then
                count=count+1
                local arrow=g.arrows[count]
                if not arrow then
                    arrow={line=g.panel:CreateLine(nil,"ARTWORK"),head=g.panel:CreateTexture(nil,"OVERLAY")}
                    arrow.line:SetThickness(6)
                    g.arrows[count]=arrow
                end
                -- Grid coordinates work before the new buttons have rendered.
                -- The head points down at zero rotation and sits just outside the target.
                local dx,dy=(a%4-b%4)*53,(math.floor(b/4)-math.floor(a/4))*46
                local scale=23/math.max(math.abs(dx),math.abs(dy))
                local x,y=dx*scale,dy*scale
                arrow.line:SetAtlas(lineAtlas,false)
                arrow.line:SetStartPoint("CENTER",from)
                arrow.line:SetEndPoint("CENTER",to,x,y)
                arrow.head:SetAtlas(headAtlas,true)
                arrow.head:ClearAllPoints()
                arrow.head:SetPoint("CENTER",to,"CENTER",x,y)
                arrow.head:SetRotation(math.atan2(dy,dx)-math.pi/2)
                arrow.line:Show(); arrow.head:Show()
            end
        end
    end
    for j=count+1,#g.arrows do
        g.arrows[j].line:Hide(); g.arrows[j].head:Hide()
    end
end
local function talentTip(b)
    if not b.node then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(b.node.spell) end
    GameTooltip:AddLine("Reported rank "..b.node.rank..(b.node.max and " / "..b.node.max or ""),1,.83,.44)
    GameTooltip:AddLine("Shift-click to link",.6,.74,.86)
    GameTooltip:Show()
end
function A:CreateTalents()
    local panel = CreateFrame("Frame",nil,self.canvas)
    self.talentPanel = panel; panel:Hide(); panel:SetAllPoints()
    self.talentTitle = label(panel,8,9,272,"GameFontNormalLarge")
    self.activeBuild = label(panel,280,11,160,"GameFontNormal","CENTER")
    self.talentPoints = label(panel,441,12,153,nil,"RIGHT")
    self.talentBack = button(panel,610,6,104,"<  Armory",function() self:CloseTalents() end)
    self.trees = {}
    for i=1,3 do
        local card = box(panel,5+(i-1)*239,42,232,361)
        local g = {panel=card,arrows={},background=treeBackground(card,1,33,230,327,.55)}
        local stripe = card:CreateTexture(nil,"BORDER")
        stripe:SetPoint("TOPLEFT",1,-32); stripe:SetSize(230,1); stripe:SetColorTexture(.77,.57,.23,.7)
        g.title = label(card,38,9,150,"GameFontHighlight")
        g.points = label(card,191,8,29,"GameFontNormal","RIGHT")
        g.icon = card:CreateTexture(nil,"ARTWORK"); g.icon:SetSize(24,24); g.icon:SetPoint("TOPLEFT",7,-4)
        self.trees[i]=g
    end
    panel:SetScript("OnHide",function()
        for _,g in ipairs(self.trees) do
            g.background(nil)
            drawArrows(g,"")
            for _,b in ipairs(g) do b.node=nil; b.icon:SetTexture(nil); b:Hide() end
        end
    end)
end
function A:DrawTalents()
    if not self.talentPanel or not self.talentPanel:IsShown() then return end
    local build = self.DecodeTalents(self.talents)
    local names,art = addon.Model.specs[self.classID],treeArt[self.classID]
    self.talentTitle:SetText(self.name:GetText())
    self.activeBuild:SetText(build and "|cff78ed71Active build|r" or "No talent report yet")
    self.talentPoints:SetText(build and ("%d / %d / %d"):format(build[1].points,build[2].points,build[3].points) or "")
    for i,g in ipairs(self.trees) do
        local learned = build and build[i]
        local tree = self.TreeFor(self.classID,i,learned)
        g.background(art and art[i])
        g.title:SetText(names and names[i] or "Tree "..i)
        g.points:SetText(learned and learned.points or "-")
        g.icon:SetTexture(addon.Model.SpecIcon(self.classID,i))
        for j=1,math.max(#g,tree and #tree or 0) do
            local node = tree and tree[j]
            local b = g[j]
            if not b then
                b = CreateFrame("Button",nil,g.panel)
                b:SetSize(40,40)
                talentArt(b)
                b:SetScript("OnClick",function(self)
                    local get = C_Spell and C_Spell.GetSpellLink or GetSpellLink
                    if self.node and linkClick() and get then chatLink(get(self.node.spell)) end
                end)
                b:SetScript("OnEnter",talentTip); b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                g[j] = b
            end
            b.node = node; b:SetShown(node ~= nil)
            if node then
                local cell = node.cell or j-1
                b:ClearAllPoints(); b:SetPoint("TOPLEFT",16+(cell%4)*53,-40-math.floor(cell/4)*46)
                b.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture(node.spell) or 134400)
                if b.icon.SetDesaturated then b.icon:SetDesaturated(node.rank==0) end
                local state = node.rank==0 and "gray" or not node.max and "gray"
                    or node.rank==node.max and "yellow" or "green"
                local atlas = "talents-node-square-"..state
                if atlasAvailable(atlas) then
                    b.rim:SetAtlas(atlas,true)
                else
                    b.rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
                    b.rim:SetSize(64,64)
                end
                if state=="yellow" then b.rank:SetTextColor(1,.86,.06)
                elseif state=="green" then b.rank:SetTextColor(.18,1,.22)
                else b.rank:SetTextColor(.9,.9,.9) end
                b.rank:SetText(node.rank>0 and tostring(node.rank) or "")
                local brightness = node.rank==0 and .53 or 1
                b.icon:SetVertexColor(brightness,brightness,brightness)
            end
        end
        drawArrows(g,self.TreeEdges(self.classID,i))
    end
end
function A:OpenTalents()
    if not self.talentPanel then self:CreateTalents() end
    self:Dismiss(); self.logBox:Hide(); self.details:Hide()
    self.statisticsButton:Hide(); self.title:Hide()
    self.talentPanel:Show(); self:DrawTalents()
    local m = C.byGuid and C.byGuid[self.selected]
    local catalog = C.db and C.db.armoryTrees and C.db.armoryTrees[self.classID]
    if m and m.online and (not self.talents or not catalog or not (catalog[1] and catalog[2] and catalog[3])) then self.Request(m) end
end
function A:CloseTalents()
    if not self.talentPanel or not self.talentPanel:IsShown() then return end
    self.talentPanel:Hide(); GameTooltip:Hide()
    self.title:Show(); self.statisticsButton:Show(); self.details:Show()
end
local rules = {"normal","pvp","roleplay","roleplay-pvp"}
local ruleLabels = {"Normal","PvP","RP","RP-PvP"}
function A.LogURL(name,region,rule)
    local short = name:gsub("%-.*$",""):lower():gsub("%s+"," ")
    local encoded = short:gsub("[^%w._~-]",function(c) return ("%%%02X"):format(c:byte()) end)
    return "https://forever.warcraftlogs.com/character/"..region.."/"..rule.."/"..encoded
end
function A:ShowLogs()
    local member = C.byGuid and C.byGuid[self.selected]
    if not member then return end
    self:Dismiss()
    self.region = self.region or (GetCurrentRegion and GetCurrentRegion()==1 and "us" or "eu")
    self.rule = self.rule or (self.region == "eu" and 2 or 1)
    self.regionButton:SetText("Region: "..self.region:upper())
    self.ruleButton:SetText("Realm: "..ruleLabels[self.rule])
    self.logBox:Show()
    self.url:SetText(self.LogURL(member.name,self.region,rules[self.rule]))
    self.url:SetFocus(); self.url:SetCursorPosition(0); self.url:HighlightText()
end
local function professionBadge(doll,x)
    local b = CreateFrame("Button",nil,doll)
    b:SetPoint("TOPLEFT",x, -315); b:SetSize(38,38)
    b.rim=b:CreateTexture(nil,"ARTWORK",nil,-1)
    b.rim:SetPoint("CENTER")
    fitBronzeRim(b.rim,32)
    b.icon = b:CreateTexture(nil,"ARTWORK",nil,0)
    b.icon:SetPoint("CENTER"); b.icon:SetSize(32,32)
    b.icon:SetTexCoord(.04,.96,.04,.96)
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.title)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end
local function setProfession(b,record,index)
    local p = record and addon.Model.professionByID[record[index]]
    b:SetShown(p ~= nil)
    if p then
        local skill = record[index+1] or 0
        b.title = p.name..(skill > 0 and "  "..skill or "")
        b.icon:SetTexture(p.icon)
    end
end
local statHelp={
    [1]="Increases attack power for many melee classes.",
    [2]="Affects dodge, physical critical strikes and armor.",
    [3]="Increases maximum health.",
    [4]="Increases maximum mana and spell critical strike chance.",
    [5]="Helps restore health and mana while resting.",
    [6]="Increases melee weapon damage and the damage of many abilities.",
    [7]="Reduces the chance that melee attacks miss. The raid target for special attacks is 8%.",
    [8]="Chance for a melee attack to critically strike.",
    [9]="Increases ranged weapon damage.",
    [10]="Chance for a ranged attack to critically strike.",
    [11]="Reduces the chance that offensive spells miss.",
    [12]="Increases healing done. The bonus varies by spell.",
    [13]="Maximum health when the player shared this report.",
    [14]="Reduces physical damage taken.",
    [15]="Reduces the chance of being hit or critically hit. The Defense target against level 63 bosses is 440.",
    [16]="Chance to avoid a melee attack by dodging.",
    [17]="Chance to deflect a melee attack by parrying.",
    [18]="Chance to block part of an incoming attack with a shield.",
    [19]="Chance for a spell to critically strike, by school.",
    [20]="Bonus spell damage by school. The bonus varies by spell.",
    [31]="Reduces the chance that enemies dodge or parry melee attacks.",
    [32]="Increases melee attack speed.",
    [33]="Maximum mana when the player shared this report.",
    [34]="Mana restored every five seconds in combat.",
    [35]="Mana restored every five seconds out of combat.",
    [36]="Reduces the cast time of spells affected by haste.",
    [37]="Reduces the target's resistance to your spells.",
    [38]="Reduces the chance that ranged attacks miss.",
}
local spellMinimum,spellAdvisory,spellTarget=12,15,17
local function warningColor(i)
    local w=A.warning
    if i==11 and w.spell and w.spell>=spellMinimum then return 1,.72,.15 end
    if (i==7 and w.hit) or (i==15 and w.defense) or (i==11 and w.spell) then return 1,.27,.27 end
end
local function statEnter(row)
    local i=row.stat
    GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
    if not i then
        GameTooltip:SetText("Equipment")
        GameTooltip:AddLine("GearScore estimates the strength of equipped items. iLVL is their average item level.",1,1,1,true)
    else
        local value=A.values[i]:GetText()
        GameTooltip:SetText(row.title)
        local r,g,b=warningColor(i)
        GameTooltip:AddLine(value=="--" and "Not reported" or value,r or 1,g or 1,b or 1)
        GameTooltip:AddLine(statHelp[i],.92,.87,.75,true)
        if i==19 or i==20 then
            local data=A.raw and A.Decode(A.raw)
            if data then
                for k,school in ipairs(A.schools) do
                    local v=data.stats[i+2*(k-1)]
                    GameTooltip:AddDoubleLine(school,v and (i==19 and ("%.2f%%"):format(v) or tostring(v)) or "--")
                end
            end
        end
    end
    GameTooltip:Show()
end
local function statLeave(row)
    if not GameTooltip.IsOwned or GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end
local function statHover(row,i,title)
    row.stat,row.title=i,title
    row:EnableMouse(true)
    row:SetScript("OnEnter",statEnter)
    row:SetScript("OnLeave",statLeave)
    row:SetScript("OnHide",statLeave)
end
local function relevant(title,id,spec)
    if title=="Equipment" or title=="Attributes" or title=="Defense" or not id then return true end
    if title=="Melee" then
        return id==1 or id==4 or (id==2 and spec~=1) or ((id==7 or id==11) and (not spec or spec==2))
    elseif title=="Ranged" then return id==3
    elseif title=="Mana" then return id~=1 and id~=4
    elseif title=="Healing" then
        return (id==2 and (not spec or spec==1)) or (id==5 and spec~=3)
            or ((id==7 or id==11) and (not spec or spec==3))
    end
    return id==5 or id==8 or id==9 or id==2 or id==7 or (id==11 and spec~=2)
end
local function statText(data,i,pct)
    local low,high
    for k=i,((i==19 or i==20) and i+10 or i),2 do
        local v = data and data[k]
        if v then low=math.min(low or v,v); high=math.max(high or v,v) end
    end
    if not low then return "--" end
    if low~=high then
        return (pct and "%.1f-%.1f%%" or "%d-%d"):format(low,high),high
    end
    return pct and ("%.2f%%"):format(low) or tostring(low),low
end
function A.TalentSpec(guid)
    local raw = C.db and C.db.armoryTalents and C.db.armoryTalents[guid]
    local build = raw and A.DecodeTalents(raw)
    if build then
        local best,chosen = 0,nil
        for i,tree in ipairs(build) do
            if tree.points>best then best,chosen=tree.points,i
            elseif tree.points==best then chosen=nil end
        end
        if chosen then return chosen end
    end
end
local function memberSpec(m)
    if not m or not C.db or not addon.Model.specs[m.classID] then return end
    local active = A.TalentSpec(m.guid)
    if active then return active end
    local p = C.db.profiles[m.name]
    if p and p[1]==m.classID and p[2]>0 then return p[2] end
    local class,planned = C:SpecFor(m.name)
    if class==m.classID and planned>0 then return planned end
end
local function classPortrait(texture,classID)
    local info = classID and C_CreatureInfo.GetClassInfo(classID)
    local class = info and info.classFile
    -- Prefer the largest square class art available on this client. Never
    -- enlarge a 64px icon to fill the player portrait's 86px footprint.
    local best,size = nil,64
    if class then
        for _,prefix in ipairs({"classicon-","groupfinder-icon-class-"}) do
            local key = prefix..class:lower()
            local atlas = atlasAvailable(key)
            if atlas and atlas.width and atlas.width==atlas.height and atlas.width>=size then
                best,size = key,atlas.width
            end
        end
    end
    size = math.min(86,size)
    texture:SetSize(size,size)
    if best then
        texture:SetAtlas(best)
    elseif not class or not texture:SetTexture("Interface\\Icons\\ClassIcon_"..class,"CLAMP","CLAMP","TRILINEAR") then
        local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        texture:SetTexture(coords and "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes" or 134400)
        if coords then texture:SetTexCoord(unpack(coords)) end
    end
end
local function rankingRole(m,spec)
    local role = C:RoleFor(m.name)
    if role==0 and not C.db.roles[m.guid] then
        local profile = C.db.profiles[m.name]
        if profile and profile[1]==m.classID then role=profile[3] end
        if role==0 then role=addon.Model.DefaultRole(m.classID,spec) end
    end
    return role==4 and 3 or role
end

local function showWarnings(b)
    local tip=b.tip
    local n=0
    local function row(name,current,target,detail,amber)
        n=n+1
        local line=tip[n]
        local color=amber and "|cffffb826" or "|cffff5555"
        local value=name=="Defense" and tostring(current) or ("%.2f%%"):format(current)
        local goal=name=="Defense" and tostring(target) or target.."%"
        line.name:SetText(name)
        line.value:SetText(color..value.."|r / "..goal)
        line.detail:SetText(color..detail)
        line.fill:SetWidth(math.max(1,math.min(260,260*current/target)))
        line.fill:SetColorTexture(1,amber and .72 or .28,amber and .15 or .25,1)
        line.fill:SetShown(current>0)
    end
    if b.hit then
        row("Melee Hit",b.hit,8,
            ("+%.2f%%|r needed to cap special attacks"):format(8-b.hit))
    end
    if b.defense then
        row("Defense",b.defense,440,
            ("+%d|r needed for crit immunity"):format(440-b.defense))
    end
    if b.spell then
        local low=b.spell<spellMinimum
        local target=low and spellMinimum or spellTarget
        row("Spell Hit",b.spell,target,
            ("+%.2f%%|r to reach the %s"):format(target-b.spell,low and "minimum" or "raid cap"),not low)
    end
    tip[2]:SetShown(n==2)
    tip:SetHeight(44+66*n)
    tip:Show()
end
local function updateWarnings(b,m,spec,stats)
    b.hit,b.defense,b.spell=nil,nil,nil
    if stats and m.level==60 then
        local role,id=rankingRole(m,spec),m.classID
        local melee=role==1 or (role~=2 and (id==1 or id==4 or
            (id==2 and (spec==3 or (role==3 and not spec))) or
            ((id==7 or id==11) and spec==2)))
        if melee and stats[7] and stats[7]<8 then b.hit=stats[7] end
        if role==1 and stats[15] and stats[15]<440 then b.defense=stats[15] end
        local caster=role~=1 and role~=2 and (id==8 or id==9 or (id==5 and spec==3)
            or ((id==7 or id==11) and spec==1))
        if caster and stats[11] and stats[11]<=spellAdvisory then b.spell=stats[11] end
    end
    b:SetShown(b.hit~=nil or b.defense~=nil or b.spell~=nil)
    if not b:IsShown() then b.tip:Hide()
    elseif b.tip:IsShown() then showWarnings(b) end
end
function A:ShowMember(m, reload)
    self.hub:Hide(); self.doll:Show(); self.sheet:Show()
    self.home:SetText("Rankings")
    self.home:SetEnabled(true)
    local raw = m and C.db and C.db.armory and C.db.armory[m.guid]
    local talents = m and C.db and C.db.armoryTalents and C.db.armoryTalents[m.guid]
    local switched = self.selected ~= (m and m.guid)
    local spec = memberSpec(m)
    local changed = self.raw ~= raw or switched or self.talents ~= talents or self.statSpec~=spec or self.classID~=(m and m.classID)
    self.talents, self.classID = talents, m and m.classID
    self.selected, self.raw = m and m.guid, raw
    local own = m and m.guid == (C.me and C.me.guid or C.displayGuid)
    local name, class = "", ""
    if m then name, class = display(m) end
    self.name:SetText(m and name or "No matching member")
    local specName = spec and addon.Model.specs[m.classID][spec]
    local icon = spec and addon.Model.SpecIcon(m.classID,spec)
    self.specFrame:SetShown(icon ~= nil)
    if icon then self.specBadge:SetTexture(icon) end
    self.info:SetText(m and ("Level %s %s%s"):format(m.level or "?",specName and specName.." " or "",class) or "")
    self.status:SetText(m and (m.online and "|cff66e799Online|r" or "|cffaaaaaaOffline|r") or "")
    self.linkButton:SetEnabled(m ~= nil)
    local prof = m and C.db and C.db.professions and C.db.professions[m.guid]
    local first,second = addon.Model.ProfessionOrder(prof)
    setProfession(self.profLeft,prof,first)
    setProfession(self.profRight,prof,second)
    local r = raw and self.Decode(raw)
    local oldHit,oldDefense,oldSpell=self.warning.hit,self.warning.defense,self.warning.spell
    updateWarnings(self.warning,m,spec,r and r.stats)
    changed=changed or oldHit~=self.warning.hit or oldDefense~=self.warning.defense or oldSpell~=self.warning.spell
    self.stamp:SetText(r and ("Reported  "..date("%d %b %Y   %H:%M",r.time)) or "No snapshot")
    self.logs:SetEnabled(m ~= nil)
    if not changed and not reload then return end
    self.enchantCaption:SetText("")
    self.logBox:Hide()
    self:DrawTalents()
    local art = treeArt[self.classID]
    self.statSpec = spec
    for _,section in ipairs(self.sections) do
        section.muted = not relevant(section.title,self.classID,spec)
    end
    self.layoutStats(switched)
    self.dollArt(art and (art[spec] or art[1]))
    self.portrait:SetTexCoord(0,1,0,1)
    if own and SetPortraitTexture then
        self.classRim:Hide()
        self.portrait:SetSize(86,86)
        SetPortraitTexture(self.portrait,"player")
    else
        classPortrait(self.portrait,self.classID)
        fitBronzeRim(self.classRim,self.portrait:GetWidth())
        self.classRim:SetShown(m ~= nil)
    end
    for i,b in ipairs(self.slots) do drawSlot(b,r and r.gear[i]) end
    for i,t in pairs(self.values) do
        local text,value = statText(r and r.stats,i,self.stats[i].pct)
        t:SetText(text)
        local red,green,blue=warningColor(i)
        if not value then t:SetTextColor(.58,.55,.49)
        elseif red then t:SetTextColor(red,green,blue)
        elseif value>0 and i~=13 and i~=14 then t:SetTextColor(0,.92,0)
        else t:SetTextColor(1,1,1) end
    end
    self:UpdateScore()
end
local function suggestionIcon(icon, m, spec)
    spec = spec or memberSpec(m)
    local texture = addon.Model.SpecIcon(m.classID,spec)
    local info = not texture and m.classID and C_CreatureInfo.GetClassInfo(m.classID)
    local coords = info and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info.classFile]
    icon:SetTexture(texture or (coords and "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes") or "Interface\\Icons\\INV_Misc_QuestionMark")
    if coords then icon:SetTexCoord(unpack(coords)) else icon:SetTexCoord(0.06,0.94,0.06,0.94) end
end
function A:Dismiss(keepFocus)
    self.dropdown:Hide()
    self.results, self.highlight = nil, nil
    for _,b in ipairs(self.rows) do b.member = nil end
    if not keepFocus then self.search:ClearFocus() end
end
function A:Suggest(reset,preferred)
    if not self.active or addon.Statistics.active then return end
    if not reset and self.results then preferred = self.results[self.highlight] end
    local results, rest = {}, {}
    local query = self.search:GetText():lower():match("^%s*(.-)%s*$")
    if query == "" then self:Dismiss(true); return end
    for _,m in ipairs(C.ordered) do
        local name = m.name:gsub("%-.*$",""):lower()
        local pos = name:find(query,1,true)
        if name == query then table.insert(results,1,m)
        elseif pos == 1 then results[#results+1] = m
        elseif pos then rest[#rest+1] = m end
    end
    for _,m in ipairs(rest) do results[#results+1] = m end
    self.results, self.highlight = results, 1
    if reset then self.offset = 0 end
    if preferred then
        for i,m in ipairs(results) do
            if m.guid==preferred.guid then self.highlight=i; break end
        end
    end
    self:MoveSuggestion(0)
    self.dropdown:Show()
end
function A:MoveSuggestion(delta)
    if not self.results then return end
    local n = #self.results
    if n>0 then
        self.highlight = (self.highlight-1+delta)%n+1
        self.offset = math.max(self.highlight-#self.rows,math.min(self.offset,self.highlight-1))
    end
    self:Scroll(0)
end
local function rankOrder(a,b)
    if a.score~=b.score then return a.score>b.score end
    return a.member.name<b.member.name
end
function A:CreateHub(parent)
    local hub = CreateFrame("Frame",nil,parent)
    hub:SetPoint("TOPLEFT",5,-45); hub:SetSize(710,359)
    self.hub, self.cards = hub, {}
    local badges = {"roleicon-tiny-tank","roleicon-tiny-healer","roleicon-tiny-dps"}
    local medals = {{1,.8,.2},{.86,.89,.95},{.87,.57,.33}}
    for role,title in ipairs({"Tanks","Healers","DPS"}) do
        local card = box(hub,(role-1)*240,0,230,359)
        self.cards[role] = card
        card:SetBackdropColor(.035,.024,.016,1)
        card:SetBackdropBorderColor(.46,.345,.17,1)
        parchment(card,.55)
        local band = card:CreateTexture(nil,"BORDER")
        band:SetPoint("TOPLEFT",3,-4); band:SetSize(224,29)
        band:SetAtlas("common-button-list-collapseExpand")
        local badge = card:CreateTexture(nil,"ARTWORK")
        badge:SetSize(20,20); badge:SetPoint("TOPLEFT",13,-8)
        badge:SetAtlas(badges[role])
        label(card,39,11,108,"GameFontNormal"):SetText(title)
        local top = label(card,147,12,66,nil,"RIGHT")
        top:SetText("Top 10"); top:SetTextColor(.94,.8,.55)
        local rule = card:CreateTexture(nil,"BORDER")
        rule:SetPoint("TOPLEFT",7,-56); rule:SetSize(216,1)
        rule:SetColorTexture(.9,.68,.32,.35)
        for _,col in ipairs({{"#",4,24,"CENTER"},{"Guild Member",31,117,"LEFT"},{"GearScore",149,71,"RIGHT"}}) do
            local heading = label(card,col[2],39,col[3],nil,col[4])
            heading:SetText(col[1]); heading:SetTextColor(.82,.74,.6)
        end
        card.watermark = card:CreateTexture(nil,"ARTWORK")
        card.watermark:SetSize(32,32); card.watermark:SetPoint("TOP",0,-170)
        card.watermark:SetAtlas(badges[role]); card.watermark:SetDesaturated(true)
        card.watermark:SetAlpha(.38)
        card.empty = label(card,5,213,220,"GameFontHighlightSmall","CENTER")
        card.empty:SetTextColor(.78,.7,.57)
        for i=1,10 do
            local row = CreateFrame("Button",nil,card)
            card[i] = row
            row:SetPoint("TOPLEFT",3,-60-(i-1)*29); row:SetSize(224,29)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            local bg = row:CreateTexture(nil,"BACKGROUND")
            bg:SetAllPoints(); bg:SetColorTexture(1,.83,.5,i==1 and .13 or i%2==1 and .06 or .015)
            local rank = label(row,2,9,24,nil,"CENTER")
            local tint = medals[i] or {.72,.66,.55}
            rank:SetText(i); rank:SetTextColor(unpack(tint))
            local rim = row:CreateTexture(nil,"BORDER")
            rim:SetPoint("LEFT",27,0); rim:SetSize(22,22)
            rim:SetColorTexture(tint[1],tint[2],tint[3],medals[i] and .85 or .45)
            row.icon = row:CreateTexture(nil,"ARTWORK")
            row.icon:SetPoint("LEFT",28,0); row.icon:SetSize(20,20)
            row.name = label(row,54,9,120)
            row.score = label(row,176,8,42,"GameFontHighlight","RIGHT")
            row:SetScript("OnClick",function()
                local m = row.guid and C:ResolveGuid(row.guid)
                if m then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); self:Select(m) end
            end)
            row:SetScript("OnEnter",function()
                local m = row.guid and C:ResolveGuid(row.guid)
                if not m then return end
                GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
                GameTooltip:SetText(m.name)
                local _,class = display(m)
                local spec = memberSpec(m)
                GameTooltip:AddLine((spec and addon.Model.specs[m.classID][spec].." " or "")..class,1,1,1)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        end
    end
end
function A:ShowHub()
    self.selected,self.raw,self.talents = nil,nil,nil
    self.logBox:Hide(); self.doll:Hide(); self.sheet:Hide(); self.hub:Show()
    self.home:SetText("My Character")
    self.home:SetEnabled((C.me or C:ResolveGuid(C.displayGuid))~=nil)
    -- Keep only completed scores between opens. Key by the equipment
    -- portion so timestamp, talent and stat updates don't reload 19 slots.
    if not self.rankCache or self.rankGuild~=C.guild then
        self.rankCache,self.rankGuild,self.rankReady={},C.guild,nil
        self.waitingItems,self.rankDeadline=nil,nil
    end
    local budget,pending=10,false
    self.waitingItems = self.waitingItems or {}
    local gear = {}
    for _,m in ipairs(C.ordered) do
        local raw = C.db and C.db.armory and C.db.armory[m.guid]
        if raw then
            local cached = self.rankCache[m.guid]
            -- Share the saved string. Only compare equipment on a new report.
            if cached and cached.raw~=raw and cached.raw:match("^[^:]+:([^:]*):")==raw:match("^[^:]+:([^:]*):") then
                cached.raw=raw
            end
            if not cached or cached.raw~=raw or cached.class~=m.classID then
                if budget>0 then
                    budget = budget-1
                    cached = {raw=raw,class=m.classID}
                    self.rankCache[m.guid] = cached
                    local report = self.Decode(raw)
                    if report then
                        for i=1,19 do
                            gear[i] = gear[i] or {}
                            local item = report.gear[i]
                            readGear(gear[i],item)
                            if item and weight[i]>0 and (not gear[i].quality or not gear[i].level) then
                                local id = item[1]
                                local wait = self.waitingItems[id]
                                if not wait then
                                    wait = {}; self.waitingItems[id] = wait
                                    if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
                                end
                                wait[m.guid] = true
                            end
                        end
                        local total,_,count,loading = gearScore(gear,m.classID)
                        if count>0 and not loading then cached.score = math.floor(total) end
                    end
                else pending=true; break end
            end
        end
    end
    -- Publish one complete sort. Bound the wait for uncached client items
    -- so one missing item cannot prevent all other scores from appearing.
    if next(self.waitingItems) then
        self.rankDeadline=self.rankDeadline or GetTime()+.8
    else self.rankDeadline=nil end
    if pending or (self.rankDeadline and GetTime()<self.rankDeadline) then
        if not self.rankReady then
            for _,card in ipairs(self.cards) do
                card.empty:SetText("Loading equipment...")
                card.empty:Show(); card.watermark:Show()
                for _,row in ipairs(card) do row.guid=nil; row:Hide() end
            end
        end
        self:QueueRefresh(pending and .01 or .1)
        return
    end
    self.rankReady=true
    local ranks={{},{},{}}
    for _,m in ipairs(C.ordered) do
        local cached=self.rankCache[m.guid]
        if cached and cached.score and C.db and C.db.armory and C.db.armory[m.guid] then
            local spec=memberSpec(m)
            local group=ranks[rankingRole(m,spec)]
            if group then group[#group+1]={member=m,spec=spec,score=cached.score} end
        end
    end
    for i,group in ipairs(ranks) do
        table.sort(group,rankOrder)
        local card = self.cards[i]
        card.empty:SetShown(#group==0)
        card.watermark:SetShown(#group==0)
        card.empty:SetText("No ranked players yet")
        for j,row in ipairs(card) do
            local entry = group[j]
            row.guid = entry and entry.member.guid
            row:SetShown(entry~=nil)
            if entry then
                row.name:SetText((display(entry.member)))
                row.score:SetText(entry.score); row.score:SetTextColor(scoreColor(entry.score))
                suggestionIcon(row.icon,entry.member,entry.spec or 0)
            end
        end
    end
end
function A:Refresh()
    if not self.active or addon.Statistics.active then return end
    local m = self.selected and C:ResolveGuid(self.selected)
    if m then self:ShowMember(m) else self:ShowHub() end
    if self.results then self:Suggest(false) end
end
function A:Scroll(delta)
    if not self.results then return end
    local n = #self.results
    self.offset = math.max(0,math.min(n - #self.rows,self.offset + delta))
    if delta~=0 then self.highlight=self.offset+1 end
    for i,b in ipairs(self.rows) do
        local m = self.results[self.offset+i]
        b.member = m; b:SetShown(m ~= nil)
        local raw=m and C.db and C.db.armory and C.db.armory[m.guid]
        b.gearCheck:SetShown(raw~=nil and raw:find("^[^:]+:,*%w")~=nil)
        if m then
            local title = display(m)
            b.title:SetText(title)
            suggestionIcon(b.icon,m)
            b.status:SetText(m.online and "|cff67e798Online|r" or "|cff889badOffline|r")
            b.bg:SetColorTexture(0.13,0.52,0.8,self.offset+i==self.highlight and 0.4 or i%2 == 0 and 0.055 or 0)
        end
    end
    local h = 6 + math.min(n,#self.rows)*27
    local footer = n == 0 or n > #self.rows
    self.page:SetShown(footer)
    self.page:ClearAllPoints(); self.page:SetPoint("TOPLEFT",4,-h)
    self.page:SetText(n == 0 and "No matching guild members" or ("%d - %d of %d   /   Scroll for more"):format(self.offset+1,math.min(n,self.offset+#self.rows),n))
    self.dropdown:SetHeight(h + (footer and 19 or 0))
end
function A:QueueRefresh(delay)
    if not self.active or addon.Statistics.active or self.refreshTimer then return end
    self.refreshTimer = C_Timer.NewTimer(delay or .15,function() self.refreshTimer=nil; self:Refresh() end)
end
function A:Select(m)
    if not m then return end
    self:Dismiss()
    self:ShowMember(m)
    if m.online and m~=C.me and C.sync and C.me and not C.db.profiles[m.name] then C.sync:RequestProfile(m.name) end
    if (not self.raw or not self.talents) and m.online then self.Request(m) end
end
function A:SetStatistics(show)
    if show then self:Dismiss(); self.logBox:Hide(); GameTooltip:Hide() end
    self.title:SetText(show and "Guild Statistics" or "Guild Armory")
    self.statisticsButton:SetShown(not show)
    self.backButton:SetShown(show)
    self.details:SetShown(not show)
    if not show and self.active then self:Refresh() end
end
function A:Create()
    local frame = CommunitiesFrame
    local p = box(frame,0,0,720,410); self.panel = p; p:Hide(); p:ClearAllPoints()
    p:SetFrameStrata("HIGH"); p:SetBackdropColor(0.032,0.029,0.026,1)
    p:SetPoint("TOPLEFT",frame.CommunitiesList,"TOPRIGHT",18,-8)
    p:SetPoint("BOTTOMRIGHT",frame.Inset or frame,"BOTTOMRIGHT",frame.Inset and 1 or -5,frame.Inset and 0 or 26)
    p:EnableMouse(true); p:EnableMouseWheel(true)
    local canvas = CreateFrame("Frame",nil,p); canvas:SetPoint("CENTER"); canvas:SetSize(720,410)
    local function layout()
        canvas:SetScale(math.max(0.1,math.min(1,p:GetWidth()/720,p:GetHeight()/410)))
    end
    p:SetScript("OnSizeChanged",layout); layout()
    p:SetScript("OnHide",function() if self.active then self:Close() end end)
    p:SetScript("OnEvent",function(_,_,id,ok)
        if not self.active then return end
        local waiting = self.waitingItems and self.waitingItems[id]
        if waiting then
            self.waitingItems[id] = nil
            if ok then
                for guid in pairs(waiting) do self.rankCache[guid]=nil end
                if not self.selected then self:QueueRefresh() end
            end
        end
        if not ok then return end
        local r = self.raw and self.Decode(self.raw)
        if r then
            for i,item in pairs(r.gear) do
                if item[1] == id then
                    drawSlot(self.slots[i],item); self:UpdateScore()
                    if GameTooltip.IsOwned then
                        for _,slot in ipairs(self.slots) do
                            if GameTooltip:IsOwned(slot) then tooltip(slot); break end
                        end
                    end
                end
            end
        end
    end)
    self.canvas = canvas
    self.title = label(canvas,6,10,184,"GameFontNormalLarge")
    self.title:SetText("Guild Armory")
    local chart = box(canvas,684,4,30,30,"Button")
    self.statisticsButton = chart
    chart:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    for i=1,3 do
        local bar = chart:CreateTexture(nil,"ARTWORK")
        bar:SetColorTexture(0.2,0.55+i*0.1,1,1)
        bar:SetSize(5,6+i*5); bar:SetPoint("BOTTOMLEFT",5+(i-1)*8,5)
    end
    chart:SetScript("OnEnter",function()
        GameTooltip:SetOwner(chart,"ANCHOR_RIGHT"); GameTooltip:SetText("Guild Statistics"); GameTooltip:Show()
    end)
    chart:SetScript("OnLeave",function() GameTooltip:Hide() end)
    chart:SetScript("OnClick",function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); addon.Statistics:Open()
    end)
    self.backButton = button(canvas,610,6,104,"<  Armory",function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); addon.Statistics:Close()
    end)
    self.backButton:Hide()
    local details = CreateFrame("Frame",nil,canvas)
    self.details = details; details:SetAllPoints()
    self.home = button(details,512,5,162,"My Character",function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        self:Dismiss()
        if self.selected then self:ShowHub() else self:Select(C.me or C:ResolveGuid(C.displayGuid)) end
    end)
    self:CreateHub(details)
    local search = CreateFrame("EditBox",nil,details,"SearchBoxTemplate")
    self.search = search; search:SetPoint("TOPLEFT",161,-8); search:SetSize(303,23); search:SetAutoFocus(false)
    search:SetMaxLetters(96)
    local list = box(details,161,34,303,30)
    self.dropdown = list; list:Hide(); list:SetFrameStrata("DIALOG")
    list:EnableMouse(true); list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(_,d) self:Scroll(-d*3) end)
    list:SetScript("OnShow",function() list:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    list:SetScript("OnHide",function() list:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    list:SetScript("OnEvent",function()
        if not list:IsMouseOver() and not search:IsMouseOver() then self:Dismiss() end
    end)
    search:HookScript("OnMouseDown",function() self:Suggest(true) end)
    search:HookScript("OnTextChanged",function(_,userInput)
        if userInput ~= false then self:Suggest(true) end
    end)
    search:SetScript("OnEscapePressed",function() self:Dismiss() end)
    if search.SetAltArrowKeyMode then search:SetAltArrowKeyMode(false) end
    search:SetScript("OnArrowPressed",function(_,key)
        if key~="UP" and key~="DOWN" then return end
        if not self.results then self:Suggest(true); return end
        self:MoveSuggestion(key=="UP" and -1 or 1)
    end)
    search:SetScript("OnTabPressed",function(edit)
        local m = self.results and self.results[self.highlight]
        if not m then return end
        local name = m.name:gsub("%-.*$","")
        edit:SetText(name)
        edit:SetCursorPosition(#name)
        self:Suggest(true,m)
    end)
    search:SetScript("OnEnterPressed",function()
        if self.results then self:Select(self.results[self.highlight]) end
    end)
    self.rows = {}
    for i=1,8 do
        local b = CreateFrame("Button",nil,list)
        b:SetSize(297,27); b:SetPoint("TOPLEFT",3,-3-(i-1)*27)
        b.bg = b:CreateTexture(nil,"BACKGROUND"); b.bg:SetAllPoints()
        b.icon = b:CreateTexture(nil,"ARTWORK"); b.icon:SetSize(21,21); b.icon:SetPoint("LEFT",4,0)
        b.title = label(b,32,6,171,"GameFontHighlight")
        b.gearCheck=b:CreateTexture(nil,"ARTWORK")
        b.gearCheck:SetSize(17,17); b.gearCheck:SetPoint("LEFT",209,0)
        b.gearCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        b.gearCheck:Hide()
        b.status = label(b,230,7,60,nil,"RIGHT")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        b:SetScript("OnClick",function(row) self:Select(row.member) end)
        self.rows[i] = b
    end
    self.page = label(list,4,0,295,nil,"CENTER")
    local doll = box(details,5,45,458,359)
    self.doll = doll
    self.stamp = label(doll,55,284,348,"GameFontDisableSmall","CENTER")
    parchment(doll)
    self.portrait = doll:CreateTexture(nil,"ARTWORK")
    self.dollArt = dollBackground(doll)
    self.portrait:SetSize(86,86); self.portrait:SetPoint("CENTER",doll,"TOP",0,-107)
    self.classRim = doll:CreateTexture(nil,"ARTWORK",nil,-1)
    self.classRim:SetPoint("CENTER",self.portrait,"CENTER")
    self.classRim:Hide()
    local badge = CreateFrame("Frame",nil,doll)
    self.specFrame = badge
    badge:SetSize(34,34)
    badge:SetPoint("BOTTOMRIGHT",self.portrait,"BOTTOMRIGHT",16,-10)
    badge.rim = badge:CreateTexture(nil,"BORDER")
    badge.rim:SetPoint("CENTER")
    fitBronzeRim(badge.rim,30)
    self.specBadge = badge:CreateTexture(nil,"ARTWORK")
    -- The opaque slot stays behind the art. Leave two pixels on each
    -- side inside the nominal opening for the bronze bevel.
    self.specBadge:SetSize(26,26); self.specBadge:SetPoint("CENTER")
    self.specBadge:SetTexCoord(.07,.93,.07,.93)
    self.name = label(doll,55,164,348,"GameFontNormalLarge","CENTER")
    self.info = label(doll,55,188,348,nil,"CENTER")
    self.status = label(doll,55,205,348,nil,"CENTER")
    self.enchantCaption = label(doll,55,262,348,"GameFontHighlight","CENTER")
    self.enchantCaption:SetTextColor(.42,1,.68)
    self.slots = {}
    for i,id in ipairs(order) do self.slots[id] = makeSlot(doll,i,id) end
    self.profLeft = professionBadge(doll,66)
    self.profRight = professionBadge(doll,110)
    self.talentButton = actionIcon(doll,310,nil,"Talents",function() self:OpenTalents() end,
        SOUNDKIT.TALENT_SCREEN_OPEN or SOUNDKIT.UI_CLASS_TALENT_OPEN_WINDOW)
    self.logs = actionIcon(doll,354,"Interface\\Icons\\WoW_Token01","Warcraft Logs",function() self:ShowLogs() end)
    local popup = CreateFrame("Frame",nil,details,"BackdropTemplate")
    self.logBox = popup; popup:Hide(); popup:SetFrameStrata("DIALOG"); popup:EnableMouse(true)
    popup:SetSize(544,144); popup:SetPoint("CENTER",details,"CENTER",0,0)
    popup:SetBackdrop({
        bgFile="Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile="Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
        tile=true,tileSize=32,edgeSize=32,insets={left=11,right=11,top=11,bottom=11},
    })
    popup.title = label(popup,40,19,464,"GameFontNormalLarge","CENTER")
    popup.title:SetText("Warcraft Logs")
    popup.close = CreateFrame("Button",nil,popup,"UIPanelCloseButton")
    popup.close:SetPoint("TOPRIGHT",-5,-5)
    popup.close:SetScript("OnClick",function() popup:Hide() end)
    local url = CreateFrame("EditBox",nil,popup,"InputBoxTemplate")
    self.url = url; url:SetSize(480,26); url:SetPoint("TOPLEFT",34,-50); url:SetAutoFocus(false)
    url:SetMaxLetters(512)
    url:SetScript("OnMouseUp",function() url:HighlightText() end)
    popup:SetScript("OnHide",function() url:ClearFocus() end)
    url:SetScript("OnEscapePressed",function() popup:Hide() end)
    url:SetScript("OnEnterPressed",function() popup:Hide() end)
    local function logButton(x,width,click)
        local b = CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
        b:SetSize(width,26); b:SetPoint("BOTTOMLEFT",x,24)
        b:SetScript("OnClick",function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            click()
        end)
        return b
    end
    self.regionButton = logButton(30,134,function()
        self.region = self.region=="eu" and "us" or "eu"; self:ShowLogs()
    end)
    self.ruleButton = logButton(174,158,function()
        self.rule = self.rule % #rules + 1; self:ShowLogs()
    end)
    popup.done = logButton(394,120,function() popup:Hide() end)
    popup.done:SetText(DONE or "Done")
    local sheet = box(details,471,45,244,359)
    self.sheet = sheet
    parchment(sheet)
    self.values, self.sections = {}, {}
    local view = CreateFrame("ScrollFrame",nil,sheet)
    local viewport = 349
    view:SetPoint("TOPLEFT",5,-5); view:SetSize(228,viewport)
    local list = CreateFrame("Frame",nil,view)
    list:SetSize(228,viewport); view:SetScrollChild(list)
    local thumb = sheet:CreateTexture(nil,"OVERLAY")
    thumb:SetColorTexture(1,.76,.32,.6)
    local offset,limit = 0,0
    local function scroll(y)
        offset = math.max(0,math.min(y,limit))
        view:SetVerticalScroll(offset)
        thumb:SetShown(limit>0)
        if limit>0 then
            local height = viewport*viewport/(viewport+limit)
            thumb:SetSize(2,height); thumb:ClearAllPoints()
            thumb:SetPoint("TOPRIGHT",-5,-5-(viewport-height)*offset/limit)
        end
    end
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel",function(_,d) scroll(offset-d*48) end)
    local function layoutSections(reset)
        local y = 0
        for pass=1,2 do
            for _,s in ipairs(self.sections) do
                if (pass==2)==s.muted then
                    s.header:ClearAllPoints(); s.header:SetPoint("TOPLEFT",0,-y)
                    s.header:SetAlpha(s.muted and .63 or 1)
                    s.rows:SetAlpha(s.muted and .55 or 1)
                    s.toggle:SetText(s.closed and "+" or "-")
                    s.rows:SetShown(not s.closed)
                    y = y+26+(s.closed and 0 or s.height)
                end
            end
        end
        list:SetHeight(math.max(viewport,y)); limit=math.max(0,y-viewport)
        scroll(reset and 0 or offset)
    end
    self.layoutStats = layoutSections
    for _,section in ipairs({
        {"Equipment"},
        {"Attributes",1,2,3,4,5},{"Melee",6,7,8,31,32},{"Ranged",9,38,10},
        {"Spell",20,11,19,36,37},{"Healing",12},{"Mana",33,34,35},{"Defense",13,14,15,16,17,18},
    }) do
        local h = CreateFrame("Button",nil,list)
        h:SetSize(228,25)
        local bg = h:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints()
        bg:SetAtlas("common-button-list-collapseExpand")
        h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        label(h,22,6,184,"GameFontHighlight","CENTER"):SetText(section[1])
        local s = {header=h,title=section[1],toggle=label(h,201,4,18,"GameFontNormal","CENTER"),
            height=(#section-1)*16,rows=CreateFrame("Frame",nil,list)}
        self.sections[#self.sections+1] = s
        if s.title=="Equipment" then
            s.height = 49
            self.score = label(s.rows,0,4,228,"GameFontNormalLarge","CENTER")
            self.score:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",20,"OUTLINE")
            self.level = label(s.rows,0,28,228,"GameFontHighlight","CENTER")
            self.level:SetTextColor(.95,.9,.79)
            statHover(s.rows)
        end
        h:SetScript("OnClick",function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); s.closed=not s.closed; layoutSections()
        end)
        s.rows:SetPoint("TOPLEFT",h,"BOTTOMLEFT"); s.rows:SetSize(228,s.height)
        for j=2,#section do
            local i,y = section[j],(j-2)*16
            if j%2==1 then
                local shade = s.rows:CreateTexture(nil,"BORDER")
                shade:SetPoint("TOPLEFT",0,-y); shade:SetSize(228,16)
                shade:SetColorTexture(1,.88,.62,.06)
            end
            local name = i==20 and "Spell Power" or i==19 and "Spell Crit" or self.stats[i][1]
            local row=CreateFrame("Frame",nil,s.rows)
            row:SetPoint("TOPLEFT",0,-y); row:SetSize(228,16)
            label(row,9,2,123,"GameFontNormal"):SetText(name..":")
            self.values[i] = label(row,132,2,86,"GameFontHighlight","RIGHT")
            statHover(row,i,name)
        end
    end
    local warning = CreateFrame("Frame",nil,doll)
    self.warning = warning
    warning:SetSize(26,26)
    -- Fixed gutter between the widest portrait rim and the right equipment column.
    warning:SetPoint("CENTER",doll,"TOP",100,-78)
    local triangle = warning:CreateTexture(nil,"ARTWORK")
    triangle:SetAllPoints()
    triangle:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    warning:EnableMouse(true)
    local tip=box(warning,0,0,292,110)
    warning.tip=tip
    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT",warning,"TOPRIGHT",8,5)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetBackdropBorderColor(.65,.49,.21,1)
    local header=tip:CreateTexture(nil,"BACKGROUND")
    header:SetPoint("TOPLEFT",2,-2); header:SetSize(288,33)
    header:SetColorTexture(.19,.13,.06,1)
    local divider=tip:CreateTexture(nil,"BORDER")
    divider:SetPoint("TOPLEFT",2,-35); divider:SetSize(288,1)
    divider:SetColorTexture(.65,.49,.21,.65)
    label(tip,15,10,166,"GameFontNormalLarge"):SetText("Raid Readiness")
    local context=label(tip,181,13,95,"GameFontHighlightSmall","RIGHT")
    context:SetTextColor(.94,.82,.62)
    context:SetText("Level 63 Bosses")
    for i=1,2 do
        local line=CreateFrame("Frame",nil,tip)
        tip[i]=line
        line:SetPoint("TOPLEFT",16,-47-(i-1)*66)
        line:SetSize(260,56)
        line.name=label(line,0,1,112,"GameFontNormal")
        line.value=label(line,112,0,148,"GameFontHighlightLarge","RIGHT")
        local track=line:CreateTexture(nil,"BACKGROUND")
        track:SetPoint("TOPLEFT",0,-23); track:SetSize(260,4)
        track:SetColorTexture(.23,.20,.16,1)
        line.fill=line:CreateTexture(nil,"ARTWORK")
        line.fill:SetPoint("LEFT",track,"LEFT"); line.fill:SetHeight(4)
        line.detail=label(line,0,35,260,"GameFontHighlight")
    end
    tip:Hide()
    warning:SetScript("OnEnter",showWarnings)
    warning:SetScript("OnLeave",function(b) b.tip:Hide() end)
    warning:SetScript("OnHide",function(b) b.tip:Hide() end)
    warning:Hide()
    local link = CreateFrame("Button",nil,doll)
    self.linkButton = link
    link:SetPoint("TOPLEFT",209,-224); link:SetSize(40,26)
    for i,layer in ipairs({"ARTWORK","HIGHLIGHT"}) do
        local icon = link:CreateTexture(nil,layer)
        icon:SetPoint("CENTER"); icon:SetSize(32,16)
        icon:SetTexture("Interface\\TradeSkillFrame\\UI-TradeSkill-LinkButton")
        icon:SetTexCoord(0,1,(i-1)/2,i/2)
        if i==2 then icon:SetBlendMode("ADD") end
    end
    link:SetScript("OnEnter",function(b)
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetText("Link Armory in chat")
        GameTooltip:Show()
    end)
    link:SetScript("OnLeave",function() GameTooltip:Hide() end)
    link:SetScript("OnClick",function() self:DraftLink() end)
end
local function tabs()
    if not A.tab then return end
    local f, guild = CommunitiesFrame, C_Club.GetGuildClubId()
    local valid = guild and f:GetSelectedClubId() == guild and addon.UI.tab:IsShown()
    if A.active and (not valid or f:GetDisplayMode() ~= A.mode) then A:Close() end
    A.tab:SetShown(not not valid); A.tab:SetChecked(A.active or false)
    if A.active then
        addon.UI.RaisePanel(A)
        for key in pairs(native) do if f[key] then f[key]:SetChecked(false) end end
    end
end
local function changed() A:QueueRefresh() end
function A:Close()
    if not self.active then return end
    self.active = false
    self:CloseTalents()
    addon.Statistics:Close()
    C.listeners[changed] = nil
    if self.refreshTimer then self.refreshTimer:Cancel(); self.refreshTimer=nil end
    self.panel:UnregisterAllEvents()
    self.panel:Hide(); self.tab:SetChecked(false); GameTooltip:Hide()
    self:Dismiss(); self.search:SetText("")
    self.selected, self.raw, self.talents = nil,nil,nil
    self.waitingItems,self.rankDeadline,self.rankReady=nil,nil,nil
    for guid,cached in pairs(self.rankCache or {}) do
        if not cached.score or not C:ResolveGuid(guid) then self.rankCache[guid]=nil end
    end
    for _,card in ipairs(self.cards) do for _,row in ipairs(card) do row.guid=nil end end
    self.logBox:Hide()
    local f = CommunitiesFrame
    if f:GetDisplayMode() == self.mode then
        for key,mode in pairs(native) do if f[key] then f[key]:SetChecked(self.mode == COMMUNITIES_FRAME_DISPLAY_MODES[mode]) end end
    end
end
function A:Open(guid)
    local f, guild = CommunitiesFrame, C_Club.GetGuildClubId()
    if not guild or guild ~= f:GetSelectedClubId() then return end
    if addon.UI.active then addon.UI:CloseTeams() end
    if addon.Professions.active then addon.Professions:Close() end
    if self.active then
        self:CloseTalents(); addon.Statistics:Close(); self:Dismiss()
        local member = guid and C:ResolveGuid(guid)
        if member then self:Select(member) else self:ShowHub() end
        return
    end
    C:RefreshGuild()
    self.CatchUp()
    if not self.panel then self:Create() end
    self.mode, self.active, self.offset = f:GetDisplayMode(), true, 0
    C.listeners = C.listeners or {}; C.listeners[changed] = true
    self.panel:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    addon.UI.RaisePanel(self); self.panel:Show(); tabs()
    local member = guid and C:ResolveGuid(guid)
    if member then self:Select(member) else self:Refresh() end
end
local loader = CreateFrame("Frame")
local function install()
    if A.tab or not CommunitiesFrame or not CommunitiesFrame.MemberList then return end
    addon.Professions:Install()
    if not addon.Professions.tab then return end
    local f = CommunitiesFrame
    local tab = CreateFrame("CheckButton",nil,f,"CommunitiesFrameTabTemplate")
    A.tab = tab; tab:SetSize(f.RosterTab:GetSize())
    tab:SetPoint("TOPLEFT",addon.Professions.tab,"BOTTOMLEFT",0,-20)
    tab.tooltip = "Guild Armory"; tab.iconTexture = addon.Model.professionByID[164].icon
    tab.Icon:SetTexture(tab.iconTexture)
    tab:SetScript("OnClick",function() PlaySound(SOUNDKIT.GUILD_VAULT_OPEN); A:Open() end)
    for key in pairs(native) do
        if f[key] then f[key]:HookScript("OnClick",function() A:Close(); tabs() end) end
    end
    hooksecurefunc(addon.UI,"RefreshTabs",tabs)
    tabs(); loader:UnregisterAllEvents()
end
loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent",install); install()

-- Only ordinary text travels through chat. Each receiver validates a name
-- against its own guild and builds a local hyperlink for that exact GUID.
function A:DraftLink()
    local m = C:ResolveGuid(self.selected)
    if not m then return end
    self:Dismiss()
    local marker = "[CGT: "..m.name:gsub("%-.*$","").."]"
    local chat = ChatFrameUtil or {}
    local insert = chat.InsertLink or ChatEdit_InsertLink
    if insert and insert(marker) then return end
    local open = chat.OpenChat or ChatFrame_OpenChat
    if open then open("/g "..marker) end
end
local function armoryFilter(_,_,text,...)
    if (issecretvalue and issecretvalue(text)) or type(text)~="string" or not text:find("[CGT: ",1,true) then return false end
    local line, n = text:gsub("%[CGT: ([^%[%]|%c]+)%]",function(name)
        if #name>96 then return end
        local m = C:Resolve(name)
        if not m or not addon.Model.Guid(m.guid) or m.name:gsub("%-.*$",""):lower()~=name:lower() then return end
        return "|cff50cbff|Hcgtarmory:"..m.guid.."|h[Armory: "..name.."]|h|r"
    end)
    if n>0 then return false,line,... end
    return false
end
local function openLinkedMember(link)
    if (issecretvalue and issecretvalue(link)) or type(link)~="string" then return end
    local guid = link:match("^cgtarmory:(Player%-%w+%-%w+)$")
    if not guid or not C:ResolveGuid(guid) then return end
    if InCombatLockdown() then
        print("CGT: Open this Armory link again after combat.")
        return
    end
    if not CommunitiesFrame and Communities_LoadUI then Communities_LoadUI() end
    if not CommunitiesFrame and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_Communities") end
    if not CommunitiesFrame then return end
    if not CommunitiesFrame:IsShown() then ToggleCommunitiesFrame() end
    C_Timer.NewTimer(0,function()
        if not CommunitiesFrame:IsShown() then return end
        if CommunitiesFrame:GetSelectedClubId()~=C_Club.GetGuildClubId() then
            print("CGT: Select your guild in Communities and click the link again.")
            return
        end
        A:Open(guid)
        if A.active then A.search:SetText("") end
    end)
end
local registered, registry
local function registerLinks()
    local register = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
    if not register or not LinkUtil or not LinkUtil.RegisterLinkHandler then return end
    if not registered then
        LinkUtil.RegisterLinkHandler("cgtarmory",openLinkedMember)
        registered = true
    end
    local ok,filters = pcall(ChatFrameUtil and ChatFrameUtil.GetMessageEventFilters)
    local current = ok and filters or register
    if registry == current then return end
    registry = current
    for _,channel in ipairs({"GUILD","OFFICER","RAID","RAID_LEADER","PARTY","PARTY_LEADER","WHISPER","WHISPER_INFORM","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}) do
        register("CHAT_MSG_"..channel,armoryFilter)
    end
end
local links = CreateFrame("Frame")
links:RegisterEvent("PLAYER_ENTERING_WORLD")
links:SetScript("OnEvent",registerLinks)
registerLinks()
