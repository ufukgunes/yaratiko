# Pencere gerektirmeyen testleri çalıştırır. Kullanım: ./run_tests.ps1
# Godot: $env:GODOT ile yolunu verin ya da godot PATH'te olsun.
# Ekran görüntülü testler (Tour, EdgeCases, EdgeFringe, Showcase, PitPoses, CrowdTest) burada yok:
# README'deki komutlarla pencereli çalıştırılır.
$godot = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot*console*, godot -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $godot) { Write-Error "Godot bulunamadı. `$env:GODOT ile yolunu verin."; exit 2 }

# Her testin çıktısı tests/out/logs/<ad>.log (ve .err) dosyasına yazılır: ara sıra düşen bir
# test de yeniden çalıştırmadan okunabilsin. Başarısız olunca düşen denetimler ve hatalar ekrana da gelir.
$logs = Join-Path $PSScriptRoot 'tests/out/logs'
New-Item -ItemType Directory -Force $logs | Out-Null

function Show-Failures([string]$log) {
	Get-Content $log, "$log.err" -ErrorAction SilentlyContinue |
		Select-String -Pattern 'FAIL|ERROR|RESULT|ZAMAN' | Select-Object -First 25 |
		ForEach-Object { Write-Host "   $($_.Line)" -ForegroundColor Red }
	Write-Host "   (hepsi: $log)" -ForegroundColor Red
}

# Betikte ayrıştırma hatası olursa sahne hiç kapanmaz: zaman aşımıyla başarısız say.
function Invoke-GodotTest([string]$name, [string]$what, [int]$timeoutSec) {
	$sw = [Diagnostics.Stopwatch]::StartNew()
	$log = Join-Path $logs ((($name -split ' ')[0]) + '.log')
	$p = Start-Process $godot -ArgumentList '--headless', '--audio-driver', 'Dummy', '--path', "`"$PSScriptRoot`"", $what -NoNewWindow -PassThru `
		-RedirectStandardOutput $log -RedirectStandardError "$log.err"
	$null = $p.Handle  # ExitCode okunabilsin diye tutamacı al
	if (-not $p.WaitForExit($timeoutSec * 1000)) {
		$p.Kill()
		Write-Host "ZAMAN AŞIMI: $name $timeoutSec sn içinde bitmedi (betik ayrıştırma hatası olabilir)" -ForegroundColor Red
		Show-Failures $log
		return 124
	}
	$code = $p.ExitCode
	$text = if ($code -eq 0) { 'GEÇTİ' } else { "BAŞARISIZ ($code)" }
	Write-Host ("== {0}: {1} ({2:N0} sn)" -f $name, $text, $sw.Elapsed.TotalSeconds) -ForegroundColor $(if ($code -eq 0) { 'Green' } else { 'Red' })
	if ($code -ne 0) { Show-Failures $log }
	return $code
}

& $godot --headless --path $PSScriptRoot --import | Out-Null
# `-- --test`: kayıtlar user://test_data altına gider, gerçek kayıtlar etkilenmez.
$results = [ordered]@{}
$results['CheckScripts'] = Invoke-GodotTest 'CheckScripts' 'res://tests/CheckScripts.tscn -- --test' 120
$results['Pipeline'] = Invoke-GodotTest 'Pipeline' '-s res://tests/test_pipeline.gd -- --test' 300
$results['Keys'] = Invoke-GodotTest 'Keys' '-s res://tests/test_keys.gd -- --test' 60
$results['Emoji'] = Invoke-GodotTest 'Emoji' '-s res://tests/test_emoji.gd -- --test' 60
$results['Shadow'] = Invoke-GodotTest 'Shadow' '-s res://tests/test_shadow.gd -- --test' 60
$results['Speech'] = Invoke-GodotTest 'Speech' '-s res://tests/test_speech.gd -- --test' 60
$results['Perf'] = Invoke-GodotTest 'Perf' '-s res://tests/test_perf.gd -- --test' 60
$results['Files'] = Invoke-GodotTest 'Files' '-s res://tests/test_files.gd -- --test' 60
$results['Journal'] = Invoke-GodotTest 'Journal' '-s res://tests/test_journal.gd -- --test' 60
$results['SafeArea'] = Invoke-GodotTest 'SafeArea' '-s res://tests/test_safe_area.gd -- --test --safe-margin=60' 60
$results['Art'] = Invoke-GodotTest 'Art' '-s res://tests/test_art.gd -- --test' 60
$results['Draft'] = Invoke-GodotTest 'Draft' 'res://tests/DraftTest.tscn -- --test' 180
$results['Family'] = Invoke-GodotTest 'Family' 'res://tests/FamilyTest.tscn -- --test' 120
$results['NestSave'] = Invoke-GodotTest 'NestSave' 'res://tests/NestSaveTest.tscn -- --test' 120
$results['NestTent'] = Invoke-GodotTest 'NestTent' 'res://tests/NestTentTest.tscn -- --test' 120
$results['Store'] = Invoke-GodotTest 'Store' 'res://tests/StoreTest.tscn -- --test' 60
$results['Welcome'] = Invoke-GodotTest 'Welcome' 'res://tests/WelcomeTest.tscn -- --test' 90
$results['Hint'] = Invoke-GodotTest 'Hint' 'res://tests/HintTest.tscn -- --test' 60
$results['BrokenRate'] = Invoke-GodotTest 'BrokenRate' 'res://tests/BrokenRate.tscn -- --test' 600
# Maymun testi: her çalıştırmada başka tohum (hata olursa tohum yazılır, tekrarlanabilir);
# tek tohumlarda ilk kez açan çocuk (--fresh); 3'e bölünen tohumlarda süre hatırlatıcı arada bir
# dolar, çocuk hangi ekrandaysa Yuva'ya, uykuya gider (--bedtime). Süre: $env:MONKEY_SECONDS (varsayılan 60).
$seed = if ($env:MONKEY_SEED) { $env:MONKEY_SEED } else { Get-Random -Maximum 100000 }
$secs = if ($env:MONKEY_SECONDS) { [int]$env:MONKEY_SECONDS } else { 60 }
$fresh = if ([int]$seed % 2 -eq 1) { ' --fresh' } else { '' }
$fresh += if ([int]$seed % 3 -eq 0) { ' --bedtime' } else { '' }
$results['Monkey'] = Invoke-GodotTest "Monkey (tohum $seed$fresh)" "res://tests/Monkey.tscn -- --test --seconds=$secs --seed=$seed$fresh" ($secs + 180)

$failed = @($results.GetEnumerator() | Where-Object { $_.Value -ne 0 })
if ($failed.Count -eq 0) { Write-Host 'TÜM TESTLER GEÇTİ' -ForegroundColor Green; exit 0 }
$list = ($failed | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', '
Write-Host "BAŞARISIZ: $list (maymun tohumu $seed)" -ForegroundColor Red
exit 1
