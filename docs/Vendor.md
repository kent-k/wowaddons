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
