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

## 추천 동선 (v0.9.12)
- `Guide.lua` paths = FDR DefaultRoutes 의 기본 동선. 본 동선은 t0~t1(전체 중 위치)로 초록→노랑→빨강, 70px 마다 방향 화살표.
  곁길(side)은 점선. 입구 = 초록 동그라미, links = 층 이동 파란 네모(누르면 그 층), notes = 느낌표 툴팁.
- 선은 `canvas:CreateLine` (회전된 사각형도 같은 방법, FDR 방식).

## 포에버 신규 던전 9곳 (v0.9.12)
- 게임 지도 그림이 없다. FDR `Data/Minimaps.lua` 의 게임 미니맵 그림 배치(파일 ID, 1002x668 위 위치·크기,
  네 모서리 텍스처 좌표, 겹 순서)로 이어 붙여 그린다 (`ns.NewDungeons`, `drawPieces`). 그림 파일은 게임 것.
- 동선·보스·방 좌표는 FDR 의 그림 층(1000000+) 좌표계 = 미니맵 배치와 같은 1002x668.
- 달라란 2층(지하)은 미니맵 그림이 없어 빈 바탕에 동선·보스만.
- 목록은 던전·공격대 각각 레벨 순 (`ns.Levels`), 신규는 파란 '신규' 표시.

## 위치 보강 (v0.9.13)
- 우두머리가 보이면 그 근처: `NAME_PLATE_UNIT_ADDED`·`PLAYER_TARGET_CHANGED`·`UPDATE_MOUSEOVER_UNIT` 의 `UnitName` 이
  Guide 우두머리 이름(한글)과 같으면 점을 그 자리로. 방 이름이 없는 던전(그림자송곳니·지하감옥·가시덩굴 우리·줄파락·
  혈투의 전장 북쪽)에서 거의 유일한 신호. 이름이 비밀 값이면 무시.
- 다음 우두머리: 동선 순서상 안 잡은 첫 (선택 아닌) 우두머리에 초록 테두리, 아래 띠에 "다음: ○○".
- 입구가 둘인 던전(스트라솔름 329, 마라우돈 349)은 들어와도 입구 점을 찍지 않는다 (어느 문인지 모름).
- 파티원 위치: Forever Dungeon Routes 와 같은 파티 메시지(접두어 `FDRGroup`, `P\t<날개 key>\t<방 영어 이름>`, `W`)를
  주고받는다 → FDR 쓰는 파티원과도 서로 보인다. 그 사람이 있는 방을 주황색 + 이름. 보스 전투 중엔 게임이 메시지를 미룬다.
- QuestieDB 의 인던 안 몹 좌표는 -1,-1 (없음) → 몹 기반 위치는 못 한다.

## 정밀 위치 (v0.9.14, `Locator.lua`)
- 인던 안에서 `C_Navigation.GetDistance()` 는 추적 중인 지점까지의 거리를 준다 (포에버 API 문서: Gethe/wow-ui-source forever 브랜치,
  InGameNavigationDocumentation). `C_SuperTrack.SetSuperTrackedMapPin(TaxiNode, id)` 로 비행 지점을 하나씩 추적하며 거리를 모은다.
- 기준점 = TaxiNodes.db2 의 대륙 0·1 비행 지점 97곳 (`World.lua` ns.Anchors). 던전 가운데에서 본 방향 8칸에 하나씩 골라 돌린다.
  응답 없는 기준점(거리 0/없음, 추적 거부)은 예비에서 바꾸고, 응답하는 대륙을 먼저 쓴다.
- 계산: 최근 2.5초 안의 거리(기준점마다 최신 1개, 4개 이상)로 가우스-뉴턴 최소제곱 (x, y, z). z 는 먼 기준점으로 거의 안 잡혀서 이전 값 쪽으로 약하게 붙잡는다.
  잔차 6야드 이하면 믿고 화살표(GetPlayerFacing, 비밀이면 점). 방·보스 추정보다 우선.
- 층: FDR Floors 의 world 범위(x 북, y 서)와 그림 층의 frame 변환으로 지도 좌표. 겹치는 층은 지금 보는 층 우선.
  포에버 UiMapAssignment 에는 던전 층 높이가 없어 z 로 층을 못 가린다.
- 지키는 것: 시작할 때 사용자 추적(퀘스트·지점·웨이포인트)을 기억하고 멈출 때 되돌림, 사용자가 다른 걸 추적하면 멈춤(빼앗지 않음, `/던전 정밀` 로 다시),
  큰 지도가 열리면 잠시 멈추고 되돌림(지도 핀 깜빡임), 측정 중 화면 추적 표시 숨김, 거리가 비밀 값이면 멈춤.
  던전 지도 창이 열려 있고 그 인던을 보고 있을 때만 잰다.
- 원리는 Dungeon Maps(KullThran, 라이선스 표시 없음/CurseForge ARR)에서 봤다. 코드는 직접 짰다.
- **게임에서 아직 확인 안 함**: 다른 대륙 비행 지점까지 거리가 오는지, 정확도, 추적 되돌리기.

## 이번 판 기록 (v0.9.17, `Run.lua`)
- 새로 들어오면 시작, 선택 아닌 우두머리를 다 잡으면 끝(채팅에 완료 시간·경험치). /reload·2시간 안 재입장은 이어 감, 잡은 우두머리와 다시 싸우면 새로.
- 우두머리마다 잡은 시각(구간)을 목록 옆에, 경험치는 PLAYER_XP_UPDATE 차이(레벨업 넘김 포함), 시간당·레벨업까지 남은 시간.
- 잡몹 무리별 경험치(DungeonForever)는 인던 안 몹 배치 데이터가 공개된 게 없어서 못 함 (DungeonForever 는 소스 비공개).
