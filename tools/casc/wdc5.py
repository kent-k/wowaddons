"""WDC5 (.db2) 표 읽기. 필드 이름은 없고 순서대로 값만 준다 (이름은 쓰는 쪽에서 붙인다).

  rows = wdc5.read(data)        # {ID: [필드0 값, 필드1 값, ...]}  (배열 필드는 list)
  rows, parent = wdc5.read(data, with_parent=True)   # parent: {ID: 부모 ID} (relationship 데이터)

문자열 필드는 지원하지 않는다 (숫자 표 전용; 문자열 하나짜리 표는 check_spells.read_wdc5_strings).
암호화된 구역(tact key)은 건너뛴다.
"""
import struct

NONE, BITPACKED, COMMON, PALLET, PALLET_ARRAY, BITPACKED_SIGNED = range(6)


def _bits(rec, off, size):
    """레코드 bytes 에서 off 비트부터 size 비트를 읽는다 (little endian)."""
    b0 = off >> 3
    nbytes = ((off & 7) + size + 7) >> 3
    v = int.from_bytes(rec[b0:b0 + nbytes], "little")
    return (v >> (off & 7)) & ((1 << size) - 1)


def read(data, with_parent=False):
    assert data[:4] == b"WDC5", data[:4]
    p = 8 + 128
    (rc, fc, rs, sts, _th, _lh, _minid, _maxid, _loc) = struct.unpack_from("<9I", data, p)
    p += 36
    flags, id_index = struct.unpack_from("<HH", data, p)
    p += 4
    (_tfc, _bpo, _lcc, fsis, cds, pds, sc) = struct.unpack_from("<7I", data, p)
    p += 28
    assert not (flags & 1), "offset map(가변 길이 레코드) 표는 지원 안 함"
    sections = [struct.unpack_from("<QIIIIIIII", data, p + 40 * i) for i in range(sc)]
    p += 40 * sc
    p += 4 * fc                      # field_structure (size, position) — storage info 로 대신한다
    info = []
    for i in range(fsis // 24):
        off_bits, size_bits, add_size, stype, v1, v2, v3 = struct.unpack_from("<HHIIIII", data, p)
        info.append((off_bits, size_bits, add_size, stype, v1, v2, v3))
        p += 24
    pallet_base = p
    p += pds
    common_base = p

    # 필드마다 pallet / common 데이터 시작 위치
    pal_off, com_maps = {}, {}
    po, co = pallet_base, common_base
    for i, (_o, _s, add, st, v1, _v2, _v3) in enumerate(info):
        if st in (PALLET, PALLET_ARRAY):
            pal_off[i] = po
            po += add
        elif st == COMMON:
            m = {}
            for j in range(add // 8):
                k, v = struct.unpack_from("<II", data, co + 8 * j)
                m[k] = v
            com_maps[i] = (m, v1)
            co += add

    rows, parent = {}, {}
    for key, off, n, s_sts, _end, idl, rel, _omc, cpc in sections:
        if key != 0 or n == 0:
            continue
        recs = off
        ids_at = recs + n * rs + s_sts
        idlist = list(struct.unpack_from("<%dI" % (idl // 4), data, ids_at)) if idl else None
        cpos = ids_at + idl
        copies = [struct.unpack_from("<II", data, cpos + 8 * j) for j in range(cpc)]
        rpos = cpos + 8 * cpc
        rel_by_index = {}
        if rel:
            num, _mn, _mx = struct.unpack_from("<III", data, rpos)
            for j in range(num):
                fid, ridx = struct.unpack_from("<II", data, rpos + 12 + 8 * j)
                rel_by_index[ridx] = fid
        for r in range(n):
            rec = data[recs + r * rs: recs + (r + 1) * rs + 8]
            vals = []
            for fi, (ob, sb, _add, st, v1, v2, v3) in enumerate(info):
                if st == NONE:
                    cnt = max(1, sb // 32) if sb > 32 else 1
                    if cnt > 1:
                        vals.append([_bits(rec, ob + 32 * k, 32) for k in range(cnt)])
                    else:
                        vals.append(_bits(rec, ob, sb))
                elif st == BITPACKED:
                    vals.append(_bits(rec, ob, sb))
                elif st == BITPACKED_SIGNED:
                    v = _bits(rec, ob, sb)
                    if v >> (sb - 1):
                        v -= 1 << sb
                    vals.append(v)
                elif st == PALLET:
                    idx = _bits(rec, ob, sb)
                    vals.append(struct.unpack_from("<I", data, pal_off[fi] + 4 * idx)[0])
                elif st == PALLET_ARRAY:
                    idx = _bits(rec, ob, sb)
                    base = pal_off[fi] + 4 * idx * v3
                    vals.append(list(struct.unpack_from("<%dI" % v3, data, base)))
                elif st == COMMON:
                    vals.append(None)    # ID 를 알아야 해서 아래에서 채운다
            rid = idlist[r] if idlist else vals[id_index]
            for fi, (m, default) in com_maps.items():
                vals[fi] = m.get(rid, default)
            rows[rid] = vals
            if r in rel_by_index:
                parent[rid] = rel_by_index[r]
        for new, old in copies:
            if old in rows:
                rows[new] = list(rows[old])
                if old in parent:
                    parent[new] = parent[old]
    return (rows, parent) if with_parent else rows


def f32(v):
    """정수로 읽힌 값을 float 로 (좌표 같은 실수 필드)."""
    return struct.unpack("<f", struct.pack("<I", v & 0xFFFFFFFF))[0]
