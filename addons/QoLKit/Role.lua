-- 장비 용도: 아이템 툴팁에 "용도: 힐러 60% · 캐스터 40%" 처럼 어느 직업군 장비인지 비율로.
-- 툴팁 글(+힘, 착용 효과: 치유량 …)과 아이템 종류(마법봉·활·방패 …)를 읽어 역할별 점수를 매긴다.
-- 점수 = 능력치 수치 × 역할별 가중치 (클래식 기준 대략적인 값어치). 정확한 시뮬레이션이 아니라 "누구 템인가" 감.
-- 지금 캐릭터 역할(특성 제일 많이 찍은 계열, 없으면 직업 기본, /용도 로 직접 지정)과 맞으면 초록 강조 — 잘못 입찰 방지.
local _, ns = ...

local ROLES = {
  { key = "tank",   name = "탱커",       color = "|cff6fa8ff" },
  { key = "melee",  name = "근접 딜러",  color = "|cffff6f6f" },
  { key = "ranged", name = "원거리 물리", color = "|cffaad372" },
  { key = "caster", name = "캐스터",     color = "|cffc77dff" },
  { key = "healer", name = "힐러",       color = "|cff6fffb0" },
}

-- 능력치 1 단위의 역할별 값어치
local W = {
  str      = { tank = 0.5, melee = 1.0 },
  agi      = { tank = 0.4, melee = 0.8, ranged = 1.0 },
  sta      = { tank = 0.6, melee = 0.15, ranged = 0.15, caster = 0.1, healer = 0.1 },
  int      = { caster = 0.8, healer = 0.8 },
  spi      = { caster = 0.3, healer = 0.7 },
  ap       = { melee = 0.5, ranged = 0.25, tank = 0.15 },
  rap      = { ranged = 0.5 },
  crit     = { melee = 12, ranged = 12 },
  hit      = { melee = 12, ranged = 12, tank = 4 },
  spellcrit = { caster = 12, healer = 6 },
  spellhit = { caster = 12 },
  spelldmg = { caster = 0.9 },
  dmgheal  = { caster = 0.6, healer = 0.35 },    -- 피해와 치유 둘 다
  heal     = { healer = 0.5 },
  mp5      = { healer = 2.0, caster = 0.8 },
  defense  = { tank = 1.2 },
  dodge    = { tank = 12, melee = 3 },
  parry    = { tank = 12 },
  block    = { tank = 10 },
  blockval = { tank = 0.3 },
}

-- 툴팁 한 줄 → (능력치, 수치). 한국어 우선, 영어도 조금
local BASIC = {
  { "힘", "str" }, { "민첩성", "agi" }, { "체력", "sta" }, { "지능", "int" }, { "정신력", "spi" },
  { "Strength", "str" }, { "Agility", "agi" }, { "Stamina", "sta" }, { "Intellect", "int" }, { "Spirit", "spi" },
}

local function has(s, ...)
  for i = 1, select("#", ...) do
    if not s:find((select(i, ...)), 1, true) then return false end
  end
  return true
end

local function parseLine(s)
  local n = tonumber(s:match("(%d+%.?%d*)"))
  if not n then return end
  -- 기본 능력치: "+10 힘"
  local plus, word = s:match("^%+(%d+)%s+(.+)$")
  if plus then
    word = word:gsub("%s+$", "")
    for _, b in ipairs(BASIC) do
      if word == b[1] then return b[2], tonumber(plus) end
    end
    if word:find("방어도") or word:find("저항") or word:find("Armor") or word:find("Resist") then return end
  end
  local equip = s:find("착용 효과", 1, true) or s:find("Equip:", 1, true) or plus
  if not equip then return end
  if has(s, "치유") and (has(s, "피해") or has(s, "공격력")) then return "dmgheal", n end
  if has(s, "Healing") and has(s, "Damage") then return "dmgheal", n end
  if has(s, "치유") or has(s, "healing") then return "heal", n end
  if has(s, "마나") and has(s, "5초") or has(s, "mana per 5") then return "mp5", n end
  if has(s, "원거리 전투력") or has(s, "ranged attack power") then return "rap", n end
  if has(s, "전투력") or has(s, "Attack Power") then return "ap", n end
  if has(s, "극대화") or (has(s, "주문") and has(s, "치명타")) or has(s, "spell critical") then return "spellcrit", n end
  if has(s, "주문") and has(s, "적중") or has(s, "hit with spells") then return "spellhit", n end
  if has(s, "주문") and (has(s, "피해") or has(s, "공격력")) or has(s, "계열") and has(s, "피해") or has(s, "spell damage") then return "spelldmg", n end
  if has(s, "치명타") or has(s, "critical strike") then return "crit", n end
  if has(s, "적중") or has(s, "chance to hit") then return "hit", n end
  if has(s, "방어 숙련") or has(s, "Defense") then return "defense", n end
  if has(s, "회피") or has(s, "dodge") then return "dodge", n end
  if has(s, "무기 막기") or has(s, "parry") then return "parry", n end
  if has(s, "방패") and has(s, "피해량") or has(s, "block value") then return "blockval", n end
  if has(s, "방패") or has(s, "막을 확률") or has(s, "block") then return "block", n end
