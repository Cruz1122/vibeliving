# Kit de prueba formativa de usabilidad y jugabilidad (5 participantes)

- **Estado:** Propuesto (criterios y umbrales iniciales pendientes de firma de R5; los requisitos `QAS-006` y `REL-005` están confirmados en el GDD 1.1.0).
- **Propietario de área:** R5 — Diseño de juego, contenido y QA (`@altamayo02`).
- **Issue relacionada:** `#196` (`[R5-25]`) · **Desbloquea:** `#197` (`[R5-26]`, ejecución de sesiones e informe).
- **Requisitos cubiertos (GDD 1.1.0):** `QAS-001`, `QAS-002`, `QAS-003`, `QAS-004`, `QAS-005`, `QAS-006` y `REL-005` (con reglas anti-spoiler y advertencia de contenido alineadas con `REL-002`, `REL-004` y `REL-006`).
- **Alcance metodológico:** Prueba **formativa** con muestra de **5 personas** ajenas al equipo. Su objetivo es detectar problemas de comprensión, interacción, accesibilidad, ritmo y repetición; los umbrales fijados son metas de diseño y **no buscan generalización estadística**. No se reporta ningún resultado antes de ejecutar las sesiones (`#197`).

---

## 1. Guion de sesión (20–30 minutos)

