# Análisis de audio de la ROM NES aportada

## Archivo inspeccionado

- Archivo: `Tetris [NES] español.nes`
- Tamaño: 49.168 bytes
- Cabecera iNES: `4E 45 53 1A 02 02 10 00`
- PRG ROM: 32 KiB
- CHR ROM: 16 KiB
- Mapper declarado: 1
- Trainer: no
- CRC32 ROM completa: `09567768`
- CRC32 PRG: `C1605B69`
- CRC32 CHR: `E7E0FD7F`
- SHA-1 PRG: `d6c9dbc5a2137508fcfcfc12e30e96d37cf8960b`
- SHA-1 CHR: `b9bdac9da2043cd2a9ffe1b4164fd70572126989`

## Evidencia de rutinas de audio

En el área PRG se localizaron instrucciones 6502 que escriben directamente en registros APU de la NES. Las direcciones CPU donde aparecen escrituras absolutas son:

| Registro APU | Dirección CPU | Direcciones de código detectadas |
|---|---:|---|
| Pulse 1 control | $4000 | $E278, $E36A, $E3A3, $E459 |
| Pulse 1 sweep | $4001 | $E751 |
| Pulse 1 timer low | $4002 | $E450, $E4A7, $E4E1, $E757 |
| Pulse 1 timer high | $4003 | $E4AC, $E75D |
| Pulse 2 control | $4004 | $E27B, $E4FF |
| Pulse 2 sweep | $4005 | $E740 |
| Pulse 2 timer low | $4006 | $E746 |
| Pulse 2 timer high | $4007 | $E74C |
| Triangle control | $4008 | $E283, $E542 |
| Triangle timer low | $400A | $E561 |
| Triangle timer high | $400B | $E54D, $E56A |
| Noise control | $400C | $E27E, $E2F0, $E313, $E9F3 |
| Noise period | $400E | $E2D3, $E9F9 |
| Noise length | $400F | $E9FF |
| DMC control | $4010 | $EA2E |
| DMC direct load | $4011 | $E24C, $E273, $E52B, $EA38 |
| DMC sample address | $4012 | referencias STY detectadas |
| DMC sample length | $4013 | $E51B, $EA21 |
| APU status | $4015 | $E1DA, $E526, $E530, $EA33, $EA3D |
| Frame counter | $4017 | $E218 |

## Qué significa

La ROM programa los canales de audio de la NES (dos canales de pulso, triángulo, ruido y DMC). No contiene archivos WAV/MP3 independientes. Para reconstruir fielmente todo el audio hay que seguir las rutinas 6502, identificar las tablas de notas, patrones, duraciones y secuencias de efectos, y reproducir esos eventos mediante un sintetizador APU compatible.

## Segunda referencia técnica: desensamblado de Tetris NES

