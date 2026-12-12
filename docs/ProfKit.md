# 전문기술 비서 (ProfKit) — 본섭 한밤

본섭(12.1.x, `## Interface: 120107, 120105`) 전용. 애드온 도우미가 `_retail_\Interface\AddOns` 에 깐다.

## 보여 주는 것 (/전문, 애드온 묶음 버튼)
- 내 주 전문기술(GetProfessions → GetProfessionInfo 의 7번째 값 skillLine)마다:
  - 한밤 숙련도: 하위 전문기술 줄 = `C_TradeSkillUI.GetAllProfessionTradeSkillLines()` 중 `parentProfessionID == skillLine` 인 것의 가장 큰 번호 → `GetProfessionInfoBySkillLineID`.
  - 안 쓴 지식: Data.lua `ns.KnowledgeCurrency[skillLine]` 화폐 수량, 없으면 `C_ProfSpecs.GetCurrencyInfoForSkillLine(하위).numAvailable`.
  - 집중력: `C_TradeSkillUI.GetConcentrationCurrencyID(하위)` → 화폐 quantity/maxQuantity.
  - 이번 주 지식: `ns.Weekly` 퀘스트 번호가 `IsQuestFlaggedCompleted` 면 챙긴 것. quest 는 하나만(그중 아무거나), treasures(2)·disenchant·gathering 은 개수. 초기화까지 `C_DateAndTime.GetSecondsUntilWeeklyReset`.
  - 보물(한 번만): `ns.Treasures` 중 퀘스트가 안 끝난 것, [길 안내] = `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint` (보안 호출, 전투 중 거절).
  - 지식 책: `ns.Books` 중 안 산 것, 명성 조건은 `C_MajorFactions.GetCurrentRenownLevel`.
- 접속 6초 뒤 채팅 한 줄 요약 (`ProfKitDB.loginSummary`, 창 아래 버튼).
- 이름은 게임 언어로: 아이템 `C_Item.GetItemNameByID`(없으면 받아 오기 요청 후 영어), 지역 `C_Map.GetMapInfo`, 진영 `GetMajorFactionData`. 상인 이름은 영어(번호로 이름을 얻는 API 없음).

## 데이터 (Data.lua)
`python -I tools/profkit/build_data.py <MidnightProfessionTracker> <BetterTracker>` 로 만든다 (두 저장소를 clone 한 폴더).
- 보물·지식 책: github.com/Frurox/MidnightProfessionTracker (MIT) — 원본은 영어 전문기술 이름으로 내 전문기술을 찾아 한국어 게임에서 안 맞음.
- 주간 퀘스트·지식 화폐: github.com/84nk5y/BetterTracker (MIT) — 원본은 "Midnight Tailoring" 같은 영어 이름으로 하위 전문기술을 찾음.
- 라이선스 고지: addons/ProfKit/LICENSE-data.txt. 원본의 이상한 퀘스트 번호(85393700)는 버림 (200000 이상).
- 아직 없는 것: 주간 논문(주문각인 제작품), 다크문 축제 전문기술 퀘스트, 12.1 에서 새로 생긴 보물이 있다면 그것. 게임 안 확인 전.
