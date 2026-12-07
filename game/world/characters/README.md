# Modelos organizados y personajes modulares

La biblioteca está en [`game/world/`](../), una ruta relativa a la raíz del repositorio.

## Carpetas

- [`characters`](./) contiene maniquíes, ropa, pelo, lentes y personajes completos.
- [`environment`](../environment/) contiene el mapa y las edificaciones.
- [`furnishings`](../furnishings/) contiene muebles, decoración y equipamiento de tiendas.
- [`products`](../products/) contiene alimentos, tecnología y vapeadores.

## Empezar con un personaje completo

Abre uno de estos archivos en Blender.

- [`animated_modular_male.blend`](ready_to_animate/animated_modular_male.blend)
- [`animated_modular_female.blend`](ready_to_animate/animated_modular_female.blend)

Selecciona `Rig_Humano` en el Outliner. En Propiedades del objeto, abre Propiedades personalizadas.

| Selector | Hombre | Mujer |
| --- | --- | --- |
| Superior | 1–8 | 1–2 |
| Inferior | 1–8, pantalones | 1–8, pantalones adaptados. 9–10, faldas |
| Peinado | 1–6 | 1–6 |
| Lentes | 1–3 | 1–3, adaptados |

El valor 0 retira la pieza seleccionada. El cuerpo ajusta automáticamente la visibilidad de la piel cubierta por la ropa.

Para cambiar el tono de piel, selecciona la malla del cuerpo cuyo nombre termina en `Cambiar tono aquí` y cambia `Tono de piel` entre 1 y 5.

Para Godot, el personaje con esqueleto y todas sus prendas está exportado en [`rigged/`](rigged/) (ver su README).

## Variantes

Los superiores masculinos siguen este orden.

1. Camiseta básica.
2. Polo.
3. Camisa formal.
4. Sudadera con capucha.
5. Suéter.
6. Chaqueta.
7. Esmoquin con corbatín.
8. Camiseta deportiva.

Los superiores femeninos son camiseta básica y blusa de manga larga.

Los pantalones siguen este orden.

1. Jean azul.
2. Jean negro.
3. Chino beige.
4. Cargo verde.
5. Deportivo.
6. Formal gris.
7. Esmoquin negro a juego con el superior 7.
8. Pantalón marrón.

Las faldas son corte A y plisada. Los lentes son rectangulares, redondos y aviador.

| Valor de Peinado | Hombre | Mujer |
| --- | --- | --- |
| 1 | Rapado | Bob ondulado |
| 2 | Copete con raya | Ondas largas |
| 3 | Mullet degradado | Bob rizado |
| 4 | Rizos con degradado | Cola alta |
| 5 | Corte plano en corona | Dos moños con ondas |
| 6 | Entradas pronunciadas | Dos trenzas |

Los peinados individuales están en [`hair/men`](hair/men/) y [`hair/women`](hair/women/).

## Animación

La acción `Caminar` está activa. Reproduce la línea de tiempo para verla. Su ciclo abarca los fotogramas 1–24 a 24 fps. La acción `Reposo` está disponible en el selector del Editor de acciones.

El esqueleto tiene huesos para pelvis, columna, pecho, cuello, cabeza, clavículas, brazos, manos, muslos, piernas y pies. Los archivos de prendas individuales también llevan pesos y un esqueleto con los mismos nombres de huesos.

Se comprobaron las opciones de vestuario en las poses 1, 7 y 19 del ciclo de caminar, los pesos por vértice, las referencias a un único esqueleto y las posiciones deformadas de las mallas. El ajuste validado corresponde a estas proporciones y este ciclo de prueba.

## Usar piezas individuales

Los personajes completos permiten cambiar el vestuario mediante los selectores. Para añadir manualmente una pieza de un `.blend` independiente, importa su colección `Prenda · Modelo`, asigna el modificador Armature de sus mallas al `Rig_Humano` del personaje y emparéntalas a ese mismo esqueleto conservando su transformación. Luego puedes retirar el esqueleto importado de esa pieza.

Conserva el origen, la escala y los nombres de los huesos al combinar las piezas. Las prendas femeninas corresponden al maniquí femenino. Los pantalones y los lentes adaptados a la mujer ya están incluidos en su archivo completo.

Las previsualizaciones muestran los personajes vestidos durante la animación de caminar.

## Acabado de la ropa

Las diez prendas superiores usan una única malla continua derivada de la superficie del maniquí. Los cuellos, botones, bolsillos, corbatín y solapas del esmoquin están impresos en una textura de frente y espalda integrada en el archivo. Las camisas conservan los pesos del cuerpo para seguir sus movimientos.

Las imágenes de las camisas también están disponibles en [`textures/shirts`](textures/shirts/). La ropa usa sombreado suave sobre la malla base. Cada pantalón de corte recto tiene 304 triángulos, las faldas tienen 128 o 256 y las prendas superiores tienen menos de 1.000. Los hombros de los maniquíes, las prendas y sus esqueletos se ajustaron juntos.

## Revisión visual V3 · 18 de noviembre de 2026

Se reconstruyeron los dos cuerpos, las veinte prendas y los seis peinados. Cabeza con mentón, nariz y orejas; hombros integrados, silueta femenina diferenciada y cinco tonos de piel. Los detalles de las camisas y pantalones son texturas; no hay solapas ni botones flotantes. Las texturas están empaquetadas y disponibles en textures/shirts y textures/pants.

Los personajes completos incluyen la acción Sentarse (1–18 transición, 18–36 sentado), además de Caminar y Reposo. Las faldas usan pesos para pelvis y muslos y una máscara de piel cubierta. Se comprobaron todas las opciones en tres poses de Caminar, coordenadas finitas y pesos normalizados. Estas pruebas no sustituyen revisar las animaciones definitivas del juego, especialmente poses extremas y faldas.
