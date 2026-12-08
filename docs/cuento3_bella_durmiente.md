# Cuento III — La Bella Durmiente («Sol, Luna y Talía»)

## Escenas jugables (ya armadas)

**Inicio.** El Cuento II termina con el terremoto: todos caen desmayados. El Cuento III empieza ahí: pantalla negra con
una introducción corta y, al aclararse, Elliot, Jhon, Thomas y Stephy están tendidos en el bosque; se levantan y se
preguntan qué pasó (nodo `DespertarGrupo` en `cuento3_bosque.tscn`, script `scripts/systems/despertar_grupo.gd`; los
textos y quiénes están tendidos se editan en el Inspector).

A los cuartos se entra con **E** (o el botón de Interactuar del mando) por la puerta pintada en el fondo, y se sale por
esa misma puerta. Con todos los personajes se puede volver a hablar con E. Los enemigos son los guardias de este cuento
(Soldado y Soldado con escudo). Stephy acompaña el cuento (su historia está ligada a la lujuria); Mara no aparece.
Las banderas del progreso de este cuento empiezan con `bd3_`.

**El bosque y la casa de Talía**

| # | Escena (`scenes/levels/`) | Fondo | Qué pasa |
|---|---|---|---|
| 1 | `cuento3_bosque.tscn` | `bosque.png` | El grupo despierta del terremoto. Guardias |
| 2 | `cuento3_casa.tscn` | `casa_talia.png` | El gran señor y el bando contra el lino. Guardias. Puerta (E) al recibidor. A la derecha, el camino al castillo (se abre después de vencer al Rey) |
| 3 | `cuento3_recibidor.tscn` | `recibidor_talia.png` | Puertas: **comedor** (izq.), **hilandería** (medio), **dormitorio** (der., se abre después de la astilla). Derecho, la cocina. Aquí se cuentan los saltos de tiempo |
| 4 | `cuento3_comedor.tscn` | `comedor_talia.png` | La profecía; Talía en la ventana llama a la vieja. Mesa servida |
| 5 | `cuento3_hilanderia.tscn` | `hilanderia.png` | La hilandera, la rueca, **acertijos**; Talía se pincha |
| 6 | `cuento3_dormitorio.tscn` | `dormitorio_azul.png` | **1ª visita:** Talía dormida en su cama. Al salir: el rey de cacería la toma dormida y se va; nueve meses después nacen Sol y Luna |
| — | `cuento3_despertar.tscn` | `dormitorio_azul.png` | **2ª visita:** Talía despierta con Sol y Luna. Al salir: el rey vuelve. **3ª visita:** el Rey está ahí → **jefe: el Rey** (2 fases) |
| — | `cuento3_cocina_casa.tscn` | `cocina_real.png` (oscurecida) | La cocina de la casa: mesas con comida; años después, monteros |

**El castillo del rey** (al llegar, la reina ya mandó traer a los niños)

| # | Escena | Fondo | Qué pasa |
|---|---|---|---|
| 7 | `cuento3_camino.tscn` | `camino_castillo.png` | El rey dice tres nombres en sueños; la reina manda traer a los niños. Monteros |
| 8 | `cuento3_patio_castillo.tscn` | `patio_castillo.png` | Guardias; el portón (E) |
| 9 | `cuento3_recibidor_castillo.tscn` | `recibidor_castillo.png` | Tres puertas abiertas: **salón del trono**, **salón comedor**, **cocina** |
| 10 | `cuento3_trono.tscn` | `salon_trono.png` | El rey espera su cena; el secretario confiesa. Guardias |
| 11 | `cuento3_cocina.tscn` | `cocina_real.png` | **La reina da la orden** con Sol y Luna junto al fogón; el cocinero (se le puede hablar con E) explica la receta; **puzzle: la bandeja del rey**. Al armarla, esconde a los niños. La puerta del fondo da al patio |
| 12 | `cuento3_comedor_castillo.tscn` | `comedor_castillo.png` | El festín, cuando la bandeja está lista: «Come, que de lo tuyo comes». Después, por el borde derecho (pasillo de servicio) se va directo al patio de la hoguera |
| 13 | `cuento3_patio.tscn` | `patio_sol_luna.png` | Sol y Luna (caminando) escondidos junto a la leña; después del festín, Talía en la hoguera y **jefa: la Reina** (3 fases; en la 3.ª, la Reina transformada). **Desenlace:** llega el rey, el cocinero muestra a los niños, Sol y Luna caminan hasta su madre → fin del capítulo (secuencia `Desenlace`) |

