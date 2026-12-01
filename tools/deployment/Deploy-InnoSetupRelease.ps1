[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Installer,
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string] $Version,
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{3,24}$')][string] $StorageAccount,
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$')][string] $Container
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path -LiteralPath $Installer)) {
    throw "Installer not found: $Installer"
}

$baseUrl = "https://$StorageAccount.blob.core.windows.net/$Container"
$sha256 = (Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash.ToLowerInvariant()
$releaseDirectory = "releases/$Version"
$installerName = "CertifBuddy-$Version-Setup.exe"
$metadataName = 'latest.json'
$metadataPath = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-$([guid]::NewGuid().ToString('N')).json"

try {
    $metadata = [ordered]@{
        version = $Version
        url = "$baseUrl/$releaseDirectory/$installerName"
        sha256 = $sha256
    }
    [IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json -Compress), [Text.UTF8Encoding]::new($false))

    $existingRelease = & az storage blob list --account-name $StorageAccount --container-name $Container --prefix "$releaseDirectory/" --auth-mode login --output tsv --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Azure Storage release check failed.' }
    if (-not [string]::IsNullOrWhiteSpace((@($existingRelease) -join ''))) {
        throw "Release $Version already exists in immutable storage."
    }

    & az storage blob upload --account-name $StorageAccount --container-name $Container --name "$releaseDirectory/$installerName" --file $Installer --overwrite false --auth-mode login --content-type application/octet-stream --content-cache-control public,immutable --output none --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Installer upload failed; latest.json was not changed.' }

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

    & az storage blob upload --account-name $StorageAccount --container-name $Container --name $metadataName --file $metadataPath --overwrite true --auth-mode login --content-type application/json --content-cache-control no-cache --output none --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Latest-release metadata publication failed.' }

    Invoke-RestMethod -Uri "$baseUrl/$metadataName" -Headers @{ 'Cache-Control' = 'no-cache' }
    Write-Host "Verified and published Certif Buddy $Version"
}
finally {
    Remove-Item -LiteralPath $metadataPath -Force -ErrorAction SilentlyContinue
}
