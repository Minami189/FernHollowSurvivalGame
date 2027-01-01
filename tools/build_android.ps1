param(
    [string]$Godot = "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe",
    [string]$Jdk = "$env:ProgramFiles\Android\Android Studio\jbr",
    [string]$Sdk = "$env:LOCALAPPDATA\Android\Sdk",
    [string]$Key = "$env:USERPROFILE\.android\debug.keystore"
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$template = "$env:APPDATA\Godot\export_templates\4.8.stable\android_debug.apk"
$tools = "$Sdk\build-tools\36.0.0"
foreach ($file in @($Godot,$template,$Key,"$Jdk\bin\java.exe","$Sdk\platforms\android-36\android.jar","$tools\apksigner.bat","$tools\aapt.exe")) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing $file. See docs/MOBILE.md." }
}
$oldProfile = $env:APPDATA
$oldJava = $env:JAVA_HOME
$oldPath = $env:Path
try {
    # Keep local signing and editor preferences outside the shared preset.
    $env:APPDATA = "$root\.godot\apk-profile"
    $env:JAVA_HOME = $Jdk
    $env:Path = "$Jdk\bin;$oldPath"
    $profileDir = "$env:APPDATA\Godot"
    $templates = "$profileDir\export_templates\4.8.stable"
    New-Item -ItemType Directory -Force $templates,"$root\build" | Out-Null
    Copy-Item -LiteralPath $template -Destination $templates -Force
    $settings = @"
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$($Jdk.Replace('\','/'))"
export/android/android_sdk_path = "$($Sdk.Replace('\','/'))"
export/android/debug_keystore = "$($Key.Replace('\','/'))"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
"@
    [IO.File]::WriteAllText("$profileDir\editor_settings-4.8.tres",$settings)
    $apk = "$root\build\fern-hollow-android.apk"
    $stage = "$root\build\android-test-$([guid]::NewGuid()).apk"
    & $Godot --headless --path $root --export-debug 'Android Playtest' $stage > "$root\.godot\apk-export.log"
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $stage)) { throw 'Export failed. Check .godot/apk-export.log' }
    & "$tools\apksigner.bat" verify --verbose $stage
    if ($LASTEXITCODE -ne 0) { throw 'Invalid APK signature' }
    $info = & "$tools\aapt.exe" dump badging $stage
    if ($LASTEXITCODE -ne 0 -or !($info -match "package: name='com.minami189.fernhollow.playtest'") -or !($info -match 'native-code:.*arm64-v8a.*x86_64')) { throw 'Unexpected Android package or ABI' }
    Move-Item -LiteralPath $stage -Destination $apk -Force
    Write-Host "Verified Android playtest: $apk"
} finally {
    $env:APPDATA = $oldProfile
    $env:JAVA_HOME = $oldJava
    $env:Path = $oldPath
}
