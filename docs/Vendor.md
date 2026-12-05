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
| ForeverQuestPins | github.com/TylerAkins/forever-quest-pins | v1.3.0 | GPL-3.0 | 받을 수 있는 퀘스트 시작 위치·NPC 툴팁·이름표 아이콘·퀘스트 찾기. QuestieDB 필요 |
| QuestieDB | github.com/Questie/QuestieDB 릴리스 Forever zip | v1.1.7 | GPL-3.0 | Fellowstep·ForeverQuestPins 가 쓰는 퀘스트 데이터 (약 38MB) |

업데이트: vendor.py 의 tag 를 바꾸고 `python -I tools/vendor/vendor.py [이름]` → 커밋 → 릴리스.
화면 글자: LastBreathForever·ForeverQuestPins 는 한국어, 나머지는 영어. X-Since: 처음 넣은 4개 0.9.17, MeioAutoRank·ForeverQuestPins 0.9.18 (vendor.py 의 since).

## 덧붙인 파일 (extra)

원본 코드는 고치지 않고, `tools/vendor/extra/<이름>/` 의 파일을 복사해 toc 맨 끝에 올린다 (vendor.py 의 `extra`). 원본과 같은 라이선스.

- ForeverQuestPins/KLearn.lua: 퀘스트 데이터(클래식 기준)와 포에버 실제 퀘스트가 어긋나는 것을 NPC 대화 결과로 바로잡는다.
  - NPC 와 대화했는데 데이터상 줄 퀘스트를 안 주면 그 캐릭터에서 숨김(`npc-not-offered`). 레벨이 바뀌거나 선행 퀘스트를 끝내면 다시 보임.
  - 퀘스트를 주는 대화가 3가지다: 대화 창, 인사 창, 바로 퀘스트 창. 원본은 이번 접속 동안만 기억하고 인사 창은 놓친다. KLearn 은 3가지 모두에서 NPC 가 준 퀘스트 위치를 `ForeverQuestPinsDB.kLearn` 에 저장해 다음 접속에도 지도에 둔다.
  - 회색(낮은 레벨) 퀘스트도 기본으로 보이게 함 (원본 기본값은 숨김). 기존 사용자도 한 번 켜 줌, 그 뒤 `/fqp trivial` 로 끈 건 유지.
  - `/퀘핀` 보정 내역, `/퀘핀 지우기` 숨김 풀기. `/fqp unhide all` 도 같이 푼다.
- ForeverQuestPins/KLevel.lua: 퀘스트 레벨대 고르기. 큰 지도 위쪽 [퀘스트 레벨] 버튼 → 최소·최대 슬라이더(전체 / 내 레벨±3). 기본값 내 레벨±3 (레벨 따라감), `/퀘핀 레벨 20 30`·`/퀘핀 레벨 3`·`/퀘핀 레벨 전체`. 캐릭터별 `ForeverQuestPinsDB.kLevel`. 퀘스트 레벨(게임 값, 없으면 데이터의 최소 레벨) 기준, 판정 사유 `level-range`.