end

-- 종류로 기본 점수 (능력치가 없는 흰 템도 감이 오게)
local function typeHints(link, score)
  local getInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not getInfo then return end
  local ok, _, _, _, equipLoc, _, classID, subID = pcall(getInfo, link)
  if not ok then return end
  local function add(t) for k, v in pairs(t) do score[k] = (score[k] or 0) + v end end
  if classID == 2 then
    if subID == 19 then add({ caster = 6, healer = 4 })                         -- 마법봉
    elseif subID == 2 or subID == 3 or subID == 18 then add({ ranged = 10 })   -- 활·총·석궁
    elseif subID == 10 then add({ caster = 3, healer = 3 })                    -- 지팡이
    elseif subID == 16 then add({ melee = 4, ranged = 2 })                     -- 투척
    end
  elseif classID == 4 then
    if subID == 6 then add({ tank = 6, healer = 2 })                           -- 방패
    elseif subID == 4 then add({ tank = 2, melee = 2 })                        -- 판금
    end
  end
  if equipLoc == "INVTYPE_HOLDABLE" then add({ caster = 4, healer = 4 }) end   -- 보조장비(손에 쥠)
end

local ROLE_BY_NAME = {}
for _, r in ipairs(ROLES) do ROLE_BY_NAME[r.name] = r.key; ROLE_BY_NAME[r.name:gsub("%s", "")] = r.key end
ROLE_BY_NAME["근접"], ROLE_BY_NAME["원거리"], ROLE_BY_NAME["딜러"] = "melee", "ranged", "melee"

-- 직업 기본 역할, 특성 계열(1·2·3번 탭)별 역할
local CLASS_ROLES = {
  WARRIOR = { "tank", "melee" },            PALADIN = { "tank", "melee", "healer" },
  HUNTER  = { "ranged" },                   ROGUE   = { "melee" },
  PRIEST  = { "healer", "caster" },         SHAMAN  = { "healer", "caster", "melee" },
  MAGE    = { "caster" },                   WARLOCK = { "caster" },
  DRUID   = { "tank", "melee", "healer", "caster" },
}
local TAB_ROLES = {
  WARRIOR = { { "melee" }, { "melee" }, { "tank" } },
  PALADIN = { { "healer" }, { "tank" }, { "melee" } },
  PRIEST  = { { "healer" }, { "healer" }, { "caster" } },
  SHAMAN  = { { "caster" }, { "melee" }, { "healer" } },
  DRUID   = { { "caster" }, { "tank", "melee" }, { "healer" } },
}

local function talentTab()
  if not GetTalentTabInfo then return nil end
  local best, bestPts = nil, 0
  for i = 1, 3 do
    local ok, a, b, c, d, e = pcall(GetTalentTabInfo, i)
    if ok then
      -- 클라이언트마다 반환 순서가 달라서, 0~61 사이 숫자 중 마지막 것을 찍은 점수로 본다
      local pts
      for _, v in ipairs({ a, b, c, d, e }) do
        if type(v) == "number" and v >= 0 and v <= 61 and not (issecretvalue and issecretvalue(v)) then pts = v end
      end
      if pts and pts > bestPts then best, bestPts = i, pts end
    end
  end
  if bestPts >= 5 then return best, bestPts end
end

