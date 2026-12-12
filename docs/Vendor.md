# 남의 애드온 넣기 (tools/vendor/vendor.py)

오픈소스(MIT·GPL) 애드온을 그대로 우리 배포(애드온 도우미)에 넣는다. 코드는 바꾸지 않고, 원작자 라이선스 파일을 둔다.
바꾸는 것: toc 의 제목·설명·사용법(한국어, 도우미 목록용)·X-Since·X-Vendor 줄, `@project-version@` → 원본 버전
(우리 빌드가 우리 버전을 새기지 않게). 폴더마다 VENDOR.txt 에 출처·버전·라이선스.

| 폴더 | 원본 | 버전 | 라이선스 | 왜 |
|---|---|---|---|---|
| LastBreathForever | github.com/KesaObscura/LastBreathForever | v0.2.6 | MIT | 남은 생존 시간. 체력 % 가 비밀 값이라 게임이 구간별로 투명도를 정하게 하는 복잡한 방식(5천 줄) — 다시 짜는 것보다 검증된 원본 |
| MeioPlates | github.com/MeioNeiz/MeioPlates | v1.2.0 | MIT | 이름표 남은 공격 횟수. 전투 기록 없이 내 시전·툴팁으로 피해 추정(4천 줄) |
| Fellowstep | github.com/JTensai/Fellowstep | v0.6.0 | MIT | 파티 퀘스트 진행. 파티원도 깔아야 함 |
| MeioAutoRank | github.com/MeioNeiz/MeioAutoRank | v1.2.0 | MIT | 새 랭크를 배우면 단축바 교체 (보안 단축바 조작이라 검증된 원본) |
| ForeverQuestPins | github.com/TylerAkins/forever-quest-pins | v1.5.1 | GPL-3.0 | 받을 수 있는 퀘스트 시작 위치·NPC 툴팁·이름표 아이콘·퀘스트 찾기. QuestieDB 필요. 1.3.0 은 베타 추적 창(끈 상태에서도 모듈을 만들어 블리자드 추적 창 관리 표에 씀)과 길 안내 쓰기로 추적 창·지도가 오염돼 퀘스트 진행도가 안 바뀌는 문제 → 1.5.1 (베타 추적 창 제거, 보안 호출) |
| GatherLite | github.com/Wuild/GatherLite | 8.2.0 | GPL-3.0 (원래 코드 MIT) | 채집 지도. 약초·광석·상자 위치 2만 6천 곳(objectID 기준), 지역 경로, 낚시. 한국어 노드 이름(koKR) 있음 — 채집 후보 중 유일 |
| FarmModeForever | github.com/paradosi/FarmMode-Forever | v1.1.1 | MIT | /farm 큰 미니맵 + 약초·광석 찾기 번갈아 켜기 (주문 번호 기준이라 언어 무관) |
| SkillUpForever | github.com/cjber/skillup-forever 릴리스 forever zip | v1.22.3 | GPL-3.0 | 전문기술 창에 숙련도 확률·색 구간·비용, 숙련도 경로·장보기. 한국어 화면(koKR). 공용 라이브러리 ForeverCore 가 소스 저장소엔 없고 배포 zip 의 Libs/ForeverCore 에만 있다 → 소스로 넣으면 "ForeverCore failure to load: missing" (0.9.26 실수). 배포 zip 통째로(raw) |
| QuestieDB | github.com/Questie/QuestieDB 릴리스 Forever zip | v1.1.13 | GPL-3.0 | Fellowstep·ForeverQuestPins 가 쓰는 퀘스트 데이터 (약 38MB) |

업데이트: vendor.py 의 tag 를 바꾸고 `python -I tools/vendor/vendor.py [이름]` → 커밋 → 릴리스.
최신 태그는 `git ls-remote --tags --sort=-v:refname <저장소>` 로 본다 (그냥 정렬하면 v1.9.5 가 v1.22.3 보다 뒤로 와서 옛 버전을 고르게 된다 — 0.9.26 실수).
배포 zip(GitHub Release 첨부)이 있으면 그걸 쓴다: 빌드 때 라이브러리를 끼워 넣는 애드온이 있다(SkillUpForever). raw 로 넣을 때 CLAUDE.md·AGENTS.md·.claude 는 vendor.py 가 지운다.
화면 글자: LastBreathForever·ForeverQuestPins·GatherLite·SkillUpForever 는 한국어, 나머지는 영어. X-Since: 처음 넣은 4개 0.9.17, MeioAutoRank·ForeverQuestPins 0.9.18, GatherLite·FarmModeForever·SkillUpForever 0.9.26 (vendor.py 의 since).

