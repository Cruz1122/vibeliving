# Manos y objetos en primera persona

Abre [`preview.tscn`](preview.tscn) en Godot y ejecuta la escena con **F6**. Pulsa **0** para las manos vacías, **1** para SpeedMin, **2** para las papas, **3–5** para los celulares, **6–8** para los vapeadores, **9** para la caja de muebles y **G** para el mando de Waste Station. Pulsa **F** para usar lo equipado, **L** para alternar la manga larga (solo en esta vista previa; en la partida la linterna es una app del celular) y **M** para mirar con el ratón.

Con un celular equipado, **F** en la vista previa (en la partida, **E**) lo acerca a la cara y abre ScrollTok. Mueve la rueda **hacia abajo** para pasar al siguiente video y **hacia arriba** para volver al anterior. El clip y su propio audio se repiten hasta que cambies de video. Vuelve a usar el objeto para bajar el celular. Cada tanda barajada incluye todos los clips una vez. Al avanzar a contenido nuevo, pasan al menos diez videos entre dos apariciones del mismo clip. Consulta sus [fuentes y créditos](scrolltok/CREDITS.md).

Mantén pulsado **E** en la partida (**F** en la vista previa) con SpeedMin o un vapeador para prolongar el gesto. Al soltar, el objeto baja. Una inhalación más larga produce una nube más grande al exhalar.

Los sonidos de las papas, la lata, el vapeo, la caja y el mando se sintetizaron para el proyecto. En la partida, **E** usa las papas, SpeedMin o el vapeador comprado que tengas seleccionado en la barra rápida. Colocar una estación en una ranura de oficina reproduce la animación de la caja. Al comprar la Waste Station en Ntronix, aparece sobre el mueble de la casa. Acércate y pulsa **E** para tomar el mando y elegir un juego.

La primera vez que usas las papas, la bolsa se deforma al tirar del sello y se abre al desprenderse la tira. La mano derecha recoge tres papas desde arriba y se las lleva a la boca. Si cambias de objeto y vuelves a las papas, la bolsa sigue abierta durante la sesión de prueba.

Instancia [`viewmodel.tscn`](viewmodel.tscn) bajo la cámara del jugador. Desde el controlador de inventario, llama a `equip(&"phone_tier2")` y a `use_equipped()` desde la acción que corresponda. `equip(&"hands")` vuelve a las manos vacías, y `toggle_equip(id)` hace lo mismo si `id` ya está equipado. Configura `long_sleeves` según el atuendo del jugador. Los identificadores de los objetos coinciden con los nombres de los archivos en [`models/`](models/).

El `Rig` sigue a la cámara del jugador. Las manos y los objetos se dibujan en el mismo `World3D` que el escenario y reciben sus luces, sombras y ambiente. Las copias de los materiales usan `fov_override` para conservar el encuadre en primera persona y `z_clip_scale = 0.3` para mantener las manos delante de las paredes cercanas. El visor recibe sombras y deja la proyección de sombras al escenario y a los personajes del mundo.

Al correr, `fps_controller.gd` interpola el FOV configurado hasta `1.10×` y vuelve al soltar la tecla; `set_run_fov_active()` recibe la misma decisión que `set_running()` del visor. Las manos reproducen `locomotion/run`, un clip generado desde `idle` con 13 claves, vaivén alterno y un muelle amortiguado en el montaje para que el arranque y la parada no salten. Los objetos que no son manos solo balancean el montaje.

El resplandor solar de [`../../presentation/hud/sun_glare.tscn`](../../presentation/hud/sun_glare.tscn) se dibuja en pantalla cuando la cámara mira al sol. Se apaga de inmediato con paredes, techos o interiores mediante un rayo físico, y su intensidad sigue el ángulo y la energía del sol del shader del cielo.

Para el uso sostenido, llama a `use_equipped(true)` al presionar la acción y a `release_use()` al soltarla. `is_use_holding()` indica si de verdad hay una pose sostenida (solo Speedmin y vapeadores); el resto de los objetos termina su uso solo. Con el celular levantado, llama a `scroll_phone()` para avanzar el feed, a `scroll_phone(false)` para volver al video anterior y a `use_equipped()` para cerrarlo.

Cada `.blend` incluye una cámara y las pistas `equip`, `idle` y `use`. En el Editor NLA, activa la pista correspondiente en ambas muñecas y en los elementos animados del objeto para previsualizarla. Los `.glb` contienen los mismos clips para Godot.

## Linterna del celular

Con un celular equipado, la app **Linterna** del celular enciende y apaga la luz; sin celular no hace nada, y cambiar de objeto o guardar el celular la apaga. Es solo estado de ejecución: no se guarda en la partida. `viewmodel.gd` expone `toggle_flashlight()`, `set_flashlight()`, `is_flashlight_on()` y `get_flashlight()`.

La luz es un `SpotLight3D` (`PhoneFlashlight`) hijo de `Rig`, que sigue a la cámara del jugador y comparte su `World3D`, así que ilumina el mundo real. Está desplazada abajo y a la derecha del ojo, donde se ve el celular, y es blanco frío (~6000 K), con 38° de ángulo, 24 m de alcance y caída suave en el borde. Los objetos en mano van solos en la capa de render 20, que la linterna no ilumina, para que el celular no se bañe en su propia luz. Un punto emisivo (LED) aparece en la parte trasera del celular mientras está encendida. Las sombras de la linterna siguen el preset gráfico: se apagan con `shadow_quality` 0 (preset bajo) mediante `set_flashlight_shadows()`, que llama `session_flow.gd`. El clic reutiliza el cue `ui_click` del catálogo de audio.

En GL Compatibility cada malla recibe como mucho `max_lights_per_object` luces. El césped, el suelo y el cañón son mallas enormes que solapan todas las farolas del mapa, así que con el límite por defecto (8) la linterna no los iluminaba. `project.godot` sube `limits/opengl/max_lights_per_object` a 32 y `max_renderable_lights` a 64; `tests/integration/test_flashlight_world_lights.gd` vigila ese límite y que los shaders del terreno sigan sin `unshaded`.
