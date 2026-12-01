# Cómo mover y ajustar cosas desde el editor de Godot

Todo lo que se coloca a mano se hace en la vista 2D del editor, sin tocar código. Esta guía dice **qué nodo mover o qué propiedad
cambiar** para cada tipo de cosa, y qué calcula el juego solo al ejecutar.

## 1. Mover cosas de sitio

| Qué | Cómo moverlo |
|---|---|
| Personaje jugable (Elliot, Jhon, Thomas), enemigo, NPC, aldeano, animal | Selecciona el **nodo raíz** (el que aparece en la escena del nivel, ej. `NPC_Mama`, `Perro`, `Wolf1`) y arrástralo, o edita `Position` en el Inspector. |
| Zona de conversación de un NPC | Selecciona su `CollisionShape2D` (hijo del NPC) y muévelo o cambia su radio. Ya no hace falta que toque exactamente los pies del jugador: el juego deja un margen vertical (`interaction_vertical_slack` en el NPC, 320 px por defecto). |
| Carteles, objetos recogibles, disparadores de texto (`StoryTrigger`) | Mueve el nodo (es un `Area2D`) y su `CollisionShape2D`. Los disparadores también tienen `vertical_slack`. |
| Obstáculos de salto, vallas | Mueve el nodo raíz. |

**Si el nodo que quieres mover es hijo de una escena instanciada** (por ejemplo el `Motion` de un NPC dentro del nivel): clic
derecho sobre la instancia en el árbol de escena → **Hijos editables**. Sin eso solo puedes seleccionar la raíz.

### Posición de Elliot y de los aliados al empezar

En el **primer tramo de cada escena** el juego respeta exactamente donde pongas a Elliot, Jhon y Thomas en el editor: nada los recoloca.
Hay una casilla en el nodo raíz del nivel (`level.gd`):

* **`auto_place_party`** = desactivada (por defecto): manda el editor. Actívala si quieres que el juego recoloque siempre a Elliot al
  inicio del tramo y a los aliados junto a él.
* `snap_actors_to_path` = desactivada: NPC y enemigos tampoco se pegan al camino; se quedan donde los pongas.

Dos excepciones que no se pueden editar a mano, porque tu posición del editor no corresponde al sitio donde se entra:
tramos que empiezan **a mitad de la escena** (ej. "El rastro de las flores") y **llegadas desde otro tramo** al volver atrás.
Ahí el juego coloca a Elliot en la entrada y a los aliados detrás de él, sobre el camino. Los puntos de inicio de esos tramos
están en `GameSession.PARTS` (`start`).

Elliot siempre queda apoyado sobre la franja del camino (`WalkablePath`): puedes cambiar su X, pero su Y se ajusta al suelo.

## 2. Tamaño y apoyo en el suelo

**El tamaño, la posición de los pies y el movimiento se manejan en el editor, no en el código.** El juego NO mide los dibujos
ni corrige nada cuadro a cuadro: aplica los números del Inspector tal cual, iguales en todos los cuadros de cada animación.
El movimiento es el que está dibujado en la hoja, y la velocidad es la de los FPS del panel SpriteFrames (también el salto).
Vale igual para jugables, NPC, enemigos, aldeanos y animales:

1. Selecciona el nodo de animación (`AnimatedSprite2D` en jugables, `Visual` en enemigos, `Motion` en NPC, `Sprite` en aldeanos).
2. En el Inspector, haz clic sobre el recurso **Sprite Frames** (es un `CharacterFrames`): se despliegan sus propiedades.
3. Cambia:
   * **`sprite_scale`**: tamaño del personaje entero. Subirlo o bajarlo agranda o achica TODAS sus animaciones a la vez.
   * **`animation_scale`**: tamaño de cada animación respecto a `sprite_scale` (1 = igual). Si en una acción el personaje se
     ve más chico o más grande que caminando (porque esa hoja se dibujó a otra escala), cambia SOLO su número.
     Ej. Jhon: `"kick": 1.231` (su hoja de patada está dibujada más chica, así que se agranda en la patada).
   * **`animation_feet`**: píxel de la hoja, dentro de un cuadro (contado desde la esquina superior izquierda del cuadro),
     donde están los pies en cada animación. Ese punto se apoya en el suelo. Si una animación se ve flotando, **sube la Y**;
     si se ve hundida, **bájala**. La X centra al personaje.
   * **`frame_feet`**: lo mismo que `animation_feet`, pero **cuadro por cuadro** (nombre → lista de Vector2, uno por cuadro).
     Solo para animaciones donde el cuerpo baja al suelo (`death`) o cuyos cuadros están recortados de distinto tamaño
     (ej. el lobo `Wolf1`). Si una animación está aquí, manda sobre `animation_feet`. Así el enemigo muerto queda tendido
     en el suelo y no flotando.
   * **`animation_offset`**: corrimiento fino en píxeles de pantalla por animación (X positivo = hacia donde mira).
   * **`knockdown_frame`**: cuadro de `death` donde el personaje queda en el suelo al caer por un golpe fuerte (-1 = la mitad).
   * `character_height` es del sistema antiguo y solo se usa si `sprite_scale` vale 0.

