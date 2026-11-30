"""지도 도우미(MapKit) 데이터(Data.lua) 생성기. 게임 데이터에서 뽑는다 (로컬에서만 실행).

  python -I tools/casc/gen_map_data.py

1) 안 가 본 곳 지도 조각: WorldMapOverlay + WorldMapOverlayTile + UiMapXMapArt
   → MapKit_Overlays[uiMapID]["너비:높이:x:y"] = "타일 FileDataID, ..." (행 우선)
   게임의 C_MapExplorationInfo.GetExploredMapTextures 와 같은 형식이라, 가 본 조각을 빼고 나머지만 그린다.
2) 배·비행선 선착장: 출발/도착 비행 경로가 없는 TaxiPath(= 탈것 항로)의 정지 지점(flags 2)
   → MapKit_GameTransports[uiMapID] = { {x, y, z, 항로 ID, {다른 정지 지점의 지역 uiMapID...}}, ... }
   세계 좌표 → 지도 좌표는 UiMapAssignment 의 영역으로 바꾼다.
"""
import collections
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import casc  # noqa: E402
import wdc5  # noqa: E402
from wdc5 import f32  # noqa: E402

WORLDMAPOVERLAY = 1134579
WORLDMAPOVERLAYTILE = 1957212
UIMAPXMAPART = 1957217
UIMAPASSIGNMENT = 1957219
TAXIPATHNODE = 1000437
TAXIPATH = 1067802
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
        res.append(dict(ui=v[4], cont=v[6], r=r, umin=[f32(z) for z in v[0]], umax=[f32(z) for z in v[1]]))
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


def transports(c, assign):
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
                where = locate(assign, v[4], wx, wy)
                if where:
                    stops.append((where, wz))
        if len(stops) < 2:
            continue
        for i, (where, wz) in enumerate(stops):
            others = sorted({s[0][0][0] for j, s in enumerate(stops) if j != i})
            for ui, x, y, _area in where:
                out[ui].append((x, y, round(wz), pid, others))
    return out


def lua_list(xs):
    return "{" + ", ".join(str(x) for x in xs) + "}"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    c = casc.Casc()
    ov = overlays(c)
    tr = transports(c, assignments(c))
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
        f.write("}\n")
    n = sum(len(v) for v in ov.values())
    print("지도 %d곳, 조각 %d개, 탈것 정지 지점 %d개 → %s" % (len(ov), n, sum(len(v) for v in tr.values()), path))
    for m in sorted(tr):
        for t in tr[m]:
            print("  탈것", m, t)


if __name__ == "__main__":
    main()
