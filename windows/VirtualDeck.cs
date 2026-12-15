// VirtualDeck - 画面に浮かぶ Stream Deck 風ボタン板
// ビルド: build.ps1 を実行（.NET Framework 付属の csc.exe を使うので追加インストール不要）
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;


static class Native
{
    public const uint INPUT_KEYBOARD = 1;
    public const uint KEYEVENTF_EXTENDEDKEY = 0x1;
    public const uint KEYEVENTF_KEYUP = 0x2;
    public const uint KEYEVENTF_UNICODE = 0x4;

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT { public uint type; public InputUnion u; }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);
    [DllImport("user32.dll")]
    public static extern short VkKeyScan(char ch);

    public static INPUT Key(ushort vk, ushort scan, uint flags)
    {
        INPUT i = new INPUT();
        i.type = INPUT_KEYBOARD;
        i.u.ki.wVk = vk;
        i.u.ki.wScan = scan;
        i.u.ki.dwFlags = flags;
        return i;
    }

    public static void Send(List<INPUT> list)
    {
        if (list.Count == 0) return;
        SendInput((uint)list.Count, list.ToArray(), Marshal.SizeOf(typeof(INPUT)));
    }
}

static class Keys2
{
    static bool IsExtended(ushort vk)
    {
        return (vk >= 0x21 && vk <= 0x28) || vk == 0x2D || vk == 0x2E || vk == 0x5B || (vk >= 0xAD && vk <= 0xB3);
    }

    static ushort Vk(string k)
    {
        k = k.Trim().ToLowerInvariant();
        switch (k)
        {
            case "ctrl": case "control": return 0x11;
            case "shift": return 0x10;
            case "alt": return 0x12;
            case "win": return 0x5B;
            case "enter": case "return": return 0x0D;
            case "esc": case "escape": return 0x1B;
            case "tab": return 0x09;
            case "space": return 0x20;
            case "backspace": case "bs": return 0x08;
            case "delete": case "del": return 0x2E;
            case "insert": case "ins": return 0x2D;
            case "home": return 0x24;
            case "end": return 0x23;
            case "pageup": case "pgup": return 0x21;
            case "pagedown": case "pgdn": return 0x22;
            case "up": return 0x26;
            case "down": return 0x28;
            case "left": return 0x25;
            case "right": return 0x27;
            case "printscreen": case "prtsc": return 0x2C;
            case "mute": case "volume_mute": return 0xAD;
            case "voldown": case "volume_down": return 0xAE;
            case "volup": case "volume_up": return 0xAF;
            case "next": return 0xB0;
            case "prev": return 0xB1;
            case "stop": return 0xB2;
            case "play": case "playpause": return 0xB3;
        }
        if (k.Length == 1)
        {
            char c = k[0];
            if (c >= 'a' && c <= 'z') return (ushort)(c - 32);
            if (c >= '0' && c <= '9') return (ushort)c;
            short r = Native.VkKeyScan(c);
            if (r != -1) return (ushort)(r & 0xff);
        }
        if (k.Length >= 2 && k[0] == 'f')
        {
            int n;
            if (int.TryParse(k.Substring(1), out n) && n >= 1 && n <= 24) return (ushort)(0x6F + n);
        }
        throw new Exception("不明なキー名: " + k);
    }

    // "ctrl+shift+s" や "ctrl+c ctrl+v"（空白区切りで連続入力）
    public static void SendCombos(string spec)
    {
        string[] combos = spec.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string combo in combos)
        {
            string[] parts = combo.Split('+');
            List<ushort> vks = new List<ushort>();
            foreach (string p in parts) vks.Add(Vk(p));
            List<Native.INPUT> list = new List<Native.INPUT>();
            foreach (ushort vk in vks)
                list.Add(Native.Key(vk, 0, IsExtended(vk) ? Native.KEYEVENTF_EXTENDEDKEY : 0));
            for (int i = vks.Count - 1; i >= 0; i--)
                list.Add(Native.Key(vks[i], 0, Native.KEYEVENTF_KEYUP | (IsExtended(vks[i]) ? Native.KEYEVENTF_EXTENDEDKEY : 0)));
            Native.Send(list);
            Thread.Sleep(40);
        }
    }

    // 日本語もそのまま入力できるよう Unicode で送る
    public static void SendText(string text)
    {
        List<Native.INPUT> list = new List<Native.INPUT>();
        foreach (char c in text)
        {
            if (c == '\r') continue;
            if (c == '\n')
            {
                list.Add(Native.Key(0x0D, 0, 0));
                list.Add(Native.Key(0x0D, 0, Native.KEYEVENTF_KEYUP));
                continue;
            }
            list.Add(Native.Key(0, c, Native.KEYEVENTF_UNICODE));
            list.Add(Native.Key(0, c, Native.KEYEVENTF_UNICODE | Native.KEYEVENTF_KEYUP));
        }
        Native.Send(list);
    }
}

// クリックしてもフォーカスを奪わないボタン
class DeckButton : Button
{
    public DeckButton()
    {
        SetStyle(ControlStyles.Selectable, false);
        FlatStyle = FlatStyle.Flat;
        FlatAppearance.BorderSize = 0;
        ForeColor = Color.White;
        Cursor = Cursors.Hand;
    }
    protected override bool ShowFocusCues { get { return false; } }
}

