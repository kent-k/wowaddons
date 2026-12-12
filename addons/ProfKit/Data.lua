-- 한밤(Midnight) 전문기술 데이터 — tools/profkit/build_data.py 가 만든 파일. 직접 고치지 말 것.
-- 출처 (둘 다 MIT, 라이선스 전문은 LICENSE-data.txt):
--   보물·지식 책: github.com/Frurox/MidnightProfessionTracker 12.0.2-Release (Copyright (c) 2026 Frurox)
--   주간 지식 퀘스트·지식 화폐: github.com/84nk5y/BetterTracker (Copyright (c) 84nk5y)
-- 키 = 전문기술 번호(skillLine): 연금술 171, 대장기술 164, 마법부여 333, 기계공학 202, 약초채집 182,
--   주문각인 773, 보석세공 755, 가죽세공 165, 채광 186, 무두질 393, 재봉술 197
local _, ns = ...

-- 보물 (한 번만, 집으면 지식): q = 다 주웠는지 보는 퀘스트 번호, item = 아이템, map·x·y = 위치(0~100)
ns.Treasures = {
  [164] = { -- Blacksmithing
    { q = 89183, item = 238546, map = 2393, x = 49.3, y = 61.3, en = "Sin'dorei Master's Forgemace" },
    { q = 89184, item = 238547, map = 2393, x = 48.5, y = 74.8, en = "Silvermoon Blacksmith's Hammer" },
    { q = 89177, item = 238540, map = 2393, x = 26.9, y = 60.3, en = "Deconstructed Forge Techniques" },
    { q = 89180, item = 238543, map = 2395, x = 56.8, y = 40.7, en = "Metalworking Cheat Sheet" },
    { q = 89178, item = 238541, map = 2395, x = 48.3, y = 75.7, en = "Silvermoon Smithing Kit" },
    { q = 89179, item = 238542, map = 2536, x = 33.2, y = 65.8, en = "Carefully Racked Spear" },
    { q = 89182, item = 238545, map = 2413, x = 66.3, y = 50.8, en = "Rutaani Floratender's Sword" },
    { q = 89181, item = 238544, map = 2444, x = 30.6, y = 68.9, en = "Voidstorm Defense Spear" },
  },
  [165] = { -- Leatherworking
    { q = 89096, item = 238595, map = 2393, x = 44.8, y = 56.2, en = "Artisan's Considered Order" },
    { q = 89092, item = 238591, map = 2536, x = 45.2, y = 45.3, en = "Bundle of Tanner's Trinkets" },
    { q = 89089, item = 238588, map = 2437, x = 33.1, y = 78.9, en = "Amani Leatherworker's Tool" },
    { q = 89095, item = 238594, map = 2413, x = 36.1, y = 25.2, en = "Haranir Leatherworking Knife" },
    { q = 89090, item = 238589, map = 2405, x = 34.8, y = 56.9, en = "Ethereal Leatherworking Knife" },
    { q = 89091, item = 238590, map = 2437, x = 30.8, y = 84.1, en = "Prestigiously Racked Hide" },
    { q = 89094, item = 238593, map = 2413, x = 51.8, y = 51.3, en = "Haranir Leatherworking Mallet" },
    { q = 89093, item = 238592, map = 2444, x = 53.8, y = 51.6, en = "Patterns: Beyond the Void" },
  },
  [171] = { -- Alchemy
    { q = 89115, item = 238536, map = 2393, x = 49.1, y = 75.6, en = "Freshly Plucked Peacebloom" },
    { q = 89117, item = 238538, map = 2393, x = 47.8, y = 51.6, en = "Pristine Potion" },
    { q = 89114, item = 238535, map = 2437, x = 40.4, y = 51.0, en = "Vial of Zul'Aman Oddities" },
    { q = 89116, item = 238537, map = 2536, x = 49.1, y = 23.1, en = "Measured Ladle" },
    { q = 89113, item = 238534, map = 2413, x = 34.7, y = 24.7, en = "Vial of Rootlands Oddities" },
    { q = 89112, item = 238533, map = 2444, x = 41.8, y = 40.5, en = "Vial of Voidstorm Oddities" },
    { q = 89111, item = 238532, map = 2393, x = 45.12, y = 44.77, en = "Vial of Eversong Oddities" },
    { q = 89118, item = 238539, map = 2405, x = 32.8, y = 43.3, en = "Failed Experiment" },
  },
  [182] = { -- Herbalism
    { q = 89160, item = 238470, map = 2393, x = 49.0, y = 75.8, en = "Simple Leaf Pruners" },
    { q = 89158, item = 238472, map = 2395, x = 64.2, y = 30.4, en = "A Spade" },
    { q = 89161, item = 238469, map = 2437, x = 41.8, y = 45.9, en = "Sweeping Harvester's Scythe" },
    { q = 89157, item = 238473, map = 2413, x = 76.1, y = 51.1, en = "Harvester's Sickle" },
    { q = 89162, item = 238468, map = 2413, x = 38.1, y = 66.9, en = "Bloomed Bud" },
    { q = 89159, item = 238471, map = 2413, x = 36.6, y = 25.0, en = "Lightbloom Root" },
    { q = 89155, item = 238475, map = 2413, x = 51.1, y = 55.7, en = "Planting Shovel" },
    { q = 89156, item = 238474, map = 2405, x = 34.6, y = 57.0, en = "Peculiar Lotus" },
  },
  [186] = { -- Mining
    { q = 89147, item = 238599, map = 2395, x = 38.0, y = 45.3, en = "Solid Ore Punchers" },
    { q = 89145, item = 238597, map = 2437, x = 41.9, y = 46.3, en = "Spelunker's Lucky Charm" },
    { q = 89151, item = 238603, map = 2413, x = 38.8, y = 65.9, en = "Spare Expedition Torch" },
    { q = 89149, item = 238601, map = 2536, x = 33.6, y = 66.0, en = "Amani Expert's Chisel" },
    { q = 89150, item = 238602, map = 2405, x = 41.8, y = 38.2, en = "Star Metal Deposit" },
    { q = 89148, item = 238600, map = 2444, x = 28.73, y = 38.56, en = "Glimmering Void Pearl" },
    { q = 89146, item = 238598, map = 2444, x = 54.24, y = 51.59, en = "Lost Voidstorm Satchel" },
    { q = 89144, item = 238596, map = 2444, x = 30.0, y = 69.0, en = "Miner's Guide to Voidstorm" },
  },
  [197] = { -- Tailoring
    { q = 89079, item = 238613, map = 2393, x = 35.8, y = 61.2, en = "A Really Nice Curtain" },
    { q = 89084, item = 238618, map = 2393, x = 31.7, y = 68.2, en = "Particularly Enchanting Tablecloth" },
    { q = 89085, item = 238619, map = 2437, x = 40.4, y = 49.4, en = "Artisan's Cover Comb" },
    { q = 89080, item = 238614, map = 2395, x = 46.3, y = 34.8, en = "Sin'dorei Outfitter's Ruler" },
    { q = 89078, item = 238612, map = 2413, x = 70.5, y = 50.8, en = "A Child's Stuffy" },
    { q = 89081, item = 238615, map = 2413, x = 69.8, y = 51.0, en = "Wooden Weaving Sword" },
    { q = 89082, item = 238616, map = 2444, x = 61.9, y = 83.7, en = "Book of Sin'dorei Stitches" },
    { q = 89083, item = 238617, map = 2444, x = 61.4, y = 85.0, en = "Satin Throw Pillow" },
  },
  [202] = { -- Engineering
    { q = 89139, item = 238562, map = 2393, x = 51.2, y = 57.1, en = "What To Do When Nothing Works" },
    { q = 89133, item = 238556, map = 2393, x = 51.4, y = 74.6, en = "One Engineer's Junk" },
    { q = 89135, item = 238558, map = 2395, x = 39.5, y = 45.8, en = "Manual of Mistakes and Mishaps" },
    { q = 89138, item = 238561, map = 2536, x = 65.1, y = 34.5, en = "Offline Helper Bot" },
    { q = 89140, item = 238563, map = 2437, x = 34.2, y = 87.9, en = "Handy Wrench" },
    { q = 89136, item = 238559, map = 2413, x = 67.9, y = 49.8, en = "Expeditious Pylon" },
    { q = 89137, item = 238560, map = 2444, x = 54.0, y = 51.0, en = "Ethereal Stormwrench" },
    { q = 89134, item = 238557, map = 2444, x = 29.0, y = 39.2, en = "Miniaturized Transport Skiff" },
  },
  [333] = { -- Enchanting
    { q = 89107, item = 238555, map = 2395, x = 63.4, y = 32.6, en = "Sin'dorei Enchanting Rod" },
    { q = 89106, item = 238554, map = 2437, x = 40.4, y = 51.2, en = "Loa-Blessed Dust" },
    { q = 89104, item = 238552, map = 2413, x = 37.7, y = 65.3, en = "Entropic Shard" },
    { q = 89102, item = 238550, map = 2405, x = 35.5, y = 58.8, en = "Pure Void Crystal" },
    { q = 89100, item = 238548, map = 2536, x = 49.1, y = 22.7, en = "Enchanted Amani Mask" },
    { q = 89105, item = 238553, map = 2413, x = 65.8, y = 50.2, en = "Primal Essence Orb" },
    { q = 89103, item = 238551, map = 2395, x = 60.8, y = 53.1, en = "Everblazing Sunmote" },
    { q = 89101, item = 238549, map = 2395, x = 40.2, y = 61.23, en = "Enchanted Sunfire Silk" },
  },
  [393] = { -- Skinning
    { q = 89171, item = 238633, map = 2393, x = 43.2, y = 55.7, en = "Sin'dorei Tanning Oil" },
    { q = 89173, item = 238635, map = 2395, x = 48.5, y = 76.2, en = "Thalassian Skinning Knife" },
    { q = 89170, item = 238632, map = 2437, x = 40.4, y = 36.0, en = "Amani Tanning Oil" },
    { q = 89172, item = 238634, map = 2437, x = 33.1, y = 79.0, en = "Amani Skinning Knife" },
    { q = 89167, item = 238629, map = 2536, x = 45.0, y = 44.7, en = "Cadre Skinning Knife" },
    { q = 89168, item = 238630, map = 2413, x = 69.5, y = 49.2, en = "Primal Hide" },
    { q = 89166, item = 238628, map = 2413, x = 76.0, y = 51.0, en = "Lightbloom Afflicted Hide" },
    { q = 89169, item = 238631, map = 2444, x = 45.5, y = 42.4, en = "Voidstorm Leather Sample" },
  },
  [755] = { -- Jewelcrafting
    { q = 89122, item = 238580, map = 2393, x = 50.6, y = 56.5, en = "Sin'dorei Masterwork Chisel" },
    { q = 89127, item = 238585, map = 2393, x = 55.5, y = 48.0, en = "Vintage Soul Gem" },
    { q = 89125, item = 238583, map = 2395, x = 56.7, y = 40.9, en = "Poorly Rounded Vial" },
    { q = 89129, item = 238587, map = 2395, x = 39.7, y = 38.8, en = "Sin'dorei Gem Faceters" },
    { q = 89123, item = 238581, map = 2444, x = 30.6, y = 69.0, en = "Speculative Voidstorm Crystal" },
    { q = 89128, item = 238586, map = 2444, x = 54.2, y = 51.2, en = "Ethereal Gem Pliers" },
    { q = 89126, item = 238584, map = 2444, x = 62.9, y = 53.5, en = "Shattered Glass" },
    { q = 89124, item = 238582, map = 2393, x = 28.61, y = 46.47, en = "Dual-Function Magnifiers" },
  },
  [773] = { -- Inscription
    { q = 89073, item = 238578, map = 2393, x = 47.7, y = 50.3, en = "Songwriter's Pen" },
    { q = 89074, item = 238579, map = 2395, x = 40.4, y = 61.3, en = "Songwriter's Quill" },
    { q = 89069, item = 238574, map = 2395, x = 48.3, y = 75.6, en = "Spare Ink" },
    { q = 89068, item = 238573, map = 2437, x = 40.5, y = 49.4, en = "Leather-Bound Techniques" },
    { q = 89070, item = 238576, map = 2413, x = 52.7, y = 50.0, en = "Leftover Sanguithorn Pigment" },
    { q = 89071, item = 238575, map = 2413, x = 52.4, y = 52.6, en = "Intrepid Explorer's Marker" },
    { q = 89067, item = 238572, map = 2444, x = 60.7, y = 84.1, en = "Void-Touched Quill" },
    { q = 89072, item = 238577, map = 2395, x = 39.3, y = 45.4, en = "Half-Baked Techniques" },
  },
}

