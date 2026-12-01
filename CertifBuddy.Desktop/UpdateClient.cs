using System.Net.Http;
using System.Net.Http.Headers;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Security.Cryptography;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Text.Json;

namespace CertifBuddy.Desktop;

public sealed class UpdateClient : IDisposable
{
    private const string MetadataUrl = "https://certifbuddy.blob.core.windows.net/certifbuddy/latest.json";
    private readonly HttpClient _httpClient;
    private readonly Func<string, bool>? _verifySignature;

    internal UpdateClient(HttpClient? httpClient = null, Func<string, bool>? verifySignature = null)
    {
        _httpClient = httpClient ?? new HttpClient();
        _httpClient.Timeout = TimeSpan.FromSeconds(5);
        _httpClient.DefaultRequestHeaders.CacheControl = new CacheControlHeaderValue { NoCache = true };
        _verifySignature = verifySignature ?? VerifyAuthenticodeSignature;
    }

    public async Task<UpdateResult> CheckAndOfferAsync(
        string downloadDirectory,
        Func<UpdateMetadata, Task<bool>>? confirm = null,
        CancellationToken cancellationToken = default)
    {
        try
        {
            using var response = await _httpClient.GetAsync(MetadataUrl, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                return UpdateResult.Failed("Les informations de mise à jour sont indisponibles.");
            }

            await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
            var metadata = await JsonSerializer.DeserializeAsync<UpdateMetadata>(stream,
                new JsonSerializerOptions { PropertyNameCaseInsensitive = true }, cancellationToken);
            if (metadata is null || !IsValidMetadata(metadata))
            {
                return UpdateResult.Failed("Les informations de mise à jour sont invalides.");
            }
            if (!Version.TryParse(GetApplicationVersion(), out var current) ||
                !Version.TryParse(metadata.Version, out var available) ||
                available <= current)
            {
                return UpdateResult.Current();
            }
            if (confirm is not null && !await confirm(metadata))
            {
                return UpdateResult.Cancelled();
            }

            var installerPath = Path.Combine(downloadDirectory,
                $"CertifBuddy-{metadata.Version}-Setup.exe");
            using var installerResponse = await _httpClient.GetAsync(metadata.Url, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
            if (!installerResponse.IsSuccessStatusCode)
            {
                return UpdateResult.Failed("L’installateur de mise à jour n’a pas pu être téléchargé.");
            }
            await using (var source = await installerResponse.Content.ReadAsStreamAsync(cancellationToken))
            await using (var destination = File.Create(installerPath))
            {
                await source.CopyToAsync(destination, cancellationToken);
            }
            if (!VerifySha256(installerPath, metadata.Sha256))
            {
                return UpdateResult.Failed("L’empreinte de l’installateur ne correspond pas.");
            }
            if (_verifySignature is not null && !_verifySignature(installerPath))
            {
                return UpdateResult.Failed("La signature de l’installateur n’a pas pu être vérifiée.");
            }
            return UpdateResult.Ready(installerPath);
        }
        catch (Exception)
        {
            return UpdateResult.Failed("La recherche de mise à jour a échoué.");
        }
    }

    public static string GetApplicationVersion()
    {
        var informationalVersion =
            typeof(App).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion
            ?? typeof(App).Assembly.GetName().Version?.ToString(3)
            ?? "0.0.0";
        var metadataSeparator = informationalVersion.IndexOf('+');
        return metadataSeparator >= 0
            ? informationalVersion[..metadataSeparator]
            : informationalVersion;
    }

    private static bool IsValidMetadata(UpdateMetadata metadata)
    {
        if (!Version.TryParse(metadata.Version, out var version) ||
            version.Build < 0 ||
            string.IsNullOrWhiteSpace(metadata.Url) ||
            !Uri.TryCreate(metadata.Url, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps ||
            string.IsNullOrWhiteSpace(metadata.Sha256) ||
            metadata.Sha256.Length != 64)
        {
            return false;
        }
        return metadata.Sha256.All(character =>
            character is >= '0' and <= '9' or >= 'a' and <= 'f' or >= 'A' and <= 'F');
    }

    private static bool VerifySha256(string path, string expected)
    {
        using var stream = File.OpenRead(path);
        var actual = Convert.ToHexString(SHA256.HashData(stream));
        return string.Equals(actual, expected, StringComparison.OrdinalIgnoreCase);
    }

    private static bool VerifyAuthenticodeSignature(string path)
    {
        var fileInfo = new WinTrustFileInfo
        {
            cbStruct = (uint)Marshal.SizeOf<WinTrustFileInfo>(),
            pcwszFilePath = path,
            hFile = IntPtr.Zero,
            pgKnownSubject = IntPtr.Zero
        };
        var fileInfoPointer = Marshal.AllocHGlobal(Marshal.SizeOf<WinTrustFileInfo>());
        try
        {
            Marshal.StructureToPtr(fileInfo, fileInfoPointer, false);
            var trustData = new WinTrustData
            {
                cbStruct = (uint)Marshal.SizeOf<WinTrustData>(),
                dwUIChoice = WinTrustDataNone,
                fdwRevocationChecks = 0,
                dwUnionChoice = 1,
                dwStateAction = 0,
                dwProvFlags = 0,
                pwszURLReference = IntPtr.Zero,
                hWVTStateData = IntPtr.Zero,
                pPolicyCallbackData = IntPtr.Zero,
                pSIPClientData = IntPtr.Zero,
                pInfo = fileInfoPointer
            };
            var actionGuid = WinTrustActionGuid;
            return WinVerifyTrust(IntPtr.Zero, ref actionGuid, ref trustData) == 0;
        }
        finally
        {
            Marshal.FreeHGlobal(fileInfoPointer);
        }
    }

    private static readonly Guid WinTrustActionGuid =
        new("00AAC56B-CD44-11d0-8CC2-00C04FC295EE");
    private const uint WinTrustDataNone = 2;

    [DllImport("wintrust.dll", ExactSpelling = true)]
    private static extern int WinVerifyTrust(IntPtr hwnd, ref Guid pgActionID, ref WinTrustData pWTD);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct WinTrustFileInfo
    {
        public uint cbStruct;
        public string pcwszFilePath;
        public IntPtr hFile;
        public IntPtr pgKnownSubject;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct WinTrustData
    {
        public uint cbStruct;
        public IntPtr pPolicyCallbackData;
        public IntPtr pSIPClientData;
        public uint dwUIChoice;
        public uint fdwRevocationChecks;
        public uint dwUnionChoice;
        public IntPtr pInfo;
        public uint dwStateAction;
        public IntPtr hWVTStateData;
        public IntPtr pwszURLReference;
        public uint dwProvFlags;
        public uint dwUIContext;
    }

    public void Dispose() => _httpClient.Dispose();
}

public sealed class UpdateMetadata
{
    public string Version { get; init; } = "";
    public string Url { get; init; } = "";
    public string Sha256 { get; init; } = "";
}

public sealed class UpdateResult
{
    public UpdateResultKind Kind { get; }
    public string? InstallerPath { get; }
    public string? Message { get; }

    private UpdateResult(UpdateResultKind kind, string? installerPath = null, string? message = null)
    {
        Kind = kind;
        InstallerPath = installerPath;
        Message = message;
    }

    internal static UpdateResult Ready(string path) => new(UpdateResultKind.Ready, installerPath: path);
    internal static UpdateResult Failed(string message) => new(UpdateResultKind.Failed, message: message);
    internal static UpdateResult Current() => new(UpdateResultKind.Current);
    internal static UpdateResult Cancelled() => new(UpdateResultKind.Cancelled);
}

public enum UpdateResultKind
{
    Ready,
    Failed,
    Current,
    Cancelled
}
