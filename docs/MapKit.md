# 지도 도우미 (MapKit) — 개발 문서

큰 지도(WorldMapFrame)에 세 가지를 더한다. 명령어 `/지도` (`/mapkit`), 지도 왼쪽 위 체크 상자.

| 기능 | 방법 | 데이터 |
|---|---|---|
| 안 가 본 곳 보이기 | `MapExplorationPinTemplate` 핀의 `RefreshOverlays` 뒤에 hooksecurefunc 으로, 가 본 조각(`C_MapExplorationInfo.GetExploredMapTextures`)을 뺀 나머지 조각을 게임과 같은 타일 계산으로 덧그림. 기본은 살짝 푸르게(`/지도 색`) | `Data.lua` `ns.Overlays` ← WorldMapOverlay / WorldMapOverlayTile / UiMapXMapArt (게임 데이터) |
| 배·비행선 | `MapCanvasDataProviderMixin` 제공자 + `MapKitPinTemplate` 핀. 마우스 = 목적지, 클릭 = 목적지 지도로 | 게임 데이터: 출발/도착 비행 지점이 없는 TaxiPath 의 정지 지점(flags 2) → `ns.GameTransports`. 높이 50 이상이면 비행선으로 표시. 게임 데이터에 없는 클래식 배·비행선·지하철은 `Travel.lua` `ns.ManualTransports` (손으로 넣은 좌표) |
| 던전·공격대 입구 | 같은 제공자. 누르면 `DungeonNav_Open(id)` (던전 네비) | `ns.Dungeons` ← Map.db2 Corpse(유령 부활 지점 = 입구 앞) + 지역 판정. 이름은 `GetRealZoneText(mapID)`, 레벨은 `Travel.lua` |
| 비행 조련사 | `C_TaxiMap.GetTaxiNodesForMap(uiMapID)` (게임에서 바로), 내 진영 + 중립만 | 없음 |
| 영혼의 치유사 | 같은 제공자 (기본 꺼짐) | `ns.SpiritHealers` ← QuestieDB(Forever) NPC 6491 (GPLv3) |
| 경매장·은행·여관 주인·수리 상인·우편함·직업 훈련사·전문기술 훈련사 | 같은 아이콘 층. 직업 훈련사는 내 직업만(클래식은 직업 훈련사가 특성 초기화도 함, 한국어 직함 '상급 ○○'), 진영 맞는 것만. 경매인·은행원·수리 상인은 2.5% 안이면 하나로 | `ns.Npcs` ← QuestieDB(Forever) NPC: npcFlags(경매 4096, 은행 256, 여관 128 + 직함 Innkeeper, 수리 16384) + 직함(subName), 한글 이름은 l10n koKR. 우편함은 foreverObjectDB 의 Mailbox 오브젝트(진영은 factionTemplate) (`tools/casc/npc_poi.py`) |
| 낚시 숙련도 | 지역 레벨 옆 | `Travel.lua` `ns.FishingLevels` ← MeioMap(MIT) Zones.lua: 서버 지역 기준 레벨 + 95 = 하나도 안 놓치는 숙련도 (25/75/150/225/300/425). v0.9.15 전에는 제 대략값(1/55/130/205)이라 틀렸음 |
| 지역 레벨 | 지도 왼쪽 위 [지도 도우미] 버튼 옆 글자, 출구 툴팁 | `Travel.lua` `ns.ZoneLevels` ← Bracket(MIT) Data.lua, 포에버 클라이언트 1.60.1.71139 값 (v0.9.15, 전에는 클래식 레벨대) |
| 지도 옮기기·크기 | `Frame.lua`: 제목 줄 끌기 = StartMoving, 오른쪽 아래 모서리 = SetScale (스크롤 영역 크기는 그대로). 블리자드 패널 관리자가 열 때마다 제자리에 붙이므로 `hooksecurefunc(WorldMapFrame, "SetPoint")` 뒤에 우리 위치를 다시 건다. 작은 지도/전체 지도 따로 저장. 전체 지도 검은 바탕(BlackoutFrame) 숨김 | SimpleMap(MIT) 방식 참고 |
| 출구 | 같은 제공자. 지도 가운데에서 바깥을 가리키는 화살표 + 지역 이름 | `Travel.lua` `ns.Exits` — 게임 데이터에 없음. **손으로 넣은 대략 좌표**, 게임에서 확인하며 고친다 |

