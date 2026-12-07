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
if [[ -d "$AUDIO_SOURCE" ]]; then
  mkdir -p "$AUDIO_TARGET"
  cp -a "$AUDIO_SOURCE/." "$AUDIO_TARGET/"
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
