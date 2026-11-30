# 지도 도우미 (MapKit) — 개발 문서

큰 지도(WorldMapFrame)에 세 가지를 더한다. 명령어 `/지도` (`/mapkit`), 지도 왼쪽 위 체크 상자.

| 기능 | 방법 | 데이터 |
|---|---|---|
| 안 가 본 곳 보이기 | `MapExplorationPinTemplate` 핀의 `RefreshOverlays` 뒤에 hooksecurefunc 으로, 가 본 조각(`C_MapExplorationInfo.GetExploredMapTextures`)을 뺀 나머지 조각을 게임과 같은 타일 계산으로 덧그림. 기본은 살짝 푸르게(`/지도 색`) | `Data.lua` `ns.Overlays` ← WorldMapOverlay / WorldMapOverlayTile / UiMapXMapArt (게임 데이터) |
| 배·비행선 | `MapCanvasDataProviderMixin` 제공자 + `MapKitPinTemplate` 핀. 마우스 = 목적지, 클릭 = 목적지 지도로 | 게임 데이터: 출발/도착 비행 지점이 없는 TaxiPath 의 정지 지점(flags 2) → `ns.GameTransports`. 높이 50 이상이면 비행선으로 표시. 게임 데이터에 없는 클래식 배·비행선·지하철은 `Travel.lua` `ns.ManualTransports` (손으로 넣은 좌표) |
| 던전·공격대 입구 | 같은 제공자. 누르면 `DungeonNav_Open(id)` (던전 네비) | `ns.Dungeons` ← Map.db2 Corpse(유령 부활 지점 = 입구 앞) + 지역 판정. 이름은 `GetRealZoneText(mapID)`, 레벨은 `Travel.lua` |
| 비행 조련사 | `C_TaxiMap.GetTaxiNodesForMap(uiMapID)` (게임에서 바로), 내 진영 + 중립만 | 없음 |
| 영혼의 치유사 | 같은 제공자 (기본 꺼짐) | `ns.SpiritHealers` ← QuestieDB(Forever) NPC 6491 (GPLv3) |
| 지역 레벨 | 지도 왼쪽 위 [지도 도우미] 버튼 옆 글자, 출구 툴팁 | `Travel.lua` `ns.ZoneLevels` (클래식 레벨대) |
| 출구 | 같은 제공자. 지도 가운데에서 바깥을 가리키는 화살표 + 지역 이름 | `Travel.lua` `ns.Exits` — 게임 데이터에 없음. **손으로 넣은 대략 좌표**, 게임에서 확인하며 고친다 |

- 데이터 다시 만들기 (게임 패치 후): `python -I tools/casc/gen_map_data.py <foreverNpcDB.lua>` (로컬, 게임 설치 필요. NPC 파일은 QuestieDB data/Forever 에서 받음). 빌드 번호는 `.build.info` 에서 자동으로 읽는다.
- 2026-11-30 (1.60.1.71139) 기준 게임 데이터 항로 5개: 메네실↔(힐스브래드 앞바다)↔어둠해안, 어둠해안↔스톰윈드, 타나리스↔2548, 알터랙/은빛소나무↔2521·2665(공중), 잊혀진 땅(1443)·멀고어(1412) 경계↔2521·2665(공중). 2521·2548·2665 는 포에버에만 있는 지도 — 이름은 게임에서 `C_Map.GetMapInfo` 로 받는다.
- 클래식 배(메네실↔테라모어, 톱니항↔무법항, 아우버다인↔루테란)와 비행선, 깊은굴 지하철은 TransportAnimation(서버 쪽 위치) 방식이라 클라이언트 데이터로 좌표를 못 구한다 → 손으로 넣음.
- 던전 도감(JournalInstance/JournalEncounter)은 이 클라이언트에서 비어 있음 (0줄).

```
addons/MapKit/
  MapKit.toc
  Data.lua      게임 데이터에서 생성 (손으로 고치지 말 것)
  Travel.lua    출구·손으로 넣은 탈것
  MapKit.lua    설정·명령어·핀·데이터 제공자·체크 상자
  Pins.xml      MapKitPinTemplate
  Reveal.lua    안 가 본 곳 덧그리기
```

## 참고한 애드온
- **Leatrix Maps** — 기능 목록만 참고 (안 가 본 곳, 던전/비행/탈것/영혼의 치유사/지역 출구, 지역 레벨). 라이선스가 "All Rights Reserved" 라 코드·좌표 표는 가져오지 않았다.
- **SimpleMap** (MIT, 포에버 전용) — 안 가 본 곳을 같은 방식(MapExplorationPin 에 덧그리기)으로 해서, 이 클라이언트에서 그 방식이 통한다는 근거.
- 지역 지도 영역은 서로 겹친다 → 점이 어느 지역 땅인지 지도 조각 안에 드는지로 판정 (`gen_map_data.place`). 경계면 양쪽 지도 모두에 찍는다.
