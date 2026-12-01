using System.Text.RegularExpressions;
using System.Xml.Linq;
using CertifBuddy.Core;
using CertifBuddy.Infrastructure;

namespace CertifBuddy.Tests;

/// <summary>
/// Garde-fous statiques de l’US-013 : pas de réseau, de journalisation du contenu,
/// de télémétrie, de démarrage automatique ni de surveillance globale.
/// </summary>
[TestClass]
public sealed class PrivacyGuardTests
{
    private static readonly string[] ApplicationProjects =
    [
        "CertifBuddy.Core",
        "CertifBuddy.Infrastructure",
        "CertifBuddy.Desktop"
    ];

    private static readonly (string Concern, Regex Pattern)[] ForbiddenSourcePatterns =
    [
        ("network", new Regex(@"\b(HttpClient|HttpWebRequest|WebRequest|WebClient|TcpClient|UdpClient|TcpListener|ClientWebSocket|Dns\.)", RegexOptions.CultureInvariant)),
        ("network", new Regex(@"System\.Net\.(Http|Sockets|WebSockets|Mail)", RegexOptions.CultureInvariant)),
        ("network", new Regex("https?://", RegexOptions.CultureInvariant)),
        ("external process", new Regex(@"\bProcess\.Start\b", RegexOptions.CultureInvariant)),
        ("diagnostic log", new Regex(@"\b(Console\.(Write|WriteLine|Error|Out)|Debug\.(Write|WriteLine|Print)|Trace\.|EventLog\b|EventSource\b|ILogger\b)", RegexOptions.CultureInvariant)),
        ("auto-start", new Regex(@"\b(Registry|RegistryKey)\b|SpecialFolder\.(Startup|CommonStartup)|CurrentVersion\\\\Run|schtasks", RegexOptions.CultureInvariant)),
        ("global monitoring", new Regex(@"\b(SetWindowsHookEx|GetAsyncKeyState|GetKeyboardState|RegisterHotKey|RegisterRawInputDevices|CopyFromScreen|BitBlt|PrintWindow)\b", RegexOptions.CultureInvariant))
    ];

    // Launch at Windows startup is an explicit, opt-out user option: only its dedicated class may
    // write the current user's Run entry. Following the Windows theme only reads the app-mode value.
    private static readonly (string Concern, string RelativePath)[] AllowedSources =
    [
        ("auto-start", Path.Combine("CertifBuddy.Desktop", "StartupRegistration.cs")),
        ("auto-start", Path.Combine("CertifBuddy.Desktop", "SystemThemeReader.cs")),
        // The update mechanism is opt-in at launch and is the explicitly specified distribution path.
        ("network", Path.Combine("CertifBuddy.Desktop", "UpdateClient.cs")),
        // Launching the verified update installer is an explicit, confirmed update action.
        ("external process", Path.Combine("CertifBuddy.Desktop", "App.xaml.cs")),
        // Explicit external navigation opens only the fixed resources wiki in the user's browser.
        ("network", Path.Combine("CertifBuddy.Desktop", "MainWindow.Navigation.cs"))
    ];

    // Formatting a web URI and opening one on explicit navigation do not connect the app to a service.
    private static readonly (string Concern, string RelativePath, string Source)[] AllowedSourceLines =
    [
        ("network", Path.Combine("CertifBuddy.Desktop", "LinkifiedTextBlock.cs"),
            "? $\"https://{linkText}\""),
        ("external process", Path.Combine("CertifBuddy.Desktop", "ExternalBrowser.cs"),
            "using var process = Process.Start(new ProcessStartInfo(uri.AbsoluteUri)")
    ];

    private static readonly Regex ForbiddenPackages = new(
        @"ApplicationInsights|OpenTelemetry|Sentry|Serilog|NLog|log4net|Microsoft\.Extensions\.Logging|AppCenter|Mixpanel|Segment|Azure\.|Refit|RestSharp|Flurl|Grpc|System\.Net\.Http",
        RegexOptions.CultureInvariant | RegexOptions.IgnoreCase);

