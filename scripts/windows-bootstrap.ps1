# GRAND DOMINION Windows x64 bootstrap: verifies the bundled game pack and the
# official Godot 4.8 editor ZIP, then launches the game without an installer.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$directory = $PSScriptRoot
$pack = Join-Path $directory 'GRAND-DOMINION.pck'
$packChecksum = Join-Path $directory 'GRAND-DOMINION.pck.sha256'
$exe = Join-Path $directory 'GRAND-DOMINION.exe'
$exeChecksum = "$exe.sha256"
$download = Join-Path $directory 'Godot_v4.8-stable_win64.exe.zip.download'
$manualZip = Join-Path $directory 'Godot_v4.8-stable_win64.exe.zip'
$officialZipHash = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
$officialUrl = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip'

try {
    if (-not (Test-Path $pack) -or -not (Test-Path $packChecksum)) {
        throw 'Oyun paketi veya SHA-256 dosyasi eksik. Arsivi yeniden tamamen ac.'
    }
    $expectedPackHash = (Get-Content -Path $packChecksum -Raw).Trim().Split(' ')[0].ToLowerInvariant()
    if ($expectedPackHash -notmatch '^[0-9a-f]{64}$') { throw 'Oyun paketi SHA-256 dosyasi bozuk.' }
    $actualPackHash = (Get-FileHash -Path $pack -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualPackHash -ne $expectedPackHash) { throw 'Oyun paketi dogrulanamadi. Arsivi yeniden indir.' }

    $installed = (Test-Path $exe) -and (Test-Path $exeChecksum)
    if ($installed) {
        $savedHash = (Get-Content -Path $exeChecksum -Raw).Trim().ToLowerInvariant()
        $installed = ($savedHash -match '^[0-9a-f]{64}$') -and ((Get-FileHash -Path $exe -Algorithm SHA256).Hash.ToLowerInvariant() -eq $savedHash)
    }
    if (-not $installed) {
        $sourceZip = $manualZip
        if (-not (Test-Path $manualZip)) {
            Write-Host 'Resmi Godot 4.8 Windows calistiricisi indiriliyor (~70 MB)...'
            Invoke-WebRequest -Uri $officialUrl -OutFile $download -UseBasicParsing
            $sourceZip = $download
        }
        $actualZipHash = (Get-FileHash -Path $sourceZip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actualZipHash -ne $officialZipHash) { throw 'Godot ZIP dosyasinin SHA-256 ozeti uyusmuyor; dosya calistirilmadi.' }

        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($sourceZip)
        try {
            $entry = $archive.Entries | Where-Object { $_.Name -eq 'Godot_v4.8-stable_win64.exe' } | Select-Object -First 1
            if (-not $entry) { throw 'Dogrulanmis Godot arsivinde beklenen Windows EXE bulunamadi.' }
            $temporaryExe = "$exe.new"
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $temporaryExe, $true)
        } finally {
            $archive.Dispose()
        }
        Move-Item -Path $temporaryExe -Destination $exe -Force
        $newHash = (Get-FileHash -Path $exe -Algorithm SHA256).Hash.ToLowerInvariant()
        [System.IO.File]::WriteAllText($exeChecksum, "$newHash`n")
        Remove-Item -Path $download -Force
        Write-Host 'Calistirici dogrulandi ve kuruldu. Sonraki acilislar internetsiz calisir.'
    } else {
        Write-Host 'Kurulu calistirici SHA-256 ile dogrulandi.'
    }

    # Explicit --main-pack works even with the editor executable and with
    # spaces in the path. The engine does not require an installed editor.
    Write-Host 'GRAND DOMINION aciliyor...'
    Start-Process -FilePath $exe -ArgumentList ('--main-pack "' + $pack + '"') -WorkingDirectory $directory
} catch {
    Write-Host ('HATA: ' + $_.Exception.Message) -ForegroundColor Red
    Remove-Item -Path $download -Force -ErrorAction SilentlyContinue
    exit 1
}
