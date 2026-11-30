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


def lua_floor_assigns(path):
    """Pictures.lua 의 `DR.Floors[123] = { ... }` 들"""
    text = open(path, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r"DR\.Floors\[(\d+)\]\s*=\s*\{", text):
        p = P(text)
        p.i = m.end() - 1
        out[int(m.group(1))] = p.value()
    return out


def pts_str(pts):
    return ", ".join(num(v) for v in pts)


def main(fdr):
    data = os.path.join(fdr, "Data")
    dungeons = items(lua_assign(os.path.join(data, "Dungeons.lua"), "DR.Dungeons"))
    floors = lua_assign(os.path.join(data, "Floors.lua"), "DR.Floors")
    pictures = lua_floor_assigns(os.path.join(data, "Pictures.lua"))
    minimaps = lua_assign(os.path.join(data, "Minimaps.lua"), "DR.MinimapArt")
    rooms = lua_assign(os.path.join(data, "Rooms.lua"), "DR.Rooms")
    encounters = lua_assign(os.path.join(data, "Encounters.lua"), "DR.Encounters")
    routes = lua_routes(os.path.join(data, "DefaultRoutes.lua"))
    ours = lua_assign(os.path.join(ROOT, "addons", "DungeonNav", "Data.lua"), "ns.Dungeons")

    out, levels, new, worlds = {}, {}, {}, {}
    for dg in dungeons:
        iid = dg["instanceID"]
        lv = items(dg.get("levels"))
        if lv:
            old = levels.get(iid)
            levels[iid] = (min(old[0], lv[0]), max(old[1], lv[1])) if old else (lv[0], lv[1])
        fmap = {}
        if iid in ours:
            first_tile = {fl["tiles"][0]: i + 1 for i, fl in enumerate(items(ours[iid]["floors"]))}
            for uim in items(dg["floors"]):
                fl = floors.get(uim) or pictures.get(uim)
                if fl and fl.get("tiles") and items(fl["tiles"])[0] in first_tile:
                    fmap[uim] = first_tile[items(fl["tiles"])[0]]
        else:
            # 포에버 신규 던전: 게임 지도 그림이 없다 → 게임 미니맵 그림 조각으로 그린다
            nd = new.setdefault(iid, {"name": ko(dg, "name"), "raid": bool(dg.get("raid")), "floors": []})
            fl_list = items(dg["floors"])
            for uim in fl_list:
                pic = pictures.get(uim) or floors.get(uim) or {}
                name = (ko(pic, "name") or "") if len(fl_list) > 1 else ""
                pieces = [items(pc) for pc in items(minimaps.get(uim, []))]
                nd["floors"].append((name, pieces))
                fmap[uim] = len(nd["floors"])
        if not fmap:
            continue
        # 정밀 위치용: 층마다 게임 세계 좌표 범위 (x 북쪽, y 서쪽). 그림 층은 기울어진 변환(frame)
        for uim, idx in fmap.items():
            fl = floors.get(uim) or pictures.get(uim) or {}
            wd = items(fl.get("world"))
            if len(wd) == 4:
                worlds.setdefault(iid, {})[idx] = (uim, wd, items(fl.get("frame")) if fl.get("frame") else None)
        g = out.setdefault(iid, {"wings": [], "rooms": [], "bosses": [], "entrances": [], "paths": [], "links": [], "notes": []})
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
            for pth in items(route.get("paths")):
                if pth.get("floor") in fmap and len(items(pth.get("pts"))) >= 4:
                    g["paths"].append((key, pth.get("kind") or "main", fmap[pth["floor"]], pth.get("t0"), pth.get("t1"),
                                       items(pth["pts"]), ko(pth, "title")))
            for ln in items(route.get("links")):
                if ln.get("floor") in fmap and ln.get("to") in fmap:
                    g["links"].append((fmap[ln["floor"]], ln["x"], ln["y"], fmap[ln["to"]], ln.get("label") or ""))
            for nt in items(route.get("notes")):
                if nt.get("floor") in fmap and ko(nt, "text"):
                    g["notes"].append((fmap[nt["floor"]], nt["x"], nt["y"], ko(nt, "text")))
            for st in items(route.get("stops")):
                if st.get("kind") not in ("boss", "optional", "rare") or st.get("floor") not in fmap:
                    continue
                encs = items(st.get("encounters"))
                used.update(encs)
                g["bosses"].append((key, fmap[st["floor"]], st["x"], st["y"], ko(st, "name"), encs,
                                    st.get("kind") != "boss", ko(st, "note")))
        # 동선에 없는 우두머리 (위치 없이 목록·자동 체크만)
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

    path = os.path.join(ROOT, "addons", "DungeonNav", "Guide.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- 자동 생성 파일: tools/fdr/gen_dungeon_guide.py. 손으로 고치지 말 것.\n")
        f.write("-- 출처: Forever Dungeon Routes (Checkov23), MIT License, https://github.com/Checkov23/ForeverDungeonRoutes\n")
        f.write("--   방 영역(게임의 WMOAreaTable/WMO 그룹 박스에서 뽑은 것), 우두머리 위치·순서·메모, 입구, 추천 동선,\n")
        f.write("--   신규 던전의 게임 미니맵 그림 배치(그림은 게임 파일, FileDataID 로만 가리킨다).\n")
        f.write("-- 좌표는 모두 층 지도 0~1 (1002x668 기준). 층 = 던전 네비의 층 번호.\n")
        f.write("local _, ns = ...\n\n")
        f.write("-- [instanceMapID] = { 최소 레벨, 최대 레벨 }\nns.Levels = {\n")
        for iid in sorted(levels):
            f.write("  [%d] = { %d, %d },\n" % (iid, levels[iid][0], levels[iid][1]))
        f.write("}\n\n")
        f.write("-- 포에버 신규 던전 (게임 지도 그림 없음)\n")
        f.write("-- floors = { {name, pieces = { {파일, x, y, 너비, 높이, ULx, ULy, LLx, LLy, URx, URy, LRx, LRy, 겹 순서} }} }  (px, 1002x668)\n")
        f.write("ns.NewDungeons = {\n")
        for iid in sorted(new, key=lambda i: (levels.get(i, (99,))[0], i)):
            nd = new[iid]
            f.write("  [%d] = { name = %s, kind = %s, floors = {\n" % (iid, lstr(nd["name"]), lstr("raid" if nd["raid"] else "dungeon")))
            for name, pieces in nd["floors"]:
                f.write("    { name = %s, pieces = {\n" % lstr(name))
                for pc in pieces:
                    f.write("      { %d, %s },\n" % (pc[0], ", ".join(num(v, 4) for v in pc[1:])))
                f.write("    } },\n")
            f.write("  } },\n")
        f.write("}\n\n")
        f.write("-- [instanceMapID] = {\n")
        f.write("--   wings = { {key, 이름, {층...}} }        날개(붉은십자군·혈투의 전장처럼 한 인스턴스에 여럿)\n")
        f.write("--   rooms = { {이름, 영어 이름, { {층, u, v, 너비px, 높이px, 각도} }} }\n")
        f.write("--   bosses = { {날개, 층, x, y, 이름, {보스 전투 ID}, 선택, 메모} }   동선 순서. 층이 nil 이면 위치 모름\n")
        f.write("--   entrances = { {날개, 층, x, y} }\n")
        f.write("--   paths = { {날개, main/side, 층, t0, t1, {x, y, x, y, ...}, 제목} }   t0~t1 = 전체 동선 중 위치(색)\n")
        f.write("--   links = { {층, x, y, 가는 층, 표시} } 층 이동 지점,  notes = { {층, x, y, 메모} }\n")
        f.write("-- }\n")
        f.write("ns.Guide = {\n")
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
            f.write("    paths = {\n")
            for wing, kind, fl, t0, t1, pts, title in g["paths"]:
                f.write("      { %s, %s, %d, %s, %s, { %s }, %s },\n" % (
                    lstr(wing), lstr(kind), fl, "nil" if t0 is None else num(t0), "nil" if t1 is None else num(t1),
                    pts_str(pts), lstr(title)))
            f.write("    },\n    links = { %s },\n" % ", ".join(
                "{ %d, %s, %s, %d, %s }" % (fl, num(x), num(y), to, lstr(lb)) for fl, x, y, to, lb in g["links"]))
            f.write("    notes = {\n")
            for fl, x, y, text in g["notes"]:
                f.write("      { %d, %s, %s, %s },\n" % (fl, num(x), num(y), lstr(text)))
            f.write("    },\n  },\n")
        f.write("}\n")
    for iid in sorted(out):
        g = out[iid]
        name = (ours.get(iid) or new.get(iid) or {}).get("name", "?")
        extra = ("  [신규 조각 " + ",".join(str(len(fl[1])) for fl in new[iid]["floors"]) + "]") if iid in new else ""
        print("%4d %-14s 날개 %d 방 %2d 보스 %2d(위치 %2d) 입구 %d 동선 %2d 층이동 %d 메모 %d%s" % (
            iid, name[:7], len(g["wings"]), len(g["rooms"]), len(g["bosses"]),
            sum(1 for b in g["bosses"] if b[1] is not None), len(g["entrances"]), len(g["paths"]), len(g["links"]),
            len(g["notes"]), extra))
    print("→", path)
    write_world(worlds)


