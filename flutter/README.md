# Flutter + Rust + Kotlin

Aplicación Flutter que usa el motor Rust por Dart FFI. El proyecto Android nativo y el puente Kotlin se incorporarán en las siguientes fases de la migración.

## Requisitos

- Flutter 3.24 o posterior.
- Rust estable.
- Android SDK / JDK 17.
- `cargo-ndk` para compilar la biblioteca Rust para Android.

## Motor Rust

Ejecuta las pruebas del motor desde la raíz del repositorio:

```sh
cargo test --manifest-path rust/tetris_engine/Cargo.toml
```

Para generar la biblioteca Android (ejemplo ARM64):

```sh
cargo install cargo-ndk
cargo ndk -t arm64-v8a -o flutter/android/app/src/main/jniLibs build --release --manifest-path rust/tetris_engine/Cargo.toml
```

La biblioteca resultante debe quedar como `flutter/android/app/src/main/jniLibs/arm64-v8a/libtetris_engine.so`.

## Estado

La interfaz Flutter y el cliente FFI están en construcción. La compilación instalable se habilitará cuando se integre el host Android y su puente Kotlin.
