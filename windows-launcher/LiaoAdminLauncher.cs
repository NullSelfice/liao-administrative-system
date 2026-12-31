using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("Liao Administrative System")]
[assembly: AssemblyDescription("Single-file launcher for the Liao Administrative System admin console")]
[assembly: AssemblyProduct("Liao Administrative System")]
[assembly: AssemblyCompany("Liao")]
[assembly: AssemblyVersion("1.0.1.0")]
[assembly: AssemblyFileVersion("1.0.1.0")]

internal static class LiaoAdminLauncher
{
    private const string PayloadResource = "LiaoAdminPayload.zip";
    private const string AppVersion = "1.0.1";
    private const string InnerExe = "liao_admin.exe";

    [STAThread]
    private static int Main(string[] args)
    {
        try
        {
            string appRoot = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "LiaoAdministrativeSystem",
                "app",
                AppVersion);
            string marker = Path.Combine(appRoot, ".ready");
            string exePath = Path.Combine(appRoot, InnerExe);

            if (!File.Exists(marker) || !File.Exists(exePath))
            {
                Directory.CreateDirectory(appRoot);
                string fullRoot = Path.GetFullPath(appRoot);
                string prefix = fullRoot.EndsWith(Path.DirectorySeparatorChar.ToString()) ? fullRoot : fullRoot + Path.DirectorySeparatorChar;

                using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(PayloadResource))
                {
                    if (stream == null) throw new InvalidOperationException("Embedded application payload was not found.");
                    using (ZipArchive archive = new ZipArchive(stream, ZipArchiveMode.Read))
                    {
                        foreach (ZipArchiveEntry entry in archive.Entries)
                        {
                            string destination = Path.GetFullPath(Path.Combine(fullRoot, entry.FullName));
                            if (!destination.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) continue;
                            if (entry.FullName.EndsWith("/") || entry.FullName.EndsWith("\\"))
                            {
                                Directory.CreateDirectory(destination);
                                continue;
                            }
                            string directory = Path.GetDirectoryName(destination);
                            if (!string.IsNullOrEmpty(directory)) Directory.CreateDirectory(directory);
                            entry.ExtractToFile(destination, true);
                        }
                    }
                }

                File.WriteAllText(marker, "ok", Encoding.UTF8);
            }

            ProcessStartInfo startInfo = new ProcessStartInfo();
            startInfo.FileName = exePath;
            startInfo.WorkingDirectory = appRoot;
            startInfo.UseShellExecute = false;
            startInfo.Arguments = QuoteArguments(args);
            Process.Start(startInfo);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Liao Administrative System could not start:\n\n" + ex.Message,
                "Liao Administrative System",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            return 1;
        }
    }

    private static string QuoteArguments(string[] args)
    {
        if (args == null || args.Length == 0) return "";
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < args.Length; i++)
        {
            if (i > 0) builder.Append(' ');
            builder.Append(Quote(args[i] ?? ""));
        }
        return builder.ToString();
    }

    private static string Quote(string value)
    {
        if (value.Length > 0 && value.IndexOfAny(new char[] { ' ', '\t', '"' }) < 0) return value;
        StringBuilder builder = new StringBuilder();
        builder.Append('"');
        int backslashes = 0;
        foreach (char c in value)
        {
            if (c == '\\')
            {
                backslashes++;
                continue;
            }
            if (c == '"')
            {
                builder.Append('\\', backslashes * 2 + 1);
                builder.Append('"');
                backslashes = 0;
                continue;
            }
            if (backslashes > 0)
            {
                builder.Append('\\', backslashes);
                backslashes = 0;
            }
            builder.Append(c);
        }
        if (backslashes > 0) builder.Append('\\', backslashes * 2);
        builder.Append('"');
        return builder.ToString();
    }
}
