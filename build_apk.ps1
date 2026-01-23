# Flutter APK Build Script for Samsung S25
Write-Host "Flutter APK Builder for Samsung S25" -ForegroundColor Cyan
Write-Host ""

$searchPaths = @(
    "$env:LOCALAPPDATA\Android\flutter\bin",
    "C:\src\flutter\bin",
    "C:\flutter\bin",
    "$env:USERPROFILE\flutter\bin",
    "$env:PROGRAMFILES\flutter\bin"
)

$flutterPath = $null
foreach ($path in $searchPaths) {
    $flutterBat = Join-Path $path "flutter.bat"
    if (Test-Path $flutterBat) {
        Write-Host "Found Flutter at: $path" -ForegroundColor Green
        $flutterPath = $path
        break
    }
}

if (-not $flutterPath) {
    Write-Host "Flutter SDK not found!" -ForegroundColor Red
    Write-Host "Please install Flutter from: https://flutter.dev/docs/get-started/install/windows" -ForegroundColor Yellow
    Write-Host "Or run: winget install --id=Google.Flutter -e" -ForegroundColor Yellow
    exit 1
}

$flutterCmd = Join-Path $flutterPath "flutter.bat"
$env:Path = "$flutterPath;$env:Path"

Write-Host "Verifying Flutter..." -ForegroundColor Cyan
& $flutterCmd --version

Set-Location "d:\FlutterApps\FreeInventoryManagementSystem"

Write-Host "Getting dependencies..." -ForegroundColor Cyan
& $flutterCmd pub get

Write-Host "Building APK (this may take 5-10 minutes)..." -ForegroundColor Yellow
& $flutterCmd build apk --release

if ($LASTEXITCODE -eq 0) {
    $apkPath = "build\app\outputs\flutter-apk\app-release.apk"
    if (Test-Path $apkPath) {
        $apkInfo = Get-Item $apkPath
        Write-Host ""
        Write-Host "BUILD SUCCESSFUL!" -ForegroundColor Green
        Write-Host "APK: $($apkInfo.FullName)" -ForegroundColor Cyan
        Write-Host "Size: $([math]::Round($apkInfo.Length / 1MB, 2)) MB" -ForegroundColor Cyan
    }
} else {
    Write-Host "Build failed. Check errors above." -ForegroundColor Red
    exit 1
}
