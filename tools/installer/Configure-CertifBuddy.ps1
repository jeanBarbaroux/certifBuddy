[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $CliPath,
    [switch] $AddToPath,
    [switch] $PathOptionSpecified,
    [switch] $RegisterMcp,
    [switch] $McpOptionSpecified,
    [switch] $Silent,
    [switch] $Uninstall
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$installStatePath = Join-Path $env:LOCALAPPDATA 'CertifBuddy\installer-state.json'
$installStateDirectory = [IO.Path]::GetDirectoryName($installStatePath)
$cliPath = [IO.Path]::GetFullPath($CliPath)
$cliDirectory = [IO.Path]::GetDirectoryName($cliPath)
$configPath = Join-Path $env:USERPROFILE '.copilot\mcp-config.json'

function ConvertTo-Hashtable($value) {
    if ($value -is [System.Management.Automation.PSCustomObject]) {
        $result = @{}
        foreach ($property in $value.PSObject.Properties) {
            $result[$property.Name] = ConvertTo-Hashtable $property.Value
        }
        return $result
    }
    if ($value -is [System.Array]) {
        $result = @()
        foreach ($item in $value) {
            $result += ,(ConvertTo-Hashtable $item)
        }
        return ,$result
    }
    return $value
}

$state = [ordered]@{
    addToPath = [bool]$AddToPath
    pathAddedByInstaller = $false
    pathAddedPath = ''
    registerMcp = [bool]$RegisterMcp
    mcpAddedByInstaller = $false
    mcpCommandPath = $cliPath
}

if (Test-Path -LiteralPath $installStatePath) {
    $previousState = ConvertTo-Hashtable (Get-Content -LiteralPath $installStatePath -Raw | ConvertFrom-Json)
    foreach ($key in @('addToPath', 'pathAddedByInstaller', 'pathAddedPath', 'registerMcp', 'mcpAddedByInstaller', 'mcpCommandPath')) {
        if ($previousState.ContainsKey($key)) {
            $state[$key] = $previousState[$key]
        }
    }
}
if ($state.pathAddedByInstaller -and [string]::IsNullOrWhiteSpace($state.pathAddedPath)) {
    $state.pathAddedPath = [IO.Path]::GetDirectoryName([string]$state.mcpCommandPath)
}

function Test-SamePath([string] $left, [string] $right) {
    if ([string]::IsNullOrWhiteSpace($left) -or [string]::IsNullOrWhiteSpace($right)) {
        return $false
    }
    return [string]::Equals(
        [IO.Path]::GetFullPath($left).TrimEnd('\'),
        [IO.Path]::GetFullPath($right).TrimEnd('\'),
        [StringComparison]::OrdinalIgnoreCase)
}

function Set-UserPath([bool] $Enable, [bool] $RemoveOwnedEntry) {
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    $entries = [Collections.Generic.List[string]]::new()
    foreach ($entry in ($current -split ';')) {
        if (-not [string]::IsNullOrWhiteSpace($entry)) {
            $entries.Add($entry.Trim())
        }
    }

    if ($Enable -and $state.pathAddedByInstaller -and
        -not (Test-SamePath $state.pathAddedPath $cliDirectory)) {
        for ($index = 0; $index -lt $entries.Count; $index++) {
            if (Test-SamePath $entries[$index] $state.pathAddedPath) {
                $entries.RemoveAt($index)
                break
            }
        }
        $state.pathAddedByInstaller = $false
        $state.pathAddedPath = ''
    }

    $currentPathExists = $false
    for ($index = 0; $index -lt $entries.Count; $index++) {
        if (Test-SamePath $entries[$index] $cliDirectory) {
            $currentPathExists = $true
            break
        }
    }

    if ($Enable -and -not $currentPathExists) {
        $entries.Add($cliDirectory)
        $state.pathAddedByInstaller = $true
        $state.pathAddedPath = $cliDirectory
    }
    elseif ($Enable -and -not (Test-SamePath $state.pathAddedPath $cliDirectory)) {
        $state.pathAddedByInstaller = $false
        $state.pathAddedPath = ''
    }
    elseif (-not $Enable -and $RemoveOwnedEntry -and $state.pathAddedByInstaller) {
        for ($index = 0; $index -lt $entries.Count; $index++) {
            if (Test-SamePath $entries[$index] $state.pathAddedPath) {
                $entries.RemoveAt($index)
                break
            }
        }
        $state.pathAddedByInstaller = $false
        $state.pathAddedPath = ''
    }

    [Environment]::SetEnvironmentVariable('Path', ($entries -join ';'), 'User')
}

function Read-McpConfig {
    if (-not (Test-Path -LiteralPath $configPath)) {
        return @{ mcpServers = @{} }
    }

    $config = ConvertTo-Hashtable (Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json)
    if ($null -eq $config -or $config -isnot [System.Collections.IDictionary]) {
        throw 'Copilot CLI MCP configuration is not a JSON object.'
    }
    if (-not $config.Contains('mcpServers')) {
        $config['mcpServers'] = @{}
    }
    if ($config['mcpServers'] -isnot [System.Collections.IDictionary]) {
        throw 'Copilot CLI mcpServers configuration is not a JSON object.'
    }
    return $config
}

function Write-McpConfig($config) {
    $directory = [IO.Path]::GetDirectoryName($configPath)
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $temporaryPath = Join-Path $directory ([IO.Path]::GetRandomFileName())
    $backupPath = Join-Path $directory ([IO.Path]::GetRandomFileName())
    try {
        [IO.File]::WriteAllText(
            $temporaryPath,
            ($config | ConvertTo-Json -Depth 30),
            [Text.UTF8Encoding]::new($false))
        if (Test-Path -LiteralPath $configPath) {
            [IO.File]::Replace($temporaryPath, $configPath, $backupPath)
        }
        else {
            [IO.File]::Move($temporaryPath, $configPath)
        }
    }
    finally {
        Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $backupPath -Force -ErrorAction SilentlyContinue
    }
}

function Test-ManagedMcpEntry($entry, [string] $expectedPath) {
    return $entry -is [System.Collections.IDictionary] -and
        $entry.Count -eq 4 -and
        $entry.type -eq 'local' -and
        (Test-SamePath $entry.command $expectedPath) -and
        @($entry.args).Count -eq 1 -and
        $entry.args[0] -eq 'mcp' -and
        @($entry.tools).Count -eq 1 -and
        $entry.tools[0] -eq '*'
}

function Show-PartialFailure([string] $message) {
    if ($Silent) {
        Write-Warning $message
        return
    }
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show(
        $message,
        'Certif Buddy',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Warning)
}

if ($Uninstall) {
    if ($state.pathAddedByInstaller) {
        Set-UserPath -Enable:$false -RemoveOwnedEntry:$true
    }

    if ($state.mcpAddedByInstaller -and (Test-Path -LiteralPath $configPath)) {
        $config = Read-McpConfig
        $entry = $config.mcpServers['certifbuddy']
        if (Test-ManagedMcpEntry $entry $state.mcpCommandPath) {
            $config.mcpServers.Remove('certifbuddy')
            Write-McpConfig $config
        }
    }

    Remove-Item -LiteralPath $installStatePath -Force -ErrorAction SilentlyContinue
    exit 0
}

New-Item -ItemType Directory -Path $installStateDirectory -Force | Out-Null
$addToPathRequested = if ($PathOptionSpecified) { [bool]$AddToPath } else { [bool]$state.addToPath }
if ($addToPathRequested) {
    Set-UserPath -Enable:$true -RemoveOwnedEntry:$false
}
elseif ($state.pathAddedByInstaller) {
    Set-UserPath -Enable:$false -RemoveOwnedEntry:$true
}
$state.addToPath = $addToPathRequested

$registerMcpRequested = if ($McpOptionSpecified) { [bool]$RegisterMcp } else { [bool]$state.registerMcp }
$state.registerMcp = $registerMcpRequested
if (-not $registerMcpRequested -and $state.mcpAddedByInstaller) {
    if (Test-Path -LiteralPath $configPath) {
        try {
            $config = Read-McpConfig
            $entry = $config.mcpServers['certifbuddy']
            if (Test-ManagedMcpEntry $entry $state.mcpCommandPath) {
                $config.mcpServers.Remove('certifbuddy')
                Write-McpConfig $config
            }
            $state.mcpAddedByInstaller = $false
            $state.mcpCommandPath = $cliPath
        }
        catch {
            Show-PartialFailure "Certif Buddy MCP registration could not be removed: $($_.Exception.Message)"
        }
    }
    else {
        $state.mcpAddedByInstaller = $false
        $state.mcpCommandPath = $cliPath
    }
}
if ($registerMcpRequested) {
    if (-not (Get-Command copilot -CommandType Application -ErrorAction SilentlyContinue)) {
        $state.registerMcp = $false
        Show-PartialFailure 'GitHub Copilot CLI was not detected. Certif Buddy is installed, but MCP was not registered.'
    }
    else {
        try {
            $config = Read-McpConfig
            $existing = $config.mcpServers['certifbuddy']
            if ($null -eq $existing) {
                $config.mcpServers['certifbuddy'] = @{
                    type = 'local'
                    command = $cliPath
                    args = @('mcp')
                    tools = @('*')
                }
                Write-McpConfig $config
                $state.mcpAddedByInstaller = $true
            }
            elseif ($state.mcpAddedByInstaller -and
                (Test-ManagedMcpEntry $existing $state.mcpCommandPath)) {
                $existing.command = $cliPath
                Write-McpConfig $config
                $state.mcpCommandPath = $cliPath
            }
            else {
                $replace = $false
                if (-not $Silent) {
                    Add-Type -AssemblyName System.Windows.Forms
                    $replace = [System.Windows.Forms.MessageBox]::Show(
                        'An MCP server named certifbuddy already exists and is not managed by this installer. Replace it?',
                        'Certif Buddy MCP configuration',
                        [System.Windows.Forms.MessageBoxButtons]::YesNo,
                        [System.Windows.Forms.MessageBoxIcon]::Question) -eq [System.Windows.Forms.DialogResult]::Yes
                }
                if ($replace) {
                    $config.mcpServers['certifbuddy'] = @{
                        type = 'local'
                        command = $cliPath
                        args = @('mcp')
                        tools = @('*')
                    }
                    Write-McpConfig $config
                    $state.mcpAddedByInstaller = $true
                }
                else {
                    $state.registerMcp = $false
                    Show-PartialFailure 'The existing certifbuddy MCP entry was preserved. Configure it manually if needed.'
                }
            }
        }
        catch {
            $state.registerMcp = $false
            Show-PartialFailure "Certif Buddy is installed, but MCP registration failed: $($_.Exception.Message)"
        }
    }
}

[IO.File]::WriteAllText(
    $installStatePath,
    ($state | ConvertTo-Json -Compress),
    [Text.UTF8Encoding]::new($false))
