// 設定データと deck.json の読み書き
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text;
using System.Web.Script.Serialization;

class DeckItem
{
    public static readonly Color DefaultBack = Color.FromArgb(52, 56, 66);

    public string Label = "";
    public string Type = "run";
    public string Target = "";
    public string Args = "";
    public string ColorHex = "";
    public string Icon = "";        // 画像/GIF/ICO/EXE のパス（相対パスは exe のフォルダ基準）
    public string TextColor = "";   // 文字色 #RRGGBB（空なら白）
    public string TextPos = "";     // 画像ボタンでの文字位置: "" = 下, "center", "top", "none"(文字を出さない)
    public string IconStyle = "";
    public bool Disabled;           // true ならボタン板に表示しない（設定は残す）   // "" = 小さく表示, "full" = 全面＋文字, "image" = 画像だけ

    public Color Back
    {
        get
        {
            if (ColorHex.Length > 0)
            {
                try { return ColorTranslator.FromHtml(ColorHex); } catch { }
            }
            return DefaultBack;
        }
    }

    public Color Fore
    {
        get
        {
            if (TextColor.Length > 0)
            {
                try { return ColorTranslator.FromHtml(TextColor); } catch { }
            }
            return Color.White;
        }
    }

    public DeckItem Clone()
    {
        DeckItem c = new DeckItem();
        c.Label = Label; c.Type = Type; c.Target = Target; c.Args = Args; c.ColorHex = ColorHex; c.Icon = Icon; c.IconStyle = IconStyle; c.TextColor = TextColor; c.TextPos = TextPos; c.Disabled = Disabled;
        return c;
    }

    public override string ToString()
    {
        string l = Label.Replace("\n", " ").Trim();
        return (l.Length > 0 ? l : "(名前なし)") + "   〔" + Type + "〕";
    }
}

class DeckConfig
{
    public int Columns = 4;
    public int Size = 76;
    public double Opacity = 1.0;
    public bool Dropdown;   // 画面上端にカーソルを当てると上から出てくるモード
    public string DropPosition = "center"; // 上端のどこから出すか: "center" / "left" / "right"
    public string DropTrigger = "dwell";   // "dwell" = 上端に留まる / "shake" = 上端でカーソルを左右にゆする
    public int DropDelay = 120;            // dwell のとき、出るまでの時間（ミリ秒）
    public int HideDelay = 350;            // カーソルが離れてから引っ込むまでの時間（ミリ秒）
    public List<DeckItem> Items = new List<DeckItem>();

    public DeckConfig Clone()
    {
        DeckConfig c = new DeckConfig();
        c.Columns = Columns; c.Size = Size; c.Opacity = Opacity; c.Dropdown = Dropdown; c.DropPosition = DropPosition; c.DropTrigger = DropTrigger; c.DropDelay = DropDelay; c.HideDelay = HideDelay;
        foreach (DeckItem it in Items) c.Items.Add(it.Clone());
        return c;
    }
}

static class ConfigIO
{
    public static readonly string[] Types = { "run", "url", "folder", "cmd", "keys", "text", "gather" };

