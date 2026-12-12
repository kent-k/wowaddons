# 본섭(retail) 지원

2026-12-12 시작. 사용자는 5년 만에 복귀(블러드엘프 흑마법사, 마법부여·재봉술). 본섭 클라이언트 12.1.7.71319 (Interface 120107).

## 애드온 도우미
- 게임 폴더 = 와우 폴더. 그 안의 `_forever_`·`_retail_` 을 둘 다 찾고, 애드온마다 `flavors`(빌드가 toc Interface 로 정함: 16001 → forever, 100000 이상 → retail)에 맞는 폴더에만 깐다.
- 설치 기록(wowaddons-manifest.json)은 게임 폴더마다 따로. 본섭 폴더에 기록이 없으면 포에버 기록 버전을 빌려 X-Since 새 애드온 자동 설치를 판단 → 포에버를 쓰던 PC 는 본섭 애드온도 자동으로 깔린다.
- 목록에 [본섭] 표시. 이 PC 에 없는 게임용 애드온은 목록에서 뺀다.

## 12.1 제한 (만들 수 있는 것)
- 12.1 은 애드온이 오라(버프·디버프) 값을 읽지 못하게 막았다 → 위크오라·로테이션 도우미(Hekili)·쿨다운 공유(OmniCD) 류는 본섭에서 안 됨. "보여 주기만" 하는 애드온은 됨.
- 블리자드 기본 기능이 된 것: 피해량 측정기(설정 > 게임 플레이 향상), 우두머리 경고·타임라인, 쿨다운 관리자, 편집 모드.
- 그래서 우리 본섭 애드온은 전투 밖: 전문기술(ProfKit), 주간 할 일, 길 안내, 한국어 안내.

## 쓸 수 있는 오픈소스 (조사)
- MIT: Frurox/MidnightProfessionTracker (보물·지식 책), 84nk5y/BetterTracker (주간 지식·명성·전역 퀘스트). 둘 다 영어 이름으로 전문기술을 찾아 한국어 게임에서 안 맞아서 그대로 넣지 않고 데이터만 옮김 (ProfKit).
- 라이선스 없음(못 넣음): lixard-wow/ProfessionKnowledgeTreasures, myu-westfall/MyusKnowledgePointsTracker. Midnight Routine·CraftSim·Concentration Tracker 는 GitHub 저장소 확인 전.
