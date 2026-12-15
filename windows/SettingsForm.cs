// 設定画面
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class ItemList : ListBox
{
    public void RefreshAt(int i) { if (i >= 0 && i < Items.Count) RefreshItem(i); }
}

class SettingsForm : Form
{
    static readonly Color Bg = Color.FromArgb(28, 30, 36);
    static readonly Color Field = Color.FromArgb(44, 47, 56);
    static readonly Color Fg = Color.FromArgb(230, 232, 238);
    static readonly Color Dim = Color.FromArgb(150, 156, 170);
    static readonly Color Accent = Color.FromArgb(58, 110, 190);

    static readonly string[] TypeNames =
    {
        "run    … アプリ・ファイルを開く",
        "url    … Webページを開く",
        "folder … フォルダを開く",
        "cmd    … コマンドを裏で実行",
        "keys   … キー操作を送る",
        "text   … 文字を入力する",
        "gather … ウィンドウを1つのモニターに集める"
    };
    static readonly string[] TypeHints =
    {
        "対象: 実行ファイルやファイルのパス（notepad.exe のように名前だけでも可）。\n引数: アプリに渡すオプション（任意）。",
        "対象: 開きたいURL（https://〜）。既定のブラウザで開きます。",
        "対象: フォルダのパス。%USERPROFILE% などの環境変数も使えます。",
        "対象: コマンドプロンプトで実行するコマンド。ウィンドウは出ません。\n例: shutdown /s /t 60",
        "対象: 送るキー。「キー記録」を押してから実際のキーを押すと自動入力されます。\n例: ctrl+c / win+shift+s / ctrl+c ctrl+v（空白で連続）\n特殊: mute volup voldown play next prev stop",
        "対象: 入力したい文字（日本語OK）。改行は Enter が送られます。\n入力欄で改行するには Ctrl+Enter ではなく普通に Enter でOK。",
        "開いているウィンドウを全部1つのモニターに移します（最大化・最小化の状態はそのまま）。\n対象: 空欄ならメインモニター。数字を書くと、Windowsの設定画面のディスプレイ番号のモニターへ集めます。"
    };
    static readonly string[] IconStyles = { "", "full", "image" };
    static readonly string[] TextPositions = { "", "center", "top", "none" };
    static readonly string[] Presets =
    {
        "#3a5a8c", "#2f6b7a", "#2f6b4f", "#6b4f8c", "#8c3a6b", "#a33a3a", "#8c6a2f", "#5a5a5a"
    };

    readonly string configPath;
    readonly Action onSaved;
    DeckConfig cfg;
    bool loading;
    bool recording;
    bool recordFresh;

    ItemList list;
    TextBox txtLabel, txtTarget, txtArgs;
    ComboBox cmbType;
    Button btnBrowse, btnRecord, btnColor, btnIcon, btnTextColor;
    ComboBox cmbTextPos;
    ToolTip tip = new ToolTip();
    TileButton preview;
    TextBox txtIcon;
    ComboBox cmbIconStyle;
    Label lblHint;
    NumericUpDown numCols, numSize, numOpacity;
    CheckBox chkDrop;
    ComboBox cmbDropPos, cmbDropTrigger;
    NumericUpDown numDropDelay, numHideDelay;
    static readonly string[] DropPositions = { "center", "left", "right" };
    static readonly string[] DropTriggers = { "dwell", "shake" };
    List<Control> editors = new List<Control>();

