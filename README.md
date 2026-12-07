# Tetris para Android

Juego de bloques para Android desarrollado en Kotlin y Jetpack Compose, con controles táctiles y una interfaz vertical adaptada a teléfonos como el Samsung Galaxy A34 5G. Implementación original inspirada en las funciones y modos descritos por TetrisMania.

## Modos de juego

- **Maratón:** objetivo de 600 líneas, con 15 niveles.
- **Clásico:** objetivo de 150 líneas y velocidad de estilo retro.
- **Carrera:** completa 40 líneas en el menor tiempo posible.
- **Supervivencia:** alcanza 3250 líneas.
- **Turbo:** comienza en el nivel 10 y aumenta la velocidad hasta el nivel 30.
- **NES clásico:** modo retro inspirado en la versión de NES; niveles iniciales 0–19, puntuación clásica por líneas, gravedad progresiva, una sola pieza siguiente y sin Hold, fantasma, T-Spins ni bonificaciones modernas.

## Mecánicas y estadísticas

- Campo de 10 × 20 y las siete piezas clásicas.
- Fantasma para anticipar dónde aterriza la pieza.
- Cola configurable de una a cinco piezas siguientes.
- Retener e intercambiar piezas (Hold).
- Rotación horaria y antihoraria con desplazamientos de pared.
- Caída suave y caída instantánea.
- Puntuación por líneas, T-Spins, combos y bonificación Back-to-Back.
- Récord local independiente por modo.
- Estadísticas de partida: piezas colocadas, T-Spins, mejor combo y tiempo.
- Pausa, reanudación y reinicio.

## Ajustes

- Activar o desactivar la pieza fantasma.
- Activar o desactivar Hold.
- Elegir cuántas piezas siguientes mostrar.
- Seleccionar nivel inicial cuando el modo lo permite.

Las preferencias y los récords se guardan localmente en el dispositivo. No requiere cuenta ni conexión a Internet.

## Requisitos y compilación

- Android Studio reciente.
- JDK 17.
- Android SDK 35.
- Android 8.1 (API 27) o posterior.

Abre el proyecto en Android Studio, sincroniza Gradle y ejecuta la configuración `app`. La orientación está fijada en vertical.

**Dispositivo de referencia:** Samsung Galaxy A34 5G.
