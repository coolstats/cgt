local ctx = ...
local P, C, M, cf = ctx.addon.Professions, ctx.C, ctx.M, ctx.cf
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
cf.SetDisplayMode = ctx.nativeGuard(cf.SetDisplayMode)
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show()
check(P.tab:IsVisible() and P.tab.Icon:GetTexture() == "Interface\\Icons\\Trade_Alchemy", "profession tab inherits the native frame with its own icon")
local nativeMode = cf:GetDisplayMode()
P.tab:Click()
check(P.active and P.panel:IsVisible() and cf:GetDisplayMode() == nativeMode and cf.MemberList:IsShown(),
    "profession overlay opens without changing or hiding native view state")
check(P.panel:GetFrameStrata() == "HIGH" and not ctx.addon.UI.active, "profession content covers the original roster at the correct strata")
do
    check(P.view == "recipes" and #P.matches == 425 and P.recipeBar:IsVisible(), "landing view covers the full catalogue")
    check(P.cooldownCards[1]:IsVisible() and P.cooldownCards[2]:IsVisible() and P.cooldownCards[3]:IsVisible(),
        "all cooldowns stay above recipes")
    for i, name in ipairs({"Arcanite Bar", "Mooncloth", "Cured Rugged Hide"}) do
        check(P.cooldownCards[i].title:GetText() == name, "cooldown card uses the full item name for " .. name)
    end
    check(P.rows[1].cells[2]:GetText():find("No reports") and not P.rows[1].links[1]:IsShown(), "no invented crafters")
    P.panel:SetSize(730, 430); P:Refresh()
    local D = ctx.addon.Recipes
    local function matchingMaterials(rendered, recipe)
        local plain, icons = rendered:gsub("|T[^|]+|t ", "")
        local normalized, breaks = plain:gsub("\n", ", ")
        return normalized == recipe.materials and icons == breaks + 1
    end
    local expected = {[27830]=22384,[16729]=12640,[1252348]=250599,[22757]=18262,[1292944]=273907,
        [1292938]=273901,[1306536]=279262,[1293559]=274273,[1293560]=274274,[1293561]=274275,
        [1293562]=274276,[1250799]=250350,[1250800]=250351}
    local seen, withItems = {}, 0
    for _, r in ipairs(D.list) do
        check(not seen[r.id] and D.byID[r.id] == r, "unique stable recipe IDs")
        seen[r.id] = true
        check(r.rank > 0 and r.materials:match("^%d+x ") and not r.materials:find("Item %d"), "named materials for every recipe")
        for name in r.materials:gmatch("%d+x ([^,]+)") do
            local reagent = D.reagents and D.reagents[name]
            check(reagent and reagent[1] > 0 and reagent[2]:match("^[%w_]+$"), "item and fallback texture for " .. name)
        end
        if r.item then
            check(r.texture and r.texture:find("Interface\\Icons\\", 1, true), "real output has an icon even with a cold cache")
            withItems = withItems + 1
        else
            check(r.skill == 333 and r.name:match("^Enchant "), "only direct enchants use spell art")
        end
    end
    check(withItems == 361, "all 361 item outputs mapped")
    check(D.byID[17635].materials == "20x Gromsblood, 6x Stonescale Oil, 1x Black Lotus, 1x Crystal Vial", "December raid flask reduction")
    check(D.byID[1251747].materials == "2x Dreamfoil, 1x Sungrass, 1x Crystal Vial", "potion uses the correct vial and herb count")
    check(D.byID[1252346].materials:find("10x Heavy Thorium Bar"), "reduced Enriched Thorium Helm cost")
    check(D.byID[1257495].materials:find("4x Mooncloth"), "reduced Bottomless Reagent Bag cost")
    check(D.byID[17556].skill == 129 and D.byID[17556].spell == 1244436 and D.byID[17556].materials ==
        "1x Crystal Vial, 3x Soothing Spices, 1x Golden Sansam", "First Aid potion keeps the shared key")
    for id, item in pairs(expected) do check(D.byID[id].item == item, "output item for " .. id) end
    local oldItem, oldSpell, oldItemTip, oldSpellTip = C_Item, C_Spell, GameTooltip.SetItemByID, GameTooltip.SetSpellByID
    local tooltip
    C_Item = {GetItemIconByID = function(id) return id + 1000000 end}
    C_Spell = {GetSpellTexture = function(id) return id + 2000000 end}
    GameTooltip.SetItemByID = function(_, id) tooltip = id end
    GameTooltip.SetSpellByID = function(_, id) tooltip = -id end
    for id, item in pairs(expected) do
        P.search:SetText(D.byID[id].name); P:Refresh()
        local row = P.rows[1]
        check(row.recipe.id == id and row.icons[1]:GetTexture() == item + 1000000, "use crafted item icon for " .. id)
        row.scripts.OnEnter(); row.scripts.OnLeave()
        check(tooltip == item, "item tooltip for " .. id)
    end
    P.search:SetText("crusader"); P:Refresh()
    P.rows[1].scripts.OnEnter()
    check(P.rows[1].icons[1]:GetTexture() == 2020034 and tooltip == -20034, "direct enchant shows native spell")
    local oldLine, lines = GameTooltip.AddLine, {}
    GameTooltip.AddLine = function(_, line) lines[#lines+1] = line end
    P.search:SetText("revalation"); P:Refresh()
    check(tooltip == -1248805 and #P.matches == 1 and lines[#lines]:find("8x Soul Dust") and lines[#lines]:find("2x Cerulean Dye")
        and lines[#lines]:find("4x Sulfuric Acid"), "Revelation search and updated materials under a stationary mouse")
    check(lines[#lines]:find("|T1011083:.-|t 8x Soul Dust") and lines[#lines]:find("|T1249410:.-|t 4x Sulfuric Acid"),
        "enchant materials place the correct item icon beside each quantity")
    local getIcon = C_Item.GetItemIconByID
    C_Item.GetItemIconByID = function() return 134400 end
    P.search:SetText("Grimstitch Pants"); P:Refresh()
    check(lines[#lines]:find("|TInterface\\Icons\\ability_druid_cyclone:.-|t 5x Malleable Essence of Nature")
        and matchingMaterials(lines[#lines], P.rows[1].recipe), "uncached reagents use their own icon without changing counts")
    C_Item.GetItemIconByID = getIcon
    P.search:SetText(""); P:Refresh()
    local initial = tooltip
    P.body.scripts.OnMouseWheel(nil, -1)
    check(tooltip ~= initial and tooltip == P.rows[1].recipe.item and matchingMaterials(lines[#lines], P.rows[1].recipe), "wheel changes tooltip and materials")
    P.scroll.scripts.OnValueChanged(nil, 0)
    check(tooltip == initial, "scrollbar changes tooltip without mouse motion")
    P.rows[1].scripts.OnLeave()
    do
        P.search:SetText("Grimstitch Pants"); P:Refresh()
        local row, cached, requests = P.rows[1], false, 0
        local clear, num, set = GameTooltip.ClearLines, GameTooltip.NumLines, GameTooltip.SetItemByID
        GameTooltip.ClearLines = function() lines = {} end
        GameTooltip.NumLines = function() return #lines end
        GameTooltip.SetItemByID = function(_, id) if cached then lines[1] = "Item " .. id end end
        C_Item.IsItemDataCachedByID = function() return cached end
        local function deliver(id)
            cached = true
            P.panel.scripts.OnEvent(P.panel, "ITEM_DATA_LOAD_RESULT", id, true)
        end
        C_Item.RequestLoadItemDataByID = function(id)
            requests = requests + 1
            deliver(id) -- Synchronous completion while OnEnter is still running.
        end
        row.scripts.OnEnter()
        check(#lines == 4 and lines[1] == "Item 273928" and lines[3] == "Materials per craft"
            and matchingMaterials(lines[4], row.recipe), "immediate item completion leaves exactly one Grimstitch materials section")
        row.scripts.OnLeave(); row.scripts.OnEnter()
        check(requests == 1 and #lines == 4, "cached tooltip skips the redundant item request")
        row.scripts.OnLeave()
        cached = false
        C_Item.RequestLoadItemDataByID = function() requests = requests + 1 end
        row.scripts.OnEnter()
        check(lines[1] == "Grimstitch Pants" and #lines == 4, "uncached item has one fallback and one materials section")
        deliver(273928)
        local rendered = lines
        deliver(273928)
        check(lines == rendered and #lines == 4 and lines[1] == "Item 273928", "late completion replaces the fallback just once")
        row.scripts.OnLeave()
        -- Blizzard can rebuild a cached tooltip after the row is already drawn.
        local process, setSpell = GameTooltip.ProcessInfo, GameTooltip.SetSpellByID
        local current
        GameTooltip.ProcessInfo = function(tip, info)
            current = info
            tip:ClearLines()
            tip:AddLine(info.getterName .. " " .. info.getterArgs[1])
            if info.tooltipPostCall then info.tooltipPostCall(tip) end
            tip:Show()
            return true
        end
        GameTooltip.SetItemByID = function(tip, id)
            return tip:ProcessInfo({getterName = "GetItemByID", getterArgs = {id}})
        end
        GameTooltip.SetSpellByID = function(tip, id)
            return tip:ProcessInfo({getterName = "GetSpellByID", getterArgs = {id}})
        end
        P.search:SetText(""); P:Refresh()
        row.scripts.OnEnter()
        local previous = current
        for i = 1, 25 do
            P.body.scripts.OnMouseWheel(nil, -1)
            GameTooltip:ProcessInfo(current)
            check(#lines == 4 and matchingMaterials(lines[4], row.recipe) and current.getterArgs[1] == row.recipe.item,
                "native rebuild retains a single current materials section after fast scroll " .. i)
        end
        if previous.tooltipPostCall then previous.tooltipPostCall(GameTooltip) end
        check(#lines == 4, "late callback for a recycled row cannot add stale materials")
        local owned, shown, setOwner = GameTooltip.IsOwned, GameTooltip.IsShown, GameTooltip.SetOwner
        local owner, visible = nil, true
        GameTooltip.IsOwned = function(_, frame) return owner == frame end
        GameTooltip.SetOwner = function(_, frame) owner = frame end
        GameTooltip.IsShown = function() return visible end
        row.hover = true
        P.body.scripts.OnMouseWheel(nil, -1)
        check(not owner, "leave a different visible tooltip alone")
        visible = false
        P.body.scripts.OnMouseWheel(nil, -1)
        check(owner == row and #lines == 4 and matchingMaterials(lines[4], row.recipe),
            "scroll recovers a hidden tooltip without moving the pointer")
        row.hover = nil
        GameTooltip.IsOwned, GameTooltip.IsShown, GameTooltip.SetOwner = owned, shown, setOwner
        P.search:SetText("revelation"); P:Refresh()
        GameTooltip:ProcessInfo(current)
        check(current.getterName == "GetSpellByID" and #lines == 4 and matchingMaterials(lines[4], row.recipe),
            "native spell rebuild retains enchant materials")
        row.scripts.OnLeave()
        GameTooltip:ProcessInfo(current)
        check(#lines == 1, "leaving the row stops further material updates")
        GameTooltip.ProcessInfo, GameTooltip.SetSpellByID = process, setSpell
        GameTooltip.ClearLines, GameTooltip.NumLines, GameTooltip.SetItemByID = clear, num, set
        C_Item.RequestLoadItemDataByID, C_Item.IsItemDataCachedByID = nil, nil
    end
    GameTooltip.AddLine = oldLine
    P.search:SetText("revelation"); P:Refresh()
    local oldDB = CoolGuildToolsCharacterDB
    CoolGuildToolsCharacterDB = nil
    P.rows[1].star:Click()
    local starred = CoolGuildToolsCharacterDB
    P.recipeAll:Click()
    P.recipeSort:Choose("rarity")
    check(starred.recipeFavorites[1248805] and P.rows[1].recipe.id == 1248805 and not P.rows[1].star.center:IsShown()
        and P.rows[2].recipe.quality == 4 and P.rows[2].star.center:IsShown(), "favorite pins above epic crafts even across filters")
    CoolGuildToolsCharacterDB = {}
    P.recipeSort:Choose("skill")
    check(P.rows[1].recipe.rank == 300 and P.rows[1].star.center:IsShown(), "skill sort and isolated character favorites")
    CoolGuildToolsCharacterDB = starred
    P.recipeSort:Choose("relevance")
    P.rows[1].star:Click()
    check(not next(starred.recipeFavorites) and P.rows[1].recipe.id ~= 1248805, "unstar restores order")
    CoolGuildToolsCharacterDB = oldDB
    local calls, loaded = 0, false
    C_Item.GetItemInfo = function(id)
        calls = calls + 1
        if id == 22384 and not loaded then return end
        return "Item", nil, 4, id == 22384 and 90 or 50
    end
    P.recipeSort:Choose("level")
    check(calls == 0 and P.levelTimer, "no burst of item requests on click")
    ctx.advance(1.3)
    check(calls == 361 and P.rows[1].recipe.id ~= 27830, "one level lookup per item")
    loaded = true
    P.panel.scripts.OnEvent(P.panel, "ITEM_DATA_LOAD_RESULT", 22384, true)
    ctx.advance(0.1)
    check(P.rows[1].recipe.id == 27830 and calls == 362, "uncached item joins the correct level after loading")
    P.recipeAll:Click()
    check(not P.levelTimer and not P.levels, "reset frees temporary item levels")
    C_Item.GetItemIconByID = function() return 134400 end
    C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 999 end
    P.search:SetText("persuader"); P:Refresh()
    check(P.rows[1].icons[1]:GetTexture() == 999, "instant item data replaces a question mark")
    C_Item.GetItemInfoInstant = nil
    P:Refresh()
    check(P.rows[1].icons[1]:GetTexture() == "Interface\\Icons\\inv_hammer_08", "cold cache uses the item texture")
    local oldColors = ITEM_QUALITY_COLORS
    ITEM_QUALITY_COLORS = {
        [1] = {r=1, g=1, b=1}, [2] = {r=0.12, g=1, b=0},
        [3] = {r=0, g=0.44, b=0.87}, [4] = {r=0.64, g=0.21, b=0.93},
    }
    local function verifyColor(quality)
        local row, c = P.rows[1], ITEM_QUALITY_COLORS[quality]
        for _, widget in ipairs({row.cells[1], row.qualityBorder}) do
            check(widget.color[1] == c.r and widget.color[2] == c.g and widget.color[3] == c.b,
                "recipe name and icon border reflect quality " .. quality)
        end
        check(row.qualityBorder:IsShown(), "item border visible")
    end
    for id, quality in pairs({[27830]=4, [22757]=2, [16994]=3, [17580]=1}) do
        P.search:SetText(D.byID[id].name); P:Refresh()
        verifyColor(quality)
    end
    P.search:SetText("persuader"); P:Refresh()
    C_Item.GetItemQualityByID = function(item) if item == 22384 then return 3 end end
    P.panel.scripts.OnEvent(P.panel, "ITEM_DATA_LOAD_RESULT", 18262, true)
    verifyColor(4)
    P.panel.scripts.OnEvent(P.panel, "ITEM_DATA_LOAD_RESULT", 22384, true)
    verifyColor(3)
    P.search:SetText("crusader"); P:Refresh()
    check(not P.rows[1].qualityBorder:IsShown() and P.rows[1].cells[1].color[2] == 0.855,
        "enchants clear recycled rarity styling")
    P.search:SetText("persuader"); P:Refresh()
    ITEM_QUALITY_COLORS = oldColors
    C_Item, C_Spell, GameTooltip.SetItemByID, GameTooltip.SetSpellByID = oldItem, oldSpell, oldItemTip, oldSpellTip
    P.search:SetText(""); P.recipeFilter:Choose("forever")
    check(#P.matches == 211, "Forever crafts filter")
    P.recipeFilter:Choose("raid")
    check(#P.matches == 96, "raid material crafts")
    for _, e in ipairs(P.matches) do check(e.recipe.kind == "raid", "raid filter excludes other crafts") end
    P.recipeFilter:Choose("alchemy")
    check(P.recipeSkill == 171 and #P.matches > 20, "consumables filter")
    P.search:SetText("natural flasks"); P:Refresh()
    check(#P.matches == 4, "four new flasks")
    P.recipeAll:Click()
    check(#P.matches == 425 and not P.recipeSkill and P.recipeCategory == "all", "reset clears filters and text")
    local sorted = P.matches
    P.body.scripts.OnMouseWheel(nil, -1)
    check(P.matches == sorted and P.offset == 3, "scroll reuses filtered results")
    P.body.scripts.OnMouseWheel(nil, 1)
    local fake = {guild = C.guild, me = C.me, db = M.New()}
    local packet
    local sync = ctx.addon.Sync.New(fake, function(_, payload) packet = payload; return true end,
        function() return {Cancel = function() end} end, function() return 1 end)
    local ids = {}
    for _, r in ipairs(D.list) do ids[#ids+1] = r.id end
    fake.db.recipes[C.me.guid] = table.concat(ids, ",")
    D.Share(sync, true)
    check(packet and #packet <= 255 and packet:find("v1:", 1, true), "all recipes fit one message")
    local sender = C:Resolve("Raider")
    D.Receive(sync, sender, M.Split(packet))
    check(fake.db.recipes[sender.guid] == fake.db.recipes[C.me.guid], "all recipe IDs round trip")
    D.Receive(sync, sender, {"r",C.guild,"v1:xyz"})
    D.Receive(sync, sender, {"r",C.guild,"v1:" .. string.rep("f", math.ceil(#D.list / 4))})
    check(M.Load(fake.db).recipes[sender.guid] == fake.db.recipes[C.me.guid], "invalid flags cannot replace the saved full catalogue")
    local skills = {171, 164, 333, 165, 197}
    for i, size in ipairs({61, 99, 83, 114, 67}) do
        local tile = P.tiles[i]
        check(tile:IsVisible() and tile.icon:GetTexture() == M.professionByID[skills[i]].icon, "profession tile with correct icon")
        tile:Click()
        check(#P.matches == size and tile.line:IsVisible() and P.scroll:IsShown() and not tile.count, "focused craft scrolls without a tile counter")
        for _, entry in ipairs(P.matches) do check(entry.recipe.skill == skills[i], "no unrelated recipes") end
    end
    P.tiles[5]:Click()
    check(not P.recipeSkill and #P.matches == 425, "click again restores all")
    P.recipeEdit:Click()
    check(#P.matches == 425 and P.recipeDraft, "curated checklist")
    do
        local shift, control, dress = IsShiftKeyDown, IsControlKeyDown, DressUpItemLink
        local ref, show = ItemRefTooltip, ShowUIPanel
        local inspected, triedOn, opened
        IsShiftKeyDown = function() return false end
        IsControlKeyDown = function() return true end
        DressUpItemLink = function(link)
            if link ~= "item:22384" and link ~= "item:12640" then return false end
            triedOn = link
            return true
        end
        ItemRefTooltip = {
            IsShown = function() return opened end,
            ItemRefSetHyperlink = function(_, link) inspected = link end,
        }
        ShowUIPanel = function(frame) opened = frame == ItemRefTooltip end
        local row = P.rows[1]
        for _, name in ipairs({"Persuader", "Lionheart Helm"}) do
            P.search:SetText(name); P:Refresh()
            row.scripts.OnClick(row, "LeftButton")
            check(triedOn == "item:" .. row.recipe.item and not opened and not next(P.recipeDraft.selected),
                "Ctrl alone tries on " .. name .. " in the dressing room without opening item details or editing")
        end
        triedOn = nil
        for _, name in ipairs({"Major Mana Potion", "Revelation"}) do
            P.search:SetText(name); P:Refresh()
            row.scripts.OnClick(row, "LeftButton")
            local expected = name == "Revelation" and "spell:1248805" or "item:13444"
            check(opened and inspected == expected and not triedOn and not next(P.recipeDraft.selected),
                "Ctrl-click inspects " .. name .. " without editing the checklist")
        end
        P.cooldownCards[2]:Click()
        check(inspected == "item:14342" and P.view == "recipes" and P.recipeDraft, "Ctrl-click inspects the cooldown output without navigating")
        IsShiftKeyDown = function() return true end
        IsControlKeyDown = function() return false end
        P.search:SetText("Lionheart Helm"); P:Refresh()
        row.scripts.OnClick(row, "LeftButton")
        check(inspected == "item:14342" and not triedOn and P.recipeDraft.selected[16729], "Shift alone no longer opens a preview")
        P.recipeDraft.selected[16729] = nil
        IsShiftKeyDown = function() return false end
        IsControlKeyDown = function() return true end
        DressUpItemLink = nil
        row.scripts.OnClick(row, "LeftButton")
        check(inspected == "item:12640" and not next(P.recipeDraft.selected), "unavailable dressing room falls back to item details")
        ItemRefTooltip = nil
        row.scripts.OnClick(row, "LeftButton")
        check(not next(P.recipeDraft.selected) and P.status:GetText():find("unavailable"), "unavailable preview cannot toggle a draft")
        IsShiftKeyDown, IsControlKeyDown, DressUpItemLink = shift, control, dress
        ItemRefTooltip, ShowUIPanel = ref, show
        P.search:SetText(""); P:Refresh()
    end
    local old = C_SpellBook
    C_SpellBook = {IsSpellKnown = function(id) return id == 20034 or id == 17187 or id == 1244436 end}
    P.recipeScan:Click()
    C_SpellBook = old
    check(P.recipeDraft.selected[20034] and P.recipeDraft.selected[11479] and not C.db.recipes[C.me.guid], "scan uses Arcanite craft spell and preserves wire key")
    P.search:SetText("first aid healing"); P:Refresh()
    check(#P.matches == 1 and P.rows[1].recipe.id == 17556 and P.recipeDraft.selected[17556], "First Aid potion search and scan use the same entry")
    P.rows[1]:Click()
    P.tiles[1]:Click(); P.search:SetText("arcanite"); P:Refresh()
    P.rows[1]:Click()
    P.search:SetText(""); P.tiles[2]:Click()
    P.search:SetText("lionheart"); P:Refresh()
    P.rows[1]:Click(); P.recipeEdit:Click()
    check(#P.matches == 99 and C.db.recipes[C.me.guid] == "16729,20034", "filtered edit saves the entire list")
    check(P.rows[1].recipe.id == 16729 and P.rows[1].links[1].member == C.me, "reported recipe first with its crafter")
    P.recipeAll:Click()
    local sleeper = C:Resolve("Sleeper")
    local function receive(data, name)
        C.sync:Receive(M.PREFIX, "r|" .. C.guild .. "|" .. data, "GUILD", name or sleeper.name)
    end
    receive("17635,22757,27830,20034")
    receive("20034,99999")
    receive("20034|spoof")
    P.search:SetText("flasks sleeper"); P:Refresh()
    check(#P.matches == 1 and P.rows[1].recipe.id == 17635 and P.rows[1].links[1].member == sleeper, "search cached reports, reject malformed packets")
    check(M.Load(C.db).recipes[sleeper.guid] == "17635,22757,27830,20034", "recipes survive reload")
    receive("20034", "Officer")
    P.search:SetText("crusader"); ctx.advance(0.1)
    check(#P.matches == 1 and #P.matches[1].crafters == 3 and P.rows[1].cells[4]:GetText():find("+1", 1, true), "one row groups shared crafts")
    do
        local control, ref, show = IsControlKeyDown, ItemRefTooltip, ShowUIPanel
        local inspected
        IsControlKeyDown = function() return true end
        ItemRefTooltip = {IsShown = function() return true end, SetHyperlink = function(_, link) inspected = link end}
        ShowUIPanel = nil
        P.rows[1]:Click()
        check(inspected == "spell:20034" and not P.expanded and #P.matches == 1, "Ctrl-click keeps the crafter list collapsed")
        IsControlKeyDown, ItemRefTooltip, ShowUIPanel = control, ref, show
    end
    local roster, whisper, draft = ctx.addon.Roster
    ctx.addon.Roster = {Whisper = function(_, name, message) whisper, draft = name, message end}
    P.rows[1].links[2]:Click()
    check(whisper == C:Resolve("Officer").name and draft:find("apply") and draft:find("Crusader"), "enchant whisper names the recipe")
    P.search:SetText(""); P.recipeSort:Choose("crafters")
    check(P.rows[1].recipe.id == 20034, "most reported crafters first")
    P.search:SetText("persuader"); P:Refresh()
    C_Item = {GetItemInfo = function() return "Persuader", "|Hitem:22384|h[Persuader]|h" end}
    P.rows[1].links[1]:Click()
    C_Item = oldItem
    check(whisper == sleeper.name and draft:find("craft |Hitem:22384|h[Persuader]|h", 1, true), "craft whisper includes the native item link")
    P.search:SetText("crusader"); P.recipeSort:Choose("relevance")
    ctx.addon.Roster = roster
    P.rows[1]:Click()
    check(#P.matches == 2 and P.rows[2].links[1].member == sleeper, "extra crafters expand with offline last")
    P.onlineOnly:SetChecked(true); P.onlineOnly.scripts.OnClick()
    check(#P.matches == 1 and #P.matches[1].crafters == 2 and not P.rows[2].links[1].member, "online filter releases stale links")
    P.onlineOnly:SetChecked(false); P.onlineOnly.scripts.OnClick()
    receive("-"); P.search:SetText("sleeper"); P:Refresh()
    check(#P.matches == 0 and C.db.recipes[C.me.guid] == "16729,20034", "clear only sender's report")
    P.recipeEdit:Click(); P.recipeCancel:Click()
    check(not P.recipeDraft and #P.matches == 425, "cancel restores directory")
    P.cooldownCards[1]:Click()
    check(P.view == "cooldowns" and not P.recipeBar:IsVisible(), "cooldown drill-down")
    P.recipesView:Click()
    check(P.view == "recipes" and #P.matches == 425, "one click back to recipes")
    P.membersView:Click()
    check(not P.rows[1].qualityBorder:IsShown(), "member profiles clear item borders")
end
check(#P.matches == 4, "officers can find and edit guild members who have not shared professions")
P.rows[2]:Click()
check(P.draft and P.editGuid == C:Resolve("Officer").guid and P.editorTitle:GetText():find("Officer", 1, true),
    "clicking an empty profession profile opens the named player's editor")
check(#P.matches == 1 and P.rows[1].member.guid == P.editGuid and P.rows[1].selection:IsShown()
    and P.search:GetText() == C:Resolve("Officer").name and not P.timer,
    "the clicked player is immediately visible and highlighted without waiting for a refresh timer")
P:CloseEditor()
P:Edit()
P.primary[1]:Choose(171); P.primary[2]:Choose(182)
P.skills[1]:SetText("300"); P.skills[2]:SetText("250"); P.skills[3]:SetText("225")
P:Save()
local own = C:ProfessionFor(C.me.name)
check(own and own[3] == 171 and own[4] == 300 and own[5] == 182 and own[7] == 225,
    "self editor persists both primary professions and secondary skill")
check(not P.draft and not P.editor:IsShown() and #P.matches == 1 and P.matches[1].guid == C.me.guid,
    "saving closes the editor while keeping the selected player's profile visible")
P.search:SetText("")
local raider = C:Resolve("Raider")
assert(M.MergeProfession(C.db, raider.guid, {1, C:WallTime(), 333, 300, 197, 200, 0, 0, 0}))
local sleeper = C:Resolve("Sleeper")
assert(M.MergeProfession(C.db, sleeper.guid, {1, C:WallTime(), 171, 275, 0, 0, 0, 0, 300}))
C:Changed(); ctx.advance(0.06)
check(#P.matches == 4, "directory includes known offline reports and unknown editable guild members")
check(not P.focusGuid, "clearing the search restores normal directory browsing")
P.professionFilter:Choose(333); P.offlineButton:SetChecked(false); P.offlineButton.scripts.OnClick()
P.search:SetText("nobody"); P.offset = 40
P:Edit(sleeper.name)
check(#P.matches == 1 and P.matches[1].guid == sleeper.guid and P.editGuid == sleeper.guid and P.offset == 0
    and P.filter == 0 and P.offline and P.offlineButton:GetChecked() and P.rows[1].selection:IsShown(),
    "an offline player shortcut overrides conflicting directory filters and a stale scroll offset")
check(P.editor:IsVisible() and P.primary[1].defaultText == "Alchemy" and P.skills[1]:GetText() == "275",
    "the focused offline profile's saved profession values are already open for editing")
C.ordered[#C.ordered + 1] = {name = sleeper.name .. " Jr", guid = "Player-1-00009999", rank = 4, classID = 5, online = false}
P:Refresh()
check(#P.matches == 1 and P.matches[1].guid == sleeper.guid, "player shortcuts select an exact identity even when another name contains theirs")
table.remove(C.ordered)
P:CloseEditor(); P.search:SetText(""); ctx.advance(0.06)
P.professionFilter:Choose(171)
check(#P.matches == 2, "profession filter uses declared IDs")
P.offlineButton:SetChecked(false); P.offlineButton.scripts.OnClick()
check(#P.matches == 1 and P.matches[1].guid == C.me.guid, "online filtering excludes cached offline characters")
P.professionFilter:Choose(0); P.search:SetText("Enchanting"); ctx.advance(0.06)
check(#P.matches == 1 and P.matches[1].guid == raider.guid, "directory searches by profession name")
P.search:SetText("Raider"); ctx.advance(0.06)
check(#P.matches == 1, "directory searches by player name")
P:Edit(); P.primary[1]:Choose(171); P.primary[2]:Choose(171); P:Save()
check(P.draft and C:ProfessionFor(C.me.name)[5] == 182, "duplicate primary selection is rejected without modifying saved data")
P.primary[2]:Choose(182); P.skills[1]:SetText("999"); P:Save()
check(P.draft and C:ProfessionFor(C.me.name)[4] == 300, "invalid skill levels keep the editor and saved profile intact")
P.skills[1]:SetText("299"); C:Changed(); ctx.advance(0.06)
check(P.skills[1]:GetText() == "299", "incoming updates do not overwrite an unsaved draft")
ctx.addon.UI:OpenTeams()
check(not P.active and not P.panel:IsShown() and ctx.addon.UI.active and not P.draft,
    "raid tab closes the profession overlay and drops unsaved edits")
P:Open()
check(P.active and not ctx.addon.UI.active and not ctx.addon.UI.panel:IsShown(), "profession tab closes Raid Rosters before drawing")
cf.ChatTab:Click()
check(not P.active and not P.panel:IsShown(), "native tabs close the profession overlay")
local master = C.me
C.me = raider
check(not C:CanEdit() and C:SetProfessions(333, 299, 197, 200, 0, 0, 0),
    "a non-officer can publish their own professions")
check(C:ProfessionFor(master.name)[4] == 300 and C:ProfessionFor(raider.name)[4] == 299,
    "self-profile edits never modify someone else's saved professions")
C.me = master
P:Open(); P.search:SetText(""); ctx.advance(0.06)
local officer = C:Resolve("Officer")
C.me = officer
check(C:SetRole(master.name, 2) and C:SetProfessions(333, 280, 197, 250, 0, 0, 0, raider.name),
    "the officer rank can edit other guild members' roles and professions")
check(C:ProfessionFor(raider.name)[4] == 280, "officer editing updates the target's shared ledger")
P:Edit(raider.name); P.skills[1]:SetText("279")
C.me = C:Resolve("Sleeper")
P:Save()
check(P.draft and C:ProfessionFor(raider.name)[4] == 280, "an editor opened before permission loss cannot save another player's professions")
P:CloseEditor(); P:Edit(master.name)
check(not P.draft and not C:SetProfessions(164, 300, 0, 0, 0, 0, 0, master.name),
    "members cannot open an editor or directly edit another player's professions")
C.me = master
local ownBefore = M.ProfessionDigest(C.db)
check(not C:SetProfessions(164, 300, 0, 0, 0, 0, 0, "Missing-Realm") and M.ProfessionDigest(C.db) == ownBefore,
    "an invalid target never falls back to changing the caller's own profile")
P:Edit(raider.name); P.primary[1]:Choose(202); P.skills[1]:SetText("275"); P:Save()
check(not P.draft and C:ProfessionFor(raider.name)[3] == 202 and C:ProfessionFor(master.name)[3] == 171,
    "GM can use the profession editor for another player without changing their own profile")
assert(C:SetProfessions(165, 200, 171, 275, 0, 0, 0, raider.name))
assert(C:SetProfessions(182, 280, 197, 125, 0, 0, 0, officer.name))
P:CloseEditor(); P.search:SetText(""); P:Refresh()
local raiderRow, officerRow
for _, row in ipairs(P.rows) do
    if row.member and row.member.guid == raider.guid then raiderRow = row end
    if row.member and row.member.guid == officer.guid then officerRow = row end
end
check(raiderRow.cells[2]:GetText() == "Alchemy 275" and raiderRow.cells[3]:GetText() == "Leatherworking 200"
    and raiderRow.icons[1]:GetTexture() == M.professionByID[171].icon, "two crafts render alphabetically with their correct skills and icons")
check(officerRow.cells[2]:GetText() == "Tailoring 125" and officerRow.cells[3]:GetText() == "Herbalism 280",
    "crafting takes priority over an alphabetically earlier gathering profession")
local beforeEditor = M.ProfessionDigest(C.db)
P:Edit(raider.name)
check(P.draft[3] == 171 and P.draft[4] == 275 and P.draft[5] == 165 and P.draft[6] == 200
    and P.skills[1]:GetText() == "275" and P.skills[2]:GetText() == "200",
    "the editor opens in the same display order without detaching skill fields")
check(M.ProfessionDigest(C.db) == beforeEditor and C:ProfessionFor(raider.name)[3] == 165,
    "opening a sorted editor does not rewrite or resync the underlying profile")
P.skills[1]:SetText("276"); P:Save()
local savedOrder = C:ProfessionFor(raider.name)
check(savedOrder[3] == 171 and savedOrder[4] == 276 and savedOrder[5] == 165 and savedOrder[6] == 200,
    "saving a reordered editor applies each skill to the displayed profession")
P:CloseEditor()
P:Open(); P:Edit(); P.search:SetText("pending")
cf:Hide()
check(not P.active and not P.timer and not P.matches and not P.draft and P.search:GetText() == "",
    "closing the guild window drops temporary results, draft, query and timer")
check(not P.focusGuid and not P.editGuid, "closing releases the focused player and editor identity")
for _, row in ipairs(P.rows) do check(row.member == nil, "close clears per-row member references") end
check(C:ProfessionFor(C.me.name)[4] == 300, "close retains the shared saved profession ledger")
local before = #ctx.frames
for i = 1, 50 do cf:Show(); P:Open(); cf:Hide() end
check(#ctx.frames == before, "reopening reuses the profession tab and all directory controls")
-- Exercise real Core + detector + editor together, including the reported
-- startup-only scheduling and explicit detection after clearing to None.
-- The indexed API deliberately fails as on clients
-- where only direct skill-line reads are usable.
GetProfessions = function() error("indexed professions unavailable") end
GetProfessionInfo = function() error("indexed professions unavailable") end
C_SkillInfo = {GetSkillLineInfoByID = function(id)
    if id == 202 then return {skillID = 202, rank = 270, maxRank = 300, isHeader = false} end
    if id == 186 then return {skillID = 186, rank = 300, maxRank = 300, isHeader = false} end
end}
assert(loadfile("raid_teams/ForeverRaidTeams/AutoProfessions.lua"))("ForeverRaidTeams", ctx.addon)
local A = ctx.addon.AutoProfessions
A.events.scripts.OnEvent(A.events, "PLAYER_ENTERING_WORLD")
cf:Show(); P:Open(); ctx.advance(1.5)
check(not A.timer and C:ProfessionFor(C.me.name)[3] == 202, "startup detection has finished before testing a later clear")
local read, scans = A.Read, 0
A.Read = function(...) scans = scans + 1; return read(...) end
P:Edit()
P.primary[1]:Choose(0); P.primary[2]:Choose(0)
for _, skill in ipairs(P.skills) do skill:SetText("") end
P:Save()
check(C:ProfessionFor(C.me.name)[3] == 0, "clearing own profile initially saves the requested None values")
ctx.advance(1.5)
check(C:ProfessionFor(C.me.name)[3] == 0 and scans == 0 and not A.timer,
    "clearing own professions no longer schedules automatic detection")
P:Open(); ctx.advance(1)
check(C:ProfessionFor(C.me.name)[3] == 0 and scans == 0 and not A.timer,
    "opening the Professions tab cannot start another scan after startup")
P:Edit(); P.primary[1]:Choose(0); P.primary[2]:Choose(0)
P.detectButton:Click(); ctx.advance(1)
check(P.editGuid == C.me.guid and P.primary[1].defaultText == "Engineering" and P.skills[1]:GetText() == "270",
    "Detect mine explicitly refreshes an open own editor instead of leaving a stale None draft")
check(P.rows[1].cells[2]:GetText() == "Engineering 270" and scans == 2,
    "explicit manual detection still confirms changed skills and redraws the shared directory")
local raiderBefore = M.ProfessionMessage(C.guild, raider.guid, C.db.professions[raider.guid])
P:Edit(raider.name); P.skills[1]:SetText("123")
P.detectButton:Click(); ctx.advance(1)
check(P.editGuid == raider.guid and P.skills[1]:GetText() == "123"
    and M.ProfessionMessage(C.guild, raider.guid, C.db.professions[raider.guid]) == raiderBefore,
    "Detect mine cannot overwrite another person's data or unsaved editor draft")
P:CloseEditor(); P.detectButton:Click(); cf:Hide(); ctx.advance(1)
check(not P.active and not P.draft and not P.matches and not A.onComplete,
    "closing the guild UI during detection cannot reopen it or retain the completion callback")
-- Cooldown summaries remain in Members; selecting one opens the independent
-- crafter list without touching Blizzard's roster/selection/rank controls.
C.me = master
assert(C:SetProfessions(171, 300, 197, 300, 0, 0, 0))
assert(C:SetProfessions(165, 300, 393, 300, 0, 0, 0, officer.name))
assert(C:SetProfessions(171, 300, 182, 300, 0, 0, 0, raider.name))
assert(C:SetProfessions(171, 300, 197, 300, 0, 0, 0, sleeper.name))
local now = C:CooldownTime()
assert(M.MergeCooldown(C.db, master.guid, {1, now, 0, now + 3600, -2}))
assert(M.MergeCooldown(C.db, officer.guid, {1, now, -2, -2, 0}))
assert(M.MergeCooldown(C.db, raider.guid, {1, now, now + 1800, -2, -2}))
assert(M.MergeCooldown(C.db, sleeper.guid, {1, now, 0, 0, -2}))
local unreported = {name = "Unreported-Realm", guid = "Player-1-00000111", classID = 7, rank = 4, online = true}
assert(M.MergeProfession(C.db, unreported.guid, {1, now, 171, 300, 0, 0, 0, 0, 0}))
cf:Show(); P:Open()
C.ordered[#C.ordered + 1] = unreported
C.members[unreported.name:lower()], C.byGuid[unreported.guid] = unreported, unreported
P:CloseEditor(); P.search:SetText(""); P:Refresh()
check(P.view == "recipes" and P.cooldownCards[1]:IsVisible() and P.cooldownCards[2]:IsVisible()
    and P.cooldownCards[3]:IsVisible(), "the three cooldown summaries are directly visible on reopening")
check(P.cooldownCards[1].ready == 1 and P.cooldownCards[2].ready == 0 and P.cooldownCards[3].ready == 1,
    "ready totals exclude offline estimates, unreadable reports and unlearned recipes")
P:Edit(); P.cooldownCards[1]:Click()
check(P.view == "cooldowns" and not P.draft and P.search:GetText() == "" and #P.matches == 4,
    "one card click opens its crafters and clears an editor-only player focus: " .. P.view .. "/" .. #P.matches .. "/" .. P.search:GetText())
check(P.matches[1].guid == master.guid and P.matches[2].guid == raider.guid
    and P.matches[3].guid == sleeper.guid and P.matches[4].guid == unreported.guid,
    "crafters sort Ready first, then remaining cooldown, offline estimates and unknown reports")
check(P.rows[1].cells[2]:GetText() == "Ready" and P.rows[2].cells[2]:GetText() == "30m"
    and P.rows[3].cells[2]:GetText() == "Due / estimated" and P.rows[4].cells[2]:GetText() == "Unknown",
    "all four readiness cases are readable directly in the table")
check(P.headers[2]:GetText() == "Cooldown" and P.headers[3]:GetText() == "Last report"
    and not P.rows[1].icons[1]:IsShown(), "cooldown columns are named and unused profession icons are hidden")
P.readyButton:SetChecked(true); P.readyButton.scripts.OnClick()
check(#P.matches == 1 and P.matches[1].guid == master.guid, "Ready only excludes waiting, offline and unreported crafters")
P.readyButton:SetChecked(false); P.readyButton.scripts.OnClick()
P.search:SetText("Unreported"); ctx.advance(0.1)
check(#P.matches == 1 and P.rows[1].cells[2]:GetText() == "Unknown", "cooldown lookup retains unknown members without claiming readiness")
P.search:SetText(""); P.cooldownCards[3]:Click()
check(P.cooldownService == 3 and #P.matches == 1 and P.matches[1].guid == officer.guid,
    "the hide summary selects the Salt Shaker service")
P.membersView:Click()
check(P.view == "members" and P.professionFilter:IsShown() and not P.readyButton:IsShown(),
    "the Members view retains the existing profession directory and controls")
P.cooldownCards[1]:Click(); ctx.advance(31)
check(P.rows[2].cells[2]:GetText() == "29m", "visible countdowns update locally without a new guild report")
local beforeCDFrames = #ctx.frames
for i = 1, 25 do P.cooldownCards[2]:Click(); P.membersView:Click(); P.cooldownCards[1]:Click() end
check(#ctx.frames == beforeCDFrames, "switching views reuses summary buttons and row widgets")

local apiReads = 0
IsPlayerSpell = function(id) return id == 17187 end
C_Spell = {GetSpellCooldown = function()
    apiReads = apiReads + 1; return {startTime = GetTime() - 10, duration = 7200, isEnabled = true, modRate = 1}
end}
assert(loadfile("raid_teams/ForeverRaidTeams/Cooldowns.lua"))("ForeverRaidTeams", ctx.addon)
local collector = ctx.addon.Cooldowns
collector.events.scripts.OnEvent(collector.events, "PLAYER_ENTERING_WORLD")
ctx.advance(2)
check(C.db.cooldowns[master.guid][3] > C:CooldownTime() + 7000 and P.cooldownCards[1].ready == 0,
    "real Core, collector, synchronization queue and visible summary update together")
local beforeManual = C.db.cooldowns[master.guid][1]
P.refreshCooldowns:Click(); ctx.advance(1)
check(C.db.cooldowns[master.guid][1] == beforeManual + 1
    and P.status:GetText():find("shared", 1, true), "Refresh my CDs scans and publishes the own report through the actual collector")
local beforeAPIs = apiReads
ctx.advance(31)
check(apiReads == beforeAPIs, "the visible countdown timer never polls the cooldown APIs")
P.search:SetText("pending"); cf:Hide()
check(not P.cooldownTick and not P.timer and not P.matches and not P.draft and P.search:GetText() == "",
    "closing drops the countdown timer, search, matches and editor state")
local savedCD = C.db.cooldowns[master.guid]
ctx.advance(65)
check(not P.active and C.db.cooldowns[master.guid] == savedCD and apiReads == beforeAPIs,
    "closed UI work stops while compact saved cooldown data remains")
collector.events.scripts.OnEvent(collector.events, "PLAYER_LOGOUT")
check(not collector.timer and not collector.hour, "collector logout leaves no cooldown timers")
print(("PASS professions UI: %d checks"):format(checks))
