local _, addon = ...
local C, M = addon.Core, addon.Model
local D = {list = {}, byID = {}, skills = {171, 164, 333, 165, 197}}
addon.Recipes = D

-- Forever profession tables (1.60.1.70755), https://wowforever.ninja/professions/
-- Reagent counts include client hotfixes through 1.60.1.71427 (December 17, 2026).
-- Cross-checked against https://endgametools.com/en/wow-forever/professions
-- Reagent name -> item ID and icon for a cold item cache. Shared by all recipes.
D.reagents = {
    ["Arcane Crystal"] = {12363, "inv_misc_gem_topaz_01"},
    ["Arcanite Bar"] = {12360, "inv_misc_stonetablet_05"},
    ["Arcanite Rod"] = {16206, "inv_staff_19"},
    ["Arthas' Tears"] = {8836, "inv_misc_herb_13"},
    ["Azerothian Diamond"] = {12800, "inv_misc_gem_diamond_01"},
    ["Azerothium Bar"] = {249726, "inv_ingot_livingsteel"},
    ["Bauxite"] = {249425, "inv_ore_manticytenugget"},
    ["Black Diamond"] = {11754, "inv_misc_gem_01"},
    ["Black Dragonscale"] = {15416, "inv_misc_monsterscales_07"},
    ["Black Lotus"] = {13468, "inv_misc_herb_blacklotus"},
    ["Black Pearl"] = {7971, "inv_misc_gem_pearl_01"},
    ["Black Vitriol"] = {9262, "inv_misc_gem_sapphire_03"},
    ["Blindweed"] = {8839, "inv_misc_herb_14"},
    ["Blood of Heroes"] = {12938, "inv_potion_33"},
    ["Blood of the Mountain"] = {11382, "inv_misc_gem_bloodstone_03"},
    ["Bloodvine"] = {19726, "inv_misc_herb_09"},
    ["Blue Dragonscale"] = {15415, "inv_misc_monsterscales_09"},
    ["Blue Sapphire"] = {12361, "inv_misc_gem_sapphire_02"},
    ["Bolt of Runecloth"] = {14048, "inv_fabric_purplefire_02"},
    ["Bottled Screams"] = {273131, "spell_holy_senseundead"},
    ["Brilliant Chromatic Scale"] = {12607, "inv_misc_monsterscales_17"},
    ["Cerulean Dye"] = {249409, "inv_inscription_inkcerulean01"},
    ["Cindercloth Cloak"] = {14044, "inv_misc_cape_18"},
    ["Core Leather"] = {17012, "inv_ammo_firetar"},
    ["Crystal Vial"] = {8925, "inv_potion_86"},
    ["Cured Rugged Hide"] = {15407, "inv_misc_pelt_bear_03"},
    ["Dark Iron Bar"] = {11371, "inv_ingot_mithril"},
    ["Dark Rune"] = {20520, "spell_shadow_sealofkings"},
    ["Death Lotus"] = {248822, "inv_nulllotus_void"},
    ["Demonic Rune"] = {12662, "inv_misc_rune_04"},
    ["Demonsage"] = {248821, "inv_misc_herb_heartblossom"},
    ["Dense Grinding Stone"] = {12644, "inv_stone_grindingstone_05"},
    ["Dense Stone"] = {12365, "inv_misc_stonetablet_07"},
    ["Devilsaur Leather"] = {15417, "inv_misc_pelt_03"},
    ["Dream Dust"] = {11176, "inv_enchant_dustdream"},
    ["Dreamfoil"] = {13463, "inv_misc_herb_dreamfoil"},
    ["Dreamscale"] = {20381, "inv_misc_monsterscales_11"},
    ["Elemental Air"] = {7069, "spell_nature_tranquility"},
    ["Elemental Earth"] = {7067, "inv_ore_iron_01"},
    ["Elemental Fire"] = {7068, "spell_fire_fire"},
    ["Elemental Flux"] = {18567, "spell_frost_fireresistancetotem"},
    ["Elemental Water"] = {7070, "inv_potion_03"},
    ["Enchanted Leather"] = {12810, "inv_misc_rune_05"},
    ["Enchanted Thorium Bar"] = {12655, "inv_ingot_eternium"},
    ["Essence of Air"] = {7082, "spell_nature_earthbind"},
    ["Essence of Earth"] = {7076, "spell_nature_strengthofearthtotem02"},
    ["Essence of Fire"] = {7078, "spell_fire_volcano"},
    ["Essence of Undeath"] = {12808, "spell_shadow_shadetruesight"},
    ["Essence of Water"] = {7080, "spell_nature_acid_01"},
    ["Fel Crystal"] = {248819, "inv_misc_uncutgemnormal1"},
    ["Fel Hide"] = {248824, "inv_misc_leatherscrap_13"},
    ["Fel Leather"] = {248825, "inv_misc_leatherscrap_10"},
    ["Felcloth"] = {14256, "inv_fabric_felrag"},
    ["Fiery Core"] = {17010, "spell_fire_flamebolt"},
    ["Fire Oil"] = {6371, "inv_potion_38"},
    ["Firebloom"] = {4625, "inv_misc_herb_19"},
    ["Flask of Distilled Wisdom"] = {13511, "inv_potion_97"},
    ["Flask of Supreme Power"] = {13512, "inv_potion_41"},
    ["Flask of the Titans"] = {13510, "inv_potion_62"},
    ["Frayed Abomination Stitching"] = {12735, "inv_misc_pelt_boar_ruin_03"},
    ["Frilled Lichen"] = {249399, "inv_misc_food_109_honeylichen"},
    ["Frozen Rune"] = {22682, "inv_misc_rune_09"},
    ["Ghost Dye"] = {9210, "inv_poison_mindnumbing"},
    ["Ghost Mushroom"] = {8845, "inv_mushroom_08"},
    ["Gold Bar"] = {3577, "inv_ingot_03"},
    ["Golden Pearl"] = {13926, "inv_misc_gem_pearl_04"},
    ["Golden Sansam"] = {13464, "inv_misc_herb_sansamroot"},
    ["Golem Heart"] = {273127, "inv_ore_blackrock_ore"},
    ["Grave Moss"] = {3369, "inv_misc_dust_02"},
    ["Greater Astral Essence"] = {11082, "inv_enchant_essenceastrallarge"},
    ["Greater Eternal Essence"] = {16203, "inv_enchant_essenceeternallarge"},
    ["Greater Nether Essence"] = {11175, "inv_enchant_essencenetherlarge"},
    ["Gromsblood"] = {8846, "inv_misc_herb_16"},
    ["Guardian Stone"] = {12809, "inv_stone_02"},
    ["Heart of Fire"] = {7077, "spell_fire_lavaspawn"},
    ["Heart of the Wild"] = {10286, "inv_misc_herb_08"},
    ["Heavy Scorpid Scale"] = {15408, "inv_misc_monsterscales_03"},
    ["Heavy Silithid Carapace"] = {20501, "inv_misc_monsterscales_05"},
    ["Heavy Thorium Bar"] = {251291, "item_elementiumbar"},
    ["Huge Emerald"] = {12364, "inv_misc_gem_emerald_01"},
    ["Icecap"] = {13467, "inv_misc_herb_icecap"},
    ["Illusion Dust"] = {16204, "inv_enchant_dustillusion"},
    ["Imbued Vial"] = {18256, "inv_potion_87"},
    ["Ironfeather"] = {15420, "inv_feather_05"},
    ["Ironweb Spider Silk"] = {14227, "spell_nature_web"},
    ["Jade"] = {1529, "inv_misc_gem_stone_01"},
    ["Jet Black Feather"] = {8168, "inv_feather_02"},
    ["Khadgar's Whisker"] = {3358, "inv_misc_herb_08"},
    ["Large Brilliant Shard"] = {14344, "inv_enchant_shardbrilliantlarge"},
    ["Large Glimmering Shard"] = {11084, "inv_enchant_shardglimmeringlarge"},
    ["Large Obsidian Shard"] = {22203, "inv_stone_15"},
    ["Large Opal"] = {12799, "inv_misc_gem_opal_01"},
    ["Large Radiant Shard"] = {11178, "inv_enchant_shardradientlarge"},
    ["Larval Acid"] = {18512, "inv_potion_22"},
    ["Lava Core"] = {17011, "spell_nature_earthquake"},
    ["Leaded Vial"] = {3372, "inv_potion_85"},
    ["Legionite Bar"] = {251290, "inv_blacksmithing_70_demonsteelbar"},
    ["Lesser Eternal Essence"] = {16202, "inv_enchant_essenceeternalsmall"},
    ["Lesser Nether Essence"] = {11174, "inv_enchant_essencenethersmall"},
    ["Lich's Index Finger"] = {273125, "inv_misc_bone_10"},
    ["Light Silithid Carapace"] = {20500, "inv_misc_monsterscales_14"},
    ["Living Essence"] = {12803, "spell_nature_abolishmagic"},
    ["Magenta Dye"] = {249430, "inv_inscription_inkpurple02"},
    ["Maker's Spark"] = {273128, "inv_enchant_essencecosmicgreater"},
    ["Malleable Essence of Nature"] = {274030, "ability_druid_cyclone"},
    ["Marefoil"] = {248823, "item_herbc"},
    ["Mooncloth"] = {14342, "inv_fabric_moonrag_01"},
    ["Mountain Silversage"] = {13465, "inv_misc_herb_mountainsilversage"},
    ["Nexus Crystal"] = {20725, "inv_enchant_shardnexuslarge"},
    ["Plaguebloom"] = {13466, "inv_misc_herb_plaguebloom"},
    ["Powerful Mojo"] = {12804, "spell_nature_astralrecalgroup"},
    ["Primal Bat Leather"] = {19767, "inv_misc_pelt_01"},
    ["Primal Tiger Leather"] = {19768, "inv_misc_pelt_04"},
    ["Pristine Hide"] = {249428, "inv_leatherworking_90_leatherhide"},
    ["Pristine Leather"] = {249427, "item_pristinehide"},
    ["Pristine Scale"] = {249429, "inv_misc_monsterscales_09"},
    ["Purple Lotus"] = {8831, "inv_misc_herb_17"},
    ["Pyrite"] = {249391, "inv_ore_pyrite_nugget"},
    ["Red Dragonscale"] = {15414, "inv_misc_monsterscales_15"},
    ["Righteous Orb"] = {12811, "inv_misc_gem_pearl_03"},
    ["Rosecap"] = {249424, "inv_misc_herb_talandrasrose"},
    ["Rugged Leather"] = {8170, "inv_misc_leatherscrap_02"},
    ["Rune Thread"] = {14341, "spell_shadow_antimagicshell"},
    ["Scale of Onyxia"] = {15410, "inv_misc_monsterscales_07"},
    ["Scroll of Intellect IV"] = {10308, "inv_scroll_01"},
    ["Shadow Oil"] = {3824, "inv_potion_23"},
    ["Silithid Chitin"] = {20498, "inv_misc_monsterscales_13"},
    ["Silver Ore"] = {2775, "inv_stone_16"},
    ["Simple Wood"] = {4470, "inv_tradeskillitem_01"},
    ["Skin of Shadow"] = {12753, "inv_misc_shadowegg"},
    ["Small Brilliant Shard"] = {14343, "inv_enchant_shardbrilliantsmall"},
    ["Small Obsidian Shard"] = {22202, "inv_misc_stonetablet_01"},
    ["Soothing Spices"] = {3713, "inv_misc_food_vendor_rice"},
    ["Soul Dust"] = {11083, "inv_enchant_dustsoul"},
    ["Souldarite"] = {19774, "inv_misc_gem_01"},
    ["Star Ruby"] = {7910, "inv_misc_gem_ruby_02"},
    ["Star Wood"] = {11291, "inv_tradeskillitem_03"},
    ["Stonescale Oil"] = {13423, "inv_potion_68"},
    ["Strange Dust"] = {10940, "inv_enchant_duststrange"},
    ["Stranglevine"] = {249274, "inv_herbalism_70_nightmaredreamleaf"},
    ["Stratholme Holy Water"] = {13180, "inv_potion_75"},
    ["Sulfuric Acid"] = {249410, "trade_alchemy"},
    ["Sulfuron Ingot"] = {17203, "spell_fire_sealoffire"},
    ["Sungrass"] = {8838, "inv_misc_herb_18"},
    ["Thorium Bar"] = {12359, "inv_ingot_07"},
    ["Thorium Ore"] = {10620, "inv_ore_thorium_02"},
    ["Torbernite"] = {248820, "inv_jewelcrafting_gem_34"},
    ["Truesilver Bar"] = {6037, "inv_ingot_08"},
    ["Undeath Engine"] = {273130, "inv_axe_2h_undeadguitar_c_01"},
    ["Viridian Dye"] = {249431, "inv_inscription_inkgreen01"},
    ["Warbear Leather"] = {15419, "inv_misc_pelt_bear_ruin_05"},
    ["Wicked Claw"] = {8146, "inv_misc_monsterclaw_01"},
    ["Wintersbite"] = {3819, "inv_misc_flower_03"},
}