### 못 넣은 인기 애드온 (2026-12-09 조사)
CurseForge 포에버 인기 상위(Questie·Auctionator·DBM·Details·RareScanner·Leatrix Plus·Bagnon 등)는 대부분 다시 배포할 수 없다:
DBM·Details = All Rights Reserved, Bagnon·BigWigs·HandyNotes·BugSack·CraftInfoAnywhere = 라이선스 파일 없음, Auctionator = GitHub 저장소 없음, Leatrix = ARR.
Questie 는 GPLv3 지만 받을 수 있는 퀘스트(ForeverQuestPins)·퀘스트 비서와 지도 표시가 겹친다. 이런 건 CurseForge 앱으로 직접 설치.
채집·전문기술 후보 중 Blackthornes Tradeskills·ForeverArtisan = ARR, NodeSight = 라이선스 없음. GatherMate2(GPLv2)는 저장소에 한국어 노드 이름이 없고 데이터가 별도 애드온이라 GatherLite 로.
Better Tracking(MIT)은 FarmMode 의 번갈아 켜기와 겹쳐 뺌.

## 덧붙인 파일 (extra)

원본 코드는 고치지 않고, `tools/vendor/extra/<이름>/` 의 파일을 복사해 toc 맨 끝에 올린다 (vendor.py 의 `extra`). 원본과 같은 라이선스.

- ForeverQuestPins/KLearn.lua: 퀘스트 데이터(클래식 기준)와 포에버 실제 퀘스트가 어긋나는 것을 NPC 대화 결과로 바로잡는다.
  - NPC 와 대화했는데 데이터상 줄 퀘스트를 안 주면 그 캐릭터에서 숨김(`npc-not-offered`). 3레벨 오르거나 선행 퀘스트를 끝내면 다시 보임 (v0.9.28 전에는 레벨이 하나만 바뀌어도 다시 떠서 헛걸음 반복).
  - 퀘스트를 주는 대화가 3가지다: 대화 창, 인사 창, 바로 퀘스트 창. 원본은 이번 접속 동안만 기억하고 인사 창은 놓친다. KLearn 은 3가지 모두에서 NPC 가 준 퀘스트 위치를 `ForeverQuestPinsDB.kLearn` 에 저장해 다음 접속에도 지도에 둔다.
  - 회색(낮은 레벨) 퀘스트도 기본으로 보이게 함 (원본 기본값은 숨김). 기존 사용자도 한 번 켜 줌, 그 뒤 `/fqp trivial` 로 끈 건 유지.
  - `/퀘핀` 보정 내역, `/퀘핀 지우기` 숨김 풀기. `/fqp unhide all` 도 같이 푼다.
- ForeverQuestPins/KLevel.lua: 퀘스트 레벨대 고르기. 큰 지도 위쪽 [퀘스트 레벨] 버튼 → 최소·최대 슬라이더(전체 / 내 레벨±3). 기본값 내 레벨±3 (레벨 따라감), `/퀘핀 레벨 20 30`·`/퀘핀 레벨 3`·`/퀘핀 레벨 전체`. 캐릭터별 `ForeverQuestPinsDB.kLevel`. 퀘스트 레벨(게임 값, 없으면 데이터의 최소 레벨) 기준, 판정 사유 `level-range`. 버튼의 부모는 WorldMapFrame (지도 스크롤 영역·캔버스 자식 목록은 블리자드 핀 배치가 읽으니 건드리지 않음, v0.9.27).
- ForeverQuestPins/KGame.lua (v0.9.28): 게임이 아는 퀘스트 줄거리(`C_QuestLine`, 블리자드 지도의 퀘스트 제안과 같은 정보)로 느낌표를 한 번 더 거른다.
  - 계기: "배신"(3504, 벨그롬 록마울) — 퀘스트 데이터는 선행 없이 44레벨이면 준다고 하지만 포에버에서 안 줌. Wowhead 포에버에선 연계가 3504→3505→91497(신도레이의 인장)→91500→91531 로 바뀌어 있다 (클래식 데이터의 3506·3507 대신 포에버 신규 퀘스트).
  - 판정: `GetQuestLineInfo(퀘스트, 지도, true)` 로 게임이 아는 줄거리면, `RequestQuestLinesForMap` → `QUESTLINE_UPDATE` 뒤 `GetAvailableQuestLines(지도)` 에 그 줄거리가 없을 때만 숨김(`game-unavailable`). 게임이 모르는 퀘스트, 목록이 빈 지도, 회색(`C_QuestLog.IsQuestTrivial`) 퀘스트, 같은 줄거리의 다른 단계가 열린 경우는 판단하지 않는다(틀리게 숨기지 않게).
  - 지도 목록은 지도마다 60초에 한 번(퀘스트를 받거나 끝내면 5초 간격으로) 묻는다. 전투 중엔 안 묻는다.
  - `/퀘핀 확인 [번호]`: 이 지도에서 게임이 받을 수 있다고 한 줄거리 목록과, 그 퀘스트의 데이터 판정·게임 판정. 게임 안에서 C_QuestLine 이 클래식 퀘스트까지 아는지는 아직 확인 전.
