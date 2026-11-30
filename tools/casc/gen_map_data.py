"""지도 도우미(MapKit) 데이터(Data.lua) 생성기. 게임 데이터에서 뽑는다 (로컬에서만 실행).

  python -I tools/casc/gen_map_data.py

1) 안 가 본 곳 지도 조각: WorldMapOverlay + WorldMapOverlayTile + UiMapXMapArt
   → MapKit_Overlays[uiMapID]["너비:높이:x:y"] = "타일 FileDataID, ..." (행 우선)
   게임의 C_MapExplorationInfo.GetExploredMapTextures 와 같은 형식이라, 가 본 조각을 빼고 나머지만 그린다.
2) 배·비행선 선착장: 출발/도착 비행 경로가 없는 TaxiPath(= 탈것 항로)의 정지 지점(flags 2)
   → ns.GameTransports[uiMapID] = { {x, y, z, 항로 ID, {다른 정지 지점의 지역 uiMapID...}}, ... }
3) 던전·공격대 입구: Map.db2 의 Corpse(유령이 되살아나는 입구 앞) 좌표
   → ns.Dungeons[uiMapID] = { {x, y, 인스턴스 mapID, 공격대면 1}, ... }
4) 영혼의 치유사: QuestieDB(Forever) NPC 6491 의 위치 (GPLv3, 출처 표기)
   → ns.SpiritHealers[uiMapID] = { x, y, x, y, ... }
5) 경매장·은행·직업 훈련사(특성 초기화)·전문기술 훈련사: 같은 QuestieDB NPC 데이터 + 한글 이름(koKR)
   → ns.Npcs[uiMapID] = { {x, y, 종류, 직업, 등급, 진영, 이름, 직함}, ... }
   우편함: QuestieDB foreverObjectDB.lua 의 Mailbox 오브젝트 (종류 mail)
   python -I tools/casc/gen_map_data.py [foreverNpcDB.lua koKR.lua foreverObjectDB.lua]   (주면 NPC·우편함도 만든다)

세계 좌표 → 지도 좌표는 UiMapAssignment 의 영역으로 바꾼다. 지역 지도 영역은 서로 겹치므로
그 점이 실제로 어느 지역 땅인지는 지도 조각(오버레이) 안에 드는지로 고른다. 대륙 지도에는 늘 찍는다.
"""
import re
import collections
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import casc  # noqa: E402
import wdc5  # noqa: E402
import npc_poi  # noqa: E402
from wdc5 import f32  # noqa: E402

WORLDMAPOVERLAY = 1134579
WORLDMAPOVERLAYTILE = 1957212
UIMAPXMAPART = 1957217
UIMAPASSIGNMENT = 1957219
TAXIPATHNODE = 1000437
TAXIPATH = 1067802
MAPDB = 1349477
SPIRIT_HEALER = 6491
CANVAS_W, CANVAS_H = 1002, 668  # 지역 지도 그림 크기 (오버레이 좌표 기준)
SKIP_MAPS = {947}            # 아제로스 전체 지도에는 안 찍는다


def table(c, fdid):
    return wdc5.read(c.read_ekey(c.encoding[c.root[fdid][0][2]], allow_encrypted=True), with_parent=True)


def overlays(c):
    ov, ov_art = table(c, WORLDMAPOVERLAY)
    tiles, tile_ov = table(c, WORLDMAPOVERLAYTILE)
    xart, xart_map = table(c, UIMAPXMAPART)
    art_maps = collections.defaultdict(list)
    for rid, (phase, art) in xart.items():
        if phase == 0:
            art_maps[art].append(xart_map[rid])
    by_ov = collections.defaultdict(list)
    for tid, (row, col, layer, fdid) in tiles.items():
        if layer == 0:
            by_ov[tile_ov[tid]].append((row, col, fdid))
    out = collections.defaultdict(dict)
    for oid, v in ov.items():
        art, w, h, x, y = ov_art.get(oid, v[1]), v[2], v[3], v[4], v[5]
        t = sorted(by_ov.get(oid, []))
        if not t:
            continue
        files = ",".join(str(f) for _r, _c, f in t)
        for m in art_maps.get(art, []):
            out[m]["%d:%d:%d:%d" % (w, h, x, y)] = files
    return out


def assignments(c):
    ua, _ = table(c, UIMAPASSIGNMENT)
    res = []
    for v in ua.values():
        r = [f32(z) for z in v[2]]
        res.append(dict(ui=v[4], cont=v[6], area=v[7], r=r, umin=[f32(z) for z in v[0]], umax=[f32(z) for z in v[1]]))
    return res


