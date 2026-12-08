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


## Alcance confirmado por el usuario: integrar las 18 pistas de Tetris GB

El usuario confirmó que quiere **todos los sonidos y pistas** del álbum KHInsider de Tetris (GB, gamerip, 1989), no solo las cinco pistas principales. Fuente y listado: https://downloads.khinsider.com/game-soundtracks/album/tetris-gb

Catálogo completo (18 archivos; duración total indicada por la página: 13:54; tamaño publicado: 21 MB MP3 / 57 MB FLAC):

1. Title Screen
2. A-Type Music (v1.0)
3. A-Type Music (v1.1)
4. B-Type Music
5. C-Type Music
6. Game Over
7. Ranking
8. Stage Clear (B-Type Game)
9. Level 9 Ending 1 (B-Type Game)
10. Level 9 Ending 2 (B-Type Game)
11. Level 9 Ending 3 (B-Type Game)
12. Level 9 Ending 4 (B-Type Game)
13. Level 9 Ending 5 (B-Type Game)
14. Rocket Launch (B-Type Game)
15. Danger! (2 Player Mode)
16. Round Over (2 Player Mode)
17. Game Over (2 Player Mode)
18. Unknown Jingle

### Requisito de integración

La aplicación debe incorporar el catálogo completo, preservando las 18 pistas como recursos separados, con nombres identificables y reproducción local sin conexión. Las pistas musicales largas se asignarán a menús/partidas; los jingles cortos y resultados se dispararán en eventos apropiados. El contenido de dos jugadores debe conservarse aunque el modo multijugador no esté implementado todavía, sin forzar su reproducción en un contexto incorrecto.

**Bloqueo de recursos:** consultar el índice web no proporciona los archivos de audio como recursos del repositorio. No se han descargado ni incorporado los archivos de KHInsider. Para continuar con la integración real, el usuario debe adjuntar aquí el paquete ZIP o los 18 archivos que haya obtenido y esté autorizado a utilizar. Preferencia técnica: FLAC como fuente maestra; se puede convertir a OGG/Opus o AAC/MP3 según compatibilidad y tamaño del APK. No se debe incluir una descarga automatizada desde KHInsider ni redistribuir audio protegido sin autorización.

Hasta recibir los archivos, el código no debe afirmar que las 18 pistas están integradas. Mantener el motor Flutter + Rust + Kotlin y el funcionamiento offline. La rama de trabajo sigue siendo `flutter-rust-kotlin`; no tocar `main`.


## Paquete de audio aportado e integración inicial

El usuario adjuntó `Tetris.zip` con las 18 pistas FLAC del catálogo. Se inspeccionó el ZIP y se verificó que contiene exactamente las 18 pistas enumeradas arriba. Para el empaquetado Android se preparó una conversión local a OGG Vorbis (VBR calidad q4), manteniendo cada pista como archivo independiente. El paquete preparado se entrega como `Tetris_audio_integracion.zip`; su estructura interna coloca los archivos en:

`flutter/platform/android/src/main/assets/audio/`

El bootstrap Android copia esa carpeta a `android/app/src/main/assets/audio/`. Tras copiar el paquete en la raíz del repositorio, debe ejecutarse `bash flutter/tooling/bootstrap_android.sh` antes de compilar.

Nombres de recurso: `title_screen`, `a_type_music_v1_0`, `a_type_music_v1_1`, `b_type_music`, `c_type_music`, `game_over`, `ranking`, `stage_clear`, `level_9_ending_1` a `level_9_ending_5`, `rocket_launch`, `danger_2_player`, `round_over_2_player`, `game_over_2_player` y `unknown_jingle`.

El host Android ahora expone reproducción local mediante `MediaPlayer`: una pista de música en bucle y un jingle independiente sin bucle. Flutter selecciona Title Screen en el menú, A-Type v1.0 en Maratón/Clásico, B-Type en Carrera, C-Type en Supervivencia/Turbo, Ranking en Hall of Fame, Stage Clear al completar 40 líneas en Carrera y Game Over al terminar la partida. Los efectos de pausa/reanudación y controles siguen usando los efectos cortos sintetizados ya existentes, porque el ZIP no contiene pistas independientes identificadas para pausa o reanudación. Las pistas de finales y dos jugadores quedan incluidas en el paquete, reservadas para sus respectivos flujos aún no implementados.

**Estado de entrega:** el código de reproducción y las rutas de integración están en la rama `flutter-rust-kotlin`. El paquete binario de 18 OGG se entrega por separado y todavía debe copiarse al repositorio en la ruta indicada; no se afirma que los recursos binarios estén ya versionados en GitHub ni que el APK se haya compilado o probado en el dispositivo.
