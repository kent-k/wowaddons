# 편의 모음 (QoLKit) — 개발 문서

> 상태: 구현 (v0.5.0) · 작성 2026-11-10
> 대상 클라이언트: WoW 포에버 1.60.x (Interface 16001)

## 1. 한 줄 요약

클래식 기본 UI 에 없는 작은 편의 기능을 한 애드온에 모았다. 기능마다 켜고 끌 수 있고 (`/편의` 설정 창), 기본은 모두 켜짐.
던전 안 퀘스트 목록은 던전 네비(DungeonNav) 지도 창에 붙인다.

## 2. 기능

| 기능 | 하는 일 | 쓰는 API | 주의 |
|---|---|---|---|
| 빠른 줍기 | 자동 줍기 상태에서 루팅 창이 뜨는 즉시 전부 줍는다 | `LOOT_READY`, `GetNumLootItems`, `LootSlot` | 자동 줍기(게임 설정)가 꺼져 있으면 동작 안 함 → 설정 창에서 켜는 버튼 제공. 줍기 키(Shift)로 뒤집은 경우도 존중 |
| 회색 템 판매 | 상인 창을 열면 가방의 회색(잡동사니) 아이템을 판다 | `MERCHANT_SHOW`, 가방 API, `UseContainerItem` | 한 번에 너무 많이 팔면 서버가 거절 → 0.2초 간격으로 나눠 판다. 판 금액을 채팅에 한 줄 |
| 자동 수리 | 수리 가능한 상인이면 내 돈으로 모두 수리 | `CanMerchantRepair`, `GetRepairAllCost`, `RepairAllItems` | 클래식에는 길드 은행이 없어 길드 수리는 없음. 돈이 모자라면 안내만 |
| 쿨다운 숫자 | 단축바 아이콘 위에 남은 시간을 숫자로 | 게임 설정 `countdownForCooldowns` 이 있으면 그걸 켬. 없으면 쿨다운 프레임 `SetCooldown` 에 걸어서 직접 표시 | 직접 표시는 2초 이상(전역 쿨다운 제외), 아이콘 크기 20px 이상만 |
| 우편 모두 받기 | 우편함에 [모두 받기] 버튼. 돈과 아이템을 차례로 받는다 | `GetInboxHeaderInfo`, `TakeInboxMoney`, `TakeInboxItem` | 대금 청구(착불) 우편은 건너뜀. 가방이 꽉 차면 멈춤. 0.3초 간격 |
| 퀘스트 빠른 진행 | Shift 를 누른 채 NPC 와 대화하면 수락/완료를 자동으로 누른다 | `QUEST_DETAIL`→`AcceptQuest`, `QUEST_PROGRESS`→`CompleteQuest`, `QUEST_COMPLETE`→`GetQuestReward` | 보상을 골라야 하는 퀘스트는 멈춘다 (직접 고르게). 설정에서 "Shift 없이 항상" 선택 가능 |
| 내 위치(좌표) (v0.8.1) | `/위치`(`/좌표`, `/loc`) 로 지역·좌표 출력, `/위치 채팅` 은 채팅 입력칸에 넣기(자동 전송 안 함), `/위치 표시` 는 화면 좌표 창(끌어 옮김, 위치 저장). 큰 지도 아래에 내 좌표 + 마우스 좌표 | `C_Map.GetBestMapForUnit`, `C_Map.GetPlayerMapPosition`, `WorldMapFrame.ScrollContainer:GetNormalizedCursorPosition` | 인던 안 등 좌표가 막힌 곳은 "좌표 없음". 기본 게임에는 좌표 명령이 없다 |
| 마법봉 알림 (v0.8.2 → v0.9.0 에서 표시판으로 옮김) | 표시판(WatchKit)의 '자동 반복' 항목 + 단축바 반짝으로 대체 | — | — |
| 던전 퀘스트 목록 (DungeonNav) | 인던 안에서 지도 창 옆에 그 던전의 퀘스트와 목표 진행도 | 퀘스트 목록의 지역 머리글 = 던전 이름 | 머리글이 접혀 있으면 목표를 못 읽음 → 안내 |

## 3. 설정 창 (`/편의`)

- 와우 기본 틀(`BasicFrameTemplateWithInset`) 360 x 400. 기능마다 체크박스 + 설명 한 줄.
- 빠른 줍기 줄에 "게임의 자동 줍기: 켜짐/꺼짐 [켜기]".
- 퀘스트 줄에 "Shift 누를 때만 / 항상" 선택.
- 저장: `QoLKitDB` (공용 — 모든 캐릭터 같은 설정).

## 4. 게임 안 안내 (저장소 규칙)

- 접속 시 한 줄: 버전 + `/편의`.
- `/편의` 설정 창, `/편의 도움말`, 별칭 `/qol`, `/qolkit`.
- 기능이 실제로 무언가 했을 때만 채팅 한 줄 (예: "회색 아이템 7개 판매: 1실 23동", "수리: 2금 10실").
- `.toc` 의 `X-Usage-N` → 애드온 도우미 [사용법].

