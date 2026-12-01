[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $CliPath,
    [switch] $AddToPath,
    [switch] $RegisterMcp,
    [switch] $Silent,
    [switch] $Uninstall
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$installStatePath = Join-Path $env:LOCALAPPDATA 'CertifBuddy\installer-state.json'
$state = [ordered]@{
    addToPath = [bool]$AddToPath
    registerMcp = [bool]$RegisterMcp
}

function Update-UserPath {
    param([bool] $Enable)
    $registryPath = 'Registry::HKEY_CURRENT_USER\Environment'
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    $cliDirectory = [IO.Path]::GetDirectoryName($CliPath)
    $entries = @($current -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })

    if ($Enable) {
        if ($entries -notcontains $cliDirectory) {
            $entries += $cliDirectory
        }
    }
    else {
        $entries = @($entries | Where-Object { $_ -ine $cliDirectory })
    }

    [Environment]::SetEnvironmentVariable('Path', (($entries -join ';').Trim(';')), 'User')
}

function Test-CopilotCli {
    $command = Get-Command copilot -CommandType Application -ErrorAction SilentlyContinue
    return $null -ne $command
}

if ($Uninstall) {
    Update-UserPath -Enable:$false
    if (Test-CopilotCli) {
        $configPath = Join-Path $env:USERPROFILE '.copilot\mcp-config.json'
        if (Test-Path -LiteralPath $configPath) {
            try {
                $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
                $server = $config.mcpServers.certifbuddy
                if ($server -and $server.command -ieq $CliPath -and @($server.args) -contains 'mcp') {
                    $config.mcpServers.PSObject.Properties.Remove('certifbuddy')
                    $config | ConvertTo-Json -Depth 10 |
                        Set-Content -LiteralPath $configPath -Encoding utf8NoBOM
                }
            }
            catch {
                if (-not $Silent) { throw }
            }
        }
    }
    exit 0
}

New-Item -ItemType Directory -Path ([IO.Path]::GetDirectoryName($installStatePath)) -Force | Out-Null

if ($AddToPath) {
    Update-UserPath -Enable:$true
}

if ($RegisterMcp) {
    if (-not (Test-CopilotCli)) {
        Write-Warning 'GitHub Copilot CLI was not detected; MCP registration was skipped.'
        $state.registerMcp = $false
    }
    else {
        & copilot mcp add certifbuddy -- $CliPath mcp
        if ($LASTEXITCODE -ne 0) {
            if (-not $Silent) { throw 'GitHub Copilot CLI MCP registration failed.' }
            $state.registerMcp = $false
        }
    }
}

$state | ConvertTo-Json -Compress |
    Set-Content -LiteralPath $installStatePath -Encoding utf8NoBOM
