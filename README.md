# Tetris para Android

Esta rama contiene la migración progresiva a **Flutter + Rust + Kotlin**, tomando como referencia de reglas el código Pascal aportado por el usuario.

- **Flutter:** interfaz, tablero, menús y controles táctiles.
- **Rust:** motor de juego y reglas de Tetris, expuesto mediante Dart FFI.
- **Kotlin:** puente Android para audio, vibración, ciclo de vida y récords locales.
- **Audio:** el host Android reproduce música y jingles OGG locales mediante `MediaPlayer`; los efectos de controles/pausa siguen sintetizados con `AudioTrack`. El paquete de 18 pistas convertido desde los FLAC aportados se entrega por separado como `Tetris_audio_integracion.zip` y debe copiarse a la raíz del repositorio antes de ejecutar el bootstrap Android.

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

Para añadir la banda sonora: coloca `Tetris_audio_integracion.zip` en la raíz del repositorio y ejecuta `bash flutter/tooling/bootstrap_android.sh`. El script extrae y copia automáticamente las 18 pistas a los assets Android; si faltan, lo advierte. El menú principal también muestra cuántas pistas encontró el APK. Después compila con `cd flutter && flutter build apk --debug`.

La música se pausa y reanuda conservando la posición. El botón de inicio y el botón Atrás regresan al menú principal sin cerrar la aplicación.

Requisitos: Flutter estable, Rust estable, cargo-ndk, Android SDK y JDK 17. El mínimo Android se fija en API 27.