**Regla práctica:** animaciones cortadas de la **misma hoja** que `walk` llevan `animation_scale` = 1 (están dibujadas a la misma
escala). Solo una hoja distinta (otro dibujo, otra resolución) necesita un número propio; compáralo mirando el tamaño de la
cabeza contra `walk`, no la altura (una pose agachada o en carrera es más baja sin ser más chica).

El panel **SpriteFrames** de abajo sigue funcionando igual para agregar o quitar cuadros y cambiar los FPS. Si agregas una
animación nueva, agrégale también su número en `animation_scale` (si no, usa 1) y sus pies en `animation_feet` (si no, el
centro de abajo del cuadro).

Excepciones por instancia (un mismo personaje con otro tamaño solo en un lugar):

| Qué | Propiedad |
|---|---|
| Enemigo más grande que los de su especie (p. ej. el lobo gigante) | `size_multiplier` (también agranda su alcance y su radio de detección) y `health_multiplier` en el nodo raíz del enemigo. |
| NPC más chico o grande solo en una escena (p. ej. Stephy lejana entre las casas) | `standing_height` en su nodo **Motion** (0 = usa el del SpriteFrames). |

**Combate en grupo (3 contra 1):**

| Qué | Propiedad |
|---|---|
| Distancia a la que Jhon/Thomas se plantan frente a un enemigo (crece sola con enemigos grandes) | `companion_min_engage_distance`, `companion_engage_gap` en el nodo raíz del aliado. |
| Puesto de cada aliado: uno rodea al enemigo (lado contrario a Elliot) y otro queda del lado de Elliot | `companion_flank`, `companion_engage_y_offset` en el aliado. |
| Que un golpe del enemigo alcance a una sola víctima y reparta los ataques entre los tres | `single_target_attacks`, `rotate_targets` en el nodo raíz del enemigo. |
| Que el grupo se dibuje delante de un enemigo grande cuando están casi en la misma línea | `party_depth_bias` en el nodo raíz del nivel. |

**Control total a mano:** en NPC (`Motion`) y en aldeanos/animales hay una casilla **`manual_placement`**. Márcala y el script
deja de tocar la posición y la escala de ese nodo, en el editor y en el juego: lo colocas y escalas tú.

## 3. Ver y elegir animaciones

1. Selecciona el nodo `Motion` (NPC) o `AnimatedSprite2D` / `Visual` / `Sprite` (personajes, enemigos, aldeanos).
2. Abajo se abre el panel **SpriteFrames**: a la izquierda están **todas** las animaciones (idle, walk, run, talk, hurt, death…).
   Las que aparecen vacías son ranuras sin dibujo todavía.
3. Haz clic en una animación y pulsa ▶ para verla. El script ya no la reinicia a *idle* en el editor.
4. Para añadir dibujos: arrastra imágenes o una hoja de sprites a esa animación.
5. **Repetir o no (bucle):** en el panel SpriteFrames, con la animación elegida, el botón de bucle (flechas en círculo, junto a la
   velocidad FPS) decide si al llegar al último cuadro vuelve a empezar. `walk`, `run`, `idle` y `talk` deben tener el bucle
   activado; golpes, salto y muerte no. La velocidad (FPS) de cada animación también se cambia ahí.

Si una animación está vacía el juego usa la siguiente de la lista (ej. `run` → `walk` → `idle`), así que no se rompe nada.

## 4. Lo que el juego recalcula al ejecutar (no se edita a mano)

