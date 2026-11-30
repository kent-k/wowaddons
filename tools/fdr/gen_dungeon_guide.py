"""던전 네비(DungeonNav) 안내 데이터(Guide.lua) 생성기.

Forever Dungeon Routes (Checkov23, MIT, https://github.com/Checkov23/ForeverDungeonRoutes) 의 데이터 파일에서
방 영역·우두머리 위치/순서/메모·입구를 읽어, 우리 던전 네비의 인스턴스 ID 와 층 번호에 맞춰 바꾼다.
층은 지도 그림의 첫 타일(FileDataID)이 같은 것끼리 맞춘다. 맞는 층이 없는 데이터는 버린다.

  python -I tools/fdr/gen_dungeon_guide.py <ForeverDungeonRoutes 애드온 폴더>

신규 던전의 지도 그림(maps/*.blp, Santiago Reyes)은 MIT 가 아니므로 쓰지 않는다.
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


# --- 작은 Lua 표 리터럴 파서 (코드는 실행하지 않는다) ---------------------------------------

class P:
    def __init__(self, s):
        self.s, self.i = s, 0

    def ws(self):
        s, n = self.s, len(self.s)
        while self.i < n:
            c = s[self.i]
            if c in " \t\r\n,;":
                self.i += 1
            elif s.startswith("--", self.i):
                if s.startswith("--[[", self.i):
                    j = s.find("]]", self.i)
                    self.i = n if j < 0 else j + 2
                else:
                    j = s.find("\n", self.i)
                    self.i = n if j < 0 else j + 1
            else:
                break

    def value(self):
        self.ws()
        s, c = self.s, self.s[self.i]
        if c == "{":
            return self.table()
        if c in "'\"":
            q, self.i, out = c, self.i + 1, []
            while s[self.i] != q:
                if s[self.i] == "\\":
                    nx = s[self.i + 1]
                    out.append({"n": "\n", "t": "\t"}.get(nx, nx))
                    self.i += 2
                else:
                    out.append(s[self.i])
                    self.i += 1
            self.i += 1
            return "".join(out)
        for word, val in (("nil", None), ("true", True), ("false", False)):
            if s.startswith(word, self.i) and not (s[self.i + len(word)].isalnum() or s[self.i + len(word)] == "_"):
                self.i += len(word)
                return val
        m = re.compile(r"-?\d+(\.\d+)?([eE][-+]?\d+)?").match(s, self.i)
        if not m:
            raise ValueError("Lua 값을 읽을 수 없음: %r" % s[self.i:self.i + 40])
        self.i = m.end()
        t = m.group(0)
        return float(t) if ("." in t or "e" in t.lower()) else int(t)

    def table(self):
        self.i += 1
        arr, d = [], {}
        while True:
            self.ws()
            s = self.s
            if s[self.i] == "}":
                self.i += 1
                if d:
                    for k, v in enumerate(arr, 1):
                        d.setdefault(k, v)
                    return d
                return arr
            if s[self.i] == "[":
                self.i += 1
                k = self.value()
                self.ws()
                assert s[self.i] == "]"
                self.i += 1
                self.ws()
                assert s[self.i] == "="
                self.i += 1
                d[k] = self.value()
                continue
            m = re.compile(r"([A-Za-z_]\w*)\s*=(?!=)").match(s, self.i)
            if m:
                self.i = m.end()
                d[m.group(1)] = self.value()
            else:
                arr.append(self.value())


def lua_assign(path, name):
    """파일에서 `name = { ... }` 의 표 하나"""
    text = open(path, encoding="utf-8").read()
    i = text.index(name)
    i = text.index("{", i)
    p = P(text)
    p.i = i
    return p.value()


def lua_routes(path):
    text = open(path, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'DR\.DefaultRoutes\["([^"]+)"\]\s*=\s*\{', text):
        p = P(text)
        p.i = m.end() - 1
        out[m.group(1)] = p.value()
    return out


def items(t):
    if isinstance(t, list):
        return t
    if isinstance(t, dict):
        return [t[k] for k in sorted(k for k in t if isinstance(k, int))]
    return []


# --- 변환 ------------------------------------------------------------------------------------

def ko(d, field):
    return d.get(field + "KO") or d.get(field)


def lstr(v):
    if v is None:
        return "nil"
    return '"%s"' % str(v).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def num(v, nd=4):
    return ("%.*f" % (nd, v)).rstrip("0").rstrip(".")


def main(fdr):
    data = os.path.join(fdr, "Data")
    dungeons = items(lua_assign(os.path.join(data, "Dungeons.lua"), "DR.Dungeons"))
    floors = lua_assign(os.path.join(data, "Floors.lua"), "DR.Floors")
    rooms = lua_assign(os.path.join(data, "Rooms.lua"), "DR.Rooms")
    encounters = lua_assign(os.path.join(data, "Encounters.lua"), "DR.Encounters")
    routes = lua_routes(os.path.join(data, "DefaultRoutes.lua"))
    ours = lua_assign(os.path.join(ROOT, "addons", "DungeonNav", "Data.lua"), "ns.Dungeons")

    out = {}
    for dg in dungeons:
        iid = dg["instanceID"]
        if iid not in ours:
            continue
        first_tile = {fl["tiles"][0]: i + 1 for i, fl in enumerate(items(ours[iid]["floors"]))}
        fmap = {}
        for uim in items(dg["floors"]):
            fl = floors.get(uim)
            if fl and fl.get("tiles") and items(fl["tiles"])[0] in first_tile:
                fmap[uim] = first_tile[items(fl["tiles"])[0]]
        if not fmap:
            continue
        g = out.setdefault(iid, {"wings": [], "rooms": [], "bosses": [], "entrances": []})
        key = dg["key"]
        g["wings"].append((key, ko(dg, "name"), sorted(set(fmap.values()))))
        for room in items(rooms.get(key, [])):
            boxes = [(fmap[b[0]], b[1], b[2], b[3], b[4], b[5]) for b in map(items, items(room.get("boxes")))
                     if b[0] in fmap]
            if boxes:
                g["rooms"].append((ko(room, "name"), room.get("name"), boxes))
        route = routes.get(key)
        if isinstance(route, list):          # 동선이 여러 개면 기본(첫 번째)
            route = next((r for r in route if isinstance(r, dict) and r.get("id") == "default"), route[0] if route else None)
        used = set()
        if route:
            mains = [p for p in items(route.get("paths")) if p.get("kind") == "main" and p.get("floor") in fmap]
            if mains:                         # 동선의 시작 = 입구
                first = min(mains, key=lambda p: p.get("t0") or 0)
                pts = items(first.get("pts"))
                g["entrances"].append((key, fmap[first["floor"]], pts[0], pts[1]))
            for st in items(route.get("stops")):
                if st.get("kind") not in ("boss", "optional", "rare") or st.get("floor") not in fmap:
                    continue
                encs = items(st.get("encounters"))
                used.update(encs)
                g["bosses"].append((key, fmap[st["floor"]], st["x"], st["y"], ko(st, "name"), encs,
                                    st.get("kind") != "boss", ko(st, "note")))
        # 동선에 없는 우두머리 (위치 없이 목록·자동 체크만)
        wing_floors = set(fmap.values())
        for e in items(encounters.get(iid, [])):
            ids = items(e.get("ids"))
            if used.intersection(ids):
                continue
            if any(b[5] and set(b[5]) & set(ids) for b in g["bosses"]):
                continue
            if len([d for d in dungeons if d["instanceID"] == iid]) > 1 and not route:
                continue
            g["bosses"].append((key, None, None, None, ko(e, "name"), ids, False, None))
            used.update(ids)
        del wing_floors

    path = os.path.join(ROOT, "addons", "DungeonNav", "Guide.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- 자동 생성 파일: tools/fdr/gen_dungeon_guide.py. 손으로 고치지 말 것.\n")
        f.write("-- 출처: Forever Dungeon Routes (Checkov23), MIT License, https://github.com/Checkov23/ForeverDungeonRoutes\n")
        f.write("--   방 영역(게임의 WMOAreaTable/WMO 그룹 박스에서 뽑은 것), 우두머리 위치·순서·메모, 입구.\n")
        f.write("-- [instanceMapID] = {\n")
        f.write("--   wings = { {key, 이름, {층...}} }            날개(붉은십자군·혈투의 전장처럼 한 인스턴스에 여럿)\n")
        f.write("--   rooms = { {이름, 영어 이름, { {층, u, v, 너비px, 높이px, 각도} }} }   u,v = 지도 0~1, 1002x668 기준\n")
        f.write("--   bosses = { {날개, 층, x, y, 이름, {보스 전투 ID}, 선택, 메모} }   동선 순서. 층이 nil 이면 위치 모름\n")
        f.write("--   entrances = { {날개, 층, x, y} }\n")
        f.write("-- }\n")
        f.write("local _, ns = ...\nns.Guide = {\n")
        for iid in sorted(out):
            g = out[iid]
            f.write("  [%d] = {\n" % iid)
            f.write("    wings = { %s },\n" % ", ".join("{ %s, %s, { %s } }" % (lstr(k), lstr(n), ", ".join(map(str, fl)))
                                                       for k, n, fl in g["wings"]))
            f.write("    rooms = {\n")
            for name, en, boxes in g["rooms"]:
                f.write("      { %s, %s, { %s } },\n" % (lstr(name), lstr(en), ", ".join(
                    "{ %d, %s, %s, %s, %s, %s }" % (b[0], num(b[1]), num(b[2]), num(b[3], 1), num(b[4], 1), num(b[5], 3)) for b in boxes)))
            f.write("    },\n    bosses = {\n")
            for wing, fl, x, y, name, encs, opt, note in g["bosses"]:
                f.write("      { %s, %s, %s, %s, %s, { %s }, %s, %s },\n" % (
                    lstr(wing), "nil" if fl is None else fl, "nil" if x is None else num(x), "nil" if y is None else num(y),
                    lstr(name), ", ".join(map(str, encs)), "true" if opt else "false", lstr(note)))
            f.write("    },\n    entrances = { %s },\n" % ", ".join(
                "{ %s, %d, %s, %s }" % (lstr(k), fl, num(x), num(y)) for k, fl, x, y in g["entrances"]))
            f.write("  },\n")
        f.write("}\n")
    for iid in sorted(out):
        g = out[iid]
        print("%4d %-16s 날개 %d 방 %2d 우두머리 %2d (위치 %2d) 입구 %d" % (
            iid, ours[iid]["name"][:8], len(g["wings"]), len(g["rooms"]), len(g["bosses"]),
            sum(1 for b in g["bosses"] if b[1] is not None), len(g["entrances"])))
    print("→", path)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main(sys.argv[1])
