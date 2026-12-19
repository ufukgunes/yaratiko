# Bir test cihazında çocukların çizdiği yaratıkları tests/real_drawings/ altına çeker
# (git dışında: çocukların çizimleri depoya girmez) ve spec 12 "kırık görünüm"
# ölçütünden geçirir (tests/BrokenRate.tscn --dir). Debug yapının tuttuğu performans
# kaydını da (perf.json: kova, yaratık kurulumu, ekran başına kare süreleri)
# tests/out/device_perf.json olarak alır ve özetini yazar.
#
# Gerekenler: cihazda debug APK (run-as yalnızca onda çalışır), USB hata ayıklama açık,
# Android SDK'daki adb. Godot için $env:GODOT ya da PATH'te godot.
#
#   ./tools/pull_drawings.ps1            # çek + kontrol et
#   ./tools/pull_drawings.ps1 -NoCheck   # yalnızca çek
#   ./tools/pull_drawings.ps1 -PerfFile tests/out/device_perf.json   # kaydedilmiş bir özeti yeniden göster
#
# Birden fazla cihaz bağlıysa $env:ANDROID_SERIAL ile birini seçin.
param(
	[string]$Package = 'com.guneslabs.yaratiko',
	[switch]$NoCheck,
	[string]$PerfFile = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'tests/real_drawings'

# Performans kaydının özeti: olay süreleri (ms) ve ekran başına kare süreleri.
# "yavaş" = 33 ms'den uzun kareler (30 fps altı; çocuk takılma olarak görür).
# Telefonda kare hızı 60 ile sınırlı (application/run/max_fps.mobile): kare süresinin ortası
# ~16-17 ms'nin altına inmez, 120 Hz bir ekranda da.
function Show-Perf([string]$json) {
	$p = $json | ConvertFrom-Json
	$saved = if ($p.saved -is [datetime]) { $p.saved.ToString('yyyy-MM-dd HH:mm') } else { $p.saved }
	# safe_margin: kamera deliği (çentik) için iki yanda bırakılan siyah şerit, piksel (SafeArea)
	$notch = if ($p.safe_margin -gt 0) { " · çentik payı $($p.safe_margin) px" } else { '' }
	Write-Host "Cihaz: $($p.device) · $($p.os) · $($p.cpu) · ekran $($p.screen -join 'x')$notch · $($p.godot) · kayıt $saved"
	Write-Host 'Süreler (ms):'
	foreach ($e in $p.events.PSObject.Properties) {
		$s = $e.Value.stats
		Write-Host ('  {0,-16} n={1,-4} orta={2,-7} %95={3,-7} en kötü={4}' -f $e.Name, $s.n, $s.p50, $s.p95, $s.max)
	}
	Write-Host 'Kareler:'
	foreach ($f in $p.frames.PSObject.Properties) {
		$s = $f.Value.stats
		Write-Host ('  {0,-16} kare={1,-7} orta={2,-3} ms  %95={3,-3} ms  yavaş=%{4}' -f $f.Name, $s.n, $s.p50, $s.p95, $s.slow_pct)
	}
	if ($p.memory) {
		Write-Host 'Bellek, en çok (MB):'
		foreach ($m in $p.memory.PSObject.Properties) {
			Write-Host ('  {0,-16} motor={1,-7} doku={2}' -f $m.Name, $m.Value.static_mb, $m.Value.texture_mb)
		}
	}
	# Spec 12 kapalı test: her çocuğun (profil) ilk yaratığı sırası başladıktan (açılış ya da
	# "Kim oynuyor?"da ona geçiş) kaç sn sonra canlandı,
	# o ilk oturumda kaç yaratık canlandırdı.
	if ($p.closed_test -and $p.closed_test.stats.children -gt 0) {
		$c = $p.closed_test.stats
		Write-Host "Kapalı test (spec 12), $($c.children) çocuk:"
		Write-Host ('  ilk canlanma      orta={0} sn  en uzun={1} sn  60 sn altında: {2}/{3}  (hedef < 60 sn)' -f $c.alive_s_p50, $c.alive_s_max, $c.under_60s, $c.children)
		Write-Host ('  ilk oturumda      orta={0} yaratık  2 ya da daha çok: {1}/{2}  (hedef ≥ 2)' -f $c.creatures_p50, $c.two_or_more, $c.children)
		Write-Host ('  tek tek: ' + (($p.closed_test.firsts | ForEach-Object { '{0} sn/{1}' -f $_.alive_s, $_.creatures }) -join ', '))
	}
}

if ($PerfFile) { Show-Perf ([IO.File]::ReadAllText((Resolve-Path $PerfFile), [Text.Encoding]::UTF8)); exit 0 }

function Find-Adb {
	$cmd = Get-Command adb -ErrorAction SilentlyContinue
	if ($cmd) { return $cmd.Source }
	$sdks = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT)
	# Godot editörünün Android dışa aktarımı için kullandığı SDK
	Get-ChildItem "$env:APPDATA/Godot/editor_settings-4*.tres" -ErrorAction SilentlyContinue | ForEach-Object {
		$m = Select-String -Path $_.FullName -Pattern 'export/android/android_sdk_path = "([^"]+)"'
		if ($m) { $sdks += $m.Matches[0].Groups[1].Value }
	}
	$sdks += "$env:LOCALAPPDATA/Android/Sdk"
	foreach ($s in $sdks) {
		if ($s -and (Test-Path (Join-Path $s 'platform-tools/adb.exe'))) { return (Join-Path $s 'platform-tools/adb.exe') }
	}
	throw 'adb bulunamadı: Android SDK platform-tools kurun ya da ANDROID_HOME ayarlayın.'
}

