---
description: Compila el APK de Android en modo release
---
1. Limpia el proyecto (opcional)
```powershell
flutter clean
```
2. Obtiene las dependencias actualizadas
```powershell
flutter pub get
```
// turbo
3. Compila el APK de Release
```powershell
flutter build apk --release
```
4. El APK se encuentra en `build\app\outputs\flutter-apk\app-release.apk`
