# Contrato de módulo: gameplay_vitals

- Estado: **Propuesto**
- Responsable de implementación: **R2 (`@joseDanielRestrepoOrozco`) — `game/gameplay/`**
- Consumidores conocidos: **R1 (`@Cruz1122`) en composición; R4 (`@GuzGuz0208`) para presentar barras y atributos, siempre a través de R1**
- Aprobación técnica requerida: **R1 (`@Cruz1122`), R2 (`@joseDanielRestrepoOrozco`, dueño del estado de gameplay), R4 (`@GuzGuz0208`) y R5 (`@altamayo02`)**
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
| `get_vice_ids() -> Array[StringName]` | Identificadores de vicios registrados en la instancia desde el catálogo de R5 (o `[]` si no hay catálogo cargado). | Permite a R1 iterar los vicios configurados en una sincronización inicial sin acoplarse al almacenamiento interno. |

Los identificadores de barra y atributo son los de las tablas anteriores. Los identificadores y la enumeración del catálogo de vicios deben provenir de datos aprobados por R5 (`game/content/` mediante esquemas en `game/core/schemas/` según ADR-0002). ADR-0002 sigue en estado **Propuesto** y `game/core/schemas/` aún no existe en el repositorio; esta ubicación es provisional hasta que el ADR se acepte.

### Comportamiento ante identificadores desconocidos o entradas inválidas

Ningún getter modifica jamás el estado autoritativo:

| Método | Si el identificador no es reconocido |
|---|---|
| `get_bar_value(bar_id)` | Emite `push_warning(...)` y devuelve `0.0`. |
| `get_bar_capacity(bar_id)` | Emite `push_warning(...)` y devuelve `1.0` (capacidad base neutra). |
| `get_attribute_value(attribute_id)` | Emite `push_warning(...)` y devuelve `0.0`. |
| `get_vice_severity(vice_id)` | Emite `push_warning(...)` y devuelve `0` (sin gravedad activa). |

Si una mutación interna en R2 recibe un identificador desconocido o un `float` `is_nan()`, emite `push_warning(...)`, descarta el cambio, mantiene el estado previo intacto y **no emite** `value_changed`.

Si una mutación recibe un valor finito fuera de rango (por ejemplo, `< 0.0` o `> capacidad_efectiva`), la política (recortar o rechazar) es una **pregunta abierta para R2**. Valor por defecto recomendado: recortar a `[0.0, capacidad_efectiva]` (y por tanto dentro de `[0.0, 1.0]`) y emitir `push_warning(...)`; la emisión de `value_changed` sigue las reglas de emisión con el valor ya recortado.

## Notificaciones

El módulo emite una única señal nativa de Godot con parámetros tipados en su declaración (sin `Dictionary` sin contrato ni clases envoltorio adicionales). Los tipos de la declaración sirven como documentación y ayuda del editor; **Godot 4.7.2 no los impone en tiempo de ejecución** al llamar a `emit()` (verificado localmente: `emit()` entrega argumentos de otros tipos sin error). R2 es responsable de emitir los tipos declarados:

```gdscript
signal value_changed(
	category: StringName,
	id: StringName,
	new_value: float,
	affected_bar_id: StringName,
	affected_bar_value: float,
	affected_bar_capacity: float
)
```

### Categorías válidas y semántica por campo

Las tres categorías canónicas de `category` son `&"bar"`, `&"attribute"` y `&"vice"`. Todos los parámetros se declaran con tipo primitivo en GDScript; cuando los campos de barra afectada no aplican (`category == &"attribute"`), se envían valores centinela explícitos:

