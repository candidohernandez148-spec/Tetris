# Tetris para Android

Juego de bloques para Android desarrollado en Kotlin y Jetpack Compose, con controles táctiles y una interfaz vertical adaptada a teléfonos como el Samsung Galaxy A34 5G.

## Modos de juego

- **Maratón:** objetivo de 150 líneas con dificultad progresiva.
- **Sprint 40:** completa 40 líneas lo más rápido posible.
- **Ultra:** consigue la mayor puntuación en 2 minutos.
- **Clásico:** velocidad retro y sin retener piezas.
- **Supervivencia:** resiste las filas de basura que suben periódicamente.
- **Zen:** partida relajada sin objetivo de líneas.
- **Turbo:** caída de piezas a velocidad extrema.

## Mecánicas

- Tablero de 10 × 20 y las siete piezas clásicas.
- Vista fantasma de la posición de aterrizaje.
- Cola de próximas piezas configurable.
- Retener e intercambiar pieza (Hold), excepto en modo Clásico.
- Rotación horaria y antihoraria con pequeños desplazamientos de pared.
- Caída suave y caída instantánea.
- Puntuación por líneas, T-Spins, combos y bonificación Back-to-Back.
- Niveles y velocidad progresiva.
- Récord independiente guardado localmente para cada modo.
- Pausa, reanudación y reinicio.

## Ajustes

- Activar o desactivar la pieza fantasma.
- Activar o desactivar Hold.
- Mostrar entre una y cinco piezas siguientes.
- Elegir el nivel inicial.

Las preferencias y récords se guardan localmente en el dispositivo. El juego no necesita cuenta ni conexión a Internet.

## Requisitos y compilación

- Android Studio reciente.
- JDK 17.
- Android SDK 35.
- Android 8.1 (API 27) o posterior.

Abre el proyecto en Android Studio, sincroniza Gradle y ejecuta la configuración `app`. La orientación está fijada en vertical.

**Dispositivo de referencia:** Samsung Galaxy A34 5G.