Cada sesión es individual, presencial o por videollamada con pantalla compartida en un computador con teclado y ratón, y tiene una duración objetivo de **20 a 30 minutos**. Participan dos roles del equipo cuando sea posible: **facilitador** (conduce el guion e interactúa con el participante) y **observador** (toma tiempos, cuenta errores y registra observaciones). Si una sola persona conduce la sesión, utiliza la plantilla de la [Sección 5](#5-hoja-de-observación-plantilla-por-participante) con cronómetro visible.

### 1.1 Distribución sugerida de tiempos

| Bloque | Duración estimada | Contenido |
|---|---:|---|
| 1. Bienvenida, consentimiento y encuadre | 3 min | Presentación breve, aviso de contenido, consentimiento informado e instrucciones de *think-aloud* (sin spoilers). |
| 2. Partida nueva — exploración, primer encargo, timing, teléfono/compra/sueño y negociación (`T1`, `T2`, `T3`, `T4`, `T5`, `T7`) | 12–15 min | Juego guiado por tareas desde una partida limpia en etapa Freelancer. |
| 3. *Save* preparado (`QAS-002`) — supervisión de empleados y desenlace (`T6`, `T8`) | 4–6 min | Cambio controlado a una partida avanzada para observar a un empleado y presenciar el desenlace. |
| 4. Cuestionario post-sesión y preguntas abiertas | 4–5 min | Respuesta individual a las 6 afirmaciones (1–5) y conversación breve sobre los 6 ejes y contenido repetitivo. |
| 5. Cierre y confidencialidad del desenlace | 1–2 min | Agradecimiento, resolución de dudas finales y solicitud de no contar el final a futuros participantes. |
| **Total** | **24–30 min** | *Corte máximo: 30 minutos.* |

### 1.2 Preparación previa (10 minutos antes de cada sesión)

1. **Build verificada:** confirmar que corre la versión objetivo del juego sin mensajes de depuración visibles y con audio en español audible a volumen cómodo.
2. **Dos estados de partida listos (`QAS-002`):**
   - **Partida limpia (sin guardado previo):** lista en el menú principal para ejecutar `T1`–`T5` y `T7` en condiciones reales.
   - ***Save* preparado de prueba:** partida ubicada en etapa Startup/Enterprise con al menos un empleado en oficina (para `T6`) y un punto cercano al cierre del intervalo final de 14 días en Enterprise (para `T8`). **Regla:** este *save* se carga manualmente desde el entorno de prueba y nunca altera la partida normal ni expone atajos en la build de distribución.
3. **Periféricos y entorno:** teclado, ratón con botón derecho operativo, resolución nativa sin notificaciones del sistema operativo y cronómetro preparado.
4. **Material de registro:** una copia limpia de la [Hoja de observación](#5-hoja-de-observación-plantilla-por-participante) marcada con el código del participante (`P1` a `P5`) y una copia del [Cuestionario post-sesión](#3-cuestionario-post-sesión) lista para entregar al final.
5. **Control anti-spoiler:** verificar que no queden abiertos en pantalla documentos del GDD, capturas de Admiria, notas sobre los 14 días ni referencias a D2 como final (`REL-002`, `REL-004`).

### 1.3 Consentimiento informado breve (leer antes de iniciar)

> *«Gracias por participar en esta prueba de **VibeLiving**, una sátira en primera persona sobre emprender en tecnología y gestionar una empresa con herramientas de inteligencia artificial.*
>
> *Esta sesión dura entre **20 y 30 minutos**. Estamos evaluando el diseño y la claridad del juego, **nunca tus habilidades personales**: si algo confunde o falla, el problema es del juego y nos ayuda mucho detectarlo.*
>
> *Tu participación es totalmente voluntaria y puedes pausar o terminar en cualquier momento sin dar explicaciones. Anotaremos tiempos, errores y comentarios usando un código anónimo (`P1`–`P5`), sin publicar tu nombre. [Solo si aplica: también pedimos tu permiso explícito para grabar pantalla y audio de uso interno del equipo.]*
>
> *Como aviso previo, el juego contiene humor sarcástico y referencias ficticias al vapeo, el estrés laboral, la explotación y una infidelidad sin contenido sexual explícito; nada de esto pretende ser un consejo real (`REL-006`).*
>
> *¿Estás de acuerdo con participar bajo estas condiciones?»*

- [ ] Consentimiento verbal/escrito confirmado antes de pulsar **Nueva partida**.
- [ ] Autorización de grabación de pantalla/audio (opcional): `Sí` / `No` / `No aplica`.

### 1.4 Protocolo *think-aloud* y reglas anti-spoiler

**Instrucción al participante:**
> *«Mientras juegas, te pedimos que **pienses en voz alta**: cuéntanos qué estás buscando, qué crees que hará un botón, qué te llama la atención o qué te confunde. No hay respuestas correctas ni incorrectas. Yo te daré pequeñas metas una por una y procuraré no intervenir para ver cómo se explica el juego por sí solo.»*

**Escala de intervención del facilitador (respetar el orden):**
1. **Nivel 0 — Silencio activo:** dejar que el participante explore y lea por su cuenta.
2. **Nivel 1 — Estímulo neutro:** si calla por más de 20 segundos o duda, preguntar de forma neutra (*«¿qué estás pensando?»*, *«¿qué esperabas que pasara?»*) o releer el enunciado de la tarea sin añadir pistas.
3. **Nivel 2 — Pista dirigida:** solo si lleva más de 60 segundos atascado en un bloqueo de interfaz o navegación y corre riesgo de consumir el tiempo de la sesión; dar una pista mínima y registrarla como ayuda nivel 2.
4. **Nivel 3 — Intervención directa / salto:** si un bug o bloqueo impide avanzar, desbloquear o pasar a la siguiente tarea y registrarlo como ayuda nivel 3 / incidente técnico.

**Reglas estrictas sin spoilers del final:**
- **Prohibido mencionar** antes de `T8`: *Admiria*, el despido del CEO, la burbuja de la IA, el conteo oculto de 14 días o que *D2* reaparece como epílogo.
- Al cargar el *save* preparado para el bloque 3, usar una transición neutra:
  > *«Ahora vamos a cargar una partida más avanzada para que veas cómo se siente la empresa cuando ya tiene equipo y para cerrar el último bloque de la prueba.»*
- Durante `T8`, no adelantar la interpretación ni preguntar *«¿notaste la dependencia tecnológica?»* antes de que el participante responda el cuestionario y comparta su lectura espontánea.

### 1.5 Cierre de la sesión

1. Entregar primero el **cuestionario cuantitativo (ítems 1 a 6)** para evitar que la conversación sesgue los puntajes.
2. Realizar las **preguntas abiertas** de la [Sección 3.2](#32-preguntas-y-comentarios-abiertos-cobertura-de-los-6-ejes-y-repetición), tomando citas textuales cuando sea posible.
3. Agradecer la participación, responder dudas genuinas sobre el proyecto y pedir amablemente **no revelar el desenlace** a otras personas que puedan ser invitadas a la prueba.

---

## 2. Las 8 tareas de evaluación (`QAS-003` y `QAS-006`)

Las ocho tareas replican exactamente las dimensiones, indicadores y criterios iniciales del GDD (`Tabla 37`, `§5.1–§5.6`, `QAS-003`). En cada sesión se aplican en el orden de flujo natural (`T1 → T2 → T3 → T4 → T5 [y T7 en perfil P5] → cambio a save preparado → T6 → T8`).

### 2.1 Matriz resumen de las 8 tareas

| Código | Dimensión GDD | Tarea (resumen GDD) | Indicador observable | Criterio inicial de éxito (`QAS-003`) | Ejes `QAS-006` cubiertos |
|---|---|---|---|---|---|
| **T1** | Intrínseca | Completar el primer contrato/encargo | Termina el primer encargo de inicio a fin y distingue verbal o prácticamente **progreso** (avance) de **calidad** | **4 de 5** participantes terminan y distinguen progreso de calidad | Autonomía, Descubrimiento, Tensión |
| **T2** | Mecánica | Realizar 10 intentos de timing | Consistencia en el registro de pulsaciones y evaluación del indicador durante 10 intentos seguidos | **0 errores reproducibles de registro** en los 10 intentos | Tensión |
| **T3** | Interactiva | Usar el teléfono, comprar y dormir | Navega acceso rápido, abre/cierra el teléfono sin activar objetos del mundo, realiza una compra y duerme para cerrar/guardar el día | **4 de 5** participantes completan el flujo **sin ayuda adicional** (nivel 0–1) | Autonomía, Descubrimiento |
| **T4** | Artística | Explorar la calle y observar NPCs | Recorre la calle y reconoce por señalización y lectura espacial la función de los espacios clave (casa, D2, Ntronix, edificios Startup/Enterprise) y NPCs | **4 de 5** participantes identifican la función de los espacios clave | Descubrimiento, Humor |
| **T5** | Intrapersonal | Negociar, cobrar y reinvertir | Completa una negociación, recibe el pago y decide cómo reinvertir sus *lucas* (mejoras, consumibles/equipo o meta de ascenso) | **Mediana ≥ 4** (escala 1–5) en el deseo de continuar haciendo crecer la empresa (afirmación 4) | Crecimiento, Autonomía, Tensión |
| **T6** | Social simulada | Observar a un empleado al entrar y al salir | Entra y sale de la oficina/sala con empleados (en *save* preparado) y nota el cambio entre fingir trabajo y distraerse | **4 de 5** participantes comprenden el cambio de comportamiento sin explicación externa | Humor, Descubrimiento, Reflexión |
| **T7** | Accesibilidad | Negociar sin conocimientos técnicos | El participante sin formación en programación juega la primera reunión (*El Aserrador*) completando palabras por contexto | **La persona sin conocimientos técnicos (`P5`) supera la primera reunión** | Autonomía, Humor, Tensión |
| **T8** | Narrativa | Ver el desenlace tras una partida de prueba | Presencia el desenlace (en *save* preparado de Enterprise al cumplirse el cierre) y expresa su lectura del final | **El participante identifica la dependencia tecnológica y la fragilidad del esfuerzo** | Reflexión, Humor, Crecimiento |

### 2.2 Fichas operativas de cada tarea (enunciado para el participante)

#### `T1` — Intrínseca: Completar el primer contrato
- **Precondición:** Partida nueva tras la secuencia inicial en la casa Freelancer.
- **Enunciado para el participante:** *«Recibiste tu primer encargo. Intenta aceptarlo, trabajar en él y entregarlo hasta terminarlo. Mientras lo haces, cuéntame qué significa lo que ves en pantalla.»*
- **Qué observa el evaluador:** Si encuentra dónde iniciar/trabajar el encargo, si lo completa y si diferencia entre cuánto falta para terminarlo (**progreso**) y qué tan bien quedó (**calidad**). Si no lo verbaliza de forma espontánea, preguntar al entregar: *«¿Qué diferencia notaste entre avanzar el encargo y la calidad del resultado?»*.
- **Criterio inicial:** 4 de 5 participantes completan el encargo y distinguen progreso de calidad.

#### `T2` — Mecánica: Realizar 10 intentos de timing
- **Precondición:** Sesión activa del minijuego de *vibecoding* (puede integrarse durante `T1` o en una tanda inmediata de práctica).
- **Enunciado para el participante:** *«Haz 10 intentos seguidos en la barra de timing a tu ritmo normal y dime si en algún momento sientes que el juego no registró tu tecla o respondió tarde.»*
- **Qué observa el evaluador:** Registrar cada uno de los 10 intentos (`acierto`, `fallo del jugador`, `posible fallo de registro`). Si aparece un presunto fallo de registro, intentar reproducirlo inmediatamente para confirmar si es reproducible.
- **Criterio inicial:** 0 errores reproducibles de registro en los 10 intentos.

#### `T3` — Interactiva: Usar el teléfono, comprar y dormir
- **Precondición:** Participante con saldo suficiente o tras cobrar el primer encargo, en libre exploración.
- **Enunciado para el participante:** *«Ahora prueba tres acciones cotidianas: abre el teléfono y revisa sus aplicaciones, ve a comprar algo que te sirva para tu jornada y, cuando quieras terminar el día, vuelve a casa y duerme.»*
- **Qué observa el evaluador:** Uso del acceso rápido inferior, apertura y cierre del teléfono (verificando que no dispare interacciones del entorno y que devuelva el control de cámara), ejecución de compra (p. ej. D2, tienda del barrio o Ntronix) e interacción con la cama para dormir y guardar.
- **Criterio inicial:** 4 de 5 participantes completan las tres acciones sin ayuda adicional (solo nivel 0 o recordatorio neutro nivel 1).

#### `T4` — Artística: Explorar la calle y observar NPCs
- **Precondición:** Exploración a pie en la calle principal (puede solaparse con el recorrido hacia la compra de `T3`, dedicando 1–2 minutos explícitos a caminar y mirar).
- **Enunciado para el participante:** *«Date una vuelta breve por la calle, fíjate en los locales, los edificios y las personas que ves, y cuéntame para qué crees que sirve cada lugar.»*
- **Qué observa el evaluador:** Si la señalización, fachadas e identidad visual permiten reconocer los espacios clave (casa Freelancer, D2, Ntronix, edificio Startup, edificio Enterprise y límites de la calle) y qué percibe de los NPCs y el humor del entorno.
- **Criterio inicial:** 4 de 5 participantes identifican correctamente la función de los espacios clave.

#### `T5` — Intrapersonal: Negociar, cobrar y reinvertir
- **Precondición:** Reunión habilitada (*El Aserrador*) y contrato cobrable, o punto con *lucas* disponibles tras la entrega.
- **Enunciado para el participante:** *«Ahora tienes una reunión para negociar condiciones. Juégala, cobra tu trabajo y decide en qué invertir ese dinero o cómo usarías las ganancias para hacer crecer tu negocio.»*
- **Qué observa el evaluador:** Comprensión del bucle económico (negociar → cobrar → reinvertir en mejoras, equipo, consumibles o ahorro hacia Startup/Enterprise), reacciones ante la presión/tensión de la reunión y motivación expresada por continuar.
- **Criterio inicial:** Mediana ≥ 4 en el ítem 4 del cuestionario (*«Quise seguir haciendo crecer la empresa»*).

#### `T6` — Social simulada: Observar a un empleado al entrar y al salir
- **Precondición:** Cargar *save* preparado (`QAS-002`) en Startup o Enterprise con al menos un empleado asignado en oficina.
- **Enunciado para el participante:** *«En esta partida ya tienes equipo trabajando. Entra a la sala donde está tu empleado, quédate unos segundos observando, sal un momento y vuelve a entrar. Cuéntame qué notaste.»*
- **Qué observa el evaluador:** Si el participante nota por comportamiento visual —sin leer explicaciones del facilitador— que el empleado se distrae (mira el teléfono / postureo relajado) cuando el jefe no está y se sobresalta/finge trabajar al entrar el protagonista.
- **Criterio inicial:** 4 de 5 participantes comprenden el cambio de comportamiento.

#### `T7` — Accesibilidad: Negociar sin conocimientos técnicos
- **Precondición:** Participante con perfil **`P5` (persona que no programa)** entrando por primera vez a una negociación (*El Aserrador*), con las ayudas de tutorial propias del juego.
- **Enunciado para el participante:** *«Vas a entrar a tu primera reunión de negociación. No hace falta saber programar: lee las frases, guíate por el contexto y las pistas en pantalla, e intenta sacar adelante la reunión.»*
- **Qué observa el evaluador:** Si la jerga técnica bloquea o intimida al jugador no técnico, si entiende el tiempo límite y las casillas de letras, y si logra superar la primera reunión. *(En los perfiles `P1`–`P4` puede marcarse como `N/A — solo P5`, registrando igualmente si algún término resultó confuso durante `T5`.)*
- **Criterio inicial:** La persona sin conocimientos técnicos (`P5`) supera la primera reunión.

#### `T8` — Narrativa: Ver el desenlace tras una partida de prueba
- **Precondición:** Cargar *save* preparado (`QAS-002`) en etapa Enterprise, justo antes de disparar el cierre del intervalo final de 14 días, **sin haber anticipado ningún detalle del desenlace**.
- **Enunciado para el participante:** *«Vamos a avanzar al cierre de esta partida avanzada. Solo observa la secuencia final hasta los créditos y, cuando termine, cuéntame qué acaba de pasar y qué sensación te deja.»*
- **Qué observa el evaluador:** Reacción inmediata, comprensión del giro absurdo/satírico, conexión con los edificios/objetos/esfuerzo previo y mención espontánea (o en las preguntas abiertas) de dos conceptos clave: **(a) dependencia tecnológica** (no poder operar sin las herramientas de IA) y **(b) fragilidad del esfuerzo** (exposición ante un cambio brusco del mercado).
- **Criterio inicial:** El participante identifica la dependencia tecnológica y la fragilidad del esfuerzo.

### 2.3 Cobertura explícita de los 6 ejes de experiencia (`QAS-006`)

| Eje de experiencia (`QAS-006`) | Qué busca el GDD | Dónde se observa en tareas | Dónde se mide en el cuestionario |
|---|---|---|---|
| **1. Autonomía** | Sentir agencia sobre decisiones de trabajo, horarios, compras y ritmo sin tutela excesiva | `T1`, `T3`, `T5`, `T7` | Afirmaciones 1 y 2 + Pregunta abierta A1 |
| **2. Humor** | Sátira coherente en el mundo, el tono colombiano cotidiano y las situaciones corporativas | `T4`, `T6`, `T7`, `T8` | Afirmación 5 + Pregunta abierta A2 |
| **3. Crecimiento** | Satisfacción tangible al pasar de precariedad a oficina/empresa, reinvirtiendo para escalar | `T5`, `T8` (contraste previo al colapso) | Afirmación 4 + Pregunta abierta A3 |
| **4. Tensión** | Reto y presión comprensible en timing, plazos, barras de bienestar y negociaciones | `T1`, `T2`, `T5`, `T7` | Afirmaciones 2 y 3 + Pregunta abierta A4 |
| **5. Descubrimiento** | Curiosidad por explorar la calle, tiendas, apps del teléfono y comportamientos del mundo | `T1`, `T3`, `T4`, `T6` | Afirmaciones 1 y 5 + Pregunta abierta A5 |
| **6. Reflexión** | Lectura crítica —especialmente en el desenlace— sobre dependencia tecnológica y fragilidad del esfuerzo | `T6`, **`T8` (tarea narrativa)** | **Afirmación 6** + Pregunta abierta A6 |

---

## 3. Cuestionario post-sesión (`QAS-004`, `QAS-005` y `QAS-006`)

Aplicar **inmediatamente después de `T8`**, antes de conversar libremente sobre el diseño.

### 3.1 Afirmaciones en escala Likert de 1 a 5 (`QAS-004` — texto exacto del GDD)

> **Instrucción para el participante:** *«Indica qué tan de acuerdo estás con cada afirmación marcando un número del **1** al **5**, donde **1 = Totalmente en desacuerdo**, **2 = En desacuerdo**, **3 = Ni de acuerdo ni en desacuerdo**, **4 = De acuerdo** y **5 = Totalmente de acuerdo».***

| # | Afirmación (GDD 1.1.0 — `QAS-004`) | 1 | 2 | 3 | 4 | 5 |
|---|---|:-:|:-:|:-:|:-:|:-:|
| 1 | **«Entendí qué debía hacer»** | ☐ | ☐ | ☐ | ☐ | ☐ |
| 2 | **«Los controles respondieron como esperaba»** | ☐ | ☐ | ☐ | ☐ | ☐ |
| 3 | **«Comprendí las consecuencias de mis errores»** | ☐ | ☐ | ☐ | ☐ | ☐ |
| 4 | **«Quise seguir haciendo crecer la empresa»** | ☐ | ☐ | ☐ | ☐ | ☐ |
| 5 | **«El humor y el mundo fueron coherentes»** | ☐ | ☐ | ☐ | ☐ | ☐ |
| 6 | **«El desenlace me hizo pensar en la dependencia tecnológica»** | ☐ | ☐ | ☐ | ☐ | ☐ |

### 3.2 Preguntas y comentarios abiertos (cobertura de los 6 ejes y repetición)

> **Instrucción para el participante:** *«Responde con tus palabras, tan breve o extenso como quieras. Tus comentarios nos ayudan a mejorar el juego.»*

- **A1 · Autonomía:** *¿En qué momentos sentiste que tenías control claro de tus decisiones y en cuáles te sentiste perdido o sin saber qué hacer después?*
- **A2 · Humor:** *¿Qué situaciones, textos, objetos o comportamientos te sacaron una risa o se sintieron fieles al mundo del juego, y cuáles no te funcionaron?*
- **A3 · Crecimiento:** *¿Qué te motivó (o te faltó) para querer seguir ahorrando, reinvirtiendo y haciendo crecer la empresa?*
- **A4 · Tensión:** *¿Dónde sentiste más presión, reto o frustración (timing, reuniones, barras de bienestar, dinero o tiempo)? ¿Te pareció justa esa presión?*
- **A5 · Descubrimiento:** *¿Qué lugares, aplicaciones del teléfono o detalles de la calle y los personajes te dieron curiosidad explorar? ¿Alguno te resultó confuso?*
- **A6 · Reflexión (tarea narrativa `T8`):** *Con tus propias palabras, ¿qué mensaje o reflexión te dejó el final respecto a la empresa construida, el esfuerzo y el uso de la tecnología?*
- **A7 · Repetición y falta de variedad (`QAS-005`):** *¿Hubo encargos, frases, animaciones o actividades que se sintieron repetitivas o a las que les faltó variedad? ¿Cuáles?*
- **A8 · Comentario libre:** *Si pudieras cambiar o arreglar una sola cosa del juego hoy, ¿cuál sería?*

---

## 4. Plan de reclutamiento de los 5 perfiles (`QAS-001` y `REL-005`)

El público objetivo del GDD (`REL-005`) son **adultos jóvenes de 18 a 35 años** —en particular estudiantes y profesionales de tecnología, jugadores de PC y aficionados a simuladores de gestión— representados mediante **tres personas de diseño**:

1. **Valentina (22 años):** estudiante de ingeniería.
2. **Andrés (30 años):** desarrollador / profesional del sector tecnológico.
3. **Camila (25 años):** aficionada a juegos *tycoon* / gestión sin formación técnica.

### 4.1 Tabla de reclutamiento (5 cupos → cobertura de las 3 personas)

| Código | Cupo de reclutamiento (`QAS-001`) | Persona GDD cubierta (`REL-005`) | Criterios de selección | Foco clave en la prueba |
|---|---|---|---|---|
| **P1** | **Estudiante de tecnología #1** | **Valentina** (22, estudiante de ingeniería) | 18–25 años; estudiante de Ingeniería de Sistemas, Software o afín (preferiblemente semestres iniciales o intermedios); juega ocasionalmente en PC. | Claridad del onboarding (`T1`, `T3`), humor universitario/tech (`T4`, `T6`) y lectura del desenlace (`T8`). |
| **P2** | **Estudiante de tecnología #2** | **Valentina** (22, estudiante de ingeniería) | 19–26 años; estudiante de tecnología (preferiblemente semestres avanzados o experiencia con IA/prompts) con hábito de juego distinto a `P1`. | Contraste sobre repetición (`QAS-005`), timing (`T2`), sátira de herramientas de IA y motivación de crecimiento (`T5`, `T8`). |
| **P3** | **Profesional del sector** | **Andrés** (30, desarrollador) | 23–35 años; trabaja actualmente como desarrollador o profesional TI (o estudiante avanzado con experiencia laboral real en industria). | Credibilidad de la sátira laboral (Crews, LinkedOut, empleados que fingen en `T6`), presión de entregas (`T5`) y resonancia de la reflexión final (`T8`). |
| **P4** | **Jugador habitual de gestión / simulación** | **Camila** (25, aficionada a *tycoon*) | 18–35 años; juega habitualmente simuladores de gestión, negocio o *tycoon* en PC (p. ej. gestión de tienda, oficina o recursos). | Legibilidad del bucle económico (`T1`, `T5`), balance percibido de reinversión, fluidez interactiva (`T3`) y señales de repetición (`QAS-005`). |
| **P5** | **Persona que no programa** | **Camila** (25, sin formación técnica) | 18–35 años; sin estudios ni experiencia en programación ni desarrollo de software; manejo básico de teclado/ratón en PC. | **Accesibilidad en `T7`** (superar la primera reunión de *El Aserrador* sin saber programar), barreras de jerga en `T1`/`T3` y comprensión del desenlace (`T8`). |

### 4.2 Criterios de exclusión, invitación y respaldo

- **Exclusión obligatoria:** ninguna de las 5 personas puede pertenecer al equipo de desarrollo ni haber leído el GDD o visto el desenlace previamente.
- **Invitación sin spoilers:** describir el juego usando el enfoque comercial permitido (`REL-002`): *"un simulador satírico en primera persona donde empiezas como freelancer y buscas construir tu propia empresa tecnológica"*, **sin mencionar** Admiria, los 14 días ni D2 como final.
- **Lista de respaldo:** tener al menos **1 candidato suplente por tipo de persona** (en especial para `P5`, indispensable para validar `T7`) en caso de cancelación.
- **Trazabilidad para `#197`:** cada participante recibe un único código (`P1`–`P5`) que se mantiene constante en su hoja de observación, su cuestionario y el informe final.

---

## 5. Hoja de observación (plantilla por participante)

Duplicar esta sección una vez por cada participante (`P1` a `P5`). **Regla de registro (alineada con `#197`):** separar siempre la **observación objetiva** (acciones concretas y citas literales) de la **interpretación del equipo**.

### 5.1 Datos de la sesión

| Campo | Registro |
|---|---|
| **Código de participante** | `P_` (P1 / P2 / P3 / P4 / P5) |
| **Perfil de reclutamiento** | ☐ Est. tecnología #1 · ☐ Est. tecnología #2 · ☐ Profesional TI · ☐ Jugador gestión · ☐ No programa |
| **Persona GDD asociada** | ☐ Valentina · ☐ Andrés · ☐ Camila |
| **Fecha y hora (inicio – fin)** | `YYYY-MM-DD` · `__:__` – `__:__` (Duración total: `__ min`) |
| **Facilitador / Observador** | Facilitador: `________` · Observador: `________` |
| **Build / commit y equipo usado** | Build/commit: `________` · SO/hardware: `________` |
| **Consentimiento y grabación** | Consentimiento: ☐ Sí · Grabación autorizada: ☐ Sí ☐ No ☐ N/A |

### 5.2 Registro por tarea (`T1` a `T8`)

**Escala de nivel de ayuda:** `0` = Sin ayuda · `1` = Estímulo neutro / relectura · `2` = Pista dirigida · `3` = Intervención directa / salto.

| Código y tarea | Resultado (`Lograda` / `Con ayuda` / `No lograda` / `N/A`) | Tiempo (`mm:ss`) | Errores (conteo y descripción) | Nivel de ayuda (`0`–`3`) | Observación objetiva (qué hizo / dijo textualmente) | Notas cualitativas e interpretación preliminar |
|---|---|---:|---|---:|---|---|
| **T1 · Intrínseca** (primer contrato; progreso vs. calidad) | | `__:__` | `#__` — | | | *¿Distinguió progreso de calidad?* ☐ Sí ☐ No |
| **T2 · Mecánica** (10 intentos de timing) | | `__:__` | `#__` — *(reproducibles: `#__`)* | | *Intentos 1–10:* `[ _ _ _ _ _ _ _ _ _ _ ]` *(A=acierto, F=fallo jugador, R=fallo registro)* | |
| **T3 · Interactiva** (teléfono, comprar y dormir) | | `__:__` | `#__` — | | | *¿Completó sin ayuda extra (nivel ≤ 1)?* ☐ Sí ☐ No |
| **T4 · Artística** (calle, espacios clave y NPCs) | | `__:__` | `#__` — | | *Espacios identificados:* ☐ Casa ☐ D2 ☐ Ntronix ☐ Startup ☐ Enterprise | |
| **T5 · Intrapersonal** (negociar, cobrar y reinvertir) | | `__:__` | `#__` — | | | |
| **T6 · Social simulada** (empleado al entrar y salir — *save* preparado) | | `__:__` | `#__` — | | | *¿Comprendió el cambio sin explicación?* ☐ Sí ☐ No |
| **T7 · Accesibilidad** (negociar sin saber programar — **solo `P5`**) | | `__:__` | `#__` — | | | *¿Superó la primera reunión?* ☐ Sí ☐ No ☐ N/A |
| **T8 · Narrativa** (desenlace — *save* preparado) | | `__:__` | `#__` — | | | *¿Identificó dependencia tecnológica?* ☐ Sí ☐ No · *¿Fragilidad del esfuerzo?* ☐ Sí ☐ No |

### 5.3 Registro de los 6 puntajes del cuestionario (`QAS-004`)

| # | Afirmación | Puntaje (`1`–`5`) | Cita textual o aclaración del participante |
|---|---|---:|---|
| 1 | «Entendí qué debía hacer» | `_ / 5` | |
| 2 | «Los controles respondieron como esperaba» | `_ / 5` | |
| 3 | «Comprendí las consecuencias de mis errores» | `_ / 5` | |
| 4 | «Quise seguir haciendo crecer la empresa» | `_ / 5` | |
| 5 | «El humor y el mundo fueron coherentes» | `_ / 5` | |
| 6 | «El desenlace me hizo pensar en la dependencia tecnológica» | `_ / 5` | |

### 5.4 Síntesis cualitativa, ejes `QAS-006` y repetición (`QAS-005`)

- **Notas por eje (`QAS-006`):**
  - *Autonomía:* __________________________________________________________
  - *Humor:* ______________________________________________________________
  - *Crecimiento:* ________________________________________________________
  - *Tensión:* ____________________________________________________________
  - *Descubrimiento:* _____________________________________________________
  - *Reflexión (desenlace):* ______________________________________________
- **Contenido percibido como repetitivo o con falta de variedad (`QAS-005`):**
  - *Encargos:* ___________________________________________________________
  - *Frases / diálogos:* _________________________________________________
  - *Animaciones / reacciones:* ___________________________________________
  - *Actividades:* ________________________________________________________
- **Incidentes técnicos o problemas para abrir tarjeta en `#197`:**
  1. `[Severidad: Alta/Media/Baja]` — _____________________________________
  2. `[Severidad: Alta/Media/Baja]` — _____________________________________

---

## 6. Lista de ensayo previo (sesión piloto con el equipo en < 30 minutos)

Antes de invitar a `P1`–`P5`, ejecutar **una sesión de ensayo completa** con una persona del equipo (preferiblemente alguien que no haya redactado este guion) para validar tiempos, redacción y logística. **Los datos del ensayo nunca se incluyen en los resultados de las 5 personas (`#197`).**

### Checklist de verificación del ensayo (< 30 min)

- [ ] **Entorno y *saves* listos:** la build arranca sin errores y tanto la partida limpia como el *save* preparado (`QAS-002`) cargan en menos de 1 minuto sin exponer atajos en el flujo normal.
- [ ] **Tiempo total comprobado (< 30 min):** cronometrar de principio a fin (bienvenida + `T1`–`T8` + cuestionario + cierre) y confirmar que la sesión completa dura entre **20 y 30 minutos** (si excede 28 minutos, recortar transiciones o ajustar el punto exacto del *save* preparado).
- [ ] **Claridad de los 8 enunciados:** el participante piloto entiende qué se le pide en cada tarea (`T1`–`T8`) sin necesidad de explicar conceptos internos del código ni revelar el desenlace.
- [ ] **Control anti-spoiler validado:** ninguna instrucción verbal, transición al *save* preparado ni pregunta abierta adelanta Admiria, los 14 días ni D2 antes de `T8`.
- [ ] **Registro fluido en la hoja de observación:** el observador logra anotar resultado, `mm:ss`, conteo de errores (incluidos los 10 intentos de `T2`), nivel de ayuda (`0`–`3`) y citas textuales en tiempo real sin pausar la sesión.
- [ ] **Cuestionario sin ambigüedades:** las 6 afirmaciones en escala 1–5 (`QAS-004`) y las preguntas abiertas (`A1`–`A8`) se responden en 4–5 minutos y cubren explícitamente autonomía, humor, crecimiento, tensión, descubrimiento, reflexión y repetición.
- [ ] **Ajustes registrados y cerrados:** cualquier corrección de redacción, orden de transición o punto de guardado se aplica antes de agendar a `P1`–`P5`.