| `category` | `id` | `new_value` | `affected_bar_id` | `affected_bar_value` | `affected_bar_capacity` |
|---|---|---|---|---|---|
| `&"bar"` | ID canónico de barra (`&"dopamine"`, `&"sleep"`, `&"stress"`, `&"rumination"`). | Nuevo valor actual de la barra en `[0.0, affected_bar_capacity]`. | Igual a `id` (la misma barra modificada). | Igual a `new_value` (valor actual final en `[0.0, affected_bar_capacity]`). | Capacidad efectiva vigente de `id` en `[0.0, 1.0]`. |
| `&"attribute"` | ID canónico de atributo (`&"vibecoding"`, `&"sawing"`, `&"tunnel_focus"`, `&"stamina"`). | Nuevo valor normalizado del atributo en `[0.0, 1.0]`. | `&""` (centinela vacío: ningún cambio de barra asociado). | `-1.0` (centinela inactivo: ignorar). | `-1.0` (centinela inactivo: ignorar). |
| `&"vice"` | ID del vicio en el catálogo aprobado por R5. | Nuevo nivel discreto de gravedad convertido exactamente a `float(severity)` (el consumidor recupera el entero con `int(round(new_value))`). | ID canónico de la barra asociada al vicio (`&"dopamine"`, `&"sleep"`, `&"stress"` o `&"rumination"`). | Valor actual final de `affected_bar_id` en `[0.0, affected_bar_capacity]` tras aplicar el posible recorte por capacidad. | Nueva capacidad efectiva de `affected_bar_id` en `[0.0, 1.0]` tras recalcular las penalizaciones. |

### Reglas de emisión atómica

1. **Un solo aviso por cambio de vicio:** En un cambio de gravedad de vicio (`category == &"vice"`), R2 recalcula primero la capacidad efectiva de `affected_bar_id`, recorta el valor actual de esa barra si supera la nueva capacidad (`valor_actual = min(valor_actual, nueva_capacidad)`), o lo conserva sin rellenar si la capacidad sube, y a continuación emite **un único** `value_changed(&"vice", ...)`. **No** se emite un `value_changed(&"bar", ...)` adicional por ese recorte.
2. **Supresión de no-op:** Si una operación no modifica el valor efectivo (ni la gravedad ni la capacidad/valor resultante), no se emite `value_changed`. Los `float` se comparan con `is_equal_approx(anterior, nuevo)` (tolerancia relativa por defecto de Godot); la gravedad de vicio se compara como `int` exacto.
3. **Entrega en un solo evento a R1/R4:** Tanto en `category == &"bar"` como en `category == &"vice"`, `affected_bar_id` contiene el ID de la barra cuyo estado final (`affected_bar_value`, `affected_bar_capacity`) debe reflejarse en la presentación. Cuando `affected_bar_id == &""` (`category == &"attribute"`), el HUD de barras ignora el evento.
4. **Emisión síncrona tras actualizar el estado:** `value_changed` se emite de forma síncrona (`emit()` directo, sin `call_deferred`) y solo después de que el estado autoritativo esté completamente actualizado; dentro del manejador, los getters ya devuelven los valores nuevos.
5. **Reentrada (propuesto, pendiente R2):** Un listener **no debe** mutar el estado del mismo trabajador de forma síncrona dentro del manejador de `value_changed`. Si necesita reaccionar con una mutación, la difiere (`call_deferred(...)`). R2 puede detectar la reentrada con una bandera de emisión en curso; en ese caso emite `push_warning(...)` y descarta la mutación sin emitir.

## Coordinación con consumidores (R1 `AppRoot` y R4 `HUD`)

> **Estado actual verificado en el repositorio (sin afirmar soporte que aún no existe):**
> - En el PR `#78` (`game/app/app_root.gd`), `AppRoot.bind_vitals_to_hud(vitals_source, hud_target)` solo reconoce los getters `get_bar_value` / `get_vital`, solo acepta las señales de 2 argumentos `bar_changed(bar_id, new_value)` o `vital_changed(bar_id, new_value)`, e invoca únicamente `hud_target.set_bar_value(bar_id, clamped)`. Un proveedor que solo exponga `value_changed` falla hoy la validación de enlace en `#78`.
> - En `docs/contracts/presentation_hud.md` (`#82` / `#92`) y el PR `#84` (`game/presentation/hud/`), el HUD solo expone `set_bar_value(bar_id: StringName, value: float) -> void` y `get_bar_value(bar_id: StringName) -> float`; aún no tiene método para recibir la capacidad efectiva.

