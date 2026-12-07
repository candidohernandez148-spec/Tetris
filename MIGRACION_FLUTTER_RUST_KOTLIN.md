# Migración a Flutter + Rust + Kotlin

## Objetivo

Reconstruir el juego Android tomando como referencia de comportamiento el archivo Pascal aportado por el usuario. La implementación será nueva: no se trasladarán llamadas DOS/CRT/Graph ni se copiará código de presentación VGA.

## Arquitectura objetivo

- **Flutter (Dart):** interfaz, tablero renderizado, menús, animaciones, controles táctiles y navegación.
- **Rust:** motor determinista del juego, tablero, piezas, colisiones, rotación, gravedad, limpieza de líneas, niveles y puntuación. Se expone una ABI C para Dart FFI.
- **Kotlin (Android):** integración con el sistema operativo: audio, vibración, ciclo de vida, preferencias y persistencia local de récords mediante un canal de plataforma.

## Organización propuesta

- `flutter/`: aplicación Flutter.
- `rust/tetris_engine/`: biblioteca Rust compilada como `cdylib` para Android.
- `flutter/android/`: host Android generado por Flutter y código Kotlin de integración.
- `docs/`: notas de reglas y decisiones de migración.

Se conserva temporalmente el proyecto Compose existente en `app/` hasta que la versión Flutter compile y supere las pruebas; no se elimina código funcional durante la transición.

## Reglas extraídas del Pascal

- Tablero jugable de 12 columnas por 20 filas, con bordes laterales y suelo.
- Siete definiciones de pieza explícitas en `EscogeFicha`; cada pieza tiene un número propio de estados de rotación (1, 2 o 4).
- Una pieza siguiente visible; la siguiente se elige aleatoriamente.
- Nivel inicial seleccionable entre 1 y 10.
- Handicap seleccionable entre 0 y 9; las filas inferiores se rellenan aleatoriamente.
- Movimiento horizontal con izquierda/derecha, rotación con espacio y caída por gravedad. La tecla abajo fuerza el siguiente ciclo de caída; no hay hard drop ni hold en esta fuente.
- Velocidad base derivada de `(600 - 33 * nivel) / 2` y dos esperas por ciclo; la cadencia aproximada de caída es `600 - 33 * nivel` milisegundos.
- Limpieza de hasta cuatro filas por colocación.
- Las puntuaciones por tipo de limpieza se acumulan para el cambio de nivel: simple 100, doble 225, triple 350 y cuatro líneas 500. El cambio de nivel se produce al alcanzar cada bloque de 20 líneas y concede la suma acumulada.
- Cada pieza colocada añade `(fila_de_anclaje + nivel * 2) div 2` puntos, usando la fila y el nivel en el momento de cerrar la pieza.
- Tabla local de siete récords, ordenada por puntos y luego nivel; el nombre admite hasta 12 caracteres.
- Menú para sonido, Hall of Fame, volver al juego y salir; pantalla de fin de partida con opción de volver a jugar.

## Decisiones y límites

- La fuente acredita a Víctor Barbero (2001–2003), pero el archivo no incluye una licencia de reutilización. Se mantendrá la atribución como referencia histórica y se realizará una implementación nueva de las reglas; antes de reutilizar literalmente código o recursos originales habría que confirmar sus permisos.
- No se incorporan mecánicas que la fuente no contiene (hold, ghost, hard drop, cola múltiple, T-Spins o modos adicionales).
- Los gráficos VGA se reinterpretan en una interfaz móvil; no se emula el modo gráfico DOS.
- La persistencia de récords se adaptará a almacenamiento local Android, sin archivos DOS/Pascal.

## Fases

1. Extraer y documentar reglas; crear motor Rust y pruebas unitarias.
2. Crear el proyecto Flutter y conectar Dart FFI con Rust.
3. Implementar UI móvil y controles táctiles.
4. Añadir el puente Kotlin para sonido, vibración, ciclo de vida y récords.
5. Configurar compilación Android por ABI y CI; verificar APK en dispositivo.

## Criterios de aceptación

- El motor reproduce las siete formas y sus límites de rotación.
- Movimiento, colisiones, bloqueo, líneas, handicap, niveles y puntuación tienen pruebas.
- Flutter consume el motor Rust por FFI; la UI no duplica las reglas.
- Kotlin se limita a servicios Android y no contiene la lógica del juego.
- La compilación de Android produce un APK instalable antes de retirar el proyecto Compose.