* Zonas de golpe y de daño de los enemigos (`Hurtbox`, `Hitbox`, `DetectionArea`) se ajustan al tamaño visible al cargar el nivel.
* Las posiciones de los acompañantes al empezar un tramo (junto a Elliot, sobre el camino).
* Los límites de cámara de cada tramo (`GameSession.PARTS`).

## 5. Dónde están las cosas

* Niveles: `scenes/levels/cuento1_escena1..4.tscn`.
* Personajes y NPC: `scenes/characters/{player,enemies,npc,pueblo}/`.
* Animaciones (SpriteFrames): `assets/characters`, `assets/enemies`, `assets/npc`.

## 6. Cinemáticas

Las cinemáticas (intro y final del Cuento I) son escenas que muestran **planos** en orden, con fundido, texto de narración y,
opcionalmente, sonido y un zoom lento. Se editan desde el Inspector, sin código.

* **Intro:** `scenes/cinematics/intro.tscn`. Se ve al pulsar *Iniciar partida* y al terminar abre `cuento1_escena1`.
  Para quitarla: en `scenes/main_menu.tscn`, nodo raíz `MainMenu`, desmarca **`play_intro`** (o cambia `intro_scene`).
* **Final:** `scenes/cinematics/final.tscn`. Se ve al cruzar la salida de `cuento1_escena4` y al terminar abre `chapter_end`.
  Para quitarla: en `cuento1_escena4.tscn`, nodo `ChapterExit`, cambia `next_scene_path` a `res://scenes/levels/chapter_end.tscn`.

### Despertar de Elliot (inicio del juego)

Al terminar la intro, `cuento1_escena1` empieza con Elliot tendido en el suelo del pueblo: despierta y se levanta
(animación `wake_up`), mira a su alrededor (`look_around`) mientras la cámara pasa por los aldeanos, la cámara se abre y
dice "¿Dónde... estoy?". Entonces el jugador toma el control. Se ve una vez por partida y se salta con Interactuar o Pausa.

* Nodo **`DespertarElliot`** en `cuento1_escena1.tscn` (script `wake_up_intro.gd`). En el Inspector: `enabled` (desmárcalo
  para quitarlo), `lie_still_time`, `look_targets` (qué muestra la cámara, en orden), `pan_time`, `hold_time`, `wake_zoom`,
  `look_zoom`, `focus_height` y `closing_lines` (lo que dice al final).
* Las animaciones `wake_up` y `look_around` están en el SpriteFrames de Elliot (hechas con AutoSprite); FPS y bucle se
  cambian en el panel SpriteFrames.

### Editar los planos

1. Abre `intro.tscn` o `final.tscn` y selecciona el nodo raíz.
2. En el Inspector, despliega **`shots`**: cada elemento es un plano (`CinematicShot`). Haz clic en uno para ver sus propiedades:
   * **Imagen:** `frames` (animación SpriteFrames, sale de un GIF) o `still` (imagen fija). `fit`: *Cubrir pantalla* o *Contener*.
     `fps_override` (0 = la velocidad del GIF), `loop_frames`.
   * **Tiempo:** `duration` (segundos, 0 = automático), `fade_in`, `fade_out`.
   * **Texto:** `text` (narración, admite varias líneas), `text_position` (abajo, centro, arriba),
     `text_speed` (letras por segundo; 0 = aparece entero con un fundido), `text_delay`.
   * **Sonido:** `audio` (voz o efecto del plano), `audio_volume_db`, `stop_audio_at_end`.
   * **Movimiento (Ken Burns):** `ken_burns`, `zoom_from` / `zoom_to`, `pan_from` / `pan_to` (píxeles).
3. Para añadir un plano: botón **Añadir elemento** en `shots` → *Nuevo CinematicShot*. Se pueden arrastrar para cambiar el orden.

En el nodo raíz también están `next_scene` (escena al terminar), `music`, `ambience_profile`, `skippable`, `hold_to_skip`,
`text_size` y `edge_strength` (marco de tinta). La **música** (`music`) suena durante toda la cinemática y se apaga con un
fundido al terminar. Ahora: intro = `music_forest.wav`, final = `music_corrupted.wav` (de `assets/audio/original/`); para usar
otra pista, arrástrala a `music`.

**Controles del jugador:** tocar *Aceptar* (Enter, Espacio, E; A o B en el mando) completa el texto o pasa al plano siguiente.
Mantenerlo apretado o pulsar **Esc / Start** salta la cinemática entera.