// 画像・アニメGIFを描けるボタン（自前で描画）
class TileButton : DeckButton
{
    Image img;
    string style = "";   // "" = 小さく, "full" = 全面+文字帯, "image" = 画像ボタン（文字は重ねる）
    string textPos = "";
    Font boldFont;

    public string TextPos
    {
        get { return textPos; }
        set { textPos = value ?? ""; Invalidate(); }
    }

    // 画像の上でも読めるよう、縁取りした文字を描く
    void DrawOutlinedText(Graphics g, string text, Rectangle rect, TextFormatFlags tf)
    {
        if (boldFont == null) boldFont = new Font(Font, FontStyle.Bold);
        Color outline = ForeColor.GetBrightness() > 0.45f ? Color.FromArgb(10, 10, 10) : Color.White;
        for (int dx = -1; dx <= 1; dx++)
            for (int dy = -1; dy <= 1; dy++)
                if (dx != 0 || dy != 0)
                {
                    Rectangle o = rect;
                    o.Offset(dx, dy);
                    TextRenderer.DrawText(g, text, boldFont, o, outline, tf);
                }
        TextRenderer.DrawText(g, text, boldFont, rect, ForeColor, tf);
    }
    bool hover, down;
    Color baseColor = DeckItem.DefaultBack;
    readonly EventHandler frameHandler;

    public TileButton()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
        frameHandler = OnFrame;
    }

    public Color Base
    {
        get { return baseColor; }
        set { baseColor = value; Invalidate(); }
    }

    public void SetTile(Image image, string iconStyle)
    {
        StopAnim();
        img = image;
        style = iconStyle ?? "";
        if (img != null && ImageAnimator.CanAnimate(img)) ImageAnimator.Animate(img, frameHandler);
        Invalidate();
    }

    void OnFrame(object s, EventArgs e)
    {
        try
        {
            if (IsHandleCreated && !IsDisposed) BeginInvoke((MethodInvoker)delegate { Invalidate(); });
        }
        catch { }
    }

    void StopAnim()
    {
        if (img == null) return;
        if (ImageAnimator.CanAnimate(img)) ImageAnimator.StopAnimate(img, frameHandler);
        img.Dispose();
        img = null;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) { StopAnim(); if (boldFont != null) boldFont.Dispose(); }
        base.Dispose(disposing);
    }

    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
    protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.HighQuality;
        Rectangle r = ClientRectangle;
        Color bg = down ? ControlPaint.Light(baseColor, 0.8f) : hover ? ControlPaint.Light(baseColor, 0.25f) : baseColor;
        using (SolidBrush b = new SolidBrush(bg)) g.FillRectangle(b, r);

        string text = Text ?? "";
        bool hasText = text.Trim().Length > 0;
        TextFormatFlags tf = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.WordBreak;

        if (img == null)
        {
            TextRenderer.DrawText(g, text, Font, Rectangle.Inflate(r, -3, -3), ForeColor, tf);
            return;
        }

        ImageAnimator.UpdateFrames(img);
        if (style == "image")
        {
            // 画像そのものがボタン：隙間なく覆う（縦横比は保ち、はみ出しは切る）。文字は画像に重ねる
            float sc = Math.Max(r.Width / (float)img.Width, r.Height / (float)img.Height);
            float w = img.Width * sc, h = img.Height * sc;
            g.DrawImage(img, (r.Width - w) / 2f, (r.Height - h) / 2f, w, h);
            if (hover || down)
                using (SolidBrush ov = new SolidBrush(down ? Color.FromArgb(90, 0, 0, 0) : Color.FromArgb(40, 255, 255, 255))) g.FillRectangle(ov, r);
            if (hasText && textPos != "none")
            {
                TextFormatFlags pos = textPos == "top" ? TextFormatFlags.Top : textPos == "center" ? TextFormatFlags.VerticalCenter : TextFormatFlags.Bottom;
                DrawOutlinedText(g, text, Rectangle.Inflate(r, -4, -4),
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.WordBreak | pos);
            }
            return;
        }
        if (style == "full")
        {
            // ボタン全体を覆うように拡大（はみ出しは切る）
            float sc = Math.Max(r.Width / (float)img.Width, r.Height / (float)img.Height);
            float w = img.Width * sc, h = img.Height * sc;
            g.DrawImage(img, (r.Width - w) / 2f, (r.Height - h) / 2f, w, h);
            if (hover || down)
                using (SolidBrush ov = new SolidBrush(Color.FromArgb(down ? 90 : 45, 255, 255, 255))) g.FillRectangle(ov, r);
            if (hasText)
            {
                Size ts = TextRenderer.MeasureText(g, text, Font, new Size(r.Width - 4, r.Height), tf);
                int bandH = Math.Min(r.Height, ts.Height + 6);
                Rectangle band = new Rectangle(0, r.Height - bandH, r.Width, bandH);
                using (SolidBrush sb = new SolidBrush(Color.FromArgb(160, 0, 0, 0))) g.FillRectangle(sb, band);
                TextRenderer.DrawText(g, text, Font, band, ForeColor, tf);
            }
        }
        else
        {
            int box = hasText ? (int)(r.Height * 0.42) : (int)(r.Height * 0.66);
            float sc = Math.Min(box / (float)img.Width, box / (float)img.Height);
            float w = img.Width * sc, h = img.Height * sc;
            float top = hasText ? r.Height * 0.12f : (r.Height - h) / 2f;
            g.DrawImage(img, (r.Width - w) / 2f, top, w, h);
            if (hasText)
            {
                int ty = (int)(top + h) + 2;
                TextRenderer.DrawText(g, text, Font, new Rectangle(2, ty, r.Width - 4, r.Height - ty - 3), ForeColor, tf);
            }
        }
    }
}

