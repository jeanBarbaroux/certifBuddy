[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^\d+\.\d+$')]
    [string] $MajorMinor,

    [string] $HistoryDirectory,

    [string] $StorageAccount,

    [string] $Container
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($HistoryDirectory) -and
    ([string]::IsNullOrWhiteSpace($StorageAccount) -or [string]::IsNullOrWhiteSpace($Container))) {
    throw 'Provide either HistoryDirectory or both StorageAccount and Container.'
}

$inputParts = $MajorMinor.Split('.')
$major = [long]$inputParts[0]
$minor = [long]$inputParts[1]
if ($major -gt 65534 -or $minor -gt 65534) {
    throw 'Major and minor components must be between 0 and 65534.'
}

$temporaryHistory = $null
$historyFile = $null
$historyEtag = $null
$summaryPath = $null
$historyBlob = 'release-history/build-history.txt'

if (-not [string]::IsNullOrWhiteSpace($StorageAccount)) {
    $temporaryHistory = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-history-$([guid]::NewGuid().ToString('N')).txt"
    $exists = & az storage blob exists --account-name $StorageAccount --container-name $Container `
        --name $historyBlob --auth-mode login --query exists --output tsv --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Could not read persistent release history state.' }

    if ($exists -ne 'true') {
        [IO.File]::WriteAllText($temporaryHistory, '', [Text.UTF8Encoding]::new($false))
        & az storage blob upload --account-name $StorageAccount --container-name $Container `
            --name $historyBlob --file $temporaryHistory --auth-mode login --overwrite false `
            --output none --only-show-errors
        if ($LASTEXITCODE -ne 0) {
            $exists = & az storage blob exists --account-name $StorageAccount --container-name $Container `
                --name $historyBlob --auth-mode login --query exists --output tsv --only-show-errors
            if ($LASTEXITCODE -ne 0 -or $exists -ne 'true') {
                throw 'Could not initialize persistent release history state.'
            }
        }
    }

    $historyEtag = & az storage blob show --account-name $StorageAccount --container-name $Container `
        --name $historyBlob --auth-mode login --query properties.etag --output tsv --only-show-errors
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($historyEtag)) {
        throw 'Could not read release history ETag.'
    }
    & az storage blob download --account-name $StorageAccount --container-name $Container `
        --name $historyBlob --file $temporaryHistory --auth-mode login --if-match $historyEtag `
        --output none --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw 'Could not download persistent release history state.' }
    $historyFile = $temporaryHistory
}
else {
    New-Item -ItemType Directory -Path $HistoryDirectory -Force | Out-Null
    $historyFile = Join-Path $HistoryDirectory 'build-history.txt'
}

$lock = $null
if (-not [string]::IsNullOrWhiteSpace($HistoryDirectory)) {
    $lockPath = Join-Path $HistoryDirectory 'certifbuddy-release-history.lock'
    $lock = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
}
try {
    $builds = @()
    if (Test-Path -LiteralPath $historyFile) {
        $historyLines = @(Get-Content -LiteralPath $historyFile)
        foreach ($line in $historyLines) {
            if ($line -notmatch '^\d+\.\d+\.\d+$') {
                throw "Persistent release history contains an invalid version: $line"
            }
        }
        $builds = @($historyLines | ForEach-Object { [version]$_ })
    }

    $highest = $null
    foreach ($build in $builds) {
        if ($null -eq $highest -or $build.Major -gt $highest.Major -or
            ($build.Major -eq $highest.Major -and $build.Minor -gt $highest.Minor)) {
            $highest = $build
        }
    }
    $warning = $null
    if ($highest -and ($major -lt $highest.Major -or ($major -eq $highest.Major -and $minor -lt $highest.Minor))) {
        $warning = "Requested version $MajorMinor is lower than the highest previous build $($highest.Major).$($highest.Minor)."
        Write-Host "##vso[task.logissue type=warning]$warning"
    }

    $maxBuild = -1
    foreach ($build in $builds) {
        if ($build.Major -eq $major -and $build.Minor -eq $minor) {
            $maxBuild = [Math]::Max($maxBuild, $build.Build)
        }
    }
    $buildNumber = $maxBuild + 1
    if ($buildNumber -gt 65534) {
        throw "Build number overflow for version series $major.$minor."
    }
    $version = "$major.$minor.$buildNumber"

    Add-Content -LiteralPath $historyFile -Value $version -Encoding utf8NoBOM

    if (-not [string]::IsNullOrWhiteSpace($StorageAccount)) {
        & az storage blob upload --account-name $StorageAccount --container-name $Container `
            --name $historyBlob --file $historyFile --auth-mode login --overwrite true `
            --if-match $historyEtag --output none --only-show-errors
        if ($LASTEXITCODE -ne 0) { throw 'Persistent release history changed concurrently; no version was reserved.' }
    }

    Write-Host "Resolved release version: $version"
    Write-Host "##vso[task.setvariable variable=CertifBuddyVersion]$version"
    Write-Host "##vso[task.setvariable variable=CertifBuddyMajorMinor]$MajorMinor"
    Write-Host "##vso[build.updatebuildnumber]$version"
    $summaryPath = Join-Path ([IO.Path]::GetTempPath()) "certifbuddy-release-summary-$([guid]::NewGuid().ToString('N')).md"
    $summary = "# Certif Buddy release`n`nVersion: **$version**"
    if ($warning) {
        $summary += "`n`n> **Version regression warning:** $warning"
    }
    [IO.File]::WriteAllText($summaryPath, $summary, [Text.UTF8Encoding]::new($false))
    Write-Host "##vso[task.uploadsummary]$summaryPath"
    Write-Output $version
}
finally {
    if ($lock) {
        $lock.Dispose()
    }
    if ($temporaryHistory -and (Test-Path -LiteralPath $temporaryHistory)) {
        Remove-Item -LiteralPath $temporaryHistory -Force
    }
    if ($summaryPath -and (Test-Path -LiteralPath $summaryPath)) {
        Remove-Item -LiteralPath $summaryPath -Force
    }
}
