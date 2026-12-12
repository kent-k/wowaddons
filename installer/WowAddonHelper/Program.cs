using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Threading;
using System.Windows.Forms;

namespace WowAddonHelper
{
    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            using (var mutex = new Mutex(false, @"Local\wowaddons-helper"))
            {
                // 자기 업데이트 후 다시 시작(--restarted)한 경우엔 이전 창이 닫힐 때까지 기다린다
                bool got;
                try { got = mutex.WaitOne(args.Contains("--restarted") ? 15000 : 0); }
                catch (AbandonedMutexException) { got = true; }
                if (!got) return 0;   // 이미 실행 중
                try { return Run(args); }
                finally { mutex.ReleaseMutex(); }
            }
        }

        static int Run(string[] args)
        {
            {
                Core.CleanupOldSelf();
                if (args.Contains("--auto")) return AutoUpdate();

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                using (var g = Graphics.FromHwnd(IntPtr.Zero)) Theme.Init(g.DpiX);
                var form = new MainForm();
                int snap = Array.IndexOf(args, "--snapshot");
                if (snap >= 0 && snap + 1 < args.Length) form.SnapshotPath = args[snap + 1];
                else
                {
                    try { Core.EnsureInstalledCopy(); } catch (Exception ex) { Core.Log("사본 설치 실패: " + ex.Message); }
                }
                Application.Run(form);
                return 0;
            }
        }

        /// <summary>
        /// Windows 시작 시 창 없이 실행: 깔려 있는 애드온만 최신 릴리스로 맞춘다.
        /// </summary>
        static int AutoUpdate()
        {
            try
            {
                var dir = Core.LoadGameAddOns();
                if (dir == null) { Core.Log("자동 업데이트: 게임 폴더를 찾지 못함"); return 1; }
                var rel = Core.FetchLatestRelease();
                if (Core.UpdateSelf(rel))
                {
                    // 애드온 맞추기는 새 도우미가 한다 (새 규칙, 예: 새 애드온 자동 설치). 이 프로세스가 끝나면 이어받는다
                    System.Diagnostics.Process.Start(Core.InstalledExe, "--auto --restarted");
                    return 0;
                }
                // 게임마다(포에버/본섭): 깔려 있던 것은 최신으로, 릴리스에서 빠진 것은 지우고, 쓰던 버전 뒤에 새로 나온 애드온은 같이 깐다.
                // 본섭 폴더에 아직 아무것도 없으면 포에버 쪽 기록 버전으로 "쓰던 사람인가"를 본다 (X-Since)
                var keep = new List<string>();
                bool anyInstalled = false, changed = false;
                foreach (var f in Flavor.All)
                {
                    var fdir = Core.FlavorDir(dir, f);
                    if (fdir == null) continue;
                    var st = Core.ReadInstalled(fdir);
                    if (st != null && st.Addons.Count > 0)
                    {
                        anyInstalled = true;
                        if (st.Version != rel.Version) changed = true;
                        keep.AddRange(st.Addons.Where(n => rel.Addons.Count == 0 || rel.Addons.Any(a => a.Name.Equals(n, StringComparison.OrdinalIgnoreCase) && a.For(f))));
                    }
                    var baseline = Core.ReadInstalledOrBaseline(dir, f, out _);
                    foreach (var a in rel.Addons.Where(a => a.For(f) && Core.IsNewAddon(a, baseline)))
                    {
                        keep.Add(a.Name);
                        changed = true;
                        Core.Log($"자동 업데이트: 새 애드온 [{Flavor.Label(f)}] {a.Name}");
                    }
                }
                if (!anyInstalled && keep.Count == 0) { Core.Log("자동 업데이트: 설치된 애드온 없음"); return 0; }
                if (!changed) { Core.Log($"자동 업데이트: 이미 최신 v{rel.Version}"); return 0; }
                Core.ApplyAll(dir, rel, keep.Distinct(StringComparer.OrdinalIgnoreCase).ToList(), _ => { }, false);
                return 0;
            }
            catch (Exception ex)
            {
                Core.Log("자동 업데이트 실패: " + ex.Message);
                return 1;
            }
        }
    }
}
