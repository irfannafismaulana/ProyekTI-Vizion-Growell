# Build APK Android Growell -> dist\Growell-v<versi>[-demo|-lokal][-arm64].apk
#
# Pakai (dari folder proyek):
#   powershell -ExecutionPolicy Bypass -File build_apk.ps1              # online, versi rilis (bawaan sejak v0.9)
#   powershell -ExecutionPolicy Bypass -File build_apk.ps1 -Demo        # online, build uji internal (petunjuk khusus demo)
#   powershell -ExecutionPolicy Bypass -File build_apk.ps1 -Lokal       # TANPA internet: data contoh di HP (cadangan pameran)
#   tambahkan -Kecil                                                    # APK khusus HP 64-bit (sekitar 1/3 ukuran)
#
# APK online memakai Supabase (supabase_cloud.json); HP tidak bisa menjangkau database lokal laptop.
# APK lokal tidak tersambung ke database mana pun: data contoh selalu mengikuti tanggal hari ini,
# perubahan hilang saat aplikasi ditutup. Cocok untuk dicoba pengunjung.
# Tanda tangan: android/key.properties bila ada (lihat docs/RILIS_APK.md), selain itu kunci debug.
param([switch]$Demo, [switch]$Lokal, [switch]$Kecil)

Set-Location $PSScriptRoot
if ($Demo -and $Lokal) {
  Write-Host '-Demo dan -Lokal tidak bisa dipakai bersamaan (mode lokal sudah memuat data contoh).' -ForegroundColor Yellow
  exit 1
}

$flutterArgs = @('build', 'apk', '--release')
if ($Lokal) {
  Write-Host 'Mode lokal: tanpa Supabase, data contoh di memori HP.' -ForegroundColor Cyan
} else {
  if (-not (Test-Path 'supabase_cloud.json')) {
    Write-Host 'supabase_cloud.json belum ada (lihat supabase_cloud.example.json), atau pakai -Lokal.' -ForegroundColor Yellow
    exit 1
  }
  $flutterArgs += '--dart-define-from-file=supabase_cloud.json'
  if (Test-Path 'firebase_config.json') { $flutterArgs += '--dart-define-from-file=firebase_config.json' }
}
if ($Demo) { $flutterArgs += '--dart-define=GROWELL_DEMO=true' }
if ($Kecil) { $flutterArgs += @('--split-per-abi', '--target-platform', 'android-arm64') }
if (-not (Test-Path 'android\key.properties')) {
  Write-Host 'Catatan: android\key.properties belum ada, APK ditandatangani kunci debug.' -ForegroundColor Yellow
}

Write-Host "flutter $($flutterArgs -join ' ')" -ForegroundColor Cyan
& flutter @flutterArgs
if ($LASTEXITCODE -ne 0) { Write-Host 'Build gagal.' -ForegroundColor Red; exit 1 }

$version = ((Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*([0-9.]+)').Matches[0].Groups[1].Value)
$suffix = if ($Lokal) { '-lokal' } elseif ($Demo) { '-demo' } else { '' }
$built = 'build\app\outputs\flutter-apk\app-release.apk'
if ($Kecil) { $suffix += '-arm64'; $built = 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk' }
New-Item -ItemType Directory -Force 'dist' | Out-Null
$out = "dist\Growell-v$version$suffix.apk"
Copy-Item $built $out -Force
Write-Host "Selesai: $out ($([math]::Round((Get-Item $out).Length / 1MB, 1)) MB)" -ForegroundColor Green
