# Building APK for Samsung S25

## Prerequisites

1. **Install Flutter SDK**
   - Download from: https://flutter.dev/docs/get-started/install/windows
   - Extract to a location like `C:\src\flutter` or `C:\flutter`
   - Add Flutter to PATH:
     - Add `C:\src\flutter\bin` (or your Flutter location) to System PATH
     - Restart terminal/IDE after adding to PATH

2. **Install Android Studio**
   - Download from: https://developer.android.com/studio
   - Install Android SDK and accept licenses
   - Set ANDROID_HOME environment variable

3. **Verify Installation**
   ```powershell
   flutter doctor
   ```

## Build Steps

Once Flutter is installed and in PATH:

```powershell
# Navigate to project
cd d:\FlutterApps\FreeInventoryManagementSystem

# Get dependencies
flutter pub get

# Build APK (release mode for Samsung S25)
flutter build apk --release

# Or build app bundle (for Play Store)
flutter build appbundle --release
```

## APK Location

After successful build, find your APK at:
```
build\app\outputs\flutter-apk\app-release.apk
```

## Transfer to Samsung S25

1. Connect Samsung S25 via USB
2. Enable USB Debugging on phone (Settings > Developer Options)
3. Copy APK to phone: `adb install build\app\outputs\flutter-apk\app-release.apk`
4. Or manually copy APK file to phone and install

## Alternative: Build via Android Studio

1. Open project in Android Studio
2. File > Open > Select project folder
3. Wait for Gradle sync
4. Build > Build Bundle(s) / APK(s) > Build APK(s)
5. Wait for build to complete
6. Click "locate" when notification appears

## Troubleshooting

- **Flutter not found**: Add Flutter bin directory to PATH
- **Android SDK issues**: Run `flutter doctor` and fix issues
- **Gradle errors**: Run `flutter clean` then `flutter pub get`
- **Build fails**: Check `flutter doctor -v` for detailed info
