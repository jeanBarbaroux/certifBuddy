[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Installer,
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string] $Version,
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{3,24}$')][string] $StorageAccount,
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$')][string] $Container,
    [Parameter(Mandatory)][string] $ExpectedPublisher,
    [switch] $InitializeLatest
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path -LiteralPath $Installer)) {
    throw "Installer not found: $Installer"
}
$installerSignature = Get-AuthenticodeSignature -LiteralPath $Installer
if ($installerSignature.Status -ne 'Valid' -or
    $installerSignature.SignerCertificate.Subject -notlike "*$ExpectedPublisher*") {
    throw 'The installer signature is invalid or its publisher is unexpected.'
}

$baseUrl = "https://$StorageAccount.blob.core.windows.net/$Container"
$sha256 = (Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash.ToLowerInvariant()
$releaseDirectory = "releases/$Version"
$installerName = "CertifBuddy-$Version-Setup.exe"
$metadataName = 'latest.json'
$metadataPath = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-$([guid]::NewGuid().ToString('N')).json"
$latestPath = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-latest-$([guid]::NewGuid().ToString('N')).json"
$publicPayloadPath = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-public-$([guid]::NewGuid().ToString('N')).exe"

try {
    $metadata = [ordered]@{
        version = $Version
        url = "$baseUrl/$releaseDirectory/$installerName"
        sha256 = $sha256
    }
    [IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json -Compress), [Text.UTF8Encoding]::new($false))

    $latestExists = & az storage blob exists --account-name $StorageAccount --container-name $Container `
        --name $metadataName --auth-mode login --query exists --output tsv --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the current latest-release state.' }
    $latestEtag = $null
    if ($latestExists -eq 'true') {
        $latestEtag = & az storage blob show --account-name $StorageAccount --container-name $Container `
            --name $metadataName --auth-mode login --query properties.etag --output tsv --only-show-errors
        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($latestEtag)) {
            throw 'The current latest-release ETag could not be read.'
        }
        & az storage blob download --account-name $StorageAccount --container-name $Container `
            --name $metadataName --file $latestPath --auth-mode login --if-match $latestEtag `
            --output none --only-show-errors
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the current latest-release metadata.' }
        try {
            $currentMetadata = Get-Content -LiteralPath $latestPath -Raw | ConvertFrom-Json
            $currentVersion = [version]$currentMetadata.version
        }
        catch {
            throw 'The current latest-release metadata is invalid; refusing to publish.'
        }
        if ([version]$Version -le $currentVersion) {
            throw "Release $Version must be higher than the published version $currentVersion."
        }
    }
    elseif (-not $InitializeLatest) {
        throw 'latest.json is missing. Enable InitializeLatest explicitly for the first publication.'
    }

    $existingRelease = & az storage blob list --account-name $StorageAccount --container-name $Container --prefix "$releaseDirectory/" --auth-mode login --output tsv --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Azure Storage release check failed.' }
    if (-not [string]::IsNullOrWhiteSpace((@($existingRelease) -join ''))) {
        throw "Release $Version already exists in immutable storage."
    }

    & az storage blob upload --account-name $StorageAccount --container-name $Container --name "$releaseDirectory/$installerName" --file $Installer --overwrite false --auth-mode login --content-type application/octet-stream --content-cache-control public,immutable --output none --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Installer upload failed; latest.json was not changed.' }

    Invoke-WebRequest -Uri $metadata.url -OutFile $publicPayloadPath
    if ((Get-FileHash -LiteralPath $publicPayloadPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sha256) {
        throw 'Public installer download does not match its SHA-256 metadata.'
    }
    $publicSignature = Get-AuthenticodeSignature -LiteralPath $publicPayloadPath
    if ($publicSignature.Status -ne 'Valid' -or
        $publicSignature.SignerCertificate.Subject -notlike "*$ExpectedPublisher*") {
        throw 'Public installer signature verification failed.'
    }

    $download = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-$([guid]::NewGuid().ToString('N')).exe"
    try {
        & az storage blob download --account-name $StorageAccount --container-name $Container --name "$releaseDirectory/$installerName" --file $download --auth-mode login --output none --only-show-errors
        if ($LASTEXITCODE -ne 0) { throw 'Installer public payload verification failed.' }
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sha256) {
            throw 'Downloaded installer does not match its SHA-256 metadata.'
        }
    }
    finally {
        Remove-Item -LiteralPath $download -Force -ErrorAction SilentlyContinue
    }

    $latestUploadArguments = @(
        'storage', 'blob', 'upload', '--account-name', $StorageAccount,
        '--container-name', $Container, '--name', $metadataName, '--file', $metadataPath,
        '--auth-mode', 'login', '--content-type', 'application/json',
        '--content-cache-control', 'no-cache', '--output', 'none', '--only-show-errors'
    )
    if ($latestEtag) {
        $latestUploadArguments += @('--overwrite', 'true', '--if-match', $latestEtag)
    }
    else {
        $latestUploadArguments += @('--overwrite', 'false')
    }
    & az @latestUploadArguments
    if ($LASTEXITCODE -ne 0) { throw 'Latest-release metadata publication failed.' }

    $publishedMetadata = Invoke-RestMethod -Uri "$baseUrl/$metadataName" -Headers @{ 'Cache-Control' = 'no-cache' }
    if ($publishedMetadata.version -ne $Version -or
        $publishedMetadata.url -ne $metadata.url -or
        $publishedMetadata.sha256 -ne $sha256) {
        throw 'The public latest-release metadata does not match the verified installer.'
    }
    Write-Host "Verified and published Certif Buddy $Version"
}
finally {
    foreach ($path in @($metadataPath, $latestPath, $publicPayloadPath)) {
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    }
}
