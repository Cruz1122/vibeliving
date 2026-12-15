# Sprint 03 · Review final y acta de entrega (#143)

> Acta de R4 (`@GuzGuz0208`, SM), cerrada el 5 de diciembre de 2026. La revisa el equipo en esta PR y cada rol la firma en la sección 10.

**Sprint:** 2026-11-30 a 2026-12-04 (entrega el viernes 4 de diciembre). **POs:** R5 (`@altamayo02` y `@Cruz1122`) y R3 (`@juanDiegoR63`). **SM:** R4 (`@GuzGuz0208`).
**Foto tomada sobre:** `origin/dev` en `4220482` (merge de la PR #249, 3/12 10:51). Se actualizó con el tablero 6 y las PR abiertas al 5/12.

## Cómo leer este acta

| Etiqueta | Significa |
|---|---|
| **Verificado** | Está fusionado en `dev` **y** lo comprueba una prueba, un validador o un video revisado por el equipo. |
| **Solo diseñado / pendiente** | Stub, valor provisional, rama sin PR o algo que espera a otro rol. Existe, pero no cuenta como hecho en el juego. |

Las pruebas citadas pasan en `dev` (corrida de `tools/validate_godot.py` del 3/12 sobre `4220482`: 60 escenas y 70 pruebas, 0 fallos). Prueban cada pantalla sola, con stubs; no prueban el juego completo.

Importante: el issue pide que cada función verificada cite su prueba del informe de aceptación de **#149 (R5, T01 a T11)**. Ese informe aún no existe (#149 abierto), así que la columna «Evidencia» cita las pruebas automáticas y los videos de R4. Cuando R5 publique #149, se cambia esta evidencia por la prueba de ese informe.

## 1. Sprint Goal y resultado

**Sprint Goal (BACKLOG_R4, sprint 3):** vertical slice de interfaz: minijuego de aserrar integrado por contrato, retroalimentación sonora y visual, y recorrido demostrable del bucle de nivel en el Review.

**Resultado: cumplido en parte.**
- Sí: todas las pantallas de R4 del vertical slice están en `dev` con pruebas (HUD, celular y sus apps, computador, tienda, menús, Aserrador, cinemáticas de intro y final, audio y tutorial).
- Sí: según la PR #249 (R1), el juego arranca desde `main.tscn` y conecta HUD, celular, computador, tienda, audio, tutorial, intro y final.
- No: El Aserrador **no está conectado al juego** (ninguna escena de `game/app/` lo instancia; la #249 lo deja pendiente). Solo se juega en su playground.
- No: el cuento (#184, PR #251) y el diseño refinado (#178, PR #254 y #262) siguen en revisión. La demo desde el ejecutable depende de #114 (R1, abierto).

## 2. Tarjetas de R4

Tablero 6, etiqueta `role:R4-ui`, al 5/12: **43 tarjetas: 36 Hecho, 2 En revisión (#178 y #184), 3 Bloqueado (#137, #176 y #190), 1 En revisión más (#143, este acta) y #133 cerrada sin hacer.**

### 2.1 Sprints 1 y 2 (cerradas en noviembre)

| Tarjeta | Qué | Estado | PR | Prueba en `dev` |
|---|---|---|---|---|
| #6 | Onboarding y guía de trabajo | Hecho | 80 | — |
| #7 | Estándares de UI y estructura | Hecho | 81 | validador de estructura |
| #8 | Tema visual | Hecho | 83 (+247) | `test_vibeliving_theme`, `test_theme_contrast` |
| #9 | Contrato del HUD | Hecho | 82 | — (contrato «propuesto») |
| #10 | HUD de cuatro barras | Hecho | 84, 92 | `test_hud` |
| #12 | Contratos de celular y computador | Hecho | 85 | — (contratos «propuestos») |
| #13 | Celular: carcasa y navegación | Hecho | 87 | `test_phone` |
| #14 | Crews y Chateo | Hecho | 93, 106 | `test_chat_apps` |
| #15 | LinkedOut | Hecho | 91 | `test_linkedout_app` |
| #16 | ScrollTok y Stopify | Hecho | 94 | `test_scrolltok_stopify` |
| #19 | Menús de título, pausa y opciones | Hecho | 86 | `test_menus` |
| #20 | Contrato de pantallas diegéticas | Hecho | 89 | — (contrato «propuesto») |

### 2.2 Sprint 3 (esta semana)

Las PR 222-248 se fusionaron el 3/12 a las 10:51 dentro de la PR de integración #249 (R1). Las PR apiladas (228-233, 239, 240, 242-246) quedaron cerradas sin fusionar, pero su contenido está en `dev` (comprobado con `git merge-base` sobre sus últimos commits). Videos: `C:/Users/danna/Videos/VibeLiving/` (grabados el 2/12 desde las ramas de R4, no desde `dev`).

| Tarjeta | Qué | Estado | PR | Prueba en `dev` | Video |
|---|---|---|---|---|---|
| #23 | Contrato del Aserrador | Hecho | 90 | — (contrato «propuesto») | — |
| #24 | Aserrador: núcleo | Hecho | 95 (107 duplicada) | `test_sawing_minigame`, `test_sawing_strip` | aserrador, franja |
| #25 | Sonido del aserrado | Hecho | 238 | `test_audio_sfx` | audio |
| #134 | Vibecoding con Enter | Hecho | 224 | `test_computer_screen` | vibecoding |
| #135 | Vista de contratos | Hecho | 223 | `test_contracts_view` | contratos |
| #136 | HUD: saldo, hora y acceso rápido | Hecho | 222 | `test_hud_status`, `test_hud_quick_preview` | hud |
| #137 | Tienda D2 y Ntronix | **Bloqueado** por R1 #112 (código en `dev`; catálogo en revisión, #252) | 225, 252 | `test_shop`, `test_sell_panel`, `test_shop_playground` | tienda |
| #138 | Vista de equipo | Hecho | 231 | `test_team_view` | equipo |
| #139 | Secuencia final | Hecho | 227 | `test_ending_sequence` | final |
| #140 | Aserrador: tiempos del GDD | Hecho | 228 | `test_sawing_minigame` | aserrador |
| #141 | Cuatro dashboards | Hecho | 230 | `test_computer_screen` | dashboards |
| #142 | Ayudas del día 1 | Hecho | 241 | `test_tutorial_help`, `test_tutorial_flow` | tutorial |
| #176 | Celular contra el catálogo (Mensajes) | **Bloqueado** por R5 #144 (código en `dev`) | 233 | `test_messages_app` | mensajes |
| #177 | Opciones y aviso al salir | Hecho | 226 | `test_options_pause` | menus |
| #179 | Efectos por bienestar | Hecho | 222 | `test_hud_effects` | hud |
| #180 | Pantalla del Aserrador | Hecho | 229 | `test_sawing_meeting_backdrop`, `test_sawing_meeting_models` | aserrador |
| #181 | Ayudas: LinkedOut, Crews, barras, dormir | Hecho | 242 | `test_tutorial_help` | tutorial |
| #182 | Ayudas: reunión, Startup, Enterprise | Hecho | 243 | `test_tutorial_help` | tutorial |
| #183 | Cinemática de intro | Hecho | 244 | `test_intro_cinematic` | intro |
| #184 | Cinemática del cuento | **En revisión** | 251 | `test_aserrador_cinematic` (en la PR) | cuento |
| #185 | Sonidos de interfaz | Hecho | 238 | `test_audio_sfx`, `test_audio_assets` | audio |
| #186 | Ambiente y música | Hecho | 239 | `test_audio_ambience_music` | audio |
| #187 | Voces con subtítulos | Hecho | 240 | `test_audio_voices` | audio |
| #188 | ScrollTok y WasteStation | Hecho | 246 | `test_scrolltok_clips`, `test_waste_station` | ocio |
| #189 | Empleado, alcance y sucesos | Hecho | 245 | `test_hud_events`, `test_scope_delivery` | sucesos, alcance |
| #190 | Portada y promoción | **Bloqueado** por R1 #114 y R3 (empleados 3D); la portada está | 248 | — | — |
| #203 | Políticas y dailies | Hecho | 232 | `test_policies_meetings` | politicas |
| #208 | Continuar y guardado dañado | Hecho | 226 | `test_title_save` | menus |
| #133 | [SM] Acuerdo de revisión en 12 h | Cerrada sin hacer el 5/12 (no se publicó; venció el 4/12) | — | — | — |
| #143 | [SM] Este acta | **En revisión** | esta PR | — | — |
| #178 | Revisión de estilo y diseño refinado | **En revisión** | 254, 262 | `test_one_style`, `test_ui_tokens`, `test_tutorial_on_screen` | diseno |

Nota: la prueba de cada tarjeta se asignó por el nombre del archivo de prueba; la cobertura exacta de cada criterio la confirma el informe de aceptación #149.

## 3. Verificado vs. solo diseñado

### 3.1 Verificado (en `dev` + prueba o video)

- **HUD:** cuatro barras, saldo, hora, aviso de las 04:00, acceso rápido, efectos de sueño, estrés y dopamina, elucubración al 100 %, avisos de sucesos y panel del empleado.
- **Celular:** carcasa, inicio, Crews, Chateo, Mensajes, LinkedOut, ScrollTok (con clips), Stopify, contratos, equipo, políticas y dailies, cambios de alcance.
- **Computador:** vibecoding con la barra de timing y Enter, cuatro dashboards por herramienta.
- **Tienda:** etiqueta junto al objeto con mantener para comprar, panel de venta.
- **Menús:** título, Continuar, aviso de guardado dañado, pausa, opciones y aviso al salir.
- **El Aserrador (en su playground):** letras regadas, tiempos del GDD (3 frases de 8 s y 5 de 5 s), sala de juntas y daily en 3D con los modelos de R3, interlocutores y reacciones.
- **Cinemáticas:** intro (la renuncia) y secuencia final con créditos, en 3D low poly.
- **Audio:** sonidos sintetizados de interfaz, vibecoding, avatar y aserrado; ambiente y música; voces con subtítulos.
- **Tutorial:** ayudas contextuales del día 1, de LinkedOut y Crews, de barras y dormir, y de la primera reunión, Startup y Enterprise.
- **Juego completo:** la PR #249 dice que el build exportado de Linux completó Freelancer, guardar y Continuar, Startup, Enterprise, créditos y vuelta al título. Es lo que reporta R1; R4 lo comprobó desde `main.tscn` en el editor (video `juego`, 5/12), no desde el ejecutable.

### 3.2 Solo diseñado o pendiente

| Qué | Por qué no cuenta como hecho | Espera a |
|---|---|---|
| El Aserrador dentro del juego | Ninguna escena de `game/app/` lo instancia; solo corre en su playground | R1 |
| Quién gana una reunión, reglas de Mensajes, alcance, sucesos y empleado | Los simulan stubs de R4 | R2 (#163, #164, #166) |
| Tasas de bienestar (estrés desde 70, sueño extremo desde 90) | Valores provisionales del HUD | R2 (#122) |
| Cinemática del cuento (#184) | Rama sin PR; el registro de derechos tiene el cuento en «Pendiente de verificación» | R5 (registro #150) y R4 |
| Clips de promoción (#190) | Falta el build exportado | R1 (#114) |
| Precios reales de la tienda (#137) | Falta el adaptador | R1 (#112) |
| Mensajes como quinta app (#176) | Falta registrarla frente al GDD | R5 (#144) |
| Modelos de R3 en el juego | `game/app/` no llama a `set_model_library` (búsqueda en el código de `dev`) | R1 |
| Sucesos, panel del empleado y cambios de alcance en el juego | `game/app/` no llama a `show_event_*`, `show_employee_panel` ni `show_change_request` | R1 |
| Bloquear el control durante las cinemáticas | No se conectan `cinematic_started` / `cinematic_finished` | R1 |
| «Ya visto» de cinemáticas y ayudas | Solo se conecta `set_done_helps`; faltan los disparadores narrativos | R1 (#154) |
| Volumen de ambiente y voces | Los buses son un stub; las opciones no tienen esos deslizadores | R1 (#153) |
| Sonidos de Mensajes, LinkedOut y ScrollTok en el juego | Existen los cues; `game/app/` no los conecta (revisado el 3/12) | R1 |
| Valores marcados `PROVISIONAL` | 80 líneas con «provisional» en los 8 contratos `presentation_*` (audio 8, cinemáticas 3, computador 12, HUD 23, celular 17, Aserrador 7, tienda 7, tutorial 3) | R5 |
| Contratos de R4 | Los 8 `presentation_*` y `diegetic_screens` siguen en estado «propuesto» | R1, R2, R3 y R5 |
| Derechos de los audios sintetizados | El registro (30/11) los lista como «Pendiente de verificación» | R5 (#150) |

### 3.3 Anexo de aceptación T01–T11, 15/12/2026

**Verificado:** los exports Linux x86_64 y Windows Desktop x86_64 se generaron desde `export_presets.cfg`. Cinco sesiones automatizadas, con perfiles aislados y semillas `5201`–`5205`, abrieron el export Linux, mostraron la misión inicial con `−80 lucas`, el inventario con un celular y la pantalla de inicio del celular en el reloj de juego `1:10`. Las capturas y los hashes están en [`acceptance_T01_T11.md`](../qa/acceptance_T01_T11.md) y `/tmp/p52a/sessions-five/`. El primer contrato no se alcanzó y no hay captura de ese punto. El artefacto Windows se exportó correctamente; sus pruebas de inicio, interacción, guardado y salida requieren una máquina Windows y no se reclaman como ejecutadas.

**Solo diseñado o pendiente:** la exportación Linux no completó las pruebas T01–T11 de principio a fin. No se completaron el primer contrato, las diez pulsaciones, las reuniones, los cobros periódicos, los ascensos, la jornada, el guardado y la recarga, la supervisión de empleados, el efecto de bienestar ni el final. La matriz conserva esos casos como `NOT VERIFIABLE` (Linux: 0 PASS, 0 FAIL, 11 NOT VERIFIABLE; runtime Windows: 0 PASS, 0 FAIL, 11 NOT VERIFIABLE). Las 97 pruebas automatizadas del proyecto fuente pasaron y se registran como apoyo; no reemplazan la ejecución del export. Las cinco sesiones automatizadas tampoco miden comprensión ni sustituyen participantes humanos. Una exploración adicional creó un perfil de LinkedOut y abrió Crews, que mostró cero estaciones y cero candidatos; no alcanzó el contrato y esa captura no se presenta como evidencia del contrato.

El arranque gráfico Linux repitió errores del renderer `Parameter "mesh" is null` aunque la escena siguió visible. Se abrió el issue [#486](https://github.com/Cruz1122/vibeliving/issues/486). El informe [`acceptance_T01_T11.md`](../qa/acceptance_T01_T11.md) contiene los hashes, pasos, estados y límites de evidencia.

## 4. Decisiones abiertas para R5 (registrar frente al GDD 1.1.0)

1. **ASE-006:** El Aserrador usa letras regadas por la pantalla, una a una, en vez de casillas (decisión del equipo del 1/12).
2. **HUD:** sin el día (fig. 13) y saldo aparte con icono de billete; sueño y estrés con sus efectos que crecen con el valor (devueltos el 2/12); la elucubración brilla solo al llegar al 100 %.
3. **Celular:** quinta app «Mensajes» (p. 35-36, #144).
4. **Tienda:** compra física con etiqueta junto al objeto (tabla 30) y precio con «$», sin «lucas».
5. **Reunión del Aserrador:** pantalla mínima (subtítulo, barra fina y letras; sin nombres, segundos ni resumen).
6. **Intro:** pasar los textos nuevos a `intro_script.tres` (#214): recién graduado, tres meses en su primer empleo.
7. **Zona de vibecoding** que crece y se achica (p. 17).
8. **Otros de las olas 2 y 3:** textos de reacciones del Aserrador; rangos de las políticas (#203); si el final se adelanta con Enter o Espacio; «AI-Powered» en inglés o traducido; etapa de desbloqueo de cada herramienta (OQ-20); resolución mínima (se supuso 1280×720); Tab para cerrar ayudas; textos provisionales de sucesos, ayudas y canciones.
9. **Tienda en el juego:** la #249 añadió `shop_catalog.tscn` (de R1, en la carpeta de R4) y el juego abre esa pantalla de catálogo, no la etiqueta junto al objeto que decidió el equipo. Decidir cuál queda.

## 5. Dependencias con otros roles

| Rol | Issue | Qué necesita R4 | Estado (3/12) |
|---|---|---|---|
| R1 | #110 | Día 1 de Freelancer: disparadores del tutorial | Abierto, Listo |
| R1 | #112 | Startup y adaptador de la tienda (cierra #137) | Abierto, Listo |
| R1 | #114 | Build exportado y prueba sin red (demo y #190) | Abierto, Listo |
| R1 | #153 | Preferencias: buses de audio | Abierto, Listo |
| R1 | #154 | Disparadores narrativos: «ya visto» | Abierto, Listo |
| R1 | — | Conectar El Aserrador, modelos, sucesos y bloqueo de control (ver 3.2) | Sin tarjeta; pedido en el mensaje de integración del 3/12 |
| R2 | #122 | Tasas de bienestar para el HUD | Abierto, Listo |
| R2 | #163, #164, #166 | Alcance, sucesos y empleado (hoy stubs) | Abiertos, Listo |
| R3 | — | Empleados en 3D (#190), modelo propio del exjefe y de los personajes del cuento; color del D2 (diapositivas rojo, modelo azul) | Sin tarjeta; pedido en el mensaje de integración |
| R5 | #144 | Firmar resoluciones del GDD (cierra #176) | Abierto, Listo |
| R5 | #149 | Informe de aceptación T01-T11 (lo exige este acta) | Abierto, Listo |
| R5 | #150 | Registro de derechos: cerrado el 3/12 con la #249, pero el cuento y los audios siguen «Pendiente de verificación» | Cerrado; la verificación sigue pendiente |

## 6. Defectos conocidos

- **Aserrador:** en proporciones extremas la banda del bosque en espejo se ve rara.
- **Final (#139):** franja oscura tras el titular del noticiero y algo amarillo tras el subtítulo; el teléfono del cliente flota en la caja; la etiqueta «D2» de la esquina repite el letrero.
- **HUD:** al 60 % de escala los porcentajes quedan en unos 11 px (R5 fija el mínimo).
- **Tutorial:** el oscurecido apenas se nota en el cuarto oscuro (`dim_alpha` 0,35); la etiqueta «Crews» roza la barra «Buscar».
- **Intro:** en el plano de la casa la mano tapa un poco el portátil.
- **Cuento:** el techo del taller se ve desproporcionado; el pelo de `employee_m1` asoma bajo el sombrero.
- **Audio:** en el banco, el subtítulo tapa el botón «Tú». Los sonidos solo se revisaron en los videos de R4.
- **Iconos de herramientas** dibujados dos veces (`phone/apps/team` y `computer`); quedó fuera de #178.
- **Escala de interfaz:** el juego solo la aplica al HUD, los menús y la ayuda; el celular, el computador y la tienda no escalan (decisión de R1).
- **Computador (#141):** `diegetic_screen.tscn` no está en el repo; la fuente mono del nivel II es una SystemFont probada solo en Windows.
- **Celular (playground):** «Gimnasio Músculo Fino» sale como cliente nuevo («sin historial») en el stub.
- **Videos:** el D2 de la diapositiva del equipo es rojo y el modelo de R3 es azul; el final sigue el modelo.

## 7. Métricas

| Métrica | Valor | Fuente |
|---|---:|---|
| Tarjetas de R4 en el tablero | 43 | tablero 6, etiqueta `role:R4-ui` |
| Hecho / En progreso / Bloqueado / Listo | 36 / 4 / 2 / 1 | tablero 6 |
| Horas de las 28 tarjetas nuevas de R4 (P0 + P1 + P2) | 56,5 h (14,5 + 29 + 13) | plan de R4 |
| PR de R4 fusionadas en `dev` | 28 | `gh pr list --state merged --author GuzGuz0208` |
| PR apiladas de R4 cerradas, con su contenido en `dev` por la #249 | 13 | `gh pr view` y `git merge-base` |
| PR fusionadas en el repo (todo el equipo) | 58 | `gh pr list --state merged` |
| Tablero completo: Hecho / En progreso / En revisión / Bloqueado / Listo | 42 / 10 / 5 / 4 / 67 (128) | tablero 6 |
| Escenas y pruebas que pasan en `dev` (todo el juego) | 60 escenas y 70 pruebas | PR #249 (R1) |
| Escenas y pruebas en `dev`, corrida de R4 el 3/12 | 60 escenas y 70 pruebas pasan, 0 fallos ni omitidas | `tools/validate_godot.py` sobre `4220482` (además, `validate_structure.py` OK) |
| De ellas, de `game/presentation/` (R4) | 53 escenas y 41 pruebas, todas pasan | misma corrida |
| Videos de demo de R4 | 19 pantallas (20 archivos; `hud` está dos veces) | `C:/Users/danna/Videos/VibeLiving/` |
| Líneas `PROVISIONAL` en contratos de R4 | 80 | `grep -ci provisional` en `docs/contracts/presentation_*.md` |

## 8. Retro corta

**Qué salió bien**
- Trabajo de R4 en paralelo con varios agentes (un agente por carpeta): 3 olas en 2 días, todas las ramas fusionadas juntas en local sin conflictos antes de subirlas.
- Demos en video por pantalla: el equipo comentó sobre algo que se ve (Camilo, Diego y Alejandro) y cada comentario se corrigió en su PR el mismo día.
- La PR #249 de R1 juntó 48 PR y dejó el juego jugable desde `main.tscn`.

**Qué mejorar**
- **Latencia de revisión:** en los sprints 1 y 2, R1 revisó las PR de R4 en unas 10 h (p. ej. 80-83: abiertas el 17/11 hacia las 03:00, aprobadas hacia las 13:00), dentro del acuerdo #33 (24 h de objetivo, 48 h de máximo). Pero las PR 90 y 95, revisadas el 17-18/11 y rediseñadas después, nadie las volvió a revisar: quedaron abiertas hasta el 3/12 (16 días). Ninguna PR de R4 de esta semana (222-248) recibió una revisión formal antes de fusionarse.
- **Definition of Done:** la #249 se fusionó con CI en verde y sin revisión de otra persona, así que esa parte de la DoD no se cumplió para las PR de esta semana.
- **Acuerdo de 12 horas (#133):** no se publicó (el issue tiene 0 comentarios) y venció sin usarse.
- **Pilas de PR:** las PR apiladas obligan a fusionar en orden; terminaron cerradas sin fusionar y entraron por la #249.

**Mejora concreta (con responsable), aprobada por el equipo:**
> Toda PR hacia `dev` recibe una revisión de otra persona en 24 h como máximo; si pasan 24 h, el SM (R4) la lleva al mensaje diario y la pasa al revisor de respaldo de `docs/roles_and_ownership.md`. Responsable: R4. Se mide con el tiempo hasta la primera revisión de cada PR.

## 9. Cierre del tablero

Pendiente antes de cerrar #143 (criterio: ninguna tarjeta en «En progreso»):
- #133: cerrada sin hacer; la mejora de revisión queda en la retro.
- #137 y #176: quedan en Bloqueado, con comentario, hasta R1 #112 y R5 #144.
- #178 y #184: en revisión (PR #254, #262 y #251). #190: Bloqueado por R1 #114 y R3.
- #143: cerrar con la PR de este acta.

## 10. Firmas

| Rol | Persona | Revisó el acta | Fecha |
|---|---|---|---|
| R1 · Developer (arquitectura e integración) | `@Cruz1122` | ☐ | |
| R2 · Developer (gameplay) | `@joseDanielRestrepoOrozco` | ☐ | |
| R3 · PO + Developer (mundo 3D) | `@juanDiegoR63` | ☐ | |
| R4 · SM + Developer (UI/UX) | `@GuzGuz0208` | ☐ | |
| R5 · PO + Developer (diseño, contenido y QA) | `@altamayo02` (y `@Cruz1122` como co-PO) | ☐ | |

**Definition of Done:** ver `docs/scrum/roles_and_cadence.md`.