### 1. Adaptación en R1 (`game/app/app_root.gd`)

R1 es dueño de adaptar `value_changed` dentro de `AppRoot.bind_vitals_to_hud(vitals_source, hud_target)` (sin que R2 ni R4 importen código ajeno):

1. **Resolución de señal y compatibilidad transitoria:**
   - `_resolve_vitals_signal(vitals_source)` prioriza `value_changed` (`&"value_changed"`) como señal canónica de `#35`, manteniendo soporte de respaldo para `bar_changed` / `vital_changed` mientras existan dobles de prueba o stubs locales (`BarStateStub`).
2. **Sincronización inicial (snapshot completo de las 4 barras):**
   - Por cada `bar_id` en `[&"dopamine", &"sleep", &"stress", &"rumination"]`:
     - Si `vitals_source.has_method(&"get_bar_capacity")` y `hud_target.has_method(&"set_bar_capacity")`, R1 lee `cap = clampf(float(vitals_source.call(&"get_bar_capacity", bar_id)), 0.0, 1.0)` y llama primero a `hud_target.set_bar_capacity(bar_id, cap)`.
     - R1 lee `val = clampf(float(vitals_source.call(read_method, bar_id)), 0.0, cap)` y llama a `hud_target.set_bar_value(bar_id, val)`.
3. **Manejador reactivo `_on_vitals_value_changed`:**
   - Conectado cuando la señal resuelta es `value_changed(category, id, new_value, affected_bar_id, affected_bar_value, affected_bar_capacity)`:
     - Si `affected_bar_id == &""` (por ejemplo, `category == &"attribute"`), `AppRoot` no actualiza el HUD de cuatro barras (y puede reenviar el atributo a futuros consumidores de UI cuando corresponda).
     - Si `affected_bar_id in CANONICAL_BARS` (`category == &"bar"` o `category == &"vice"`):
       - Calcula `cap = clampf(affected_bar_capacity, 0.0, 1.0)` y, si `hud_target.has_method(&"set_bar_capacity")`, invoca `hud_target.set_bar_capacity(affected_bar_id, cap)`.
       - Calcula `val = clampf(affected_bar_value, 0.0, cap)` e invoca `hud_target.set_bar_value(affected_bar_id, val)`.

### 2. Extensión requerida en R4 (`docs/contracts/presentation_hud.md` y `game/presentation/hud/`)

Para presentar la capacidad efectiva sin calcular reglas de dominio en UI, se propone que R4 incorpore en `presentation_hud.md` (y su implementación en `game/presentation/hud/`):

| Método propuesto en HUD (R4) | Llamador | Comportamiento requerido |
|---|---|---|
| `set_bar_capacity(bar_id: StringName, capacity: float) -> void` | R1 (`AppRoot`), playgrounds/tests de R4 | Fija la capacidad efectiva visual de `bar_id` en la escala base `[0.0, 1.0]` (recortada a `[0.0, 1.0]`; `is_nan(capacity)` emite `push_warning` y se ignora; `bar_id` desconocido emite `push_warning` y se ignora). Toda barra inicia con capacidad `1.0`. |
| `get_bar_capacity(bar_id: StringName) -> float` | Tests, diagnósticos de R1 | Devuelve la última capacidad efectiva aceptada para `bar_id` Para un `bar_id` desconocido emite `push_warning(...)` y devuelve `1.0` (capacidad completa). **Propuesto; pendiente de R4.** |

Mientras `hud_target` no implemente `set_bar_capacity`, `AppRoot` verifica `hud_target.has_method(&"set_bar_capacity")` antes de invocarlo y sigue entregando `set_bar_value(affected_bar_id, val)` en la escala base `[0.0, 1.0]`, preservando compatibilidad hacia atrás con `#78` y `#84`.

