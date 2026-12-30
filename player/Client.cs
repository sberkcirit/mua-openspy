using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using System.Net.Sockets;
using System.Threading;
using Microsoft.Win32;

class Launcher
{
    [StructLayout(LayoutKind.Explicit, Size = 220)]
    struct Mode
    {
        [FieldOffset(68)] public short size;
        [FieldOffset(72)] public int fields;
        [FieldOffset(168)] public int depth;
        [FieldOffset(172)] public int width;
        [FieldOffset(176)] public int height;
        [FieldOffset(180)] public int flags;
        [FieldOffset(184)] public int hz;

        public string Resolution { get { return width + "x" + height; } }
        public string Setting { get { return Resolution + "@" + hz; } }
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplaySettings(string device, int index, ref Mode mode);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int ChangeDisplaySettings(ref Mode mode, int flags);

    static readonly string root = AppDomain.CurrentDomain.BaseDirectory;
    // Written by player\install.ps1 next to this program.
    static readonly string game = ReadText("game.txt");
    static readonly string Server = ReadText("server.txt");
    static readonly string exe = Path.Combine(game, "game.exe");
    static readonly string fixedFile = Path.Combine(root, "fixed-controllers.txt");
    static string controls = @"SOFTWARE\Activision\Marvel Ultimate Alliance\Controls";

    delegate bool EnumProc(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);

    static string ReadText(string name)
    {
        string path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, name);
        return File.Exists(path) ? File.ReadAllText(path).Trim() : "";
    }

    // Xbox/Steam Input button codes from Ultimate Controller Support (genuine XInput layout).
    static readonly Dictionary<string, int> buttons = new Dictionary<string, int> {
        {"Attack",68},{"Smash",69},{"Use",70},{"Jump",71},{"Guard",72},{"ScrollMap",73},{"TeamManagement",74},{"Pause",75},{"Map",77},
        {"PowerMode",5},{"CallAllies",4},{"CameraRight",6},{"CameraLeft",7},{"CameraDown",8},{"CameraUp",9},
        {"MoveRight",0},{"MoveLeft",1},{"MoveDown",2},{"MoveUp",3},{"HeroRight",64},{"HeroLeft",65},{"HeroDown",66},{"HeroUp",67} };

    // Fixes each XInput controller once, so later changes made in the game are kept.
    static List<string> FixControllers()
    {
        var done = File.Exists(fixedFile) ? File.ReadAllLines(fixedFile).ToList() : new List<string>();
        var added = new List<string>();
        using (var player = Registry.CurrentUser.OpenSubKey(controls + @"\PlayerConfig\Player0", true))
        using (var devices = Registry.CurrentUser.OpenSubKey(controls + @"\DeviceConfig"))
        {
            if (player == null || devices == null) return added;
            string type = Convert.ToString(player.GetValue("DeviceType"));
            if (type == "" || type.StartsWith("BX")) return added;
            foreach (string name in devices.GetSubKeyNames().Where(n => !n.StartsWith("BX") && !done.Contains(n)))
            {
                string path = controls + @"\DeviceConfig\" + name + @"\ConfigGamepadCustom\Player0";
                using (var attack = Registry.CurrentUser.OpenSubKey(path + @"\Attack"))
                    if (attack == null || Convert.ToInt32(attack.GetValue("Device0", 0)) != 3) continue;
                foreach (var button in buttons)
                    using (var key = Registry.CurrentUser.OpenSubKey(path + "\\" + button.Key, true))
                        if (key != null) { key.SetValue("Device0", 3, RegistryValueKind.DWord); key.SetValue("Code0", button.Value, RegistryValueKind.DWord); }
                added.Add(name);
            }
            if (added.Count > 0) { player.SetValue("Config", 1, RegistryValueKind.DWord); File.AppendAllLines(fixedFile, added); }
        }
        return added;
    }