class DeckForm : Form
{
    const int WS_EX_TOOLWINDOW = 0x80;
    const int WS_EX_NOACTIVATE = 0x08000000;
    const int WM_MOUSEACTIVATE = 0x21;
    const int MA_NOACTIVATE = 3;
    const int HeaderH = 24;
    const int Gap = 6;

    readonly string dir;
    readonly string configPath;
    readonly string posPath;

    DeckConfig cfg = new DeckConfig();
    SettingsForm settings;
    bool collapsed = false;

    // ---- ドロップダウンモード（画面上端の中央から降りてくる） ----
    enum DropState { Off, Hidden, Showing, Shown, Hiding }
    DropState drop = DropState.Off;
    System.Windows.Forms.Timer pollTimer, animTimer;
    Stopwatch animClock = new Stopwatch();
    int animFrom, animTo;
    Rectangle dropScreen;
    int dwellMs, outsideMs;
    bool menuOpen;
    const int PollMs = 20, AnimMs = 170;
    // ゆすり検知: 上端で左右に向きを変えた時刻の記録
    List<long> shakeTurns = new List<long>();
    int shakeLastX = int.MinValue, shakeDir;
    Stopwatch shakeClock = Stopwatch.StartNew();

    Panel header;
    Panel body;
    Label title;
    ToolTip tip = new ToolTip();
    NotifyIcon tray;
    FileSystemWatcher watcher;
    System.Windows.Forms.Timer reloadTimer;
    Point dragStart;
    bool dragging;

    static readonly Color BgColor = Color.FromArgb(24, 26, 31);
    static readonly Color HeaderColor = Color.FromArgb(36, 39, 46);