    // ---- 読み込み ----
    public static DeckConfig Load(string path)
    {
        string json = File.ReadAllText(path, Encoding.UTF8);
        JavaScriptSerializer ser = new JavaScriptSerializer();
        Dictionary<string, object> root = ser.DeserializeObject(json) as Dictionary<string, object>;
        if (root == null) throw new Exception("JSON の一番外側は { } にしてください");

        DeckConfig cfg = new DeckConfig();
        cfg.Columns = Math.Max(1, (int)GetNum(root, "columns", 4));
        cfg.Size = Math.Max(32, (int)GetNum(root, "size", 76));
        cfg.Opacity = Math.Max(0.2, Math.Min(1.0, GetNum(root, "opacity", 1.0)));
        object dd;
        cfg.Dropdown = root.TryGetValue("dropdown", out dd) && dd is bool && (bool)dd;
        string pos = GetStr(root, "dropPosition").ToLowerInvariant();
        cfg.DropPosition = pos == "left" || pos == "right" ? pos : "center";
        cfg.DropTrigger = GetStr(root, "dropTrigger").ToLowerInvariant() == "shake" ? "shake" : "dwell";
        cfg.DropDelay = Math.Max(0, Math.Min(3000, (int)GetNum(root, "dropDelay", 120)));
        cfg.HideDelay = Math.Max(100, Math.Min(5000, (int)GetNum(root, "hideDelay", 350)));

        object b;
        if (root.TryGetValue("buttons", out b) && b != null)
        {
            object[] arr = b as object[];
            if (arr == null) throw new Exception("\"buttons\" は [ ] の配列にしてください");
            foreach (object o in arr)
            {
                Dictionary<string, object> d = o as Dictionary<string, object>;
                if (d == null) continue;
                DeckItem it = new DeckItem();
                it.Label = GetStr(d, "label");
                it.Type = GetStr(d, "type").ToLowerInvariant();
                if (it.Type.Length == 0) it.Type = "run";
                it.Target = GetStr(d, "target");
                it.Args = GetStr(d, "args");
                it.ColorHex = GetStr(d, "color");
                it.Icon = GetStr(d, "icon");
                it.IconStyle = GetStr(d, "iconStyle").ToLowerInvariant();
                it.TextColor = GetStr(d, "textColor");
                it.TextPos = GetStr(d, "textPos").ToLowerInvariant();
                object dis;
                it.Disabled = d.TryGetValue("disabled", out dis) && dis is bool && (bool)dis;
                cfg.Items.Add(it);
            }
        }
        return cfg;
    }

    static double GetNum(Dictionary<string, object> d, string key, double def)
    {
        object v;
        if (!d.TryGetValue(key, out v) || v == null) return def;
        try { return Convert.ToDouble(v, CultureInfo.InvariantCulture); } catch { return def; }
    }

    static string GetStr(Dictionary<string, object> d, string key)
    {
        object v;
        if (!d.TryGetValue(key, out v) || v == null) return "";
        return Convert.ToString(v, CultureInfo.InvariantCulture).Replace("\r\n", "\n");
    }

    // ---- 書き出し（人が読みやすいよう1ボタン1行で整形） ----
    static readonly string[] Help =
    {
        "このファイルを保存するとボタン板に自動で反映されます（設定画面からも編集できます）",
        "type: run=アプリ/ファイル, url=Webページ, folder=フォルダ, cmd=コマンド, keys=キー操作, text=文字入力, gather=全ウィンドウを1つのモニターに集める（target 空=メイン / 数字=その番号のモニター）",
        "keys の例: ctrl+c / win+shift+s / ctrl+c ctrl+v（空白区切りで連続）/ mute volup voldown play next prev",
        "label と text の改行は \\n、color は #RRGGBB（空なら標準色）、target には %USERPROFILE% などの環境変数も使えます",
        "icon: 画像のパス（png/jpg/gif/ico/exe、アニメGIFも動きます。相対パスは VirtualDeck.exe のフォルダ基準）、iconStyle: \"full\"=全面＋文字 / \"image\"=画像がボタンになる（文字は画像に重ねる）",
        "textColor: 文字色 #RRGGBB、textPos: 画像ボタンでの文字位置 \"top\" / \"center\" / 省略=下 / \"none\"=文字なし",
        "disabled: true にするとボタン板に表示しない（設定は残るので false にすれば戻る）",
        "dropdown: true にすると、普段は隠れていて、画面上端にカーソルを当てると上から降りてくる",
        "dropPosition: center / left / right（上端のどこから出すか）、dropTrigger: dwell=留まる / shake=左右にゆする",
        "dropDelay: dwell で出るまでのミリ秒、hideDelay: カーソルが離れてから引っ込むまでのミリ秒"
    };

