# Build a portable, unsigned Windows x64 game from the pinned official Godot 4.8 editor/templates.
# Run on Windows 10/11 with PowerShell 5.1+; the same script runs in GitHub Actions.
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$toolDir = Join-Path $root 'build\windows-tools'
$editorDir = Join-Path $toolDir 'editor'
$packageDir = Join-Path $root 'build\windows-package'
$distDir = Join-Path $root 'dist'
$editorZip = Join-Path $toolDir 'Godot_v4.8-stable_win64.exe.zip'
$templateZip = Join-Path $toolDir 'Godot_v4.8-stable_export_templates.tpz'
$editorHash = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
$templateHash = 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'

New-Item -ItemType Directory -Force -Path $toolDir, $editorDir, $packageDir, $distDir | Out-Null
# Git-ignored scratch scripts in build/ must not shadow exported global classes.
New-Item -ItemType File -Force -Path (Join-Path $root 'build\.gdignore') | Out-Null

function Get-PinnedDownload([string]$url, [string]$path, [string]$expected) {
    if ((Test-Path $path) -and (Get-FileHash -Path $path -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected) {
        Write-Host "Verified cached download: $(Split-Path $path -Leaf)"
        return
    }
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Write-Host "Downloading $(Split-Path $path -Leaf) (attempt $attempt/3)..."
            Invoke-WebRequest -Uri $url -OutFile $path -UseBasicParsing
            $actual = (Get-FileHash -Path $path -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -ne $expected) {
                throw "SHA256 mismatch for $path (expected $expected, received $actual)."
            }
            return
        } catch {
            Remove-Item -Path $path -Force -ErrorAction SilentlyContinue
            if ($attempt -eq 3) { throw }
            Start-Sleep -Seconds (5 * $attempt)
        }
    }
}

Get-PinnedDownload 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip' $editorZip $editorHash
Get-PinnedDownload 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz' $templateZip $templateHash

Expand-Archive -Path $editorZip -DestinationPath $editorDir -Force
$godot = (Get-ChildItem -Path $editorDir -Recurse -File -Filter '*console.exe' | Select-Object -First 1).FullName
if (-not $godot) { throw 'Official Godot editor ZIP does not contain the expected Windows console executable.' }