    protected override CreateParams CreateParams
    {
        get
        {
            CreateParams cp = base.CreateParams;
            cp.ExStyle |= WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE;
            return cp;
        }
    }
    protected override bool ShowWithoutActivation { get { return true; } }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == WM_MOUSEACTIVATE) { m.Result = (IntPtr)MA_NOACTIVATE; return; }
        base.WndProc(ref m);
    }

    public DeckForm()
    {
        dir = Path.GetDirectoryName(Application.ExecutablePath);
        configPath = Path.Combine(dir, "deck.json");
        posPath = Path.Combine(dir, "deck.pos");

        Text = "VirtualDeck";
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false;
        TopMost = true;
        BackColor = BgColor;
        Font = new Font("Yu Gothic UI", 9f);
        Padding = new Padding(1);

        BuildHeader();
        body = new Panel();
        body.BackColor = BgColor;
        Controls.Add(body);

        BuildMenus();
        EnsureConfig();
        LoadConfig();
        RestorePosition();
        WatchConfig();
        ApplyDropMode();
    }

    protected override void OnShown(EventArgs e)
    {
        base.OnShown(e);
        if (drop != DropState.Off) Hide();
    }

    bool InDropMode { get { return drop != DropState.Off; } }

    // 設定に合わせてドロップダウンモードを切り替える
    void ApplyDropMode()
    {
        if (pollTimer == null)
        {
            pollTimer = new System.Windows.Forms.Timer();
            pollTimer.Interval = PollMs;
            pollTimer.Tick += delegate { DropPoll(); };
            animTimer = new System.Windows.Forms.Timer();
            animTimer.Interval = 10;
            animTimer.Tick += delegate { DropAnimate(); };
        }
        if (cfg.Dropdown && drop == DropState.Off)
        {
            SavePosition();
            collapsed = false;
            body.Visible = true;
            ClientSize = new Size(body.Width + 2, HeaderH + 2 + body.Height);
            drop = DropState.Hidden;
            Location = new Point(Location.X, -10000);
            if (IsHandleCreated) Hide();
            pollTimer.Start();
        }
        else if (!cfg.Dropdown && drop != DropState.Off)
        {
            pollTimer.Stop();
            animTimer.Stop();
            drop = DropState.Off;
            Opacity = cfg.Opacity;
            RestorePosition();
            Show();
        }
        else if (drop == DropState.Shown)
        {
            Location = new Point(DropX(), dropScreen.Top); // ボタン数が変わったら中央に置き直す
        }
    }

    int DropX()
    {
        if (cfg.DropPosition == "left") return dropScreen.Left;
        if (cfg.DropPosition == "right") return dropScreen.Right - Width;
        return dropScreen.Left + (dropScreen.Width - Width) / 2;
    }

    // 上端のうち反応する範囲（左右どちらか寄せのときはその端から、中央なら真ん中）
    bool InHotZone(Point c, Rectangle s)
    {
        // 留まる: 上端ぴったり / ゆする: 左右に動かすと少し下にずれやすいので上端から16pxまで
        int band = cfg.DropTrigger == "shake" ? 16 : 2;
        if (c.Y > s.Top + band) return false;
        int span = Math.Max(Width, 320);
        if (cfg.DropPosition == "left") return c.X < s.Left + span;
        if (cfg.DropPosition == "right") return c.X >= s.Right - span;
        return Math.Abs(c.X - (s.Left + s.Width / 2)) <= span / 2;
    }

    void ResetTrigger()
    {
        dwellMs = 0;
        shakeTurns.Clear();
        shakeLastX = int.MinValue;
        shakeDir = 0;
    }

    // 上端で左右に3回以上、短い間に向きを変えたら「ゆすった」とみなす
    bool DetectShake(int x)
    {
        long now = shakeClock.ElapsedMilliseconds;
        if (shakeLastX == int.MinValue) { shakeLastX = x; return false; }
        int dx = x - shakeLastX;
        if (Math.Abs(dx) < 6) return false; // 細かい手ぶれは無視
        int dir = Math.Sign(dx);
        if (shakeDir != 0 && dir != shakeDir) shakeTurns.Add(now);
        shakeDir = dir;
        shakeLastX = x;
        shakeTurns.RemoveAll(delegate (long t) { return now - t > 700; });
        return shakeTurns.Count >= 3;
    }

    void DropPoll()
    {
        Point c = Cursor.Position;
        if (drop == DropState.Hidden)
        {
            Rectangle s = Screen.FromPoint(c).Bounds;
            if (!InHotZone(c, s)) { ResetTrigger(); return; }
            if (cfg.DropTrigger == "shake")
            {
                if (DetectShake(c.X)) { ResetTrigger(); SlideIn(s, 0); }
                return;
            }
            dwellMs += PollMs;
            if (dwellMs >= cfg.DropDelay) { ResetTrigger(); SlideIn(s, 0); } // 少し留まったら出す（通りすがりで出ないように）
        }
        else if (drop == DropState.Shown)
        {
            Rectangle r = Bounds;
            r.Inflate(28, 28);
            if (menuOpen || r.Contains(c)) { if (outsideMs > 0) outsideMs = 0; return; }
            outsideMs += PollMs;
            if (outsideMs >= cfg.HideDelay) SlideOut();
        }
    }

    // grace: 出した直後にカーソルが外にあっても引っ込めない時間（トレイから出したとき用）
    void SlideIn(Rectangle screen, int grace)
    {
        dwellMs = 0;
        outsideMs = -grace;
        dropScreen = screen;
        animFrom = screen.Top - Height;
        animTo = screen.Top;
        Location = new Point(DropX(), animFrom);
        Opacity = 0;
        Show();
        drop = DropState.Showing;
        animClock.Restart();
        animTimer.Start();
    }

    void SlideOut()
    {
        animFrom = Top;
        animTo = dropScreen.Top - Height;
        drop = DropState.Hiding;
        animClock.Restart();
        animTimer.Start();
    }

    void DropAnimate()
    {
        double t = Math.Min(1.0, animClock.ElapsedMilliseconds / (double)AnimMs);
        double ease = 1 - Math.Pow(1 - t, 3); // ease-out
        bool showing = drop == DropState.Showing;
        Top = (int)Math.Round(animFrom + (animTo - animFrom) * ease);
        // 1.0 ちょうどにすると半透明処理が切り替わってちらつくので、わずかに下げる
        Opacity = Math.Min(cfg.Opacity, 0.995) * (showing ? ease : 1 - ease);
        if (t < 1.0) return;
        animTimer.Stop();
        if (showing) drop = DropState.Shown;
        else { drop = DropState.Hidden; Hide(); }
    }

    void BuildHeader()
    {
        header = new Panel();
        header.BackColor = HeaderColor;
        header.Height = HeaderH;
        header.Dock = DockStyle.Top;
        Controls.Add(header);

        title = new Label();
        title.Text = "  ⠿ VirtualDeck";
        title.ForeColor = Color.FromArgb(150, 156, 170);
        title.AutoSize = false;
        title.Dock = DockStyle.Fill;
        title.TextAlign = ContentAlignment.MiddleLeft;
        title.Cursor = Cursors.SizeAll;
        header.Controls.Add(title);

        AddHeaderButton("⚙", "設定", delegate { OpenSettings(); });
        AddHeaderButton("—", "折りたたみ", delegate { ToggleCollapse(); });
        AddHeaderButton("✕", "閉じる", delegate { Close(); });

        foreach (Control c in new Control[] { header, title })
        {
            c.MouseDown += OnDragDown;
            c.MouseMove += OnDragMove;
            c.MouseUp += OnDragUp;
            c.DoubleClick += delegate { ToggleCollapse(); };
        }
    }

    void AddHeaderButton(string text, string tooltip, EventHandler onClick)
    {
        DeckButton b = new DeckButton();
        b.Text = text;
        b.Width = 26;
        b.Dock = DockStyle.Right;
        b.BackColor = HeaderColor;
        b.ForeColor = Color.FromArgb(170, 176, 190);
        b.FlatAppearance.MouseOverBackColor = Color.FromArgb(60, 64, 74);
        b.Font = new Font("Segoe UI Symbol", 8.5f);
        b.Click += onClick;
        tip.SetToolTip(b, tooltip);
        header.Controls.Add(b);
    }

    void BuildMenus()
    {
        ContextMenuStrip menu = new ContextMenuStrip();
        menu.Items.Add("設定…", null, delegate { OpenSettings(); });
        menu.Items.Add("deck.json を直接編集", null, delegate { EditConfig(); });
        menu.Items.Add("設定を再読み込み", null, delegate { LoadConfig(); });
        menu.Items.Add("折りたたみ / 展開", null, delegate { ToggleCollapse(); });
        menu.Items.Add("フォルダを開く", null, delegate { Process.Start("explorer.exe", "\"" + dir + "\""); });
        menu.Items.Add(new ToolStripSeparator());
        ToolStripMenuItem auto = new ToolStripMenuItem("Windows 起動時に自動で起動");
        auto.Click += delegate
        {
            try { Startup.Set(!Startup.IsEnabled()); }
            catch (Exception ex) { MessageBox.Show("自動起動の設定を変更できませんでした:\n" + ex.Message, "VirtualDeck"); }
        };
        menu.Opening += delegate { auto.Checked = Startup.IsEnabled(); };
        menu.Items.Add(auto);
        ToolStripMenuItem dropItem = new ToolStripMenuItem("画面の上から出す（ドロップダウン）");
        dropItem.Click += delegate
        {
            cfg.Dropdown = !cfg.Dropdown;
            try { ConfigIO.Save(configPath, cfg); } catch (Exception ex) { MessageBox.Show(ex.Message, "VirtualDeck"); }
            ApplyDropMode();
        };
        menu.Opening += delegate { dropItem.Checked = cfg.Dropdown; };
        menu.Items.Add(dropItem);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("終了", null, delegate { Close(); });
        ContextMenuStrip = menu;
        menu.Opened += delegate { menuOpen = true; };
        menu.Closed += delegate { menuOpen = false; };

        Icon appIcon = AppIcon();
        if (appIcon != null) Icon = appIcon;
        tray = new NotifyIcon();
        tray.Icon = appIcon ?? SystemIcons.Application;
        tray.Text = "VirtualDeck";
        tray.ContextMenuStrip = menu;
        tray.Visible = true;
        tray.DoubleClick += delegate
        {
            if (!InDropMode) { Visible = !Visible; return; }
            if (drop == DropState.Hidden) SlideIn(Screen.FromPoint(Cursor.Position).Bounds, 2500);
            else if (drop == DropState.Shown) SlideOut();
        };
    }

    // exe に埋め込んだアイコン（build.ps1 の /win32icon）
    public static Icon AppIcon()
    {
        try { return Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { return null; }
    }

    void WatchConfig()
    {
        reloadTimer = new System.Windows.Forms.Timer();
        reloadTimer.Interval = 300;
        reloadTimer.Tick += delegate { reloadTimer.Stop(); LoadConfig(); };

        watcher = new FileSystemWatcher(dir, "deck.json");
        watcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size | NotifyFilters.FileName;
        watcher.SynchronizingObject = this;
        FileSystemEventHandler h = delegate { reloadTimer.Stop(); reloadTimer.Start(); };
        watcher.Changed += h;
        watcher.Created += h;
        watcher.Renamed += delegate { reloadTimer.Stop(); reloadTimer.Start(); };
        watcher.EnableRaisingEvents = true;
    }

    // ---- 設定の読み込み ----
    // deck.json が無ければ作る（旧 deck.txt があればそこから移行）
    void EnsureConfig()
    {
        if (File.Exists(configPath)) return;
        string legacy = Path.Combine(dir, "deck.txt");
        try
        {
            if (File.Exists(legacy))
            {
                ConfigIO.Save(configPath, ConfigIO.ParseLegacy(File.ReadAllLines(legacy, Encoding.UTF8)));
                string bak = legacy + ".bak";
                if (File.Exists(bak)) File.Delete(bak);
                File.Move(legacy, bak);
            }
            else ConfigIO.Save(configPath, ConfigIO.Default());
        }
        catch (Exception ex)
        {
            MessageBox.Show("deck.json を作れませんでした:\n" + ex.Message, "VirtualDeck");
        }
    }

    int loadRetries;

    void LoadConfig()
    {
        try
        {
            cfg = ConfigIO.Load(configPath);
            loadRetries = 0;
        }
        catch (IOException)
        {
            // 保存の途中で読めないことがあるので少し待って再試行
            if (++loadRetries < 10) reloadTimer.Start();
            return;
        }
        catch (Exception ex)
        {
            tray.ShowBalloonTip(5000, "deck.json の書式エラー", ex.Message + "\n（前の状態のまま表示しています）", ToolTipIcon.Warning);
            return;
        }
        // 無効にしたボタンは表示しない
        BuildButtons(cfg.Items.FindAll(delegate (DeckItem x) { return !x.Disabled; }));
        if (pollTimer != null) ApplyDropMode();
    }

    void BuildButtons(List<DeckItem> items)
    {
        int columns = cfg.Columns, size = cfg.Size;
        body.SuspendLayout();
        foreach (Control c in body.Controls) c.Dispose();
        body.Controls.Clear();

        int cols = Math.Max(1, Math.Min(columns, Math.Max(1, items.Count)));
        int rows = Math.Max(1, (items.Count + cols - 1) / cols);
        for (int i = 0; i < items.Count; i++)
        {
            DeckItem it = items[i];
            TileButton b = new TileButton();
            b.Text = it.Label;
            b.Base = it.Back;
            b.ForeColor = it.Fore;
            b.TextPos = it.TextPos;
            b.SetBounds(Gap + (i % cols) * (size + Gap), Gap + (i / cols) * (size + Gap), size, size);
            b.SetTile(DeckUtil.LoadIcon(it), it.IconStyle);
            tip.SetToolTip(b, it.Type + ": " + it.Target + (it.Args.Length > 0 ? " " + it.Args : ""));
            DeckItem captured = it;
            b.Click += delegate { Execute(captured, b); };
            body.Controls.Add(b);
        }
        body.ResumeLayout();

        int w = Gap + cols * (size + Gap);
        int h = Gap + rows * (size + Gap);
        body.SetBounds(1, 1 + HeaderH, w, h);
        if (!InDropMode) Opacity = cfg.Opacity;
        ApplySize();
    }

    void ApplySize()
    {
        if (InDropMode)
        {
            body.Visible = true;
            ClientSize = new Size(body.Width + 2, HeaderH + 2 + body.Height);
            return;
        }
        body.Visible = !collapsed;
        Rectangle old = Bounds;
        Rectangle wa = Screen.FromRectangle(old).WorkingArea;
        // 画面の下半分にあるときは下端を固定して上に向かって伸び縮みする
        bool anchorBottom = (old.Top + old.Height / 2) > (wa.Top + wa.Height / 2);
        ClientSize = new Size(body.Width + 2, HeaderH + 2 + (collapsed ? 0 : body.Height));
        Location = ClampToScreen(new Point(old.Left, anchorBottom ? old.Bottom - Height : old.Top));
    }

    // ウィンドウ全体が画面（タスクバーを除く）に収まる位置に寄せる
    Point ClampToScreen(Point p)
    {
        Rectangle wa = Screen.FromRectangle(new Rectangle(p, Size)).WorkingArea;
        int x = Math.Max(wa.Left, Math.Min(p.X, wa.Right - Width));
        int y = Math.Max(wa.Top, Math.Min(p.Y, wa.Bottom - Height));
        return new Point(x, y);
    }

    void ToggleCollapse()
    {
        if (InDropMode) return;
        collapsed = !collapsed;
        ApplySize();
    }

    // ---- 実行 ----
    static string Expand(string s) { return DeckUtil.Expand(s); }

    void Execute(DeckItem it, TileButton b)
    {
        try
        {
            switch (it.Type)
            {
                case "run":
                case "url":
                case "folder":
                    {
                        ProcessStartInfo psi = new ProcessStartInfo(Expand(it.Target), Expand(it.Args));
                        psi.UseShellExecute = true;
                        Process.Start(psi);
                        break;
                    }
                case "cmd":
                    {
                        ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", "/c " + Expand(it.Target) + (it.Args.Length > 0 ? " " + it.Args : ""));
                        psi.UseShellExecute = false;
                        psi.CreateNoWindow = true;
                        Process.Start(psi);
                        break;
                    }
                case "keys":
                    Keys2.SendCombos(it.Target);
                    break;
                case "text":
                    Keys2.SendText(it.Target);
                    break;
                case "gather":
                    {
                        int failed;
                        int moved = WindowGather.Run(it.Target, out failed);
                        if (failed > 0)
                            tray.ShowBalloonTip(4000, "VirtualDeck", moved + " 個移動しました。" + failed +
                                " 個は移動できませんでした（管理者権限で動いているウィンドウなど）", ToolTipIcon.Info);
                        break;
                    }
                default:
                    throw new Exception("不明な種類: " + it.Type + "（run / url / folder / cmd / keys / text / gather）");
            }
        }
        catch (Exception ex)
        {
            Color old = b.Base;
            b.Base = Color.FromArgb(170, 50, 50);
            tray.ShowBalloonTip(4000, "VirtualDeck: " + it.Label.Replace("\n", " "), ex.Message, ToolTipIcon.Error);
            System.Windows.Forms.Timer t = new System.Windows.Forms.Timer();
            t.Interval = 800;
            t.Tick += delegate { t.Stop(); t.Dispose(); if (!b.IsDisposed) b.Base = old; };
            t.Start();
        }
    }

    void EditConfig()
    {
        Process.Start("notepad.exe", "\"" + configPath + "\"");
    }

    public void OpenSettings()
    {
        if (settings != null && !settings.IsDisposed)
        {
            settings.Activate();
            return;
        }
        DeckConfig current;
        try { current = ConfigIO.Load(configPath); }
        catch (Exception ex)
        {
            if (MessageBox.Show("deck.json を読み込めません:\n" + ex.Message + "\n\nメモ帳で開いて直しますか？", "VirtualDeck",
                MessageBoxButtons.YesNo, MessageBoxIcon.Warning) == DialogResult.Yes) EditConfig();
            return;
        }
        settings = new SettingsForm(configPath, current, delegate { LoadConfig(); });
        settings.Show();
        settings.Activate();
    }

    // ---- ドラッグ移動・位置の保存 ----
    void OnDragDown(object s, MouseEventArgs e)
    {
        if (e.Button != MouseButtons.Left || InDropMode) return;
        dragging = true;
        dragStart = Cursor.Position;
    }

    void OnDragMove(object s, MouseEventArgs e)
    {
        if (!dragging) return;
        Point p = Cursor.Position;
        Location = new Point(Location.X + p.X - dragStart.X, Location.Y + p.Y - dragStart.Y);
        dragStart = p;
    }

    void OnDragUp(object s, MouseEventArgs e)
    {
        if (!dragging) return;
        dragging = false;
        Location = ClampToScreen(Location);
        SavePosition();
    }

    void SavePosition()
    {
        if (InDropMode) return; // 通常モードの位置を残しておく
        try { File.WriteAllText(posPath, Location.X + "," + Location.Y + "," + (collapsed ? 1 : 0)); } catch { }
    }

    void RestorePosition()
    {
        Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Point p = new Point(wa.Right - Width - 20, wa.Top + 80);
        try
        {
            if (File.Exists(posPath))
            {
                string[] v = File.ReadAllText(posPath).Split(',');
                Point saved = new Point(int.Parse(v[0]), int.Parse(v[1]));
                foreach (Screen sc in Screen.AllScreens)
                    if (sc.WorkingArea.Contains(new Point(saved.X + 20, saved.Y + 10))) { p = saved; break; }
                if (v.Length > 2 && v[2] == "1") { collapsed = true; body.Visible = false; ClientSize = new Size(body.Width + 2, HeaderH + 2); }
            }
        }
        catch { }
        Location = ClampToScreen(p);
    }

    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        SavePosition();
        tray.Visible = false;
        base.OnFormClosing(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        using (Pen pen = new Pen(Color.FromArgb(70, 75, 88)))
            e.Graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
    }

}