    // Keeps the game window borderless until the game closes.
    static void MakeBorderless(Process process)
    {
        double seen = -1;
        var clock = Stopwatch.StartNew();
        while (!process.HasExited)
        {
            IntPtr found = IntPtr.Zero;
            EnumWindows(delegate(IntPtr h, IntPtr p) {
                uint pid;
                GetWindowThreadProcessId(h, out pid);
                if (pid != process.Id || !IsWindowVisible(h)) return true;
                var title = new StringBuilder(64);
                GetWindowText(h, title, 64);
                if (title.ToString() != "Marvel: Ultimate Alliance") return true;
                found = h;
                return false;
            }, IntPtr.Zero);
            if (found != IntPtr.Zero)
            {
                if (seen < 0) seen = clock.Elapsed.TotalSeconds;
                // Not during start-up: dgVoodoo crashes if the window changes while it is being set up.
                // Later changes need the patched libIGDisplay.dll (ignores WM_SIZE).
                if (clock.Elapsed.TotalSeconds - seen >= 1.5 && (GetWindowLong(found, -16) & 0x00C00000) != 0)
                {
                    SetWindowLong(found, -16, GetWindowLong(found, -16) & ~0x00CF0000);
                    SetWindowLong(found, -20, GetWindowLong(found, -20) & ~0x00020301);
                    SetWindowPos(found, IntPtr.Zero, 0, 0, GetSystemMetrics(0), GetSystemMetrics(1), 0x0434);
                }
            }
            Thread.Sleep(200);
        }
    }

    // Once only: a shortcut the player deletes does not come back.
    static void CreateShortcut()
    {
        try
        {
            string marker = Path.Combine(root, "shortcut-created.txt");
            string link = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Marvel Ultimate Alliance.lnk");
            if (File.Exists(marker) || !File.Exists(exe)) return;
            if (!File.Exists(link))
            {
                dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                dynamic shortcut = shell.CreateShortcut(link);
                shortcut.TargetPath = Application.ExecutablePath;
                shortcut.WorkingDirectory = root;
                shortcut.Save();
            }
            File.WriteAllText(marker, "OK");
        }
        catch (Exception) { } // the game must open even without a shortcut
    }

    static bool ServerOpen()
    {
        if (Server == "") return false;
        try { using (var tcp = new TcpClient()) return tcp.ConnectAsync(Server, 28910).Wait(3000) && tcp.Connected; }
        catch (Exception) { return false; }
    }
    static bool ReadMode(int index, out Mode mode)
    {
        mode = new Mode { size = 220 };
        return EnumDisplaySettings(null, index, ref mode);
    }

    static Mode Current()
    {
        Mode mode;
        if (!ReadMode(-1, out mode)) throw new Exception("Could not read the display mode.");
        return mode;
    }

    static List<Mode> Modes(Mode current)
    {
        var modes = new List<Mode>();
        Mode mode;
        for (int i = 0; ReadMode(i, out mode); i++)
            if (mode.depth == current.depth && mode.hz > 1 && (mode.flags & 2) == 0
                && mode.width > 0 && mode.height > 0)
                modes.Add(mode);
        if (current.hz > 1) modes.Add(current);
        return modes.GroupBy(m => m.Setting).Select(g => g.First()).OrderBy(m => m.hz).ToList();
    }

    static void Run(Mode selected)
    {
        if (!File.Exists(exe)) throw new Exception("game.exe not found. Run INSTALL-PLAYER.cmd first.");
        if (Process.GetProcessesByName("game").Any(p => p.MainWindowTitle == "Marvel: Ultimate Alliance"))
            throw new Exception("Close the running Marvel Ultimate Alliance first.");
        Mode previous = Current();
        bool change = previous.Setting != selected.Setting;
        if (change && ChangeDisplaySettings(ref selected, 2) != 0)
            throw new Exception("This display mode is not supported. Choose another refresh rate.");
        FixControllers();
        bool changed = false;
        try
        {
            if (change)
            {
                if (ChangeDisplaySettings(ref selected, 0) != 0)
                    throw new Exception("Could not apply the display mode.");
                changed = true;
                if (Current().Setting != selected.Setting)
                    throw new Exception("Windows did not apply the selected display mode.");
            }
            var start = new ProcessStartInfo(exe) { WorkingDirectory = game, UseShellExecute = false };
            start.EnvironmentVariables["__COMPAT_LAYER"] = "HighDpiAware";
            using (var process = Process.Start(start))
            {
                MakeBorderless(process);
                process.WaitForExit();
            }
        }
        finally
        {
            if (changed && ChangeDisplaySettings(ref previous, 0) != 0)
                MessageBox.Show("Could not restore the previous display mode. Check the Windows display settings.");
        }
        if (FixControllers().Count > 0)
            MessageBox.Show("Controller buttons were fixed. Restart the game to use them.", "Marvel Ultimate Alliance");
    }