def locate(assign, cont, wx, wy):
    """세계 좌표 → [(uiMapID, x%, y%)] 이 점을 담는 모든 지도"""
    out = []
    for a in assign:
        if a["cont"] != cont or a["ui"] in SKIP_MAPS:
            continue
        mnx, mny, _, mxx, mxy, _ = a["r"]
        if mnx <= wx <= mxx and mny <= wy <= mxy:
            ux = (mxy - wy) / (mxy - mny)
            uy = (mxx - wx) / (mxx - mnx)
            ux = a["umin"][0] + ux * (a["umax"][0] - a["umin"][0])
            uy = a["umin"][1] + uy * (a["umax"][1] - a["umin"][1])
            out.append((a["ui"], round(ux * 100, 1), round(uy * 100, 1), (mxx - mnx) * (mxy - mny)))
    out.sort(key=lambda t: t[3])     # 작은 지도(지역) 먼저
    return out


def on_land(ov, ui, x, y):
    """지도 좌표(%)가 그 지역 지도 조각(오버레이) 안에 드는가"""
    px, py = x / 100 * CANVAS_W, y / 100 * CANVAS_H
    for key in ov.get(ui, {}):
        w, h, ox, oy = (int(v) for v in key.split(":"))
        if ox <= px <= ox + w and oy <= py <= oy + h:
            return True
    return False


def place(assign, ov, cont, wx, wy):
    """세계 좌표 → 찍을 지도들: 대륙 지도 전부 + 그 점이 땅으로 그려진 지역 지도(경계면 둘 다)"""
    where = locate(assign, cont, wx, wy)
    area_of = {a["ui"]: a["area"] for a in assign}
    conts = [w for w in where if area_of.get(w[0]) == 0]
    zones = [w for w in where if area_of.get(w[0]) != 0]
    cities = [w for w in zones if w[0] not in ov]          # 도시 지도는 조각이 없다 → 영역 안이면 도시
    land = [w for w in zones if w[0] in ov and on_land(ov, w[0], w[1], w[2])]
    best = cities[:1] or land or zones[:1]
    return best + conts


def transports(c, assign, ov):
    nodes, _ = table(c, TAXIPATHNODE)
    paths, _ = table(c, TAXIPATH)
    by_path = collections.defaultdict(list)
    for v in nodes.values():
        by_path[v[2]].append(v)
    out = collections.defaultdict(list)
    for pid, ns in sorted(by_path.items()):
        p = paths.get(pid)
        if not p or p[1] or p[2]:          # 비행 경로(출발/도착 비행 지점이 있음)는 뺀다
            continue
        ns.sort(key=lambda v: v[3])
        stops = []
        for v in ns:
            if v[5] & 2:
                wx, wy, wz = (f32(z) for z in v[0])
                where = place(assign, ov, v[4], wx, wy)
                if where:
                    stops.append((where, wz))
        if len(stops) < 2:
            continue
        for i, (where, wz) in enumerate(stops):
            others = sorted({s[0][0][0] for j, s in enumerate(stops) if j != i})
            for ui, x, y, _area in where:
                out[ui].append((x, y, round(wz), pid, others))
    return out


def dungeons(c, assign, ov):
    rows = wdc5.read(c.read_ekey(c.encoding[c.root[MAPDB][0][2]], allow_encrypted=True))
    out = collections.defaultdict(list)
    for mid, v in sorted(rows.items()):
        cont, raid, maxp = v[17], v[8] == 2, v[18]
        x, y = f32(v[6][0]), f32(v[6][1])
        if cont not in (0, 1) or not (x or y) or not maxp:   # 인스턴스가 아니거나 입구 좌표 없음
            continue
        for ui, mx, my, _a in place(assign, ov, cont, x, y):
            out[ui].append((mx, my, mid, 1 if raid else 0))
    return out


def spirit_healers(npc_path, assign):
    """QuestieDB foreverNpcDB.lua 에서 NPC 6491 의 spawns {[지역 areaID]={{x,y},...}} → uiMapID 별"""
    text = open(npc_path, encoding="utf-8").read()
    m = re.search(r"^\[%d\] = \{'[^']*',[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,(\{.*?\}\}\})," % SPIRIT_HEALER, text, re.M)
    if not m:
        raise SystemExit("QuestieDB 에서 영혼의 치유사(%d)를 못 찾음" % SPIRIT_HEALER)
    ui_of = {a["area"]: a["ui"] for a in assign if a["area"]}
    out = collections.defaultdict(list)
    for area, coords in re.findall(r"\[(\d+)\]=\{((?:\{[-\d.]+,[-\d.]+\},?)+)\}", m.group(1)):
        ui = ui_of.get(int(area))
        if not ui:
            continue
        for x, y in re.findall(r"\{([-\d.]+),([-\d.]+)\}", coords):
            out[ui].append((round(float(x), 1), round(float(y), 1)))
    return out


