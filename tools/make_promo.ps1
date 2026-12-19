# Tanıtım videosu (spec 13): oyunun kendisinden ~40 sn'lik bir video, Türkçe ve İngilizce.
# Bir karalama çizilir, canlanır, elmasını yer, balon yakalar, uzaya gider; sonunda ad, slogan
# ve "Reklamsız · İnternetsiz · Güvenli" rozeti. Ayrıntılar: tests/PromoDriver.gd
# Godot: $env:GODOT ile yolunu verin ya da godot PATH'te olsun.
# Çıktı: build/promo/yaratiko_tanitim_tr.avi ve yaratiko_promo_en.avi (1920x1080, 30 fps, MJPEG + ses).
# Bu sırada aynı projede başka Godot testi çalıştırmayın: geçici override.cfg onları da etkiler.
$ErrorActionPreference = 'Stop'
$godot = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot bulunamadı. `$env:GODOT ile yolunu verin."; exit 2 }
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$override = Join-Path $root 'override.cfg'
if (Test-Path $override) { Write-Error "override.cfg zaten var; önce onu kaldırın."; exit 2 }
New-Item -ItemType Directory -Force (Join-Path $root 'build/promo') | Out-Null
# Movie Maker videonun boyutunu projenin pencere boyutundan alır (--resolution'dan değil):
# çekim boyunca geçici bir override.cfg ile 1920x1080 yapılır, sonra silinir.
[System.IO.File]::WriteAllText($override, "[display]`n`nwindow/size/window_width_override=1920`nwindow/size/window_height_override=1080`n")
try {
    foreach ($run in @(@('tr', 'yaratiko_tanitim_tr.avi'), @('en', 'yaratiko_promo_en.avi'))) {
        & $godot --path . --fixed-fps 30 --write-movie "build/promo/$($run[1])" res://tests/Promo.tscn -- --test "--lang=$($run[0])"
        if ($LASTEXITCODE -ne 0) { throw "Godot hata verdi ($($run[0])): $LASTEXITCODE" }
        Write-Host "Hazır: build/promo/$($run[1])"
    }
} finally {
    Remove-Item $override -ErrorAction SilentlyContinue
}