- 데이터 다시 만들기 (게임 패치 후): `python -I tools/casc/gen_map_data.py <foreverNpcDB.lua> <lookupNpcs/koKR.lua> <foreverObjectDB.lua>` (로컬, 게임 설치 필요. NPC 파일은 QuestieDB data/Forever 에서 받음). 빌드 번호는 `.build.info` 에서 자동으로 읽는다.
- 2026-11-30 (1.60.1.71139) 기준 게임 데이터 항로 5개: 메네실↔(힐스브래드 앞바다)↔어둠해안, 어둠해안↔스톰윈드, 타나리스↔2548, 알터랙/은빛소나무↔2521·2665(공중), 잊혀진 땅(1443)·멀고어(1412) 경계↔2521·2665(공중). 2521·2548·2665 는 포에버에만 있는 지도 — 이름은 게임에서 `C_Map.GetMapInfo` 로 받는다.
- (v0.9.16 정정) 클래식 배·비행선도 게임 데이터 TaxiPathNode 정지 지점(flags 2)에 다 있다 (항로 241·285·292·293·295·301·302·303·436). 전에는 TaxiPath 표의 출발/도착 값이 있는 항로를 비행 경로로 보고 걸러서 빠졌다. 비행 경로에는 정지 지점이 없으므로 정지 지점만 기준으로 한다. 높이 20 이상 = 비행선. 깊은굴 지하철만 손으로.
- 이 사실은 shortest-path-forever(cjber, GPL-3) 의 gen_routes.py 를 보고 알았다 (데이터는 우리가 게임에서 직접 뽑음).
- 던전 도감(JournalInstance/JournalEncounter)은 이 클라이언트에서 비어 있음 (0줄).

```
addons/MapKit/
  MapKit.toc
  Data.lua      게임 데이터에서 생성 (손으로 고치지 말 것)
  Travel.lua    출구·손으로 넣은 탈것
  MapKit.lua    설정·명령어·핀·데이터 제공자·체크 상자
  Reveal.lua    안 가 본 곳 덧그리기
  Frame.lua     지도 옮기기·크기 조절·검은 바탕
```

## 참고한 애드온
- **Leatrix Maps** — 기능 목록만 참고 (안 가 본 곳, 던전/비행/탈것/영혼의 치유사/지역 출구, 지역 레벨). 라이선스가 "All Rights Reserved" 라 코드·좌표 표는 가져오지 않았다.
- **SimpleMap** (MIT, 포에버 전용) — 안 가 본 곳을 같은 방식(MapExplorationPin 에 덧그리기)으로 해서, 이 클라이언트에서 그 방식이 통한다는 근거.
- 지역 지도 영역은 서로 겹친다 → 점이 어느 지역 땅인지 지도 조각 안에 드는지로 판정 (`gen_map_data.place`). 경계면 양쪽 지도 모두에 찍는다.

## 전투 중 차단 피하기 (v0.9.6)
- 처음엔 `WorldMapFrame:AddDataProvider` + 핀 템플릿으로 아이콘을 올렸는데, 블리자드 지도 표에 애드온 값이 들어가면
  지도 갱신이 오염되어 전투 중 보호 함수(SetPassThroughButtons) 호출이 막힐 수 있다 (SimpleMap 주석).
  → 캔버스(`WorldMapFrame:GetCanvas()`) 위에 우리 프레임을 올리고, 지역/확대가 바뀌면 OnUpdate 로 감지해 다시 놓는다.
- 지도 조각 텍스처 목록도 핀 표에 쓰지 않고 우리 쪽 weak 표에 둔다.
- 큰 지도(Blizzard_WorldMap)는 처음 열 때 로드될 수 있다 → ADDON_LOADED("Blizzard_WorldMap") 에서 붙인다.
  (v0.9.4~0.9.5 는 접속 때 지도가 없으면 아무것도 안 하고 끝났다.)

- 포탈: 포에버 QuestieDB 오브젝트에 고정 포탈이 없다 (클래식엔 도시 포탈이 없음). 마법사 순간이동 훈련사는 마법사의 직업 훈련사로 나온다.

## 길 안내 (v0.9.18, `Waypoint.lua`)
- `/way x y [설명]`, `/way 지역이름 x y`, `/way` = 지우기. 지도 아이콘 Ctrl+클릭 = 그 자리. `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint` (게임 기본 길 안내 화살표·거리). 던전 네비 정밀 위치는 사용자 웨이포인트를 기억했다가 되돌린다. 길 안내 쓰기·지우기는 보안 호출(CreateSecureDelegate → securecallfunction)로 하고 전투 중에는 거절한다 — 애드온 코드의 추적 대상 쓰기가 지도·추적 창을 오염시켜 전투 중 막힘·퀘스트 추적 창 멈춤을 부를 수 있음 (ForeverQuestPins 1.3.1 과 같은 방식, v0.9.27).