-- Each row gives the profession, craft spell, output item, name, item texture,
-- required skill, reagents per cast, fallback quality and optional category. Enchants have no output.
-- The raid group uses Malleable Essence of Nature. Order is the v1 bitmap
-- index: append new rows only. Sort only the visible results.
-- Keep saved favorites and guild reports compatible when the actual craft
-- spell differs from the original directory (Arcanite and Major Healing Potion).
local legacyKeys = {[17187] = 11479, [1244436] = 17556}
local function add(skill, spell, item, name, texture, rank, materials, quality, kind)
    local prof = M.professionByID[skill]
    local id = legacyKeys[spell] or spell
    local search = (name .. " " .. prof.name):lower()
    if kind then search = search .. " forever" end
    if kind == "raid" then search = search .. " raid hyjal barrow deeps malleable essence of nature" end
    local r = {id = id, skill = skill, spell = spell, item = item, quality = quality, kind = kind,
        texture = texture and ("Interface\\Icons\\" .. texture),
        rank = rank, materials = materials, name = name, prof = prof, search = search}
    D.list[#D.list + 1], D.byID[id] = r, r
end
-- Original shared recipes
add(171, 17638, 13513, "Flask of Chromatic Resistance", "inv_potion_48", 300, "20x Icecap, 6x Mountain Silversage, 1x Black Lotus, 1x Crystal Vial", 1)
add(171, 17636, 13511, "Flask of Distilled Wisdom", "inv_potion_97", 300, "20x Dreamfoil, 6x Icecap, 1x Black Lotus, 1x Crystal Vial", 1)
add(171, 17637, 13512, "Flask of Supreme Power", "inv_potion_41", 300, "20x Dreamfoil, 6x Mountain Silversage, 1x Black Lotus, 1x Crystal Vial", 1)
add(171, 17635, 13510, "Flask of the Titans", "inv_potion_62", 300, "20x Gromsblood, 6x Stonescale Oil, 1x Black Lotus, 1x Crystal Vial", 1)
add(171, 17574, 13457, "Greater Fire Protection Potion", "inv_potion_24", 290, "1x Elemental Fire, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 17576, 13458, "Greater Nature Protection Potion", "inv_potion_22", 290, "1x Elemental Earth, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 17580, 13444, "Major Mana Potion", "inv_potion_76", 295, "2x Dreamfoil, 1x Icecap, 1x Crystal Vial", 1)
add(171, 17187, 12360, "Transmute: Arcanite", "inv_misc_stonetablet_05", 275, "1x Thorium Bar, 1x Arcane Crystal", 2)
add(164, 16994, 12784, "Arcanite Reaper", "inv_axe_09", 300, "20x Arcanite Bar, 6x Enchanted Leather, 2x Dense Grinding Stone", 3)
add(164, 22757, 18262, "Elemental Sharpening Stone", "inv_stone_02", 300, "2x Elemental Earth, 3x Dense Stone", 2)
add(164, 16729, 12640, "Lionheart Helm", "inv_helmet_36", 300, "80x Thorium Bar, 12x Arcanite Bar, 40x Wicked Claw, 10x Blue Sapphire, 4x Azerothian Diamond", 4)
add(164, 27830, 22384, "Persuader", "inv_hammer_08", 300, "15x Arcanite Bar, 10x Dark Iron Bar, 20x Essence of Undeath, 20x Dark Rune, 10x Devilsaur Leather, 2x Skin of Shadow", 4)
add(164, 16741, 12639, "Stronghold Gauntlets", "inv_gauntlets_30", 300, "15x Arcanite Bar, 20x Enchanted Thorium Bar, 10x Essence of Earth, 4x Blue Sapphire, 4x Large Opal", 4)
add(333, 20034, nil, "Enchant Weapon - Crusader", nil, 300, "4x Large Brilliant Shard, 2x Righteous Orb")
add(333, 22750, nil, "Enchant Weapon - Healing Power", nil, 300, "4x Large Brilliant Shard, 8x Greater Eternal Essence, 6x Living Essence, 6x Essence of Water, 1x Righteous Orb")
add(333, 22749, nil, "Enchant Weapon - Spell Power", nil, 300, "4x Large Brilliant Shard, 12x Greater Eternal Essence, 4x Essence of Fire, 4x Essence of Water, 4x Essence of Air, 2x Golden Pearl")
add(333, 20025, nil, "Enchant Chest - Greater Stats", nil, 300, "4x Large Brilliant Shard, 15x Illusion Dust, 10x Greater Eternal Essence")
add(333, 25130, 20748, "Brilliant Mana Oil", "inv_potion_100", 300, "2x Large Brilliant Shard, 3x Purple Lotus, 1x Imbued Vial", 1)
add(333, 25129, 20749, "Brilliant Wizard Oil", "inv_potion_105", 300, "2x Large Brilliant Shard, 3x Firebloom, 1x Imbued Vial", 1)
add(165, 19084, 15063, "Devilsaur Gauntlets", "inv_gauntlets_26", 265, "30x Rugged Leather, 8x Devilsaur Leather, 1x Rune Thread", 3)
add(165, 19097, 15062, "Devilsaur Leggings", "inv_pants_wolf", 290, "30x Rugged Leather, 14x Devilsaur Leather, 1x Cured Rugged Hide, 1x Rune Thread", 3)
add(165, 19093, 15138, "Onyxia Scale Cloak", "inv_misc_cape_05", 300, "1x Scale of Onyxia, 1x Cindercloth Cloak, 1x Rune Thread", 3)
add(165, 22923, 18508, "Swift Flight Bracers", "inv_bracer_05", 290, "12x Rugged Leather, 8x Larval Acid, 60x Ironfeather, 4x Cured Rugged Hide, 4x Rune Thread", 3)
add(197, 18455, 14156, "Bottomless Bag", "inv_misc_bag_13", 300, "8x Bolt of Runecloth, 2x Rune Thread, 12x Mooncloth, 2x Large Brilliant Shard, 5x Pristine Hide, 5x Pristine Scale, 8x Viridian Dye", 3)
add(197, 18445, 14155, "Mooncloth Bag", "inv_misc_bag_14", 255, "4x Bolt of Runecloth, 1x Rune Thread, 1x Mooncloth, 4x Cerulean Dye, 2x Magenta Dye, 10x Viridian Dye", 2)
add(197, 18454, 14146, "Gloves of Spell Mastery", "inv_gauntlets_06", 295, "8x Ghost Dye, 4x Huge Emerald, 6x Enchanted Leather, 4x Golden Pearl, 10x Bolt of Runecloth, 2x Rune Thread, 8x Mooncloth, 10x Viridian Dye", 4)
add(197, 24091, 19682, "Bloodvine Vest", "inv_chest_cloth_07", 300, "3x Mooncloth, 5x Bloodvine, 4x Powerful Mojo, 4x Bolt of Runecloth, 2x Ironweb Spider Silk", 3)
add(197, 24092, 19683, "Bloodvine Leggings", "inv_pants_cloth_14", 300, "4x Mooncloth, 4x Bloodvine, 4x Powerful Mojo, 4x Bolt of Runecloth, 2x Ironweb Spider Silk", 3)
add(197, 24093, 19684, "Bloodvine Boots", "inv_boots_cloth_02", 300, "3x Mooncloth, 3x Bloodvine, 4x Enchanted Leather, 4x Bolt of Runecloth, 4x Ironweb Spider Silk", 3)

-- Alchemy
add(171, 1251739, 250942, "Superior Frenzy Potion", "inv_misc_potiona6", 240, "3x Blindweed, 2x Firebloom, 1x Crystal Vial", 1, "forever")
add(171, 1251751, 250953, "Dragonfire Potion", "inv_potion_33", 245, "2x Mountain Silversage, 2x Firebloom, 1x Crystal Vial", 1, "forever")
add(171, 1244421, 246948, "Distilled Firewater", "inv_potion_92", 250, "4x Wintersbite, 1x Gromsblood, 1x Leaded Vial", 1, "forever")
add(171, 26277, 21546, "Elixir of Holy Power", "inv_potion_62", 250, "3x Fire Oil, 3x Firebloom, 1x Crystal Vial", 1)
add(171, 11476, 9264, "Elixir of Shadow Power", "inv_potion_48", 250, "2x Ghost Mushroom, 1x Crystal Vial", 1)
add(171, 1250778, 250329, "Elixir of the Phalanx", "trade_alchemy_dpotion_a25", 250, "2x Golden Sansam, 2x Sungrass, 1x Crystal Vial", 1, "forever")
add(171, 3175, 3387, "Limited Invulnerability Potion", "inv_potion_62", 250, "2x Blindweed, 1x Ghost Mushroom, 1x Crystal Vial", 1)
add(171, 11477, 9224, "Potion of Demon Slaying", "inv_potion_27", 250, "1x Gromsblood, 1x Ghost Mushroom, 1x Crystal Vial", 1)
add(171, 17552, 13442, "Mighty Rage Potion", "inv_potion_41", 255, "2x Gromsblood, 1x Crystal Vial", 1)
add(171, 1251749, 250951, "Caustic Smog Potion", "trade_alchemy_dpotion_c26", 265, "2x Ghost Mushroom, 2x Grave Moss, 1x Crystal Vial", 1, "forever")
add(171, 17632, 13503, "Alchemist's Stone", "inv_misc_orb_02", 275, "8x Essence of Fire, 8x Essence of Earth, 8x Essence of Air, 8x Essence of Water, 8x Living Essence, 2x Black Vitriol, 4x Black Lotus", 2)
add(171, 17557, 13453, "Elixir of Brute Force", "inv_potion_40", 275, "2x Gromsblood, 2x Plaguebloom, 1x Crystal Vial", 1)
add(171, 1250777, 250328, "Elixir of Cunning", "inv_potion_166", 275, "3x Dreamfoil, 1x Gromsblood, 1x Crystal Vial", 1, "forever")
add(171, 1250799, 250350, "Elixir of Ferocity", "inv_potion_161", 275, "2x Gromsblood, 1x Ghost Mushroom, 1x Crystal Vial", 1, "forever")
add(171, 1250787, 250338, "Elixir of Sages", "inv_potion_165", 275, "3x Dreamfoil, 2x Golden Sansam, 1x Crystal Vial", 1, "forever")
add(171, 1250797, 250348, "Elixir of the Whale", "inv_potion_163", 275, "2x Dreamfoil, 1x Gromsblood, 1x Crystal Vial", 1, "forever")
add(171, 24366, 20002, "Greater Dreamless Sleep Potion", "inv_potion_83", 275, "2x Dreamfoil, 1x Golden Sansam, 1x Crystal Vial", 1)
add(171, 24365, 20007, "Mageblood Elixir", "inv_potion_137", 275, "1x Dreamfoil, 2x Plaguebloom, 1x Crystal Vial", 1)
add(129, 1244436, 13446, "Major Healing Potion", "inv_potion_54", 275, "1x Crystal Vial, 3x Soothing Spices, 1x Golden Sansam", 1, "forever")
add(171, 1251748, 250950, "Potion of Venomous Blood", "inv_potion_19", 275, "3x Gromsblood, 2x Plaguebloom, 1x Crystal Vial", 1, "forever")
add(171, 1317279, 251290, "Transmute: Legionite", "inv_blacksmithing_70_demonsteelbar", 275, "1x Heavy Thorium Bar, 1x Fel Crystal", 2, "forever")
add(171, 17571, 13452, "Elixir of the Mongoose", "inv_potion_32", 280, "2x Mountain Silversage, 2x Plaguebloom, 1x Crystal Vial", 1)
add(171, 1250786, 250337, "Elixir of the Owl", "inv_potion_164", 280, "3x Dreamfoil, 2x Mountain Silversage, 1x Crystal Vial", 1, "forever")
add(171, 17570, 13455, "Greater Stoneshield Potion", "inv_potion_69", 280, "3x Stonescale Oil, 1x Thorium Ore, 1x Crystal Vial", 1)
add(171, 1251747, 250949, "Major Mender's Potion", "inv_potione_2", 280, "2x Dreamfoil, 1x Sungrass, 1x Crystal Vial", 1, "forever")
add(171, 1251753, 250955, "Potion of Beast Slaying", "inv_alchemy_80_potion02yellow", 280, "2x Gromsblood, 2x Plaguebloom, 1x Imbued Vial", 1, "forever")
add(171, 1251752, 250954, "Potion of Elemental Purging", "inv_alchemy_80_potion02blue", 280, "2x Firebloom, 2x Wintersbite, 1x Crystal Vial", 1, "forever")
add(171, 1250792, 250343, "Elixir of Nature Power", "inv_potion_97", 285, "3x Golden Sansam, 1x Sungrass, 1x Crystal Vial", 1, "forever")
add(171, 1250785, 250336, "Elixir of Wicked Regeneration", "trade_alchemy_dpotion_a22", 285, "3x Golden Sansam, 1x Dreamfoil, 1x Crystal Vial", 1, "forever")
add(171, 17573, 13454, "Greater Arcane Elixir", "inv_potion_109", 285, "2x Dreamfoil, 1x Mountain Silversage, 1x Crystal Vial", 1)
add(171, 24367, 20008, "Living Action Potion", "inv_potion_07", 285, "2x Icecap, 2x Mountain Silversage, 2x Heart of the Wild, 1x Crystal Vial", 1)
add(171, 1251734, 250937, "Major Spellblasting Potion", "inv_potione_4", 285, "2x Dreamfoil, 1x Mountain Silversage, 1x Crystal Vial", 1, "forever")
add(171, 17572, 13462, "Purification Potion", "inv_potion_31", 285, "2x Icecap, 2x Plaguebloom, 1x Crystal Vial", 1)
add(171, 17577, 13461, "Greater Arcane Protection Potion", "inv_potion_83", 290, "1x Dream Dust, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 17575, 13456, "Greater Frost Protection Potion", "inv_potion_20", 290, "1x Elemental Water, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 17579, 13460, "Greater Holy Protection Potion", "inv_potion_09", 290, "1x Elemental Air, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 17578, 13459, "Greater Shadow Protection Potion", "inv_potion_23", 290, "1x Shadow Oil, 1x Dreamfoil, 1x Crystal Vial", 1)
add(171, 1251740, 250943, "Major Frenzy Potion", "inv_potione_6", 290, "2x Plaguebloom, 2x Blindweed, 1x Crystal Vial", 1, "forever")
add(171, 24368, 20004, "Major Troll's Blood Elixir", "inv_potion_82", 290, "1x Gromsblood, 2x Plaguebloom, 1x Crystal Vial", 1)
add(171, 1263078, 279990, "Alchemy Laboratory", "10prof_portabletable_alchemy01", 300, "1x Lich's Index Finger, 1x Crystal Vial, 2x Dreamfoil", 1, "forever")
add(171, 1250800, 250351, "Elixir of the Grizzly", "inv_potion_160", 300, "2x Gromsblood, 1x Blindweed, 1x Crystal Vial", 1, "forever")
add(171, 1293559, 274273, "Flask of Natural Accuracy", "inv_potionc_5", 300, "1x Death Lotus, 12x Demonsage, 9x Golden Sansam, 1x Imbued Vial", 2, "forever")
add(171, 1293560, 274274, "Flask of Natural Aggression", "inv_potionc_1", 300, "1x Death Lotus, 18x Demonsage, 6x Mountain Silversage, 1x Imbued Vial", 2, "forever")
add(171, 1293561, 274275, "Flask of Natural Precision", "inv_potionc_3", 300, "1x Death Lotus, 12x Marefoil, 9x Dreamfoil, 1x Imbued Vial", 2, "forever")
add(171, 1293562, 274276, "Flask of Natural Swiftness", "inv_potionc_4", 300, "1x Death Lotus, 18x Marefoil, 6x Icecap, 1x Imbued Vial", 2, "forever")
add(171, 17634, 13506, "Flask of Petrification", "inv_potion_26", 300, "30x Stonescale Oil, 10x Mountain Silversage, 1x Black Lotus, 1x Crystal Vial", 1)
add(171, 22732, 18253, "Major Rejuvenation Potion", "inv_potion_47", 300, "1x Heart of the Wild, 4x Golden Sansam, 4x Dreamfoil, 1x Imbued Vial", 1)
add(171, 25146, 7068, "Transmute: Elemental Fire", "spell_fire_fire", 300, "1x Heart of Fire", 1)

-- Blacksmithing
add(164, 1297141, 275625, "Clutchlord's Grips", "inv_gauntlets_29", 285, "7x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Earth, 1x Elemental Flux", 3, "forever")
add(164, 1297138, 275622, "Goregasher Grips", "inv_gauntlets_31", 285, "7x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Fire, 1x Elemental Flux", 3, "forever")
add(164, 1297142, 275626, "Clutchlord's Support", "inv_belt_34", 290, "11x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Earth, 1x Elemental Flux", 3, "forever")
add(164, 1297139, 275623, "Goregasher Support", "inv_belt_33", 290, "11x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Fire, 1x Elemental Flux", 3, "forever")
add(164, 16724, 12633, "Whitesoul Helm", "inv_helmet_13", 290, "20x Thorium Bar, 4x Enchanted Thorium Bar, 6x Truesilver Bar, 6x Gold Bar, 2x Azerothian Diamond", 3)
add(164, 1297143, 275627, "Clutchlord's Stompers", "inv_boots_plate_07", 295, "9x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Earth, 1x Elemental Flux", 3, "forever")
add(164, 1297140, 275624, "Goregasher Stompers", "inv_boots_plate_08", 295, "9x Thorium Bar, 5x Enchanted Thorium Bar, 3x Essence of Fire, 1x Elemental Flux", 3, "forever")
add(164, 16991, 12798, "Annihilator", "inv_axe_12", 300, "40x Thorium Bar, 12x Arcanite Bar, 10x Essence of Undeath, 8x Huge Emerald, 2x Dense Grinding Stone, 4x Enchanted Leather", 3)
add(164, 16990, 12790, "Arcanite Champion", "inv_sword_39", 300, "15x Arcanite Bar, 8x Azerothian Diamond, 1x Righteous Orb, 4x Large Opal, 8x Enchanted Leather, 2x Dense Grinding Stone", 3)
add(164, 1306539, 279265, "Azerothium Legplates", "inv_pants_plate_15", 300, "3x Malleable Essence of Nature, 1x Legionite Bar, 18x Heavy Thorium Bar", 4, "raid")
add(164, 1252367, 250618, "Bagh Nakh", "inv_misc_monsterclaw_03", 300, "10x Legionite Bar, 10x Heavy Thorium Bar, 10x Azerothium Bar, 4x Star Ruby, 4x Blue Sapphire", 3, "forever")
add(164, 23638, 19166, "Black Amnesty", "inv_weapon_shortblade_12", 300, "3x Lava Core, 6x Fiery Core, 12x Arcanite Bar, 1x Blood of the Mountain, 4x Dark Iron Bar", 4)
add(164, 27589, 22194, "Black Grasp of the Destroyer", "inv_gauntlets_31", 300, "8x Large Obsidian Shard, 24x Small Obsidian Shard, 8x Enchanted Leather, 1x Flask of Supreme Power", 4)
add(164, 23639, 19167, "Blackfury", "inv_spear_08", 300, "5x Lava Core, 2x Fiery Core, 16x Arcanite Bar, 6x Dark Iron Bar", 4)
add(164, 23652, 19168, "Blackguard", "inv_sword_39", 300, "6x Lava Core, 6x Fiery Core, 10x Arcanite Bar, 6x Dark Iron Bar, 12x Guardian Stone", 4)
add(164, 16986, 12795, "Blood Talon", "inv_weapon_shortblade_27", 300, "10x Enchanted Thorium Bar, 10x Arcanite Bar, 8x Demonic Rune, 10x Star Ruby, 2x Dense Grinding Stone", 3)
add(164, 24136, 19690, "Bloodsoul Breastplate", "inv_chest_chain_14", 300, "20x Thorium Bar, 10x Souldarite, 2x Bloodvine, 2x Star Ruby", 3)
add(164, 24138, 19692, "Bloodsoul Gauntlets", "inv_gauntlets_31", 300, "12x Thorium Bar, 6x Souldarite, 2x Bloodvine, 4x Enchanted Leather", 3)
add(164, 24137, 19691, "Bloodsoul Shoulders", "inv_shoulder_15", 300, "16x Thorium Bar, 8x Souldarite, 2x Bloodvine, 1x Star Ruby", 3)
add(164, 1252350, 250601, "Breastplate of Salvation", "inv_chest_plate09", 300, "12x Legionite Bar, 80x Thorium Bar, 10x Blue Sapphire, 4x Azerothian Diamond, 20x Demonic Rune", 4, "forever")
add(164, 1252347, 250598, "Champion's Legplates", "inv_pants_plate_02", 300, "12x Legionite Bar, 20x Heavy Thorium Bar, 10x Essence of Air, 2x Flask of Supreme Power", 4, "forever")
add(164, 24399, 20039, "Dark Iron Boots", "inv_boots_chain_08", 300, "3x Lava Core, 3x Fiery Core, 4x Core Leather, 6x Dark Iron Bar", 4)
add(164, 20897, 17016, "Dark Iron Destroyer", "inv_axe_12", 300, "18x Dark Iron Bar, 12x Lava Core, 2x Blood of the Mountain, 2x Enchanted Leather", 3)
add(164, 23637, 19164, "Dark Iron Gauntlets", "inv_gauntlets_22", 300, "3x Lava Core, 5x Fiery Core, 4x Core Leather, 4x Dark Iron Bar, 2x Blood of the Mountain", 4)
add(164, 23636, 19148, "Dark Iron Helm", "inv_helmet_22", 300, "4x Lava Core, 2x Fiery Core, 4x Dark Iron Bar", 4)
add(164, 20876, 17013, "Dark Iron Leggings", "inv_pants_04", 300, "16x Dark Iron Bar, 4x Fiery Core, 6x Lava Core", 4)
add(164, 20890, 17015, "Dark Iron Reaver", "inv_sword_48", 300, "16x Dark Iron Bar, 12x Fiery Core, 2x Blood of the Mountain, 2x Enchanted Leather", 3)
add(164, 24914, 20550, "Darkrune Breastplate", "inv_chest_plate06", 300, "20x Thorium Bar, 10x Dark Rune, 10x Truesilver Bar", 3)
add(164, 24912, 20549, "Darkrune Gauntlets", "inv_gauntlets_27", 300, "12x Thorium Bar, 6x Dark Rune, 6x Truesilver Bar, 2x Enchanted Leather", 3)
add(164, 24913, 20551, "Darkrune Helm", "inv_helmet_10", 300, "16x Thorium Bar, 8x Dark Rune, 8x Truesilver Bar, 1x Black Diamond", 3)
add(164, 24139, 19693, "Darksoul Breastplate", "inv_chest_plate08", 300, "20x Thorium Bar, 14x Souldarite, 2x Large Opal", 3)
add(164, 24140, 19694, "Darksoul Leggings", "inv_pants_plate_21", 300, "18x Thorium Bar, 12x Souldarite, 2x Large Opal", 3)
add(164, 24141, 19695, "Darksoul Shoulders", "inv_shoulder_01", 300, "16x Thorium Bar, 10x Souldarite, 1x Large Opal", 3)
add(164, 16987, 12802, "Darkspear", "inv_spear_08", 300, "20x Enchanted Thorium Bar, 20x Powerful Mojo, 2x Huge Emerald, 2x Azerothian Diamond, 2x Dense Grinding Stone", 3)
add(164, 1306537, 279263, "Depleted Thorium Sabatons", "inv_boots_plate_02", 300, "2x Malleable Essence of Nature, 1x Legionite Bar, 12x Heavy Thorium Bar", 4, "raid")
add(164, 23650, 19170, "Ebon Hand", "inv_hammer_19", 300, "4x Lava Core, 7x Fiery Core, 12x Arcanite Bar, 8x Dark Iron Bar, 4x Azerothian Diamond", 4)
add(164, 16745, 12618, "Enchanted Thorium Breastplate", "inv_chest_plate10", 300, "8x Arcanite Bar, 24x Enchanted Thorium Bar, 4x Essence of Earth, 4x Essence of Water, 2x Huge Emerald, 2x Azerothian Diamond", 3)
add(164, 16742, 12620, "Enchanted Thorium Helm", "inv_helmet_02", 300, "6x Arcanite Bar, 16x Enchanted Thorium Bar, 6x Essence of Earth, 2x Large Opal, 1x Azerothian Diamond", 3)
add(164, 16744, 12619, "Enchanted Thorium Leggings", "inv_pants_04", 300, "10x Arcanite Bar, 20x Enchanted Thorium Bar, 6x Essence of Water, 2x Blue Sapphire, 1x Huge Emerald", 3)
add(164, 1252344, 250595, "Enriched Thorium Breastplate", "inv_chest_plate11", 300, "8x Legionite Bar, 16x Heavy Thorium Bar, 4x Essence of Air, 4x Essence of Fire, 4x Azerothium Bar", 3, "forever")
add(164, 1252346, 250597, "Enriched Thorium Helm", "inv_helmet_10", 300, "6x Legionite Bar, 10x Heavy Thorium Bar, 6x Essence of Fire, 3x Azerothium Bar", 3, "forever")
add(164, 1252345, 250596, "Enriched Thorium Leggings", "inv_pants_plate_10", 300, "10x Legionite Bar, 12x Heavy Thorium Bar, 6x Essence of Air, 3x Azerothium Bar", 3, "forever")
add(164, 1306536, 279262, "Evergreen Shield", "inv_shield_1h_raidhyjalc60_d_01", 300, "2x Malleable Essence of Nature, 1x Legionite Bar, 10x Heavy Thorium Bar", 4, "raid")
add(164, 20873, 16988, "Fiery Chain Shoulders", "inv_shoulder_23", 300, "16x Dark Iron Bar, 4x Fiery Core, 5x Lava Core", 4)
add(164, 1306534, 279260, "Forest Defender's Axe", "inv_axe_2h_raidhyjalc60_d_01", 300, "4x Malleable Essence of Nature, 1x Legionite Bar, 20x Heavy Thorium Bar", 4, "raid")
add(164, 16992, 12797, "Frostguard", "inv_sword_11", 300, "18x Arcanite Bar, 8x Blue Sapphire, 8x Azerothian Diamond, 4x Essence of Water, 2x Dense Grinding Stone, 4x Enchanted Leather", 3)
add(164, 1292982, 273945, "Gauntlets of Glory", "inv_glove_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 23633, 19057, "Gloves of the Dawn", "inv_gauntlets_29", 300, "2x Arcanite Bar, 10x Truesilver Bar, 1x Righteous Orb", 3)
add(164, 1292984, 273947, "Greaves of Glory", "inv_boot_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1306535, 279261, "Greenhammer", "inv_mace_1h_raidhyjalc60_d_01", 300, "2x Malleable Essence of Nature, 1x Legionite Bar, 16x Heavy Thorium Bar", 4, "raid")
add(164, 16988, 12796, "Hammer of the Titans", "inv_hammer_09", 300, "50x Thorium Bar, 15x Arcanite Bar, 4x Guardian Stone, 6x Enchanted Leather, 10x Essence of Earth", 3)
add(164, 1292986, 273949, "Handguards of Glory", "inv_glove_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 16995, 12783, "Heartseeker", "inv_sword_17", 300, "10x Arcanite Bar, 10x Enchanted Thorium Bar, 2x Enchanted Leather, 6x Star Ruby, 6x Azerothian Diamond, 6x Large Opal, 4x Dense Grinding Stone", 3)
add(164, 27585, 22197, "Heavy Obsidian Belt", "inv_belt_16", 300, "14x Small Obsidian Shard, 4x Enchanted Thorium Bar, 2x Essence of Earth", 3)
add(164, 1306538, 279264, "Heavy Thorium Gauntlets", "inv_gauntlets_28", 300, "2x Malleable Essence of Nature, 1x Legionite Bar, 14x Heavy Thorium Bar", 4, "raid")
add(164, 28244, 22671, "Icebane Bracers", "inv_bracer_07", 300, "4x Frozen Rune, 12x Thorium Bar, 2x Arcanite Bar, 2x Essence of Water", 4)
add(164, 28242, 22669, "Icebane Breastplate", "inv_chest_chain_11", 300, "7x Frozen Rune, 16x Thorium Bar, 2x Arcanite Bar, 4x Essence of Water", 4)
add(164, 28243, 22670, "Icebane Gauntlets", "inv_gauntlets_28", 300, "5x Frozen Rune, 12x Thorium Bar, 2x Arcanite Bar, 2x Essence of Water", 4)
add(164, 28463, 22764, "Ironvine Belt", "inv_belt_21", 300, "6x Enchanted Thorium Bar, 2x Living Essence", 3)
add(164, 28461, 22762, "Ironvine Breastplate", "inv_chest_plate07", 300, "12x Enchanted Thorium Bar, 2x Bloodvine, 2x Arcanite Bar, 2x Living Essence", 3)
add(164, 28462, 22763, "Ironvine Gloves", "inv_gauntlets_29", 300, "8x Enchanted Thorium Bar, 1x Bloodvine, 2x Living Essence", 3)
add(164, 1306533, 279259, "Ironwood Blade", "inv_sword_07", 300, "2x Malleable Essence of Nature, 1x Legionite Bar, 14x Heavy Thorium Bar", 4, "raid")
add(164, 27586, 22198, "Jagged Obsidian Shield", "inv_shield_22", 300, "8x Large Obsidian Shard, 24x Small Obsidian Shard, 8x Enchanted Thorium Bar, 4x Essence of Earth", 4)
add(164, 1292951, 273914, "Justice Epaulets", "inv_shoulder_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292946, 273909, "Justice Gauntlets", "inv_glove_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292950, 273913, "Justice Gloves", "inv_glove_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292948, 273911, "Justice Greaves", "inv_boot_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292954, 273917, "Justice Handguards", "inv_glove_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292945, 273908, "Justice Leggings", "inv_pant_plate_raidpaladinhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Arcanite Bar, 18x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292953, 273916, "Justice Legguards", "inv_pant_plate_raidpaladinhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Arcanite Bar, 18x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292949, 273912, "Justice Legplates", "inv_pant_plate_raidpaladinhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Arcanite Bar, 18x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292955, 273918, "Justice Pauldrons", "inv_shoulder_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292956, 273919, "Justice Sabatons", "inv_boot_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292947, 273910, "Justice Spaulders", "inv_shoulder_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292952, 273915, "Justice Treads", "inv_boot_plate_raidpaladinhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292985, 273948, "Legguards of Glory", "inv_pant_plate_raidwarriorhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Arcanite Bar, 18x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1252368, 250619, "Legionite Glaive", "inv_spear_05", 300, "15x Legionite Bar, 6x Heavy Thorium Bar, 10x Azerothium Bar, 4x Torbernite, 1x Death Lotus", 3, "forever")
add(164, 1292981, 273944, "Legplates of Glory", "inv_pant_plate_raidwarriorhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Arcanite Bar, 18x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 27588, 22195, "Light Obsidian Belt", "inv_belt_16", 300, "14x Small Obsidian Shard, 4x Enchanted Leather", 3)
add(164, 1252349, 250600, "Martyr's Legplates", "inv_pants_plate_21", 300, "12x Legionite Bar, 20x Heavy Thorium Bar, 10x Essence of Fire, 2x Flask of Distilled Wisdom", 4, "forever")
add(164, 1263073, 279955, "Master Forge", "inv_mace_1h_blacksmithing_b_01_black", 300, "1x Golem Heart, 5x Thorium Bar, 2x Rugged Leather", 1, "forever")
add(164, 16993, 12794, "Masterwork Stormhammer", "inv_hammer_04", 300, "20x Enchanted Thorium Bar, 8x Huge Emerald, 8x Large Opal, 6x Essence of Earth, 4x Enchanted Leather", 3)
add(164, 23653, 19169, "Nightfall", "inv_axe_12", 300, "8x Lava Core, 5x Fiery Core, 10x Arcanite Bar, 12x Dark Iron Bar, 4x Huge Emerald", 4)
add(164, 27590, 22191, "Obsidian Mail Tunic", "inv_chest_chain_17", 300, "15x Large Obsidian Shard, 36x Small Obsidian Shard, 12x Enchanted Leather, 10x Guardian Stone, 4x Azerothian Diamond", 4)
add(164, 1292987, 273950, "Pauldrons of Glory", "inv_shoulder_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1292988, 273951, "Sabatons of Glory", "inv_boot_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 27832, 22383, "Sageblade", "inv_sword_51", 300, "12x Arcanite Bar, 2x Nexus Crystal, 2x Flask of Supreme Power, 4x Enchanted Leather", 4)
add(164, 1292983, 273946, "Shoulders of Glory", "inv_shoulder_plate_raidwarriorhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Arcanite Bar, 12x Heavy Thorium Bar, 1x Elemental Flux", 4, "raid")
add(164, 1252348, 250599, "Stalwart Helm", "inv_helmet_22", 300, "12x Legionite Bar, 80x Thorium Bar, 10x Star Ruby, 4x Azerothian Diamond, 20x Black Pearl", 4, "forever")
add(164, 1252366, 250617, "Stormcarver", "inv_axe_04", 300, "20x Legionite Bar, 10x Azerothium Bar, 2x Dense Grinding Stone", 3, "forever")
add(164, 21161, 17193, "Sulfuron Hammer", "inv_hammer_unique_sulfuras", 300, "8x Sulfuron Ingot, 20x Dark Iron Bar, 50x Arcanite Bar, 25x Essence of Fire, 10x Blood of the Mountain, 10x Lava Core, 10x Fiery Core", 4)
add(164, 27587, 22196, "Thick Obsidian Breastplate", "inv_chest_chain_17", 300, "18x Large Obsidian Shard, 40x Small Obsidian Shard, 12x Enchanted Thorium Bar, 10x Essence of Earth, 4x Huge Emerald", 4)
add(164, 27829, 22385, "Titanic Leggings", "inv_pants_04", 300, "12x Arcanite Bar, 20x Enchanted Thorium Bar, 10x Essence of Earth, 2x Flask of the Titans", 4)

-- Enchanting
add(333, 1248650, 249385, "Brilliant Wand", "inv_wand_07", 275, "1x Greater Eternal Essence, 3x Illusion Dust, 2x Large Brilliant Shard, 1x Star Wood", 3, "forever")
add(333, 20024, nil, "Enchant Boots - Spirit", nil, 275, "2x Greater Eternal Essence, 1x Lesser Eternal Essence")
add(333, 20026, nil, "Enchant Chest - Major Stamina", nil, 275, "6x Illusion Dust, 1x Small Brilliant Shard")
add(333, 1248515, 249237, "Greater Eternal Wand", "inv_wand_14", 275, "2x Greater Eternal Essence, 1x Illusion Dust, 1x Star Wood", 2, "forever")
add(333, 25128, 20750, "Wizard Oil", "inv_potion_104", 275, "3x Illusion Dust, 2x Firebloom, 1x Crystal Vial", 1)
add(333, 1328948, nil, "Enchant Boots - Speed", nil, 280, "2x Large Radiant Shard, 8x Dream Dust, 2x Greater Nether Essence, 1x Blue Sapphire", nil, "forever")
add(333, 20016, nil, "Enchant Shield - Superior Spirit", nil, 280, "2x Greater Eternal Essence, 4x Illusion Dust")
add(333, 20015, nil, "Enchant Cloak - Superior Defense", nil, 285, "8x Illusion Dust")
add(333, 20029, nil, "Enchant Weapon - Icy Chill", nil, 285, "4x Small Brilliant Shard, 1x Essence of Water, 1x Essence of Air, 1x Icecap")
add(333, 27837, nil, "Enchant 2H Weapon - Agility", nil, 290, "10x Large Brilliant Shard, 6x Greater Eternal Essence, 14x Illusion Dust, 4x Essence of Air")
add(333, 1248668, nil, "Enchant 2H Weapon - Strength", nil, 290, "8x Large Brilliant Shard, 10x Greater Eternal Essence, 8x Illusion Dust, 4x Arcane Crystal", nil, "forever")
add(333, 23801, nil, "Enchant Bracer - Mana Regeneration", nil, 290, "16x Illusion Dust, 4x Greater Eternal Essence, 2x Essence of Water")
add(333, 20028, nil, "Enchant Chest - Major Intellect", nil, 290, "3x Greater Eternal Essence, 1x Small Brilliant Shard")
add(333, 23800, nil, "Enchant Weapon - Agility", nil, 290, "6x Large Brilliant Shard, 6x Greater Eternal Essence, 4x Illusion Dust, 2x Essence of Air")
add(333, 23799, nil, "Enchant Weapon - Strength", nil, 290, "6x Large Brilliant Shard, 6x Greater Eternal Essence, 4x Illusion Dust, 2x Essence of Earth")
add(333, 20051, 16207, "Runed Arcanite Rod", "inv_wand_09", 290, "1x Arcanite Rod, 1x Golden Pearl, 10x Illusion Dust, 4x Greater Eternal Essence, 4x Small Brilliant Shard, 2x Large Brilliant Shard", 1)
add(333, 20030, nil, "Enchant 2H Weapon - Superior Impact", nil, 295, "4x Large Brilliant Shard, 10x Illusion Dust")
add(333, 20023, nil, "Enchant Boots - Greater Agility", nil, 295, "8x Greater Eternal Essence")
add(333, 1248599, nil, "Enchant Bracer - Superior Agility", nil, 295, "3x Illusion Dust, 3x Greater Eternal Essence, 1x Large Brilliant Shard", nil, "forever")
add(333, 20010, nil, "Enchant Bracer - Superior Strength", nil, 295, "6x Illusion Dust, 6x Greater Eternal Essence")
add(333, 20013, nil, "Enchant Gloves - Greater Strength", nil, 295, "4x Greater Eternal Essence, 4x Illusion Dust")
add(333, 1294054, nil, "Enchant Gloves - Lotus Claw", nil, 295, "1x Death Lotus, 2x Small Brilliant Shard, 12x Illusion Dust, 4x Lesser Eternal Essence", nil, "forever")
add(333, 20033, nil, "Enchant Weapon - Unholy Weapon", nil, 295, "4x Large Brilliant Shard, 4x Essence of Undeath")
add(333, 1263082, 279987, "Arcane Forge", "inv_enchanting_modifiedcraftingreagent_indigo", 300, "1x Maker's Spark, 2x Large Brilliant Shard, 4x Greater Eternal Essence", 1, "forever")
add(333, 20036, nil, "Enchant 2H Weapon - Major Intellect", nil, 300, "12x Greater Eternal Essence, 2x Large Brilliant Shard")
add(333, 20035, nil, "Enchant 2H Weapon - Major Spirit", nil, 300, "12x Greater Eternal Essence, 2x Large Brilliant Shard")
add(333, 1248636, nil, "Enchant 2H Weapon - Mighty Healing Power", nil, 300, "4x Fel Crystal, 6x Greater Eternal Essence, 4x Azerothium Bar, 4x Stranglevine, 4x Nexus Crystal, 4x Torbernite", nil, "forever")
add(333, 1248607, nil, "Enchant 2H Weapon - Mighty Spell Power", nil, 300, "2x Fel Crystal, 6x Greater Eternal Essence, 4x Essence of Earth, 4x Essence of Undeath, 2x Nexus Crystal, 2x Torbernite", nil, "forever")
add(333, 1219580, nil, "Enchant 2H Weapon - Spellblasting", nil, 300, "3x Nexus Crystal, 24x Illusion Dust, 1x Blood of Heroes, 6x Purple Lotus", nil, "forever")
add(333, 1220624, nil, "Enchant Bracer - Greater Spellpower", nil, 300, "3x Greater Eternal Essence, 9x Illusion Dust, 12x Essence of Undeath, 2x Purple Lotus", nil, "forever")
add(333, 23802, nil, "Enchant Bracer - Healing Power", nil, 300, "2x Large Brilliant Shard, 20x Illusion Dust, 4x Greater Eternal Essence, 6x Living Essence")
add(333, 1248665, nil, "Enchant Bracer - Superior Deflection", nil, 300, "3x Large Brilliant Shard", nil, "forever")
add(333, 1248661, nil, "Enchant Bracer - Superior Intellect", nil, 300, "10x Greater Eternal Essence", nil, "forever")
add(333, 20011, nil, "Enchant Bracer - Superior Stamina", nil, 300, "15x Illusion Dust")
add(333, 1219587, nil, "Enchant Cloak - Agility", nil, 300, "3x Greater Eternal Essence, 9x Illusion Dust, 1x Essence of Fire", nil, "forever")
add(333, 25086, nil, "Enchant Cloak - Dodge", nil, 300, "3x Nexus Crystal, 8x Large Brilliant Shard, 8x Guardian Stone")
add(333, 25081, nil, "Enchant Cloak - Greater Fire Resistance", nil, 300, "3x Nexus Crystal, 8x Large Brilliant Shard, 4x Essence of Fire")
add(333, 25082, nil, "Enchant Cloak - Greater Nature Resistance", nil, 300, "2x Nexus Crystal, 8x Large Brilliant Shard, 4x Living Essence")
add(333, 25083, nil, "Enchant Cloak - Stealth", nil, 300, "3x Nexus Crystal, 8x Large Brilliant Shard, 2x Black Lotus")
add(333, 25084, nil, "Enchant Cloak - Subtlety", nil, 300, "4x Nexus Crystal, 6x Large Brilliant Shard, 2x Black Diamond")
add(333, 1213626, nil, "Enchant Gloves - Arcane Power", nil, 300, "2x Nexus Crystal, 5x Large Brilliant Shard, 1x Skin of Shadow", nil, "forever")
add(333, 25078, nil, "Enchant Gloves - Fire Power", nil, 300, "2x Nexus Crystal, 10x Large Brilliant Shard, 4x Essence of Fire")
add(333, 25074, nil, "Enchant Gloves - Frost Power", nil, 300, "3x Nexus Crystal, 10x Large Brilliant Shard, 4x Essence of Water")
add(333, 25079, nil, "Enchant Gloves - Healing Power", nil, 300, "3x Nexus Crystal, 8x Large Brilliant Shard, 1x Righteous Orb")
add(333, 1213622, nil, "Enchant Gloves - Holy Power", nil, 300, "2x Nexus Crystal, 5x Large Brilliant Shard, 2x Stratholme Holy Water, 1x Frayed Abomination Stitching", nil, "forever")
add(333, 1248645, nil, "Enchant Gloves - Natural Power", nil, 300, "2x Nexus Crystal, 5x Large Brilliant Shard, 4x Death Lotus", nil, "forever")
add(333, 25073, nil, "Enchant Gloves - Shadow Power", nil, 300, "3x Nexus Crystal, 10x Large Brilliant Shard, 6x Essence of Undeath")
add(333, 25080, nil, "Enchant Gloves - Superior Agility", nil, 300, "3x Nexus Crystal, 8x Large Brilliant Shard, 4x Essence of Air")
add(333, 1248640, nil, "Enchant Gloves - Superior Strength", nil, 300, "4x Nexus Crystal, 8x Greater Eternal Essence, 2x Essence of Earth", nil, "forever")
add(333, 25072, nil, "Enchant Gloves - Threat", nil, 300, "4x Nexus Crystal, 6x Large Brilliant Shard, 8x Larval Acid")
add(333, 1219579, nil, "Enchant Off-Hand - Wisdom", nil, 300, "6x Large Brilliant Shard, 18x Illusion Dust, 1x Essence of Air, 1x Essence of Water", nil, "forever")
add(333, 20032, nil, "Enchant Weapon - Lifestealing", nil, 300, "6x Large Brilliant Shard, 6x Essence of Undeath, 6x Living Essence")
add(333, 23804, nil, "Enchant Weapon - Mighty Intellect", nil, 300, "15x Large Brilliant Shard, 12x Greater Eternal Essence, 20x Illusion Dust")
add(333, 23803, nil, "Enchant Weapon - Mighty Spirit", nil, 300, "10x Large Brilliant Shard, 8x Greater Eternal Essence, 15x Illusion Dust")
add(333, 20031, nil, "Enchant Weapon - Superior Striking", nil, 300, "2x Large Brilliant Shard, 10x Greater Eternal Essence")
add(333, 1306524, 279250, "Idol of Swiftness", "ability_druid_nourish", 300, "1x Malleable Essence of Nature, 1x Nexus Crystal, 2x Greater Eternal Essence, 12x Illusion Dust", 4, "raid")
add(333, 1249128, 220606, "Idol of the Dream", "inv_relics_idolofferocity", 300, "2x Large Brilliant Shard, 4x Greater Eternal Essence, 6x Illusion Dust, 4x Viridian Dye, 2x Magenta Dye, 2x Cerulean Dye, 4x Star Wood", 3, "forever")
add(333, 1306525, 279251, "Idol of the Ursine Twins", "inv_misc_idol_04", 300, "1x Malleable Essence of Nature, 1x Nexus Crystal, 2x Greater Eternal Essence, 12x Illusion Dust", 4, "raid")
add(333, 1249152, 228175, "Libram of Holy Alacrity", "inv_relics_libramofhope", 300, "4x Large Brilliant Shard, 3x Greater Eternal Essence, 4x Illusion Dust, 4x Viridian Dye, 2x Magenta Dye, 2x Cerulean Dye, 4x Scroll of Intellect IV", 3, "forever")
add(333, 1306522, 279248, "Libram of Infusion", "inv_misc_book_13", 300, "1x Malleable Essence of Nature, 1x Nexus Crystal, 2x Greater Eternal Essence, 12x Illusion Dust", 4, "raid")
add(333, 1306521, 279247, "Steadfast Libram", "inv_relics_libramofgrace", 300, "1x Malleable Essence of Nature, 1x Nexus Crystal, 2x Greater Eternal Essence, 12x Illusion Dust", 4, "raid")
add(333, 1306520, 279246, "Torch of Light", "inv_torch_lit", 300, "2x Malleable Essence of Nature, 1x Nexus Crystal, 6x Large Brilliant Shard, 5x Lesser Eternal Essence", 4, "raid")
add(333, 1249154, 228176, "Totem of Thunder", "inv_relics_totemofrebirth", 300, "1x Large Brilliant Shard, 8x Greater Eternal Essence, 10x Illusion Dust, 4x Viridian Dye, 2x Magenta Dye, 2x Cerulean Dye, 4x Star Wood", 3, "forever")
add(333, 1306523, 279249, "Totem of Urgency", "inv_ability_totemicshaman_surgingtotem", 300, "1x Malleable Essence of Nature, 1x Nexus Crystal, 2x Greater Eternal Essence, 12x Illusion Dust", 4, "raid")

-- Leatherworking
add(165, 1297126, 275610, "Bileblister Claws", "inv_gauntlets_25", 285, "12x Rugged Leather, 3x Enchanted Leather, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(165, 1297135, 275619, "Broodwatcher's Clenchers", "inv_gauntlets_13", 285, "5x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(165, 1297129, 275613, "Hivethrasher's Claws", "inv_gauntlets_24", 285, "12x Rugged Leather, 3x Enchanted Leather, 3x Essence of Earth, 6x Rune Thread", 3, "forever")
add(165, 1297132, 275616, "Scalegut Clenchers", "inv_gauntlets_12", 285, "5x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Fire, 6x Rune Thread", 3, "forever")
add(165, 19080, 15065, "Warbear Woolies", "inv_pants_wolf", 285, "24x Rugged Leather, 14x Warbear Leather, 1x Rune Thread", 3)
add(165, 1297127, 275611, "Bileblister Girdle", "inv_belt_09", 290, "18x Rugged Leather, 3x Enchanted Leather, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(165, 19107, 15052, "Black Dragonscale Leggings", "inv_pants_03", 290, "40x Rugged Leather, 60x Black Dragonscale, 4x Enchanted Leather, 1x Cured Rugged Hide, 2x Rune Thread", 3)
add(165, 1297136, 275620, "Broodwatcher's Belt", "inv_belt_18", 290, "7x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(165, 22921, 18504, "Girdle of Insight", "inv_belt_26", 290, "12x Rugged Leather, 12x Powerful Mojo, 2x Cured Rugged Hide, 4x Rune Thread", 3)
add(165, 16728, 12636, "Helm of the Great Chief", "inv_helmet_24", 290, "60x Jet Black Feather, 40x Rugged Leather, 2x Huge Emerald, 6x Large Opal, 4x Enchanted Leather, 1x Rune Thread", 3)
add(165, 1297130, 275614, "Hivethrasher's Girdle", "inv_belt_15", 290, "18x Rugged Leather, 3x Enchanted Leather, 3x Essence of Earth, 6x Rune Thread", 3, "forever")
add(165, 19095, 15059, "Living Breastplate", "inv_chest_plate07", 290, "16x Rugged Leather, 8x Living Essence, 2x Mooncloth, 1x Cured Rugged Hide, 2x Rune Thread", 3)
add(165, 22922, 18506, "Mongoose Boots", "inv_boots_08", 290, "12x Rugged Leather, 6x Essence of Air, 4x Black Diamond, 2x Cured Rugged Hide, 4x Rune Thread", 3)
add(165, 19054, 15047, "Red Dragonscale Breastplate", "inv_chest_chain_06", 290, "40x Rugged Leather, 30x Red Dragonscale, 1x Rune Thread", 3)
add(165, 1297133, 275617, "Scalegut Belt", "inv_belt_20", 290, "7x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Fire, 6x Rune Thread", 3, "forever")
add(165, 26279, 21278, "Stormshroud Gloves", "inv_gauntlets_05", 290, "6x Enchanted Leather, 4x Essence of Water, 4x Essence of Air, 2x Cured Rugged Hide, 2x Ironweb Spider Silk", 3)
add(165, 1297128, 275612, "Bileblister Boots", "inv_boots_06", 295, "15x Rugged Leather, 3x Enchanted Leather, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(165, 1297137, 275621, "Broodwatcher's Treaders", "inv_boots_chain_12", 295, "6x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(165, 20853, 16982, "Corehound Boots", "inv_boots_07", 295, "20x Core Leather, 6x Fiery Core, 2x Lava Core, 2x Rune Thread", 4)
add(165, 23706, 19058, "Golden Mantle of the Dawn", "inv_shoulder_26", 295, "8x Enchanted Leather, 4x Living Essence, 4x Guardian Stone, 2x Cured Rugged Hide, 2x Rune Thread", 3)
add(165, 23629, 19048, "Heavy Timbermaw Boots", "inv_boots_chain_10", 295, "6x Essence of Earth, 20x Rugged Leather, 6x Living Essence, 1x Rune Thread", 3)
add(165, 1297131, 275615, "Hivethrasher's Boots", "inv_boots_07", 295, "15x Rugged Leather, 3x Enchanted Leather, 3x Essence of Earth, 6x Rune Thread", 3, "forever")
add(165, 16746, 12641, "Invulnerable Mail", "inv_chest_chain_07", 295, "6x Huge Emerald, 6x Azerothian Diamond, 30x Enchanted Leather, 2x Rune Thread, 20x Pristine Leather, 10x Pristine Scale", 4)
add(165, 1297134, 275618, "Scalegut Treaders", "inv_boots_chain_11", 295, "6x Heavy Scorpid Scale, 3x Enchanted Leather, 3x Essence of Fire, 6x Rune Thread", 3, "forever")
add(165, 23704, 19049, "Timbermaw Brawlers", "inv_gauntlets_26", 295, "8x Enchanted Leather, 6x Powerful Mojo, 6x Living Essence, 2x Cured Rugged Hide, 2x Ironweb Spider Silk", 3)
add(165, 20855, 16984, "Black Dragonscale Boots", "inv_boots_plate_09", 300, "6x Enchanted Leather, 30x Black Dragonscale, 4x Fiery Core, 3x Lava Core, 2x Rune Thread", 4)
add(165, 1254968, 252605, "Black Dragonscale Helm", "inv_helmet_09", 300, "20x Rugged Leather, 40x Black Dragonscale, 12x Enchanted Leather, 4x Cured Rugged Hide, 10x Pristine Scale, 2x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 24124, 19688, "Blood Tiger Breastplate", "inv_chest_leather_07", 300, "35x Primal Tiger Leather, 2x Bloodvine, 3x Cured Rugged Hide, 3x Rune Thread", 3)
add(165, 24125, 19689, "Blood Tiger Shoulders", "inv_shoulder_23", 300, "25x Primal Tiger Leather, 2x Bloodvine, 3x Cured Rugged Hide, 3x Rune Thread", 3)
add(165, 1254969, 252604, "Blue Dragonscale Helm", "inv_helmet_09", 300, "20x Rugged Leather, 40x Blue Dragonscale, 12x Enchanted Leather, 6x Cured Rugged Hide, 10x Pristine Scale, 2x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 28474, 22761, "Bramblewood Belt", "inv_belt_17", 300, "4x Enchanted Leather, 2x Living Essence, 1x Cured Rugged Hide", 3)
add(165, 28473, 22760, "Bramblewood Boots", "inv_boots_cloth_04", 300, "6x Enchanted Leather, 2x Larval Acid, 2x Living Essence, 2x Cured Rugged Hide", 3)
add(165, 28472, 22759, "Bramblewood Helm", "inv_helmet_58", 300, "12x Enchanted Leather, 2x Bloodvine, 2x Living Essence, 2x Cured Rugged Hide", 3)
add(165, 22926, 18509, "Chromatic Cloak", "inv_misc_cape_02", 300, "30x Rugged Leather, 12x Brilliant Chromatic Scale, 30x Black Dragonscale, 30x Red Dragonscale, 5x Cured Rugged Hide, 8x Rune Thread", 4)
add(165, 23708, 19157, "Chromatic Gauntlets", "inv_gauntlets_22", 300, "5x Fiery Core, 2x Lava Core, 4x Core Leather, 4x Brilliant Chromatic Scale, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 22727, 18251, "Core Armor Kit", "inv_misc_armorkit_05", 300, "3x Core Leather, 2x Rune Thread", 3)
add(165, 23709, 19162, "Corehound Belt", "inv_belt_24", 300, "8x Fiery Core, 12x Core Leather, 10x Enchanted Leather, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 1255015, 252483, "Dawn Armor", "inv_chest_leather_08", 300, "6x Enchanted Leather, 10x Guardian Stone, 20x Essence of Water, 10x Pristine Scale, 4x Cured Rugged Hide, 10x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 24703, 20380, "Dreamscale Breastplate", "inv_chest_plate08", 300, "12x Enchanted Leather, 6x Dreamscale, 4x Living Essence, 4x Cured Rugged Hide, 6x Ironweb Spider Silk", 4)
add(165, 1306528, 279254, "Elderwild Pants", "inv_pants_cloth_08", 300, "3x Malleable Essence of Nature, 2x Fel Hide, 18x Fel Leather", 4, "raid")
add(165, 1306526, 279252, "Elderwild Waistcord", "inv_belt_leather_raiddruidhyjalc60_d_01", 300, "2x Malleable Essence of Nature, 1x Fel Hide, 12x Fel Leather", 4, "raid")
add(165, 1306529, 279255, "Eternity Pauldrons", "inv_shoulder_10", 300, "2x Malleable Essence of Nature, 1x Fel Hide, 12x Fel Leather", 4, "raid")
add(165, 1292968, 273931, "Grimstitch Boots", "inv_boot_leather_raidroguehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292966, 273929, "Grimstitch Gloves", "inv_glove_leather_raidroguehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292965, 273928, "Grimstitch Pants", "inv_pant_leather_raidroguehyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292967, 273930, "Grimstitch Spaulders", "inv_shoulder_leather_raidroguehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292932, 273895, "Grovekeeper Boots", "inv_boot_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292934, 273897, "Grovekeeper Gauntlets", "inv_glove_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292921, 273885, "Grovekeeper Grips", "inv_glove_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292930, 273893, "Grovekeeper Handguards", "inv_glove_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292925, 273888, "Grovekeeper Kilt", "inv_pant_leather_raiddruidhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292933, 273896, "Grovekeeper Leggings", "inv_pant_leather_raiddruidhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292929, 273892, "Grovekeeper Legguards", "inv_pant_leather_raiddruidhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292927, 273890, "Grovekeeper Mantle", "inv_shoulder_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292926, 273889, "Grovekeeper Mitts", "inv_glove_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292931, 273894, "Grovekeeper Pauldrons", "inv_shoulder_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292928, 273891, "Grovekeeper Sandals", "inv_boot_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292923, 273886, "Grovekeeper Shoulderpads", "inv_shoulder_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292935, 273898, "Grovekeeper Spaulders", "inv_shoulder_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292924, 273887, "Grovekeeper Stompers", "inv_boot_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292936, 273899, "Grovekeeper Treads", "inv_boot_leather_raiddruidhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292920, 273884, "Grovekeeper Trousers", "inv_pant_leather_raiddruidhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 22927, 18510, "Hide of the Wild", "inv_misc_cape_01", 300, "30x Rugged Leather, 12x Living Essence, 10x Essence of Water, 8x Larval Acid, 3x Cured Rugged Hide, 8x Rune Thread", 4)
add(165, 28224, 22665, "Icy Scale Bracers", "inv_bracer_07", 300, "4x Frozen Rune, 16x Heavy Scorpid Scale, 2x Essence of Water, 2x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 28222, 22664, "Icy Scale Breastplate", "inv_chest_plate09", 300, "7x Frozen Rune, 24x Heavy Scorpid Scale, 2x Essence of Water, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 28223, 22666, "Icy Scale Gauntlets", "inv_gauntlets_28", 300, "5x Frozen Rune, 16x Heavy Scorpid Scale, 2x Essence of Water, 3x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 1255012, 252486, "Ironfeather Leggings", "inv_pants_leather_26", 300, "20x Rugged Leather, 120x Ironfeather, 4x Jade, 2x Cured Rugged Hide, 4x Rune Thread, 10x Pristine Scale, 20x Fel Leather", 4, "forever")
add(165, 23707, 19149, "Lava Belt", "inv_belt_32", 300, "5x Lava Core, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 1255016, 252561, "Living Crown", "inv_helmet_32", 300, "20x Rugged Leather, 20x Living Essence, 20x Essence of Water, 10x Pristine Scale, 4x Cured Rugged Hide, 10x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 23710, 19163, "Molten Belt", "inv_belt_13", 300, "2x Fiery Core, 7x Lava Core, 6x Essence of Earth, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 20854, 16983, "Molten Helm", "inv_helmet_08", 300, "15x Core Leather, 3x Fiery Core, 6x Lava Core, 2x Rune Thread", 4)
add(165, 1306531, 279257, "Mourning Handguards", "inv_gauntlets_11", 300, "2x Malleable Essence of Nature, 1x Fel Hide, 12x Fel Leather", 4, "raid")
add(165, 19106, 15141, "Onyxia Scale Breastplate", "inv_chest_plate06", 300, "40x Rugged Leather, 12x Scale of Onyxia, 60x Black Dragonscale, 2x Rune Thread", 4)
add(165, 1306527, 279253, "Outlaw's Collar", "inv_misc_bandana_03", 300, "3x Malleable Essence of Nature, 2x Fel Hide, 22x Fel Leather", 4, "raid")
add(165, 28221, 22663, "Polar Bracers", "inv_bracer_07", 300, "4x Frozen Rune, 12x Enchanted Leather, 2x Essence of Water, 2x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 28220, 22662, "Polar Gloves", "inv_gauntlets_06", 300, "5x Frozen Rune, 12x Enchanted Leather, 2x Essence of Water, 3x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 28219, 22661, "Polar Tunic", "inv_chest_cloth_08", 300, "7x Frozen Rune, 16x Enchanted Leather, 2x Essence of Water, 4x Cured Rugged Hide, 4x Ironweb Spider Silk", 4)
add(165, 24123, 19687, "Primal Batskin Bracers", "inv_bracer_07", 300, "8x Primal Bat Leather, 3x Cured Rugged Hide, 4x Living Essence, 3x Rune Thread", 3)
add(165, 24122, 19686, "Primal Batskin Gloves", "inv_gauntlets_31", 300, "10x Primal Bat Leather, 4x Cured Rugged Hide, 4x Living Essence, 3x Rune Thread", 3)
add(165, 24121, 19685, "Primal Batskin Jerkin", "inv_chest_leather_03", 300, "14x Primal Bat Leather, 5x Cured Rugged Hide, 4x Living Essence, 4x Rune Thread", 3)
add(165, 1254967, 252606, "Pristine Scorpid Leggings", "inv_pants_mail_36", 300, "20x Rugged Leather, 40x Heavy Scorpid Scale, 12x Enchanted Leather, 4x Cured Rugged Hide, 10x Pristine Scale, 2x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 1254970, 252603, "Red Dragonscale Leggings", "inv_pants_mail_09", 300, "20x Rugged Leather, 40x Red Dragonscale, 12x Enchanted Leather, 4x Cured Rugged Hide, 10x Pristine Scale, 2x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 24849, 20476, "Sandstalker Bracers", "inv_bracer_12", 300, "1x Heavy Silithid Carapace, 20x Silithid Chitin, 2x Larval Acid", 3)
add(165, 24851, 20478, "Sandstalker Breastplate", "inv_chest_plate07", 300, "3x Heavy Silithid Carapace, 40x Silithid Chitin, 2x Larval Acid, 2x Cured Rugged Hide", 3)
add(165, 24850, 20477, "Sandstalker Gauntlets", "inv_gauntlets_11", 300, "2x Heavy Silithid Carapace, 30x Silithid Chitin, 2x Larval Acid, 1x Cured Rugged Hide", 3)
add(165, 1263079, 279945, "Sewing Machine", "inv_tailoring_modifiedcraftingreagent_orange", 300, "1x Undeath Engine, 5x Rugged Leather, 1x Rune Thread", 1, "forever")
add(165, 22928, 18511, "Shifting Cloak", "inv_misc_cape_20", 300, "30x Rugged Leather, 12x Essence of Air, 4x Skin of Shadow, 8x Guardian Stone, 4x Cured Rugged Hide, 8x Rune Thread", 4)
add(165, 1299917, 276541, "Spiritcaller Boots", "inv_misc_desecrated_mailboots", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292975, 273938, "Spiritcaller Epaulets", "inv_shoulder_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292974, 273937, "Spiritcaller Gauntlets", "inv_glove_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1299915, 276539, "Spiritcaller Gloves", "inv_misc_desecrated_mailglove", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292976, 273939, "Spiritcaller Greaves", "inv_boot_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292970, 273933, "Spiritcaller Grips", "inv_glove_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1299914, 276538, "Spiritcaller Kilt", "inv_misc_desecrated_mailpants", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292969, 273932, "Spiritcaller Leggings", "inv_pant_mail_raidshamanhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1299916, 276540, "Spiritcaller Mantle", "inv_misc_desecrated_mailshoulder", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292973, 273936, "Spiritcaller Pants", "inv_pant_mail_raidshamanhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292971, 273934, "Spiritcaller Spaulders", "inv_shoulder_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292972, 273935, "Spiritcaller Treads", "inv_boot_mail_raidshamanhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 24846, 20481, "Spitfire Bracers", "inv_bracer_05", 300, "1x Light Silithid Carapace, 20x Silithid Chitin, 2x Essence of Fire", 3)
add(165, 24848, 20479, "Spitfire Breastplate", "inv_chest_leather_02", 300, "3x Light Silithid Carapace, 40x Silithid Chitin, 2x Essence of Fire, 2x Cured Rugged Hide", 3)
add(165, 24847, 20480, "Spitfire Gauntlets", "inv_gauntlets_11", 300, "2x Light Silithid Carapace, 30x Silithid Chitin, 2x Essence of Fire, 1x Cured Rugged Hide", 3)
add(165, 1255014, 252484, "Timbermaw Tunic", "inv_chest_fur", 300, "6x Enchanted Leather, 20x Powerful Mojo, 20x Living Essence, 10x Pristine Scale, 4x Cured Rugged Hide, 10x Rune Thread, 20x Fel Leather", 4, "forever")
add(165, 1306530, 279256, "Tranquil Wristguards", "inv_bracer_02", 300, "1x Malleable Essence of Nature, 1x Fel Hide, 10x Fel Leather", 4, "raid")
add(165, 1255013, 252485, "Warbear Helm", "inv_helmet_31", 300, "20x Rugged Leather, 20x Warbear Leather, 4x Rune Thread, 2x Cured Rugged Hide, 10x Pristine Scale, 20x Fel Leather", 4, "forever")
add(165, 1306532, 279258, "Wild Leather Armor Kit", "inv_10_inscription_runedwrithebark_color1", 300, "22x Fel Leather, 3x Rune Thread", 3, "forever")
add(165, 1292938, 273901, "Wildstalker's Gauntlets", "inv_glove_mail_raidhunterhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292940, 273903, "Wildstalker's Greaves", "inv_boot_mail_raidhunterhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292937, 273900, "Wildstalker's Legguards", "inv_pant_mail_raidhunterhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 4x Cured Rugged Hide, 24x Fel Leather, 8x Rune Thread", 4, "raid")
add(165, 1292939, 273902, "Wildstalker's Spaulders", "inv_shoulder_l_mail_raidhunterhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Cured Rugged Hide, 18x Fel Leather, 8x Rune Thread", 4, "raid")

-- Tailoring
add(197, 22902, 18486, "Mooncloth Robe", "inv_chest_cloth_04", 275, "6x Bolt of Runecloth, 4x Mooncloth, 2x Golden Pearl, 2x Rune Thread", 3)
add(197, 18448, 14139, "Mooncloth Shoulders", "inv_shoulder_02", 275, "5x Bolt of Runecloth, 5x Mooncloth, 1x Rune Thread", 3)
add(197, 22870, 18413, "Cloak of Warding", "inv_misc_cape_06", 280, "12x Bolt of Runecloth, 4x Guardian Stone, 1x Arcanite Bar, 2x Rune Thread", 3)
add(197, 22867, 18407, "Felcloth Gloves", "inv_gauntlets_19", 280, "12x Bolt of Runecloth, 20x Felcloth, 6x Demonic Rune, 8x Essence of Undeath, 2x Rune Thread", 3)
add(197, 22868, 18408, "Inferno Gloves", "inv_gauntlets_19", 280, "12x Bolt of Runecloth, 10x Essence of Fire, 2x Star Ruby, 2x Rune Thread", 3)
add(197, 18452, 14140, "Mooncloth Circlet", "inv_misc_bandana_01", 280, "4x Bolt of Runecloth, 6x Mooncloth, 1x Azerothian Diamond, 2x Enchanted Leather, 2x Rune Thread", 3)
add(197, 22869, 18409, "Mooncloth Gloves", "inv_gauntlets_17", 280, "12x Bolt of Runecloth, 6x Mooncloth, 2x Golden Pearl, 2x Rune Thread", 3)
add(197, 26086, 21341, "Felcloth Bag", "inv_misc_bag_felclothbag", 285, "12x Felcloth, 6x Enchanted Leather, 2x Dark Rune, 4x Ironweb Spider Silk", 3)
add(197, 24902, 20539, "Runed Stygian Belt", "inv_belt_14", 285, "2x Bolt of Runecloth, 6x Dark Rune, 2x Felcloth, 2x Enchanted Leather, 2x Ironweb Spider Silk", 3)
add(197, 24903, 20537, "Runed Stygian Boots", "inv_boots_05", 285, "4x Bolt of Runecloth, 6x Dark Rune, 4x Felcloth, 2x Enchanted Leather, 2x Ironweb Spider Silk", 3)
add(197, 24901, 20538, "Runed Stygian Leggings", "inv_pants_cloth_05", 285, "6x Bolt of Runecloth, 8x Dark Rune, 6x Felcloth, 2x Ironweb Spider Silk", 3)
add(197, 1297123, 275607, "Swarmtender's Gloves", "inv_gauntlets_17", 285, "4x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(197, 1297120, 275604, "Venomspew Gloves", "inv_gauntlets_18", 285, "4x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(197, 23665, 19059, "Argent Shoulders", "inv_shoulder_13", 290, "5x Mooncloth, 2x Guardian Stone, 2x Ironweb Spider Silk", 3)
add(197, 23663, 19050, "Mantle of the Timbermaw", "inv_shoulder_19", 290, "5x Mooncloth, 5x Essence of Earth, 5x Living Essence, 2x Ironweb Spider Silk", 3)
add(197, 1297124, 275608, "Swarmtender's Cord", "inv_belt_03", 290, "6x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(197, 1297121, 275605, "Venomspew Cord", "inv_belt_25", 290, "6x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(197, 22866, 18405, "Belt of the Archmage", "inv_belt_31", 295, "10x Essence of Fire, 10x Essence of Water, 8x Ghost Dye, 16x Bolt of Runecloth, 6x Rune Thread, 8x Mooncloth, 4x Large Brilliant Shard, 10x Viridian Dye", 4)
add(197, 18457, 14152, "Robe of the Archmage", "inv_chest_cloth_38", 295, "8x Essence of Earth, 8x Essence of Fire, 8x Essence of Water, 8x Essence of Air, 12x Bolt of Runecloth, 2x Rune Thread, 10x Viridian Dye", 4)
add(197, 18458, 14153, "Robe of the Void", "inv_chest_cloth_51", 295, "8x Essence of Fire, 20x Demonic Rune, 8x Essence of Undeath, 12x Bolt of Runecloth, 40x Felcloth, 2x Rune Thread, 10x Viridian Dye", 4)
add(197, 1297125, 275609, "Swarmtender's Footpads", "inv_boots_cloth_01", 295, "5x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Water, 6x Rune Thread", 3, "forever")
add(197, 18456, 14154, "Truefaith Vestments", "inv_chest_cloth_31", 295, "8x Ghost Dye, 2x Righteous Orb, 2x Golden Pearl, 12x Bolt of Runecloth, 2x Rune Thread, 8x Mooncloth, 10x Viridian Dye", 4)
add(197, 1297122, 275606, "Venomspew Footpads", "inv_boots_cloth_04", 295, "5x Bolt of Runecloth, 1x Small Brilliant Shard, 3x Essence of Air, 6x Rune Thread", 3, "forever")
add(197, 1292964, 273927, "Boots of Conviction", "inv_boot_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1257495, 254139, "Bottomless Reagent Bag", "inv_misc_bag_01", 300, "8x Bolt of Runecloth, 4x Mooncloth, 2x Large Brilliant Shard, 5x Pristine Leather, 2x Rune Thread, 5x Pristine Hide, 5x Pristine Scale", 1, "forever")
add(197, 1306544, 279270, "Cloak of Earth and Sky", "inv_misc_cape_13", 300, "1x Malleable Essence of Nature, 1x Mooncloth, 5x Bolt of Runecloth", 4, "raid")
add(197, 26087, 21342, "Core Felcloth Bag", "inv_misc_bag_corefelclothbag", 300, "20x Felcloth, 16x Core Leather, 8x Bloodvine, 4x Essence of Fire, 4x Ironweb Spider Silk", 4)
add(197, 1292980, 273943, "Demonheart Boots", "inv_boot_cloth_raidwarlockhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292978, 273941, "Demonheart Gloves", "inv_glove_cloth_raidwarlockhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292977, 273940, "Demonheart Leggings", "inv_pant_cloth_raidwarlockhyjalc60_d_01", 300, "5x Malleable Essence of Nature, 3x Mooncloth, 22x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292979, 273942, "Demonheart Spaulders", "inv_shoulder_cloth_raidwarlockhyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1306543, 279269, "Fel Cape", "inv_misc_cape_01", 300, "1x Malleable Essence of Nature, 1x Mooncloth, 5x Bolt of Runecloth", 4, "raid")
add(197, 1306545, 279271, "Felblood Soul Bag", "inv_misc_bag_corefelclothbag", 300, "8x Felcloth, 6x Bolt of Runecloth", 4, "forever")
add(197, 20849, 16979, "Flarecore Gloves", "inv_gauntlets_26", 300, "8x Bolt of Runecloth, 6x Fiery Core, 4x Essence of Fire, 2x Enchanted Leather, 2x Rune Thread", 4)
add(197, 23667, 19165, "Flarecore Leggings", "inv_pants_06", 300, "8x Mooncloth, 5x Fiery Core, 3x Lava Core, 10x Essence of Fire, 4x Ironweb Spider Silk", 4)
add(197, 20848, 16980, "Flarecore Mantle", "inv_shoulder_23", 300, "12x Bolt of Runecloth, 4x Fiery Core, 4x Lava Core, 6x Enchanted Leather, 2x Rune Thread", 4)
add(197, 23666, 19156, "Flarecore Robe", "inv_chest_cloth_18", 300, "10x Mooncloth, 2x Fiery Core, 3x Lava Core, 6x Essence of Fire, 4x Ironweb Spider Silk", 4)
add(197, 22759, 18263, "Flarecore Wraps", "inv_bracer_09", 300, "6x Mooncloth, 8x Fiery Core, 2x Essence of Fire, 6x Enchanted Leather, 4x Rune Thread", 4)
add(197, 28210, 22660, "Gaea's Embrace", "inv_misc_cape_17", 300, "1x Bloodvine, 2x Mooncloth, 4x Living Essence, 4x Ironweb Spider Silk", 3)
add(197, 28208, 22658, "Glacial Cloak", "inv_misc_cape_16", 300, "5x Frozen Rune, 4x Bolt of Runecloth, 2x Essence of Water, 4x Ironweb Spider Silk", 4)
add(197, 28205, 22654, "Glacial Gloves", "inv_gauntlets_06", 300, "5x Frozen Rune, 4x Bolt of Runecloth, 4x Essence of Water, 4x Ironweb Spider Silk", 4)
add(197, 28207, 22652, "Glacial Vest", "inv_chest_cloth_08", 300, "7x Frozen Rune, 8x Bolt of Runecloth, 6x Essence of Water, 8x Ironweb Spider Silk", 4)
add(197, 28209, 22655, "Glacial Wrists", "inv_bracer_07", 300, "4x Frozen Rune, 2x Bolt of Runecloth, 2x Essence of Water, 4x Ironweb Spider Silk", 4)
add(197, 1292958, 273921, "Gloves of Conviction", "inv_glove_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292962, 273925, "Handguards of Conviction", "inv_glove_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292961, 273924, "Leggings of Conviction", "inv_pant_cloth_raidpriesthyjalc60_d_01", 300, "5x Malleable Essence of Nature, 3x Mooncloth, 22x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1263080, 279959, "Loom", "inv_tailoring_80_tidespraylinen", 300, "1x Bottled Screams, 4x Bolt of Runecloth, 4x Simple Wood", 1, "forever")
add(197, 1306541, 279267, "Mana-infused Cord", "inv_belt_06", 300, "2x Malleable Essence of Nature, 2x Mooncloth, 7x Bolt of Runecloth", 4, "raid")
add(197, 1292944, 273907, "Manaflare Boots", "inv_boot_cloth_raidmagehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292942, 273905, "Manaflare Gloves", "inv_glove_cloth_raidmagehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292943, 273906, "Manaflare Mantle", "inv_shoulder_cloth_raidmagehyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292941, 273904, "Manaflare Pants", "inv_pant_cloth_raidmagehyjalc60_d_01", 300, "5x Malleable Essence of Nature, 3x Mooncloth, 22x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292959, 273922, "Mantle of Conviction", "inv_shoulder_r_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292957, 273920, "Pants of Conviction", "inv_pant_cloth_raidpriesthyjalc60_d_01", 300, "5x Malleable Essence of Nature, 3x Mooncloth, 22x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1292963, 273926, "Pauldrons of Conviction", "inv_shoulder_r_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")
add(197, 1306542, 279268, "Rime-encrusted Boots", "inv_boots_cloth_19", 300, "2x Malleable Essence of Nature, 2x Mooncloth, 7x Bolt of Runecloth", 4, "raid")
add(197, 1306540, 279266, "Robes of Fiery Devastation", "inv_chest_cloth_17", 300, "3x Malleable Essence of Nature, 3x Mooncloth, 9x Bolt of Runecloth", 4, "raid")
add(197, 28481, 22757, "Sylvan Crown", "inv_crown_01", 300, "4x Bolt of Runecloth, 2x Mooncloth, 2x Living Essence, 2x Ironweb Spider Silk", 3)
add(197, 28482, 22758, "Sylvan Shoulders", "inv_shoulder_18", 300, "2x Bolt of Runecloth, 4x Living Essence, 2x Ironweb Spider Silk", 3)
add(197, 28480, 22756, "Sylvan Vest", "inv_chest_plate07", 300, "4x Bolt of Runecloth, 2x Bloodvine, 2x Living Essence, 2x Ironweb Spider Silk", 3)
add(197, 1292960, 273923, "Treads of Conviction", "inv_boot_cloth_raidpriesthyjalc60_d_01", 300, "3x Malleable Essence of Nature, 2x Mooncloth, 16x Bolt of Runecloth, 8x Rune Thread", 4, "raid")

-- Additional non-trainer elixirs used by the raid consumables check.
add(171, 1250796, 250347, "Elixir of Greater Spirit", "inv_potion_116", 165, "2x Arthas' Tears, 2x Purple Lotus, 1x Crystal Vial", 1, "forever")
add(171, 1250790, 250341, "Greater Mageblood Elixir", "inv_potion_168", 175, "2x Blindweed, 1x Arthas' Tears, 1x Crystal Vial", 1, "forever")
add(171, 1250782, 250333, "Greater Cleric's Elixir", "inv_potion_150", 195, "2x Arthas' Tears, 1x Purple Lotus, 1x Crystal Vial", 1, "forever")
add(171, 1250784, 250335, "Elixir of Greater Fortitude", "inv_potion_45", 200, "3x Sungrass, 1x Crystal Vial", 1, "forever")
add(171, 17554, 13445, "Elixir of Greater Defense", "inv_potion_66", 265, "2x Stonescale Oil, 1x Sungrass, 1x Crystal Vial", 1)
add(171, 21923, 17708, "Elixir of Frost Power", "inv_potion_76", 190, "2x Wintersbite, 1x Khadgar's Whisker, 1x Leaded Vial", 1)
-- Additional Forever enchants below the usual skill cutoff
add(333, 1248757, nil, "Enchant Weapon - Insight", nil, 140, "10x Strange Dust, 4x Large Glimmering Shard, 4x Greater Astral Essence, 4x Pyrite, 4x Frilled Lichen", nil, "forever")
add(333, 1248760, nil, "Enchant Weapon - Recovery", nil, 140, "6x Soul Dust, 4x Large Glimmering Shard, 6x Greater Astral Essence, 4x Pyrite, 4x Silver Ore", nil, "forever")
add(333, 1248805, nil, "Enchant Weapon - Revelation", nil, 140, "8x Soul Dust, 6x Large Glimmering Shard, 2x Greater Astral Essence, 2x Cerulean Dye, 4x Sulfuric Acid", nil, "forever")
add(333, 1249019, nil, "Enchant Necklace - Strength", nil, 210, "4x Greater Nether Essence, 2x Large Radiant Shard, 10x Dream Dust, 4x Sulfuric Acid, 4x Bauxite", nil, "forever")
add(333, 1249057, nil, "Enchant Necklace - Spell Power", nil, 210, "5x Greater Nether Essence, 2x Large Radiant Shard, 8x Dream Dust, 2x Cerulean Dye, 2x Magenta Dye", nil, "forever")
add(333, 1249058, nil, "Enchant Necklace - Healing Power", nil, 210, "3x Greater Nether Essence, 2x Large Radiant Shard, 4x Dream Dust, 4x Pyrite, 4x Rosecap", nil, "forever")
add(333, 1249059, nil, "Enchant Necklace - Agility", nil, 210, "2x Greater Nether Essence, 2x Large Radiant Shard, 6x Dream Dust, 4x Sulfuric Acid, 2x Magenta Dye", nil, "forever")
add(333, 1249060, nil, "Enchant Necklace - Deflection", nil, 210, "8x Greater Nether Essence, 2x Large Radiant Shard, 2x Dream Dust, 2x Cerulean Dye, 2x Magenta Dye", nil, "forever")
add(333, 1249071, nil, "Enchant Chest - Absorption", nil, 220, "10x Dream Dust, 4x Greater Nether Essence, 2x Large Radiant Shard", nil, "forever")
add(333, 1248500, nil, "Enchant Bracer - Greater Agility", nil, 240, "3x Dream Dust, 1x Lesser Nether Essence", nil, "forever")
-- Rare Forever crafts with a confirmed output and full reagent list
add(164, 1317964, 285281, "Arcanite Blacksmith Hammer", "inv_hammer_20", 270, "4x Dark Iron Bar, 1x Arcanite Bar, 1x Blue Sapphire", 3, "forever")
add(333, 1249114, 249473, "Dormant Heart of the Mountain", "inv_misc_gem_diamond_01", 265, "1x Blood of the Mountain, 1x Essence of Water, 3x Small Brilliant Shard", 3, "forever")
add(333, 1249107, 249469, "Frozen Heart of the Mountain", "inv_misc_gem_sapphire_01", 265, "1x Blood of the Mountain, 1x Essence of Undeath, 3x Small Brilliant Shard", 3, "forever")
add(333, 1249112, 249470, "Molten Heart of the Mountain", "inv_misc_gem_ruby_01", 265, "1x Blood of the Mountain, 1x Essence of Earth, 3x Small Brilliant Shard", 3, "forever")

local function decode(data)
    if type(data) ~= "string" or #data > #D.list * 9 then return end
    local set = {}
    if data == "-" then return set end
    for part in (data .. ","):gmatch("(.-),") do
        local id = tonumber(part)
        if not D.byID[id] or tostring(id) ~= part or set[id] then return end
        set[id] = true
    end
    return set
end
-- Small reports retain the original comma-separated format. Larger lists
-- travel as four flags per hex digit, always within one guild message.
-- Store validated IDs locally so old reports stay readable across versions.
local function pack(data)
    if #data <= 192 then return data end
    local selected, parts = decode(data), {"v1:"}
    if not selected then return end
    for i = 1, #D.list, 4 do
        local flags = 0
        for bit = 0, 3 do
            local r = D.list[i + bit]
            if r and selected[r.id] then flags = flags + 2^bit end
        end
        parts[#parts+1] = ("%x"):format(flags)
    end
    -- Older clients can still read reports containing only earlier recipes.
    return (table.concat(parts):gsub("0+$", ""))
end
local function readReport(payload)
    if payload:sub(1, 3) ~= "v1:" then
        if #payload <= 192 and decode(payload) then return payload end
        return
    end
    local hex = payload:sub(4)
    if #hex == 0 or #hex > math.ceil(#D.list / 4) or hex:find("[^0-9a-f]") then return end
    local ids = {}
    for pos, digit in hex:gmatch("()([1-9a-f])") do
        local flags = tonumber(digit, 16)
        for bit = 0, 3 do
            if math.floor(flags / 2^bit) % 2 == 1 then
                local recipe = D.list[(pos - 1) * 4 + bit + 1]
                if not recipe then return end
                ids[#ids+1] = recipe.id
            end
        end
    end
    if #ids > 0 then return table.concat(ids, ",") end
end
function D.Load(db, records)
    if type(records) ~= "table" then return end
    local n = 0
    for guid, data in pairs(records) do
        if M.Guid(guid) and decode(data) then
            db.recipes[guid], n = data, n + 1
            if n >= 1000 then break end
        end
    end
end
function D.Share(sync, force)
    local c = sync.core
    local data = c.me and c.db.recipes[c.me.guid]
    if not data or (not force and sync.now() - (sync.recipeSent or -60) < 30) then return end
    sync.recipeSent = sync.now()
    local payload = pack(data)
    if payload then sync:Enqueue("r|" .. c.guild .. "|" .. payload, "myRecipes") end
end
function D.Request()
    local sync = C.sync
    if not sync or not C.me or sync.now() - (sync.recipeAsked or -60) < 30 then return end
    sync.recipeAsked = sync.now()
    sync:Enqueue("q|" .. C.guild, "askRecipes")
end
function D.Receive(sync, member, f)
    local c = sync.core
    if f[1] == "q" and #f == 2 then D.Share(sync)
    elseif f[1] == "r" and #f == 3 then
        local data = readReport(f[3])
        if not data or data == c.db.recipes[member.guid] then return end
        c.db.recipes[member.guid] = data
        D.revision = (D.revision or 0) + 1
        local p = addon.Professions
        if p and p.active and p.view == "recipes" then p:QueueRefresh() end
    end
end
function D.Draft()
    if not C.me or not C.db then return end
    return {guid = C.me.guid, guild = C.guild, selected = decode(C.db.recipes[C.me.guid]) or {}}
end
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and safe(value) then return value end
end
function D.ScanBlocked()
    return (InCombatLockdown and read(InCombatLockdown) ~= false) or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and read(C_ChatInfo.InChatMessagingLockdown) ~= false)
end
-- Recipe info can refer to another character while browsing a linked or guild book.
local foreign = {"IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillNPC", "IsNPCCrafting", "IsDataSourceChanging"}
function D.OwnBook()
    local api = C_TradeSkillUI
    if not api or not api.GetRecipeInfo then return end
    for _, key in ipairs(foreign) do
        if api[key] and read(api[key]) ~= false then return end
    end
    return api.GetRecipeInfo
end
local function learned(getInfo, id)
    local info = getInfo(id)
    if not safe(info) or type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then return end
    if not safe(info.recipeID) or (info.recipeID and info.recipeID ~= id) then return end
    if safe(info.learned) then return info.learned end
end
function D.Detect(r, book)
    local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    if read(known, r.spell) == true then return true end
    if book then return read(learned, book, r.spell) end
end
function D.Scan(draft)
    if D.ScanBlocked() then return 0 end
    local book, n = D.OwnBook(), 0
    for _, r in ipairs(D.list) do
        if D.Detect(r, book) == true then
            draft.selected[r.id], n = true, n + 1
        end
    end
    return n
end
function D.Save(draft)
    if not C.me or not C.sync or C.guild ~= draft.guild or C.me.guid ~= draft.guid then return false end
    local ids = {}
    for _, r in ipairs(D.list) do if draft.selected[r.id] then ids[#ids + 1] = r.id end end
    local data = #ids == 0 and "-" or table.concat(ids, ",")
    if not decode(data) then return false end
    -- Clicking a checked recipe leaves an explicit false in the editor.
    -- Remember only deliberate exclusions, never infer them from missing data.
    local db = CoolGuildToolsCharacterDB
    for id, selected in pairs(draft.selected) do
        if selected == false and D.byID[id] then
            if type(db) ~= "table" then db = {setupComplete = 0}; CoolGuildToolsCharacterDB = db end
            if type(db.recipeHidden) ~= "table" then db.recipeHidden = {} end
            db.recipeHidden[id] = true
        elseif selected and type(db) == "table" and type(db.recipeHidden) == "table" then
            db.recipeHidden[id] = nil
        end
    end
    C.db.recipes[draft.guid] = data
    D.revision = (D.revision or 0) + 1
    D.Share(C.sync, true)
    return true
end
local function matches(words, recipe, player)
    for _, word in ipairs(words) do
        if not recipe.search:find(word, 1, true) and not (player and player:find(word, 1, true)) then return false end
    end
    return true
end
local function byAvailability(a, b)
    if a.online ~= b.online then return a.online end
    return a.name < b.name
end

local function inCategory(r, category)
    if category == "forever" then return r.kind ~= nil end
    if category == "raid" then return r.kind == "raid" end
    if category == "alchemy" then
        return r.skill == 171 and (r.name:find("Flask", 1, true) or r.name:find("Elixir", 1, true))
    end
    return true
end

-- Stars belong to this character, outside the shared recipe report.
function D.ToggleFavorite(recipe)
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete = 0} end
    local db = CoolGuildToolsCharacterDB
    if type(db.recipeFavorites) ~= "table" then db.recipeFavorites = {} end
    local favorites = db.recipeFavorites
    favorites[recipe.id] = not favorites[recipe.id] or nil
end

local function before(a, b, sort)
    if a.favorite ~= b.favorite then return a.favorite end
    if sort == "crafters" and #a.crafters ~= #b.crafters then return #a.crafters > #b.crafters end
    if (not sort or sort == "relevance") and a.rank ~= b.rank then return a.rank < b.rank end
    local x, y = a.recipe, b.recipe
    if sort == "level" and a.level ~= b.level then return a.level > b.level end
    if sort == "skill" and x.rank ~= y.rank then return x.rank > y.rank end
    if x.quality ~= y.quality then return (x.quality or 0) > (y.quality or 0) end
    if x.rank ~= y.rank then return x.rank > y.rank end
    if a.rank ~= b.rank then return a.rank < b.rank end
    if x.name ~= y.name then return x.name < y.name end
    return x.id < y.id
end

-- Group only the chosen recipes, even before anyone has published a list.
function D.Find(q, skill, onlineOnly, draft, expanded, category, sort, levels)
    local words, entries, results = {}, {}, {}
    local db = CoolGuildToolsCharacterDB
    local favorites = type(db) == "table" and db.recipeFavorites
    local aliases = {flasks = "flask", elixirs = "elixir", potions = "potion", bs = "blacksmithing", lw = "leatherworking", revalation = "revelation"}
    for word in q:gmatch("%S+") do words[#words + 1] = aliases[word] or word end
    for _, r in ipairs(D.list) do
        if (not skill or skill == r.skill) and inCategory(r, category) then
            entries[r.id] = {recipe = r, crafters = {}, rank = 3}
        end
    end
    local reported = false
    if not draft and C.db then
        for _, member in ipairs(C.ordered) do
            local data = C.db.recipes[member.guid]
            if data and data ~= "-" and (not onlineOnly or member.online) then
                reported = true
                local name = member.name:lower()
                for key in data:gmatch("%d+") do
                    local entry = entries[tonumber(key)]
                    if entry and matches(words, entry.recipe, name) then
                        local list = entry.crafters
                        list[#list + 1] = member
                        entry.rank = math.min(entry.rank, member.online and 1 or 2)
                    end
                end
            end
        end
    end
    for _, entry in pairs(entries) do
        if #entry.crafters > 0 or ((draft or not onlineOnly) and matches(words, entry.recipe)) then
            if #entry.crafters > 1 then table.sort(entry.crafters, byAvailability) end
            entry.favorite = type(favorites) == "table" and favorites[entry.recipe.id] == true
            entry.level = levels and levels[entry.recipe.item] or 0
            results[#results + 1] = entry
        end
    end
    table.sort(results, function(a, b) return before(a, b, sort) end)
    local count = #results
    if expanded then
        for i, entry in ipairs(results) do
            if entry.recipe.id == expanded then
                for first = 3, #entry.crafters, 2 do
                    table.insert(results, i + (first - 1) / 2, {recipe = entry.recipe, crafters = entry.crafters, first = first})
                end
                break
            end
        end
    end
    return results, reported, count
end