# adb'nin çıktısını ham bayt olarak döndürür (PowerShell borusu metni yeniden kodlar,
# yaratık adlarındaki ı, ş, ğ bozulurdu).
function Invoke-AdbBytes([string]$arguments) {
	$psi = [System.Diagnostics.ProcessStartInfo]::new($script:adb, $arguments)
	$psi.RedirectStandardOutput = $true
	$psi.RedirectStandardError = $true
	$psi.UseShellExecute = $false
	$p = [System.Diagnostics.Process]::Start($psi)
	$err = $p.StandardError.ReadToEndAsync()
	$ms = [System.IO.MemoryStream]::new()
	$p.StandardOutput.BaseStream.CopyTo($ms)
	$p.WaitForExit()
	if ($p.ExitCode -ne 0) { throw "adb ${arguments}: $($err.Result.Trim())" }
	return , $ms.ToArray()
}

$adb = Find-Adb
$devices = @(& $adb devices | Select-String '\tdevice$')
if ($devices.Count -eq 0) { throw 'Cihaz yok: USB hata ayıklama açık hâlde bağlayın (adb devices).' }
if ($devices.Count -gt 1 -and -not $env:ANDROID_SERIAL) { throw 'Birden fazla cihaz var: $env:ANDROID_SERIAL ile birini seçin.' }

# Godot'nun user:// klasörü Android'de uygulamanın özel files/ klasörü; ilk çocuğun
# yaratıkları files/creatures, diğerlerininki files/profiles/<id>/creatures altında.
$list = [Text.Encoding]::UTF8.GetString((Invoke-AdbBytes "exec-out run-as $Package find files -path '*/creatures/*.json'"))
if ($list -match 'run-as:') {
	throw "Okunamadı ($($list.Trim())). Cihazda $Package uygulamasının debug APK'sı kurulu olmalı (release yapılarda run-as çalışmaz)."
}

# performans kaydı (yalnızca debug yapılar yazar; dakikada bir ve uygulama arka plana geçince)
$perfText = ''
try {
	$perfBytes = Invoke-AdbBytes "exec-out run-as $Package cat files/perf.json"
	$perfText = [Text.Encoding]::UTF8.GetString($perfBytes)
} catch { }  # dosya yok
if ($perfText.TrimStart().StartsWith('{')) {
	$perfOut = Join-Path $root 'tests/out/device_perf.json'
	New-Item -ItemType Directory -Force (Split-Path -Parent $perfOut) | Out-Null
	[IO.File]::WriteAllBytes($perfOut, $perfBytes)
	Show-Perf $perfText
	Write-Host "(tamamı: $perfOut)"
} else {
	Write-Host 'Performans kaydı yok (release yapı ya da uygulama henüz bir dakika açık kalmadı).'
}

$files = @($list -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -like 'files/*.json' })
if ($files.Count -eq 0) { Write-Host 'Cihazda henüz yaratık yok.'; exit 0 }

New-Item -ItemType Directory -Force $out | Out-Null
foreach ($f in $files) {
	$dest = Join-Path $out ($f.Substring('files/'.Length))
	New-Item -ItemType Directory -Force (Split-Path -Parent $dest) | Out-Null
	[IO.File]::WriteAllBytes($dest, (Invoke-AdbBytes "exec-out run-as $Package cat '$f'"))
}
Write-Host "$($files.Count) yaratık çekildi: $out"
if ($NoCheck) { exit 0 }

$godot = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot*console*, godot -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $godot) { Write-Host "Kontrol için: godot --path . res://tests/BrokenRate.tscn -- --test --dir=$out"; exit 0 }
# pencereli: tests/out/broken_real.png kırık görünenleri gösterir
& $godot --path $root --audio-driver Dummy res://tests/BrokenRate.tscn -- --test "--dir=$out"
exit $LASTEXITCODE