Muebles y comida recortados en `assets/props/bella/` (rueca, banquete, cocina, accesorios, hoguera), a tamaño de los
personajes (mesas de unos 150 px de alto, sillas de unos 200; constantes al principio de las escenas en el generador).
Los guardias se agrandaron en sus SpriteFrames (`sprite_scale` de `soldado-actions.tres` y `escudo-actions.tres`).
Se armaron con `tools/generar_cuento3.gd`, pero desde ahora **se editan en el editor** (volver a correr el generador
reemplaza las escenas).

**Tamaño de los fondos:** las imágenes (2172 × 724 px) se muestran sin estirar, con la misma escala en ancho y alto
(× 1,10), como las salas del Cuento II.

Personajes: el Secretario (`scenes/characters/npc/bella/Secretario.tscn`) y el gran señor
(`scenes/characters/npc/bella/Senor.tscn`), recortados de sus retratos. El Rey es 1,35 veces más grande en su primera
fase y 1,6 en la segunda (`size_scale` de cada fase en `Rey.tscn`); en el castillo mide 380 px (`standing_height`).
## 1. La historia en su versión original

La versión escrita más antigua no es la de Perrault (1697) ni la de los Grimm (1812). Es **«Sole, Luna e Talia»**, de
**Giambattista Basile**, publicada en *Lo cunto de li cunti* (*El Pentamerón*), Nápoles, 1634–1636 (jornada V, cuento 5).
Resumen fiel, sin suavizar:

1. **La profecía.** Un gran señor tiene una hija, **Talía**. Los sabios y adivinos le anuncian que correrá un gran peligro
   por una **astilla de lino**. El padre prohíbe que entre en su casa el lino, el cáñamo o cualquier cosa parecida.
2. **La hilandera.** Ya crecida, Talía ve desde la ventana pasar a una **vieja que hila**. Nunca ha visto una rueca ni un
   huso. Curiosa, la hace subir, toma la rueca y empieza a estirar el hilo: una **astilla de lino se le clava bajo la uña**
   y cae al suelo como muerta.
3. **El abandono.** El padre, deshecho, la sienta en una **silla de terciopelo** bajo un dosel de brocado, en esa
   misma casa. Cierra las puertas y abandona la casa para siempre, para olvidar su desgracia. (En el juego la deja
   acostada en su cama, bajo el dosel.)
4. **El rey.** Tiempo después, un **rey** sale de cacería. Su **halcón** escapa y entra por una ventana de esa casa. El
   rey, buscándolo, entra y encuentra a Talía dormida. No logra despertarla. Encendido por su belleza, **la toma
   mientras duerme** (el texto dice que «recogió los frutos del amor») y luego se va a su reino y la olvida.
5. **Los gemelos.** Nueve meses después Talía, **siempre dormida**, da a luz a un niño y una niña: **Sol y Luna**. Dos
   hadas los ponen a su pecho. Un día uno de los bebés, buscando el pecho, **le chupa el dedo y le saca la astilla**.
   Talía despierta y se encuentra con dos hijos.
6. **El regreso.** El rey se acuerda de la aventura y vuelve. Encuentra a Talía despierta con los niños. Le cuenta quién
   es y lo que pasó; entre ellos nace un vínculo. El rey vuelve a su reino prometiendo volver.
