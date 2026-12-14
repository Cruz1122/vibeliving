# Celular (R4-09, #13)

Menú dentro del mundo: carcasa vertical, barra de estado, pantalla de inicio con las apps y navegación (abrir app, Atrás, Inicio, Cerrar). Contrato propuesto: [`docs/contracts/presentation_phone.md`](../../../docs/contracts/presentation_phone.md) (#12, PR #85).

| Escena | Uso |
|---|---|
| `phone.tscn` | **Pública.** `Control` de tamaño fijo **480 × 960** `# PROVISIONAL (R5: tamaño del celular)`. R1 decide dónde colocarlo. |
| `phone_playground.tscn` | Prueba aislada con el stub `_stubs/phone_state_stub.tscn` y registro de intenciones. |
| `scenes/phone_home.tscn` | Interna: barra «Buscar» (filtra las apps; Enter abre la primera) y cuadrícula de apps, como un celular normal. «Silenciar» es la campana de la barra de estado. |
| `apps/crews/crews_app.tscn` | Interna: Crews (#14), mensajes del equipo. |
| `apps/chateo/chateo_app.tscn` | Interna: **Mensajes** (#14, #176; antes «Chateo»), clientes con Redactar, Chats y Solicitudes. La carpeta y el id `&"chateo"` no cambiaron. |
| `apps/chat/scripts/chat_app.gd` | Script común de Crews y Mensajes. |
| `apps/contracts/contracts_view.tscn` | Interna y reutilizable: lista de ofertas y proyectos (#135). `contract_card.gd` es la tarjeta, también usada en la conversación de Mensajes. |
| `scripts/phone_contracts_stub.gd` | Solo playground y pruebas: contratos simulados (#116). |
| `apps/team/team_view.tscn` | Interna: vista de equipo (#138) dentro de Crews. `team_member_card.gd` (candidato o empleado), `station_card.gd` (estación y selector de herramienta), `tool_icon.gd` (icono dibujado de cada herramienta), `team_style.gd` (textos y colores). |
| `apps/meetings/meetings_view.tscn` | Interna: reuniones diarias (#203) dentro de Crews; `meeting_card.gd` es cada reunión. `apps/team/scripts/policy_card.gd`: cada política de Enterprise. |
| `scripts/phone_enterprise_stub.gd` | Solo playground y pruebas: políticas y reuniones simuladas (#124, #162). |
| `scripts/phone_messages_stub.gd` | Solo playground y pruebas: clientes, respuestas a la oferta de servicios y solicitudes simuladas (#176). Probabilidades y demora `# PROVISIONAL (R2/R5)`. |
| `scripts/phone_team_stub.gd` | Solo playground y pruebas: equipo y herramientas simulados (#118, #119). |
| `scripts/phone_notification_banner.gd` | Interno: aviso emergente que baja desde arriba al llegar un mensaje u oferta. |
| `apps/scrolltok/scrolltok_app.tscn` | Interna: feed de ScrollTok (#16), clips dibujados de relleno. |
| `apps/stopify/stopify_app.tscn` | Interna: reproductor Stopify (#16), solo interfaz (el audio lo reproduce R1). |
| `apps/flashlight/flashlight_app.tscn` | Interna: app **Linterna**; enciende y apaga la luz del celular. Sustituye el atajo `L`. |
| `apps/placeholder_app.tscn` | Interna: app de respaldo para un id sin escena (las seis apps ya tienen la suya). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/phone/phone_playground.tscn`

## Implementado en esta tarjeta

| API (raíz) | Estado |
|---|---|
| `open_app`, `go_home`, `go_back`, `request_close`, `get_current_app` | Hecho |
| `phone_close_requested`, `mute_requested`, `flashlight_change_requested`, `scrolltok_stop_requested`, `crews_message_opened` (reenviada desde la app) | Hecho |
| `add_crews_message`, `set_crews_message_read`, `remove_crews_message`, `get_unread_count`, `get_crews_messages` | Hecho (contador en el ícono de Crews; la lista llega con #14) |
| `set_muted`, `set_status_time`, `set_scrolltok_active`, `set_flashlight_state`, `is_flashlight_on` | Hecho |
| `set_linkedout_profile_sent`, `linkedout_profile_submitted` | Hecho en #15 (`apps/linkedout/`) |
| `show_contract_offer`, `remove_contract_offer`, `contract_accept_requested`, `contract_reject_requested`, `get_contract_offers` | Hecho (#14) |
| `set_scrolltok_active`, `scrolltok_start_requested`, `scrolltok_stop_requested` | Hecho (#16) |
| `set_stopify_tracks`, `set_stopify_state`, `stopify_play_requested`, `stopify_pause_requested`, `get_stopify_state` | Hecho (#16) |

## LinkedOut (#15)

`apps/linkedout/linkedout_app.tscn`: formulario (nombre y titular) → `linkedout_profile_submitted(display_name, headline)`; el botón queda «Creando…» hasta `set_linkedout_profile_sent(true)`, y entonces se ve el perfil con «0 conexiones · 0 visitas» y la bandeja con un único mensaje: el spam genérico de «Melissa, del equipo de LinkedOut», con el nombre del jugador. Ningún cliente escribe nunca por LinkedOut («Mensajes de clientes: 0. Siempre 0.»). El nombre y el titular solo se muestran y no tienen efecto en el juego: viajan en la señal para que R1 los guarde y, al continuar, los devuelva con `set_linkedout_profile_text(display_name, headline)`.

## Apps como escenas hijas intercambiables

`@export var app_scenes: Dictionary[StringName, PackedScene]` asigna una escena a cada id (`crews`, `chateo`, `linkedout`, `scrolltok`, `stopify`, `linterna`); los ids sin escena usan la app provisional. Convención interna (no es API pública):

- La app es un `Control` que llena el área de contenido.
- Si tiene `configure(app_id: StringName, display_name: String)`, el celular la llama antes de añadirla.
- Si tiene `signal message_opened(message_id: StringName)`, el celular la reenvía como `crews_message_opened`; `offer_accept_requested` / `offer_reject_requested` se reenvían como `contract_accept_requested` / `contract_reject_requested`.
- Si tiene `set_messages(list)` / `set_offers(list)`, el celular le pasa el estado guardado al abrirla y en cada cambio.
- Si tiene `handle_back() -> bool` y devuelve `true`, Atrás se queda dentro de la app (p. ej. de una conversación a la lista).
- Al salir de la app (Atrás, Inicio o Cerrar) la escena se libera.

## Mensajes (#176)

Decisión del equipo del 1/12 (manda sobre el GDD y #144 donde choquen; R5 registra el cambio frente a las cuatro apps del GDD): la app de clientes se llama **Mensajes** en todo lo visible (icono, título, aviso con «M»). Los identificadores internos se quedan (`&"chateo"`, `add_chat_message`, `chat_*`, `apps/chateo/`) para no romper la API ni a R1.

- **Pestañas por etapa** (`set_company_stage`): **Redactar** en Freelancer y Startup (`compose_stages`), **Chats** siempre, **Solicitudes** (de mensajes) en Startup y Enterprise (`request_stages`). Si falta una, Chats lo explica arriba en una línea. Cada pestaña cuenta sus chats sin leer en una insignia de 16 px pegada a la derecha de su texto, sin taparlo.
- **Redactar:** los clientes que manda el dominio (`show_client`), nuevos («Cliente nuevo · sin historial») y antiguos («Cliente antiguo · Relación: Buena (72/100)»; palabras y cortes en `relationship_bands` / `relationship_names` `# PROVISIONAL (R5)`). «Enviar» pone en el hilo una oferta de servicios al azar de `outreach_texts` (`# PROVISIONAL (R5)`), emite `outreach_requested(client_id)`, abre el hilo y deja al cliente «Esperando respuesta…» hasta que el dominio conteste.
- **Respuesta:** `add_client_reply` (o cualquier mensaje u oferta de ese cliente) termina la espera. Si el dominio manda además `show_contract_offer`, sale la tarjeta de oferta de siempre en el hilo (y el aviso si la app no está abierta). La vista no decide si el cliente acepta.
- **Chats:** un grupo por cliente con sus proyectos anidados debajo: el nombre del proyecto ocupa todo el ancho, hasta dos líneas, y debajo van «Entrega: …», el estado con el texto y color de #135 y «Vence pronto». Pulsar un proyecto abre la vista de contratos sobre su tarjeta. Un cliente con proyectos y sin mensajes también sale.
- **Reintento:** en el hilo de un cliente listado, la barra de abajo muestra su relación y «Ofrecer servicios» (en cualquier etapa).
- **Solicitudes:** `add_message_request` (el cliente escribe primero). Sale de Solicitudes cuando el jugador le escribe o hay un proyecto con él; en Freelancer se ve en Chats.
- **Stub** `phone_messages_stub.gd`: cinco clientes, demora aleatoria con semilla entre `reply_delay_min` y `reply_delay_max` (y la oferta entre `offer_delay_min` y `offer_delay_max`), así que las respuestas llegan a destiempo, seguidas o intercaladas; interés `new_client_interest` y lineal entre `interest_at_zero` e `interest_at_full` según la relación, solicitudes en Startup/Enterprise con oferta. Todo `# PROVISIONAL (R2/R5)`.

## Crews y Chateo (#14)

Decisión del equipo del 23/11 (cambio de contrato propuesto en #106):

- **Crews** (`apps/crews/crews_app.tscn`): **solo mensajes del equipo** del jugador, como mecánica satírica que interrumpe y molesta (reuniones para planear reuniones, recordatorios del timesheet…). No trae ofertas ni tareas.
- **Chateo** (`apps/chateo/chateo_app.tscn`, nombre `# PROVISIONAL (R5)`): app genérica de mensajes con **clientes**. Las **ofertas de contrato aparecen dentro de la conversación** con ese cliente, en orden de llegada entre los mensajes. La fila de la conversación lleva la etiqueta «Oferta» mientras haya una abierta.
- Comparten la lógica en `apps/chat/scripts/chat_app.gd` (`mode = &"crews"` o `&"chateo"`), pero cada una tiene **su propia interfaz**:
  - **Crews** (chat corporativo, parodia): tema claro de oficina (fondo lavanda, tarjetas blancas con contorno grueso), pestañas decorativas «Actividad · Chat · Calendario», estado «No molestar (nadie lo respeta)» y punto de presencia en cada avatar (Ocupado, Ausente, En una reunión…). En la lista, las vistas previas sin leer empiezan con «@Tú». En la conversación, los mensajes son **publicaciones**: autor, texto, reacción «+1 n» y «Visto por n».
  - **Chateo** (mensajería, parodia): tema oscuro verde azulado con cabecera turquesa, lista plana con líneas divisorias, el día del último mensaje («Día 3») y contador verde. En la conversación, fondo con garabatos, **burbujas claras con cola** con su día, un separador por día y la tarjeta de oferta entre los mensajes. Sin día conocido no se muestra etiqueta.
  - Ambas tienen la cabecera con contorno grueso y el botón de volver con chevron dibujado y centrado. Nada se ensancha más que la pantalla (las etiquetas de la oferta bajan de línea).
- **Respuestas con 3 opciones (sin escribir libremente):** `set_reply_options(message_id, opciones)` (hasta 3; textos de R5, cuándo y qué hacen de R2) muestra los botones abajo de esa conversación en lugar de la barra de escribir. Al elegir, se emite `crews_reply_chosen` / `chat_reply_chosen(message_id, índice)`; en Crews los botones quedan en «Enviando…» y en Mensajes la opción sale al momento, sin «Enviando…» (comentario del 2/12). La respuesta aparece cuando el dominio la manda con `add_crews_message` / `add_chat_message(..., from_player = true)`: en Crews como publicación de «Tú» y en Chateo como burbuja verde a la derecha.
- **Reacciones automáticas** (emotes dibujados: risa, corazón, pulgar, asombro, fuego) que aparecen con un «pop» al poco de mostrarse el mensaje. En Crews, el equipo reacciona a todas las publicaciones, también a las del jugador, con números; en Chateo, el cliente reacciona con un emote a los mensajes del jugador. Se eligen a partir del id del mensaje (siempre iguales), son de adorno satírico y no vienen del dominio, igual que «Visto por n».
- En Chateo la colita se dibuja sobre el propio globo, así que globo y cola se ven como una sola pieza.
- Al abrir una conversación se emite `crews_message_opened` o `chat_message_opened` por cada mensaje no leído; nada se marca como leído sin el setter del dominio. Aceptar/Rechazar dejan la tarjeta esperando hasta `remove_contract_offer`; en el chat de Mensajes los dos botones solo quedan desactivados, con su texto, sin «Enviando…» (comentario del 2/12). En la vista de contratos sigue «Enviando…».
- **Aviso emergente:** sale con el color y la letra de su app (Crews o Chateo) y al pulsarlo abre esa app. No sale si el celular está silenciado u oculto, ni si esa misma app ya está abierta. Dura `banner_duration` (3 s `# PROVISIONAL (R5)`).
- **Sonido:** `notification_sound` sigue **vacío a propósito** hasta que R5 cierre la licencia de audio (#16 / #25).
- **Moneda:** todo importe se escribe «400 lucas» (GDD p. 15), con separador de miles y el signo tal como llega (`currency_suffix = " lucas"`, igual que la vista de equipo).

## Contratos (#135)

- **Vista reutilizable** `apps/contracts/contracts_view.tscn`: recibe `set_entries(ofertas, proyectos)` y emite `accept_requested`, `reject_requested`, `delivery_requested`, `cancel_requested`. No sabe qué app la contiene. El celular la coloca en la app de `contracts_app` (`&"chateo"` `# PROVISIONAL (R5: #144)`): una fila fija «Contratos» arriba de la lista. Para moverla a Crews, como pide el GDD, basta `contracts_app = &"crews"`.
- **Ocho datos** en cada tarjeta: cliente, brief, pago, entrega, trabajo, calidad esperada, dificultad y estado. Lo que no llega se ve como «—». La oferta dentro de la conversación usa la misma tarjeta.
- **Acciones según el estado recibido** (GDD, tabla 13): oferta → Aceptar / Rechazar; activo → Cancelar; listo → Entregar y Cancelar; atrasado → Cancelar; los demás, ninguna. Cancelar pide confirmación (Atrás la cierra). Toda petición queda en «Enviando…» hasta `set_contract_state`, un `show_contract` con otro estado o `remove_contract`.
- **Aviso de plazo:** `set_contract_hours_left` por debajo de `deadline_warning_hours` (6 h `# PROVISIONAL (R5)`) saca un aviso una sola vez y marca «Vence pronto». Si el celular está silenciado u oculto, espera. Al pulsarlo se abre la vista.
- Fuera de alcance: negociar, asignar, y la penalización o recuperación de un proyecto atrasado.

## Equipo (#138)

- **Dónde:** fila fija morada «Equipo» arriba de los chats de Crews (OQ-14: la pantalla de personal es una vista de Crews; `team_app = &"crews"` `# PROVISIONAL`). No hay icono nuevo en el inicio. `open_team()` la abre directo.
- **Candidatos de hoy** (OQ-36: tres por día): nombre, rol y nivel, salario («150 lucas/día», periodo `# PROVISIONAL`) y los cuatro atributos de la tabla 20 con barra. «Contratar» solo se activa con una estación libre (contando las contrataciones ya pedidas); si no, dice «Sin estación libre» con un candado.
- **Equipo:** cada empleado con estado escrito (Trabajando, Distraído…), «Estación: …» y «Proyecto: …». «Asignar» despliega los proyectos activos (el actual dice «Actual» con un visto) y «Sin proyecto»; «Despedir» pide confirmación (Atrás la cierra).
- **Estaciones:** cada estación dice quién la ocupa y qué herramienta tiene ahora. Instalar o cambiar la herramienta se hace en el diálogo del computador, no en el celular.
- **Iconos dibujados** (sin arte externo, ya no se muestran en esta vista): I ojo, II terminal «>_», III destello, IV puntero con zarpazos; sin herramienta, un enchufe suelto. No copian logotipos reales.
- Toda acción emite su intención y queda «Enviando…» hasta que el dominio responde (`remove_candidate`, `show_employee`, `remove_employee`, `show_station`). La vista no contrata, no asigna ni cobra.

## Políticas y reuniones diarias (#203)

- **Políticas** al final de la vista de equipo: rentabilidad mínima, plazo viable, dificultad máxima y reserva de estaciones. Cada una dice «Activa» (con visto) o «Inactiva» (antes de Enterprise, «Bloqueada» con candado y el selector y los botones deshabilitados y atenuados), muestra «Fijado: …», un selector − / + (`policy_ranges` `# PROVISIONAL`) y «Fijar» / «Activar»-«Desactivar». Antes de Enterprise la sección dice «Bloqueadas hasta Enterprise.» con candado y no emite nada.
- **Oferta que las políticas tomarían:** `set_offer_policy_match` pone «Tus políticas la aceptarían» en la tarjeta; «Rechazar» sigue disponible.
- **Reuniones de hoy:** fila fija en Crews mientras haya reuniones; cada una con su proyecto, «Abre 09:00 · Vence 13:00» (`# PROVISIONAL`, OQ-25) y su estado escrito. Pendiente → Atender, Saltar y, solo en Enterprise con alguien de coordinación en la nómina, Delegar. Una reunión nueva saca un aviso.
- Todo espera al dominio (`set_policy`, `set_daily_meeting_state`).

## Cambios de alcance, reputación y respuestas a entregas (#189)

- **Cambio de alcance** (CON-015, OQ-12): llega por Mensajes (UX-D1 B: Crews es el equipo, Mensajes los clientes), en la conversación con el cliente del proyecto, como tarjeta «Cambio de alcance» con el proyecto, las palabras del cliente y los términos que manda el dominio (+20 % de trabajo, +25 % de precio si se gana la negociación, −3 de estima si se rechaza; cada línea se oculta si el valor es negativo). Tres botones a lo ancho: Aceptar, Negociar, Rechazar. Cada uno solo pide; los tres quedan apagados, sin «Enviando…» (comentario del 2/12), hasta `set_change_request_state`. En la lista de Mensajes la fila del cliente lleva la marca «Cambio» y la vista previa «Cambio de alcance: …»; la tarjeta se ve al abrir esa conversación.
- **Reputación general:** fila fija en Crews «Reputación general · 64/100», con la nota «Solo informativa: cada cliente decide por su relación contigo.» (GDD p. 13). Escala `reputation_scale` `# PROVISIONAL`.
- **Respuesta a una entrega** (NPC-005): `add_delivery_reply` pone la respuesta del cliente en su hilo de Mensajes y debajo dice «Llegó tarde: 1 día» o «Llegó a tiempo» y la calidad («Calidad: 48/100 · esperaba 70 · baja»). Textos por defecto en `delivery_reply_texts` `# PROVISIONAL (R5)`.
- Stub: `scripts/phone_scope_stub.gd` (grupo «Alcance, entregas y reputación (#189)» del playground). Responde con retraso y usa los valores de OQ-12 como `@export` `# PROVISIONAL`.
- Los avisos de los eventos inesperados (CON-026) están en el HUD (`hud/hud_events_playground.tscn`).

## ScrollTok y Stopify (#16)

- **Clips de ScrollTok (#188):** seis escenas 3D low poly animadas, hechas con primitivas en `apps/scrolltok/scripts/scrolltok_clip_view.gd` (bicho que se triplica en un portátil, div que nunca se centra, gato revisor con gafas, burbujas de prompts con «líneas: 0», cohete «IA», teclado a las 3:00). Se renderizan a 1/4 de resolución con filtro *nearest*: pixeladas a propósito (`pixel_size` `# PROVISIONAL (R5)`). El orden se baraja por rondas y nunca repite el clip recién visto. Sin contenido de internet ni marcas reales.
- **ScrollTok:** parado muestra un clip atenuado y el botón amarillo «Empezar a scrollear» → `scrolltok_start_requested` (queda «Cargando…» hasta `set_scrolltok_active(true)`). En marcha: barra de progreso del clip, avance solo cada `clip_seconds` (5 s `# PROVISIONAL (R5)`), rueda / flecha abajo / deslizar hacia arriba pasan al siguiente, columna lateral como la del feed real (avatar, me gusta, comentarios, guardar y compartir con su cantidad, disco de música). Con clips de video, si el dominio no la deja correr (corte de ScrollTok) muestra «ScrollTok no carga ahora. Prueba de nuevo.» y un botón «Reintentar», no una pantalla negra. Al reconstruirse la lista de Crews o Mensajes el foco de teclado o mando se queda en la misma fila. No hay botón «Parar»: salir de la app (Atrás / Inicio / Cerrar) emite `scrolltok_stop_requested` (una sola vez por sesión). Los clips son relleno satírico original en 3D low poly (ver «Clips de ScrollTok») `# PROVISIONAL (R5: contenido de ScrollTok)`. Sin efectos: la dopamina es de R2.
- **Stopify:** lista de las canciones recibidas (el stub manda cinco «Relleno n»), fila actual en verde con «Sonando/Pausa» y barra inferior con ecualizador solo visual y botón reproducir/pausar. Toda pulsación solo pide (`stopify_play_requested(i)`, `stopify_pause_requested()`) y espera `set_stopify_state`. Un índice fuera de la lista se muestra como «ninguna» con aviso.
- **Audio:** la app no reproduce nada por sí misma; R1 (`AudioDirector`) reproduce la canción al recibir `stopify_play_requested` y la detiene con `stopify_pause_requested`. Las canciones son composiciones propias (`audio_catalog.gd`), no la música IA sin aprobar (#150).

## Navegación

- Atrás / `ui_cancel` / `ui_back`: desde una app vuelve al inicio; desde el inicio emite `phone_close_requested`.
- Cerrar: emite `scrolltok_stop_requested` (si ScrollTok estaba activo) y luego `phone_close_requested`.
- La navegación no emite señales; el estado del dominio (silenciado, leídos) solo cambia cuando R1 llama al método.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_phone.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_chat_apps.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_messages_app.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_contracts_view.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_team_view.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_policies_meetings.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_scrolltok_stopify.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_scope_delivery.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_scrolltok_clips.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/_stubs/tests/test_phone_state_stub.gd
```

## Íconos

Las cuatro fichas se dibujan con formas (sin imágenes externas). Son parodias genéricas de apps de ficción del GCD; no usan logotipos reales.
