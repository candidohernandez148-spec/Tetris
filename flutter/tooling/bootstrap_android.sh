#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ ! -d android ]]; then
  flutter create --platforms=android --org com.candidohernandez --project-name tetris .
fi

KOTLIN_DIR="android/app/src/main/kotlin/com/candidohernandez/tetris"
mkdir -p "$KOTLIN_DIR" android/app/src/main/jniLibs
cp platform/android/MainActivity.kt "$KOTLIN_DIR/MainActivity.kt"

AUDIO_SOURCE="platform/android/src/main/assets/audio"
AUDIO_TARGET="android/app/src/main/assets/audio"
AUDIO_ARCHIVE="$ROOT/../Tetris_audio_integracion.zip"

# Si el paquete se dejó en la raíz del repositorio, extrae automáticamente
# los OGG en la carpeta de assets que utiliza el host Android.
if [[ -f "$AUDIO_ARCHIVE" ]]; then
  TEMP_AUDIO_DIR="$(mktemp -d)"
  unzip -oq "$AUDIO_ARCHIVE" -d "$TEMP_AUDIO_DIR"
  PACKAGED_AUDIO="$TEMP_AUDIO_DIR/flutter/platform/android/src/main/assets/audio"
  if [[ -d "$PACKAGED_AUDIO" ]]; then
    mkdir -p "$AUDIO_SOURCE"
    cp -af "$PACKAGED_AUDIO/." "$AUDIO_SOURCE/"
  fi
  rm -rf "$TEMP_AUDIO_DIR"
fi

if [[ -f "$AUDIO_SOURCE/title_screen.ogg" ]]; then
  mkdir -p "$AUDIO_TARGET"
  cp -af "$AUDIO_SOURCE/." "$AUDIO_TARGET/"
  echo "Pistas de audio copiadas: $(find "$AUDIO_TARGET" -maxdepth 1 -name '*.ogg' | wc -l)"
else
  echo "ADVERTENCIA: faltan las pistas. Coloca Tetris_audio_integracion.zip en la raíz del repositorio y vuelve a ejecutar este script." >&2
fi

mkdir -p test
cp tooling/widget_test.dart test/widget_test.dart

APP_GRADLE="android/app/build.gradle.kts"
sed -i "s/minSdk = flutter.minSdkVersion/minSdk = 27/" "$APP_GRADLE"

MANIFEST="android/app/src/main/AndroidManifest.xml"
if ! grep -q 'android.permission.VIBRATE' "$MANIFEST"; then
  sed -i 's#<manifest xmlns:#<manifest xmlns:#' "$MANIFEST"
  sed -i '/<application/i\    <uses-permission android:name="android.permission.VIBRATE" />' "$MANIFEST"
fi

GRADLE="android/app/build.gradle.kts"
if ! grep -q 'buildRustAndroid' "$GRADLE"; then
  cat >> "$GRADLE" <<'GRADLE_EOF'

// Build the Rust gameplay engine for the Android ABIs packaged in this APK.
val buildRustAndroid by tasks.registering(Exec::class) {
    val repoRoot = rootProject.projectDir.resolve("../..")
    val rustProject = repoRoot.resolve("rust/tetris_engine")
    workingDir = rustProject
    commandLine(
        "cargo", "ndk",
        "-t", "arm64-v8a",
        "-t", "armeabi-v7a",
        "-t", "x86_64",
        "-o", rootProject.projectDir.resolve("app/src/main/jniLibs").absolutePath,
        "build", "--release",
    )
}
tasks.named("preBuild").configure { dependsOn(buildRustAndroid) }
GRADLE_EOF
fi

echo "Android host preparado. Ejecuta flutter pub get y flutter build apk."
