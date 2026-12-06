<#
.SYNOPSIS
Runs VibeLiving on the discrete GPU by default on Windows.

.DESCRIPTION
Temporarily sets the per-user Windows DirectX Graphics preference
(HKCU\Software\Microsoft\DirectX\UserGpuPreferences) to High Performance
(GpuPreference=2;) for the resolved Godot executable (and its sibling GUI
executable when launching via *_console.exe), launches VibeLiving, and
restores the previous registry state when Godot exits.

.EXAMPLE
.\tools\run_game.ps1
.\tools\run_game.ps1 res://game/app/model_playtest.tscn
$env:VIBELIVING_GPU = "igpu"; .\tools\run_game.ps1
$env:VIBELIVING_GPU = "default"; .\tools\run_game.ps1
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-GodotExecutable {
    $candidates = @()
    if ($env:GODOT_PATH) { $candidates += $env:GODOT_PATH }
    if ($env:GODOT_BIN) { $candidates += $env:GODOT_BIN }
    $candidates += @(
        "godot",
        "godot4",
        "godot_console",
        "godot4_console",
        "Godot_v4.7.2-stable_win64.exe",
        "Godot_v4.7.2-stable_win64_console.exe"
    )

    foreach ($candidate in $candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) {
            continue
        }
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
        $cmd = Get-Command -Name $candidate -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
            return (Resolve-Path -LiteralPath $cmd.Source).Path
        }
    }

    throw "Godot executable not found. Set GODOT_PATH, set GODOT_BIN, or add Godot to PATH."
}

function Resolve-GpuPreference {
    param([string]$Mode)

    $normalized = if ([string]::IsNullOrWhiteSpace($Mode)) { "discrete" } else { $Mode.Trim().ToLowerInvariant() }
    switch ($normalized) {
        { $_ -in @("discrete", "nvidia", "amd", "high", "high_performance") } { return "GpuPreference=2;" }
        { $_ -in @("igpu", "integrated", "intel", "power_saving") } { return "GpuPreference=1;" }
        { $_ -in @("default", "auto", "system") } { return $null }
        default {
            throw "Unknown VIBELIVING_GPU value '$Mode'. Use 'discrete' (default), 'igpu', or 'default'."
        }
    }
}

function Get-PreferenceTargets {
    param([string]$GodotExe)

    $targets = [System.Collections.Generic.List[string]]::new()
    $targets.Add($GodotExe)
    # Godot's *_console.exe is a wrapper that spawns the sibling GUI .exe;
    # Windows matches UserGpuPreferences against the child process that creates
    # the graphics context.
    if ($GodotExe -match '(?i)_console\.exe$') {
        $sibling = $GodotExe -replace '(?i)_console\.exe$', '.exe'
        if (Test-Path -LiteralPath $sibling -PathType Leaf) {
            $resolvedSibling = (Resolve-Path -LiteralPath $sibling).Path
            if (-not $targets.Contains($resolvedSibling)) {
                $targets.Add($resolvedSibling)
            }
        }
    }
    return $targets.ToArray()
}

function Format-ProcessArgument {
    param([string]$Value)

    if ($Value.Length -eq 0) {
        return '""'
    }
    if ($Value -notmatch '[\s"]') {
        return $Value
    }
    $escaped = [regex]::Replace($Value, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    return '"' + $escaped + '"'
}

$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$godotExe = Resolve-GodotExecutable
$preference = Resolve-GpuPreference -Mode $env:VIBELIVING_GPU

$scene = "res://game/app/main.tscn"
$extraArgs = @()
if ($args.Count -gt 0) {
    if ($args[0] -notlike "-*") {
        $scene = [string]$args[0]
        if ($args.Count -gt 1) {
            $extraArgs = @($args[1..($args.Count - 1)])
        }
    } else {
        $extraArgs = @($args)
    }
}

$godotArgs = @("--path", $root) + $extraArgs + @($scene)
$argumentLine = (($godotArgs | ForEach-Object { Format-ProcessArgument ([string]$_) }) -join " ")

$subKeyPath = "Software\Microsoft\DirectX\UserGpuPreferences"
$savedEntries = [System.Collections.Generic.List[object]]::new()
$createdKey = $false

try {
    if ($null -ne $preference) {
        $existingKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($subKeyPath, $false)
        $createdKey = ($null -eq $existingKey)
        if ($null -ne $existingKey) {
            $existingKey.Dispose()
        }

        $regKey = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($subKeyPath)
        try {
            foreach ($target in (Get-PreferenceTargets -GodotExe $godotExe)) {
                $previous = $regKey.GetValue(
                    $target,
                    $null,
                    [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
                )
                $savedEntries.Add([pscustomobject]@{
                    Path = $target
                    HadValue = ($null -ne $previous)
                    Value = $previous
                })
                $regKey.SetValue($target, $preference, [Microsoft.Win32.RegistryValueKind]::String)
            }
        } finally {
            $regKey.Dispose()
        }
    }

    $process = Start-Process -FilePath $godotExe -ArgumentList $argumentLine -WorkingDirectory $root -NoNewWindow -PassThru
    $null = $process.Handle
    $process.WaitForExit()
    exit $process.ExitCode
} finally {
    if ($savedEntries.Count -gt 0) {
        $regKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($subKeyPath, $true)
        if ($null -ne $regKey) {
            $isEmpty = $false
            try {
                foreach ($entry in $savedEntries) {
                    if ($entry.HadValue) {
                        $regKey.SetValue($entry.Path, $entry.Value, [Microsoft.Win32.RegistryValueKind]::String)
                    } else {
                        $regKey.DeleteValue($entry.Path, $false)
                    }
                }
                $isEmpty = ($regKey.ValueCount -eq 0 -and $regKey.SubKeyCount -eq 0)
            } finally {
                $regKey.Dispose()
            }
            if ($createdKey -and $isEmpty) {
                [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($subKeyPath, $false)
            }
        }
    }
}
