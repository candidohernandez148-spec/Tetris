#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO_ROOT="$(cd "$ROOT/.." && pwd)"
cd "$ROOT"

if [[ ! -d android ]]; then
  flutter create --platforms=android --org com.candidohernandez --project-name tetris .
fi

KOTLIN_DIR="android/app/src/main/kotlin/com/candidohernandez/tetris"
mkdir -p "$KOTLIN_DIR" android/app/src/main/jniLibs
cp platform/android/MainActivity.kt "$KOTLIN_DIR/MainActivity.kt"

AUDIO_SOURCE="platform/android/src/main/assets/audio"
AUDIO_TARGET="android/app/src/main/assets/audio"
AUDIO_ARCHIVE="${TETRIS_AUDIO_ARCHIVE:-$REPO_ROOT/Tetris_audio_integracion.zip}"
EXPECTED_TRACKS=(
  title_screen
  a_type_music_v1_0
  a_type_music_v1_1
  b_type_music
  c_type_music
  ranking
  stage_clear
  game_over
  unknown_jingle
  rocket_launch
  danger_2_player
  game_over_2_player
  round_over_2_player
  level_9_ending_1
  level_9_ending_2
  level_9_ending_3
  level_9_ending_4
  level_9_ending_5
)

missing_tracks() {
  local folder="$1"
  local track
  for track in "${EXPECTED_TRACKS[@]}"; do
    [[ -s "$folder/$track.ogg" ]] || printf '%s\n' "$track.ogg"
  done
}

if [[ -f "$AUDIO_ARCHIVE" ]]; then
  if ! unzip -tq "$AUDIO_ARCHIVE" >/dev/null; then
    echo "ERROR: $AUDIO_ARCHIVE no es un ZIP válido." >&2
    exit 1
  fi

  TEMP_AUDIO_DIR="$(mktemp -d)"
  trap 'rm -rf "$TEMP_AUDIO_DIR"' EXIT
  unzip -oq "$AUDIO_ARCHIVE" -d "$TEMP_AUDIO_DIR"
  PACKAGED_AUDIO="$TEMP_AUDIO_DIR/flutter/platform/android/src/main/assets/audio"
  if [[ ! -d "$PACKAGED_AUDIO" ]]; then
    echo "ERROR: el ZIP no contiene flutter/platform/android/src/main/assets/audio/." >&2
    exit 1
  fi

  MISSING="$(missing_tracks "$PACKAGED_AUDIO")"
  if [[ -n "$MISSING" ]]; then
    echo "ERROR: el paquete de audio está incompleto. Faltan:" >&2
    printf '%s\n' "$MISSING" >&2
    exit 1
  fi

  mkdir -p "$AUDIO_SOURCE"
  cp -af "$PACKAGED_AUDIO/." "$AUDIO_SOURCE/"
  rm -rf "$TEMP_AUDIO_DIR"
  trap - EXIT
elif [[ ! -d "$AUDIO_SOURCE" ]]; then
  mkdir -p "$AUDIO_SOURCE"
fi

MISSING="$(missing_tracks "$AUDIO_SOURCE")"
if [[ -n "$MISSING" ]]; then
  echo "ADVERTENCIA: faltan recursos de audio. Coloca Tetris_audio_integracion.zip en la raíz del repositorio o define TETRIS_AUDIO_ARCHIVE." >&2
  printf '%s\n' "$MISSING" >&2
  if [[ "${TETRIS_REQUIRE_AUDIO:-0}" == "1" ]]; then
    exit 1
  fi
else
  mkdir -p "$AUDIO_TARGET"
  cp -af "$AUDIO_SOURCE/." "$AUDIO_TARGET/"
  TARGET_MISSING="$(missing_tracks "$AUDIO_TARGET")"
  if [[ -n "$TARGET_MISSING" ]]; then
    echo "ERROR: no se copiaron todas las pistas a los assets Android:" >&2
    printf '%s\n' "$TARGET_MISSING" >&2
    exit 1
  fi
  echo "Integración de audio verificada: ${#EXPECTED_TRACKS[@]} pistas OGG."
fi

mkdir -p test
cp tooling/widget_test.dart test/widget_test.dart

APP_GRADLE="android/app/build.gradle.kts"
sed -i "s/minSdk = flutter.minSdkVersion/minSdk = 27/" "$APP_GRADLE"

MANIFEST="android/app/src/main/AndroidManifest.xml"
if ! grep -q 'android.permission.VIBRATE' "$MANIFEST"; then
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
