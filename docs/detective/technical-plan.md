# Plan técnico: juego de detectives y repaso espaciado

> **En revisión.** El formato de los casos y las etapas cambian con [season-1-plan.md](season-1-plan.md). Siguen vigentes el guardado local y FSRS.

Propuesta. No se programa nada hasta aprobar el [guion del caso 1](case-01-script.md).

## Decisiones

| Tema | Propuesta | Motivo |
| --- | --- | --- |
| Contenido de los casos | Un JSON por caso, incluido en la app | Funciona sin conexión, se revisa en git y un caso nuevo no exige migrar datos |
| Progreso | SwiftData, que ya usa la app y guarda en SQLite | No hace falta otra base de datos |
| Repaso | FSRS-6 con [swift-fsrs](https://github.com/open-spaced-repetition/swift-fsrs) | Oficial, licencia MIT, compatible con iOS y macOS |
| Gráficos | SwiftUI, sin SpriteKit | Son escenas, diálogos y puntos para tocar, no acción en tiempo real |

**FSRS y no SM-2:** FSRS estima la probabilidad de que recuerdes cada dato y programa el repaso según el nivel de retención deseado. Empezaríamos con 90 % y los parámetros predeterminados. Con `swift-fsrs` hay que pasar los pesos de FSRS-6 de forma explícita, porque si se omiten usa FSRS-5.

## Dónde aplica FSRS

- **Dentro del caso, no.** La historia controla cuándo vuelve cada dato, porque un caso dura una hora y FSRS trabaja en días.
- **Después del caso, sí.** Los datos aprendidos entran al repaso con el nombre «Archivo de pistas».
- **En las rutas, sí.** Cada respuesta actualiza la misma tarjeta, y la pantalla principal muestra «Repaso de hoy».

Todo usa el número `n` de `questions.json`: un dato aprendido en el caso cuenta también en su ruta.

| Resultado | Calificación FSRS |
| --- | --- |
| Incorrecto | Again |
| Correcto con cuaderno o ayuda | Hard |
| Correcto de memoria | Good |

## Datos

Dos modelos nuevos de SwiftData, separados por usuario:

- `ReviewCard`: pregunta, estabilidad, dificultad, último repaso, próximo repaso, repeticiones y fallos
- `CaseSave`: caso, escena, horas restantes, pistas, decisiones y resultado

`ProgresoLocal` no cambia. Agregar modelos debería ser una migración ligera, y se probará con datos de la versión actual.

**Límite de Clerk.** Solo hay 8 KB por usuario, así que las tarjetas de más de 650 preguntas no caben con holgura. En la primera versión:

- Los casos resueltos se sincronizan, con una clave nueva en `StudyProgress`.
- Las tarjetas y la partida a medias se quedan en el dispositivo. **Si se borra la app, se pierden.** El nivel de dominio actual sí se conserva y sirve para recrear tarjetas aproximadas.

«Borrar progreso» también debe borrar ambos modelos.

## Formato de un caso

```json
{
  "id": "case-01",
  "version": 1,
  "topic": "prehispanic",
  "title": "El códice que mentía",
  "hours": 72,
  "start": "museum-night",
  "characters": [],
  "clues": [],
  "scenes": [
    {
      "id": "la-venta-arrival",
      "background": "case01LaVenta",
      "hotspots": [{ "id": "head", "x": 0.4, "y": 0.6, "clue": "colossal-head", "facts": [10] }],
      "next": "la-venta-witness"
    }
  ]
}
```

Los `id` se guardan en las partidas, así que no se renombran ni reutilizan. Las escenas son de seis tipos: examinar, diálogo, reto, lámina, viaje y acusación. **Un caso nuevo que use los mismos tipos solo necesita JSON e imágenes.**

## Archivos

```
nature/Detective/          vistas y motor del juego
nature/Detective/Cases/    case-01.json
nature/Review/             FSRS, tarjetas y repaso del día
natureTests/               pruebas (el proyecto aún no tiene)
```

También cambian `GamesView` (tarjeta del juego), `ProgressStore`, `StudyProgress`, `HomeView` y `questions.json`.

## Etapas

Cada una termina con la app funcionando en iOS y macOS.

1. **Motor y capítulo de muestra.** Prólogo y capítulo 1 completos, con gráficos provisionales. *Aquí pruebas si es divertido antes de seguir.*
2. **Repaso con FSRS.** Tarjetas, repaso del día y conexión con rutas.
3. **Caso completo.** Capítulos 2 a 6, acusación, finales y preguntas nuevas.
4. **Arte definitivo.** Fondos, personajes y animaciones.
5. **Pulido.** Notificación de repasos, VoiceOver, texto grande y reducir movimiento.

## Pruebas

- **Validador de casos:** todos los enlaces existen, todas las escenas son alcanzables, no hay callejones sin salida, cada pregunta citada existe y el caso se puede ganar con las horas disponibles.
- **FSRS:** calificaciones, fechas de repaso y cambio de usuario.
- **Datos:** abrir una base de la versión actual sin perder progreso.
- **Manual:** partida completa en iPhone 17 y en macOS, en modo avión.