# The official template archive contains all platforms. Extract only the x64
# binaries and optional DLLs for this preset; never unpack the full archive.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$templateDir = Join-Path $env:APPDATA 'Godot\export_templates\4.8.stable'
New-Item -ItemType Directory -Force -Path $templateDir | Out-Null
$archive = [System.IO.Compression.ZipFile]::OpenRead($templateZip)
try {
    $required = @('windows_release_x86_64.exe', 'windows_debug_x86_64.exe')
    # Godot accepts several console-wrapper suffixes next to the release template.
    # Official archives need not use the same suffix as the exported .console.exe.
    $wrappers = @(
        'windows_release_x86_64.console.exe',
        'windows_release_x86_64_console.exe',
        'windows_release_x86_64 console.exe',
        'windows_release_x86_64console.exe'
    )
    $optional = @('libEGL.x86_64.dll', 'libGLESv2.x86_64.dll', 'accesskit.x86_64.dll')
    $wrapperFound = $false
    foreach ($name in ($required + $wrappers + $optional)) {
        $entry = $archive.Entries | Where-Object { $_.FullName.Replace('\', '/').EndsWith('/' + $name) } | Select-Object -First 1
        if (-not $entry) {
            if ($required -contains $name) { throw "Godot template ZIP is missing $name." }
            continue
        }
        $destination = Join-Path $templateDir $name
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $destination, $true)
        if ($wrappers -contains $name) { $wrapperFound = $true }
        Write-Host "Installed export template: $name"
    }
    if (-not $wrapperFound) {
        $available = ($archive.Entries | Where-Object { $_.Name -like 'windows_release_x86_64*' } | ForEach-Object { $_.Name }) -join ', '
        throw "Godot template ZIP has no recognized Windows console wrapper. Available release files: $available"
    }
} finally {
    $archive.Dispose()
}

function Invoke-Godot([string[]]$arguments) {
    $output = (& $godot @arguments 2>&1 | Out-String)
    $exitCode = $LASTEXITCODE
    Write-Host $output
    if ($exitCode -ne 0 -or $output -match '(?m)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:|FAIL:)') {
        throw "Godot failed with exit code $exitCode ($($arguments -join ' '))."
    }
}

Write-Host 'Checking the game with the native Windows Godot 4.8 editor...'
Invoke-Godot -arguments @('--headless', '--path', $root, '--import')
Invoke-Godot -arguments @('--headless', '--path', $root, '--quit-after', '3')
foreach ($test in @('test_campaign.gd', 'test_military.gd', 'test_war_ai.gd', 'test_strategy.gd', 'test_strategy_ui.gd', 'test_historical.gd', 'test_britain.gd', 'test_expansion.gd', 'test_expansion_ui.gd', 'test_balance.gd', 'test_living_world.gd', 'test_simulation_diagnostics.gd')) {
    Invoke-Godot -arguments @('--headless', '--path', $root, '--script', "res://tests/$test")
}

Write-Host 'Exporting GRAND DOMINION for Windows x64...'
$exe = Join-Path $packageDir 'GRAND-DOMINION.exe'
$pck = Join-Path $packageDir 'GRAND-DOMINION.pck'
$console = Join-Path $packageDir 'GRAND-DOMINION.console.exe'
Invoke-Godot -arguments @('--headless', '--path', $root, '--export-release', 'Windows Desktop', $exe)
foreach ($required in @($exe, $pck, $console)) {
    if (-not (Test-Path $required) -or (Get-Item $required).Length -lt 1000) {
        throw "Incomplete Windows export: $required"
    }
}

# The default-scene boot alone cannot prove that optional scenarios were
# packed. Read the unencrypted Godot 4 PCK directory (not the source tree) and
# require every independently loaded Britain resource in the actual export.
# This uses only PowerShell/.NET, so local Windows builders need no Python.
function Assert-ExportedScenarioData([string]$packPath) {
    $stream = [System.IO.File]::OpenRead($packPath)
    $reader = [System.IO.BinaryReader]::new($stream)
    try {
        $magic = $reader.ReadUInt32()
        $format = $reader.ReadUInt32()
        $major = $reader.ReadUInt32()
        $minor = $reader.ReadUInt32()
        [void]$reader.ReadUInt32() # Godot patch version
        $flags = $reader.ReadUInt32()
        $fileBase = $reader.ReadUInt64()
        $directoryOffset = $reader.ReadUInt64()
        if ($magic -ne 0x43504447 -or $format -ne 4 -or $major -ne 4 -or $minor -ne 8 -or ($flags -band 1) -ne 0) {
            throw 'Unexpected or encrypted Godot PCK format; cannot audit scenario resources.'
        }
        if ($fileBase -lt 100 -or $directoryOffset -le $fileBase -or $directoryOffset -ge $stream.Length) {
            throw 'The exported PCK directory offset is invalid.'
        }
        $stream.Position = [long]$directoryOffset
        $fileCount = $reader.ReadUInt32()
        if ($fileCount -lt 10 -or $fileCount -gt 20000) { throw 'Unexpected exported PCK file count.' }
        $entries = @{}
        for ($index = 0; $index -lt $fileCount; $index++) {
            $pathLength = $reader.ReadUInt32()
            if ($pathLength -lt 1 -or $pathLength -gt 8192) { throw 'Invalid PCK directory path length.' }
            $bytes = $reader.ReadBytes([int]$pathLength)
            if ($bytes.Length -ne $pathLength) { throw 'Truncated PCK directory path.' }
            $path = [System.Text.Encoding]::UTF8.GetString($bytes).TrimEnd([char]0)
            $offset = $reader.ReadUInt64()
            $size = $reader.ReadUInt64()
            if ($reader.ReadBytes(16).Length -ne 16) { throw 'Truncated PCK digest.' }
            $entryFlags = $reader.ReadUInt32()
            if ($size -gt 0 -and $fileBase + $offset + $size -le $directoryOffset -and ($entryFlags -band 2) -eq 0) {
                $entries[$path] = $size
            }
        }
        foreach ($path in @(
            'data/scenarios/1444.json',
            'data/maps/atlas_marmara_1444.json',
            'data/scenarios/britain_1444.json',
            'data/scenarios/britain_1444_cities.json',
            'data/maps/atlas_britain_1444.json',
            'data/naval/britain_polity_1444.json',
            'data/events/britain_1444.json',
            'data/historical/campaign_index.json'
        )) {
            if (-not $entries.ContainsKey($path)) { throw "Exported PCK is missing scenario data: $path" }
        }
        Write-Host "Exported PCK audit: $($entries.Count) files; all three scenario resources are present."
    } finally {
        $reader.Dispose()
    }
}
Assert-ExportedScenarioData $pck

# Smoke-test the actual exported game without looking at the source project.
Push-Location $packageDir
try {
    $output = (& $console --headless --quit-after 10 2>&1 | Out-String)
    $exitCode = $LASTEXITCODE
    Write-Host $output
    if ($exitCode -ne 0 -or $output -match '(?m)^\s*(ERROR:|SCRIPT ERROR:|Parse Error:)') {
        throw "Exported game failed its Windows startup check (exit code $exitCode)."
    }
} finally {
    Pop-Location
}

$licenseDir = Join-Path $packageDir 'Licenses'
New-Item -ItemType Directory -Force -Path $licenseDir | Out-Null
Copy-Item (Join-Path $root 'docs\WINDOWS-OFFLINE.txt') (Join-Path $packageDir 'READ-ME.txt') -Force
Copy-Item (Join-Path $root 'assets\licenses\godot\LICENSE.txt') (Join-Path $licenseDir 'Godot-LICENSE.txt') -Force
Copy-Item (Join-Path $root 'assets\licenses\godot\COPYRIGHT.txt') (Join-Path $licenseDir 'Godot-COPYRIGHT.txt') -Force
Copy-Item (Join-Path $root 'assets\fonts\Cinzel-OFL.txt') (Join-Path $licenseDir 'Cinzel-OFL.txt') -Force
Copy-Item (Join-Path $root 'assets\fonts\Manrope-OFL.txt') (Join-Path $licenseDir 'Manrope-OFL.txt') -Force
Copy-Item (Join-Path $root 'tools\source\README.md') (Join-Path $licenseDir 'Map-sources.md') -Force
Copy-Item (Join-Path $root 'tools\historical\README.md') (Join-Path $licenseDir 'Historical-map-sources.md') -Force

$zip = Join-Path $distDir 'GRAND-DOMINION-windows-x64.zip'
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $packageDir '*') -DestinationPath $zip -CompressionLevel Optimal
$hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
$hashPath = "$zip.sha256"
[System.IO.File]::WriteAllText($hashPath, "$hash  $(Split-Path $zip -Leaf)`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Windows portable ZIP: $zip"
Write-Host "SHA256: $hash"
if ($env:GITHUB_STEP_SUMMARY) {
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value "Windows portable ZIP SHA256: ``$hash``"
}