    private static readonly string[] ForbiddenAssemblyReferences =
    [
        "System.Net.Http",
        "System.Net.Sockets",
        "System.Net.Requests",
        "System.Net.WebClient",
        "System.Net.WebSockets",
        "System.Net.WebSockets.Client",
        "System.Net.NameResolution",
        "System.Net.Mail"
    ];

    [TestMethod]
    public void ApplicationSources_DoNotUseNetworkLoggingAutoStartOrGlobalMonitoringApis()
    {
        var violations = new List<string>();
        foreach (var project in ApplicationProjects)
        {
            var projectDirectory = Path.Combine(FindRepositoryRoot(), project);
            foreach (var file in EnumerateSourceFiles(projectDirectory))
            {
                var lines = File.ReadAllLines(file);
                var relativePath = Path.GetRelativePath(FindRepositoryRoot(), file);
                for (var index = 0; index < lines.Length; index++)
                {
                    var source = lines[index].Trim();
                    foreach (var (concern, pattern) in ForbiddenSourcePatterns)
                    {
                        if (pattern.IsMatch(source)
                            && !AllowedSources.Contains((concern, relativePath))
                            && !AllowedSourceLines.Contains((concern, relativePath, source)))
                        {
                            violations.Add($"{relativePath}:{index + 1} ({concern}): {source}");
                        }
                    }
                }
            }
        }

        Assert.IsEmpty(violations, string.Join(Environment.NewLine, violations));
    }

    [TestMethod]
    public void Projects_DoNotReferenceTelemetryLoggingOrRemoteServicePackages()
    {
        var repositoryRoot = FindRepositoryRoot();
        var projectFiles = Directory.EnumerateFiles(repositoryRoot, "*.csproj", SearchOption.AllDirectories)
            .Where(path => !IsBuildOutput(path))
            .ToArray();
        Assert.IsGreaterThanOrEqualTo(ApplicationProjects.Length, projectFiles.Length);

        var violations = projectFiles
            .SelectMany(path => XDocument.Load(path)
                .Descendants("PackageReference")
                .Select(reference => (Path: path, Include: (string?)reference.Attribute("Include") ?? string.Empty)))
            .Where(reference => ForbiddenPackages.IsMatch(reference.Include))
            .Select(reference => $"{Path.GetFileName(reference.Path)}: {reference.Include}")
            .ToArray();

        Assert.IsEmpty(violations, string.Join(Environment.NewLine, violations));
    }

    [TestMethod]
    public void CoreAndInfrastructureAssemblies_DoNotReferenceNetworkingAssemblies()
    {
        var references = new[] { typeof(UiText).Assembly, typeof(LocalStore).Assembly }
            .SelectMany(assembly => assembly.GetReferencedAssemblies())
            .Select(reference => reference.Name)
            .ToArray();

        foreach (var forbidden in ForbiddenAssemblyReferences)
        {
            Assert.DoesNotContain(forbidden, references);
        }
    }

    private static IEnumerable<string> EnumerateSourceFiles(string projectDirectory) =>
        Directory.EnumerateFiles(projectDirectory, "*.cs", SearchOption.AllDirectories)
            .Where(path => !IsBuildOutput(path));

    private static bool IsBuildOutput(string path)
    {
        var segments = path.Split(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        return segments.Any(segment => segment is "bin" or "obj" or "TestResults");
    }

    private static string FindRepositoryRoot()
    {
        for (var directory = new DirectoryInfo(AppContext.BaseDirectory);
             directory is not null;
             directory = directory.Parent)
        {
            if (File.Exists(Path.Combine(directory.FullName, "CertifBuddy.sln")))
            {
                return directory.FullName;
            }
        }

        throw new InvalidOperationException("CertifBuddy.sln is not an ancestor of the test output directory.");
    }
}
