# Análisis de audio de la ROM NES aportada

## Archivo inspeccionado

- Archivo: `Tetris [NES] español.nes`
- Tamaño: 49.168 bytes
- Cabecera iNES: `4E 45 53 1A 02 02 10 00`
- PRG ROM: 32 KiB
- CHR ROM: 16 KiB
- Mapper declarado: 1
- Trainer: no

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

## Estado de extracción

Este análisis confirma que hay rutinas de audio y sus registros de destino. **Todavía no identifica ni extrae el catálogo completo de melodías y efectos**. No se deben etiquetar los sonidos sintetizados actuales como una extracción fiel de la ROM hasta completar el análisis de las tablas y rutinas.

## Integración en la aplicación

La aplicación usa una sola ruta de audio Android:

- Flutter emite eventos de juego por el MethodChannel `tetris/android`.
- Kotlin genera y reproduce los efectos cortos mediante `AudioTrack`.
- La música se inicia/detiene junto con el ciclo de vida, pausa y fin de partida.
- El motor Rust conserva la lógica del juego; no contiene dependencias de audio ni ejecuta la ROM.