-- 지식 책 (상인에게 사는 것): faction·renown = 명성 조건, currency = 화폐로 삼, vendor·map·x·y = 상인 위치
ns.Books = {
  [164] = { -- Blacksmithing
    { q = 93795, item = 262644, faction = 2699, factionEn = "The Singularity", renown = 9, vendor = "Void Researcher Anomander", map = 2405, x = 52.4, y = 72.8, en = "Beyond the Event Horizon: Blacksmithing" },
  },
  [165] = { -- Leatherworking
    { q = 92371, item = 250922, faction = 2696, factionEn = "Amani Tribe", renown = 6, vendor = "Magovu", map = 2437, x = 45.8, y = 65.8, en = "Whisper of the Loa: Leatherworking" },
  },
  [171] = { -- Alchemy
    { q = 93794, item = 262645, faction = 2699, factionEn = "The Singularity", renown = 9, vendor = "Void Researcher Anomander", map = 2405, x = 52.4, y = 72.8, en = "Beyond the Event Horizon: Alchemy" },
  },
  [182] = { -- Herbalism
    { q = 92174, item = 250443, currency = 3377, currencyEn = "Echo of Abundance", vendor = "Chel the Chip", map = 2437, x = 31.6, y = 26.2, en = "Echo of Abundance: Herbalism" },
  },
  [186] = { -- Mining
    { q = 92372, item = 250924, faction = 2696, factionEn = "Amani Tribe", renown = 6, vendor = "Magovu", map = 2437, x = 45.8, y = 65.8, en = "Whisper of the Loa: Mining" },
    { q = 92187, item = 250444, currency = 3377, currencyEn = "Echo of Abundance", vendor = "Chel the Chip", map = 2437, x = 31.6, y = 26.2, en = "Echo of Abundance: Mining" },
  },
  [197] = { -- Tailoring
    { q = 93201, item = 257601, faction = 2710, factionEn = "Silvermoon Court", renown = 6, vendor = "Caeris Fairdawn", map = 2395, x = 43.4, y = 47.4, en = "Skill Issue: Tailoring" },
  },
  [202] = { -- Engineering
    { q = 93796, item = 262646, faction = 2699, factionEn = "The Singularity", renown = 9, vendor = "Void Researcher Anomander", map = 2405, x = 52.4, y = 72.8, en = "Beyond the Event Horizon: Engineering" },
  },
  [333] = { -- Enchanting
    { q = 92374, item = 257600, faction = 2710, factionEn = "Silvermoon Court", renown = 6, vendor = "Caeris Fairdawn", map = 2395, x = 43.4, y = 47.4, en = "Skill Issue: Enchanting" },
    { q = 92186, item = 250445, currency = 3377, currencyEn = "Echo of Abundance", vendor = "Chel the Chip", map = 2437, x = 31.6, y = 26.2, en = "Echo of Abundance: Enchanting" },
  },
  [393] = { -- Skinning
    { q = 92373, item = 250923, faction = 2696, factionEn = "Amani Tribe", renown = 6, vendor = "Magovu", map = 2437, x = 45.8, y = 65.8, en = "Whisper of the Loa: Skinning" },
    { q = 92188, item = 250360, currency = 3377, currencyEn = "Echo of Abundance", vendor = "Chel the Chip", map = 2437, x = 31.6, y = 26.2, en = "Echo of Abundance: Skinning" },
  },
  [755] = { -- Jewelcrafting
    { q = 93222, item = 257599, faction = 2710, factionEn = "Silvermoon Court", renown = 6, vendor = "Caeris Fairdawn", map = 2395, x = 43.4, y = 47.4, en = "Skill Issue: Jewelcrafting" },
  },
}

