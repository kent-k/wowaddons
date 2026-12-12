"""남이 만든 오픈소스 애드온(MIT·GPL)을 우리 배포에 넣는다: 정해진 릴리스를 받아 addons/<이름>/ 에 복사하고,
애드온 도우미 목록용 한국어 제목·설명·사용법·X-Since 와 출처를 toc 에 넣는다. 원작자 라이선스 파일은 그대로 둔다.

  python -I tools/vendor/vendor.py            모두 다시 받기 (태그를 바꾼 뒤 실행하면 업데이트)
  python -I tools/vendor/vendor.py Fellowstep 하나만

받은 코드는 실행하지 않고 파일만 복사한다.
"""
import io
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

VENDORS = [
    {
        "name": "LastBreathForever", "repo": "KesaObscura/LastBreathForever", "tag": "v0.2.6", "license": "MIT",
        "title": "남은 생존 시간 |cffaaaaaa(LastBreathForever)|r",
        "notes": "대상·주시 대상·이름표 옆에 적이 죽기까지 남은 초. 남이 만든 애드온(KesaObscura, MIT)을 그대로 넣음. 게임에서 /lbf",
        "usage": [
            "설치하면 바로 켜집니다. 전투 중 대상 옆과 적 이름표 옆에 '~12초' 처럼 죽기까지 남은 시간이 나옵니다",
            "체력이 빠지는 속도로 계산합니다. 처음 몇 초는 숫자 대신 흐린 아이콘(세는 중)",
            "/lbf — 설정 창 (대상·주시 대상·이름표 따로), /lbf unlock — 위치 옮기기, /lbf reset — 가운데로",
            "남이 만든 애드온입니다 (KesaObscura, MIT). 한국어 지원",
        ],
        "keep": ["LastBreathForever.toc", "Locale.lua", "Skin.lua", "Core.lua", "Options.lua", "SelfTest.lua", "LICENSE", "media"],
    },
    {
        "name": "MeioPlates", "repo": "MeioNeiz/MeioPlates", "tag": "v1.2.0", "license": "MIT", "sub": "addons/MeioPlates",
        "title": "이름표 남은 공격 |cffaaaaaa(MeioPlates)|r",
        "notes": "적 이름표에 몇 번 더 때려야 죽는지(xN), 내 도트가 끝낼 적엔 kill. 남이 만든 애드온(MeioNeiz, MIT)을 그대로 넣음. 게임에서 /meioplates",
        "usage": [
            "설치하면 바로 켜집니다. 적 이름표 체력바 끝에서 '오는 중인 내 피해'를 띠로 덜어 보여 줍니다",
            "옆의 xN = 몇 번 더 때려야 죽는지 (마법봉·자동 사격·근접·주 주문), kill = 걸어 둔 도트로 죽음",
            "적에 마우스를 올리면 툴팁에 내 공격별 횟수, Shift 를 누르면 도트별 피해",
            "/meioplates — 설정 (Esc > 설정 > 애드온 > MeioNameplates). 화면 글자는 영어",
            "남이 만든 애드온입니다 (MeioNeiz, MIT)",
        ],
    },
    {
        "name": "Fellowstep", "repo": "JTensai/Fellowstep", "tag": "v0.6.0", "license": "MIT",
        "title": "파티 퀘스트 진행 |cffaaaaaa(Fellowstep)|r",
        "notes": "파티원이 각 퀘스트 연계에서 어디쯤인지, 같이 다니며 퀘스트 맞추기. 파티원도 깔아야 보임. 남이 만든 애드온(JTensai, MIT). 게임에서 /fs",
        "usage": [
            "파티원도 이 애드온을 깔아야 서로 보입니다 (여러 PC 에서 같이 할 때 좋음)",
            "/fs — 창: 파티가 하는 퀘스트 연계를 지역별로, 사람마다 진행 막대. 연계를 누르면 나무 모양으로",
            "/fs together — '같이 다니기': 나만 있거나 남만 있는 퀘스트, 먼저 완료할 수 있는 사람, 멀리 떨어진 사람을 작은 창에",
            "/fs settings — 설정, /fs test — 가짜 파티원으로 미리 보기. 화면 글자는 영어",
            "퀘스트 연계 정보는 함께 깔리는 QuestieDB 에서 가져옵니다. 남이 만든 애드온입니다 (JTensai, MIT)",
        ],
        "drop": ["Fellowstep_Mainline.toc"],
    },
    {
        "name": "MeioAutoRank", "repo": "MeioNeiz/MeioAutoRank", "tag": "v1.2.0", "license": "MIT", "sub": "addons/MeioAutoRank", "since": "0.9.18",
        "title": "단축바 새 랭크 |cffaaaaaa(MeioAutoRank)|r",
        "notes": "새 랭크를 배우면 단축바의 옛 랭크를 새 것으로 바꿔 준다 (포에버는 1랭크를 그대로 둠). 남이 만든 애드온(MeioNeiz, MIT). 게임에서 /autorank",
        "usage": [
            "설치하면 바로 켜집니다. 새 랭크를 배우면 단축바의 옛 랭크가 새 랭크로 바뀝니다 (전투 중이면 전투 뒤에)",
            "마법사 물·빵, 생명석 같은 창조 아이템도 가방의 가장 좋은 것으로. 소환수 단축바도",
            "일부러 낮은 랭크를 끌어다 놓으면 그대로 둡니다 (예: 생명력 전환 1랭크)",
            "/autorank list — 아직 낮은 랭크인 버튼 목록과 [올리기] 버튼. 화면 글자는 영어",
            "남이 만든 애드온입니다 (MeioNeiz, MIT)",
        ],
    },
    {
        "name": "ForeverQuestPins", "repo": "TylerAkins/forever-quest-pins", "tag": "v1.5.1", "license": "GPL-3.0", "since": "0.9.18",
        "title": "받을 수 있는 퀘스트 |cffaaaaaa(ForeverQuestPins)|r",
        "notes": "지도에 아직 안 받은 퀘스트 시작 위치(!), NPC 툴팁·이름표에 받을 퀘스트·보고할 퀘스트, 퀘스트 찾기 창. 남이 만든 애드온(TylerAkins, GPLv3). QuestieDB 필요(함께 깔림)",
        "usage": [
            "큰 지도에 받을 수 있는 퀘스트 시작 위치가 ! 로 (노랑 = 보통, 파랑 = 반복, 주황 = 던전, 직업색 = 직업 퀘스트)",
            "NPC 에 마우스를 올리면 받을 퀘스트·보고할 퀘스트, 이름표 옆에 ! ? 아이콘",
            "미니맵 버튼: 왼쪽 클릭 = 퀘스트 찾기(지역별 진행도), 오른쪽 클릭 = 설정",
            "함께 깔리는 퀘스트 데이터(QuestieDB)가 있어야 동작합니다. 한국어 지원",
            "NPC 와 대화하면 실제로 주는 퀘스트로 지도를 바로잡습니다: 안 주는 퀘스트는 숨기고(3레벨 오를 때까지), 데이터에 없던 퀘스트는 기억 (/퀘핀)",
            "게임이 아는 퀘스트 줄거리로 한 번 더 확인: 게임이 지금 받을 수 없다고 하는 느낌표는 숨김 (/퀘핀 확인 번호 = 근거 보기)",
            "큰 지도 위쪽 [퀘스트 레벨] 버튼 = 보일 퀘스트 레벨대 고르기, 기본 내 레벨±3 (/퀘핀 레벨 20 30)",
            "지도의 ! 를 Shift+클릭 = 그 퀘스트 숨기기. 낮은 레벨(회색) 퀘스트도 기본으로 보임 (/fqp trivial = 끄기·켜기)",
            "남이 만든 애드온입니다 (TylerAkins, GPLv3)",
        ],
        "extra": ["KLearn.lua", "KLevel.lua", "KGame.lua"],   # tools/vendor/extra/ForeverQuestPins/ — 우리가 덧붙인 보정 파일
    },
    {
        "name": "GatherLite", "repo": "Wuild/GatherLite", "tag": "8.2.0", "license": "GPL-3.0 (원래 코드 MIT)", "since": "0.9.26",
        "title": "채집 지도 |cffaaaaaa(GatherLite)|r",
        "notes": "약초·광석·상자·낚시터 위치 2만 6천 곳을 지도와 미니맵에, 지역별 채집 경로 자동 계산. 한국어 지원. 남이 만든 애드온(Wuild, GPLv3/MIT). 게임에서 /gather",
        "usage": [
            "설치하면 큰 지도·미니맵에 이미 알려진 약초·광석·상자 위치가 아이콘으로 나옵니다 (내가 캔 곳도 계속 쌓임)",
            "/gather — 창: 왼쪽에서 자원(예: 구리 광맥)을 고르면 위치와 필요한 숙련도, [지역 경로 만들기] = 그 지역을 도는 경로",
            "큰 지도 아래 GatherLite 버튼: 왼쪽 클릭 = 자원 목록, 오른쪽 클릭 = 지도에 보일 종류 고르기",
            "/gathergps — 방향 안내, /gatherhud — 화면 가운데 둥근 채집 표시 (단축키는 키 설정 > GatherLite)",
            "낚시: 물고기 25종의 잡히는 곳 검색. 남이 만든 애드온입니다 (Wuild). 한국어 지원",
        ],
    },
    {
        "name": "FarmModeForever", "repo": "paradosi/FarmMode-Forever", "tag": "v1.1.1", "license": "MIT", "since": "0.9.26",
        "title": "채집용 큰 미니맵 |cffaaaaaa(FarmMode Forever)|r",
        "notes": "/farm 한 번에 미니맵을 화면 가운데 크게(반투명, 클릭은 뒤로 통과). 약초·광석 찾기를 몇 초마다 번갈아 켜 줌. 남이 만든 애드온(paradosi, MIT). 게임에서 /farm",
        "usage": [
            "/farm — 채집 모드 켜기·끄기: 미니맵이 화면 가운데 크게, 끄면 원래 자리·크기로 정확히 돌아감",
            "약초 채집과 채광이 둘 다 있으면 '약초 찾기'와 '광물 찾기'를 몇 초마다 번갈아 켭니다 (전투·정지 중엔 기다림)",
            "지도 위 클릭은 뒤의 약초·몹으로 통과. Alt 를 누른 채로 끌기·확대",
            "탈것을 타면 자동으로 켜기, 던전·도시에서 숨기기 등은 설정(미니맵 버튼·애드온 묶음 버튼)에서. 화면 글자는 영어",
            "남이 만든 애드온입니다 (paradosi, MIT)",
        ],
    },
    {
        # 소스 저장소엔 ForeverCore(같은 작가의 공용 라이브러리)가 없다: 배포 zip 은 Libs/ForeverCore 에 넣어 둔다 → 배포 zip 을 통째로
        "name": "SkillUpForever", "zip": "https://github.com/cjber/skillup-forever/releases/download/v1.22.3/SkillUpForever-v1.22.3-forever.zip",
        "repo": "cjber/skillup-forever", "tag": "v1.22.3", "license": "GPL-3.0", "since": "0.9.26", "raw": True,
        "title": "전문기술 숙련도 올리기 |cffaaaaaa(SkillUp Forever)|r",
        "notes": "전문기술 창 제조법마다 숙련도 오를 확률·색 구간·비용, 목표 숙련도까지 경로·장보기 목록. 한국어 지원. 남이 만든 애드온(cjber, GPLv3). 게임에서 /skillup",
        "usage": [
            "전문기술 창을 열면 바로 보입니다: 제조법 옆에 숙련도 오를 확률과 비용, 툴팁에 주황·노랑·초록·회색 구간",
            "옆 창: 목표 숙련도까지 만들 것·훈련사 방문·재료 (경로), 모자란 재료 장보기 목록, 만들 수 있는 장비, 음식·버프",
            "필터 메뉴 맨 아래: 시작 숙련도·확률·싼 순서로 정렬, 안 배운 제조법도 보기",
            "가격은 경매장 검색을 하거나 Auctionator 가 있어야 나옵니다. 약초·광석 툴팁의 필요 숙련도는 한국어 게임에서 안 나올 수 있음",
            "/skillup — 설정. 남이 만든 애드온입니다 (cjber, GPLv3). 한국어 지원",
        ],
    },
    {
        "name": "QuestieDB", "zip": "https://github.com/Questie/QuestieDB/releases/download/v1.1.13/QuestieDB-1.1.13-Forever.zip",
        "tag": "v1.1.13", "license": "GPL-3.0", "raw": True,     # 릴리스 압축 파일은 이미 배포본: 통째로
        "title": "퀘스트 데이터 |cffaaaaaa(QuestieDB)|r",
        "notes": "파티 퀘스트 진행(Fellowstep)·받을 수 있는 퀘스트(ForeverQuestPins)가 쓰는 포에버 퀘스트·NPC 데이터. 화면은 없음. Questie 팀(GPLv3)의 것을 그대로 넣음",
        "usage": [
            "화면이 없는 데이터 애드온입니다. 파티 퀘스트 진행·받을 수 있는 퀘스트가 씁니다",
            "Questie 팀이 만든 것입니다 (GPLv3). 퀘스트 비서도 같은 데이터를 씁니다",
        ],
    },
]