7. **La reina.** La **esposa del rey** se da cuenta: el rey nombra a Talía, Sol y Luna incluso en sueños. Soborna al
   **secretario**, descubre la verdad y manda a buscar a los niños **en nombre del rey**. Ordena al **cocinero** que los
   mate y los guise para servírselos a su marido.
8. **El cocinero.** Al cocinero se le parte el corazón: **esconde a los niños** con su mujer y cocina en su lugar **dos
   cabritos**. La reina sirve el plato al rey y le dice: **«Come, que de lo tuyo comes»**.
9. **La hoguera.** Después la reina hace traer a Talía y manda encender una **gran hoguera en el patio** para quemarla.
   Talía le pide quitarse la ropa antes: se saca **una prenda tras otra**, y con cada una lanza un grito. El rey oye los
   gritos y llega.
10. **El final.** La reina le confiesa que le dio de comer a sus hijos. El rey ordena echarla a ella al fuego, y también
    al secretario. Va a castigar al cocinero, pero este le muestra que **Sol y Luna están vivos**. El rey lo premia,
    se casa con Talía y viven juntos.
    Moraleja de Basile: *«A quien tiene suerte, el bien le llega aunque duerma»*.

**Cómo encaja con Palimpsestos.** Igual que en los cuentos I y II, el juego muestra lo que las versiones posteriores
«rasparon»: Perrault cambió la violación por un beso y a la reina celosa por una suegra ogra; los Grimm cortaron todo
después del despertar. El abuso **se nombra y se juzga, nunca se muestra**: el narrador y los personajes lo llaman por
su nombre, en frases cortas, sin detalles.

## 2. Escenarios (imágenes ya ubicadas)

| Imagen (`assets/escenas/cuento3/`) | Imagen del autor | Dónde se usa |
|---|---|---|
| `bosque.png` | 01_Bosque | El bosque de los rosales (inicio) |
| `casa_talia.png` | 01_Bosque (2) | Afuera de la casa del gran señor |
| `recibidor_talia.png` | 03_Recibidor_Talia_sin_ventanas | Recibidor de la casa (tres puertas) |
| `comedor_talia.png` | 04_Comedor_Talia | Comedor: profecía y ventana |
| `hilanderia.png` | 05_Hilanderia | Hilandería: rueca y acertijos |
| `dormitorio_azul.png` | 06 Dormitorio real azul | Habitación de Talía (dormida; después con Sol y Luna) |
| `camino_castillo.png` | 07_Camino_Castillo | Camino al castillo |
| `patio_castillo.png` | 08_Patio_Castillo | Patio y portón del castillo |
| `recibidor_castillo.png` | 09_Recibidor_Castillo | Recibidor del castillo (tres puertas) |
| `salon_trono.png` | 10_Salon_Trono_corregido | Salón del trono |
| `comedor_castillo.png` | Salon Comedor Castillo | El festín |
| `cocina_real.png` | 12_Cocina_Real | Cocina real (y, oscurecida, la cocina de la casa) |
| `patio_sol_luna.png` | 13_Patio_Sol_y_Luna | La hoguera y la Reina |

Personajes ya preparados: Talía (`assets/characters/Talia/`), Hilandera, Cocinero, Sol y Luna, Secretario, Noble
(`assets/npc/bella/`), Rey (`assets/enemies/Rey/`), Reina (`assets/enemies/Reina/`), Soldado y Soldado con escudo,
y retratos de caballeros, ballestero, carcelero, verdugo, cuervo y lobo (`assets/enemies/bella_retratos/`).
La hilandera se sienta en el banquito de la rueca.

## 3. Puzzle 1 — La rueca de la hilandera (acertijos)

Junto a la rueca, **E** abre el acertijo (`scripts/systems/spindle_riddle.gd`, nodo `RuecaAcertijo` de
`cuento3_hilanderia.tscn`). Se juega así:

