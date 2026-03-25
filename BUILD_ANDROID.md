# Instrucciones de Compilación (Android)

Para compilar el APK de este proyecto tras realizar cambios en el código, utiliza los siguientes comandos:

## 1. Limpiar el proyecto (opcional pero recomendado)
Si realizas un cambio estructural o de dependencias, puede ser útil limpiar la caché:

```powershell
flutter clean
```

## 2. Obtener dependencias
Asegúrate de tener todas las dependencias actualizadas:

```powershell
flutter pub get
```

## 3. Compilar el APK de Release
Genera el paquete de instalación optimizado:

```powershell
flutter build apk --release
```

## Ubicación del APK generado
El resultado se encuentra siempre en:
`build\app\outputs\flutter-apk\app-release.apk`

---

### Notas de Configuración (Importantes)
El proyecto ha sido actualizado para usar las siguientes versiones críticas en `android/settings.gradle.kts`:
- **Kotlin:** 2.2.20
- **Android Gradle Plugin (AGP):** 8.5.2
- **Gradle Wrapper:** 8.14

No intentes bajar estas versiones, ya que las dependencias modernas que usa el proyecto (como `androidx.annotation`) las requieren para evitar errores de incompatibilidad de metadatos.