def lua_str(v):
    if v is None or v == "":
        return "nil"
    return '"%s"' % str(v).replace("\\", "\\\\").replace('"', '\\"')


def lua_list(xs):
    return "{" + ", ".join(str(x) for x in xs) + "}"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    c = casc.Casc()
    ov = overlays(c)
    assign = assignments(c)
    tr = transports(c, assign, ov)
    dn = dungeons(c, assign, ov)
    sh = spirit_healers(sys.argv[1], assign) if len(sys.argv) > 1 else {}
    npcs = npc_poi.npc_pois(sys.argv[1], sys.argv[2], assign, sys.argv[3] if len(sys.argv) > 3 else None) if len(sys.argv) > 2 else {}
    path = os.path.join(ROOT, "addons", "MapKit", "Data.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- tools/casc/gen_map_data.py 가 게임 데이터(%s)에서 만든 파일. 손으로 고치지 말 것.\n" % casc.BUILD_VERSION)
        f.write("local _, ns = ...\n\n")
        f.write("-- 안 가 본 곳 지도 조각: [uiMapID][\"너비:높이:x:y\"] = \"타일 FileDataID (행 우선)\"\n")
        f.write("ns.Overlays = {\n")
        for m in sorted(ov):
            f.write("  [%d] = {\n" % m)
            for k in sorted(ov[m]):
                f.write('    ["%s"] = "%s",\n' % (k, ov[m][k]))
            f.write("  },\n")
        f.write("}\n\n")
        f.write("-- 탈것 항로 정지 지점: [uiMapID] = { {x, y, 높이, 항로 ID, {다른 정지 지점의 지역}} }\n")
        f.write("ns.GameTransports = {\n")
        for m in sorted(tr):
            f.write("  [%d] = {\n" % m)
            for x, y, z, pid, others in tr[m]:
                f.write("    {%s, %s, %d, %d, %s},\n" % (x, y, z, pid, lua_list(others)))
            f.write("  },\n")
        f.write("}\n\n")
        f.write("-- 던전·공격대 입구 (Map.db2 Corpse): [uiMapID] = { {x, y, 인스턴스 mapID, 공격대면 1} }\n")
        f.write("ns.Dungeons = {\n")
        for m in sorted(dn):
            f.write("  [%d] = { %s },\n" % (m, ", ".join("{%s, %s, %d, %d}" % t for t in dn[m])))
        f.write("}\n\n")
        f.write("-- 영혼의 치유사: QuestieDB data/Forever (https://github.com/Questie/QuestieDB) NPC 6491, GPLv3 조건으로 사용\n")
        f.write("-- [uiMapID] = { x, y, x, y, ... }\n")
        f.write("ns.SpiritHealers = {\n")
        for m in sorted(sh):
            f.write("  [%d] = { %s },\n" % (m, ", ".join("%s, %s" % p for p in sh[m])))
        f.write("}\n\n")
        f.write("-- NPC: QuestieDB data/Forever + l10n koKR, GPLv3 조건으로 사용\n")
        f.write("-- [uiMapID] = { {x, y, 종류(auction/bank/class/prof), 직업, 등급(1 기본/2 숙련/3 전문), 진영, 이름, 직함} }\n")
        f.write("ns.Npcs = {\n")
        for m in sorted(npcs):
            rows = [p for p in npcs[m] if p[2] != "spirit"]
            if not rows:
                continue
            f.write("  [%d] = {\n" % m)
            for x, y, kind, cls, grade, fac, name, sub in sorted(rows, key=lambda t: (t[2], t[0], t[1])):
                f.write("    {%s, %s, %s, %s, %d, %s, %s, %s},\n" % (x, y, lua_str(kind), lua_str(cls), grade, lua_str(fac), lua_str(name), lua_str(sub)))
            f.write("  },\n")
        f.write("}\n")
    n = sum(len(v) for v in ov.values())
    print("지도 %d곳, 조각 %d개, 탈것 정지 지점 %d개 → %s" % (len(ov), n, sum(len(v) for v in tr.values()), path))
    print("던전 입구 %d개, 영혼의 치유사 %d곳, NPC %d" % (sum(len(v) for v in dn.values()), sum(len(v) for v in sh.values()), sum(len(v) for v in npcs.values())))
    for m in sorted(tr):
        for t in tr[m]:
            print("  탈것", m, t)
    for m in sorted(dn):
        if m < 1463 or m > 1464:
            print("  던전", m, dn[m])


if __name__ == "__main__":
    main()