### De GIF a animación

Godot no carga GIF animados, así que se convierten en PNG:

1. Copia los GIF en **`assets/cinematicas/raw/`** (p. ej. `caperucita_comiendo.gif`, `lobo.gif`, `caperucita_chimenea.gif`).
2. Desde la carpeta del proyecto ejecuta (hace falta Python 3 y Pillow: `pip install Pillow`):

   ```
   python tools/gif_to_frames.py
   ```

   Opciones: `--max-size 1280` reduce los GIF muy grandes; `--loop` / `--no-loop` fuerza que se repita o no.
3. Cada GIF queda en `assets/cinematicas/<nombre>/frame_000.png, frame_001.png...` y en un
   **`assets/cinematicas/<nombre>/<nombre>.tres`** (SpriteFrames con la velocidad del GIF). Vuelve a Godot para que importe los PNG.
4. Arrastra ese `.tres` a la propiedad **`frames`** del plano. Si el plano tenía `still`, ya no hace falta (manda `frames`).

Si cambias un GIF, vuelve a ejecutar el script: reemplaza los cuadros de esa carpeta.

## 7. Sonidos de ambiente

Cada escena usa un **perfil de ambiente** (propiedad `ambience_profile` del nodo raíz del nivel):

| Escena | Perfil |
|---|---|
| `cuento1_escena1` | `resources/audio/forest.tres` |
| `cuento1_escena2` | `resources/audio/forest_edge.tres` |
| `cuento1_escena3` y `cuento1_escena4` | `resources/audio/corrupted_forest.tres` |

Los tres perfiles ya traen lluvia (`lluvia_loop.wav`), truenos (`trueno_01..03.wav`) y aullidos (`aullido_01..03.wav`) de
`assets/audio/ambiente/`. **Son sonidos sintetizados provisorios**: para usar grabaciones reales, reemplaza esos archivos por otros
con el mismo nombre, o asígnalos en el perfil.

* La **lluvia suena solo donde llueve en pantalla** (zonas `rain_zones` del nodo raíz del nivel) y con la misma intensidad;
  fuera de esas zonas no suena. Con lluvia fuerte caen **truenos** al azar con un relámpago. Para que llueva (y suene) en todo
  un nivel sin zonas, marca `rain_everywhere` en el perfil.
* El bucle base (`loop`, el viento de `assets/audio/original/wind_0X.wav`) suena siempre, bajo; su volumen es `volume_db`.
* Un aullido puntual en un momento de la historia: en el nodo de la conversación (`story_trigger.gd`), propiedad **`sound`**
  (ej. `S3_Aullido` en la escena 3).

1. Copia los sonidos en **`assets/audio/ambiente/`** (`.ogg` recomendado para bucles; también `.wav` o `.mp3`).
2. Abre el perfil (doble clic en el `.tres`) y, en el Inspector, rellena los grupos nuevos:
   * **Viento:** `wind_loop` y `wind_volume_db`.
   * **Lluvia:** `rain_loop`, `rain_volume_db`, `rain_everywhere`, `thunder` (lista de truenos), `thunder_min_interval` /
     `thunder_max_interval`, `thunder_volume_db`.
   * **Aullidos:** `howl` (y más en `howl_variants` para que no se repita siempre el mismo), `howl_min_interval` /
     `howl_max_interval` (segundos entre aullidos, al azar), `howl_volume_db`, `howl_pitch_variation`.
3. Los bucles se repiten solos (no hace falta marcar *loop* al importar). Todo suena en el bus **Ambient**, que se regula
   con el volumen de "Ambiente" de las opciones.

Lo que se deja vacío no suena y no da error. Una cinemática puede usar su propio perfil (propiedad `ambience_profile` del
CinematicPlayer), por ejemplo uno con aullidos y lluvia para la intro.

## 8. Cuento II · Hansel y Gretel

Escenas: `scenes/levels/cuento2_escena1.tscn` (casa del leñador), `cuento2_escena2` (bosque y casa de dulces) y la casa
por dentro:

```
Sala (cuento2_escena3) ──puerta 2 (E)──> Pasillo (cuento2_pasillo) ──puertas 1-4 (E)──> Cuartos (cuento2_cuarto1..4)
   │  (al volver del pasillo se aparece frente a su puerta; de un cuarto, frente a la puerta de ese cuarto)
   └──derecha──> Cocina (cuento2_escena4) ──derecha──> Mazmorra con la jaula (cuento2_mazmorra)
                     ▲ al liberar a Hansel: la vieja, Gretel y Hansel están aquí → juego de la mesa → pelea
                     └─ al vencerla ──> La salida (cuento2_final): el padre, el terremoto, todo negro ──> fin de capítulo
```