    [DllImport("user32.dll")] static extern short GetKeyState(int vk);
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint mapType);

    public SettingsForm(string configPath, DeckConfig current, Action onSaved)
    {
        this.configPath = configPath;
        this.onSaved = onSaved;
        cfg = current.Clone();

        Text = "VirtualDeck 設定";
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(668, 628);
        BackColor = Bg;
        ForeColor = Fg;
        Font = new Font("Yu Gothic UI", 9.5f);
        KeyPreview = true;
        Icon appIcon = DeckForm.AppIcon();
        if (appIcon != null) Icon = appIcon;

        // ---- 左: ボタン一覧 ----
        AddLabel("ボタン一覧（チェックを外すと非表示）", 12, 10, 236);
        list = new ItemList();
        list.SetBounds(12, 32, 236, 494);
        list.IntegralHeight = false;
        list.BorderStyle = BorderStyle.FixedSingle;
        list.BackColor = Field;
        list.ForeColor = Fg;
        list.ItemHeight = 22;
        list.DrawMode = DrawMode.OwnerDrawFixed;
        list.DrawItem += DrawListItem;
        // 左端のチェックをクリック、またはスペースキーで表示/非表示を切り替え
        list.MouseDown += delegate (object s, MouseEventArgs e)
        {
            int idx = list.IndexFromPoint(e.Location);
            if (e.Button == MouseButtons.Left && idx >= 0 && e.X < 24) ToggleEnabled(idx);
        };
        list.KeyDown += delegate (object s, KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space && list.SelectedIndex >= 0) { ToggleEnabled(list.SelectedIndex); e.Handled = true; }
        };
        list.SelectedIndexChanged += delegate
        {
            // 同じボタンのままなら入力欄を書き換えない（日本語入力の変換を壊さないため）
            if (list.SelectedItem != null && list.SelectedItem == shownItem) return;
            ShowSelected();
        };
        Controls.Add(list);

        AddButton("＋追加", 12, 534, 58, delegate { AddItem(); });
        AddButton("複製", 74, 534, 50, delegate { DuplicateItem(); });
        AddButton("削除", 128, 534, 50, delegate { DeleteItem(); });
        AddButton("▲", 186, 534, 30, delegate { MoveItem(-1); });
        AddButton("▼", 218, 534, 30, delegate { MoveItem(1); });

        // ---- 右: 選択中ボタンの編集 ----
        int lx = 268, fx = 334;
        AddLabel("表示名", lx, 34, 64);
        txtLabel = AddText(fx, 32, 218, 50, true);
        txtLabel.TextChanged += delegate { if (!loading) { Cur().Label = txtLabel.Text.Replace("\r\n", "\n"); Changed(); } };

        preview = new TileButton();
        preview.SetBounds(574, 32, 82, 82);
        preview.Click += delegate { MessageBox.Show(this, "プレビューです。実際の動作はボタン板で試してください。", "VirtualDeck"); };
        Controls.Add(preview);
        editors.Add(preview);

        AddLabel("種類", lx, 92, 64);
        cmbType = new ComboBox();
        cmbType.DropDownStyle = ComboBoxStyle.DropDownList;
        cmbType.FlatStyle = FlatStyle.Flat;
        cmbType.BackColor = Field;
        cmbType.ForeColor = Fg;
        cmbType.Items.AddRange(TypeNames);
        cmbType.SetBounds(fx, 89, 218, 26);
        cmbType.SelectedIndexChanged += delegate
        {
            if (cmbType.SelectedIndex < 0) return;
            if (!loading) { Cur().Type = ConfigIO.Types[cmbType.SelectedIndex]; Changed(); }
            UpdateTypeUI();
        };
        Controls.Add(cmbType);
        editors.Add(cmbType);

        AddLabel("対象", lx, 126, 64);
        txtTarget = AddText(fx, 123, 218, 26, false);
        txtTarget.TextChanged += delegate { if (!loading) { Cur().Target = txtTarget.Text.Replace("\r\n", "\n"); Changed(); } };
        txtTarget.Leave += delegate { SetRecording(false); };
        btnBrowse = AddButton("参照…", 558, 123, 98, delegate { Browse(); });
        btnRecord = AddButton("● キー記録", 558, 123, 98, delegate { SetRecording(!recording); });
        editors.Add(btnBrowse);
        editors.Add(btnRecord);

        AddLabel("引数", lx, 160, 64);
        txtArgs = AddText(fx, 157, 322, 26, false);
        txtArgs.TextChanged += delegate { if (!loading) { Cur().Args = txtArgs.Text; Changed(); } };

        AddLabel("色", lx, 194, 64);
        btnColor = AddButton("", fx, 191, 40, delegate { PickColor(); });
        editors.Add(btnColor);
        Button none = AddButton("標準", fx + 44, 191, 46, delegate { SetColor(""); });
        editors.Add(none);
        for (int i = 0; i < Presets.Length; i++)
        {
            string hex = Presets[i];
            Button sw = new Button();
            sw.FlatStyle = FlatStyle.Flat;
            sw.FlatAppearance.BorderColor = Bg;
            sw.BackColor = ColorTranslator.FromHtml(hex);
            sw.SetBounds(fx + 96 + i * 28, 191, 24, 26);
            sw.Cursor = Cursors.Hand;
            sw.Click += delegate { SetColor(hex); };
            Controls.Add(sw);
            editors.Add(sw);
        }

        AddLabel("アイコン", lx, 228, 64);
        txtIcon = AddText(fx, 225, 150, 26, false);
        txtIcon.TextChanged += delegate { if (!loading) { Cur().Icon = txtIcon.Text.Trim(); Changed(); } };
        btnIcon = AddButton("画像…", 488, 223, 58, delegate { BrowseIcon(); });
        editors.Add(btnIcon);
        cmbIconStyle = new ComboBox();
        cmbIconStyle.DropDownStyle = ComboBoxStyle.DropDownList;
        cmbIconStyle.FlatStyle = FlatStyle.Flat;
        cmbIconStyle.BackColor = Field;
        cmbIconStyle.ForeColor = Fg;
        cmbIconStyle.Items.AddRange(new object[] { "小さく表示", "全面＋文字帯", "画像ボタン" });
        cmbIconStyle.SetBounds(550, 225, 106, 26);
        cmbIconStyle.SelectedIndexChanged += delegate { if (!loading && cmbIconStyle.SelectedIndex >= 0) { Cur().IconStyle = IconStyles[cmbIconStyle.SelectedIndex]; Changed(); } };
        Controls.Add(cmbIconStyle);
        editors.Add(cmbIconStyle);

        AddLabel("文字色", lx, 262, 64);
        btnTextColor = AddButton("", fx, 257, 40, delegate { PickTextColor(); });
        editors.Add(btnTextColor);
        Button tnone = AddButton("標準", fx + 44, 257, 46, delegate { SetTextColor(""); });
        editors.Add(tnone);
        string[] textPresets = { "#ffffff", "#111111", "#ffd23c", "#ff5a5a", "#5ad2ff" };
        for (int i = 0; i < textPresets.Length; i++)
        {
            string hex = textPresets[i];
            Button sw = new Button();
            sw.FlatStyle = FlatStyle.Flat;
            sw.FlatAppearance.BorderColor = Color.FromArgb(90, 95, 110);
            sw.BackColor = ColorTranslator.FromHtml(hex);
            sw.SetBounds(fx + 96 + i * 28, 259, 24, 26);
            sw.Cursor = Cursors.Hand;
            sw.Click += delegate { SetTextColor(hex); };
            tip.SetToolTip(sw, "文字色 " + hex);
            Controls.Add(sw);
            editors.Add(sw);
        }
        cmbTextPos = new ComboBox();
        cmbTextPos.DropDownStyle = ComboBoxStyle.DropDownList;
        cmbTextPos.FlatStyle = FlatStyle.Flat;
        cmbTextPos.BackColor = Field;
        cmbTextPos.ForeColor = Fg;
        cmbTextPos.Items.AddRange(new object[] { "文字:下", "文字:中央", "文字:上", "文字なし" });
        cmbTextPos.SetBounds(572, 259, 84, 26);
        cmbTextPos.SelectedIndexChanged += delegate { if (!loading && cmbTextPos.SelectedIndex >= 0) { Cur().TextPos = TextPositions[cmbTextPos.SelectedIndex]; Changed(); } };
        tip.SetToolTip(cmbTextPos, "画像ボタンのときの文字の位置");
        Controls.Add(cmbTextPos);
        editors.Add(cmbTextPos);

        lblHint = new Label();
        lblHint.SetBounds(lx, 298, 388, 64);
        lblHint.ForeColor = Dim;
        Controls.Add(lblHint);

        // ---- 右下: 全体設定 ----
        Label sep = new Label();
        sep.SetBounds(lx, 396, 388, 1);
        sep.BackColor = Color.FromArgb(60, 64, 74);
        Controls.Add(sep);
        AddLabel("ボタン板全体", lx, 404, 200);
        AddLabel("列数", lx, 432, 60);
        numCols = AddNum(fx, 429, 1, 12, cfg.Columns);
        AddLabel("ボタンの大きさ", 410, 432, 100);
        numSize = AddNum(514, 429, 40, 200, cfg.Size);
        numSize.Increment = 4;
        AddLabel("不透明度 %", lx, 466, 80);
        numOpacity = AddNum(fx + 14, 463, 20, 100, (int)Math.Round(cfg.Opacity * 100));
        numOpacity.Increment = 5;
        chkDrop = new CheckBox();
        chkDrop.Text = "画面の上から出す（ドロップダウン）";
        chkDrop.ForeColor = Fg;
        chkDrop.SetBounds(420, 464, 240, 26);
        chkDrop.Checked = cfg.Dropdown;
        tip.SetToolTip(chkDrop, "普段は隠しておき、画面上端にカーソルを当てると上から降りてきます");
        Controls.Add(chkDrop);

        // ドロップダウンの細かい設定
        AddLabel("出る位置", lx, 503, 64);
        cmbDropPos = AddCombo(fx, 500, 110, new object[] { "上の中央", "上の左端", "上の右端" });
        cmbDropPos.SelectedIndex = Math.Max(0, Array.IndexOf(DropPositions, cfg.DropPosition));
        AddLabel("出し方", 460, 503, 50);
        cmbDropTrigger = AddCombo(514, 500, 142, new object[] { "上端に留まる", "上端で左右にゆする" });
        cmbDropTrigger.SelectedIndex = Math.Max(0, Array.IndexOf(DropTriggers, cfg.DropTrigger));
        tip.SetToolTip(cmbDropTrigger, "「ゆする」は、上端でカーソルを左右に素早く3回ほど往復させると出ます。うっかり出るのを防げます");
        AddLabel("出るまで ms", lx, 537, 80);
        numDropDelay = AddNum(fx + 14, 534, 0, 3000, cfg.DropDelay);
        numDropDelay.Increment = 50;
        tip.SetToolTip(numDropDelay, "「上端に留まる」のとき、何ミリ秒留まったら出すか（1000 = 1秒）");
        AddLabel("引っ込むまで ms", 460, 537, 100);
        numHideDelay = AddNum(570, 534, 100, 5000, cfg.HideDelay);
        numHideDelay.Increment = 50;
        tip.SetToolTip(numHideDelay, "カーソルがボタン板から離れて何ミリ秒で引っ込むか");
        chkDrop.CheckedChanged += delegate { UpdateDropUI(); };
        cmbDropTrigger.SelectedIndexChanged += delegate { UpdateDropUI(); };
        UpdateDropUI();

        // ---- 下部ボタン ----
        Label sep2 = new Label();
        sep2.SetBounds(0, 574, 668, 1);
        sep2.BackColor = Color.FromArgb(60, 64, 74);
        Controls.Add(sep2);
        AddButton("JSONを直接編集", 12, 586, 140, delegate { OpenJson(); });
        AddButton("初期設定に戻す", 158, 586, 130, delegate { ResetToDefault(); });
        AddButton("適用", 374, 586, 70, delegate { Save(); });
        AddButton("キャンセル", 450, 586, 84, delegate { Close(); });
        Button ok = AddButton("保存して閉じる", 540, 586, 116, delegate { if (Save()) Close(); });
        ok.BackColor = Accent;

        foreach (Control c in Controls) c.Tag = c.Top; // 対象欄が広がるときの基準位置
        foreach (DeckItem it in cfg.Items) list.Items.Add(it);
        if (list.Items.Count > 0) list.SelectedIndex = 0; else ShowSelected();
    }

    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        int on = 1;
        DwmSetWindowAttribute(Handle, 20, ref on, 4); // ダークなタイトルバー
    }

    void DrawListItem(object sender, DrawItemEventArgs e)
    {
        if (e.Index < 0) return;
        bool sel = (e.State & DrawItemState.Selected) != 0;
        using (SolidBrush bg = new SolidBrush(sel ? Accent : Field))
            e.Graphics.FillRectangle(bg, e.Bounds);
        DeckItem it = (DeckItem)list.Items[e.Index];
        Graphics g = e.Graphics;
        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;

        // チェックボックス（オン = ボタン板に表示）
        Rectangle box = new Rectangle(e.Bounds.X + 5, e.Bounds.Y + 4, 14, 14);
        bool on = !it.Disabled;
        using (SolidBrush bb = new SolidBrush(on ? Color.FromArgb(70, 140, 230) : Field)) g.FillRectangle(bb, box);
        using (Pen bp = new Pen(on ? Color.FromArgb(70, 140, 230) : Dim)) g.DrawRectangle(bp, box);
        if (on)
            using (Pen cp = new Pen(Color.White, 2f))
                g.DrawLines(cp, new Point[] { new Point(box.X + 3, box.Y + 7), new Point(box.X + 6, box.Y + 10), new Point(box.X + 11, box.Y + 4) });
        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.None;

        Rectangle chip = new Rectangle(e.Bounds.X + 26, e.Bounds.Y + 6, 10, 10);
        using (SolidBrush cb = new SolidBrush(on ? it.Back : ControlPaint.Dark(it.Back, 0.3f))) g.FillRectangle(cb, chip);
        Rectangle tr = new Rectangle(e.Bounds.X + 42, e.Bounds.Y, e.Bounds.Width - 42, e.Bounds.Height);
        TextRenderer.DrawText(g, it.ToString() + (on ? "" : "  （非表示）"), list.Font, tr, on ? Fg : Color.FromArgb(110, 115, 128),
            TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
    }

    void ToggleEnabled(int idx)
    {
        DeckItem it = cfg.Items[idx];
        it.Disabled = !it.Disabled;
        list.Invalidate();
    }

    void UpdateDropUI()
    {
        bool on = chkDrop.Checked;
        cmbDropPos.Enabled = on;
        cmbDropTrigger.Enabled = on;
        numHideDelay.Enabled = on;
        numDropDelay.Enabled = on && cmbDropTrigger.SelectedIndex == 0; // ゆするときは時間を使わない
    }

    ComboBox AddCombo(int x, int y, int w, object[] items)
    {
        ComboBox c = new ComboBox();
        c.DropDownStyle = ComboBoxStyle.DropDownList;
        c.FlatStyle = FlatStyle.Flat;
        c.BackColor = Field;
        c.ForeColor = Fg;
        c.Items.AddRange(items);
        c.SetBounds(x, y, w, 26);
        Controls.Add(c);
        return c;
    }

    // ---- 部品作成 ----
    Label AddLabel(string text, int x, int y, int w)
    {
        Label l = new Label();
        l.Text = text;
        l.ForeColor = Dim;
        l.SetBounds(x, y, w, 22);
        Controls.Add(l);
        return l;
    }

    TextBox AddText(int x, int y, int w, int h, bool multiline)
    {
        TextBox t = new TextBox();
        t.Multiline = multiline;
        t.AcceptsReturn = multiline;
        t.BorderStyle = BorderStyle.FixedSingle;
        t.BackColor = Field;
        t.ForeColor = Fg;
        t.SetBounds(x, y, w, h);
        Controls.Add(t);
        editors.Add(t);
        return t;
    }

    Button AddButton(string text, int x, int y, int w, EventHandler click)
    {
        Button b = new Button();
        b.Text = text;
        b.FlatStyle = FlatStyle.Flat;
        b.FlatAppearance.BorderColor = Color.FromArgb(70, 75, 88);
        b.BackColor = Field;
        b.ForeColor = Fg;
        b.SetBounds(x, y, w, 30);
        b.Cursor = Cursors.Hand;
        b.Click += click;
        Controls.Add(b);
        return b;
    }

    NumericUpDown AddNum(int x, int y, int min, int max, int value)
    {
        NumericUpDown n = new NumericUpDown();
        n.Minimum = min;
        n.Maximum = max;
        n.Value = Math.Max(min, Math.Min(max, value));
        n.BackColor = Field;
        n.ForeColor = Fg;
        n.BorderStyle = BorderStyle.FixedSingle;
        n.SetBounds(x, y, 64, 26);
        Controls.Add(n);
        return n;
    }

    // ---- 一覧操作 ----
    DeckItem Cur()
    {
        int i = list.SelectedIndex;
        return i >= 0 ? cfg.Items[i] : new DeckItem();
    }

    void AddItem()
    {
        DeckItem it = new DeckItem();
        it.Label = "新しいボタン";
        it.Type = "run";
        int at = list.SelectedIndex >= 0 ? list.SelectedIndex + 1 : cfg.Items.Count;
        cfg.Items.Insert(at, it);
        list.Items.Insert(at, it);
        list.SelectedIndex = at;
        txtLabel.Focus();
        txtLabel.SelectAll();
    }

    void DuplicateItem()
    {
        int i = list.SelectedIndex;
        if (i < 0) return;
        DeckItem it = cfg.Items[i].Clone();
        cfg.Items.Insert(i + 1, it);
        list.Items.Insert(i + 1, it);
        list.SelectedIndex = i + 1;
    }

    void DeleteItem()
    {
        int i = list.SelectedIndex;
        if (i < 0) return;
        cfg.Items.RemoveAt(i);
        list.Items.RemoveAt(i);
        if (list.Items.Count > 0) list.SelectedIndex = Math.Min(i, list.Items.Count - 1);
        else ShowSelected();
    }

    void MoveItem(int dir)
    {
        int i = list.SelectedIndex;
        int j = i + dir;
        if (i < 0 || j < 0 || j >= cfg.Items.Count) return;
        DeckItem it = cfg.Items[i];
        cfg.Items.RemoveAt(i);
        cfg.Items.Insert(j, it);
        list.Items.RemoveAt(i);
        list.Items.Insert(j, it);
        list.SelectedIndex = j;
    }

    // ---- 編集欄 ----
    DeckItem shownItem;

    void ShowSelected()
    {
        shownItem = list.SelectedItem as DeckItem;
        SetRecording(false);
        bool has = list.SelectedIndex >= 0;
        foreach (Control c in editors) c.Enabled = has;
        loading = true;
        DeckItem it = Cur();
        txtLabel.Text = has ? it.Label.Replace("\n", "\r\n") : "";
        int ti = Array.IndexOf(ConfigIO.Types, it.Type);
        cmbType.SelectedIndex = has ? Math.Max(0, ti) : -1;
        txtTarget.Text = has ? it.Target.Replace("\n", "\r\n") : "";
        txtArgs.Text = has ? it.Args : "";
        txtIcon.Text = has ? it.Icon : "";
        cmbIconStyle.SelectedIndex = has ? Math.Max(0, Array.IndexOf(IconStyles, it.IconStyle)) : -1;
        cmbTextPos.SelectedIndex = has ? Math.Max(0, Array.IndexOf(TextPositions, it.TextPos)) : -1;
        loading = false;
        UpdateTypeUI();
        UpdatePreview();
    }

    void UpdateTypeUI()
    {
        int ti = cmbType.SelectedIndex;
        string type = ti >= 0 ? ConfigIO.Types[ti] : "";
        btnBrowse.Visible = type != "keys";
        btnRecord.Visible = type == "keys";
        btnBrowse.Enabled = list.SelectedIndex >= 0 && (type == "run" || type == "folder");
        txtArgs.Enabled = list.SelectedIndex >= 0 && (type == "run" || type == "cmd");

        bool multi = type == "text";
        if (txtTarget.Multiline != multi)
        {
            txtTarget.Multiline = multi;
            txtTarget.AcceptsReturn = multi;
            txtTarget.ScrollBars = multi ? ScrollBars.Vertical : ScrollBars.None;
            txtTarget.Height = multi ? 60 : 26;
        }
        lblHint.Text = ti >= 0 ? TypeHints[ti] : "左の一覧からボタンを選ぶか、「＋追加」で作成します。";
        LayoutAround(multi);
    }

    void LayoutAround(bool multi)
    {
        // text 型は対象欄が広がるので、下の欄をずらす
        int shift = multi ? 34 : 0;
        foreach (Control c in Controls)
        {
            if (!(c.Tag is int)) continue;
            int baseTop = (int)c.Tag;
            if (c != txtTarget && c != btnBrowse && c != btnRecord && baseTop > 140 && baseTop < 380)
                c.Top = baseTop + shift;
        }
    }

    void Changed()
    {
        list.Invalidate(); // 一覧は描画時に名前を読むので再描画だけでよい（行を作り直すと入力中の変換が確定してしまう）
        UpdatePreview();
    }

    void UpdatePreview()
    {
        DeckItem it = Cur();
        bool has = list.SelectedIndex >= 0;
        preview.Text = has ? it.Label : "";
        preview.Base = has ? it.Back : Field;
        preview.ForeColor = has ? it.Fore : Fg;
        preview.TextPos = has ? it.TextPos : "";
        btnTextColor.BackColor = has ? it.Fore : Field;
        preview.SetTile(has ? DeckUtil.LoadIcon(it) : null, has ? it.IconStyle : "");
        btnColor.BackColor = has ? it.Back : Field;
    }

    void SetColor(string hex)
    {
        if (list.SelectedIndex < 0) return;
        Cur().ColorHex = hex;
        Changed();
    }

    void SetTextColor(string hex)
    {
        if (list.SelectedIndex < 0) return;
        Cur().TextColor = hex;
        Changed();
    }

    void PickTextColor()
    {
        using (ColorDialog d = new ColorDialog())
        {
            d.Color = Cur().Fore;
            d.FullOpen = true;
            if (d.ShowDialog(this) == DialogResult.OK)
                SetTextColor(string.Format("#{0:x2}{1:x2}{2:x2}", d.Color.R, d.Color.G, d.Color.B));
        }
    }

    void PickColor()
    {
        using (ColorDialog d = new ColorDialog())
        {
            d.Color = Cur().Back;
            d.FullOpen = true;
            if (d.ShowDialog(this) == DialogResult.OK)
                SetColor(string.Format("#{0:x2}{1:x2}{2:x2}", d.Color.R, d.Color.G, d.Color.B));
        }
    }

    void Browse()
    {
        DeckItem it = Cur();
        if (it.Type == "folder")
        {
            using (FolderBrowserDialog d = new FolderBrowserDialog())
            {
                if (d.ShowDialog(this) == DialogResult.OK) txtTarget.Text = d.SelectedPath;
            }
        }
        else
        {
            using (OpenFileDialog d = new OpenFileDialog())
            {
                d.Filter = "アプリ (*.exe;*.lnk;*.bat)|*.exe;*.lnk;*.bat|すべてのファイル (*.*)|*.*";
                if (d.ShowDialog(this) == DialogResult.OK)
                {
                    txtTarget.Text = d.FileName;
                    if (txtLabel.Text == "新しいボタン")
                        txtLabel.Text = System.IO.Path.GetFileNameWithoutExtension(d.FileName);
                }
            }
        }
    }

    void BrowseIcon()
    {
        using (OpenFileDialog d = new OpenFileDialog())
        {
            d.Filter = "画像 (*.png;*.jpg;*.jpeg;*.gif;*.bmp;*.ico)|*.png;*.jpg;*.jpeg;*.gif;*.bmp;*.ico|アプリのアイコン (*.exe)|*.exe|すべてのファイル (*.*)|*.*";
            if (d.ShowDialog(this) != DialogResult.OK) return;
            string p = d.FileName;
            // exe と同じフォルダ以下なら相対パスで保存（フォルダごと移動しても壊れない）
            string baseDir = DeckUtil.BaseDir.TrimEnd(System.IO.Path.DirectorySeparatorChar) + System.IO.Path.DirectorySeparatorChar;
            if (p.StartsWith(baseDir, StringComparison.OrdinalIgnoreCase)) p = p.Substring(baseDir.Length);
            txtIcon.Text = p;
            // 画像を選んだら「画像ボタン」にする（exe のアイコンは小さく表示のまま）
            if (!p.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) cmbIconStyle.SelectedIndex = 2;
        }
    }

    // ---- キー記録 ----
    void SetRecording(bool on)
    {
        if (recording == on) return;
        recording = on;
        recordFresh = true;
        btnRecord.Text = on ? "■ 記録中…" : "● キー記録";
        btnRecord.BackColor = on ? Color.FromArgb(150, 50, 50) : Field;
        if (on) txtTarget.Focus();
    }

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        if (recording && txtTarget.Focused)
        {
            Keys code = keyData & Keys.KeyCode;
            if (code == Keys.ControlKey || code == Keys.ShiftKey || code == Keys.Menu || code == Keys.LWin || code == Keys.RWin)
                return true;
            string name = KeyName(code);
            if (name == null) return true;
            List<string> parts = new List<string>();
            if ((keyData & Keys.Control) != 0) parts.Add("ctrl");
            if ((keyData & Keys.Shift) != 0) parts.Add("shift");
            if ((keyData & Keys.Alt) != 0) parts.Add("alt");
            if (GetKeyState(0x5B) < 0 || GetKeyState(0x5C) < 0) parts.Add("win");
            parts.Add(name);
            string combo = string.Join("+", parts.ToArray());
            txtTarget.Text = recordFresh || txtTarget.Text.Trim().Length == 0 ? combo : txtTarget.Text.Trim() + " " + combo;
            recordFresh = false;
            txtTarget.SelectionStart = txtTarget.Text.Length;
            return true;
        }
        return base.ProcessCmdKey(ref msg, keyData);
    }

    string KeyName(Keys code)
    {
        if (code >= Keys.A && code <= Keys.Z) return ((char)('a' + (code - Keys.A))).ToString();
        if (code >= Keys.D0 && code <= Keys.D9) return ((char)('0' + (code - Keys.D0))).ToString();
        if (code >= Keys.NumPad0 && code <= Keys.NumPad9) return ((char)('0' + (code - Keys.NumPad0))).ToString();
        if (code >= Keys.F1 && code <= Keys.F24) return "f" + ((int)(code - Keys.F1) + 1);
        switch (code)
        {
            case Keys.Enter: return "enter";
            case Keys.Escape: return "esc";
            case Keys.Tab: return "tab";
            case Keys.Space: return "space";
            case Keys.Back: return "bs";
            case Keys.Delete: return "del";
            case Keys.Insert: return "ins";
            case Keys.Home: return "home";
            case Keys.End: return "end";
            case Keys.PageUp: return "pgup";
            case Keys.PageDown: return "pgdn";
            case Keys.Up: return "up";
            case Keys.Down: return "down";
            case Keys.Left: return "left";
            case Keys.Right: return "right";
            case Keys.PrintScreen: return "prtsc";
            case Keys.VolumeMute: return "mute";
            case Keys.VolumeDown: return "voldown";
            case Keys.VolumeUp: return "volup";
            case Keys.MediaPlayPause: return "play";
            case Keys.MediaNextTrack: return "next";
            case Keys.MediaPreviousTrack: return "prev";
            case Keys.MediaStop: return "stop";
        }
        uint ch = MapVirtualKey((uint)code, 2) & 0x7FFF;
        if (ch > 32 && ch != '+') return char.ToLowerInvariant((char)ch).ToString();
        return null;
    }

    // ---- 保存 ----
    bool Save()
    {
        cfg.Columns = (int)numCols.Value;
        cfg.Size = (int)numSize.Value;
        cfg.Opacity = (double)numOpacity.Value / 100.0;
        cfg.Dropdown = chkDrop.Checked;
        cfg.DropPosition = DropPositions[Math.Max(0, cmbDropPos.SelectedIndex)];
        cfg.DropTrigger = DropTriggers[Math.Max(0, cmbDropTrigger.SelectedIndex)];
        cfg.DropDelay = (int)numDropDelay.Value;
        cfg.HideDelay = (int)numHideDelay.Value;
        try
        {
            ConfigIO.Save(configPath, cfg);
            if (onSaved != null) onSaved();
            return true;
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, "保存できませんでした:\n" + ex.Message, "VirtualDeck", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return false;
        }
    }

    void ResetToDefault()
    {
        if (MessageBox.Show(this,
            "ボタンと全体の設定を初期状態に戻します。\n\n" +
            "「適用」か「保存して閉じる」を押すまでは反映されません。\n" +
            "保存すると、それまでの設定は deck.json.bak に残ります。",
            "初期設定に戻す", MessageBoxButtons.OKCancel, MessageBoxIcon.Warning) != DialogResult.OK) return;

        cfg = ConfigIO.Default();
        shownItem = null;
        list.Items.Clear();
        foreach (DeckItem it in cfg.Items) list.Items.Add(it);
        numCols.Value = Math.Max(numCols.Minimum, Math.Min(numCols.Maximum, cfg.Columns));
        numSize.Value = Math.Max(numSize.Minimum, Math.Min(numSize.Maximum, cfg.Size));
        numOpacity.Value = Math.Max(numOpacity.Minimum, Math.Min(numOpacity.Maximum, (int)Math.Round(cfg.Opacity * 100)));
        chkDrop.Checked = cfg.Dropdown;
        cmbDropPos.SelectedIndex = Math.Max(0, Array.IndexOf(DropPositions, cfg.DropPosition));
        cmbDropTrigger.SelectedIndex = Math.Max(0, Array.IndexOf(DropTriggers, cfg.DropTrigger));
        numDropDelay.Value = cfg.DropDelay;
        numHideDelay.Value = cfg.HideDelay;
        if (list.Items.Count > 0) list.SelectedIndex = 0; else ShowSelected();
    }

    void OpenJson()
    {
        if (MessageBox.Show(this, "いまの変更を保存してから deck.json をメモ帳で開きます。", "VirtualDeck",
            MessageBoxButtons.OKCancel) != DialogResult.OK) return;
        if (!Save()) return;
        System.Diagnostics.Process.Start("notepad.exe", "\"" + configPath + "\"");
        Close();
    }
}
