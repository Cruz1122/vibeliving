<div align="center">

<img src="game/presentation/menus/assets/vibeliving_logo.png" alt="VibeLiving" width="720">

<p><em>Estudiaste cinco años para terminar escribiendo prompts.</em></p>

</div>

**VibeLiving** es un simulador de gestión en primera persona para PC. Empiezas trabajando por tu cuenta con un portátil y una suscripción de IA fiada. Construyes aplicaciones para clientes, cobras tus entregas y decides cuánto reinvertir en equipos, herramientas y personal. Al crecer la empresa, las suscripciones se encarecen y las pantallas se llenan de botones. El producto que entregas sigue siendo, en esencia, el mismo.

## Historia

Acabas de graduarte de Ingeniería de Sistemas y consigues trabajo en BuroSoft. Allí dicen que son una familia, pero las horas extras no se pagan y una buena entrega solo te consigue más clientes para el lunes. Renuncias sin liquidación y vuelves a casa con ochenta lucas en rojo, un computador y la idea de trabajar para ti.

Tu primer encargo aparece en Mensajes, en el celular. Lo que empieza como un tablero hecho desde casa termina en reuniones con clientes, oficinas que equipar y un equipo que depende de que puedas pagarle. En la primera negociación conoces la historia de Simón, que se presenta como aserrador sin saber aserrar. El juego adapta *Que pase el aserrador*, de Jesús del Corral, y lleva el cuento a la mesa de reuniones. Para negociar plazos y condiciones, toca aserrar madera en un minijuego.

## Cómo se juega

1. **Consigue un encargo.** Abre **Mensajes** en el celular y revisa las ofertas. Acepta el proyecto, negocia cuando haya una reunión y fíjate en la fecha de entrega.
2. **Trabaja en el computador.** Pulsa **Enter** cuando el indicador pase por la zona marcada para avanzar el proyecto. Entrega desde **Mensajes** y cobra. Dormir en la cama termina el día y guarda la partida.
3. **Administra el ritmo.** Vigila la dopamina, el sueño, el estrés y la elucubración. Las jornadas largas, las notificaciones y las distracciones afectan cómo trabajas tú y cómo rinde tu equipo.
4. **Haz crecer la empresa.** Pasa de **Freelancer** a **Startup** y **Enterprise**. Abre oficinas, compra computadores en Ntronix, contrata desde Crews y delega tareas a medida que creces.

## Descargar y jugar

Descarga y extrae el ZIP de [VibeLiving v1.0.0 para Windows o Linux](https://github.com/Cruz1122/vibeliving/releases/tag/v1.0.0). Ejecuta `VibeLiving.exe` en Windows o `VibeLiving.x86_64` en Linux. Deja el archivo `VibeLiving.pck` junto al ejecutable.

| Acción | Tecla |
| --- | --- |
| Moverse y mirar | W, A, S, D y ratón |
| Correr y saltar | Mayús y Espacio |
| Interactuar | E |
| Usar o colocar el objeto seleccionado | F |
| Abrir el celular o el inventario | P o Tab |
| Elegir un acceso rápido | 1–4 |
| Pausar u ocultar una ayuda del tutorial | Esc o F1 |

## Ejecutar desde el código

El proyecto usa **Godot 4.7.2 estable** con el renderizador GL Compatibility. Instala Godot y déjalo en `PATH` o indica su ruta con `GODOT_PATH`. Abre `project.godot` y pulsa **F5** para llegar al menú principal. También puedes usar el lanzador desde la raíz del repositorio.

```bash
tools/run_game.sh
```

En Windows puedes usar `tools\run_game.cmd` o `tools\run_game.ps1`. Para probar directamente la oficina de Startup, pasa `res://game/app/office_playtest.tscn` al lanzador. Las opciones de GPU, los lanzadores y los pasos de exportación están en la [guía de herramientas](tools/README.md).

## Desarrollo

- `game/app/` conecta la sesión, el personaje y el resto del juego.
- `game/gameplay/` reúne las reglas de contratos, economía, empresa y bienestar.
- `game/world/` contiene los personajes y escenarios 3D. Las interfaces y cinemáticas están en `game/presentation/`.
- `game/content/` contiene los datos del juego. Las pruebas entre módulos están en `tests/integration/`.

```bash
python3 tools/validate_structure.py
python3 tools/validate_godot.py
```

El primer comando revisa la estructura del repositorio. El segundo importa el proyecto, abre escenas en modo sin interfaz y ejecuta las pruebas de Godot. GitHub Actions ejecuta estas comprobaciones con Python 3.12 y Godot 4.7.2 en `dev` y `main`. [Flujo de integración continua](.github/workflows/ci.yml)

Para contribuir, crea tu rama de trabajo desde `dev` y abre el PR hacia `dev`. `main` es la rama predeterminada de GitHub y la rama de publicación. Consulta la [guía de contribución](docs/git_and_github.md), la [arquitectura](docs/architecture.md) o el [concepto original del juego](docs/sources/vibeliving_game_concept.md).
