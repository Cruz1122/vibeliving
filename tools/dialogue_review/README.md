# Revisión de diálogos

Escena de desarrollo para leer todas las bancas de diálogo sin recorrer el mapa.

## Cómo abrirla

- En el editor: abre `dialogue_review.tscn` y pulsa **F6**.
- Desde consola:

```powershell
godot --path . res://game/presentation/dialogue/review/dialogue_review.tscn
```

Con el ejecutable de Godot que uses normalmente. En Windows también sirve el `.exe` de consola.

## Qué muestra

- Las 22 bancas del catálogo: 12 clientes, 2 vendedores, 4 arquetipos de empleado y 4 peatones.
- Las 6 aperturas de cada banca, con la visita actual marcada con ▶.
- Todas las opciones del jugador y la respuesta del NPC.
- Un botón **Probar panel real** que abre el mismo `NpcTalkPanel` del juego, con sus opciones y su cierre con Esc.
- Un botón **Copiar banca** para pegar el contenido en un documento o en un chat.

## Controles

- ↑ / ↓: banca anterior / siguiente.
- ← / →: visita anterior / siguiente.
- Enter: abre el panel real.
- Esc: cierra el panel real o sale de la escena de revisión.

Esta escena no forma parte del juego: no toca sesión, HUD, reloj, misiones ni mundo.