// 開いているウィンドウを1つのモニターに集める
static class WindowGather
{
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)]
    struct WINDOWPLACEMENT { public int length, flags, showCmd; public POINT ptMin, ptMax; public RECT rcNormal; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct MONITORINFOEX
    {
        public int cbSize; public RECT rcMonitor, rcWork; public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string szDevice;
    }
    delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    delegate bool EnumMonitorsProc(IntPtr hMon, IntPtr hdc, IntPtr rect, IntPtr l);

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc f, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr clip, EnumMonitorsProc f, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr hMon, ref MONITORINFOEX mi);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int index);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder sb, int max);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT wp);
    [DllImport("user32.dll")] static extern bool SetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT wp);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hgt, uint flags);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int val, int size);

    class Mon { public IntPtr Handle; public Rectangle Work; public bool Primary; public string Device; }

    static readonly string[] SkipClasses = { "Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd" };

    // target: 空 / "primary" = メインモニター、数字 = 設定画面のディスプレイ番号
    // 戻り値: 移動できた数。failed には移動できなかった数（管理者権限のウィンドウなど）
    public static int Run(string target, out int failed)
    {
        failed = 0;
        IntPtr oldCtx = IntPtr.Zero;
        bool ctxSet = false;
        try
        {
            // 異なる拡大率のモニターでも正しい座標で扱えるよう、この処理の間だけ Per-Monitor DPI 対応にする
            try { oldCtx = SetThreadDpiAwarenessContext(new IntPtr(-4)); ctxSet = oldCtx != IntPtr.Zero; } catch (EntryPointNotFoundException) { }
            return Gather(target, ref failed);
        }
        finally
        {
            if (ctxSet) SetThreadDpiAwarenessContext(oldCtx);
        }
    }

    static List<Mon> Monitors()
    {
        List<Mon> list = new List<Mon>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate (IntPtr hMon, IntPtr hdc, IntPtr r, IntPtr l)
        {
            MONITORINFOEX mi = new MONITORINFOEX();
            mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
            if (GetMonitorInfo(hMon, ref mi))
            {
                Mon m = new Mon();
                m.Handle = hMon;
                m.Work = Rectangle.FromLTRB(mi.rcWork.Left, mi.rcWork.Top, mi.rcWork.Right, mi.rcWork.Bottom);
                m.Primary = (mi.dwFlags & 1) != 0;
                m.Device = mi.szDevice ?? "";
                list.Add(m);
            }
            return true;
        }, IntPtr.Zero);
        return list;
    }

    static Mon PickTarget(List<Mon> mons, string target)
    {
        string t = (target ?? "").Trim().ToLowerInvariant();
        int n;
        if (int.TryParse(t, out n) && n >= 1)
        {
            foreach (Mon m in mons)
                if (m.Device.EndsWith("DISPLAY" + n, StringComparison.OrdinalIgnoreCase)) return m;
            if (n <= mons.Count) return mons[n - 1];
            throw new Exception("モニター " + n + " が見つかりません（接続数: " + mons.Count + "）");
        }
        foreach (Mon m in mons) if (m.Primary) return m;
        return mons[0];
    }

    static bool IsCandidate(IntPtr h, uint myPid)
    {
        if (!IsWindowVisible(h)) return false;
        if (GetWindow(h, 4 /*GW_OWNER*/) != IntPtr.Zero) return false;
        if ((GetWindowLong(h, -20 /*GWL_EXSTYLE*/) & 0x80 /*WS_EX_TOOLWINDOW*/) != 0) return false;
        if (GetWindowTextLength(h) == 0) return false;
        int cloaked;
        if (DwmGetWindowAttribute(h, 14 /*DWMWA_CLOAKED*/, out cloaked, 4) == 0 && cloaked != 0) return false;
        uint pid;
        GetWindowThreadProcessId(h, out pid);
        if (pid == myPid) return false;
        StringBuilder sb = new StringBuilder(64);
        GetClassName(h, sb, sb.Capacity);
        return Array.IndexOf(SkipClasses, sb.ToString()) < 0;
    }

    static int Gather(string target, ref int failed)
    {
        List<Mon> mons = Monitors();
        if (mons.Count == 0) return 0;
        Mon dest = PickTarget(mons, target);
        Mon primary = mons.Find(delegate (Mon m) { return m.Primary; }) ?? mons[0];
        uint myPid = (uint)Process.GetCurrentProcess().Id;

        List<IntPtr> windows = new List<IntPtr>();
        EnumWindows(delegate (IntPtr h, IntPtr l) { if (IsCandidate(h, myPid)) windows.Add(h); return true; }, IntPtr.Zero);

        int moved = 0;
        foreach (IntPtr h in windows)
        {
            IntPtr hm = MonitorFromWindow(h, 2 /*NEAREST*/);
            if (hm == dest.Handle) continue;
            Mon src = mons.Find(delegate (Mon m) { return m.Handle == hm; });
            if (src == null) continue;

            WINDOWPLACEMENT wp = new WINDOWPLACEMENT();
            wp.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
            if (!GetWindowPlacement(h, ref wp)) { failed++; continue; }

            // 通常時の位置（ワークスペース座標 = メインモニターの作業領域が原点）をスクリーン座標に
            int ox = primary.Work.Left, oy = primary.Work.Top;
            Rectangle r = Rectangle.FromLTRB(wp.rcNormal.Left + ox, wp.rcNormal.Top + oy, wp.rcNormal.Right + ox, wp.rcNormal.Bottom + oy);
            // 元のモニターでの相対位置を保ったまま移し、はみ出す分は詰める
            int w = Math.Min(r.Width, dest.Work.Width), hh = Math.Min(r.Height, dest.Work.Height);
            int x = dest.Work.Left + (r.Left - src.Work.Left);
            int y = dest.Work.Top + (r.Top - src.Work.Top);
            x = Math.Max(dest.Work.Left, Math.Min(x, dest.Work.Right - w));
            y = Math.Max(dest.Work.Top, Math.Min(y, dest.Work.Bottom - hh));

            bool ok;
            if (IsIconic(h))
            {
                wp.rcNormal = new RECT { Left = x - ox, Top = y - oy, Right = x - ox + w, Bottom = y - oy + hh };
                wp.showCmd = 7; // SW_SHOWMINNOACTIVE: 最小化のまま、戻したときに移動先に出る
                ok = SetWindowPlacement(h, ref wp);
            }
            else if (IsZoomed(h))
            {
                ShowWindow(h, 4 /*SW_SHOWNOACTIVATE: 一度元に戻す*/);
                ok = SetWindowPos(h, IntPtr.Zero, x, y, w, hh, 0x0014 /*NOZORDER|NOACTIVATE*/);
                ShowWindow(h, 3 /*SW_MAXIMIZE*/);
            }
            else
            {
                ok = SetWindowPos(h, IntPtr.Zero, x, y, w, hh, 0x0014 /*NOZORDER|NOACTIVATE*/);
            }
            if (ok && MonitorFromWindow(h, 2) == dest.Handle) moved++; else failed++;
        }
        return moved;
    }
}