SKIP_DIRS = {".git", ".github", "tests", "test", "docs", "tools", "gen", "emulator", "generator", "support", "cmd", "internal"}
SKIP_EXT = {".md", ".py", ".sh", ".ps1", ".cmd", ".json", ".yml", ".yaml", ".png", ".jpg", ".go", ".mod", ".sum"}


def fetch_git(repo, tag, dest):
    subprocess.run(["git", "clone", "-q", "--depth", "1", "--branch", tag, "https://github.com/%s.git" % repo, dest], check=True)


def fetch_zip(url, dest):
    data = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "addon-vendor"})).read()
    zipfile.ZipFile(io.BytesIO(data)).extractall(dest)


def copy_addon(src, out, v):
    if v.get("raw"):
        shutil.copytree(src, out)
        return
    keep = v.get("keep")
    drop = set(v.get("drop", []))
    for dirpath, dirs, files in os.walk(src):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
        rel = os.path.relpath(dirpath, src)
        for fn in files:
            relf = os.path.normpath(os.path.join(rel, fn))
            top = relf.split(os.sep)[0]
            if keep and top not in keep:
                continue
            if fn in drop:
                continue
            ext = os.path.splitext(fn)[1].lower()
            is_license = fn.upper().startswith("LICENSE") or fn.lower().startswith("gpl")
            in_media = any(p.lower() in ("media", "textures", "icons", "art") for p in relf.split(os.sep)[:-1])
            if ext in SKIP_EXT and not is_license and not (ext in (".png", ".jpg") and in_media):
                continue
            os.makedirs(os.path.join(out, rel), exist_ok=True)
            shutil.copy2(os.path.join(dirpath, fn), os.path.join(out, relf))


