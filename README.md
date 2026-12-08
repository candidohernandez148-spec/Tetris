# Tetris para Android

Esta rama contiene la migración progresiva a **Flutter + Rust + Kotlin**, tomando como referencia de reglas el código Pascal aportado por el usuario.

- **Flutter:** interfaz, tablero, menús y controles táctiles.
- **Rust:** motor de juego y reglas de Tetris, expuesto mediante Dart FFI.
- **Kotlin:** puente Android para audio, vibración, ciclo de vida y récords locales.
- **Audio:** el host Android reproduce música y jingles OGG locales mediante `MediaPlayer`; los efectos de controles/pausa siguen sintetizados con `AudioTrack`. El paquete real de 18 pistas convertido desde los FLAC aportados se entrega por separado como `Tetris_audio_integracion.zip`; el archivo debe estar en la raíz del repositorio (junto a `README.md`) o indicarse mediante `TETRIS_AUDIO_ARCHIVE`.

## Estado de la migración

- Motor Rust inicial con tablero de 12 columnas, fila oculta de aparición y 20 filas de juego.
- Siete definiciones de pieza, rotación, colisiones, gravedad, limpieza de líneas, handicap, niveles y puntuación.
- UI Flutter inicial con selección de nivel/handicap, controles táctiles y Hall of Fame.
- Puente Kotlin para sonidos, vibración y almacenamiento local.
- CI para pruebas Rust y compilación Android Flutter.

El proyecto Android anterior en `app/` se conserva durante la transición. No se eliminará hasta que la nueva aplicación genere un APK y se valide en dispositivo.


## Funciones de juego en desarrollo

- **Retener pieza (Hold):** permite guardar la pieza actual e intercambiarla una vez por pieza colocada.
- **Próximas piezas:** cola de cinco piezas visibles.
- **Pieza fantasma:** muestra la posición de aterrizaje proyectada.
- **Modos:** Maratón (partida sin objetivo de líneas), Clásico (gravedad tradicional más pausada), Carrera (objetivo de 40 líneas), Supervivencia (tablero inicial con handicap) y Turbo (gravedad acelerada).
- La selección de modo y el estado de Hold/cola se guardan junto con la partida para continuarla después.

## Documentación

Consulta [MIGRACION_FLUTTER_RUST_KOTLIN.md](MIGRACION_FLUTTER_RUST_KOTLIN.md) para las reglas extraídas, decisiones técnicas y fases de trabajo.

## Compilación

- Rust: `cargo test --manifest-path rust/tetris_engine/Cargo.toml`
- Flutter/Android: `cd flutter && flutter pub get`
- Preparar host Android y conexión Rust: `bash flutter/tooling/bootstrap_android.sh`
- APK: `cd flutter && flutter build apk --debug`

Para integrar la banda sonora completa:

1. Copia el ZIP original `Tetris_audio_integracion.zip` (el que contiene 18 archivos OGG) en la raíz del repositorio, no dentro de `flutter/`.
2. Ejecuta `bash flutter/tooling/bootstrap_android.sh`.
3. El script valida que el ZIP sea legible y que estén las 18 pistas esperadas antes de copiarlas a los assets Android. También acepta una ruta personalizada mediante `TETRIS_AUDIO_ARCHIVE=/ruta/al/Tetris_audio_integracion.zip`.
4. Para exigir que no falte ninguna pista en una compilación, ejecuta `TETRIS_REQUIRE_AUDIO=1 bash flutter/tooling/bootstrap_android.sh`.
5. Compila con `cd flutter && flutter pub get && flutter test && flutter build apk --debug`.

Si el ZIP no está disponible, el bootstrap deja una advertencia y permite compilar el juego sin banda sonora; la pantalla inicial muestra exactamente qué pistas faltan. No uses un archivo de texto con extensión `.zip`: debe ser el paquete binario auténtico.

La música conserva la posición al pausar y reanudar, incluso si Android cambia el ciclo de vida mientras el reproductor todavía prepara el archivo. El botón de inicio y el botón Atrás regresan al menú principal sin cerrar la aplicación. En Carrera, llegar a 40 líneas se presenta como victoria y no reproduce el jingle de derrota.

Requisitos: Flutter estable, Rust estable, cargo-ndk, Android SDK y JDK 17. El mínimo Android se fija en API 27.
