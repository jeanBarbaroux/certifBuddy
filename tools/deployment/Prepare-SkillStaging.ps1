[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string] $Version,

    [Parameter(Mandatory)]
    [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$source = Join-Path $PSScriptRoot '..\..\SKILLS\bdeck-authoring'
$source = [IO.Path]::GetFullPath($source)
if (Test-Path -LiteralPath $OutputDirectory) {
    Remove-Item -LiteralPath $OutputDirectory -Recurse -Force
}
Copy-Item -LiteralPath $source -Destination $OutputDirectory -Recurse -Force

$skillFiles = Get-ChildItem -LiteralPath $OutputDirectory -Recurse -Include '*.md'
foreach ($file in $skillFiles) {
    $content = [IO.File]::ReadAllText($file.FullName)
    $content = $content.Replace('{{CERTIFBUDDY_VERSION}}', $Version)
    [IO.File]::WriteAllText($file.FullName, $content, [Text.UTF8Encoding]::new($false))
}

Write-Host "Prepared versioned skill staging at $OutputDirectory"