## Invariantes y dependencias

1. Cada instancia representa a un solo trabajador; no existe estado global compartido entre trabajadores.
2. Cada lectura de barra mantiene la escala base `[0.0, 1.0]` y cumple `0.0 <= valor_actual <= capacidad_efectiva <= 1.0`.
3. Los cuatro atributos continuos se leen en `[0.0, 1.0]`; la gravedad de los vicios es discreta y no se normaliza como un atributo.
4. R2 es la única fuente de verdad. R4 presenta valores recibidos y no calcula reglas de dominio.
5. R1 realiza la composición y conecta las señales; Gameplay no accede a nodos internos de presentación.
6. Valores iniciales, tasas, catálogo de vicios y balance se consumen de datos aprobados por R5; no se codifican como valores oficiales en este contrato.
7. La capacidad efectiva se entrega a R4 mediante `set_bar_capacity(bar_id, capacity)` a través de R1, manteniendo la escala base `[0.0, 1.0]` sin reescalar el valor leído. La representación visual concreta y la actualización de `presentation_hud.md` requieren aprobación de R4.

## Ciclo de vida

1. **Creación e aislamiento por trabajador:** R1 (o el sistema de dominio en R2 bajo composición de R1) instancia un proveedor de estado independiente por trabajador. Si un trabajador es un `Node` y se instancia fuera del árbol o antes de `_ready`, los getters devuelven su estado inicial válido sin fallar.
2. **Inicialización desde datos de R5:** R2 inicializa barras, capacidades (`1.0` salvo penalización inicial configurada), atributos y vicios a partir de recursos aprobados por R5. El contrato no prescribe valores iniciales ni tasas.
3. **Sincronización inicial en R1:** Al enlazar un trabajador con el HUD (`bind_vitals_to_hud`), R1 lee `get_bar_capacity(bar_id)` y `get_bar_value(bar_id)` para las cuatro barras canónicas, empuja ambos valores al HUD y conecta `value_changed`.
4. **Actualización atómica en ejecución:** Al cambiar una barra, un atributo o la gravedad de un vicio, R2 actualiza su estado interno garantizando `0.0 <= valor_actual <= capacidad_efectiva <= 1.0` y emite de forma síncrona, después de actualizar el estado, una sola señal `value_changed` con los 6 argumentos declarados (ver reglas 4 y 5 de emisión).
5. **Liberación y desconexión:** Cuando se cambia de trabajador observado, se llama a `unbind_vitals_from_hud()` o se libera el nodo del trabajador/HUD (`_exit_tree`), R1 desconecta `value_changed` verificando `is_instance_valid(...)` para no dejar señales huérfanas ni estado global.

## Errores y decisiones pendientes

| Tema | Estado / responsable |
|---|---|
| Dirección semántica de `sleep` (más somnoliento o más descansado al aumentar el valor) | **Pendiente de R5**; coordinar con el supuesto explícito en `presentation_hud.md`. |
| Significado funcional detallado de `tunnel_focus` y `stamina` | **Pendiente de R5**. |
| Catálogo de vicios, IDs, niveles discretos, barras afectadas, porcentajes y regla de combinación | **Pendiente de datos aprobados por R5**. |
| Cómo se enumeran y entregan los IDs de vicios a los consumidores | **Propuesto (`get_vice_ids() -> Array[StringName]` alimentado por datos de R5)**; pendiente de aprobación R1/R2/R5. |
| Forma tipada concreta del payload de `value_changed` | **Propuesta en este documento (señal de 6 parámetros primitivos tipados + adaptación en `AppRoot`)**; pendiente de revisión técnica de R2 y R4. |
| Recepción y representación visual de la capacidad efectiva en el HUD (`set_bar_capacity`) | **Propuesta la firma de coordinación R1→R4**; pendiente de aprobación de R4 y actualización de `presentation_hud.md`. |
| Respuesta de los getters ante identificadores desconocidos | **Propuesto (`push_warning` sin mutar estado; `0.0` en barras/atributos, `1.0` en capacidad, `0` en vicios)**; pendiente de aprobación de R2. |

