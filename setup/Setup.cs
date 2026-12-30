using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Windows.Forms;

// Unpacks the repository files and runs the same install scripts with the chosen options.
// --dry-run only unpacks and writes the commands to commands.txt.
[assembly: AssemblyTitle("MUA OpenSpy Setup")]
[assembly: AssemblyProduct("MUA OpenSpy")]
class Setup : Form
{
    static readonly bool turkish = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "tr";
    static bool dryRun;
    static string T(string en, string tr) { return turkish ? tr : en; }

    readonly CheckBox host = new CheckBox(), player = new CheckBox(), fps = new CheckBox(), lighting = new CheckBox(), logo = new CheckBox(), shortcut = new CheckBox();
    readonly TextBox folder = new TextBox(), game = new TextBox(), server = new TextBox();
    readonly Button install = new Button();

    Setup()
    {
        SuspendLayout();
        AutoScaleDimensions = new SizeF(96, 96);
        AutoScaleMode = AutoScaleMode.Dpi;
        Text = "MUA OpenSpy Setup";
        Font = new Font("Segoe UI", 9);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(500, 452);

        Heading(T("What do you want to install?", "Ne kurmak istiyorsun?"), 14);
        Check(host, T("Server: I will host for my friends", "Sunucu: arkadaşlarım için ben kuracağım"), 40, 20, false);
        Check(player, T("Game fixes and online connection", "Oyun düzeltmeleri ve online bağlantı"), 66, 20, true);
        Check(fps, T("60 FPS online (everyone must use the same)", "Online 60 FPS (herkes aynısını kullanmalı)"), 92, 44, true);
        Check(lighting, T("Keep Advanced Lighting on online (experimental)", "Online'da Advanced Lighting açık kalsın (deneysel)"), 118, 44, false);
        Check(logo, T("CiritYazılım menu logo", "CiritYazılım menü logosu"), 144, 44, true);
        Check(shortcut, T("Desktop shortcut for starting the server", "Sunucuyu açmak için masaüstü kısayolu"), 170, 20, true);

        Heading(T("Server address (Tailscale IP, starts with 100.)", "Sunucu adresi (Tailscale IP, 100. ile başlar)"), 206);
        server.SetBounds(20, 230, 460, 25);
        Heading(T("Game folder", "Oyun klasörü"), 264);
        Picker(game, 288, Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), @"Activision\Marvel - Ultimate Alliance"));
        Heading(T("Put the program files in", "Program dosyalarının yeri"), 322);
        Picker(folder, 346, Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "MUA-OpenSpy"));

        install.Text = T("Install", "Kur");
        install.SetBounds(360, 400, 120, 34);
        install.Click += delegate { Install(); };
        Controls.AddRange(new Control[] { server, install });
        AcceptButton = install;
        EventHandler update = delegate {
            fps.Enabled = lighting.Enabled = logo.Enabled = player.Checked;
            shortcut.Enabled = host.Checked;
            server.Enabled = player.Checked && !host.Checked;
            server.Text = host.Checked ? T("Found automatically", "Otomatik bulunur") : server.Enabled && !server.Text.StartsWith("1") ? "" : server.Text;
            install.Enabled = host.Checked || player.Checked;
        };
        host.CheckedChanged += update;
        player.CheckedChanged += update;
        update(null, null);
        ResumeLayout(true);
    }

    void Heading(string text, int y)
    {
        Controls.Add(new Label { Text = text, Font = new Font("Segoe UI", 9, FontStyle.Bold), Bounds = new Rectangle(17, y, 463, 22) });
    }

    void Check(CheckBox box, string text, int y, int x, bool on)
    {
        box.Text = text;
        box.Checked = on;
        box.SetBounds(x, y, 480 - x, 24);
        Controls.Add(box);
    }

    void Picker(TextBox box, int y, string value)
    {
        box.Text = value;
        box.SetBounds(20, y, 374, 25);
        var browse = new Button { Text = T("Browse", "Seç"), Bounds = new Rectangle(402, y - 1, 78, 27) };
        browse.Click += delegate {
            using (var dialog = new FolderBrowserDialog { SelectedPath = box.Text })
                if (dialog.ShowDialog(this) == DialogResult.OK) box.Text = dialog.SelectedPath;
        };
        Controls.Add(box);
        Controls.Add(browse);
    }

    static bool ValidAddress(string ip)
    {
        return Regex.IsMatch(ip, @"^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.\d{1,3}\.\d{1,3}$");
    }

    static string TailscaleAddress()
    {
        string exe = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Tailscale\tailscale.exe");
        if (!File.Exists(exe)) throw new Exception(T("Install Tailscale first: https://tailscale.com/download", "Önce Tailscale'i kur: https://tailscale.com/download"));
        using (var p = Process.Start(new ProcessStartInfo(exe, "ip -4") { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true }))
        {
            string ip = (p.StandardOutput.ReadLine() ?? "").Trim();
            p.WaitForExit();
            if (!ValidAddress(ip)) throw new Exception(T("Tailscale is not connected. Open it and sign in.", "Tailscale bağlı değil. Aç ve giriş yap."));
            return ip;
        }
    }

    static void Unpack(string target)
    {
        string root = Path.GetFullPath(target).TrimEnd('\\') + "\\";
        using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("files.zip"))
        using (var zip = new ZipArchive(stream))
            foreach (var entry in zip.Entries.Where(e => e.Name != ""))
            {
                string path = Path.GetFullPath(Path.Combine(root, entry.FullName));
                if (!path.StartsWith(root, StringComparison.OrdinalIgnoreCase)) throw new Exception("Bad path");
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                entry.ExtractToFile(path, true);
            }
    }

    static bool RunScript(string root, string script, string arguments)
    {
        string line = "-NoProfile -ExecutionPolicy Bypass -File \"" + Path.Combine(root, script) + "\" " + arguments;
        if (dryRun) { File.AppendAllText(Path.Combine(root, "commands.txt"), line + "\r\n"); return true; }
        string shell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        using (var p = Process.Start(new ProcessStartInfo(shell, line) { UseShellExecute = false, WorkingDirectory = root }))
        {
            p.WaitForExit();
            return p.ExitCode == 0;
        }
    }

    static void CreateShortcut(string root)
    {
        if (dryRun) return;
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        dynamic link = shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "MUA Server.lnk"));
        link.TargetPath = Path.Combine(root, "START-SERVER.cmd");
        link.WorkingDirectory = root;
        link.Save();
    }

    void Install()
    {
        try
        {
            string root = folder.Text.Trim().TrimEnd('\\'), gameFolder = game.Text.Trim().TrimEnd('\\'), ip = server.Text.Trim();
            if (!Path.IsPathRooted(root) || root.Length < 4) throw new Exception(T("Choose a folder for the program files.", "Program dosyaları için bir klasör seç."));
            if (!File.Exists(Path.Combine(gameFolder, "game.exe"))) throw new Exception(T("game.exe was not found in the game folder.", "Oyun klasöründe game.exe bulunamadı."));
            if (host.Checked) ip = TailscaleAddress();
            else if (!ValidAddress(ip)) throw new Exception(T("Enter the server's Tailscale IP address (starts with 100.).", "Sunucunun Tailscale IP adresini yaz (100. ile başlar)."));
            Hide();
            Unpack(root);
            if (host.Checked)
            {
                if (!RunScript(root, @"server\install.ps1", "-Game \"" + gameFolder + "\"")) throw new Exception(T("The server could not be installed.", "Sunucu kurulamadı."));
                if (shortcut.Checked) CreateShortcut(root);
            }
            if (player.Checked)
            {
                string options = "-Game \"" + gameFolder + "\" -Server " + ip + " -Fps " + (fps.Checked ? "60" : "30")
                    + (lighting.Checked ? " -Lighting" : "") + (logo.Checked ? "" : " -NoLogo");
                RunScript(root, @"player\install.ps1", options);
            }
            if (!dryRun) Process.Start("explorer.exe", "\"" + root + "\"");
            Close();
        }
        catch (Exception e)
        {
            Show();
            MessageBox.Show(this, e.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
    }

    [STAThread]
    static void Main(string[] args)
    {
        dryRun = args.Contains("--dry-run");
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Setup());
    }
}