## 5. 파일

```
addons/QoLKit/
  QoLKit.toc
  Core.lua        설정 DB, 모듈 등록, 설정 창, 명령어
  Loot.lua        빠른 줍기
  Merchant.lua    회색 템 판매, 자동 수리
  Cooldown.lua    쿨다운 숫자
  Mail.lua        우편 모두 받기
  Quest.lua       퀘스트 빠른 진행
  Coords.lua      내 위치(좌표): /위치, 지도 좌표, 화면 좌표 창
addons/DungeonNav/DungeonNav.lua   던전 퀘스트 목록 패널 추가
```

## 6. 확인할 것 (게임 안)

- 빠른 줍기가 실제로 빨라지는지, 줍기 키로 끈 경우 줍지 않는지
- 회색 판매 금액 표시, 수리 금액 표시
- `countdownForCooldowns` 설정이 이 클라이언트에 있는지 (`/편의 도움말` 에 어느 방식인지 표시)
- 우편 첨부 개수 (클래식은 1개일 수도 있음 — 코드는 개수와 무관하게 동작)
- 퀘스트 목록 머리글이 던전 이름과 같은지 (다르면 던전 퀘스트 목록이 비어 보임)

## 7. 나중에

- 자원·재료 트래커, 클릭 캐스팅, 이름표 (QoL 로드맵 2~4순위) — 각각 별도 문서로.

## v0.9.18
- 다음 정류장에서 내리기 (`Taxi.lua`): `UnitOnTaxi` 동안 버튼, `TaxiRequestEarlyLanding()` (보호 안 됨). 경로 이름은 `TakeTaxiNode` 를 hooksecurefunc 해서 `GetNumRoutes`·`TaxiGetNodeSlot`·`TaxiNodeName`. 아이디어 MeioNextStop(MIT).
- 희귀 몹 알림 (`Rares.lua`): 이름표·대상·마우스오버의 `UnitClassification` 이 rare/rareelite 면 경보음·RaidNotice·채팅 위치, 전투 밖이면 SecureActionButton(macro /target) [대상 잡기]. 기록 QoLKitDB.rares, `/희귀`. 같은 몹 5분에 한 번. 아이디어 MeioRares(MIT).
- 장비 용도 (`Role.lua`): 아이템 툴팁 줄(+힘, 착용 효과: 치유량·주문 피해·전투력·치명타·적중·방어 숙련·회피·무기 막기·방패 막기·5초마다 마나)을 읽어 능력치 × 역할 가중치로 탱커/근접/원거리 물리/캐스터/힐러 점수, 10% 이상만 표시. 종류 힌트(마법봉·활·총·석궁·지팡이·방패·판금·보조장비). 내 역할 = `/용도` 직접 지정 > 특성(GetTalentTabInfo 최다 계열, 5점 이상) > 직업 기본. 1위 역할이 내 역할이면 초록 "내 캐릭터에 맞는 장비", 30%↑ 역할 중 하나면 "일부 맞음", 아니면 회색+"내 역할 장비 아님". 툴팁에 빨간 글이 있으면 "착용할 수 없음".
  - 비교: 두 템을 같은 역할로 잰다(내 역할 중 두 템 점수 합이 제일 큰 역할). 점수 = 능력치 × 가중치 + 무기 초당 공격력 × 6(근접·원거리)/3(탱커) × 속도 보정(주무기 2.6·양손 3.3·원거리 2.8보다 느리면 +, 보조 무기 1.8보다 빠르면 +, 최대 ±10%). 같은 칸 착용 장비(C_TooltipInfo.GetInventoryItem, 없으면 숨은 툴팁)와 비교. 반지·장신구는 둘 중 약한 쪽, 양손 무기는 주+보조 합, 빈 칸이면 "끼면 이득". ±3% 안은 "비슷함", % 분모 바닥값 10. 옆의 착용 중 툴팁에는 점수만, "아이템 교체 시 나타나는 변화" 이후 줄은 안 읽음.
  - 읽기: 기본 능력치는 "지능 +17"(포에버)·"+17 지능" 둘 다. 착용 효과 한 줄에 여러 수치면 쉼표로 나눠 각각("치유량 최대 26만큼, 주문 공격력 최대 9만큼"), 수치는 "N만큼" > "+N" > "N%" 순. 사용 효과는 ×0.2(가동률), 적중 시 효과는 피해량(범위 평균, procdmg)이나 능력치 ×0.15, 못 읽으면 procflat. 오른쪽 글의 "속도 N"을 무기 속도로.
  - 경매장: AuctionHouseFrame.BrowseResultsFrame.ItemList.ScrollBox 에 ScrollUtil.AddInitializedFrameCallback, 무기·방어구 줄을 C_TooltipInfo.GetItemKey(없으면 GetItemByID)로 판정해 초록(내 역할)/노랑(일부)/빨강(착용 불가) 띠.
