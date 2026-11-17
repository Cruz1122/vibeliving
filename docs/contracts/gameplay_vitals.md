# Contrato de módulo: gameplay_vitals

- Estado: **Propuesto**
- Responsable de implementación: **R2 (`@joseDanielRestrepoOrozco`) — `game/gameplay/`**
- Consumidores conocidos: **R1 (`@Cruz1122`) en composición; R4 (`@GuzGuz0208`) para presentar barras y atributos, siempre a través de R1**
- Aprobación técnica requerida: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R5 (`@altamayo02`)**
- Referencias: [`vibeliving_game_concept.md`](../sources/vibeliving_game_concept.md), [`presentation_hud.md`](presentation_hud.md)
- Issue: [#35](https://github.com/Cruz1122/vibeliving/issues/35) (`R2-01`)

Este contrato propone cómo leer y notificar el estado de bienestar de cada trabajador, sus cuatro atributos continuos y sus vicios. R2 conserva la autoridad sobre el estado; R1 conecta el módulo con sus consumidores; R4 solo presenta los datos. Los valores de balance y las decisiones funcionales que el concepto deja abiertas siguen siendo responsabilidad de R5.

## Responsabilidad y alcance

Cada jugador o empleado tiene un estado independiente. El módulo es dueño de sus cuatro barras de bienestar, cuatro atributos continuos y colección de vicios.

**Fuera de alcance:**

- NPC que no sean trabajadores.
- Reglas visuales, animaciones y entrada de usuario.
- Valores iniciales, tasas, catálogo de vicios, niveles de gravedad y porcentajes de penalización no aprobados por R5.
- Autoloads, gestores globales y acceso directo a nodos de presentación.

## Modelo de datos

### Barras de bienestar

Los cuatro identificadores son canónicos y deben coincidir con `presentation_hud.md`.

| ID técnico | Nombre visible | Tipo y rango de lectura | Notas |
|---|---|---|---|
| `dopamine` | Dopamina | `float`, `[0.0, 1.0]` | El máximo efectivo puede reducirse por vicios. |
| `sleep` | Sueño | `float`, `[0.0, 1.0]` | La dirección semántica del valor queda pendiente de confirmación por R5. |
| `stress` | Estrés | `float`, `[0.0, 1.0]` | La regla visual de estrés máximo pertenece al contrato del HUD. |
| `rumination` | Elucubración | `float`, `[0.0, 1.0]` | El concepto no define todos sus efectos ni su recuperación. |

La escala de lectura es fija. `1.0` representa el máximo de la escala base; la capacidad efectiva de una barra puede ser menor por penalizaciones. El valor actual nunca puede superar esa capacidad efectiva.

### Atributos continuos

Estos atributos no son barras de bienestar adicionales. Se leen como valores normalizados independientes.

| ID técnico | Nombre visible | Tipo y rango | Referencia funcional |
|---|---|---|---|
| `vibecoding` | Vibecodeo | `float`, `[0.0, 1.0]` | Capacidad de vibecodear; el balance y sus efectos concretos requieren aprobación de R5. |
| `sawing` | Aserrío | `float`, `[0.0, 1.0]` | El concepto indica que afecta la ventaja inicial del minijuego de aserrar. |
| `tunnel_focus` | Foco de túnel | `float`, `[0.0, 1.0]` | El concepto lo nombra, pero no define sus reglas ni su relación exacta con el hiperfoco temporal. |
| `stamina` | Aguante | `float`, `[0.0, 1.0]` | El concepto lo nombra, pero no define sus reglas ni efectos. |

### Vicios

Los vicios forman una **colección de estados discretos por trabajador**, no un único atributo normalizado.

- Cada vicio tiene un identificador definido por el catálogo aprobado por R5 y un nivel de gravedad discreto.
- Cada vicio afecta exactamente una de las cuatro barras. Más de un vicio puede afectar la misma barra.
- Cada nivel de gravedad define una penalización porcentual a la capacidad efectiva de la barra asociada.
- Si una penalización reduce la capacidad por debajo del valor actual, el valor actual se ajusta inmediatamente al nuevo máximo.
- Si una penalización disminuye y la capacidad aumenta, el valor actual no se rellena automáticamente.
- R5 define el catálogo, los niveles, las asociaciones con barras, los porcentajes y la combinación de varias penalizaciones. Este contrato no fija valores de balance.

Los porcentajes de ejemplo discutidos durante el diseño no son valores aprobados ni deben incorporarse como balance definitivo.

## Lecturas públicas

Los consumidores consultan el estado a través de la instancia del trabajador correspondiente, sin acceder a su implementación interna.

| Método propuesto | Devuelve | Uso |
|---|---|---|
| `get_bar_value(bar_id: StringName) -> float` | Valor actual de la barra en la escala base `[0.0, 1.0]`. | Lectura de una barra de bienestar. |
| `get_bar_capacity(bar_id: StringName) -> float` | Capacidad efectiva actual de la barra en `[0.0, 1.0]`. | La capacidad base es `1.0`; las penalizaciones aprobadas por R5 pueden reducirla. |
| `get_attribute_value(attribute_id: StringName) -> float` | Valor normalizado del atributo en `[0.0, 1.0]`. | Lectura de uno de los cuatro atributos continuos. |
| `get_vice_severity(vice_id: StringName) -> int` | Nivel discreto de gravedad del vicio. | Los niveles válidos y su interpretación provienen del catálogo aprobado por R5. |

Los identificadores de barra y atributo son los de las tablas anteriores. Los identificadores y la enumeración del catálogo de vicios deben provenir de datos aprobados por R5; su mecanismo de entrega a los consumidores se debe cerrar antes de implementar el módulo.

## Notificaciones

El módulo emite una notificación común `value_changed` cuando cambia una barra, un atributo o la gravedad de un vicio. El aviso identifica la categoría y el elemento modificado; el tipo del nuevo valor depende de la categoría:

| Cambio | Categoría e identificador | Tipo del valor nuevo |
|---|---|---|
| Barra | Barra y su ID canónico. | `float` normalizado. |
| Atributo continuo | Atributo y su ID canónico. | `float` normalizado. |
| Gravedad de vicio | Vicio y su ID del catálogo R5. | Nivel discreto `int`. |

En un cambio de gravedad de vicio, se emite **un solo aviso**. Ese aviso incluye también el ID de la barra afectada, su valor actual final y su nueva capacidad efectiva. No se emite un aviso adicional por el ajuste de la barra. Esto permite que R1 entregue a R4, en un solo evento, los datos necesarios para actualizar la presentación.

La forma concreta de empaquetar estos campos en la señal queda sujeta a revisión técnica de R1 y R4. Su semántica y los datos que debe contener sí forman parte de este contrato.

## Invariantes y dependencias

1. Cada instancia representa a un solo trabajador; no existe estado global compartido entre trabajadores.
2. Cada lectura de barra mantiene la escala base `[0.0, 1.0]` y cumple `0.0 <= valor_actual <= capacidad_efectiva <= 1.0`.
3. Los cuatro atributos continuos se leen en `[0.0, 1.0]`; la gravedad de los vicios es discreta y no se normaliza como un atributo.
4. R2 es la única fuente de verdad. R4 presenta valores recibidos y no calcula reglas de dominio.
5. R1 realiza la composición y conecta las señales; Gameplay no accede a nodos internos de presentación.
6. Valores iniciales, tasas, catálogo de vicios y balance se consumen de datos aprobados por R5; no se codifican como valores oficiales en este contrato.
7. La capacidad efectiva debe estar disponible para R4. El contrato actual del HUD expone valores de barra, pero no capacidad; su presentación y la actualización coordinada de `presentation_hud.md` requieren revisión de R4.

## Ciclo de vida

1. R1 crea o recibe una instancia independiente por trabajador y conecta sus notificaciones.
2. R2 inicializa y modifica el estado usando datos aprobados por R5. El contrato no prescribe valores iniciales ni tasas.
3. Al cambiar una gravedad, R2 recalcula la capacidad afectada, ajusta el valor actual si excede el nuevo máximo y emite el único aviso acordado.
4. R1 libera las conexiones cuando se libera el trabajador. No se requiere un singleton ni un gestor global.

## Errores y decisiones pendientes

| Tema | Estado / responsable |
|---|---|
| Dirección semántica de `sleep` (más somnoliento o más descansado al aumentar el valor) | **Pendiente de R5**; coordinar con el supuesto explícito en `presentation_hud.md`. |
| Significado funcional detallado de `tunnel_focus` y `stamina` | **Pendiente de R5**. |
| Catálogo de vicios, IDs, niveles discretos, barras afectadas, porcentajes y regla de combinación | **Pendiente de datos aprobados por R5**. |
| Cómo se enumeran y entregan los IDs de vicios a los consumidores | **Pendiente de coordinación R1/R2/R5** antes de implementar. |
| Forma tipada concreta del payload de `value_changed` | **Pendiente de revisión técnica de R1 y R4**; no usar un `Dictionary` sin contrato. |
| Representación visual de la capacidad efectiva en el HUD | **Pendiente de R4** y de la actualización coordinada de su contrato. |
| Respuesta de los getters ante identificadores desconocidos | Definir antes de implementar; no debe modificar el estado autoritativo. |

## Criterios de aceptación

- [ ] Se pueden leer las cuatro barras normalizadas y sus capacidades efectivas.
- [ ] Se pueden leer los cuatro atributos continuos normalizados.
- [ ] Se puede leer el nivel discreto de cada vicio definido por datos aprobados.
- [ ] Una instancia de trabajador es independiente de las demás.
- [ ] `value_changed` identifica el valor cambiado y su nuevo valor.
- [ ] Un cambio de vicio notifica, en un único aviso, su nueva gravedad y el estado final de la barra afectada, incluida su capacidad efectiva.
- [ ] Las penalizaciones reducen la capacidad, no reescalan la lectura; bajar la capacidad ajusta el valor si queda por encima y restaurar capacidad no rellena la barra.
- [ ] Valores iniciales, tasas, gravedad y porcentajes se referencian a datos de R5; el contrato no inventa balance.
- [ ] La estructura pasa `python tools/validate_structure.py` y el proyecto se importa en Godot 4.7.2.
- [ ] El PR hacia `dev` recibe aprobación de R1, R4 y R5 y pasa CI.

## Revisión y aprobaciones

| Rol | Responsable | Responsabilidad | Estado |
|---|---|---|---|
| R1 — Integración | `@Cruz1122` | Consistencia técnica, composición y coordinación del payload. | **Pendiente** |
| R2 — Gameplay | `@joseDanielRestrepoOrozco` | Autoría del estado y sus lecturas públicas. | **Propuesto por el autor** |
| R4 — Presentación | `@GuzGuz0208` | Compatibilidad del HUD con valores y capacidad efectiva. | **Pendiente** |
| R5 — Diseño / QA | `@altamayo02` | Dirección semántica, catálogo, niveles y balance. | **Pendiente** |

Las aprobaciones se registran mediante revisión del PR; no se consideran otorgadas por la autoría de esta propuesta.

## Historial de cambios

| Fecha | Cambio | PR | Aprobación |
|---|---|---|---|
| 2026-11-17 | Propuesta inicial del contrato de estado, atributos, vicios y notificaciones. | Pendiente | Pendiente R1, R4 y R5 |