    public static void Save(string path, DeckConfig cfg)
    {
        StringBuilder sb = new StringBuilder();
        sb.Append("{\n  \"_help\": [\n");
        for (int i = 0; i < Help.Length; i++)
            sb.Append("    ").Append(Q(Help[i])).Append(i < Help.Length - 1 ? ",\n" : "\n");
        sb.Append("  ],\n");
        sb.Append("  \"columns\": ").Append(cfg.Columns).Append(",\n");
        sb.Append("  \"size\": ").Append(cfg.Size).Append(",\n");
        sb.Append("  \"opacity\": ").Append(cfg.Opacity.ToString("0.0#", CultureInfo.InvariantCulture)).Append(",\n");
        sb.Append("  \"dropdown\": ").Append(cfg.Dropdown ? "true" : "false").Append(",\n");
        sb.Append("  \"dropPosition\": ").Append(Q(cfg.DropPosition)).Append(",\n");
        sb.Append("  \"dropTrigger\": ").Append(Q(cfg.DropTrigger)).Append(",\n");
        sb.Append("  \"dropDelay\": ").Append(cfg.DropDelay).Append(",\n");
        sb.Append("  \"hideDelay\": ").Append(cfg.HideDelay).Append(",\n");
        sb.Append("  \"buttons\": [\n");
        for (int i = 0; i < cfg.Items.Count; i++)
        {
            DeckItem it = cfg.Items[i];
            sb.Append("    { \"label\": ").Append(Q(it.Label))
              .Append(", \"type\": ").Append(Q(it.Type))
              .Append(", \"target\": ").Append(Q(it.Target));
            if (it.Args.Length > 0) sb.Append(", \"args\": ").Append(Q(it.Args));
            if (it.ColorHex.Length > 0) sb.Append(", \"color\": ").Append(Q(it.ColorHex));
            if (it.Icon.Length > 0) sb.Append(", \"icon\": ").Append(Q(it.Icon));
            if (it.IconStyle.Length > 0) sb.Append(", \"iconStyle\": ").Append(Q(it.IconStyle));
            if (it.TextColor.Length > 0) sb.Append(", \"textColor\": ").Append(Q(it.TextColor));
            if (it.TextPos.Length > 0) sb.Append(", \"textPos\": ").Append(Q(it.TextPos));
            if (it.Disabled) sb.Append(", \"disabled\": true");
            sb.Append(" }").Append(i < cfg.Items.Count - 1 ? ",\n" : "\n");
        }
        sb.Append("  ]\n}\n");

        string tmp = path + ".tmp";
        File.WriteAllText(tmp, sb.ToString(), new UTF8Encoding(false));
        // 1つ前の設定を deck.json.bak に残す（リセットや編集ミスから戻せるように）
        if (File.Exists(path)) File.Replace(tmp, path, path + ".bak");
        else File.Move(tmp, path);
    }

    static string Q(string s)
    {
        StringBuilder sb = new StringBuilder("\"");
        foreach (char c in s ?? "")
        {
            switch (c)
            {
                case '"': sb.Append("\\\""); break;
                case '\\': sb.Append("\\\\"); break;
                case '\n': sb.Append("\\n"); break;
                case '\r': break;
                case '\t': sb.Append("\\t"); break;
                default:
                    if (c < 0x20) sb.Append("\\u").Append(((int)c).ToString("x4"));
                    else sb.Append(c);
                    break;
            }
        }
        return sb.Append('"').ToString();
    }

    // ---- 旧形式 deck.txt（表示名 | 種類 | 対象 | 引数 | 色）からの移行 ----
    public static DeckConfig ParseLegacy(string[] lines)
    {
        DeckConfig cfg = new DeckConfig();
        foreach (string raw in lines)
        {
            string line = raw.Trim();
            if (line.Length == 0 || line.StartsWith("#")) continue;
            if (line.Contains("|"))
            {
                string[] f = line.Split('|');
                DeckItem it = new DeckItem();
                it.Label = f[0].Trim().Replace("\\n", "\n");
                it.Type = f.Length > 1 ? f[1].Trim().ToLowerInvariant() : "run";
                it.Target = f.Length > 2 ? f[2].Trim() : "";
                if (it.Type == "text") it.Target = it.Target.Replace("\\n", "\n");
                it.Args = f.Length > 3 ? f[3].Trim() : "";
                it.ColorHex = f.Length > 4 ? f[4].Trim() : "";
                cfg.Items.Add(it);
            }
            else if (line.Contains("="))
            {
                int eq = line.IndexOf('=');
                string key = line.Substring(0, eq).Trim().ToLowerInvariant();
                string val = line.Substring(eq + 1).Trim();
                int n; double d;
                if (key == "columns" && int.TryParse(val, out n) && n > 0) cfg.Columns = n;
                else if (key == "size" && int.TryParse(val, out n) && n >= 32) cfg.Size = n;
                else if (key == "opacity" && double.TryParse(val, NumberStyles.Float, CultureInfo.InvariantCulture, out d))
                    cfg.Opacity = Math.Max(0.2, Math.Min(1.0, d));
            }
        }
        return cfg;
    }

