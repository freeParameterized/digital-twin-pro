# Comprehensive Flutter Setup and Build Script for Samsung S25
# This script will attempt to find Flutter, install dependencies, and build the APK

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Flutter APK Builder for Samsung S25" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Function to find Flutter
function Find-Flutter {
    $searchPaths = @(
        "$env:LOCALAPPDATA\Android\flutter\bin",
        "C:\src\flutter\bin",
        "C:\flutter\bin",
        "$env:USERPROFILE\flutter\bin",
        "$env:PROGRAMFILES\flutter\bin",
        "$env:PROGRAMFILES(X86)\flutter\bin",
        "C:\Users\$env:USERNAME\AppData\Local\Android\flutter\bin",
        "D:\flutter\bin",
        "E:\flutter\bin"
    )
    
    foreach ($path in $searchPaths) {
        if (Test-Path "$path\flutter.bat") {
            Write-Host "✓ Found Flutter at: $path" -ForegroundColor Green
            return $path
        }
    }
    return $null
}

# Try to find Flutter
$flutterPath = Find-Flutter

if (-not $flutterPath) {
    Write-Host "✗ Flutter SDK not found!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please install Flutter SDK:" -ForegroundColor Yellow
    Write-Host "1. Download from: https://flutter.dev/docs/get-started/install/windows" -ForegroundColor White
    Write-Host "2. Extract to C:\src\flutter (or another location)" -ForegroundColor White
    Write-Host "3. Add Flutter\bin to your PATH environment variable" -ForegroundColor White
    Write-Host "4. Restart your terminal and run this script again" -ForegroundColor White
    Write-Host ""
    Write-Host "Or install via winget:" -ForegroundColor Yellow
    Write-Host "  winget install --id=Google.Flutter -e" -ForegroundColor White
    Write-Host ""
    exit 1
}

# Add Flutter to PATH for this session
$env:Path = $flutterPath + ";" + $env:Path

# Verify Flutter
Write-Host "Verifying Flutter installation..." -ForegroundColor Cyan
& "$flutterPath\flutter.bat" --version
if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Flutter verification failed" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Step 1: Getting Dependencies" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Navigate to project
Set-Location "d:\FlutterApps\FreeInventoryManagementSystem"

# Get dependencies
& "$flutterPath\flutter.bat" pub get
if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Failed to get dependencies" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Step 2: Checking Flutter Doctor" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

& "$flutterPath\flutter.bat" doctor
Write-Host ""

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Step 3: Building APK for Samsung S25" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Building release APK (this may take 5-10 minutes)..." -ForegroundColor Yellow

# Build APK
& "$flutterPath\flutter.bat" build apk --release

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "✓ BUILD SUCCESSFUL!" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host ""
    $apkPath = "build\app\outputs\flutter-apk\app-release.apk"
    if (Test-Path $apkPath) {
        $apkInfo = Get-Item $apkPath
        Write-Host "APK Location: $($apkInfo.FullName)" -ForegroundColor Cyan
        Write-Host "APK Size: $([math]::Round($apkInfo.Length / 1MB, 2)) MB" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "To install on Samsung S25:" -ForegroundColor Yellow
        Write-Host "1. Connect phone via USB" -ForegroundColor White
        Write-Host "2. Enable USB Debugging (Settings > Developer Options)" -ForegroundColor White
        Write-Host "3. Run: adb install $apkPath" -ForegroundColor White
        Write-Host "   Or copy APK to phone and install manually" -ForegroundColor White
    }
} else {
    Write-Host ""
    Write-Host "✗ BUILD FAILED" -ForegroundColor Red
    Write-Host "Check the error messages above for details" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Common fixes:" -ForegroundColor Yellow
    Write-Host "- Run: flutter clean" -ForegroundColor White
    Write-Host "- Run: flutter pub get" -ForegroundColor White
    Write-Host "- Check: flutter doctor -v" -ForegroundColor White
    exit 1
}