## Ejemplo de aceptación del consumidor (sincronización inicial y reducción por vicio)

> **Nota:** Todos los valores de este escenario son **marcadores simbólicos** (`<...>`) para verificar el flujo de integración R2 → R1 → R4. No hay números ni identificadores de vicio de balance: los valores reales provienen de datos aprobados por R5.

1. **Snapshot inicial al enlazar (`bind_vitals_to_hud`):**
   - Estado inicial en la instancia del trabajador (R2), para cada `bar_id` canónico: `value = <value_inicial>`, `capacity = <capacity_inicial>` (normalmente `1.0`, la capacidad base).
   - Al ejecutar `AppRoot.bind_vitals_to_hud(vitals, hud)`:
     - `AppRoot` invoca en `hud` (si expone `set_bar_capacity`) `set_bar_capacity(bar_id, <capacity_inicial>)` y luego `set_bar_value(bar_id, <value_inicial>)` para las 4 barras canónicas.
     - El HUD refleja `get_bar_capacity(&"dopamine") == <capacity_inicial>` y `get_bar_value(&"dopamine") == <value_inicial>` sin haberse emitido ninguna señal `value_changed`.
2. **Reducción de capacidad por vicio con recorte atómico (un solo evento):**
   - Un vicio `<vice_id>` asociado a `&"dopamine"` sube a la gravedad `<severity_alta>`, lo que reduce la capacidad efectiva de `&"dopamine"` a `<capacity_reducida>`, con `<capacity_reducida> < <value_inicial>`.
   - Como el valor actual excede la nueva capacidad, R2 lo recorta inmediatamente a `<capacity_reducida>`.
   - R2 emite **una única señal**:
     `value_changed.emit(&"vice", <vice_id>, float(<severity_alta>), &"dopamine", <capacity_reducida>, <capacity_reducida>)`
     *(No se emite ninguna señal adicional con `category == &"bar"`).*
   - `AppRoot` recibe la señal y actualiza `hud`:
     - `hud.set_bar_capacity(&"dopamine", <capacity_reducida>)` (cuando `hud` implementa el método)
     - `hud.set_bar_value(&"dopamine", <capacity_reducida>)`
   - Resultado verificable en el consumidor: `hud.get_bar_capacity(&"dopamine") == <capacity_reducida>`, `hud.get_bar_value(&"dopamine") == <capacity_reducida>`, y exactamente **1** notificación procesada.
3. **Recuperación de capacidad sin relleno automático:**
   - Si `<vice_id>` baja a la gravedad `<severity_baja>` y la capacidad efectiva de `&"dopamine"` sube a `<capacity_recuperada>` (`> <capacity_reducida>`), el valor actual permanece en `<capacity_reducida>` (no se rellena).
   - R2 emite **una única señal**:
     `value_changed.emit(&"vice", <vice_id>, float(<severity_baja>), &"dopamine", <capacity_reducida>, <capacity_recuperada>)`
   - `AppRoot` entrega `set_bar_capacity(&"dopamine", <capacity_recuperada>)` y `set_bar_value(&"dopamine", <capacity_reducida>)`.

## Preguntas abiertas

