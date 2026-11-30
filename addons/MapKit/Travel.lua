-- 손으로 넣는 이동 정보: 지역 출구, 게임 데이터에 없는 배·비행선·지하철.
-- 게임 데이터(Data.lua)에서 뽑을 수 있는 항로는 여기에 넣지 않는다 (메네실↔어둠해안, 어둠해안↔스톰윈드 등).
-- 좌표는 지도 좌표(0~100). 지역 이름은 게임에서 C_Map.GetMapInfo 로 받는다 (번호만 적는다).
-- 출구 좌표는 대략 위치다. 틀린 곳은 큰 지도 아래 '마우스 좌표'(편의 모음)로 확인해 고친다.
local _, ns = ...

-- 지역 번호 (클래식 uiMapID)
local DUROTAR, MULGORE, BARRENS = 1411, 1412, 1413
local ALTERAC, ARATHI, BADLANDS, BLASTED, TIRISFAL, SILVERPINE = 1416, 1417, 1418, 1419, 1420, 1421
local WPL, EPL, HILLSBRAD, HINTERLANDS, DUNMOROGH, SEARING, BURNING = 1422, 1423, 1424, 1425, 1426, 1427, 1428
local ELWYNN, DEADWIND, DUSKWOOD, LOCH, REDRIDGE, STV, SWAMP, WESTFALL, WETLANDS = 1429, 1430, 1431, 1432, 1433, 1434, 1435, 1436, 1437
local TELDRASSIL, DARKSHORE, ASHENVALE, NEEDLES, STONETALON, DESOLACE, FERALAS, DUSTWALLOW = 1438, 1439, 1440, 1441, 1442, 1443, 1444, 1445
local TANARIS, AZSHARA, FELWOOD, UNGORO, MOONGLADE, SILITHUS, WINTERSPRING = 1446, 1447, 1448, 1449, 1450, 1451, 1452
local STORMWIND, ORGRIMMAR, IRONFORGE, THUNDERBLUFF, UNDERCITY = 1453, 1454, 1455, 1456, 1458

