[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^\d+\.\d+$')]
    [string] $MajorMinor,

    [Parameter(Mandatory)]
    [string] $HistoryDirectory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

New-Item -ItemType Directory -Path $HistoryDirectory -Force | Out-Null
$inputParts = $MajorMinor.Split('.')
$major = [long]$inputParts[0]
$minor = [long]$inputParts[1]

$lockName = 'certifbuddy-release-history.lock'
$lockPath = Join-Path $HistoryDirectory $lockName
$lock = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
try {
    $buildFile = Join-Path $HistoryDirectory 'build-history.txt'
    $builds = @()
    if (Test-Path -LiteralPath $buildFile) {
        $builds = @(Get-Content -LiteralPath $buildFile |
            Where-Object { $_ -match '^\d+\.\d+\.\d+$' } |
            ForEach-Object { [version]$_ })
    }

    $highest = $null
    foreach ($build in $builds) {
        if ($null -eq $highest -or $build.Major -gt $highest.Major -or
            ($build.Major -eq $highest.Major -and $build.Minor -gt $highest.Minor)) {
            $highest = $build
        }
    }
    if ($highest -and ($major -lt $highest.Major -or ($major -eq $highest.Major -and $minor -lt $highest.Minor))) {
        Write-Host "##vso[task.logissue type=warning]Requested version $MajorMinor is lower than the highest previous build $($highest.Major).$($highest.Minor)."
        Write-Host "##vso[task.complete result=SucceededWithIssues;]Requested version $MajorMinor is lower than $($highest.Major).$($highest.Minor)"
    }

    $maxBuild = -1
    foreach ($build in $builds) {
        if ($build.Major -eq $major -and $build.Minor -eq $minor) {
            $maxBuild = [Math]::Max($maxBuild, $build.Build)
        }
    }
    $buildNumber = $maxBuild + 1
    $version = "$major.$minor.$buildNumber"

    Add-Content -LiteralPath $buildFile -Value $version -Encoding utf8NoBOM
    Write-Host "Resolved release version: $version"
    Write-Host "##vso[task.setvariable variable=CertifBuddyVersion]$version"
    Write-Host "##vso[task.setvariable variable=CertifBuddyMajorMinor]$MajorMinor"
    Write-Host "##vso[build.updatebuildnumber]$version"
    Write-Output $version
}
finally {
    $lock.Dispose()
    # Keep the lock file as a stable mutex; deleting it can let concurrent runs
    # create a second lock for the same history directory.
}
