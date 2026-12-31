local addon, cf, F, advance = ...
local C, M = addon.Core, addon.Model
date = os.date
function F:SetCursorPosition(pos) self.cursorPosition=pos end
function F:CreateLine() return CreateFrame("Line",nil,self) end
function F:SetThickness(value) self.thickness=value end
function F:SetStartPoint(_,button) self.from=button end
function F:SetEndPoint(_,button) self.to=button end
function F:SetRotation(value) self.rotation=value end
function GetInventoryItemID(unit,i) return 274000+i end
function GetInventoryItemLink(unit,i)
    local detail = i == 1 and ":2564:::::-42:0:60" or i%2 == 0 and ":2564::::::::" or ":::::::::"
    return "|cffa335ee|Hitem:"..(274000+i)..detail.."|h[Gear]|h|r"
end
function UnitStat(unit,id) return 80, 100+id end
function UnitDefense() return 300, 15 end
function UnitDefenseSkill() return 300, 23 end
CR_HIT_MELEE, CR_HIT_SPELL = 6, 8
CR_HIT_RANGED=7
local restricted = false
function GetCombatRatingBonus(id) if not restricted then return id==6 and 5 or 2 end end
function GetCritChance() return 24.36 end
function GetExpertise() return 3.25 end
local hideHaste=false
function GetMeleeHaste() if not hideHaste then return 8.67 end end
local hideRegen=false
function UnitPowerMax(unit,power) if unit=="player" and power==0 then return 6842 end end
function GetManaRegen() if not hideRegen then return 41.75,13.25 end end
function UnitSpellHaste(unit) if unit=="player" then return 7.25 end end
function GetSpellPenetration() return 20 end
function GetSpellCritChance(school) return school == 3 and 27.1 or 19.9 end
function GetSpellBonusDamage(school) return 410 end
UnitHealthMax = function() return 10234 end
UnitAttackPower = function() return 1024,245,-12 end
UnitRangedAttackPower = UnitAttackPower
GetSpellHitModifier, GetDodgeChance, GetBlockChance, GetParryChance, GetRangedCritChance = GetCritChance, GetCritChance, GetCritChance, GetCritChance, GetCritChance
function GetSpellBonusHealing() return 523 end
function GetHitModifier() return 3 end
function GetSpellHitModifier() return 1 end
local handlers,filters,draft = {},{}
LinkUtil = {RegisterLinkHandler=function(kind,fn) handlers[kind]=fn end}
ChatFrameUtil = {
    AddMessageEventFilter=function(event,fn) filters[event]=fn end,
    OpenChat=function(text) draft=text end,
}
function UnitArmor() return 1000,1200 end
function GetInventorySlotInfo(slot) return 1,slot end
function C_Item.GetItemInfo() return "Gear",nil,4,70 end
function C_Item.GetItemIconByID(id) return id end
ITEM_QUALITY_COLORS = {[4]={r=1,g=0,b=1}}
ColorManager={GetColorDataForBagItemQuality=function(q) return ITEM_QUALITY_COLORS[q] end}
function CreateColor(r,g,b,a) return {r=r,g=g,b=b,a=a} end
function F:SetGradient(axis,first,last) self.gradient={axis,first.a,last.a} end
C_ClassTalents = {GetActiveConfigID=function() return 7 end}
C_Traits = {
    GetConfigInfo=function() return {treeIDs={1}} end,
    GetTreeNodes=function() return {1,2,3,4,5,6} end,
    GetNodeInfo=function(_,i)
        local edges = i==1 and {{targetNode=2},{targetNode=3},{targetNode=99}}
            or i==4 and {{targetNode=3}} or {}
        return {posX=math.floor((i-1)/2)*100+i*10,posY=i,maxRanks=i==4 and 4 or 5,entryIDs={i},ranksPurchased=i%5,visibleEdges=edges}
    end,
    GetEntryInfo=function(_,i) return {definitionID=i} end,
    GetDefinitionInfo=function(i) return {spellID=1200000+i} end,
}
for _,name in ipairs({"Professions","Statistics","Armory","ArmoryView"}) do
    assert(loadfile("raid_teams/ForeverRaidTeams/"..name..".lua"))("ForeverRaidTeams",addon)
end
local A = addon.Armory
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show()
assert(A.tab and not A.panel)
local sent, enqueue = {}, C.sync.Enqueue
function C.sync:Enqueue(payload,key,urgent)
    sent[key or payload:match("^%w+")]=payload
    return enqueue(self,payload,key,urgent)
