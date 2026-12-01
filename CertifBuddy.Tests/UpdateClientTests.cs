using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using CertifBuddy.Desktop;

namespace CertifBuddy.Tests;

[TestClass]
public sealed class UpdateClientTests
{
    [TestMethod]
    public async Task CheckAndOfferAsync_VerifiesHashAndRequiresConfirmation()
    {
        var installerBytes = Encoding.UTF8.GetBytes("signed installer");
        var sha256 = Convert.ToHexString(SHA256.HashData(installerBytes)).ToLowerInvariant();
        var metadata = $$"""
            {"version":"9.0.0","url":"https://certifbuddy.blob.core.windows.net/certifbuddy/releases/9.0.0/CertifBuddy-9.0.0-Setup.exe","sha256":"{{sha256}}"}
            """;
        var handler = new UpdateHandler(metadata, installerBytes);
        using var httpClient = new HttpClient(handler);
        using var updateClient = new UpdateClient(httpClient, _ => true);
        var directory = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            var declined = await updateClient.CheckAndOfferAsync(directory, _ => Task.FromResult(false));
            Assert.AreEqual(UpdateResultKind.Cancelled, declined.Kind);
            Assert.IsEmpty(Directory.GetFiles(directory));

            var ready = await updateClient.CheckAndOfferAsync(directory, _ => Task.FromResult(true));
            Assert.AreEqual(UpdateResultKind.Ready, ready.Kind);
            Assert.IsNotNull(ready.InstallerPath);
            CollectionAssert.AreEqual(installerBytes, await File.ReadAllBytesAsync(ready.InstallerPath));
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [TestMethod]
    public async Task CheckAndOfferAsync_RejectsHashMismatch()
    {
        var installerBytes = Encoding.UTF8.GetBytes("tampered installer");
        var metadata = """
            {"version":"9.0.0","url":"https://certifbuddy.blob.core.windows.net/certifbuddy/releases/9.0.0/CertifBuddy-9.0.0-Setup.exe","sha256":"0000000000000000000000000000000000000000000000000000000000000000"}
            """;
        using var httpClient = new HttpClient(new UpdateHandler(metadata, installerBytes));
        using var updateClient = new UpdateClient(httpClient, _ => true);
        var directory = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            var result = await updateClient.CheckAndOfferAsync(directory, _ => Task.FromResult(true));
            Assert.AreEqual(UpdateResultKind.Failed, result.Kind);
            Assert.AreEqual("L’empreinte de l’installateur ne correspond pas.", result.Message);
            Assert.IsEmpty(Directory.GetFiles(directory));
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [TestMethod]
    public async Task CheckAndOfferAsync_RejectsInvalidSignatureAndRemovesDownloadedFile()
    {
        var installerBytes = Encoding.UTF8.GetBytes("unsigned installer");
        var sha256 = Convert.ToHexString(SHA256.HashData(installerBytes));
        var metadata = $$"""
            {"version":"9.0.0","url":"https://certifbuddy.blob.core.windows.net/certifbuddy/releases/9.0.0/CertifBuddy-9.0.0-Setup.exe","sha256":"{{sha256}}"}
            """;
        using var httpClient = new HttpClient(new UpdateHandler(metadata, installerBytes));
        using var updateClient = new UpdateClient(httpClient, _ => false);
        var directory = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        try
        {
            var result = await updateClient.CheckAndOfferAsync(directory, _ => Task.FromResult(true));

            Assert.AreEqual(UpdateResultKind.Failed, result.Kind);
            Assert.AreEqual("La signature de l’installateur n’a pas pu être vérifiée.", result.Message);
            Assert.IsEmpty(Directory.GetFiles(directory));
        }
        finally
        {
            if (Directory.Exists(directory))
            {
                Directory.Delete(directory, recursive: true);
            }
        }
    }

    [TestMethod]
    public async Task CheckAndOfferAsync_RejectsReleaseUrlOutsideTrustedContainer()
    {
        var metadata = """
            {"version":"9.0.0","url":"https://example.com/CertifBuddy-9.0.0-Setup.exe","sha256":"0000000000000000000000000000000000000000000000000000000000000000"}
            """;
        var handler = new UpdateHandler(metadata, Encoding.UTF8.GetBytes("installer"));
        using var httpClient = new HttpClient(handler);
        using var updateClient = new UpdateClient(httpClient, _ => true);
        var directory = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        try
        {
            var result = await updateClient.CheckAndOfferAsync(directory, _ => Task.FromResult(true));

            Assert.AreEqual(UpdateResultKind.Failed, result.Kind);
            Assert.AreEqual(0, handler.InstallerRequestCount);
            Assert.IsFalse(Directory.Exists(directory));
        }
        finally
        {
            if (Directory.Exists(directory))
            {
                Directory.Delete(directory, recursive: true);
            }
        }
    }

    private sealed class UpdateHandler(string metadata, byte[] installerBytes) : HttpMessageHandler
    {
        public int InstallerRequestCount { get; private set; }

        protected override Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            var isMetadataRequest = request.RequestUri!.AbsoluteUri.EndsWith("latest.json");
            if (!isMetadataRequest)
            {
                InstallerRequestCount++;
            }
            var content = isMetadataRequest
                ? new ByteArrayContent(Encoding.UTF8.GetBytes(metadata))
                : new ByteArrayContent(installerBytes);
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = content });
        }
    }
}