| # | Pregunta | Responsable | Propuesta por defecto |
|---|---|---|---|
| 1 | Gravedad de vicio enviada como `float` en `value_changed` frente a una señal separada `vice_changed(vice_id: StringName, severity: int, ...)`. | R2 | `float(severity)` en la señal única. |
| 2 | Vicio desconocido en `get_vice_severity`: devolver `0`. | R2 | `0` + `push_warning`. |
| 3 | Mutación con valor finito fuera de rango: recortar o rechazar. | R2 | Recortar a `[0.0, capacidad_efectiva]` + `push_warning`. |
| 4 | Aceptación de `set_bar_capacity` / `get_bar_capacity` en el HUD (incluido el retorno ante ID desconocido) y representación visual de la capacidad reducida. | R4 | `1.0` + `push_warning` para ID desconocido; visual a definir por R4. |
| 5 | Dirección semántica de `sleep`, catálogo de vicios y regla de combinación de penalizaciones sobre una misma barra. | R5 | Sin propuesta; bloquea datos de balance. |

## Criterios de aceptación

- [ ] Se pueden leer las cuatro barras normalizadas y sus capacidades efectivas.
- [ ] Se pueden leer los cuatro atributos continuos normalizados.
- [ ] Se puede leer el nivel discreto de cada vicio definido por datos aprobados y enumerar los IDs configurados mediante `get_vice_ids()`.
- [ ] Una instancia de trabajador es independiente de las demás.
- [ ] `value_changed(category, id, new_value, affected_bar_id, affected_bar_value, affected_bar_capacity)` identifica con parámetros de tipo declarado la categoría (`&"bar"`, `&"attribute"`, `&"vice"`), el elemento cambiado y su nuevo valor sin usar `Dictionary`.
- [ ] Un cambio de vicio notifica, en un único aviso (`category == &"vice"`), su nueva gravedad y el estado final de la barra afectada (`affected_bar_id`, `affected_bar_value`, `affected_bar_capacity`), sin emitir un aviso de barra separado.
- [ ] Las penalizaciones reducen la capacidad, no reescalan la lectura; bajar la capacidad ajusta el valor si queda por encima y restaurar capacidad no rellena la barra.
- [ ] Los getters e intentos de cambio ante identificadores desconocidos o `NaN` emiten `push_warning`, devuelven valores seguros por defecto y no alteran el estado autoritativo.
- [ ] Valores iniciales, tasas, gravedad y porcentajes se referencian a datos de R5; el contrato no inventa balance.
- [ ] La estructura pasa `python tools/validate_structure.py` y el proyecto se importa en Godot 4.7.2.
- [ ] El PR hacia `dev` recibe aprobación de R1, R2, R4 y R5 y pasa CI.

## Revisión y aprobaciones

| Rol | Responsable | Responsabilidad | Estado |
|---|---|---|---|
| R1 — Integración | `@Cruz1122` | Consistencia técnica, composición y propuesta de coordinación del payload (`value_changed` → `AppRoot` → `HUD`). | **Propuesto por R1 (en revisión cruzada)** |
| R2 — Gameplay | `@joseDanielRestrepoOrozco` | Autoría del contrato base (`#96`), dueño del estado y sus lecturas/señales públicas. | **Propuesto por el autor en `#96`; pendiente de revisar ajuste de señal** |
| R4 — Presentación | `@GuzGuz0208` | Compatibilidad del HUD con valores y recepción de capacidad efectiva (`set_bar_capacity`). | **Pendiente** |
| R5 — Diseño / QA | `@altamayo02` | Dirección semántica (`sleep`), catálogo de vicios, niveles y balance. | **Pendiente** |

Las aprobaciones se registran mediante revisión del PR; no se consideran otorgadas por la autoría de esta propuesta.

## Historial de cambios

| Fecha | Cambio | PR | Aprobación |
|---|---|---|---|
| 2026-11-17 | Propuesta inicial del contrato de estado, atributos, vicios y notificaciones. | #96 | Pendiente R1, R4 y R5 |
| 2026-11-17 | Propuesta de R1 para cerrar la firma tipada de `value_changed`, semántica de campos ausentes, respuesta a IDs desconocidos, adaptación en `AppRoot.bind_vitals_to_hud`, entrega de capacidad efectiva a R4 y caso de aceptación del consumidor. | #97 (seguimiento a #96) | Pendiente R2, R4 y R5 |
