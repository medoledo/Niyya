# Dot-source this file from PowerShell to use the Desktop toolchain:
#   . .\scripts\dev-env.ps1
$root = Split-Path -Parent $PSScriptRoot
$desktop = Split-Path -Parent $root

$env:NIYYA_HOME = $root
$env:JAVA_HOME = Join-Path $desktop "jdk-17"
$env:ANDROID_HOME = Join-Path $env:LOCALAPPDATA "Android\Sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:FLUTTER_ROOT = Join-Path $desktop "flutter-sdk"

$env:PATH = @(
    (Join-Path $env:JAVA_HOME "bin"),
    (Join-Path $env:ANDROID_HOME "platform-tools"),
    (Join-Path $env:FLUTTER_ROOT "bin"),
    $env:PATH
) -join ";"

Write-Host "Niyya dev environment ready." -ForegroundColor Green
Write-Host "  Flutter : $(Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat')"
Write-Host "  JDK     : $env:JAVA_HOME"
Write-Host "  Android : $env:ANDROID_HOME"