* **Living-comedor (sala, `cuento2_escena3.tscn`):** fondo `assets/escenas/cuento2/living_comedor.png`. La puerta al
  pasillo (`PuertaPasillo`, con E) está en el arco de la izquierda, y el punto de llegada `DesdePasillo` frente a ella. El
  suelo de esta imagen está más arriba: su WalkablePath va de 185 a 262. Los dulces de las mesas pintadas (`PastelMesa`,
  `BollosMesa`...) se comen con E.
* **Tarjetas de los mapas:** `assets/ui/kit/mapa_cuento1..9.png` (251 x 275, el marco abajo). El recorrido dorado sigue
  el camino punteado de cada tarjeta: sus puntos están en `story_tile.gd` (PATHS, por cuento). Si cambias una tarjeta,
  ajusta esos puntos.
* **Gretel** está en la cocina desde el principio (cocinando para la vieja, como dice Hansel en la jaula). La vieja y
  Hansel aparecen en la cocina después de abrir la jaula.
* **Comida que se usa en el lugar (food_item.gd):** dulces sobre las mesas (mesa de trabajo de la cocina, mesitas de la
  sala, el pasillo y los cuartos). Junto a uno, E: Elliot lo come y recupera lo de su objeto (`item_id`, ver
  StoryItems: vida, cansancio, miedo). Si no le hace falta, se lo guarda en la mochila. Los frascos, panes y leche sueltos
  (story_pickup) van a la mochila al pasar sobre ellos.
* **Juego de la mesa (cocina, `MesaBanquete`):** la vieja pide la mesa puesta "como está escrito en la pared" (nodo
  `Receta`). Es una cerradura de combinación con los pasteles: solución pastel de pisos → cerezas → torre de bollos →
  bocaditos. Los platos están siempre sobre la mesa (`Mesa/Plato1..4`); al resolverla empieza la secuencia `Pelea`.
* **Secuencias de la cocina:** `Banquete` (empieza sola al entrar con la bandera `hyg_jaula`) y `Pelea` (empieza al poner
  la mesa: bandera `hyg_banquete`; su último paso PELEA despierta a la vieja).
* **Final (`cuento2_final`, secuencia `Salida`):** pasos TEMBLOR (fuerza en `zoom`), CAER (cada personaje), FUNDIDO_NEGRO
  y VIAJAR (al fin de capítulo). Para cambiar quién cae o el texto, edita los pasos en el Inspector.
* **Enemigos que patrullan:** `patrol_range` (px a cada lado de donde lo pusiste), `patrol_pause` y `patrol_speed_factor`
  en el Inspector de cada enemigo. 0 = se queda quieto en reposo. Los jefes no patrullan.
* **Recortes de periódico (cuartos 2 y 3):** historias de los protagonistas, no del cuento. Los textos son provisionales:
  cámbialos en el Inspector (`Periodico1`, `Periodico2`, propiedad `lines`).
* **Sonido:** el cuento II usa `resources/audio/hyg_forest.tres` y `hyg_house.tres` (sin aullidos).

Los tramos que se ven en el mapa están en `GameSession.PARTS` con `"story": 2` (el pasillo y los cuartos no salen en el mapa).

* **Puertas:** son salidas (`level_exit.gd`) con `interact_to_enter` = se cruzan con E; `door_hint` = el texto de ayuda.
  `arrive_at` = nombre del punto de llegada (un Marker2D) en la escena de destino y `arrive_facing` = hacia dónde mira el
  grupo al llegar. Para mover dónde aparece Elliot, arrastra el Marker2D (ej. `DesdePasillo` en la sala).
* **Aparecer según la historia (`Historia`, flag_gate.gd):** en la cocina, la vieja, Gretel y Hansel solo aparecen con la
  bandera `hyg_jaula` (Hansel liberado); en la sala, Gretel desaparece con esa misma bandera.