    static void Choose(Mode current, List<Mode> modes)
    {
        var window = new Form { Text = "Marvel Ultimate Alliance", StartPosition = FormStartPosition.CenterScreen,
            ClientSize = new Size(400, 270), FormBorderStyle = FormBorderStyle.FixedDialog,
            MaximizeBox = false, Font = new Font("Segoe UI", 10), BackColor = Color.FromArgb(24, 32, 47),
            ForeColor = Color.White, AutoScaleMode = AutoScaleMode.None };
        window.SuspendLayout();
        var resolution = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, MaxDropDownItems = 12, Bounds = new Rectangle(160, 57, 215, 34) };
        var refresh = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, MaxDropDownItems = 12, Bounds = new Rectangle(160, 103, 215, 34) };
        var play = new Button { Text = "Start game", Bounds = new Rectangle(24, 204, 351, 42),
            FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(28, 99, 177) };
        var status = new Label { Text = "Checking the server…", Bounds = new Rectangle(24, 158, 351, 30) };
        window.Controls.AddRange(new Control[] {
            status,
            new Label { Text = "Current  " + current.Resolution.Replace("x", " × ") + "  ·  " + current.hz + " Hz", Bounds = new Rectangle(24, 16, 351, 30) },
            new Label { Text = "Resolution", Bounds = new Rectangle(24, 60, 135, 30) },
            new Label { Text = "Refresh rate", Bounds = new Rectangle(24, 106, 135, 30) },
            resolution, refresh, play });
        foreach (var menu in new[] { resolution, refresh })
        {
            menu.FlatStyle = FlatStyle.Flat;
            menu.BackColor = Color.FromArgb(43, 55, 73);
            menu.ForeColor = Color.White;
        }
        play.FlatAppearance.BorderSize = 0;
        using (var graphics = window.CreateGraphics())
        {
            float scale = graphics.DpiX / 96f;
            window.ClientSize = Size.Round(new SizeF(400 * scale, 270 * scale));
            foreach (Control control in window.Controls)
            {
                var b = control.Bounds;
                control.Bounds = Rectangle.Round(new RectangleF(b.X * scale, b.Y * scale, b.Width * scale, b.Height * scale));
            }
        }
        window.ResumeLayout(true);
        window.AcceptButton = play;
        var resolutions = modes.OrderByDescending(m => m.width).ThenByDescending(m => m.height)
            .Select(m => m.Resolution).Distinct().ToArray();
        foreach (string size in resolutions)
            resolution.Items.Add(size.Replace("x", " × "));
        List<Mode> choices = null;
        resolution.SelectedIndexChanged += delegate {
            string size = resolutions[resolution.SelectedIndex];
            choices = modes.Where(m => m.Resolution == size).ToList();
            refresh.Items.Clear();
            foreach (var mode in choices) refresh.Items.Add(mode.hz + " Hz");
            int match = choices.FindIndex(m => m.Setting == current.Setting);
            refresh.SelectedIndex = match >= 0 ? match : choices.Count - 1;
        };
        int initial = Array.IndexOf(resolutions, current.Resolution);
        resolution.SelectedIndex = Math.Max(0, initial);
        play.Click += delegate {
            window.Hide();
            try { Run(choices[refresh.SelectedIndex]); window.Close(); }
            catch (Exception e) { MessageBox.Show(e.Message, window.Text); window.Show(); }
        };
        window.Shown += delegate {
            var check = new Thread(delegate() {
                bool open = ServerOpen();
                try { window.BeginInvoke((Action)delegate {
                    status.Text = open ? "Server is running, you can play online" : "Server is off or Tailscale is not connected";
                    status.ForeColor = open ? Color.LightGreen : Color.Orange;
                }); }
                catch (InvalidOperationException) { }
            });
            check.IsBackground = true;
            check.Start();
        };
        Application.Run(window);
    }

    [STAThread]
    static void Main(string[] args)
    {
        try
        {
            Mode current = Current();
            List<Mode> modes = Modes(current);
            if (modes.Count == 0) throw new Exception("No supported display mode found.");
            if (args.Length == 1 && args[0] == "--check")
            {
                File.WriteAllLines(Path.Combine(root, "check.txt"), modes.Select(m => m.Setting));
                return;
            }
            if (args.Length == 2 && args[0] == "--test-controls")
            {
                controls = args[1];
                File.WriteAllLines(Path.Combine(root, "check.txt"), FixControllers());
                return;
            }
            Application.EnableVisualStyles();
            CreateShortcut();
            Choose(current, modes);
        }
        catch (Exception e) { MessageBox.Show(e.Message, "Marvel Ultimate Alliance"); Environment.ExitCode = 1; }
    }
}








