// Ashen Vow 3D launcher: runs the live project folder with Godot, so every launch
// picks up the current scripts and scenes (no export step).
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows.Forms;

static class Launcher
{
    const string DefaultGodot = @"D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe";
    const string DefaultProject = @"D:\Products\AshenVow\ashen-vow-3d";

    [STAThread]
    static int Main(string[] args)
    {
        string project = FindProject();
        if (project == null)
            return Fail("Couldn't find project.godot next to the launcher or in " + DefaultProject + ".");

        string godot = Environment.GetEnvironmentVariable("GODOT_BIN");
        if (string.IsNullOrEmpty(godot)) godot = DefaultGodot;
        if (!File.Exists(godot))
            return Fail("Godot not found at " + godot + ".\nSet GODOT_BIN to the Godot executable.");

        string extra = string.Join(" ", args.Select(Quote));
        var info = new ProcessStartInfo(godot, "--path " + Quote(project) + (extra.Length > 0 ? " " + extra : ""))
        {
            UseShellExecute = false,
            WorkingDirectory = project,
        };
        Process.Start(info);
        return 0;
    }

    // The exe's own folder or any parent holding project.godot, else the default path.
    static string FindProject()
    {
        for (var dir = new DirectoryInfo(AppDomain.CurrentDomain.BaseDirectory); dir != null; dir = dir.Parent)
            if (File.Exists(Path.Combine(dir.FullName, "project.godot")))
                return dir.FullName;
        return File.Exists(Path.Combine(DefaultProject, "project.godot")) ? DefaultProject : null;
    }

    static string Quote(string s)
    {
        return s.IndexOfAny(new[] { ' ', '\t', '"' }) < 0 ? s : "\"" + s.Replace("\"", "\\\"") + "\"";
    }

    static int Fail(string message)
    {
        MessageBox.Show(message, "Ashen Vow", MessageBoxButtons.OK, MessageBoxIcon.Error);
        return 1;
    }
}