def write_world(worlds):
    """World.lua: 정밀 위치(내비게이션 거리 삼변측량)용 기준점과 층 범위. 게임 데이터(CASC)가 필요하다."""
    sys.path.insert(0, os.path.join(ROOT, "tools", "casc"))
    import casc
    import wdc5
    from wdc5 import f32
    c = casc.Casc()

    def table(fdid):
        return wdc5.read(c.read_ekey(c.encoding[c.root[fdid][0][2]], allow_encrypted=True))

    taxi = table(1068100)          # TaxiNodes.db2: [이름, 위치(xyz), ..., ID, 대륙, 조건, ..., 플래그, ...]
    anchors = []
    for tid, v in sorted(taxi.items()):
        cont, flags = v[5], v[8]
        if cont in (0, 1) and flags:
            x, y, z = (f32(t) for t in v[1])
            anchors.append((tid, x, y, z, cont))
    ua = table(1957219)            # UiMapAssignment.db2: 층 높이 범위
    zr = {}
    for v in ua.values():
        r = [f32(t) for t in v[2]]
        if abs(r[2]) < 100000 and abs(r[5]) < 100000:
            lo, hi = zr.get(v[4], (r[2], r[5]))
            zr[v[4]] = (min(lo, r[2]), max(hi, r[5]))
    path = os.path.join(ROOT, "addons", "DungeonNav", "World.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- 자동 생성 파일: tools/fdr/gen_dungeon_guide.py (게임 데이터 %s). 손으로 고치지 말 것.\n" % casc.BUILD_VERSION)
        f.write("-- 정밀 위치(Locator.lua): 비행 지점까지의 내비게이션 거리로 인던 안 위치를 계산한다.\n")
        f.write("local _, ns = ...\n\n")
        f.write("-- 기준점 = 비행 지점 (TaxiNodes.db2): { ID, x, y, z, 대륙 }  x 북쪽, y 서쪽 (야드)\n")
        f.write("ns.Anchors = {\n")
        for a in anchors:
            f.write("  { %d, %s, %s, %s, %d },\n" % (a[0], num(a[1], 1), num(a[2], 1), num(a[3], 1), a[4]))
        f.write("}\n\n")
        f.write("-- [instanceMapID][층] = { minX, minY, maxX, maxY, 최저z 또는 nil, 최고z 또는 nil, frame(그림 층의 변환) 또는 nil }\n")
        f.write("-- 지도 좌표: frame 이 없으면 u = (maxY - y) / (maxY - minY), v = (maxX - x) / (maxX - minX)\n")
        f.write("--           frame = {a, b, c, d, e, f} 이면 u = a*x + b*y + c, v = d*x + e*y + f\n")
        f.write("ns.FloorWorld = {\n")
        for iid in sorted(worlds):
            f.write("  [%d] = {\n" % iid)
            for idx in sorted(worlds[iid]):
                uim, wd, fr = worlds[iid][idx]
                lo, hi = zr.get(uim, (None, None))
                f.write("    [%d] = { %s, %s, %s, %s, %s, %s, %s },\n" % (
                    idx, num(wd[0], 2), num(wd[1], 2), num(wd[2], 2), num(wd[3], 2),
                    "nil" if lo is None else num(lo, 1), "nil" if hi is None else num(hi, 1),
                    "nil" if not fr else "{ " + ", ".join(repr(float(t)) for t in fr) + " }"))
            f.write("  },\n")
        f.write("}\n")
    print("기준점 %d곳, 층 범위 %d개 →" % (len(anchors), sum(len(v) for v in worlds.values())), path)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main(sys.argv[1])
