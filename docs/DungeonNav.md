# 던전 네비 (DungeonNav) — 개발 문서

인던에 들어가면 그 던전 지도(게임 데이터의 지도 그림 4x3 타일)를 띄운다. `/던전`.

## 인던 안 위치 (v0.9.11~)
- **블리자드는 인던 안 좌표를 애드온에 주지 않는다** (`C_Map.GetPlayerMapPosition` → nil, 2026-11-10 DNProbe 로 확인).
- 그래도 게임이 알려 주는 것이 있다 → 대략 위치(금색 점)와 지금 방 밝히기 (`Tracker.lua`):
  - 방 이름: `GetSubZoneText()` + `ZONE_CHANGED(_INDOORS)` → 그 방 가운데 (방의 가장 넓은 층으로 지도 전환)
  - 보스 전투: `ENCOUNTER_START` → 그 보스 자리, `ENCOUNTER_END`(성공)/`BOSS_KILL` → 잡음 체크 + 보스 자리
  - 로딩 화면 뒤(새로 들어옴): 입구가 하나인 던전은 입구
  - 아는 방을 벗어나면 점이 흐려진다 (지나온 자리)
- 방식은 Forever Dungeon Routes(FDR) 와 그 플러그인 Player Marker (둘 다 MIT) 참고.
- 2026-11-30 교훈: "좌표가 없다"에서 멈추지 말고 우회 정보(서브존·보스 전투)와 이미 있는 포에버 애드온을 먼저 찾아볼 것.
  던전 도감(JournalEncounter)은 비어 있지만 **DungeonEncounter 표에는 보스 목록·전투 ID 가 있다**.

## 데이터
- `Data.lua` — 층별 지도 타일 (`tools/casc/gen_dungeon_maps.py`). 붉은십자군은 v0.9.11 부터 옛 그림
  (`interface/worldmap/scarletmonastery/`, FDR·게임 uiMap 302~305 와 같은 그림)으로 바꿨다. 좌표가 그림에 묶여 있어서.
  도서관·무기고의 타일 1장씩(449779, 449784)이 이 PC 로컬 CASC 에 아직 없다 — 게임이 필요할 때 받는지 게임에서 확인할 것.
- `Guide.lua` — `tools/fdr/gen_dungeon_guide.py <FDR 애드온 폴더>` 가 FDR 의 `Data/*.lua` 에서 만든다:
  방 영역(게임 WMOAreaTable/WMO 그룹 박스), 우두머리 위치·순서·한글 메모·보스 전투 ID, 입구(기본 동선의 시작점).
  층은 지도 첫 타일 FileDataID 로 맞춘다. 맞는 층이 없는 데이터는 버린다.
- FDR 의 신규 던전 지도 그림(`maps/*.blp`, Santiago Reyes)은 MIT 가 아니라 쓰지 않는다.
- 라이선스: `addons/DungeonNav/LICENSE-ForeverDungeonRoutes.txt` (MIT 전문), toc `X-License`.

## 다음 단계 (계획)
2. 추천 동선(FDR DefaultRoutes 의 paths: 화살표 경로, 곁길 점선)
3. 신규 던전 9곳 + 공격대: 게임 안의 미니맵 그림으로 지도 (FDR Minimaps.lua 방식)