-- 지역 출구: [지역] = { {x, y, {이어지는 지역...}} }
ns.Exits = {
  [ELWYNN]      = { { 32.2, 49.7, { STORMWIND } }, { 24.0, 78.6, { WESTFALL } }, { 93.8, 72.3, { REDRIDGE } }, { 71.5, 90.0, { DUSKWOOD } } },
  [WESTFALL]    = { { 60.5, 17.5, { ELWYNN } }, { 69.0, 70.0, { DUSKWOOD } } },
  [DUSKWOOD]    = { { 77.5, 30.0, { ELWYNN } }, { 8.0, 47.0, { WESTFALL } }, { 45.0, 87.5, { STV } }, { 88.5, 41.5, { DEADWIND } } },
  [STV]         = { { 38.0, 3.0, { DUSKWOOD } } },
  [REDRIDGE]    = { { 15.5, 70.0, { ELWYNN } }, { 35.0, 8.0, { BURNING } } },
  [BURNING]     = { { 80.0, 76.0, { REDRIDGE } }, { 29.0, 37.0, { SEARING } } },
  [SEARING]     = { { 34.5, 85.0, { BURNING } } },
  [DEADWIND]    = { { 27.0, 35.0, { DUSKWOOD } }, { 60.0, 41.0, { SWAMP } } },
  [SWAMP]       = { { 2.5, 52.0, { DEADWIND } }, { 32.0, 73.0, { BLASTED } } },
  [BLASTED]     = { { 63.5, 9.0, { SWAMP } } },
  [DUNMOROGH]   = { { 53.5, 34.5, { IRONFORGE } }, { 86.0, 51.0, { LOCH } } },
  [LOCH]        = { { 19.0, 69.0, { DUNMOROGH } }, { 25.0, 4.0, { WETLANDS } }, { 46.0, 77.0, { BADLANDS } } },
  [BADLANDS]    = { { 44.0, 8.0, { LOCH } } },
  [WETLANDS]    = { { 52.0, 89.0, { LOCH } }, { 50.0, 11.0, { ARATHI } } },
  [ARATHI]      = { { 44.0, 92.0, { WETLANDS } }, { 19.0, 30.0, { HILLSBRAD } } },
  [HILLSBRAD]   = { { 87.0, 34.0, { ARATHI } }, { 13.0, 47.0, { SILVERPINE } }, { 42.0, 26.0, { ALTERAC } }, { 88.0, 25.0, { HINTERLANDS } } },
  [HINTERLANDS] = { { 7.0, 55.0, { HILLSBRAD } } },
  [ALTERAC]     = { { 55.0, 80.0, { HILLSBRAD } } },
  [SILVERPINE]  = { { 52.0, 4.0, { TIRISFAL } }, { 66.0, 80.0, { HILLSBRAD } } },
  [TIRISFAL]    = { { 55.0, 95.0, { SILVERPINE } }, { 84.0, 69.0, { WPL } } },
  [WPL]         = { { 27.0, 57.0, { TIRISFAL } }, { 69.0, 50.0, { EPL } } },
  [EPL]         = { { 4.0, 50.0, { WPL } } },

  [DUROTAR]     = { { 45.5, 12.0, { ORGRIMMAR } }, { 35.0, 42.5, { BARRENS } } },
  [BARRENS]     = { { 62.0, 21.5, { DUROTAR } }, { 38.0, 59.0, { MULGORE } }, { 48.5, 5.0, { ASHENVALE } }, { 35.0, 27.5, { STONETALON } },
                    { 44.5, 92.0, { NEEDLES } }, { 63.0, 57.0, { DUSTWALLOW } } },
  [MULGORE]     = { { 68.0, 61.0, { BARRENS } } },
  [DUSTWALLOW]  = { { 29.0, 47.0, { BARRENS } } },
  [ASHENVALE]   = { { 54.0, 97.0, { BARRENS } }, { 28.0, 10.0, { DARKSHORE } }, { 56.0, 6.0, { FELWOOD } }, { 94.0, 47.0, { AZSHARA } },
                    { 3.0, 62.0, { STONETALON } } },
  [DARKSHORE]   = { { 43.0, 95.0, { ASHENVALE } } },
  [FELWOOD]     = { { 48.5, 96.0, { ASHENVALE } }, { 64.0, 8.0, { WINTERSPRING, MOONGLADE } } },
  [WINTERSPRING] = { { 27.0, 35.0, { FELWOOD } } },
  [MOONGLADE]   = { { 36.0, 72.0, { FELWOOD } } },
  [AZSHARA]     = { { 11.0, 78.0, { ASHENVALE } } },
  [STONETALON]  = { { 80.0, 90.0, { BARRENS } }, { 30.0, 95.0, { DESOLACE } }, { 78.0, 42.0, { ASHENVALE } } },
  [DESOLACE]    = { { 56.0, 6.0, { STONETALON } }, { 46.0, 95.0, { FERALAS } } },
  [FERALAS]     = { { 44.0, 4.0, { DESOLACE } }, { 89.0, 45.0, { NEEDLES } } },
  [NEEDLES]     = { { 32.0, 22.0, { BARRENS } }, { 9.0, 37.0, { FERALAS } }, { 77.0, 93.0, { TANARIS } } },
  [TANARIS]     = { { 51.0, 6.0, { NEEDLES } }, { 26.0, 52.0, { UNGORO } } },
  [UNGORO]      = { { 79.0, 48.0, { TANARIS } }, { 29.0, 21.0, { SILITHUS } } },
  [SILITHUS]    = { { 82.0, 20.0, { UNGORO } } },
}

-- 게임 데이터에 없는 탈것: { 종류, {지역, x, y}, {지역, x, y} }  (양쪽에 서로를 가리키는 아이콘)
ns.ManualTransports = {
  { "boat", { WETLANDS, 5.0, 63.5 }, { DUSTWALLOW, 71.5, 56.3 } },     -- 메네실 ↔ 테라모어
  { "boat", { BARRENS, 63.7, 38.6 }, { STV, 25.8, 73.1 } },            -- 톱니항 ↔ 무법항
  { "boat", { DARKSHORE, 33.2, 39.9 }, { TELDRASSIL, 55.0, 95.0 } },   -- 아우버다인 ↔ 루테란 마을
  { "zeppelin", { DUROTAR, 50.9, 13.5 }, { TIRISFAL, 60.7, 58.8 } },   -- 오그리마 ↔ 언더시티
  { "zeppelin", { DUROTAR, 50.6, 12.6 }, { STV, 31.4, 30.2 } },        -- 오그리마 ↔ 그롬골
  { "zeppelin", { TIRISFAL, 61.9, 59.6 }, { STV, 31.6, 28.9 } },       -- 언더시티 ↔ 그롬골
  { "tram", { STORMWIND, 63.9, 8.2 }, { IRONFORGE, 76.6, 51.2 } },     -- 깊은굴 지하철
}

ns.THUNDERBLUFF, ns.UNDERCITY = THUNDERBLUFF, UNDERCITY