// Windows 起動時の自動起動（HKCU の Run キー。管理者権限は不要）
static class Startup
{
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string Name = "VirtualDeck";

    static string Command { get { return "\"" + Application.ExecutablePath + "\""; } }

    public static bool IsEnabled()
    {
        using (Microsoft.Win32.RegistryKey k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(RunKey))
        {
            object v = k == null ? null : k.GetValue(Name);
            return v != null && string.Equals((string)v, Command, StringComparison.OrdinalIgnoreCase);
        }
    }

    public static void Set(bool on)
    {
        using (Microsoft.Win32.RegistryKey k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(RunKey))
        {
            if (on) k.SetValue(Name, Command);
            else if (k.GetValue(Name) != null) k.DeleteValue(Name);
        }
    }
}

static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        bool created;
        using (Mutex m = new Mutex(true, "VirtualDeck_SingleInstance", out created))
        {
            if (!created) return;
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            // 予期しないエラーは error.log に残して、アプリは続行する
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
            Application.ThreadException += delegate (object s, ThreadExceptionEventArgs e)
            {
                try
                {
                    File.AppendAllText(Path.Combine(Path.GetDirectoryName(Application.ExecutablePath), "error.log"),
                        DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "\r\n" + e.Exception + "\r\n\r\n", Encoding.UTF8);
                }
                catch { }
                MessageBox.Show("エラーが発生しました:\n" + e.Exception.Message + "\n\n詳細は error.log に記録しました。", "VirtualDeck",
                    MessageBoxButtons.OK, MessageBoxIcon.Error);
            };
            DeckForm f = new DeckForm();
            if (Array.IndexOf(args, "--settings") >= 0) f.Shown += delegate { f.BeginInvoke((Action)f.OpenSettings); };
            Application.Run(f);
        }
    }
}
