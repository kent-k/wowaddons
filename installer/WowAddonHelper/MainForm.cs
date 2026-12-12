using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace WowAddonHelper
{
    /// <summary>테두리 없는 와우풍 창: 금테 + 제목 띠 + 애드온 목록 + 붉은 버튼</summary>
    public class MainForm : Form
    {
        readonly Label pathLabel = new Label();
        readonly WowButton pathButton = new WowButton { Text = "변경" };
        readonly Panel list = new Panel();
        readonly WowCheckBox autoCheck = new WowCheckBox { Text = "Windows 시작할 때 자동으로 업데이트" };
        readonly WowButton refreshButton = new WowButton { Text = "새로고침" };
        readonly WowButton applyButton = new WowButton { Text = "선택대로 적용" };
        readonly Label statusLabel = new Label();
        readonly Label helpLabel = new Label();
        readonly PaintedClose closeButton = new PaintedClose();
        readonly WowButton uninstallButton = new WowButton { Text = "도우미 제거" };

        string addonsDir;
        ReleaseInfo release;
        // 창을 열어 둔 동안에도 새 릴리스를 확인한다 (5분마다 + 창으로 돌아올 때, 최소 2분 간격)
        readonly Timer updateTimer = new Timer { Interval = 5 * 60 * 1000 };
        DateTime lastCheck = DateTime.MinValue;
        bool busy;
        // 게임마다(포에버/본섭) 설치 기록. 그 게임이 이 PC에 있으면 키가 있고, 아직 아무것도 안 깔았으면 값이 null
        readonly Dictionary<string, InstalledState> installedBy = new Dictionary<string, InstalledState>();
        readonly List<AddonRow> rows = new List<AddonRow>();
        Rectangle titleBar;
        public string SnapshotPath;

        public MainForm()
        {
            Text = "애드온 도우미";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(Theme.S(620), Theme.S(520));
            DoubleBuffered = true;
            BackColor = Theme.BgBottom;
            Font = Theme.BodyFont;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            int m = Theme.S(24);
            titleBar = new Rectangle(0, 0, ClientSize.Width, Theme.S(56));

            closeButton.Bounds = new Rectangle(ClientSize.Width - Theme.S(44), Theme.S(14), Theme.S(26), Theme.S(26));
            closeButton.Click += (s, e) => Close();

            // 게임 폴더 줄
            var pathCaption = MakeLabel("게임 폴더", Theme.HeadFont, Theme.Gold);
            pathCaption.Bounds = new Rectangle(m, Theme.S(68), Theme.S(80), Theme.S(26));
            pathLabel.Bounds = new Rectangle(m + Theme.S(84), Theme.S(68), ClientSize.Width - m * 2 - Theme.S(84) - Theme.S(76), Theme.S(26));
            StyleLabel(pathLabel, Theme.PathFont, Theme.TextDim);   // 한글 글꼴은 \ 를 ₩ 로 그려서 경로만 Segoe UI
            pathLabel.AutoEllipsis = true;
            pathButton.Bounds = new Rectangle(ClientSize.Width - m - Theme.S(68), Theme.S(66), Theme.S(68), Theme.S(28));
            pathButton.Font = Theme.SmallFont;
            pathButton.Click += (s, e) => PickGameFolder();

            // 목록 (안쪽 판 위에 줄들을 올린다)
            var listArea = new Rectangle(m, Theme.S(104), ClientSize.Width - m * 2, Theme.S(262));
            list.Bounds = Theme.Shrink(listArea, Theme.S(4));
            list.AutoScroll = true;
            list.BackColor = Color.FromArgb(14, 11, 8);
            Tag = listArea;

            helpLabel.Bounds = new Rectangle(m, listArea.Bottom + Theme.S(6), ClientSize.Width - m * 2, Theme.S(36));
            StyleLabel(helpLabel, Theme.SmallFont, Theme.TextDim);
            helpLabel.Text = "체크한 애드온은 설치/업데이트하고, 체크를 끈 애드온은 지웁니다. [본섭] 표시는 본섭(_retail_)에 깝니다.\n적용 후 게임에서 /reload (새로 추가한 애드온은 게임 재시작).";

            autoCheck.Bounds = new Rectangle(m, Theme.S(414), Theme.S(330), Theme.S(28));
            autoCheck.CheckedChanged += (s, e) => { try { Core.AutoStartEnabled = autoCheck.Checked; } catch (Exception ex) { SetStatus("자동 실행 설정 실패: " + ex.Message, Theme.Red); } };

            refreshButton.Bounds = new Rectangle(ClientSize.Width - m - Theme.S(300), Theme.S(452), Theme.S(120), Theme.S(40));
            refreshButton.Click += async (s, e) => await LoadAsync();
            applyButton.Bounds = new Rectangle(ClientSize.Width - m - Theme.S(170), Theme.S(452), Theme.S(170), Theme.S(40));
            applyButton.Click += async (s, e) => await ApplyAsync();

            statusLabel.Bounds = new Rectangle(m, Theme.S(452), ClientSize.Width - m * 2 - Theme.S(310), Theme.S(40));
            StyleLabel(statusLabel, Theme.SmallFont, Theme.TextDim);

            uninstallButton.Bounds = new Rectangle(ClientSize.Width - m - Theme.S(110), Theme.S(412), Theme.S(110), Theme.S(30));
            uninstallButton.Font = Theme.SmallFont;
            uninstallButton.Click += (s, e) => UninstallSelf();

            Controls.AddRange(new Control[] { closeButton, pathCaption, pathLabel, pathButton, list, helpLabel, autoCheck, uninstallButton, refreshButton, applyButton, statusLabel });

            Shown += async (s, e) =>
            {
                autoCheck.Checked = Core.AutoStartEnabled;
                addonsDir = Core.LoadGameAddOns();
                UpdatePathLabel();
                await LoadAsync();
                updateTimer.Tick += async (s2, e2) => await CheckForUpdateAsync();
                updateTimer.Start();
                Activated += async (s2, e2) => { if ((DateTime.Now - lastCheck).TotalMinutes >= 2) await CheckForUpdateAsync(); };
                if (SnapshotPath != null)
                {
                    // 화면 확인용: 화면 캡처 없이 창 자체를 그림으로 저장하고 종료 (--snapshot <png>)
                    using (var bmp = new Bitmap(Width, Height))
                    {
                        DrawToBitmap(bmp, new Rectangle(0, 0, Width, Height));
                        bmp.Save(SnapshotPath);
                    }
                    Close();
                }
            };
        }

        static Label MakeLabel(string text, Font f, Color c)
        {
            var l = new Label { Text = text };
            StyleLabel(l, f, c);
            return l;
        }

        static void StyleLabel(Label l, Font f, Color c)
        {
            l.Font = f;
            l.ForeColor = c;
            l.BackColor = Color.Transparent;
            l.TextAlign = ContentAlignment.MiddleLeft;
        }

        void UpdatePathLabel()
        {
            if (addonsDir == null)
            {
                pathLabel.Text = "찾지 못함 — [변경]을 눌러 와우 폴더를 골라 주세요";
                pathLabel.ForeColor = Theme.Red;
            }
            else
            {
                var games = Flavor.All.Where(f => Core.FlavorDir(addonsDir, f) != null).Select(Flavor.Label).ToList();
                pathLabel.Text = (Core.GameRoot(addonsDir) ?? addonsDir) + (games.Count > 0 ? "   (" + string.Join(" · ", games) + ")" : "");
                pathLabel.ForeColor = Theme.TextDim;
            }
        }

        void SetStatus(string text, Color color)
        {
            statusLabel.Text = text;
            statusLabel.ForeColor = color;
        }

        void SetBusy(bool busy)
        {
            this.busy = busy;
            applyButton.Enabled = refreshButton.Enabled = pathButton.Enabled = !busy;
            UseWaitCursor = busy;
        }

        void PickGameFolder()
        {
            using (var dlg = new FolderBrowserDialog { Description = "World of Warcraft 폴더(또는 _forever_ / _retail_ 폴더)를 골라 주세요" })
            {
                if (dlg.ShowDialog(this) != DialogResult.OK) return;
                var p = Core.NormalizeGamePath(dlg.SelectedPath);
                if (p == null)
                {
                    SetStatus("와우 폴더가 아닙니다. _forever_ 나 _retail_ 이 들어 있는 폴더를 골라 주세요.", Theme.Red);
                    return;
                }
                addonsDir = p;
                Core.SaveGameAddOns(p);
                UpdatePathLabel();
                RefreshRows();
            }
        }

        async Task LoadAsync()
        {
            SetBusy(true);
            SetStatus("최신 버전 확인 중...", Theme.TextDim);
            try
            {
                release = await Task.Run(() => Core.FetchLatestRelease());
                lastCheck = DateTime.Now;
                if (await Task.Run(() => Core.UpdateSelf(release)))
                {
                    SetStatus("도우미 새 버전을 받았습니다. 다시 시작합니다...", Theme.Green);
                    Process.Start(Core.InstalledExe, "--restarted");
                    Close();
                    return;
                }
                RefreshRows();
            }
            catch (Exception ex)
            {
                SetStatus("최신 버전을 가져오지 못했습니다: " + ex.Message, Theme.Red);
            }
            finally { SetBusy(false); }
        }

        /// <summary>조용히 새 릴리스를 확인한다. 새 버전이면 체크 상태를 그대로 두고 목록을 다시 그린다.</summary>
        async Task CheckForUpdateAsync()
        {
            if (busy || release == null) return;
            lastCheck = DateTime.Now;
            ReleaseInfo latest;
            try { latest = await Task.Run(() => Core.FetchLatestRelease()); }
            catch { return; }                      // 네트워크 실패는 다음 확인 때 다시
            if (busy || latest.Version == release.Version) return;
            if (await Task.Run(() => Core.UpdateSelf(latest)))
            {
                Process.Start(Core.InstalledExe, "--restarted");
                Close();
                return;
            }
            var keep = rows.ToDictionary(r => r.Info.Name, r => r.Checked, StringComparer.OrdinalIgnoreCase);
            release = latest;
            RefreshRows(keep);
            SetStatus($"새 버전 v{release.Version} 이(가) 나왔습니다. [선택대로 적용]을 누르세요.", Theme.Yellow);
            Core.Log($"창 열린 중 새 버전 발견: v{release.Version}");
        }

        /// <summary>그 애드온을 깔 게임 중 이 PC에 있는 것 (없으면 null = 목록에서 뺀다)</summary>
        string FlavorOf(AddonInfo a) => Flavor.All.FirstOrDefault(f => a.For(f) && installedBy.ContainsKey(f));

        void RefreshRows(Dictionary<string, bool> keepChecks = null)
        {
            installedBy.Clear();
            if (addonsDir != null)
                foreach (var f in Flavor.All)
                {
                    var dir = Core.FlavorDir(addonsDir, f);
                    if (dir != null) installedBy[f] = Core.ReadInstalled(dir);
                }
            list.SuspendLayout();
            list.Controls.Clear();
            rows.Clear();
            if (release == null) { list.ResumeLayout(); return; }

            foreach (var a in release.Addons.OrderBy(a => a.RetailOnly).ThenBy(a => a.Dev).ThenBy(a => a.Title))
            {
                var f = FlavorOf(a);
                if (f == null) continue;
                var st = installedBy[f];
                var have = new HashSet<string>(st?.Addons ?? new List<string>(), StringComparer.OrdinalIgnoreCase);
                // 그 게임 폴더에 아직 아무것도 안 깔았으면(첫 실행) 진단용이 아닌 애드온을 기본으로 체크해 둔다
                bool firstRun = st == null;
                var baseline = Core.ReadInstalledOrBaseline(addonsDir, f, out _);
                bool check = have.Contains(a.Name) || (firstRun && !a.Dev) || Core.IsNewAddon(a, baseline);
                if (keepChecks != null && keepChecks.TryGetValue(a.Name, out var kept)) check = kept;
                var row = new AddonRow { Info = a, Dock = DockStyle.Top, Checked = check };
                bool isInstalled = have.Contains(a.Name);
                if (!isInstalled) { row.Status = "설치 안 됨"; row.StatusColor = Theme.TextDim; }
                else if (st.Version == release.Version) { row.Status = "최신 v" + release.Version; row.StatusColor = Theme.Green; }
                else { row.Status = $"업데이트 v{st.Version} → v{release.Version}"; row.StatusColor = Theme.Yellow; }
                row.Toggled += (s, e) => UpdateApplyHint();
                row.UsageClicked += (s, e) => ShowUsage(a);
                rows.Add(row);
            }
            // Dock=Top 은 나중에 넣은 게 위로 가므로 거꾸로 넣는다
            for (int i = rows.Count - 1; i >= 0; i--) list.Controls.Add(rows[i]);
            list.ResumeLayout();
            UpdateApplyHint();
        }

        void UpdateApplyHint()
        {
            if (release == null) return;
            if (addonsDir == null) { SetStatus("게임 폴더를 먼저 정해 주세요.", Theme.Red); return; }
            bool same = true;
            foreach (var f in installedBy.Keys)
            {
                var st = installedBy[f];
                var want = rows.Where(r => r.Checked && FlavorOf(r.Info) == f).Select(r => r.Info.Name).ToList();
                var have = st?.Addons ?? new List<string>();
                if (st == null) { if (want.Count > 0) same = false; continue; }
                bool upToDate = st.Version == release.Version;
                bool sameSet = want.Count == have.Count && want.All(n => have.Contains(n, StringComparer.OrdinalIgnoreCase));
                if (!(sameSet && upToDate)) same = false;
            }
            if (same) SetStatus($"모두 최신입니다 (v{release.Version}).", Theme.Green);
            else SetStatus("바뀐 내용이 있습니다. [선택대로 적용]을 누르세요.", Theme.Yellow);
        }

        async Task ApplyAsync()
        {
            if (release == null || addonsDir == null) { UpdateApplyHint(); return; }
            var want = rows.Where(r => r.Checked).Select(r => r.Info.Name).ToList();
            SetBusy(true);
            try
            {
                var msg = await Task.Run(() => Core.ApplyAll(addonsDir, release, want, p => BeginInvoke((Action)(() => SetStatus(p, Theme.TextDim))), true));
                RefreshRows();
                SetStatus(Core.IsGameRunning() ? "적용 완료! 게임에서 /reload 하세요." : "적용 완료! 게임을 켜면 바로 적용됩니다.", Theme.Green);
            }
            catch (Exception ex)
            {
                SetStatus("실패: " + ex.Message, Theme.Red);
                Core.Log("적용 실패: " + ex);
            }
            finally { SetBusy(false); }
        }

        void ShowUsage(AddonInfo a)
        {
            var text = string.Join("\n", a.Usage.Select(l => "• " + l));
            if (!a.Dev) text += "\n\n설치/업데이트 후 게임에서 /reload 를 입력하세요 (처음 설치는 게임 재시작).";
            using (var dlg = new WowDialog(a.Title + " 사용법", text, "닫기", showCancel: false))
                dlg.ShowDialog(this);
        }

        void UninstallSelf()
        {
            using (var dlg = new WowDialog("애드온 도우미 제거",
                "이 PC에서 애드온 도우미를 지웁니다.\n자동 업데이트, 시작 메뉴 바로가기, 설정이 모두 삭제됩니다.\n(받아 둔 exe 파일은 직접 지워 주세요)",
                "제거", "설치한 애드온도 함께 지우기", true))
            {
                if (dlg.ShowDialog(this) != DialogResult.OK) return;
                try
                {
                    Core.Uninstall(addonsDir, dlg.Option.Checked);
                }
                catch (Exception ex)
                {
                    SetStatus("제거 실패: " + ex.Message, Theme.Red);
                    return;
                }
            }
            using (var done = new WowDialog("제거 완료", "애드온 도우미를 지웠습니다.\n다시 쓰려면 exe 를 받아 실행하면 됩니다.", "닫기", showCancel: false))
                done.ShowDialog(this);
            Close();
        }

        // ---------- 창 그리기 / 끌기 ----------

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Theme.Smooth(g);
            var r = ClientRectangle;
            using (var b = new LinearGradientBrush(r, Theme.BgTop, Theme.BgBottom, LinearGradientMode.Vertical))
                g.FillRectangle(b, r);
            // 은은한 돌 질감 대신 가로 줄무늬
            using (var p = new Pen(Color.FromArgb(10, 255, 220, 160)))
                for (int y = titleBar.Bottom; y < r.Bottom; y += Theme.S(6)) g.DrawLine(p, 0, y, r.Width, y);

            // 제목 띠
            var tb = new Rectangle(Theme.S(10), Theme.S(10), r.Width - Theme.S(20), titleBar.Height - Theme.S(14));
            using (var b = new LinearGradientBrush(tb, Color.FromArgb(70, 50, 24), Color.FromArgb(28, 20, 10), LinearGradientMode.Vertical))
            using (var path = Theme.RoundRect(tb, Theme.S(4)))
                g.FillPath(b, path);
            using (var p = new Pen(Theme.GoldDark, Theme.S(1)))
                g.DrawLine(p, tb.Left + Theme.S(10), tb.Bottom, tb.Right - Theme.S(10), tb.Bottom);
            Theme.ShadowText(g, "애드온 도우미", Theme.TitleFont, Theme.Gold, tb,
                new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center });
            using (var b = new SolidBrush(Theme.TextDim))
                g.DrawString("v" + Core.AppVersion, Theme.SmallFont, b, tb.Left + Theme.S(12), tb.Top + (tb.Height - Theme.SmallFont.Height) / 2f);

            if (Tag is Rectangle listArea) Theme.InsetPanel(g, listArea);

            Theme.GoldFrame(g, r, Theme.S(8));
            Theme.CornerGems(g, r);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button == MouseButtons.Left && titleBar.Contains(e.Location))
            {
                NativeMethods.ReleaseCapture();
                NativeMethods.SendMessage(Handle, 0xA1, (IntPtr)2, IntPtr.Zero); // WM_NCLBUTTONDOWN, HTCAPTION
            }
        }

        protected override CreateParams CreateParams
        {
            get
            {
                var cp = base.CreateParams;
                cp.ClassStyle |= 0x20000; // CS_DROPSHADOW: 테두리 없는 창에도 그림자
                cp.Style |= 0x20000;      // WS_MINIMIZEBOX: 작업 표시줄 클릭으로 최소화
                return cp;
            }
        }
    }

    /// <summary>와우식 빨간 원형 닫기 버튼</summary>
    public class PaintedClose : PaintedControl
    {
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Theme.Smooth(g);
            var r = new Rectangle(1, 1, Width - 3, Height - 3);
            using (var b = new LinearGradientBrush(r, Hover ? Theme.BtnHoverTop : Theme.BtnTop, Theme.BtnBottom, LinearGradientMode.Vertical))
                g.FillEllipse(b, r);
            using (var p = new Pen(Theme.GoldMid, Theme.S(2))) g.DrawEllipse(p, r);
            int i = Width / 3;
            using (var p = new Pen(Theme.Gold, Theme.S(2)) { StartCap = LineCap.Round, EndCap = LineCap.Round })
            {
                g.DrawLine(p, i, i, Width - i - 1, Height - i - 1);
                g.DrawLine(p, Width - i - 1, i, i, Height - i - 1);
            }
        }
    }

    static class NativeMethods
    {
        [System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool ReleaseCapture();
        [System.Runtime.InteropServices.DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
    }
}