- **La hilandera** dice uno de los siete acertijos (marco gótico de la izquierda).
- **La rueca** (centro) tiene cuatro casillas con el dibujo de cada respuesta posible. Se gira con las flechas
  (teclado ← →, cruceta o palanca del mando, o tocando los botones) hasta dejar la respuesta arriba, bajo el puntero,
  y se acciona el hilado: **Hilar** (E, Enter, el botón de Interactuar del mando o el botón en pantalla).
- **Correcto:** un hilo sale de la rueca hacia el telar (derecha), se ve la lámina del acertijo y el tejido suma un hilo.
- **Incorrecto:** el hilo se rompe, aparece la astilla ensangrentada, baja la vida, sube el miedo y se empieza de nuevo.
- **Tres aciertos seguidos:** el tejido se completa y sigue la historia.

Dibujos recortados de las hojas de recursos del autor en `assets/props/bella/acertijo/` (rueda, puntero, flechas,
placas, marco, telar, tejido de 0 a 3 hilos, hilo roto, astilla ensangrentada, `laminas/` y `iconos/`, un dibujo por
respuesta con el nombre de la opción: «Una astilla de lino» → `una_astilla_de_lino.png`). Todos se cambian en el
Inspector del nodo (grupos «Acertijos» y «Dibujos de la rueca»).

Los acertijos (se eligen tres al azar):

1. *«Tengo una rueda y no soy carro; tengo un pie y no camino; giro sin moverme y lo que toco lo vuelvo camino.»*
   → **La rueca.** (Opciones: rueca · molino · carreta · reloj)
2. *«Delgado en las puntas y panzón al medio, bailo colgado de un hilo y engordo mientras giro.»*
   → **El huso.** (huso · trompo · aguja · péndulo)
3. *«Fui flor azul en el campo; me golpearon, me peinaron y me tendieron al sol. Hoy soy pelo de vieja; mañana, tu
   sábana.»* → **El lino.** (lino · lana · seda · algodón)
4. *«Soy más pequeña que un grano de trigo y derribé a una dama; no tengo filo ni veneno: me escondí bajo una uña.»*
   → **La astilla de lino.** (astilla · espina · aguja · alfiler) — *Es la que cuenta el cuento: ¡el padre prohibió el lino,
   no las espinas!*
5. *«La vieja me tuerce, las Parcas me cortan; si me sigues, sales del laberinto.»* → **El hilo.**
   (hilo · cuerda · camino · cadena)
6. *«Soy hermano de la muerte y no mato; cierro los ojos sin quitar la vida; quien me tiene no sabe que me tiene.»*
   → **El sueño.** (sueño · noche · olvido · veneno)
7. *«El padre la prohibió en toda la casa, pero entró por la puerta del brazo de una vieja.»* → **La rueca**
   (rueca · muerte · carta · lluvia)

**Remate (fiel al cuento):** al acertar los tres, la vieja ofrece la rueca: *«Ahora hila tú»*. Talía la toma: no se puede
evitar, el cuento ya está escrito. Se clava la astilla y cae dormida. El grupo debe seguir solo.

## 4. Puzzle 2 — Los platos del cocinero (cocina)

Fiel a los puntos 7–8. La Reina ordena un plato. El cocinero, aterrado, pide ayuda para **cambiar el guiso sin que la
reina lo note**. Tres pasos (sistema de cerradura por símbolos, como «La mesa de la señora» del cuento II):

1. **Esconder a Sol y Luna**: llevarlos (objeto de la historia) hasta la mujer del cocinero, sin que los vea la guardia.
2. **Leer la orden de la Reina**, escrita por el **secretario** (pergamino en el salón): *«Los niños, tiernos, con laurel, al horno, con
   vino de la casa»*. El cocinero raspa «niños» y escribe encima «cabritos»: un palimpsesto que salva dos vidas.
