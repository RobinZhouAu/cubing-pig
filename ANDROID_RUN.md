# Android Run Commands

## Check devices

```powershell
flutter devices
```

## Run on the Android emulator

```powershell
flutter run -d emulator-5554
```

## Run in release mode on the Android emulator

```powershell
flutter run --release -d emulator-5554
```

## Rebuild after resource or config changes

```powershell
flutter clean
flutter pub get
flutter run -d emulator-5554
```

## Build APK

```powershell
flutter build apk --debug
flutter build apk --release
```

## Install the built APK with adb

```powershell
adb install -r build\\app\\outputs\\flutter-apk\\app-debug.apk
adb install -r build\\app\\outputs\\flutter-apk\\app-release.apk
```

## Install the release APK on a connected Android phone

```powershell
C:\Users\RobinZhou\AppData\Local\Android\sdk\platform-tools\adb.exe install -r build\app\outputs\flutter-apk\app-release.apk
```

If the install fails because an existing app has a different signature, run:

```powershell
C:\Users\RobinZhou\AppData\Local\Android\sdk\platform-tools\adb.exe uninstall com.example.cubing_pig
C:\Users\RobinZhou\AppData\Local\Android\sdk\platform-tools\adb.exe install build\app\outputs\flutter-apk\app-release.apk
```

## Notes

- The current Android emulator device id is `emulator-5554`.
- If `flutter run` starts the wrong platform, add `-d emulator-5554`.
- The game is configured for Android landscape by default.
