"""전문기술 비서(ProfKit, 본섭) 데이터 만들기: MIT 오픈소스 두 곳의 한밤(Midnight) 데이터를 전문기술 번호(skillLine) 기준으로 모은다.

  python -I tools/profkit/build_data.py <MidnightProfessionTracker 폴더> <BetterTracker 폴더>

  - 보물·지식 책: github.com/Frurox/MidnightProfessionTracker (MIT) 의 MidnightProfTracker.lua ProfData/BookData
  - 주간 지식 퀘스트·지식 화폐: github.com/84nk5y/BetterTracker (MIT) 의 ProfessionData.lua
원본은 영어 이름(예: "Tailoring")으로 전문기술을 찾아 한국어 게임에서 안 맞는다 → 번호로 바꾼다.
받은 코드는 실행하지 않고 표 글자만 읽는다. 결과: addons/ProfKit/Data.lua
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "addons", "ProfKit", "Data.lua")

SKILL = {
    "Alchemy": 171, "Blacksmithing": 164, "Enchanting": 333, "Engineering": 202, "Herbalism": 182,
    "Inscription": 773, "Jewelcrafting": 755, "Leatherworking": 165, "Mining": 186, "Skinning": 393,
    "Tailoring": 197,
}
MAX_QUEST_ID = 200000      # 원본에 붙어 버린 번호(85393700 등)는 버린다


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def blocks(text, table):
    """ProfData["X"] = { ... } 블록들 → {이름: 블록 글}"""
    out = {}
    for m in re.finditer(r'%s\["(\w+)"\]\s*=\s*\{' % table, text):
        depth, i = 1, m.end()
        while depth:
            c = text[i]
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
            i += 1
        out[m.group(1)] = text[m.end():i - 1]
    return out


def entries(block):
    """{name="..", id=.., ...} 들 → dict 목록 (문자열·숫자만)"""
    res = []
    for m in re.finditer(r"\{([^{}]*)\}", block):
        d = {}
        for k, v in re.findall(r'(\w+)\s*=\s*("(?:[^"\\]|\\.)*"|-?[\d.]+)', m.group(1)):
            d[k] = v[1:-1].replace('\\"', '"') if v.startswith('"') else (float(v) if "." in v else int(v))
        if d:
            res.append(d)
    return res


def main(mpt_dir, bt_dir):
    mpt = open(os.path.join(mpt_dir, "MidnightProfTracker.lua"), encoding="utf-8").read()
    bt = open(os.path.join(bt_dir, "ProfessionData.lua"), encoding="utf-8").read()
    toc = open(os.path.join(mpt_dir, "MidnightProfTracker.toc"), encoding="utf-8").read()
    mpt_ver = (re.search(r"## Version:\s*(\S+)", toc) or [None, "?"])[1]

    lines = [
        "-- 한밤(Midnight) 전문기술 데이터 — tools/profkit/build_data.py 가 만든 파일. 직접 고치지 말 것.",
        "-- 출처 (둘 다 MIT, 라이선스 전문은 LICENSE-data.txt):",
        "--   보물·지식 책: github.com/Frurox/MidnightProfessionTracker %s (Copyright (c) 2026 Frurox)" % mpt_ver,
        "--   주간 지식 퀘스트·지식 화폐: github.com/84nk5y/BetterTracker (Copyright (c) 84nk5y)",
        "-- 키 = 전문기술 번호(skillLine): 연금술 171, 대장기술 164, 마법부여 333, 기계공학 202, 약초채집 182,",
        "--   주문각인 773, 보석세공 755, 가죽세공 165, 채광 186, 무두질 393, 재봉술 197",
        "local _, ns = ...",
        "",
        "-- 보물 (한 번만, 집으면 지식): q = 다 주웠는지 보는 퀘스트 번호, item = 아이템, map·x·y = 위치(0~100)",
        "ns.Treasures = {",
    ]
    for name, block in sorted(blocks(mpt, "ProfData").items(), key=lambda kv: SKILL[kv[0]]):
        lines.append("  [%d] = { -- %s" % (SKILL[name], name))
        for e in entries(block):
            lines.append("    { q = %d, item = %d, map = %d, x = %s, y = %s, en = %s }," % (
                e["id"], e["itemId"], e["map"], e["x"], e["y"], lua_str(e["name"])))
        lines.append("  },")
    lines += ["}", "",
              "-- 지식 책 (상인에게 사는 것): faction·renown = 명성 조건, currency = 화폐로 삼, vendor·map·x·y = 상인 위치",
              "ns.Books = {"]
    for name, block in sorted(blocks(mpt, "BookData").items(), key=lambda kv: SKILL[kv[0]]):
        lines.append("  [%d] = { -- %s" % (SKILL[name], name))
        for e in entries(block):
            parts = ["q = %d" % e["id"], "item = %d" % e["itemId"]]
            if "faction" in e:
                parts += ["faction = %d" % e["faction"], "factionEn = %s" % lua_str(e.get("factionName", "")),
                          "renown = %d" % e.get("renown", 0)]
            if "currency" in e:
                parts += ["currency = %d" % e["currency"], "currencyEn = %s" % lua_str(e.get("currencyName", ""))]
            parts += ["vendor = %s" % lua_str(e.get("vendor", "")), "map = %d" % e["map"],
                      "x = %s" % e["vx"], "y = %s" % e["vy"], "en = %s" % lua_str(e["name"])]
            lines.append("    { %s }," % ", ".join(parts))
        lines.append("  },")
    lines += ["}", "",
              "-- 주간 지식: 퀘스트 번호가 이번 주에 완료 처리됐으면 받은 것.",
              "--   quest = 주간 퀘스트(그중 하나만 받음), treasures = 야외 보물 드롭, disenchant = 마력 추출 드롭, gathering = 채집 드롭",
              "ns.Weekly = {"]
    m_obj = re.search(r"Objectives\s*=\s*\{(.*?)\n\}", bt, re.S)
    if not m_obj:
        raise SystemExit("BetterTracker ProfessionData.lua 에 Objectives 표가 없습니다")
    obj = m_obj.group(1)
    names = {v: k for k, v in SKILL.items()}
    for m in re.finditer(r"\[(\d+)\]\s*=\s*\{(.*?)\},?\s*--\s*(\w+)", obj):
        skill = int(m.group(1))
        groups = []
        for g, ids in re.findall(r"(\w+)\s*=\s*\{([^}]*)\}", m.group(2)):
            nums = [int(x) for x in re.findall(r"\d+", ids) if int(x) < MAX_QUEST_ID]
            key = {"weeklyQuest": "quest", "disenchanting": "disenchant"}.get(g, g)
            groups.append("%s = { %s }" % (key, ", ".join(map(str, nums))))
        lines.append("  [%d] = { %s }, -- %s" % (skill, ", ".join(groups), names.get(skill, m.group(3))))
    lines += ["}", "", "-- 안 쓴 지식 포인트 화폐 (한밤 전문기술별)", "ns.KnowledgeCurrency = {"]
    m_cur = re.search(r"Currencies\s*=\s*\{(.*?)\n\}", bt, re.S)
    if not m_cur:
        raise SystemExit("BetterTracker ProfessionData.lua 에 Currencies 표가 없습니다")
    cur = m_cur.group(1)
    for skill, cid in re.findall(r"\[(\d+)\]\s*=\s*\{ID\s*=\s*(\d+)\}", cur):
        lines.append("  [%s] = %s, -- %s" % (skill, cid, names.get(int(skill), "?")))
    lines += ["}", ""]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("만듦:", OUT)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