Se localizó el proyecto público [Fordi/tetris-nes](https://github.com/Fordi/tetris-nes), un desensamblado del Tetris NES de Nintendo. Su README declara que reconstruye la ROM estadounidense con MD5 `ec58574d96bee8c8927884ae6e7a2508`. El proyecto separa datos musicales en ensamblador e incluye secuencias para:

- Música 1, 2 y 3.
- Versiones rápidas gestionadas por la lógica musical.
- Música de pantalla de título.
- Éxito de B-Type.
- Felicitaciones y finales.

Los archivos de secuencias identificados en esa referencia son `audio/music/music1.asm`, `music2.asm`, `music3.asm`, `music_titlescreen.asm`, `music_bTypeGoalAchieved.asm`, `music_congratulations.asm` y `music_endings.asm`. El propio desensamblado describe comandos de instrumento, duración y tono; no son archivos de audio grabados.

El archivo `main.asm` de esa referencia también identifica efectos separados para: selección de opción, cambio de pantalla de menú, desplazamiento de pieza, Tetris conseguido, rotación, subida de nivel, fijación de pieza, chirp/chirp, limpieza de línea, línea completada, efecto de caída y golpe (`donk`), cortina de fin de partida y cohete de final. La implementación del driver usa varios canales APU (pulso 1, pulso 2, triángulo y ruido); no basta con asignar un tono simple a cada evento.

**Comprobación de identidad:** la ROM aportada tiene MD5 `abc988c79708178d7f646111db85d744`, SHA-1 `3c843c49c8d714344f32d6e687a20473192a0277` y CRC32 `09567768`. Su PRG tiene CRC32 `C1605B69`, mientras que la ficha pública de la versión USA lista PRG CRC32 `943DFBBE` y ROM combinada CRC32 `1394F57E`. Tampoco coincide con el MD5 `ec58574d96bee8c8927884ae6e7a2508` declarado por el desensamblado. Por tanto, no es seguro reutilizar sus tablas de notas como si fueran las de este archivo. La referencia solo orienta el análisis del driver; la extracción debe partir de los bytes de esta ROM concreta.

## Validación adicional sobre el archivo aportado

Se comprobaron directamente bytes de la PRG en los offsets correspondientes al banco fijo: en CPU `$E000` comienza una tabla de saltos a rutinas de audio y en `$E218`, `$E24C`, `$E278`, `$E36A`, `$E459`, `$E751`, `$E9F3` y `$EA2E` aparecen instrucciones que escriben en los registros APU. Esto confirma que la ROM contiene un driver de audio ejecutable, pero no identifica todavía las secuencias completas de música ni permite afirmar que las tablas del desensamblado externo sean idénticas.

## Estado de extracción

La búsqueda ya ha localizado una referencia de desensamblado con secuencias musicales separadas, pero **todavía no se ha generado un paquete de audio verificado a partir de la ROM exacta aportada**. Tampoco está completo el catálogo de efectos de juego. No se deben etiquetar los tonos sintetizados actuales como sonidos originales.

El siguiente trabajo técnico es identificar el driver y las tablas correspondientes a la ROM con los hashes indicados, reconstruir sus secuencias por canal y validar el resultado contra la salida APU de esa misma ROM. Solo después se deben integrar los recursos o secuencias verificados en el reproductor nativo de la app.

## Integración en la aplicación

La aplicación usa una sola ruta de audio Android:

- Flutter emite eventos de juego por el MethodChannel `tetris/android`.
- Kotlin genera y reproduce los efectos cortos mediante `AudioTrack`.
- La música se inicia/detiene junto con el ciclo de vida, pausa y fin de partida.
- El motor Rust conserva la lógica del juego; no contiene dependencias de audio ni ejecuta la ROM.


## Nueva dirección aprobada: banda sonora de Tetris para Game Boy

El usuario eligió como referencia musical el álbum de Tetris (Game Boy, 1989) publicado en KHInsider: https://downloads.khinsider.com/game-soundtracks/album/tetris-gb. Esta elección reemplaza la prioridad anterior de extraer el audio de la ROM NES para la banda sonora de la aplicación. No cambia el motor: el juego seguirá siendo una implementación nativa Flutter + Rust + Kotlin, sin emulador.

La página consultada lista 18 pistas, entre ellas Title Screen, A-Type Music (v1.0 y v1.1), B-Type Music, C-Type Music, Game Over, Ranking, Stage Clear, cinco finales de B-Type y Rocket Launch. También lista material de dos jugadores. La página ofrece formatos MP3 y FLAC; la app debe aceptar recursos de audio que el usuario tenga derecho a utilizar.

### Asignación prevista dentro del juego

| Contexto de la app | Pista objetivo |
|---|---|
| Menú / pantalla inicial | Title Screen |
| Partida Maratón / Clásico | A-Type Music (v1.0), con opción v1.1 |
| Partida alternativa / modo Carrera | B-Type Music |
| Modo Supervivencia / Turbo | C-Type Music |
| Fin de partida | Game Over |
| Tabla de récords | Ranking |
| Completar objetivo B-Type | Stage Clear |
| Victoria / secuencia final | Rocket Launch o finales B-Type, según el modo |

Los efectos breves (movimiento, rotación, caída, fijación y limpieza de líneas) deben mantenerse separados de la música. No se deben sustituir por fragmentos de canciones ni por tonos falsamente etiquetados como originales.

### Estado real y requisito de recursos

La página web confirma nombres, duración y disponibilidad de pistas, pero no se han incorporado archivos de audio al repositorio ni se han validado licencias de redistribución. No se descargaron ni copiaron grabaciones protegidas desde la página. Para implementar y probar la reproducción con las grabaciones seleccionadas, el usuario debe adjuntar los archivos de audio que haya obtenido legítimamente (preferiblemente FLAC o WAV; MP3 también puede utilizarse). Una vez recibidos, se podrán normalizar nombres, convertir a recursos Android compatibles si hace falta, mapearlos a los contextos anteriores e integrar el control de pausa/reanudación y volumen.

Hasta que se aporten esos archivos, la integración de las grabaciones de Game Boy queda pendiente; el audio sintetizado existente sigue siendo provisional y no debe presentarse como la banda sonora original.
