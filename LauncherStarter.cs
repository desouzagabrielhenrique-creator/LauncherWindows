using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class LauncherStarter
{
    [STAThread]
    private static void Main()
    {
        try
        {
            var script = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Launcher.ps1");
            if (!File.Exists(script))
                throw new FileNotFoundException("Extraia todos os arquivos do pacote antes de abrir.", script);

            var system = Environment.SystemDirectory;
            if (Environment.Is64BitOperatingSystem && !Environment.Is64BitProcess)
                system = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "Sysnative");
            var engine = Path.Combine(system, @"WindowsPowerShell\v1.0\powershell.exe");
            var info = new ProcessStartInfo(engine)
            {
                Arguments = "-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File \"" + script + "\"",
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardError = true
            };
            using (var child = Process.Start(info))
            {
                var errors = child.StandardError.ReadToEnd();
                child.WaitForExit();
                if (child.ExitCode != 0)
                    throw new InvalidOperationException(string.IsNullOrWhiteSpace(errors)
                        ? "O Windows PowerShell não conseguiu abrir o launcher."
                        : errors.Trim());
            }
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "Launcher Windows", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}