3. **Armar el plato en la cocina**: elegir 4 ingredientes en orden (cabrito, laurel, horno, vino). Si se elige otro, el
   cocinero tiembla: *«Así no. Lo va a notar»*.

Éxito: el cocinero sirve el plato. Escena: la Reina en la mesa le dice al Rey *«Come, que de lo tuyo comes»*.

**Puzzle opcional 3 (patio): las prendas de Talía.** Ganar tiempo en la hoguera: Talía se quita **una prenda por grito**
(vestido de brocado, saya, corpiño, enaguas…). El jugador elige el orden según una pista; cada acierto suma segundos
hasta que llega el Rey. No muestra nada: la cámara se queda en el fuego y en la cara de la Reina.

## 5. Jefes (ya creados y probados)

Sistema nuevo: `scripts/characters/phased_boss.gd` + `scripts/characters/boss_phase.gd`. Cada fase se edita en el
Inspector del jefe (lista **phases**): vida en que empieza, nombre en la barra, animaciones, tamaño, tinte, color de la
transformación, humo, velocidad, daño, alcance, frase del narrador, diálogo y enemigos que llama. Toda transformación
se nota: aparta al grupo, tiembla, late de color, suelta humo, **crece de a poco**, destello y rugido.

### El Rey — 2 fases (`scenes/characters/enemies/bella/Rey.tscn`)
- **Fase 1 · EL REY, Señor de la cacería**: golpes de puño, patada, esquiva. Usa las hojas `rey-lujurioso-*`.
- **Fase 2 (50 % de vida) · EL REY LUJURIOSO, El que tomó lo que dormía**: se tiñe de carmesí, crece ×1,2, más rápido,
  más daño, embiste cada 2 ataques. Diálogo: el narrador desmiente las «palabras bonitas» del cuento; el Rey dice que
  todo lo que duerme en sus tierras es suyo; Elliot: *«Nada de lo que duerme te pertenece.»*
- **Falta para que se vea perfecto**: hojas propias del rey en su forma lujuriosa (y, si quieres, una animación
  `transform` como la de la bruja). Mientras no estén, la fase 2 usa las mismas hojas con tinte y más tamaño.

### La Reina — 3 fases (`scenes/characters/enemies/bella/Reina.tscn`)
- **Fase 1 · LA REINA, Esposa del rey** (retrato `reina-fase1-retrato.png`).
- **Fase 2 (66 %) · LA REINA DE LOS CELOS, Corona carmesí**: se tiñe de rojo, crece ×1,12 y **llama a su guardia** (un
  soldado y un soldado con escudo): *«¡Guardias! Traigan leña al patio…»*.
- **Fase 3 (33 %) · LA REINA DEVORADORA**: transformación larga con fuego y humo negro, crece ×1,45, mucho más fuerte.
  *«Come, que de lo tuyo comes… Ahora el fuego comerá de lo mío.»* (retrato `reina-fase3-retrato.png`).
- **Faltan hojas de combate**: hoy la Reina solo tiene `walk` y `talk` (ataca con el gesto de hablar). Para que
  pelee bien: golpe, herida, muerte y bloqueo para cada forma (normal, carmesí, monstruosa) y, si es posible, una
  animación `transform` entre fases.

### Enemigos comunes
- `Soldado.tscn` y `SoldadoEscudo.tscn` (este bloquea seguido), con todas sus animaciones.

### Animaciones de los personajes

Armadas con `tools/armar_animaciones.gd` desde las hojas de 5 × 5 del autor (mide los pies y deja a cada personaje
del mismo alto en todas sus acciones; después se ajusta en el Inspector del SpriteFrames):
Talía (hablar y caminar), el Secretario (hablar), Sol y Luna (caminar), la Reina transformada (caminar, golpe, patada,
muerte y hablar: es la forma de la 3.ª fase de la Reina) y el Rey (quieto y hablar, con la hoja `rey-talk.png`).
La lista de GIF de cierre de los cuentos II y III está en `docs/cinematicas_cierre.md`.
