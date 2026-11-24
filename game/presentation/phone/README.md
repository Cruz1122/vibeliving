# Celular (R4-09, #13)

Menú dentro del mundo: carcasa vertical, barra de estado, pantalla de inicio con las cuatro apps y navegación (abrir app, Atrás, Inicio, Cerrar). Contrato propuesto: [`docs/contracts/presentation_phone.md`](../../../docs/contracts/presentation_phone.md) (#12, PR #85).

| Escena | Uso |
|---|---|
| `phone.tscn` | **Pública.** `Control` de tamaño fijo **480 × 960** `# PROVISIONAL (R5: tamaño del celular)`. R1 decide dónde colocarlo. |
| `phone_playground.tscn` | Prueba aislada con el stub `_stubs/phone_state_stub.tscn` y registro de intenciones. |
| `scenes/phone_home.tscn` | Interna: barra «Buscar» (filtra las apps; Enter abre la primera) y cuadrícula de apps, como un celular normal. «Silenciar» es la campana de la barra de estado. |
| `apps/crews/crews_app.tscn` | Interna: Crews (#14), mensajes del equipo. |
| `apps/chateo/chateo_app.tscn` | Interna: Chateo (#14), conversaciones con clientes y ofertas dentro. |
| `apps/chat/scripts/chat_app.gd` | Script común de Crews y Chateo. |
| `scripts/phone_notification_banner.gd` | Interno: aviso emergente que baja desde arriba al llegar un mensaje u oferta. |
| `apps/scrolltok/scrolltok_app.tscn` | Interna: feed de ScrollTok (#16), clips dibujados de relleno. |
| `apps/stopify/stopify_app.tscn` | Interna: reproductor Stopify (#16), solo interfaz, sin audio. |
| `apps/placeholder_app.tscn` | Interna: app de respaldo para un id sin escena (las cinco apps ya tienen la suya). |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/phone/phone_playground.tscn`

## Implementado en esta tarjeta

| API (raíz) | Estado |
|---|---|
| `open_app`, `go_home`, `go_back`, `request_close`, `get_current_app` | Hecho |
| `phone_close_requested`, `mute_requested`, `scrolltok_stop_requested`, `crews_message_opened` (reenviada desde la app) | Hecho |
| `add_crews_message`, `set_crews_message_read`, `remove_crews_message`, `get_unread_count`, `get_crews_messages` | Hecho (contador en el ícono de Crews; la lista llega con #14) |
| `set_muted`, `set_status_time`, `set_scrolltok_active` | Hecho |
| `set_linkedout_profile_sent`, `linkedout_profile_submitted` | Hecho en #15 (`apps/linkedout/`) |
| `show_contract_offer`, `remove_contract_offer`, `contract_accept_requested`, `contract_reject_requested`, `get_contract_offers` | Hecho (#14) |
| `set_scrolltok_active`, `scrolltok_start_requested`, `scrolltok_stop_requested` | Hecho (#16) |
| `set_stopify_tracks`, `set_stopify_state`, `stopify_play_requested`, `stopify_pause_requested`, `get_stopify_state` | Hecho (#16) |

## LinkedOut (#15)

`apps/linkedout/linkedout_app.tscn`: formulario (nombre y titular) → `linkedout_profile_submitted()`; el botón queda «Creando…» hasta `set_linkedout_profile_sent(true)`, y entonces se ve el perfil con «0 conexiones · 0 visitas» y la bandeja con un único mensaje: el spam genérico de «Melissa, del equipo de LinkedOut», con el nombre del jugador. Ningún cliente escribe nunca por LinkedOut («Mensajes de clientes: 0. Siempre 0.»). El nombre y el titular solo se muestran: no viajan en la señal ni tienen efecto en el juego.

## Apps como escenas hijas intercambiables

`@export var app_scenes: Dictionary[StringName, PackedScene]` asigna una escena a cada id (`crews`, `chateo`, `linkedout`, `scrolltok`, `stopify`); los ids sin escena usan la app provisional. Convención interna (no es API pública):

- La app es un `Control` que llena el área de contenido.
- Si tiene `configure(app_id: StringName, display_name: String)`, el celular la llama antes de añadirla.
- Si tiene `signal message_opened(message_id: StringName)`, el celular la reenvía como `crews_message_opened`; `offer_accept_requested` / `offer_reject_requested` se reenvían como `contract_accept_requested` / `contract_reject_requested`.
- Si tiene `set_messages(list)` / `set_offers(list)`, el celular le pasa el estado guardado al abrirla y en cada cambio.
- Si tiene `handle_back() -> bool` y devuelve `true`, Atrás se queda dentro de la app (p. ej. de una conversación a la lista).
- Al salir de la app (Atrás, Inicio o Cerrar) la escena se libera.

## Crews y Chateo (#14)

Decisión del equipo del 23/11 (cambio de contrato propuesto en #106):

- **Crews** (`apps/crews/crews_app.tscn`): **solo mensajes del equipo** del jugador, como mecánica satírica que interrumpe y molesta (reuniones para planear reuniones, recordatorios del timesheet…). No trae ofertas ni tareas.
- **Chateo** (`apps/chateo/chateo_app.tscn`, nombre `# PROVISIONAL (R5)`): app genérica de mensajes con **clientes**. Las **ofertas de contrato aparecen dentro de la conversación** con ese cliente, en orden de llegada entre los mensajes. La fila de la conversación lleva la etiqueta «Oferta» mientras haya una abierta.
- Comparten la lógica en `apps/chat/scripts/chat_app.gd` (`mode = &"crews"` o `&"chateo"`), pero cada una tiene **su propia interfaz**:
  - **Crews** (chat corporativo, parodia): tema claro de oficina (fondo lavanda, tarjetas blancas con contorno grueso), pestañas decorativas «Actividad · Chat · Calendario», estado «No molestar (nadie lo respeta)» y punto de presencia en cada avatar (Ocupado, Ausente, En una reunión…). En la lista, las vistas previas sin leer empiezan con «@Tú». En la conversación, los mensajes son **publicaciones**: autor, texto, reacción «+1 n» y «Visto por n».
  - **Chateo** (mensajería, parodia): tema oscuro verde azulado con cabecera turquesa, lista plana con líneas divisorias, «ahora» y contador verde. En la conversación, fondo con garabatos, **burbujas claras con cola** y «ahora», y la tarjeta de oferta entre los mensajes.
  - Ambas tienen la cabecera con contorno grueso y el botón de volver con chevron dibujado y centrado. Nada se ensancha más que la pantalla (las etiquetas de la oferta bajan de línea).
- **Respuestas con 3 opciones (sin escribir libremente):** `set_reply_options(message_id, opciones)` (hasta 3; textos de R5, cuándo y qué hacen de R2) muestra los botones abajo de esa conversación en lugar de la barra de escribir. Al elegir, se emite `crews_reply_chosen` / `chat_reply_chosen(message_id, índice)` y los botones quedan en «Enviando…». La respuesta aparece cuando el dominio la manda con `add_crews_message` / `add_chat_message(..., from_player = true)`: en Crews como publicación de «Tú» y en Chateo como burbuja verde a la derecha.
- **Reacciones automáticas** (emotes dibujados: risa, corazón, pulgar, asombro, fuego) que aparecen con un «pop» al poco de mostrarse el mensaje. En Crews, el equipo reacciona a todas las publicaciones, también a las del jugador, con números; en Chateo, el cliente reacciona con un emote a los mensajes del jugador. Se eligen a partir del id del mensaje (siempre iguales), son de adorno satírico y no vienen del dominio, igual que «Visto por n».
- En Chateo la colita se dibuja sobre el propio globo, así que globo y cola se ven como una sola pieza.
- Al abrir una conversación se emite `crews_message_opened` o `chat_message_opened` por cada mensaje no leído; nada se marca como leído sin el setter del dominio. Aceptar/Rechazar dejan la tarjeta en «Enviando…» hasta `remove_contract_offer`.
- **Aviso emergente:** sale con el color y la letra de su app (Crews o Chateo) y al pulsarlo abre esa app. No sale si el celular está silenciado u oculto, ni si esa misma app ya está abierta. Dura `banner_duration` (3 s `# PROVISIONAL (R5)`).
- **Sonido:** `notification_sound` sigue **vacío a propósito** hasta que R5 cierre la licencia de audio (#16 / #25).
- **Moneda:** `currency_prefix = "$ "` `# PROVISIONAL (R5: nombre de la moneda)`.

## ScrollTok y Stopify (#16)

- **ScrollTok:** parado muestra un clip atenuado y el botón amarillo «Empezar a scrollear» → `scrolltok_start_requested` (queda «Cargando…» hasta `set_scrolltok_active(true)`). En marcha: barra de progreso del clip, avance solo cada `clip_seconds` (5 s `# PROVISIONAL (R5)`), rueda / flecha abajo / deslizar hacia arriba pasan al siguiente, contador «Llevas N» y columna lateral como la del feed real (avatar, me gusta, comentarios, guardar y compartir con su cantidad, disco de música). No hay botón «Parar»: salir de la app (Atrás / Inicio / Cerrar) emite `scrolltok_stop_requested` (una sola vez por sesión). Los clips son relleno satírico original dibujado con formas `# PROVISIONAL (R5: contenido de ScrollTok)`. Sin efectos: la dopamina es de R2.
- **Stopify:** lista de las canciones recibidas (el stub manda cinco «Relleno n»), fila actual en verde con «Sonando/Pausa» y barra inferior con ecualizador solo visual y botón reproducir/pausar. Toda pulsación solo pide (`stopify_play_requested(i)`, `stopify_pause_requested()`) y espera `set_stopify_state`. Un índice fuera de la lista se muestra como «ninguna» con aviso.
- **Sin audio:** el celular no reproduce nada. Cuando R5 apruebe la licencia (#25), R1 reproduce la canción al recibir `stopify_play_requested` y la detiene con `stopify_pause_requested`.

## Navegación

- Atrás / `ui_cancel` / `ui_back`: desde una app vuelve al inicio; desde el inicio emite `phone_close_requested`.
- Cerrar: emite `scrolltok_stop_requested` (si ScrollTok estaba activo) y luego `phone_close_requested`.
- La navegación no emite señales; el estado del dominio (silenciado, leídos) solo cambia cuando R1 llama al método.

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_phone.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_chat_apps.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/phone/tests/test_scrolltok_stopify.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/_stubs/tests/test_phone_state_stub.gd
```

## Íconos

Las cuatro fichas se dibujan con formas (sin imágenes externas). Son parodias genéricas de apps de ficción del GCD; no usan logotipos reales.
