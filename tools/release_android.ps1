# Android yayın derlemesi: Play'e yüklenecek AAB (ya da -Apk ile cihaz/emülatör denemesi için imzalı APK),
# yükleme anahtarıyla (upload key) imzalı. Anahtar dosyası ve parolası depoda tutulmaz; burada parametreyle verilir ve
# Godot'ya ortam değişkenleriyle geçer (export_presets.cfg'ye ve .godot/export_credentials.cfg'ye bir şey yazılmaz).
#
#   ./tools/release_android.ps1 -Keystore C:/yol/yaratiko-upload.jks -PasswordFile C:/yol/yaratiko-upload-password.txt
#   ./tools/release_android.ps1 -Keystore ... -PasswordFile ... -Apk      # build/android/yaratiko_release.apk
#   ./tools/release_android.ps1 -Keystore ... -PasswordFile ... -Apk -Emulator   # + x86_64: emülatörde çevirisiz çalışır
#
# Godot: $env:GODOT ya da PATH'teki godot (run_tests.ps1 gibi). Gradle şablonu (android/, depoda değil) ilk çalıştırmada kurulur. JDK ve Android SDK yolları Editör Ayarları'ndan okunur.
# Her Play yüklemesinden önce export_presets.cfg'deki version/code artırılır (iki Android ön ayarında aynı).
param(
	[Parameter(Mandatory = $true)] [string]$Keystore,
	[Parameter(Mandatory = $true)] [string]$PasswordFile,
	[string]$Alias = "yaratiko-upload",
	[switch]$Apk,
	[switch]$Emulator   # yalnız -Apk ile: x86_64 kütüphanesi de girer (Play'e giden AAB'de yok)
)
$ErrorActionPreference = "Stop"
$godot = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot*console*, godot -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $godot) { Write-Error "Godot bulunamadı. `$env:GODOT ile yolunu verin."; exit 2 }
if (-not (Test-Path $Keystore)) { Write-Error "Anahtar dosyası yok: $Keystore"; exit 2 }
$root = Split-Path $PSScriptRoot -Parent
$presets = Join-Path $root "export_presets.cfg"
$out = if ($Apk) { "build/android/yaratiko_release.apk" } else { "build/android/yaratiko.aab" }
New-Item -ItemType Directory -Force (Join-Path $root "build/android") | Out-Null

# Gradle daemon'u derlemeden sonra açık kalıp Godot'nun çıktı borusunu tutuyordu: Godot AAB'yi yazdıktan sonra
# kapanmıyordu (2026-12-17). Daemon'suz derlemede Gradle iş bitince çıkar.
$env:GRADLE_OPTS = "-Dorg.gradle.daemon=false $env:GRADLE_OPTS".Trim()
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = (Resolve-Path $Keystore).Path
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $Alias
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = (Get-Content -Raw $PasswordFile).Trim()
$backup = $null
try {
	if ($Apk) {
		# "Android (Play)" ön ayarı AAB üretir; APK için biçim geçici olarak değişir, sonra dosya aynen geri yazılır.
		$backup = [IO.File]::ReadAllText($presets)
		$section = [regex]::Match($backup, '(?s)\[preset\.\d+\]\s*\r?\nname="Android \(Play\)".*?\[preset\.\d+\.options\].*?gradle_build/export_format=1')
		if (-not $section.Success) { throw "Android (Play) ön ayarında gradle_build/export_format=1 bulunamadı" }
		$patched = $backup.Substring(0, $section.Index + $section.Length - 1) + "0" + $backup.Substring($section.Index + $section.Length)
		if ($Emulator) {
			# x86_64 emülatör ARM kodunu çevirerek de çalıştırır, ama yavaş çalışır ve çökme dökümünde yığın izi
			# çıkmaz (crash_dump çevrilen kodun durumunu okuyamıyor); deneme emülatörün kendi mimarisinde yapılır.
			$arm = $patched.IndexOf("architectures/arm64-v8a=true", $section.Index)
			if ($arm -lt 0) { throw "Android (Play) ön ayarında architectures/arm64-v8a=true bulunamadı" }
			$patched = $patched.Insert($arm, "architectures/x86_64=true`n")
		}
		[IO.File]::WriteAllText($presets, $patched)
	}
	& $godot --headless --path $root --install-android-build-template --export-release "Android (Play)" $out
	if ($LASTEXITCODE -ne 0) { throw "Godot dışa aktarma başarısız (çıkış kodu $LASTEXITCODE)" }
} finally {
	if ($null -ne $backup) { [IO.File]::WriteAllText($presets, $backup) }
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
}
$file = Get-Item (Join-Path $root $out)
"Yazıldı: $out ({0:N1} MB)" -f ($file.Length / 1MB)