-- 주간 지식: 퀘스트 번호가 이번 주에 완료 처리됐으면 받은 것.
--   quest = 주간 퀘스트(그중 하나만 받음), treasures = 야외 보물 드롭, disenchant = 마력 추출 드롭, gathering = 채집 드롭
ns.Weekly = {
  [171] = { treasures = { 93528, 93529 }, quest = { 93690 } }, -- Alchemy
  [164] = { treasures = { 93530, 93531 }, quest = { 93691 } }, -- Blacksmithing
  [202] = { treasures = { 93534, 93535 }, quest = { 93692 } }, -- Engineering
  [773] = { treasures = { 93537, 93536 }, quest = { 93693 } }, -- Inscription
  [755] = { treasures = { 93538, 93539 }, quest = { 93694 } }, -- Jewelcrafting
  [165] = { treasures = { 93541, 93540 }, quest = { 93695 } }, -- Leatherworking
  [197] = { treasures = { 93543, 93542 }, quest = { 93696 } }, -- Tailoring
  [333] = { treasures = { 93532, 93533 }, quest = { 93699, 93698, 93697 }, disenchant = { 95048, 95049, 95050, 95051, 95052, 95053 } }, -- Enchanting
  [182] = { gathering = { 81425, 81426, 81427, 81428, 81429, 81430 }, quest = { 93701, 93702, 93703, 93704 } }, -- Herbalism
  [186] = { gathering = { 88673, 88674, 88675, 88676, 88677, 88678 }, quest = { 93705, 93706, 93707, 93708, 93709 } }, -- Mining
  [393] = { gathering = { 88534, 88549, 88536, 88537, 88530, 88529 }, quest = { 93710, 93711, 93712, 93713, 93714 } }, -- Skinning
}

-- 안 쓴 지식 포인트 화폐 (한밤 전문기술별)
ns.KnowledgeCurrency = {
  [171] = 3150, -- Alchemy
  [164] = 3151, -- Blacksmithing
  [202] = 3259, -- Engineering
  [773] = 3155, -- Inscription
  [755] = 3156, -- Jewelcrafting
  [165] = 3157, -- Leatherworking
  [197] = 3160, -- Tailoring
  [333] = 3152, -- Enchanting
  [182] = 3154, -- Herbalism
  [186] = 3158, -- Mining
  [393] = 3159, -- Skinning
}