* **Objetos golpeables (breakable_prop.gd):** la mesa, los pasteles, frascos, sacos... de la cocina y los cuartos. Al
  golpearlos se sacuden y se corren; con `hits_to_break` golpes se rompen y sueltan `drop_item` (comida o poción). La mesa
  tiene `breakable` desmarcado: solo se mueve. Las imágenes están en `assets/props/hyg/cocina/`.
* **Cámara en las conversaciones:** solo se acerca en los encuentros con enemigos (`focus_node` / `focus_speakers` del
  story_trigger o el paso CAMARA de una secuencia). Si alguna vez quieres acercar la cámara a un NPC, existe el nodo
  `dialogue_focus.gd` (no está puesto en ninguna escena).
* **Fin del cuento:** el nodo `E4_Final` de la cocina (diálogo al vencer a la vieja) tiene `next_scene_path` = el fin de
  capítulo. Al terminar el cuento I, el fin de capítulo ofrece
**"Continuar · Cuento 2"**; desde el mapa de cuentos también se entra (pulsa la tarjeta del cuento II).

* **Intro de Caperucita desactivada:** menú principal (`main_menu.tscn`) → Inspector → `play_intro`. Márcalo para volver a verla.
* **Personajes:** NPC en `scenes/characters/npc/hyg/` (Madre, Padre, Hansel, Gretel, Vieja, Mara); enemigos en
  `scenes/characters/enemies/hyg/` (Cuervo, MonstruoBosque, Muneca01/03/04, Bruja). Sus animaciones son CharacterFrames
  normales (`assets/npc/hyg/*.tres`, `assets/enemies/<Nombre>/*-actions.tres`): tamaño y pies en el Inspector, como el resto.
  El ataque de cada enemigo usa 4 cuadros (preparación, carga, golpe, vuelta): cámbialos en el panel SpriteFrames.
* **La vieja (jefa):** nodo `Bruja` de la escena 4. `transform_at` = vida a la que se transforma, `monster_frames` = animaciones
  del monstruo (incluye `transform`, hecha con el GIF), `transform_lines` = lo que se dice al transformarse,
  `damage_taken_scale` / `max_health` (en HealthComponent) = dificultad, `arena_min_x` / `arena_max_x` = el "ring".
* **Niño y perro (cuento I, escena 1):** el perro juega con el niño gracias a `follow_node` (a quién persigue) y `follow_gap`
  en el Inspector del perro. Cualquier aldeano o animal puede seguir a otro igual.

### Escenas guionizadas (ScriptedSequence)
Nodos `Prologo` (escena 1) y `LlegadaCasa` (escena 2). Son listas de pasos en el Inspector (`steps`): cada paso tiene una
**acción** (DECIR, CAMINAR, CORRER, ESPERAR_LLEGADA, MIRAR, ESPERAR, OCULTAR, MOSTRAR, CAMARA, CAMARA_JUEGO, ANIMACION, BANDERA,
APARECER_GRUPO, TITULO) y sus datos (actor, líneas, x de destino, segundos, zoom...). Para agregar un paso: en `steps`, "Añadir
elemento" → Nuevo SequenceStep. Las rutas se escriben desde la secuencia (`../Padre`).
* `start_on_ready` = empieza al entrar; si no, cuando Elliot pasa `start_at_x` (y no hay enemigos vivos a menos de `clear_radius`).
* `hide_party` = el grupo no se ve hasta el paso APARECER_GRUPO (el prólogo de la familia, sin protagonistas).
* Se ve una vez por partida; Pausa/Esc la salta (los pasos restantes se aplican al instante).

### Puzles (CombinationLock)
`PuertaDulces` (escena 2) y `CandadoJaula` (escena 3). Todo en el Inspector: `symbol_textures` / `symbol_names` (las imágenes de
las ruletas), `solution` (índice de la imagen correcta en cada ruleta, de izquierda a derecha), `instructions` (el acertijo),
`success_lines`, `exit_path` (salida que se abre), `blocker_path` (lo que deja de bloquear), `reveal_nodes` / `hide_nodes`.
* Puerta de dulces: harina → pastel → cerezas → carne (el poema de glaseado de la puerta).
* Jaula: trenzas → gorra → encaje → cascabeles (las 4 páginas del diario repartidas por los cuartos; la "melena" es un despiste).
Las imágenes actuales son provisionales (recortes de la hoja de repostería y de las muñecas de referencia) en
`assets/ui/acertijos/hyg/`: reemplaza los PNG con el mismo nombre y se actualizan solos.