def patch_toc(path, v):
    text = open(path, encoding="utf-8-sig").read().replace("\r\n", "\n")
    text = text.replace("@project-version@", v["tag"].lstrip("v"))     # 우리 빌드가 우리 버전을 새기지 않게
    lines = [l for l in text.split("\n") if not re.match(r"## (Title|Notes|X-Usage-\d+|X-Since|X-Vendor|X-Dev)\s*:", l)]
    head = ["## Title: " + v["title"], "## Notes: " + v["notes"]]
    head += ["## X-Usage-%d: %s" % (i + 1, u) for i, u in enumerate(v["usage"])]
    head += ["## X-Since: " + v.get("since", SINCE),
             "## X-Vendor: %s %s (%s) — tools/vendor/vendor.py" % (v.get("repo") or v.get("zip"), v["tag"], v["license"])]
    i = next((k for k, l in enumerate(lines) if l.startswith("## Interface")), -1) + 1
    lines[i:i] = head
    open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


SINCE = "0.9.17"


def vendor(v):
    name = v["name"]
    out = os.path.join(ROOT, "addons", name)
    with tempfile.TemporaryDirectory() as tmp:
        if v.get("zip"):
            fetch_zip(v["zip"], tmp)
            src = os.path.join(tmp, name)
        else:
            fetch_git(v["repo"], v["tag"], os.path.join(tmp, "src"))
            src = os.path.join(tmp, "src", v.get("sub", ""))
        if os.path.isdir(out):
            shutil.rmtree(out)
        copy_addon(src, out, v)
    # 배포 zip 을 통째로 넣을 때도 AI 작업 지시 파일은 뺀다 (이 저장소에서 작업하는 도구가 남의 지시를 읽지 않게)
    for dirpath, dirs, files in os.walk(out, topdown=True):
        for d in [d for d in dirs if d in (".claude", ".agents")]:
            shutil.rmtree(os.path.join(dirpath, d))
            dirs.remove(d)
        for fn in files:
            if fn in ("CLAUDE.md", "AGENTS.md"):
                os.remove(os.path.join(dirpath, fn))
    # 폴더 이름 = toc 이름 (애드온 도우미 빌드 규칙). 포에버용 toc(_Forever)만 있으면 복사해 둔다
    main = os.path.join(out, name + ".toc")
    flavor = os.path.join(out, name + "_Forever.toc")
    if not os.path.exists(main) and os.path.exists(flavor):
        shutil.copy2(flavor, main)
    for p in (main, flavor):
        if os.path.exists(p):
            patch_toc(p, v)
    # 우리가 덧붙이는 파일 (tools/vendor/extra/<이름>/) — toc 맨 끝에 올린다
    for fn in v.get("extra", []):
        shutil.copy2(os.path.join(ROOT, "tools", "vendor", "extra", name, fn), os.path.join(out, fn))
        for p in (main, flavor):
            if os.path.exists(p):
                t = open(p, encoding="utf-8").read().rstrip(chr(10))
                open(p, "w", encoding="utf-8", newline=chr(10)).write(t + chr(10) + fn + chr(10))
    # 남은 .lua 의 @project-version@ 도 원본 버전으로
    for dirpath, _, files in os.walk(out):
        for fn in files:
            if fn.endswith(".lua"):
                p = os.path.join(dirpath, fn)
                s = open(p, encoding="utf-8", errors="surrogateescape").read()
                if "@project-version@" in s:
                    open(p, "w", encoding="utf-8", errors="surrogateescape", newline="").write(
                        s.replace("@project-version@", v["tag"].lstrip("v")))
    with open(os.path.join(out, "VENDOR.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("이 폴더는 남이 만든 애드온을 그대로 넣은 것입니다 (tools/vendor/vendor.py).\n")
        f.write("출처: %s\n버전: %s\n라이선스: %s (원작자 라이선스 파일 참고)\n" % (
            ("https://github.com/" + v["repo"]) if v.get("repo") else v["zip"], v["tag"], v["license"]))
        f.write("바꾼 것: toc 의 제목·설명·사용법(한국어)·X-Since·X-Vendor 줄, @project-version@ → 원본 버전. 코드는 그대로.\n")
        for fn in v.get("extra", []):
            f.write("덧붙인 파일: %s (우리가 만듦, tools/vendor/extra/%s/, 원본과 같은 라이선스)\n" % (fn, name))
    n = sum(len(fs) for _, _, fs in os.walk(out))
    print("%-18s %s  파일 %d개 → addons/%s" % (name, v["tag"], n, name))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    want = set(sys.argv[1:])
    for v in VENDORS:
        if not want or v["name"] in want:
            vendor(v)
