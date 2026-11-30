"""QuestieDB(Forever) NPC 데이터에서 지도에 찍을 NPC(경매인·은행원·여관 주인·수리 상인·직업 훈련사·전문기술 훈련사·영혼의 치유사)를 뽑는다.

원본: https://github.com/Questie/QuestieDB  data/Forever/foreverNpcDB.lua, l10n/Forever/lookupNpcs/koKR.lua
GPLv3 조건으로 사용, 출처 표기. Lua 코드는 실행하지 않고 표 리터럴만 파싱한다 (build_questdb 의 파서).
"""
import collections
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "questdb"))
import build_questdb as q  # noqa: E402

SPIRIT_HEALER = 6491
FLAG_INNKEEPER, FLAG_BANKER, FLAG_AUCTIONEER, FLAG_REPAIR = 128, 256, 4096, 16384
CLASS_SUB = {
    "Warrior Trainer": "WARRIOR", "Paladin Trainer": "PALADIN", "Hunter Trainer": "HUNTER", "Rogue Trainer": "ROGUE",
    "Priest Trainer": "PRIEST", "Shaman Trainer": "SHAMAN", "Mage Trainer": "MAGE", "Warlock Trainer": "WARLOCK",
    "Druid Trainer": "DRUID", "Portal Trainer": "MAGE", "Pet Trainer": "HUNTER", "Demon Trainer": "WARLOCK",
}
PROFS = ["Alchemist", "Blacksmith", "Enchanter", "Engineer", "Leatherworker", "Tailor"]
PROF_SUB = {"Mining Trainer", "Herbalism Trainer", "Skinning Trainer", "First Aid Trainer", "Cooking Trainer",
            "Fishing Trainer", "Alchemy Trainer", "Blacksmithing Trainer", "Enchanting Trainer", "Engineering Trainer",
            "Leatherworking Trainer", "Tailoring Trainer"}
MERGE = 2.5      # 같은 종류가 이 거리(지도 %) 안이면 하나로 (경매장·은행)


def _records(path, marker):
    return q.parse_table_block(open(path, encoding="utf-8").read(), marker)


def kind_of(nid, rec):
    sub, flags = q.get(rec, 14), q.get(rec, 15) or 0
    if nid == SPIRIT_HEALER:
        return "spirit", None, 0
    if sub in CLASS_SUB:
        return "class", CLASS_SUB[sub], 0
    if sub in PROF_SUB:
        return "prof", None, 1
    if isinstance(sub, str):
        for p in PROFS:
            if sub == "Expert " + p:
                return "prof", None, 2
            if sub == "Artisan " + p:
                return "prof", None, 3
    if flags & FLAG_AUCTIONEER:
        return "auction", None, 0
    if flags & FLAG_BANKER:
        return "bank", None, 0
    if flags & FLAG_INNKEEPER and sub == "Innkeeper":
        return "inn", None, 0
    if flags & FLAG_REPAIR:
        return "repair", None, 0
    return None, None, 0


# 오브젝트 진영(factionTemplate) → 쓸 수 있는 진영. 목록에 없으면 둘 다
OBJ_FACTION = {12: "A", 55: "A", 80: "A", 84: "A", 29: "H", 68: "H", 104: "H"}


def _add_mailboxes(obj_path, ui_of, out):
    """QuestieDB foreverObjectDB.lua 의 'Mailbox' 오브젝트 → 종류 mail"""
    objs = _records(obj_path, "QuestieDB.objectData")
    for oid, rec in objs.items():
        if q.get(rec, 1) != "Mailbox":
            continue
        spawns = q.get(rec, 4)
        if not isinstance(spawns, dict):
            continue
        fac = OBJ_FACTION.get(q.get(rec, 6), "AH")
        for area, coords in spawns.items():
            ui = ui_of.get(area)
            if not ui or not coords:
                continue
            for c in coords:
                x, y = q.get(c, 1), q.get(c, 2)
                if isinstance(x, (int, float)) and x >= 0:
                    out[ui].append([round(x, 1), round(y, 1), "mail", None, 0, fac, "우편함", None])


def npc_pois(npc_path, ko_path, assign, obj_path=None):
    """→ {uiMapID: [(x, y, 종류, 직업 또는 nil, 등급, 진영 'A'/'H'/'AH', 한글 이름, 한글 직함)]}"""
    npcs = _records(npc_path, "QuestieDB.npcData")
    ko = {}
    text = open(ko_path, encoding="utf-8").read()
    i = text.index("return {")
    ko, _ = q.parse_value(text, i + len("return "))
    ui_of = {a["area"]: a["ui"] for a in assign if a["area"]}
    out = collections.defaultdict(list)
    for nid, rec in npcs.items():
        kind, cls, grade = kind_of(nid, rec)
        if not kind:
            continue
        spawns = q.get(rec, 7) or {}
        fac = q.get(rec, 13) or ""
        kn = ko.get(nid) or [None, None]
        name = q.get(kn, 1) or q.get(rec, 1)
        sub = q.get(kn, 2) or q.get(rec, 14) or ""
        if not isinstance(spawns, dict):
            continue
        for area, coords in spawns.items():
            ui = ui_of.get(area)
            if not ui or not coords:
                continue
            for c in coords:
                x, y = q.get(c, 1), q.get(c, 2)
                if not isinstance(x, (int, float)) or x < 0:
                    continue
                out[ui].append([round(x, 1), round(y, 1), kind, cls, grade, fac, name, sub])
    if obj_path:
        _add_mailboxes(obj_path, ui_of, out)
    # 경매장·은행·수리·우편함은 가까운 것끼리 하나로 (도시마다 여러 개)
    for ui, lst in out.items():
        merged, rest = [], []
        for p in lst:
            if p[2] not in ("auction", "bank", "repair", "mail"):
                rest.append(p)
                continue
            for m in merged:
                if m[2] == p[2] and math.hypot(m[0] - p[0], m[1] - p[1]) < MERGE:
                    if p[5] not in m[5]:
                        m[5] = "".join(sorted(set(m[5] + p[5])))
                    break
            else:
                merged.append(list(p))
        out[ui] = rest + merged
    return out