    public static DeckConfig Default()
    {
        return ParseLegacy(DefaultLegacy.Split('\n'));
    }

    const string DefaultLegacy =
@"メモ帳        | run    | notepad.exe
電卓          | run    | calc.exe
ドキュメント  | folder | %USERPROFILE%\Documents   |  | #3a5a8c
YouTube       | url    | https://www.youtube.com    |  | #a33a3a
コピー        | keys   | ctrl+c                     |  | #2f6b4f
貼り付け      | keys   | ctrl+v                     |  | #2f6b4f
スクショ      | keys   | win+shift+s                |  | #6b4f8c
デスクトップ  | keys   | win+d                      |  | #6b4f8c
⏯\n再生/停止   | keys   | play                       |  | #8c6a2f
🔉\n音量−      | keys   | voldown                    |  | #8c6a2f
🔊\n音量＋     | keys   | volup                      |  | #8c6a2f
🔇\nミュート   | keys   | mute                       |  | #8c6a2f";
}

static class DeckUtil
{
    public static string Expand(string s) { return Environment.ExpandEnvironmentVariables(s ?? ""); }

    public static string ResolveFile(string target)
    {
        string t = Expand(target).Trim('"');
        if (t.Length == 0) return null;
        try
        {
            if (File.Exists(t)) return Path.GetFullPath(t);
            if (Path.IsPathRooted(t)) return null;
            string path = Environment.GetEnvironmentVariable("PATH") ?? "";
            foreach (string p in (Environment.SystemDirectory + ";" + path).Split(';'))
            {
                if (p.Trim().Length == 0) continue;
                string full = Path.Combine(p.Trim(), t);
                if (File.Exists(full)) return full;
                if (File.Exists(full + ".exe")) return full + ".exe";
            }
        }
        catch { }
        return null;
    }

    public static string BaseDir = AppDomain.CurrentDomain.BaseDirectory;

    public static string ResolveIconPath(string icon)
    {
        string p = Expand(icon).Trim().Trim('"');
        if (p.Length == 0) return null;
        if (!Path.IsPathRooted(p)) p = Path.Combine(BaseDir, p);
        return File.Exists(p) ? p : null;
    }

    // ボタンに描く画像。icon 指定があればそれ、無ければ run のアプリのアイコン
    public static Image LoadIcon(DeckItem it)
    {
        try
        {
            if (it.Icon.Length > 0)
            {
                string p = ResolveIconPath(it.Icon);
                if (p == null) return null;
                string ext = Path.GetExtension(p).ToLowerInvariant();
                if (ext == ".exe" || ext == ".lnk" || ext == ".dll") return ExeIcon(p);
                if (ext == ".ico")
                {
                    using (Icon ic = new Icon(p, 256, 256)) return ic.ToBitmap();
                }
                // GIF のアニメーションにはストリームが生きている必要があるので閉じない
                MemoryStream ms = new MemoryStream(File.ReadAllBytes(p));
                return Image.FromStream(ms);
            }
            if (it.Type == "run")
            {
                string f = ResolveFile(it.Target);
                if (f != null) return ExeIcon(f);
            }
        }
        catch { }
        return null;
    }

    static Image ExeIcon(string path)
    {
        using (Icon ic = Icon.ExtractAssociatedIcon(path)) return ic.ToBitmap();
    }
}