end
assert(A.Publish(true))
local raw = C.db.armory[C.me.guid]
local r = assert(A.Decode(raw))
assert(r.gear[1][1]==274001 and r.gear[1][2]==2564 and r.gear[1][3]==-42)
assert(r.gear[4] and r.gear[19] and r.gear[19][2]==0)
assert(r.stats[21]==27.1 and r.stats[29]==19.9 and r.stats[30]==410)
assert(r.stats[1]==101 and r.stats[7]==8 and r.stats[8]==24.36 and r.stats[14]==1200 and r.stats[15]==323)
assert(r.stats[11]==3)
assert(r.stats[38]==5)
assert(r.stats[31]==3.25 and r.stats[32]==8.67)
hideHaste=true
assert(not A.Publish(false) and C.db.armory[C.me.guid]==raw)
hideHaste=false
assert(A.stats[12][1]=="Healing Power" and r.stats[33]==6842)
assert(r.stats[34]==66 and r.stats[35]==208 and r.stats[36]==7.25 and r.stats[37]==20)
hideRegen=true
assert(not A.Publish(false) and C.db.armory[C.me.guid]==raw)
hideRegen=false
assert(not A.Decode("bad") and not A.Decode(raw.."|fake"))
local officer = C:Resolve("Officer")
local talents = C.db.armoryTalents[C.me.guid]
local build = assert(A.DecodeTalents(talents))
assert(build[1].points==3 and build[2].points==7 and build[3].points==1)
assert(build[3][1].spell==1200006 and not A.DecodeTalents("bad"))
assert(talents:sub(1,1)=="!")
local wire=sent["armory:talents"]
C.sync:Receive(M.PREFIX,wire,"GUILD",officer.name)
assert(A.DecodeTalents(C.db.armoryTalents[officer.guid])[1].points==3)
for i=1,3 do C.sync:Receive(M.PREFIX,sent["armory:tree"..i],"GUILD",officer.name) end
local loaded=M.Load(C.db)
assert(sent["armory:edges"] and #sent["armory:edges"]<255)
assert(loaded.armoryTrees[C.me.classID][4]=="05")
local catalog=C.db.armoryTrees[C.me.classID]
catalog[4]=nil
A.Receive(C.sync,C.me,{"y",C.guild,"0","00.."})
assert(not catalog[4])
A.Receive(C.sync,C.me,M.Split(sent["armory:edges"]))
assert(catalog[4]=="05")
assert(A.DecodeTalents(loaded.armoryTalents[officer.guid],loaded)[3][1].spell==1200006)
assert(loaded.armoryTalents[officer.guid]:sub(1,1)=="!")
local packet = sent["armory:own"]
local melee = sent["armory:melee"]
local caster = sent["armory:caster"]
local ranged = sent["armory:ranged"]
assert(ranged and #ranged<=255)
assert(caster and #caster<=255)
assert(melee and #melee<=255)
assert(#packet<=255)
C.sync:Receive(M.PREFIX,packet,"PARTY",officer.name)
assert(not C.db.armory[officer.guid])
C.sync:Receive(M.PREFIX,packet,"GUILD",officer.name)
local legacy = C.db.armory[officer.guid]
assert(A.Decode(legacy).stats[30]==410 and not A.Decode(legacy).stats[31])
C.sync:Receive(M.PREFIX,melee:gsub("|%w+|([^|]+)$","|0|%1"),"GUILD",officer.name)
assert(C.db.armory[officer.guid]==legacy)
C.sync:Receive(M.PREFIX,melee,"GUILD",officer.name)
local oldStats=A.Decode(C.db.armory[officer.guid]).stats
assert(oldStats[32]==8.67 and not oldStats[33])
C.sync:Receive(M.PREFIX,caster,"GUILD",officer.name)
C.sync:Receive(M.PREFIX,ranged,"GUILD",officer.name)
assert(C.db.armory[officer.guid]==raw)
C.db.armory[officer.guid]=legacy
C.sync:Receive(M.PREFIX,ranged,"GUILD",officer.name)
C.sync:Receive(M.PREFIX,caster,"GUILD",officer.name)
C.sync:Receive(M.PREFIX,melee,"GUILD",officer.name)
assert(C.db.armory[officer.guid]==raw)
restricted=true
local partial=A.Capture()
assert(not A.Decode(partial).stats[7] and not A.Publish(false))
C.sync:Receive(M.PREFIX,"Z|"..C.guild.."|"..partial,"GUILD",officer.name)
assert(C.db.armory[officer.guid]==raw and C.db.armory[C.me.guid]==raw)
restricted=false
sent["armory:own"]=nil
A.OnEvent(nil,"PLAYER_ENTERING_WORLD"); advance(3)
assert(not sent["armory:own"])
advance(60); A.OnEvent(nil,"PLAYER_ENTERING_WORLD"); advance(3)
assert(sent["armory:own"])
assert(M.Load(C.db).armory[officer.guid]==raw)
C_Texture={GetAtlasInfo=function(key)
    if key=="classicon-"..C_CreatureInfo.GetClassInfo(officer.classID).classFile:lower() then return {width=128,height=128} end
    if key:find("MicroMenu",1,true) then return {width=32,height=48} end
    return {width=44,height=44}
end}
C.db.roles[officer.guid]={1,C.me.guid,2}
C.db.roles[C.me.guid]={1,C.me.guid,1}
GameMenuFrame={buttonTemplate="GameMenuFrameButtonTemplate"}
A.tab:Click()
assert(A.active and not A.selected and A.hub:IsShown() and not A.doll:IsShown())
assert(A.home.template==GameMenuFrame.buttonTemplate and A.home:GetText()=="My Character")
assert(A.cards[3].watermark:IsShown() and not A.cards[1].watermark:IsShown())
assert(A.cards[1][1].guid==C.me.guid and A.cards[2][1].guid==officer.guid)
do
    local original=C.ordered
    C.ordered={}
    for i=1,13 do
        local id="Player-1-test"..i
        C.ordered[i]={name="Tester"..i,guid=id,classID=4}
        C.db.armory[id]=raw
        C.db.profiles["Tester"..i]={4,1,3,1}
    end
    A:Refresh()
    assert(A.cards[1][1].guid==C.me.guid and not A.cards[3][1].guid,"keep prior ranks during batch work")
    advance(.25)
    assert(A.cards[3][10].guid and not A.cards[1][1].guid)
    for _,m in ipairs(C.ordered) do C.db.armory[m.guid],C.db.profiles[m.name]=nil,nil end
    C.ordered=original
    A:Refresh()
    local info=C_Item.GetItemInfo
    A:Close()
    C_Item.GetItemInfo=function() error("reopening should reuse completed scores") end
    A:Open()
    assert(A.cards[1][1].guid==C.me.guid and A.cards[2][1].guid==officer.guid)
    C_Item.GetItemInfo=info
end
A.cards[2][1]:Click()
assert(A.selected==officer.guid and not A.hub:IsShown())
assert(A.portrait.atlas=="classicon-"..C_CreatureInfo.GetClassInfo(officer.classID).classFile:lower()
    and A.portrait:GetWidth()==86 and A.portrait:GetHeight()==86)
assert(A.specFrame:IsShown() and A.specBadge:GetWidth()==A.specFrame:GetWidth()-8)
assert(A.specFrame.rim.atlas=="UI-Character-Info-GearSlot" and A.specFrame.rim:GetWidth()==40)
assert(A.specBadge:GetWidth()==26 and A.specBadge:GetHeight()==26)
assert(A.classRim:IsShown() and A.classRim.atlas=="UI-Character-Info-GearSlot")
assert(math.abs(A.classRim:GetWidth()-86*48/36)<.01)
local atlasLookup=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function() return nil end
A:ShowMember(officer,true)
assert(A.portrait:GetWidth()==64 and A.portrait.texture:find("ClassIcon_",1,true))
assert(math.abs(A.classRim:GetWidth()-64*68/36)<.01)
C_Texture.GetAtlasInfo=atlasLookup
local portraitFn=SetPortraitTexture
SetPortraitTexture=function() end
A:ShowMember(C.me,true)
assert(not A.classRim:IsShown(), "own round portrait has no square backing")
SetPortraitTexture=portraitFn
A:ShowMember(officer,true)
assert(A.classRim:IsShown())
assert(A.home:GetText()=="Rankings")
assert(A.specBadge.texture==M.SpecIcon(officer.classID,2), "largest talent tree supplies the missing spec")
C.sync:Receive(M.PREFIX,"P|"..C.guild.."|"..officer.name.."|"..officer.classID.."|3|2","GUILD",officer.name)
A:Refresh()
assert(A.specBadge.texture==M.SpecIcon(officer.classID,2), "saved preference cannot override the active build")
local savedBuild=C.db.armoryTalents[officer.guid]
C.db.armoryTalents[officer.guid]=nil
A:Refresh()
assert(A.specBadge.texture==M.SpecIcon(officer.classID,3), "use saved profile when talents are unavailable")
C.db.armoryTalents[officer.guid]=savedBuild
A:Refresh()
assert(tonumber(A.cards[2][1].score:GetText())==tonumber(A.score:GetText():match("%d+")))
A.home:Click()
assert(A.hub:IsShown() and not A.selected)
local realInfo = C_Item.GetItemInfo
function C_Item.GetItemInfo(id) if id~=274001 then return realInfo(id) end end
A.rankCache={}
A.rankReady=nil
A:Refresh()
assert(not A.cards[1][1].guid and not A.cards[2][1].guid, "no partial GearScores in rankings")
C_Item.GetItemInfo=realInfo
A.panel.scripts.OnEvent(A.panel,"ITEM_DATA_LOAD_RESULT",274001,true)
advance(.2)
assert(A.cards[1][1].guid==C.me.guid and A.cards[2][1].guid==officer.guid)
A.home:Click()
assert(A.sections[1].title=="Equipment" and A.score.parent==A.sections[1].rows)
local tiles={}
for _,t in ipairs(A.portrait.parent.children) do
    local part=type(t.texture)=="string" and t.texture:match("TalentFrame.*%-(%a+)$")
    if part then tiles[part]=t end
end
local function close(a,b) return math.abs(a-b)<.001 end
assert(close(tiles.TopLeft.width+tiles.TopRight.width,A.doll:GetWidth()-2))
assert(close(tiles.TopLeft.width/256,tiles.TopRight.width/45))
assert(close(tiles.TopLeft.height,A.doll:GetHeight()-2))
assert(close(tiles.TopRight.height,tiles.TopLeft.height))
assert(tiles.TopRight.point[2]==tiles.TopLeft and not tiles.BottomLeft and not tiles.BottomRight)
A.dollArt("WarriorProtection")
assert(tiles.TopLeft.texture:find("WarriorProtection-TopLeft",1,true))
assert(tiles.TopRight.texture:find("WarriorProtection-TopRight",1,true))
A:ShowMember(C.me,true)
assert(A.values[1].color[1]==0 and A.values[1].color[2]==.92)
assert(A.info:GetText():find("^Level ") and not A.info:GetText():find("Online"))
assert(A.status:GetText():find("Online") and A.level:GetText():find("^iLVL"))
for _,button in ipairs({A.talentButton,A.logs}) do
    assert(button.icon:GetHeight()==50)
    assert(math.abs(button.icon:GetWidth()/button.icon:GetHeight()-32/48)<.001)
    button.scripts.OnMouseDown()
    assert(button.icon.point[3]==-2)
    button.scripts.OnLeave()
    assert(button.icon.point[3]==0)
end
local w,h=A.panel:GetSize()
A.panel:SetSize(800,480); A.panel.scripts.OnSizeChanged()
assert(A.canvas:GetScale()==1)
A.panel:SetSize(w,h); A.panel.scripts.OnSizeChanged()
for _,slot in ipairs(A.slots) do
    assert(not slot.icon.mask and slot.icon:GetWidth()==36 and slot.icon:GetHeight()==36)
    assert(-slot.point[3]+slot.height<=slot.parent.height)
    for _,other in ipairs(A.slots) do
        assert(slot==other or math.abs(slot.point[2]-other.point[2])>=slot.width
            or math.abs(slot.point[3]-other.point[3])>=slot.height)
    end
    local point = slot.scoreText.point
    assert(slot.scoreText.fontSize==13 and slot.scoreText.justifyH=="CENTER" and slot.scoreText.justifyV=="MIDDLE")
    assert(slot.scoreText.width==slot.icon.width and slot.scoreText.height==slot.icon.height)
    assert(point[1]=="CENTER" and point[2]==slot.icon and point[3]=="CENTER" and point[4]==0 and point[5]==0)
    assert(slot.qualityBorder:IsShown() and slot.qualityBorder.texture=="Interface\\Common\\WhiteIconFrame")
    assert(slot.qualityBorder.vertexColor[1]==1 and slot.qualityBorder.vertexColor[3]==1)
    for side,edge in pairs(slot.edges) do
        assert(edge:IsShown() and edge.blendMode=="ADD" and edge.sublevel<slot.qualityBorder.sublevel)
        local reverse = side=="TOP" or side=="RIGHT"
        assert(edge.gradient[reverse and 2 or 3]==0 and edge.gradient[reverse and 3 or 2]==.32)
        assert(edge.drawLayer==slot.icon.drawLayer and edge.drawLayer==slot.rim.drawLayer)
        assert(slot.rim.sublevel<slot.icon.sublevel and slot.icon.sublevel<edge.sublevel)
        assert(edge.point[1]==side and edge.point[2]==slot.icon and edge.point[3]==side)
        assert((edge.point[4] or 0)==0 and (edge.point[5] or 0)==0)
        local vertical = side=="LEFT" or side=="RIGHT"
        assert(edge:GetWidth()==(vertical and 5 or slot.icon.width))
        assert(edge:GetHeight()==(vertical and slot.icon.height or 5))
    end
end
assert(A.slots[1].icon.texture==274001 and A.slots[1].icon.alpha==1)
for _,badge in ipairs({A.profLeft,A.profRight}) do
    assert(not badge.icon.mask and badge.rim.atlas=="UI-Character-Info-GearSlot")
    assert(badge.rim.sublevel<badge.icon.sublevel and badge.rim:GetWidth()<44)
    assert(badge.icon:GetWidth()==32 and badge.icon:GetHeight()==32)
end
assert(A.tab.iconTexture==M.professionByID[164].icon)
assert(A.active and A.selected==C.me.guid and A.slots[1].enchant==2564)
assert(A.tab.point[5]==-20 and addon.UI.tab.point[5]==-20 and addon.Professions.tab.point[5]==-20)
assert(not A.dropdown:IsShown())
A.search:SetText("")
assert(not A.dropdown:IsShown() and not A.model)
assert(not A.trees and A.score:GetText():find("^GS  %d") and A.level:GetText():find("70"))
assert(A.values[19]:GetText()=="19.9-27.1%" and A.values[20]:GetText()=="410")
assert(A.values[31]:GetText()=="3.25%" and A.values[32]:GetText()=="8.67%")
assert(A.values[34]:GetText()=="66" and A.values[36]:GetText()=="7.25%")
assert(A.values[38]:GetText()=="5.00%")
do
    local backup,get=GameTooltip,C_Item.GetItemInfo
    local lines={"Helm","Sanctuary (0/6)","Helm","Legs","Boots","Chest","Gloves","Shoulders",
        "(2) Set: +20 Stamina","(3) Set: Speed","(6) Set: +40 Attack Power"}
    local summary
    for i,text in ipairs(lines) do
        local font=CreateFrame("FontString")
        font:SetText(text)
        _G["GameTooltipTextLeft"..i]=font
    end
    GameTooltip={SetOwner=function() end,SetHyperlink=function() end,Show=function() end,
        NumLines=function() return #lines end,AddLine=function(_,s)
            if s:find("Active set bonuses") then summary=s end
        end}
    function C_Item.GetItemInfo(link)
        local name=link==A.slots[1].link and "Helm" or link==A.slots[7].link and "Legs"
        return name or "Other",nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,name and 5 or nil
    end
    A.slots[1].scripts.OnEnter(A.slots[1])
    assert(GameTooltipTextLeft2:GetText()=="Sanctuary (2/6)")
    assert(GameTooltipTextLeft9.color[2]==1 and GameTooltipTextLeft10.color[2]==.52)
    assert(GameTooltipTextLeft3.color[1]==1 and GameTooltipTextLeft5.color[1]==.52)
    assert(summary=="Active set bonuses  1")
    for i=1,#lines do _G["GameTooltipTextLeft"..i]=nil end
    GameTooltip,C_Item.GetItemInfo=backup,get
    A.slots[1].scripts.OnLeave(A.slots[1])
end
do
    local old=GameTooltip
    local title,lines,schools,shown
    GameTooltip={
        SetOwner=function() lines,schools={},{} end,
        SetText=function(_,s) title=s end,
        AddLine=function(_,s) lines[#lines+1]=s end,
        AddDoubleLine=function(_,school,v) schools[school]=v end,
        Show=function() shown=true end, Hide=function() shown=false end,
    }
    for i,value in pairs(A.values) do
        local row=value.parent
        row.scripts.OnEnter(row)
        assert(shown and title==row.title and lines[2] and #lines[2]>10)
        if i==19 then assert(schools.Fire=="27.10%" and schools.Frost=="19.90%")
        elseif i==20 then assert(schools.Frost=="410")
        else assert(not next(schools)) end
        row.scripts.OnLeave(row)
        assert(not shown)
    end
    GameTooltip=old
end
assert(A.slots[1].enchantLine:IsShown() and not A.slots[3].enchantLine:IsShown())
local inserted
function ChatFrameUtil.InsertLink(link) inserted=link; return true end
function IsModifiedClick(which) return which=="CHATLINK" end
local getInfo = C_Item.GetItemInfo
function C_Item.GetItemInfo(id) return "Gear","|H"..id.."|h[Gear]|h",4,70 end
A.slots[1]:Click()
assert(inserted:find("item:274001:2564:::::-42",1,true))
C_Item.GetItemInfo=getInfo
local fake={guid=C.me.guid,name=C.me.name,classID=4}
do
    local oldRole,oldDecode=C.RoleFor,A.Decode
    local role,stats=1,{[7]=7.95,[15]=439}
    function C:RoleFor() return role end
    function A.Decode(data)
        local report=oldDecode(data)
        report.stats[7],report.stats[15]=stats[7],stats[15]
        report.stats[11]=stats[11]
        return report
    end
    fake.level,fake.classID=60,1
    A:ShowMember(fake)
    assert(A.warning:IsShown() and A.warning.hit==7.95 and A.warning.defense==439)
    assert(A.warning.point[2]==A.doll and A.warning.point[4]==100)
    assert(A.values[7].color[2]==.27 and A.values[15].color[2]==.27)
    local tip=A.warning.tip
    A.warning.scripts.OnEnter(A.warning)
    assert(tip:IsShown() and tip[2]:IsShown())
    assert(tip[1].value:GetText()=="|cffff55557.95%|r / 8%")
    assert(tip[1].detail:GetText():find("+0.05%",1,true) and tip[2].detail:GetText():find("+1|r needed",1,true))
    assert(tip:GetHeight()==176 and tip[2].fill:GetWidth()==260*439/440)
    role=3
    A:ShowMember(fake)
    assert(A.warning.hit and not A.warning.defense)
    assert(not tip[2]:IsShown() and A.values[15].color[2]==.92)
    A.warning.scripts.OnLeave(A.warning)
    assert(not tip:IsShown())
    fake.classID=8
    A:ShowMember(fake)
    assert(not A.warning:IsShown())
    stats[11]=11.99
    A:ShowMember(fake)
    assert(A.warning:IsShown() and A.values[11].color[2]==.27)
    A.warning.scripts.OnEnter(A.warning)
    assert(tip[1].detail:GetText():find("+0.01%|r to reach the minimum",1,true))
    assert(tip:GetHeight()==110 and tip[1].fill:GetWidth()==260*11.99/12)
    for _,v in ipairs({12,15}) do
        stats[11]=v
        A:ShowMember(fake)
        assert(A.warning.spell==v and A.values[11].color[2]==.72)
        assert(tip[1].value:GetText():find(" / 17%",1,true))
    end
    stats[11]=15.01
    A:ShowMember(fake)
    assert(not A.warning:IsShown() and not tip:IsShown() and A.values[11].color[2]==.92)
    stats[11],role=5,2
    A:ShowMember(fake)
    assert(not A.warning:IsShown())
    fake.classID,role=1,1
    stats[7],stats[15]=8,440
    A:ShowMember(fake)
    assert(not A.warning:IsShown())
    stats={}
    A:ShowMember(fake)
    assert(not A.warning:IsShown())
    fake.level,fake.classID=nil,4
    C.RoleFor,A.Decode=oldRole,oldDecode
end
local ownBuild,ownProfile=C.db.armoryTalents[C.me.guid],C.db.profiles[C.me.name]
C.db.profiles[C.me.name]={4,1,3,1}
C.db.armoryTalents[C.me.guid]="1:0009.000A.000D"
A:ShowMember(fake)
assert(A.specBadge.texture==M.SpecIcon(4,3) and A.info:GetText():find("Subtlety"))
C.db.armoryTalents[C.me.guid]="1:0009.000D.000D"
A:ShowMember(fake)
assert(A.specBadge.texture==M.SpecIcon(4,1), "tied trees fall back to the profile")
C.db.armoryTalents[C.me.guid],C.db.profiles[C.me.name]=ownBuild,ownProfile
A:ShowMember(fake)
assert(A.sections[5].muted and A.sections[5].rows:IsShown() and not A.sections[3].muted)
fake.classID=8
A:ShowMember(fake)
assert(not A.sections[5].muted and A.sections[3].muted and A.sections[4].muted)
A:ShowMember(C.me)
assert(A.slots[1].scoreText:GetText()=="79" and A.slots[4].scoreText:GetText()=="")
local level=A.slots[1].level
A.slots[1].level=nil
A:UpdateScore()
assert(A.slots[1].scoreText:GetText()=="" and A.slots[2].points and A.score:GetText()=="Loading...")
A.slots[1].level=level
A:UpdateScore()
C.db.professions[C.me.guid]={1,1,186,300,202,275,0,0,0}
A:ShowMember(C.me)
assert(A.profLeft.title=="Engineering  275" and A.profRight.title=="Mining  300")
A.sections[1].header:Click()
assert(not A.sections[1].rows:IsShown())
A.sections[1].header:Click()
local previousPlaySound,played = PlaySound,{}
function PlaySound(id) played[#played+1]=id end
A.talentButton:Click()
assert(#played==1 and played[1]==SOUNDKIT.TALENT_SCREEN_OPEN)
PlaySound=previousPlaySound
local gray,gold=A.trees[1].arrows[1],A.trees[2].arrows[1]
assert(gray.line.from==A.trees[1][1] and gray.line.to==A.trees[1][2])
assert(gray.head.atlas=="talents-arrow-head-gray" and gold.line.atlas=="talents-arrow-line-yellow")
assert(#A.trees[1].arrows==1 and #A.trees[3].arrows==0)
A:DrawTalents()
assert(A.trees[1].arrows[1]==gray)
assert(A.talentPoints:GetText()=="3 / 7 / 1")
assert(A.trees[1][1].node.rank==1 and A.trees[3][1].node.rank==0)
local partialNode,fullNode,emptyNode=A.trees[1][1],A.trees[2][2],A.trees[3][1]
assert(partialNode.rank:GetText()=="1" and partialNode.rim.atlas=="talents-node-square-green")
assert(fullNode.rank:GetText()=="4" and fullNode.rim.atlas=="talents-node-square-yellow")
assert(emptyNode.rank:GetText()=="" and emptyNode.rim.atlas=="talents-node-square-gray")
for _,tree in ipairs(A.trees) do
    for _,button in ipairs(tree) do
        assert(not button.icon.mask and not button.rim.mask)
        assert(button.icon:GetWidth()==36 and button.icon:GetHeight()==36)
        assert(button.icon.drawLayer=="BORDER" and button.rim.drawLayer=="ARTWORK")
        assert(button.rank.point[2]==button.icon)
    end
end
function GetSpellLink(id) return "spell:"..id end
A.trees[1][1]:Click()
assert(inserted=="spell:1200001")
ChatFrameUtil.InsertLink=nil
assert(A.trees[3][2].node.rank==1 and A.trees[3][2].node.cell==21)
A.talentBack:Click()
assert(not gray.head:IsShown() and not gold.line:IsShown())
assert(not A.talentPanel:IsShown() and A.details:IsShown() and not A.trees[1][1].node)
assert(A.LogURL("Jump Scared-Realm","eu","pvp")=="https://forever.warcraftlogs.com/character/eu/pvp/jump%20scared")
A.logs:Click()
assert(A.logBox:IsShown() and A.url.highlighted)
assert(A.url:GetText()=="https://forever.warcraftlogs.com/character/eu/pvp/master")
assert(A.url.cursorPosition==0 and A.logBox.title:GetText()=="Warcraft Logs")
assert(A.logBox.title.justifyH=="CENTER" and A.logBox.done.template=="UIPanelButtonTemplate")
A.regionButton:Click()
A.ruleButton:Click()
assert(A.url:GetText()=="https://forever.warcraftlogs.com/character/us/roleplay/master")
assert(A.regionButton:GetText()=="Region: US" and A.ruleButton:GetText()=="Realm: RP")
A.logBox.done:Click()
assert(not A.logBox:IsShown())
A.logs:Click()
A.logBox.close:Click()
assert(not A.logBox:IsShown())
A.logs:Click()
A.url.scripts.OnEscapePressed()
assert(not A.logBox:IsShown())
C.db.profiles[officer.name]={officer.classID,2}
local original=C.ordered
C.ordered={}
for i=1,9 do
    C.ordered[i]={name="Office Helper"..i.."-Realm",guid="test"..i,classID=8}
end
C.ordered[10]=officer
local edit=A.search
edit:SetFocus()
edit:SetText("Off")
assert(edit.altArrow==false and A.highlight==1)
edit.scripts.OnArrowPressed(edit,"UP")
assert(A.highlight==10 and A.offset==2 and A.rows[8].member==officer)
assert(A.rows[8].gearCheck:IsShown() and not A.rows[7].gearCheck:IsShown())
edit.scripts.OnArrowPressed(edit,"DOWN")
assert(not A.rows[8].gearCheck:IsShown())
assert(A.highlight==1 and A.offset==0)
for i=1,9 do edit.scripts.OnArrowPressed(edit,"DOWN") end
table.remove(C.ordered,1)
A:Suggest(false)
assert(A.highlight==9 and A.results[A.highlight]==officer)
edit.scripts.OnTabPressed(edit)
assert(edit:GetText()=="Officer" and edit.focus and A.selected==C.me.guid)
edit.scripts.OnEnterPressed(edit)
assert(A.selected==officer.guid and not edit.focus and not A.dropdown:IsShown())
C.ordered=original
A:Select(C.me)
edit:SetText("no match")
edit.scripts.OnArrowPressed(edit,"DOWN")
edit.scripts.OnTabPressed(edit)
edit.scripts.OnEnterPressed(edit)
assert(A.selected==C.me.guid and edit:GetText()=="no match")
A.search:SetText("Offi")
assert(#A.results==1 and A.selected==C.me.guid and A.dropdown:IsShown())
assert(A.rows[1].icon.texture==M.SpecIcon(officer.classID,2))
assert(A.rows[1].gearCheck:IsShown())
A.rows[1]:Click()
assert(not A.dropdown:IsShown() and A.selected==officer.guid)
A.talentButton:Click()
assert(A.trees[3][2].node.rank==1)
A.talentBack:Click()
assert(A.values[8]:GetText()=="24.36%")
assert(not A.magic)
A.search:SetText("Sleeper")
assert(not A.rows[1].gearCheck:IsShown())
A.search.scripts.OnEnterPressed()
assert(not A.raw and not A.slots[1].link)
assert(not A.slots[1].qualityBorder:IsShown() and not A.slots[1].edges.TOP:IsShown())
assert(A.slots[1].scoreText:GetText()=="" and not A.profLeft:IsShown() and not A.profRight:IsShown())
A.search:SetText("missing")
assert(#A.results==0 and A.page:IsShown())
A.search.scripts.OnEscapePressed()
assert(not A.dropdown:IsShown())
A.search:SetText("Offi")
A.rows[1]:Click()
A.linkButton:Click()
assert(draft=="/g [CGT: Officer]")
local _,line=filters.CHAT_MSG_GUILD(nil,nil,draft:sub(4))
assert(line:find("|Hcgtarmory:"..officer.guid,1,true))
A:Select(C.me)
handlers.cgtarmory("cgtarmory:"..officer.guid)
advance(.1)
assert(A.selected==officer.guid)
A.search:SetText("Offi"); A.rows[1]:Click()
A.statisticsButton:Click()
assert(A.active and not A.details:IsShown() and addon.Statistics.active and not addon.Statistics.tab)
A.backButton:Click()
assert(A.details:IsShown() and A.selected==officer.guid and A.search:GetText()=="Offi")
assert(not addon.Statistics.active)
A.statisticsButton:Click()
cf:Hide()
assert(not A.active and not A.results and not addon.Statistics.active)
function ToggleCommunitiesFrame() cf:Show() end
handlers.cgtarmory("cgtarmory:"..officer.guid)
advance(.1)
assert(A.active and A.selected==officer.guid)
cf:Hide()
local num=GetNumGuildMembers
GetNumGuildMembers=function() return 0 end
cf:Show(); A.tab:Click()
A.home:Click()
assert(not C.me and A.selected==C.displayGuid and A.values[7]:GetText()=="8.00%")
GetNumGuildMembers=num
addon.UI:OpenTeams()
assert(C:SaveSlot(1,1,officer.name,officer.classID,2,0))
addon.UI:Edit(1)
assert(addon.UI.draft.spec==2 and addon.UI.rows[1].icon.texture==M.SpecIcon(officer.classID,2))
addon.UI.inspector.armory:Click()
assert(A.active and not addon.UI.active and A.selected==officer.guid and not A.hub:IsShown())
cf:Hide()
assert(not A.waitingItems and not A.rankReady and A.rankCache[C.me and C.me.guid or C.displayGuid].score)
print("Guild Armory passed, packet bytes",#packet)