-- 내 역할 집합과 그 근거
function ns.MyRoles()
  local set, why = {}, nil
  local custom = QoLKitDB and QoLKitDB.myRoles
  if type(custom) == "table" and next(custom) then
    for k in pairs(custom) do set[k] = true end
    return set, "직접 지정"
  end
  local _, class = UnitClass("player")
  local tab = talentTab()
  if tab and TAB_ROLES[class] and TAB_ROLES[class][tab] then
    for _, k in ipairs(TAB_ROLES[class][tab]) do set[k] = true end
    return set, "특성"
  end
  for _, k in ipairs(CLASS_ROLES[class] or {}) do set[k] = true end
  return set, "직업"
end

-- 툴팁 줄 읽기 --------------------------------------------------------------------------
-- 줄 = { text = 글, red = 빨간 글인가 }. 보이는 툴팁에서도, 툴팁 데이터(C_TooltipInfo)에서도 같은 모양으로

local function clean(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function isRed(r, g, b)
  return r and not (issecretvalue and issecretvalue(r)) and r > 0.9 and g < 0.2 and b < 0.2
end

local function linesFromTooltip(tt)
  local out, name = {}, tt:GetName()
  for i = 2, (tt:NumLines() or 0) do
    local red = false
    local text
    for _, side in ipairs({ "Left", "Right" }) do
      local fs = name and _G[name .. "Text" .. side .. i]
      local s = fs and fs:IsShown() and fs:GetText()
      if type(s) == "string" and s ~= "" and not (issecretvalue and issecretvalue(s)) then
        if side == "Left" then text = clean(s) end
        if isRed(fs:GetTextColor()) then red = true end
      end
    end
    if text then out[#out + 1] = { text = text, red = red } end
  end
  return out
end

local function linesFromData(data)
  local out = {}
  if type(data) ~= "table" or type(data.lines) ~= "table" then return out end
  for i = 2, #data.lines do
    local l = data.lines[i]
    local s = l and l.leftText
    if type(s) == "string" and s ~= "" and not (issecretvalue and issecretvalue(s)) then
      local red = false
      for _, c in ipairs({ l.leftColor, l.rightColor }) do
        if type(c) == "table" and isRed(c.r, c.g, c.b) then red = true end
      end
      out[#out + 1] = { text = clean(s), red = red }
    end
  end
  return out
end

-- 줄 → 능력치 합계 (+ 무기 초당 공격력)
local function statsOf(lines)
  local st = {}
  for _, l in ipairs(lines) do
    local stat, v = parseLine(l.text)
    if stat and W[stat] then st[stat] = (st[stat] or 0) + v end
    local dps = l.text:match("초당 공격력%s*([%d%.]+)") or l.text:match("([%d%.]+) damage per second")
    if dps then st.dps = tonumber(dps) end
  end
  return st
end

local function anyRed(lines)
  for _, l in ipairs(lines) do if l.red then return true end end
  return false
end

-- 역할별 점수 (비율용: 무기 초당 공격력은 빼고, 종류 힌트는 넣는다)
local function roleScores(st, link)
  local score = {}
  for stat, v in pairs(st) do
    for role, w in pairs(W[stat] or {}) do score[role] = (score[role] or 0) + v * w end
  end
  if link then typeHints(link, score) end
  return score
end

-- 내 역할 기준 점수 (비교용: 무기 초당 공격력 포함, 종류 힌트 없음). 내 역할 중 가장 높은 것
local DPS_W = { melee = 6, ranged = 6, tank = 3 }
local function myScore(st)
  local mine = ns.MyRoles()
  local best, bestRole
  for role in pairs(mine) do
    local s = (st.dps or 0) * (DPS_W[role] or 0)
    for stat, v in pairs(st) do
      local w = W[stat] and W[stat][role]
      if w then s = s + v * w end
    end
    if not best or s > best then best, bestRole = s, role end
  end
  return best or 0, bestRole
end

local ROLE_NAME = {}
for _, r in ipairs(ROLES) do ROLE_NAME[r.key] = r.name end

-- 비율과 내 역할 맞음 판정. 돌려줌: 표시 글, "full"|"part"|nil
local function judge(st, link)
  local score = roleScores(st, link)
  local total = 0
  for _, v in pairs(score) do total = total + v end
  if total <= 0 then return nil end
  local list = {}
  for _, r in ipairs(ROLES) do
    local p = (score[r.key] or 0) / total * 100
    if p >= 10 then list[#list + 1] = { r, p } end
  end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  if #list == 0 then return nil end
  local mine = ns.MyRoles()
  -- 맞음: 제일 큰 역할이 내 역할 / 일부: 30% 넘는 역할 중 내 역할이 있음
  local match = mine[list[1][1].key] and "full" or nil
  if not match then
    for _, e in ipairs(list) do if e[2] >= 30 and mine[e[1].key] then match = "part" end end
  end
  local parts = {}
  for _, e in ipairs(list) do
    local pct = math.floor(e[2] + 0.5)
    if match and mine[e[1].key] then
      parts[#parts + 1] = ("|cff00ff00[%s %d%%]|r"):format(e[1].name, pct)
    elseif match == "part" then
      parts[#parts + 1] = ("%s%s %d%%|r"):format(e[1].color, e[1].name, pct)
    else
      parts[#parts + 1] = ("|cff888888%s %d%%|r"):format(e[1].name, pct)
    end
  end
  return table.concat(parts, "  "), match
end

-- 경매장 등 툴팁 없이 판정할 때
function ns.ItemRoleMatch(lines, link)
  local st = statsOf(lines)
  local _, match = judge(st, link)
  if anyRed(lines) then return "red" end
  return match
end

-- 착용 장비 비교 -----------------------------------------------------------------------------

local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

local scanner
local function equippedLines(slot)
  if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
    local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
    if ok and data then return linesFromData(data) end
  end
  if not scanner then
    scanner = CreateFrame("GameTooltip", "QoLKitRoleScanner", nil, "GameTooltipTemplate")
  end
  scanner:SetOwner(UIParent, "ANCHOR_NONE")
  scanner:ClearLines()
  if not scanner:SetInventoryItem("player", slot) then return nil end
  return linesFromTooltip(scanner)
end

local function equipLocOf(link)
  local getInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local ok, _, _, _, loc = pcall(getInfo, link)
  return ok and loc or nil
end

-- 돌려줌: 이 템 점수, 비교 대상 점수(nil = 빈 칸), 비교 대상 설명
local function compareWithEquipped(st, link)
  local loc = equipLocOf(link)
  local slots = loc and SLOTS[loc]
  if not slots then return nil end
  local mineScore, role = myScore(st)
  local function slotScore(slot)
    local id = GetInventoryItemLink("player", slot)
    if not id then return nil, nil end
    if id == link then return false end                    -- 지금 그걸 끼고 있음
    local lines = equippedLines(slot)
    if not lines then return nil, nil end
    return (myScore(statsOf(lines))), id
  end
  local target, what
  if loc == "INVTYPE_2HWEAPON" then
    local a, al = slotScore(16)
    local b = slotScore(17)
    if a == false then return nil end
    if a or b then target, what = (a or 0) + (b or 0), (b and "주·보조 무기 합" or "주무기") end
  elseif #slots == 2 then
    local a, al = slotScore(slots[1])
    local b, bl = slotScore(slots[2])
    if a == false or b == false then return nil end
    if a == nil or b == nil then
      target, what = nil, "빈 칸"                          -- 둘 중 하나 비어 있음
    else
      target = math.min(a, b)
      what = "둘 중 약한 쪽"
    end
  else
    local a = slotScore(slots[1])
    if a == false then return nil end
    target, what = a, nil
  end
  return mineScore, target, what, role
end

local function verdictLine(mineScore, target, what, role)
  local who = ROLE_NAME[role] or "내 역할"
  if target == nil then
    return "|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t |cff00ff00착용 칸이 비어 있음 (끼면 이득)|r", ("|cffaaaaaa%s 점수 %d|r"):format(who, mineScore)
  end
  local diff = mineScore - target
  local base = math.max(math.abs(target), 1)
  local pct = diff / base * 100
  local tail = ("|cffaaaaaa%s 점수: 이 템 %d / 착용 중%s %d|r"):format(who, mineScore, what and ("(" .. what .. ")") or "", target)
  if math.abs(pct) < 3 then
    return "|TInterface\\RaidFrame\\ReadyCheck-Waiting:16|t |cffffd100지금 장비와 비슷함|r", tail
  elseif diff > 0 then
    return ("|TInterface\\Buttons\\Arrow-Up-Up:16|t |cff00ff00지금 장비보다 좋음 +%d%%|r"):format(math.floor(pct + 0.5)), tail
  else
    return ("|TInterface\\Buttons\\Arrow-Down-Up:16|t |cffff4040지금 장비보다 나쁨 %d%%|r"):format(math.floor(pct - 0.5)), tail
  end
end

-- 툴팁 -----------------------------------------------------------------------------------------

local function isEquip(link)
  local fn = (C_Item and C_Item.IsEquippableItem) or IsEquippableItem
  if not fn then return true end
  local ok, v = pcall(fn, link)
  return ok and v
end

local function isCompareTooltip(tt)
  local n = tt:GetName() or ""
  return n:find("^ShoppingTooltip") or n:find("ComparisonTooltip")
end

local function onItem(tt)
  if not ns.Enabled("itemrole") then return end
  if not (tt and tt.GetItem) then return end
  local ok, _, link = pcall(tt.GetItem, tt)
  if not ok or type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return end
  if not isEquip(link) then return end
  local lines = linesFromTooltip(tt)
  local st = statsOf(lines)
  local text, match = judge(st, link)
  local red = anyRed(lines)
  local compare = isCompareTooltip(tt)
  if text then
    if red then
      tt:AddLine("|cff888888용도:|r " .. text)
      tt:AddLine("|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t |cffff4040착용할 수 없음 (빨간 글 참고)|r")
    elseif match == "full" then
      tt:AddLine(" ")
      tt:AddLine("|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t |cff00ff00내 캐릭터에 맞는 장비|r")
      tt:AddLine("용도: " .. text)
    elseif match == "part" then
      tt:AddLine("|cffffd100용도:|r " .. text)
      tt:AddLine("|TInterface\\RaidFrame\\ReadyCheck-Waiting:14|t |cffffd100일부 맞음 (주 용도는 다른 역할)|r")
    else
      tt:AddLine("|cff888888용도:|r " .. text)
      tt:AddLine("|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t |cffff7070내 역할 장비 아님|r")
    end
  end
  if compare then
    -- 옆에 같이 뜨는 "착용 중" 툴팁: 점수만
    local s, role = myScore(st)
    tt:AddLine(("|cffaaaaaa%s 점수 %d|r"):format(ROLE_NAME[role] or "내 역할", s))
  elseif not red then
    local mineScore, target, what, role = compareWithEquipped(st, link)
    if mineScore then
      local head, tail = verdictLine(mineScore, target, what, role)
      tt:AddLine(" ")
      tt:AddLine(head)
      tt:AddLine(tail)
    end
  end
  tt:Show()
end

-- 경매장: 목록 줄마다 내 역할 템이면 초록 띠, 착용 불가면 빨간 띠 -------------------------------

local function linesForKey(itemKey)
  if not (itemKey and itemKey.itemID and C_TooltipInfo) then return nil end
  local data
  if C_TooltipInfo.GetItemKey then
    local ok, d = pcall(C_TooltipInfo.GetItemKey, itemKey.itemID, itemKey.itemLevel or 0, itemKey.itemSuffix or 0, itemKey.requiredLevel or 0)
    if ok then data = d end
  end
  if not data and C_TooltipInfo.GetItemByID then
    local ok, d = pcall(C_TooltipInfo.GetItemByID, itemKey.itemID)
    if ok then data = d end
  end
  return data and linesFromData(data)
end

local function paintRow(row, elementData)
  if not row.qkRole then
    -- 줄 전체 옅은 색 + 왼쪽 굵은 띠 (가격 칸과 안 겹치게 글자는 안 씀)
    row.qkRole = row:CreateTexture(nil, "OVERLAY")
    row.qkRole:SetAllPoints()
    row.qkBar = row:CreateTexture(nil, "OVERLAY")
    row.qkBar:SetPoint("TOPLEFT"); row.qkBar:SetPoint("BOTTOMLEFT"); row.qkBar:SetWidth(4)
  end
  row.qkRole:Hide(); row.qkBar:Hide()
  local function paint(r, g, b, a)
    row.qkRole:SetColorTexture(r, g, b, a); row.qkRole:Show()
    row.qkBar:SetColorTexture(r, g, b, 0.9); row.qkBar:Show()
  end
  if not ns.Enabled("itemrole") then return end
  local key = type(elementData) == "table" and elementData.itemKey
  if not key then return end
  local okI, _, _, _, _, _, classID = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, key.itemID)
  if not okI or (classID ~= 2 and classID ~= 4) then return end   -- 무기·방어구만
  local lines = linesForKey(key)
  if not lines or #lines == 0 then return end
  local _, _, link = pcall(C_Item.GetItemInfo, key.itemID)
  local m = ns.ItemRoleMatch(lines, type(link) == "string" and link or nil)
  if m == "full" then paint(0, 1, 0, 0.18)          -- 초록: 내 역할
  elseif m == "part" then paint(1, 0.8, 0, 0.12)    -- 노랑: 일부
  elseif m == "red" then paint(1, 0, 0, 0.12)       -- 빨강: 착용 불가
  end
end

local ahHooked = false
local function hookAuction()
  if ahHooked or not AuctionHouseFrame then return end
  local list = AuctionHouseFrame.BrowseResultsFrame and AuctionHouseFrame.BrowseResultsFrame.ItemList
  local box = list and list.ScrollBox
  if not (box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return end
  ahHooked = true
  ScrollUtil.AddInitializedFrameCallback(box, function(_, row, elementData) pcall(paintRow, row, elementData) end, AuctionHouseFrame, true)
end

local hooked = false
local function hook()
  if hooked then return end
  hooked = true
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) pcall(onItem, tt) end)
  else
    for _, t in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
      if t then pcall(t.HookScript, t, "OnTooltipSetItem", function(self) pcall(onItem, self) end) end
    end
  end
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("ADDON_LOADED")
  ev:RegisterEvent("AUCTION_HOUSE_SHOW")
  ev:SetScript("OnEvent", function() pcall(hookAuction) end)
  pcall(hookAuction)
end

SLASH_QOLKITROLE1 = "/용도"
SlashCmdList.QOLKITROLE = function(msg)
  msg = strtrim(msg or "")
  QoLKitDB.myRoles = QoLKitDB.myRoles or {}
  if msg == "자동" or msg == "auto" then
    wipe(QoLKitDB.myRoles)
  elseif msg ~= "" then
    wipe(QoLKitDB.myRoles)
    for w in msg:gmatch("[^%s,]+") do
      local k = ROLE_BY_NAME[w]
      if k then QoLKitDB.myRoles[k] = true else ns.say(ns.NG .. "'" .. w .. "' 은(는) 모르는 역할입니다.|r") end
    end
  end
  local set, why = ns.MyRoles()
  local names = {}
  for _, r in ipairs(ROLES) do if set[r.key] then names[#names + 1] = r.color .. r.name .. "|r" end end
  ns.say("내 역할: " .. (#names > 0 and table.concat(names, ", ") or "없음") .. "  " .. ns.DIM .. "(" .. why .. " 기준)|r")
  print(ns.TAG .. "  " .. ns.KEY .. "/용도 힐러|r · " .. ns.KEY .. "/용도 탱커 근접|r 직접 지정 · " .. ns.KEY .. "/용도 자동|r 특성·직업으로")
  print(ns.TAG .. "  역할 이름: 탱커, 근접, 원거리, 캐스터, 힐러")
end

ns.AddModule({
  key = "itemrole",
  title = "장비 용도 표시",
  desc = "장비에 마우스를 올리면 어느 직업군 템인지 비율로 (예: 힐러 60% · 캐스터 40%). 내 역할과 맞으면 초록 '내 캐릭터에 맞는 장비', 아니면 회색 + 빨간 표시. 지금 낀 장비보다 좋은지 나쁜지 %로. 경매장 목록에서 내 역할 템은 초록 띠. 내 역할은 특성(제일 많이 찍은 계열)·직업으로 정하고, " .. ns.KEY .. "/용도|r 로 직접 지정.",
  help = "장비 툴팁에 탱커/근접/원거리/캐스터/힐러 비율",
  onEnable = hook,          -- 훅은 한 번만 걸고, 끄면 ns.Enabled 로 건너뛴다
  onDisable = function() end,
})
