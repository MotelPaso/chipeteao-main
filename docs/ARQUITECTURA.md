# Arquitectura — dónde tocar cada cosa

Mapa de referencia por sistema: qué hace, archivos clave y cómo extenderlo. Regla general del proyecto: **el contenido son filas de catálogo** (Dictionaries const en `scripts/systems/catalogs/`) + una escena; casi nunca hace falta código nuevo por pieza de contenido. Los sistemas se comunican por **señales y grupos**, nunca por rutas de nodos entre escenas.

> **¿Solo quieres cambiar un valor** (un color, un daño, un texto, un tiempo)? Empieza por `docs/CAMBIOS-RAPIDOS.md`: dice en qué archivo o escena > nodo vive cada valor y qué propiedad tocar. Este documento explica **cómo funciona** cada sistema. Las reglas para trabajar con Claude en este repo están en `CLAUDE.md`.

Dos documentos que este mapa da por leídos:

- **`docs/GLOSARIO.md` es la ley de la terminología.** El juego está íntegramente en español latinoamericano (es-419). Toda cadena visible por el jugador sale de esa tabla; si añades contenido, extiende el glosario en vez de improvisar un término. Lo que **nunca** se traduce: `id` de catálogo, `node_name`, nombres de grupo, `StringName` (`&"..."`), rutas `res://`, claves de `SaveData` y todo `print()`/`push_warning()` — los soaks y este documento dependen de ellos en inglés. Los comentarios del código y los tooltips `##` del Inspector sí van en español (ver «Convenciones»).
- **`tools/verificar.sh` es la puerta de salida.** Import limpio + lint de catálogos + harness de UI + harness del selector + soaks de las tres arenas, de etapa y de co-op. Ver «Verificación» al final.

## Vista general de una partida

`scenes/ui/MainMenu.tscn` (escena principal) abre con Cacería `scenes/ui/CharacterSelect.tscn`, que escribe la elección en el autoload `GameConfig` (`selected_character_id`, más el modo diario) y carga **una sola escena**: `scenes/world/Run.tscn`. Ya no hay selector de mapa ni de grado — toda partida empieza en el Bosque Hueco y recorre la lista de mapas.

`Run.tscn` (raíz `run_root.gd`, `class_name RunRoot`, grupo `run_root`) tiene dos hijos: la instancia **única** de `scenes/world/RunSystems.tscn` — el bloque común: `Player`, `RunManager` (fin de partida y puerta de etapa), `WorldDirector` (layout y eventos; hijos `Weather` = `WeatherDirector` y `StageFixtures`), `UpgradeCardUI`, `HUD`, `RunEndScreen`, `PauseMenu`, `FogOfWar` — y `ArenaHost`, bajo el cual se instancia la arena de la etapa actual. Cada arena (`HollowWoods.tscn`, `AshDunes.tscn`, `Gloomfen.tscn`) es solo el mundo: entorno, luz, suelo, perímetro, verticalidad, interactuables de escena, scatter, `EnemySpawner` y `AmbientBed`. **Una arena ya no se puede arrancar sola** (F6 o `--quit-after` directo sobre el `.tscn`): sin raíz de partida no hay jugador, ni HUD, ni director.

`RunSystems._enter_tree()` llama `RunState.reset()`: el bloque de partida es el dueño del reinicio y entra al árbol **antes** de que `RunRoot._ready` construya la primera arena, así que el scatter y el director de cada etapa siempre ven un `RunState` limpio.

Ver «Partida por etapas» más abajo para el ciclo de vida completo y el contrato del cambio de mapa.

Autoloads (`project.godot`, en orden de carga): `RunState` (XP/nivel/kills/reloj/dificultad), `GameConfig`, `Coop` (entrada por slot), `SaveData` (meta persistente), `Juice` (game feel), `Sfx` (audio), `Settings` (aplica ajustes), `Pools` (object pooling), `ScreenFade` (fundidos y el ritual de salir de partida), `ControllerIcons` (addon de glifos de control). `Juice` y `Sfx` cargan **escenas** (`scenes/systems/Juice.tscn`, `scenes/systems/Sfx.tscn`), no scripts sueltos: su ajuste fino se edita en el Inspector de esas escenas.

### Grupos y hooks por grupo

El acoplamiento cruzado va siempre por aquí. Lista actual:

| Grupo                                              | Quién está dentro                                                                                               | Qué se le llama                                                                                                                                                                                                                                                                       |
| -------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `player`                                           | raiders **en pie**                                                                                              | seek de enemigos, imanes, repartos                                                                                                                                                                                                                                                    |
| `downed_players`                                   | raiders derribados (salen de `player` al caer)                                                                  | repartos «a toda la party»                                                                                                                                                                                                                                                            |
| `enemies`, `boss`                                  | cuerpos vivos                                                                                                   | targeting de armas, cupo del spawner                                                                                                                                                                                                                                                  |
| `enemy_bolts`, `player_shots`                      | proyectiles en vuelo (`EnemyBolt.tscn` declara `enemy_bolts` en la escena)                                      | solo el diagnóstico `PerfProbe` del HUD, que cuenta los dos                                                                                                                                                                                                                           |
| `gems` / `health_orbs`                             | pickups vivos (`XpGem.LIVE_GROUP`, `HealthOrb.LIVE_GROUP`)                                                      | `vacuum()`, tope blando de orbes, fusión de gemas (`XpGemMerger`)                                                                                                                                                                                                                     |
| `enemy_spawner`                                    | el spawner de la arena                                                                                          | `spawn_pressure_burst`, `spawn_minions`, `set_sky_event`, `apply_temp_enemy_buff`, `freeze_enemies`                                                                                                                                                                                   |
| `world_director`                                   | el director de `RunSystems`                                                                                     | `start_sky_event(kind)`, `on_stage_started(arena)`, `on_stage_ended()`, `beacon_count()`, `suspend_stage()` / `resume_stage()`                                                                                                                                                        |
| `run_manager`                                      | el `RunManager`                                                                                                 | `extract_run()`                                                                                                                                                                                                                                                                       |
| `run_systems`                                      | la raíz del bloque                                                                                              | `vacuum_pickups()`, `place_party(origin)`                                                                                                                                                                                                                                             |
| `run_root`                                         | la raíz de la partida (`Run.tscn`)                                                                              | `arena_root()`, `current_arena()`, `advance_stage()`                                                                                                                                                                                                                                  |
| `arena_root`                                       | la arena viva: la de la etapa o, durante un viaje, la del jefe (`BossArena`)                                    | la busca `RunRoot`; el scatter la usa para filtrar sus keepouts                                                                                                                                                                                                                       |
| `arena_bounds`                                     | el nodo de scatter de la arena (en la arena de un jefe, su `BossField`)                                         | `is_walkable`, `random_walkable_point`, extensión de arena                                                                                                                                                                                                                            |
| `hud`                                              | el HUD                                                                                                          | `announce(msg)`, `announce_major(msg)`, `show_loot(...)`, `show_stage_tag(stage, lap)`, `track_objective(node)`, `set_maps_away(away)`, `set_quake_offset(shift)`, `on_stage_started(arena)` (reenvía a minimapa y mapa). Son reenvíos al principio de `hud.gd` hacia sus componentes |
| `fog`                                              | la niebla de guerra de la partida                                                                               | `reset_for_stage(arena)`, `reveal_at(xz)`, `is_explored(xz)`, `explored_fraction()`, `set_away(away)`                                                                                                                                                                                 |
| `map_markers`                                      | todo lo que sale en el mapa (raiders, jefes, interactuables con `marker_kind`)                                  | `map_marker_kind()`, opcional `map_marker_color()`                                                                                                                                                                                                                                    |
| `map_overlay`                                      | los mapas de Tab vivos                                                                                          | `marker_count()` (lo lee el harness)                                                                                                                                                                                                                                                  |
| `powerup_pickups`                                  | power-ups en el suelo                                                                                           | limpieza de etapa y `Stage sweep: pickups=`                                                                                                                                                                                                                                           |
| `enemy_projectiles`                                | bolts enemigos en vuelo                                                                                         | el flag `frozen` de Tiempo detenido                                                                                                                                                                                                                                                   |
| `springs`                                          | el manantial vivo (como máximo uno)                                                                             | el peso 0 de su fila de evento                                                                                                                                                                                                                                                        |
| `acid_pools`                                       | charcos ácidos vivos (iteración 55)                                                                             | el tope y la separación de la lluvia radiactiva                                                                                                                                                                                                                                       |
| `possessed`                                        | siervos del nigromante (iteración 56)                                                                           | `Stage sweep: possessed=`, el cupo por portador y la limpieza de etapa                                                                                                                                                                                                                |
| `lucky_blocks`                                     | bloques de la suerte vivos                                                                                      | limpieza de etapa                                                                                                                                                                                                                                                                     |
| `vendors`                                          | los puestos vivos (máximo 2)                                                                                    | el peso 0 de su fila y `Stage sweep: vendors=`                                                                                                                                                                                                                                        |
| `boss_ui`                                          | HUD + flecha de jefe                                                                                            | `track_boss(boss, title)`, `track_objective(node)`, `announce`                                                                                                                                                                                                                        |
| `upgrade_ui`                                       | `UpgradeCardUI`                                                                                                 | `open_bonus_pick(...)`, `open_choice(...)`                                                                                                                                                                                                                                            |
| `altars`                                           | todo `ChargeShrine` vivo (de escena o del director)                                                             | el cupo de altares sin gastar del `WorldDirector`                                                                                                                                                                                                                                     |
| `ui_blocking`                                      | toda UI que se adueña de la pausa (`BlockingUi.GROUP`)                                                          | `is_blocking() -> bool`; `BlockingUi.any_open(tree)` / `other_open(...)` hacen la consulta                                                                                                                                                                                            |
| `blocking_ui_closable`                             | UI bloqueante que acepta cierre por código (`BlockingUi.CLOSABLE_GROUP`): todo `ModalPanel` (ruleta y vendedor) | `dismiss()` — **llamado por `RunRoot._freeze_world`** (primer paso de `_swap_stage`) antes de tomar la pausa; las dos además se resuelven solas en headless                                                                                                                           |
| `feel_camera`                                      | cámaras que Juice sacude (`Juice.FEEL_CAMERA_GROUP`)                                                            | shake / FOV kick en pantalla dividida                                                                                                                                                                                                                                                 |
| `scatter_keepout`                                  | props y POIs colocados a mano, y lo que `StageFixtures` pone al empezar la etapa                                | el scatter no siembra encima                                                                                                                                                                                                                                                          |
| `party_power`                                      | el `PartyPower` de `RunSystems`                                                                                 | `dps(window)`, `focus_dps(window)`, `score()`, `breakdown()`; se busca con `PartyPower.find(tree)`                                                                                                                                                                                    |
| `stage_boss`                                       | el jefe de etapa vivo (lo mete `BossSchedule`)                                                                  | mientras hay uno los rejefes esperan; el harness le lee `fight_state()`                                                                                                                                                                                                               |
| `fire_zones`                                       | zonas de fuego vivas (`FireZone.GROUP`)                                                                         | `extinguish()` cuando muere Mythos; el tope de `MythosZones`                                                                                                                                                                                                                          |
| `stage_transformation`                             | la `HellTransformation` de la arena                                                                             | `state_name()` (lo lee el harness)                                                                                                                                                                                                                                                    |
| `boss_cinematic`, `cinematic_camera`, `boss_music` | la cinemática de llegada de un jefe, su cámara y su canción                                                     | `is_calm_active()`, `calm_elapsed()`, `calm_progress()`, `skip_action()` (los lee el harness); `fade_out_song()` cuando el jefe muere                                                                                                                                                 |
| `mini_boss`                                        | el minijefe vivo de la arena (la Langosta Azul); lo pone `BossSchedule`                                         | `fight_state()`, `move_name()` (los lee `MiniBossProbe`). **No** está en `stage_boss`                                                                                                                                                                                                 |
| `shock_rings`, `telegraph_lanes`, `splash_bursts`  | efectos del pool que deja un ataque de jefe: onda de choque, carril de aviso y salpicón                         | `dissipate()` / `dismiss()`: quien los lanzó los apaga al morir; el harness cuenta lo que quede                                                                                                                                                                                       |
| `lobster_tide`                                     | la `LobsterTide` de la arena de la Langosta Azul (nodo `Tide` de `ShipGraveyard.tscn`)                          | `state_name()` (lo lee `MiniBossProbe`)                                                                                                                                                                                                                                               |
| `boss_arena_host`                                  | el `BossArenaHost` de `Run.tscn`                                                                                | `begin_omen`, `begin_trip`, `enter_arena`, `request_exit`, `abandon_trip(reason)` (lo llama `RunRoot._swap_stage`); se busca con `BossArenaHost.find(tree)`                                                                                                                           |
| `boss_cover`                                       | las coberturas del claro de una arena de jefe (`BossField.COVER_GROUP`)                                         | `BossField` saca de sus formas de colisión dónde no se camina ni se coloca nada; el jefe no las cuenta como suelo                                                                                                                                                                     |
| `boss_arena_portal`                                | el portal de regreso de la arena de un jefe (`BossArenaPortal.GROUP`)                                           | `seconds_left()` (lo lee el harness)                                                                                                                                                                                                                                                  |
| `split_screen`                                     | el `SplitScreen` de co-op                                                                                       | la cinemática lo oculta durante la calma y lo devuelve                                                                                                                                                                                                                                |

## Clases base y helpers compartidos

Estas piezas existen para que un mismo cálculo no viva copiado en varios archivos (cada copia acaba con su propio bug). Antes de escribir un helper nuevo, mira si ya vive en uno de estos:

| Archivo                                       | `class_name`     | Qué unifica                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| --------------------------------------------- | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `scripts/systems/catalogs/catalog_index.gd`   | `CatalogIndex`   | Índice `id -> fila` de los catálogos. `build(rows, campo)` y `values_where(...)`. Cada catálogo guarda su `static var` de índice y conserva su `by_id()` público.                                                                                                                                                                                                                                                                                             |
| `scripts/systems/catalogs/rarity.gd`          | `Rarity`         | Las cuatro rarezas (`TIERS`: nombre-llave, color, peso, potencia), su traducción para pantalla (`display_name(id)`) y la tirada con suerte (`roll`, `resolve`, `_weights`). `UpgradePool.RARITIES` / `rarity_display` reenvían aquí.                                                                                                                                                                                                                          |
| `scripts/systems/catalogs/weapon_catalog.gd`  | `WeaponCatalog`  | `WEAPON_LIBRARY` y sus accesores `by_id`, `by_node`, `id_for_node`, `display_name_for_node` (los `UpgradePool.weapon_*` reenvían aquí).                                                                                                                                                                                                                                                                                                                       |
| `scripts/systems/catalogs/autoload_lookup.gd` | `AutoloadLookup` | `find(nombre)`: el helper que comparten los catálogos `static` para llegar a un autoload, en vez de repetir `Engine.get_main_loop()`.                                                                                                                                                                                                                                                                                                                         |
| `scripts/systems/row_text.gd`                 | `RowText`        | Rellena los `%d` de una descripción con los números de su propia fila (`text_values`), así el texto y el efecto no se separan.                                                                                                                                                                                                                                                                                                                                |
| `scripts/systems/pickups/magnet_pickup.gd`    | `MagnetPickup`   | Chasis de los pickups tirados (`XpGem`, `HealthOrb`): idle con giro/bob, homing acelerado al raider en pie más cercano (radio × `RunState.pickup_radius_multiplier`), captura por proximidad y caducidad. La subclase aporta `LIVE_GROUP`, qué hace recolectar y el adorno propio.                                                                                                                                                                            |
| `scripts/systems/pickups/xp_gem_merger.gd`    | `XpGemMerger`    | Nodo de `RunSystems.tscn`: con demasiadas gemas vivas junta las parejas más cercanas que siguen en reposo. Suma su XP en la superviviente, conserva la edad más joven, devuelve la otra al pool sin cobrar y escala el cristal con la XP. No toca las gemas ya en camino ni los puntos de drop.                                                                                                                                                |
| `scripts/ui/meta/meta_screen.gd`              | `MetaScreen`     | Chasis de las dos pantallas de lista entre partidas (Registro de misiones, Armería): fondo, insignia, botón Volver, entrada escalonada y el conteo de esquirlas. Contrato de escena: `%BadgeLabel`, `%List`, `%BackButton` (el título vive entero en la escena). Hooks: `_tracks_shards()`, `_slides_in()` (false = la pantalla hace su propia entrada en vez de deslizarse), `_build_rows(list)`; momentos compartidos: `payoff()`, `reject()`, `rebuild()`. |
| `scripts/ui/card_factory.gd`                  | `CardFactory`    | Dos constructores sin estado, `label(...)` y `card_box(card)`, para las cartas que se arman en código (las ofertas del vendedor). Los colores siguen viniendo de `UiTheme`.                                                                                                                                                                                                                                                                                   |
| `scripts/ui/ui_layers.gd`                     | `UiLayers`       | El orden de dibujo de las `CanvasLayer` que se crean en código (viñeta de Juice 4, mapa de Tab 8, fundido 100). Las capas de escena (HUD 5, carteles de las cinemáticas de jefe 9, cartas 10, modales 15, fin 20, pausa 30) guardan su número en su `.tscn`: en la raíz, o en el nodo `Overlay` de `MythosCinematic.tscn` y `LobsterEntrance.tscn` (y `Feel`, la viñeta de peligro de los jefes, en 4).                                                       |
| `scripts/ui/scene_paths.gd`                   | `ScenePaths`     | Las rutas de las escenas entre las que navega la UI (selector, Registro, Colección, Armería, `Run.tscn`).                                                                                                                                                                                                                                                                                                                                                     |
| `scripts/ui/game/modal/blocking_ui.gd`        | `BlockingUi`     | El contrato de pausa: los grupos `ui_blocking` / `blocking_ui_closable` y las consultas `any_open(tree)` / `other_open(tree, yo)`.                                                                                                                                                                                                                                                                                                                            |
| `scripts/ui/game/modal/modal_panel.gd`        | `ModalPanel`     | Chasis de los paneles que pausan la partida desde el mundo (vendedor, ruleta): toma y devuelve la pausa, se cierra si el comprador o el puesto desaparecen, `dismiss()` y el juego solo en headless. Escena base `scenes/ui/modal/ModalPanel.tscn`.                                                                                                                                                                                                           |
| `scripts/fx/fx_mesh.gd`                       | `FxMesh`         | `strip(vertices, colors)`: la tira de triángulos que comparten el arco de tajo y el latigazo.                                                                                                                                                                                                                                                                                                                                                                 |

Helpers de las clases base (ver cada sección):

- `WeaponBase`: barridos de área (`enemies_in_disc/sphere/lane/arc`), `damage_all`, `spawn_fx_mesh`, helpers de aim y las andanadas del Tomo de Multitud (`fire_volley`, `fire_volley_retarget`, `volley_step`). `FieldWeapon` (`scripts/weapons/field_weapon.gd`) es la base de los campos centrados en el portador (Aura, Hedor).
- `EnemyBase`: `damage_players_in_disc/discs` (AoE consciente de la party), `spawn_chest`, `current_overlay`. Sus partes viven en `scripts/enemies/enemy/` (ver «Añadir un enemigo»).
- `BossBase`: `_clamp_to_arena`, `_safe_arena_point`, `_play_boss_entrance` / `_tick_entrance` / `_play_entrance`, `_consume_thresholds`, `_resolve_ground_hit`, `_spawn_spike_cluster`, un único slot de tween de telégrafo (`_play_cue`/`_begin_cue`/`_kill_cue`).
- `Interactable`: `live_players_in_range()`, `nearest_live_player()`, `best_kind_count_in_range(kind)`, `sink_away(keep_alive)` (hundirse y liberarse), `_hold_loop`/`_drop_loop`.
- `Juice`: `damp()` (suavizado independiente del framerate) y el registro `feel_camera`.

## Añadir un arma nueva

- Qué es: nodos hijos del mount `Weapons` del Player que disparan solos por cooldown al enemigo más cercano del grupo `enemies`.
- Archivos: `scripts/weapons/weapon_base.gd` (clase `WeaponBase`), `scripts/systems/catalogs/weapon_catalog.gd` (`WeaponCatalog.WEAPON_LIBRARY`, 15 armas), `scenes/weapons/`. Las cartas genéricas por arma (daño, velocidad de ataque, alcance, Temple, Ritmo de batalla) salen de `UpgradePool.WEAPON_STAT_CARDS`.
- Contrato `WeaponBase`: exporta `damage/cooldown/attack_range/projectile_count/cooldown_scale`; la subclase sobreescribe `fire(target)` y canaliza **todo** golpe por `deal_damage(target_health)` (aplica multiplicador global, crit, lifesteal y los hooks de objetos del portador). Helpers de stats: `effective_damage()`, `effective_cooldown()`, `area_scale()` (radios/arcos, no `attack_range`), `effective_projectile_count()`, `duration_scale()`, `targeting_range()`.
- Impacto de los golpes: `deal_damage` llama a `_hit_impact`, que pasa `hit_push`/`hit_slow`/`hit_slow_seconds` del arma (grupo «Impacto» de cada escena) a `EnemyBase.apply_hit_impact`: un empujón lejos del portador que guarda `EnemyStatus` y se apaga con `push_decay`, más un `apply_slow` corto. Los jefes reciben `boss_push_taken` en vez de `push_taken` (virtual `_push_scale`). Al raider lo empuja el nodo `Knockback` de `Player.tscn` (`PlayerKnockback`) cuando su vida emite `damaged_by`.
- Alcance de las armas de área: los barridos `enemies_in_disc/sphere/lane/arc` (y el estallido de la Vara de brasas y el toque de los Orbes) cuentan el cuerpo entero del enemigo, no solo su centro: suman `EnemyBase.hit_radius()` (el radio de su forma de choque) al alcance. El tajo de la espada mide en el plano con una ventana de altura, como los campos, así lo que el visual toca, golpea.
- **Barridos de área compartidos**: `enemies_in_disc(centro, radio, ventana_y)`, `enemies_in_sphere(centro, radio)`, `enemies_in_lane(origen, dir, largo, medio_ancho)`, `enemies_in_arc(centro, dir, alcance, ángulo)` y `damage_all(bodies)`. Si tu arma golpea una forma, **úsala desde aquí** en vez de escribir un `get_nodes_in_group("enemies")` nuevo. Los helpers de aim (`aim_dir_or`, `flat_dir_or`, `safe_up`) son estáticos y cubren los casos degenerados (vector nulo, dirección colineal con Y).
- Visual efímero: `spawn_fx_mesh(mesh)` construye el `MeshInstance3D` en la raíz de escena con la configuración correcta. La malla y el material de cada efecto viven **en la escena del arma** (exports como `beam_mesh` o `puddle_mesh`), no se construyen en código: para cambiar cómo se ve un ataque se edita su escena en `scenes/weapons/`. Los FX pooled (`scenes/fx/`) son dueños de su propio look, y el rayo del Pararrayos y del Cinturón eléctrico es una sola escena, `scenes/fx/LightningBeam.tscn` (`LightningBeam.play(desde, hasta, estilo)`, un estilo por arma).
- Números de daño: el arma (vía `Health`) solo dice **qué pasó** — `DamagePopup.show_hit(kind, posición, cantidad)` con `kind` ∈ `DAMAGE`, `CRIT`, `DODGE` —; colores, tamaños de letra, texto de esquiva y movimiento son exports de `scripts/fx/damage_popup.gd` y se editan en `scenes/fx/DamagePopup.tscn`.
- Pasos: (1) script `extends WeaponBase` + escena en `scenes/weapons/` (mira `shortsword.gd` melee, `dart_pistol.gd` proyectil, `ember_wand.gd` área); (2) una fila en `WeaponCatalog.WEAPON_LIBRARY` con `id`, `display_name` (**en español**, glosario «Armas»), `node_name` (== nombre de nodo al instanciarse **y** nombre del archivo de `scene`, **en inglés**), `glyph`, `scene`, `flavor` y opcionalmente `extra_entries`. `id` y `node_name` son llaves (la cabecera del catálogo dice quién las lee): no se renombran. Con eso ya aparece como carta de arma nueva y genera sus cartas de daño/velocidad de ataque/alcance automáticamente.
- `WEAPON_LIBRARY` está indexada por `id` y por `node_name` (`CatalogIndex`) para el HUD y el banner de evolución: no hagas un bucle lineal nuevo, usa `WeaponCatalog.by_id` / `by_node`.
- Si dispara proyectiles: el proyectil es su propia escena con `pool_reset()`, se lanza con `Pools.acquire_scene(...)` y se registra con **una fila** en `Pools.POOLS` (ver Pools abajo). Ejemplo completo: `dart_pistol.gd` + `projectile.gd`.
- Armas sin objetivo: un arma que actúa sola (Rastro de baba) sobreescribe `_physics_process` y devuelve `null` en `acquire_target()`; las de área alrededor del portador (Aura, Hedor) extienden `FieldWeapon`, cuyo `reach()` (`attack_range * area_scale()` más el bono de Multitud) es a la vez el radio de daño, el del visual y el que decide cuándo pulsar.
- Al caer un raider (co-op), el Player avisa a sus armas **antes** de congelar el mount: un arma que deja objetos en el mundo (charcos) tiene que limpiarlos ahí, o quedan huérfanos.

### Multitud por arma

`Tomo de Multitud` (stat `projectiles`) llega a **todas** las armas: cada script lee `effective_projectile_count()` en su ruta de ataque (`fire()`, o `_physics_process` en las que atacan desde ahí). Qué hace el conteo extra depende de la forma del arma — un arma de ataque único no puede sacar dos golpes en el mismo sitio y el mismo frame, y un campo persistente no puede duplicar su anillo sin duplicar el daño en silencio:

| Arma               | Forma                                                                               | Qué hace el conteo extra                                                     |
| ------------------ | ----------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| Pistola de dardos  | proyectil                                                                           | más dardos por andanada, escalonados, al mismo blanco                        |
| Arco de caza       | proyectil                                                                           | más flechas por andanada, cada una a otro enemigo                            |
| Orbes espirituales | órbita                                                                              | más orbes en el anillo, como siempre                                         |
| Espada corta       | ataque único (arco)                                                                 | un arco completo más por extra, escalonado, al mismo blanco                  |
| Dagas gemelas      | ataque único (estocada)                                                             | estocadas extra escalonadas; cada una re-adquiere objetivo                   |
| Kamehameha         | ataque único (rayo)                                                                 | rayos extra escalonados al mismo blanco; un rugido por andanada              |
| Pararrayos         | ataque único (cadena)                                                               | descargas extra escalonadas, cada una con su propia bifurcación              |
| Bumerán            | proyectil (ataque único)                                                            | hojas extra lanzadas una tras otra al mismo blanco                           |
| Vial de sangre     | ataque único (frasco)                                                               | frascos extra escalonados sobre el mismo blanco                              |
| Vara de brasas     | bola de fuego (`Projectile.on_impact`) que explota y quema (`EnemyBase.apply_burn`) | bolas extra escalonadas, cada una re-adquiere su blanco                      |
| Aura               | campo persistente                                                                   | **no** añade anillos: +12% de radio y −8% de intervalo por extra (suelo 60%) |
| Hedor              | campo persistente                                                                   | igual que Aura: +12% de radio y −8% de intervalo por extra (suelo 60%)       |
| Rastro de baba     | charco                                                                              | un charco más por gota, en anillo a 1.2 radios del punto de caída            |

Reglas que comparten las de ataque único, todas en `WeaponBase`: `fire_volley(count, blanco, dir, disparo, escalón)` (todos los extras al mismo blanco; solo el Arco de caza reparte entre enemigos con `next_volley_target()`) y `fire_volley_retarget(...)` (cada extra elige su blanco) lanzan la andanada; el escalón de cada arma es un export suyo y `volley_step()` lo recorta para que **toda la cadena quepa en `VOLLEY_WINDOW` (60%) del `effective_cooldown()`**; los disparos diferidos usan `get_tree().create_timer(delay, false, true)` (pausable y en paso de física) y se descartan si el arma ya no está en el árbol, porque un arma se libera con su raider. Todo golpe sigue pasando por `deal_damage()`. Aura y Hedor reciben Multitud por los exports `radius_per_extra`, `pulse_per_extra` y `min_pulse_scale` de `FieldWeapon`.

## Vendedores

`scripts/world/interactables/vendor.gd` (`Vendor extends Interactable`, grupo `vendors`,
`marker_kind` `&"vendor"`), un kind (`items`) en la tabla `VENDOR_LIBRARY`. `StageFixtures`
reparte 15-20 al empezar cada etapa (`start_vendors_min/max`). El estante se sortea una vez y se queda; el puesto vende hasta agotarlo y entonces se va.

**El puesto es dueño de la ECONOMÍA y del estante** (qué ofrece, qué cobra,
qué entrega, el log y la regla de una sola venta); **`scripts/ui/game/vendor_ui.gd`
(`VendorUi`, escena `scenes/ui/modal/VendorPanel.tscn`) solo dibuja** las
ofertas que recibe y le pasa el clic a `Vendor.buy`. Un kind nuevo es una fila
en `VENDOR_LIBRARY`, una rama en `Vendor.roll_offers()` con su función
`_<kind>_offers()` y una rama en `Vendor.buy`. El puesto (mostrador, figura,
cartel y luz) son nodos de `scenes/world/Vendor.tscn`.

| kind    | Qué vende                                                                              | Precio                                                                                                                                                                                    |
| ------- | -------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `items` | 4 objetos, cada uno con su rareza tirada con la suerte de quien abre el puesto primero | precio actual del cofre × `item_price_factors[rareza]` (1.2/2.5/5/9) × `RunState.vendor_price_multiplier`; cada compra (`register_vendor_sale`) encarece todos los puestos, no los cofres |

- **Un solo kind hoy** (objetos); la tabla admite más.
- **Se va cuando vende todo**; si el menú se cierra y queda mercancía, el
  puesto **se queda** pero ignora `interact` durante `retry_cooldown` 20 s
  — el harness re-dispara interactuar cada 0.75 s mientras espera, y sin
  eso el menú se reabriría en el frame siguiente para siempre.
- `VendorUi` y `RouletteUi` extienden `ModalPanel` (`scripts/ui/game/modal/modal_panel.gd`,
  escena base `scenes/ui/modal/ModalPanel.tscn`): `CanvasLayer` en
  la capa 15 (raíz de `ModalPanel.tscn`), `PROCESS_MODE_ALWAYS`, grupos `ui_blocking` +
  `blocking_ui_closable`, pausa el árbol y **siempre** la devuelve, se cierra
  sola si el comprador o el puesto desaparecen, y en headless **se juega
  sola**: compra la primera oferta que puede pagar o se va a los 3 s.
- Las ofertas se tiran **una vez**, en `Vendor.roll_offers()` al abrir el
  menú: el panel se redibuja tras cada clic, y un mostrador reconstruido en
  el redibujo cambiaría la mercancía bajo el cursor.
- Log `Vendor sold: <kind> <id> <precio>`, **antes**
  de entregar, para que el soak lea causa y después efecto.

## Añadir un personaje

- Qué es: arma inicial + pasiva escalable + cuerpo (modelo cosmético), todo datos; el select y el spawn del Player leen la fila, no hay código por personaje.
- Archivos: `scripts/systems/catalogs/character_catalog.gd` (se editan las 12 filas de `CHARACTER_ROWS`; el juego lee `CHARACTER_LIBRARY`, que es esa lista con `weapon_scene` y `weapon_display_name` copiados de `WeaponCatalog` al cargar), consumidores: `scripts/player/player.gd` (`_apply_character`), `scripts/ui/meta/character_select.gd`, `scripts/systems/player_stats.gd`.
- Fila: `id`, `display_name` (los nombres propios **no se traducen**, glosario regla 5), `blurb`, `weapon_node_name` (**debe** coincidir con el `node_name` de `WeaponCatalog.WEAPON_LIBRARY` para que el pool la vea como poseída; la escena y el nombre del arma **no** se escriben en la fila), `passive_description`, `passive_stat` + `passive_amount`, `tint`.
- **El `id` es la llave del guardado** (desbloqueos, `runs_as_<id>`, `wins_as_<id>`, misiones): `snake_case` (lo exige el lint `id_format`) y no se renombra a la ligera. Si hay que renombrar uno, se añade la fila vieja → nueva a `SaveData.ID_ALIASES`: al cargar, un guardado viejo se traduce, imprime `Save migrated: <n> character id(s)`, se reescribe una vez y el archivo anterior queda como `.bak`.
- Cuerpo (opcional): sin campos de modelo el rig es la foca. `model_scene` = escena envoltorio (`assets/models/foca_character.tscn` — que carga la transformación propia, incluido el giro de 180° y la escala 0.6 de la foca) o un `.glb` crudo, que entonces necesita `model_scale` (multiplicador uniforme sobre la transformación de la escena). `tint_material_prefix` = prefijo del `resource_name` de los materiales que reciben el tinte (cada export nombra los suyos; la foca usa «Azul personaje»), porque `SealRig.apply_tint` nunca debe usarse para otra cosa (es el color de identidad, véase Sangre sayayin). La muerte levanta el cuerpo `death_lift` (0.55 por defecto, export del rig) — los cuerpos que no apoyen en 0.55 lo sobreescriben. Ejemplo de prefijo propio: Backyardigan usa `assets/models/tyrone_character.tscn` con «Placeholder personaje»; un `.glb` nuevo cuyo _root_ no mire a -Z necesita su giro en una escena envoltorio (el pipeline de `procedural motion` asume nariz a -Z).
- Los campos **obligatorios** se leen duro a propósito (una fila malformada revienta de inmediato); solo los opcionales usan `.get()` con default. No conviertas los primeros a `.get()`: convierte un error de datos en un personaje silenciosamente roto.
- `passive_kind` (opcional): `"per_level"` (defecto), `"speed_to_damage"` (Yandere-chan) o `"evasion_execute"` (ninguna fila lo usa hoy; sigue soportado por `PlayerStats`). `passive_base` = cantidad ya activa a nivel 1 (Doc). Ids de stat = los de `PlayerStats._apply_effect`.
- Desbloqueo: `unlock_cost` en esquirlas (0 = inicial). **Trampa**: toda fila con 0 es inicial y `load_from_disk` añade los iniciales a cada guardado que carga, así que poner 0 y después volver a ponerle precio **no** la vuelve a bloquear para quien ya jugó; opcional `unlock_boss` (id de minijefe secreto cuya muerte lo regala, resuelto por `SecretBossBase` vía `CharacterCatalog.by_unlock_boss`) + `unlock_hint`.
- El grid del selector deriva sus columnas del ancho libre (`grid_min_columns`, `card_max_width`) y solo se desplaza si el plantel no cabe: añadir filas no descuadra la pantalla. La carta es compacta (inicial y nombre; candado y precio si está bloqueada); arma, pasiva y descripción se leen completas en el panel de detalle, que envuelve el texto en vez de recortarlo. Un nombre o una pasiva mucho más largos que los actuales los revisa `SelectProbe` (falla si un texto queda cortado). El retrato 3D del detalle arma el cuerpo con el mismo `SealRig` de la partida, así que un `model_scene` nuevo aparece ahí sin más; si la ruta no existe, queda la inicial.

## Añadir un tomo

- Qué es: pasivas apilables sin techo de stacks (el tope es de tomos **distintos**, `Player.max_tomes`) que alimentan la capa de stats del jugador.
- Archivos: `scripts/systems/catalogs/tome.gd` (`TOME_LIBRARY`, 15 filas), aplicado por `scripts/systems/player_stats.gd`; las cartas las genera `upgrade_pool.gd` (`_tome_entries`).
- Fila: `id`, `display_name` («Tomo de X» / «Tomo del X», glosario), `description` (el `%d` se rellena con la cantidad del **primer** efecto), `effects: [{stat, amount}]`. Una fila nueva basta: el pool ofrece el siguiente stack automáticamente.
- Sigla: la casilla del HUD muestra el `glyph` de la fila (todos los tomos lo declaran; `LoadoutTile.catalog_glyph`). Solo para una fila sin `glyph`, la tira de equipamiento (`scripts/ui/game/hud/loadout_strip.gd`) arma una de respaldo quitando el prefijo con `LoadoutStrip.TOME_NAME_PREFIXES`, **ordenado del más largo al más corto** (`"Tomo del "` antes que `"Tomo de "`). Al revés, «Tomo del Azar» quedaría como «l Azar». Un prefijo nuevo se añade ahí respetando ese orden.
- Escalado: `amount` es el valor a potencia Común; la rareza de la carta lo multiplica (`potency` de `Rarity.TIERS`, en `scripts/systems/catalogs/rarity.gd`: Common 1.0 / Rare 1.5 / Epic 2.0 / Legendary 3.0). La `luck` del jugador inclina los pesos al tirar (`Rarity._weights`).
- Ids de stat de `_apply_effect`: `damage, cooldown, area, move_speed, crit_chance, crit_damage, lifesteal, evasion, armor, luck, thorns, max_hp, projectiles, duration, xp_gain, difficulty, jumps, powerup_chance, gambling`. Ojo: el id `cooldown` sigue siendo enfriamiento por dentro, pero **se muestra como «velocidad de ataque» en positivo** (GLOSARIO regla 7) — no cambies la matemática al tocar una etiqueta. `difficulty` vale **para toda la partida**: cada jugador publica su total con `RunState.set_difficulty_source("tomes_p<slot>")`.

## Añadir un enemigo

- Qué es: chasis compartido de horda (gravedad, seek + separación, giro, trepada, muerte con gema de XP) con hooks virtuales.
- Archivos: `scripts/enemies/enemy_base.gd` (`EnemyBase`), spawner: `scripts/systems/enemy_spawner.gd`, ejemplos: `grunt.gd` (melee), `skirmisher.gd` (a distancia), `tank.gd`, `sunspitter.gd` (láser), `duneburrower.gd` (emboscada).
- Partes del chasis en `scripts/enemies/enemy/` (todas `RefCounted`, sin nodo propio): `enemy_separation.gd` (`EnemySeparation`, la grilla de separación), `enemy_overlays.gd` (`EnemyOverlays`, el material superpuesto: shiny, variante, veneno, poseído), `enemy_status.gd` (`EnemyStatus`, lentitud y veneno), `enemy_possession.gd` (`EnemyPossession`, los siervos del nigromante), `enemy_loot.gd` (`EnemyLoot`: puntos, cofre de recompensa, charco ácido, drop de power-up) y `enemy_look_palette.gd` (`EnemyLookPalette`). **El look compartido de toda la horda** (colores del shiny, del veneno y de los poseídos, animación de muerte) es un solo recurso: `assets/enemies/enemy_look.tres`, editable en el Inspector.
- Escena: raíz `CharacterBody3D` en grupo `enemies`, hijos `Health` (`scripts/systems/health.gd`), `Visual`, `CollisionShape3D`; exporta `xp_gem_scene`.
- Hooks a sobreescribir: `_behavior_tick(delta)` (cooldowns), `_movement_intent(seek, distance)` (a dónde ir), `_combat_tick(player, distance)` (atacar), `_facing_direction(...)` y **`_apply_elite_damage(mult)`** (multiplica los números de daño propios — lo llaman los shiny y `apply_tier_scaling(hp, dmg, xp)`).
- **AoE consciente de la party (iteración 45)**: un ataque de área telegrafiado se resuelve con `damage_players_in_disc(centro, radio, ventana_y, daño)` o `damage_players_in_discs(spots, radio, ventana_y, daño)`, **nunca** con «buscar al jugador más cercano». Ambos devuelven los cuerpos golpeados (el Entomb del Sarcognath enraiza exactamente a quien alcanzó) y respetan la regla de «un impacto máximo aunque los discos se solapen» **por jugador**. Nueve resolutores mono-objetivo se arreglaron con este helper; no reintroduzcas el bucle.
- Overlay de material: hay **un solo** punto de verdad con precedencia poseído > shiny > variante > veneno (`current_overlay()`, que lee `EnemyOverlays`). Un efecto que pinte al enemigo pasa por ahí; escribir `material_overlay` a mano borra el tinte de otro sistema.
- `_tick_climb` está extraído de `_physics_process`: la trepada (`can_climb`/`climb_speed`, con `is_on_wall()` y steering activo) tiene estado propio y techo, y la posición se clampa a `arena_bounds`. El resto de `_physics_process` **no** está partido a propósito: es el bucle más caliente del juego y tiene optimizaciones deliberadas (snapshot por tick, stagger de separación).
- `spawn_chest(at, luck_bonus, min_rarity)` es el único camino a un cofre soltado, compartido por el cofre shiny (`elite_chest_chance`, fija en 10%) y el anillo del jefe.
- Otros hooks del chasis: `apply_poison(dps, duración)` (tick de 0.5 s, gana el dps más fuerte y el timer más largo), `apply_slow`, `apply_variant("berserker"|"shade")`, `make_elite()`, `death_burst_color()`.
- **Shiny**: los identificadores siguen en inglés (`is_elite`, `make_elite`, `elite_chest_chance`, `Elite chest dropped:`); el texto visible es **shiny** (glosario). `EnemyOverlays.apply_elite_glow()` deja un overlay **por cuerpo** cuyo tono recorre la rueda de color (`EnemyOverlays.tick_shiny`, valores `shiny_*` en `assets/enemies/enemy_look.tres`), con una fase inicial distinta por `get_instance_id()` para que una horda no parpadee al unísono. **Solo material**: nada de partículas ni de FX pooled — el soak de refuerzo de shiny vuelve shiny a todos los cuerpos y un emisor por cuerpo vaciaría los pools.
- Para que spawnee: en `enemy_spawner.gd` añadir un `@export var <kind>_scene` en el grupo «Escenas y fases», una rama en `_scene_for(kind)` y pesos en las tablas de fases `FOREST_PHASES` / `DUNES_PHASES` / `MARSH_PHASES` (`phase_preset` elige tabla por arena). Asignar la escena en el nodo `EnemySpawner` de cada arena. Un `kind` desconocido o sin escena hace que `_scene_for` devuelva `null`, y `_validate_phase_scenes()` (en `_ready`) lo reporta con `push_error`.
- **Nada aparece encima de un raider**: `min_player_clearance` (5 m por defecto) es la distancia mínima a **cualquier** raider en pie. `SpawnPoints.band_position` (`scripts/systems/spawner/spawn_points.gd`) la trata como parte de «este punto sirve» (rota por la banda igual que con una celda bloqueada) y **`EnemySpawner.make_enemy_at` es la puerta de los spawns del spawner**: anillo, hordas, ráfagas y jauría del director pasan por ahí, así que un llamador nuevo que la use no puede olvidarse de la regla. Las invocaciones del Rey Pútrido (`rotking.gd`) y el minijefe secreto (`secret_trigger.gd`) instancian a mano y no la respetan. El jefe se coloca **antes** de instanciarse, para que un anillo sin punto libre reintente en el siguiente tick en vez de anunciar un jefe que no llegó. Los descartes se cuentan e imprimen una vez por minuto de partida: `Spawn skipped: no clearance xN` — sin eso, un cupo mal elegido se come la presión en silencio. El valor está **por debajo** de la banda de ráfaga (7-10 m) a propósito: una horda centrada en un raider tiene que seguir siendo incómoda.
- Spawner: hordas (las pide el ritmo por minuto del `WorldDirector` con `EnemySpawner.start_horde()`; con `timed_hordes` vuelven a `horde_minutes`, luego cada `horde_repeat_minutes`; log `Horde:`; la lógica vive en `scripts/systems/spawner/horde_schedule.gd`, `HordeSchedule`, junto con `spawn_pressure_burst` y `spawn_at_points`), jefes recurrentes tras el Elder (`boss_repeat_minutes`, `boss_repeat_growth`; la lógica del horario vive en `scripts/systems/spawner/boss_schedule.gd`, `BossSchedule`, pero los exports siguen en el `EnemySpawner`, grupo «Jefes», porque `BossSchedule` es `RefCounted` y no tiene Inspector), `late_xp_factor()`, `set_sky_event(kind, s)`, `apply_temp_enemy_buff(mult, s)` (los factores de escalado, el evento de cielo y el buff temporal viven en `scripts/systems/spawner/spawn_scaling.gd`, `SpawnScaling`; el `EnemySpawner` conserva fachadas con el mismo nombre) y `spawn_minions(scene, positions, force_elites)`. El cupo `max_active` se mide sobre el **grupo** `enemies` (cuerpos vivos), no sobre `get_child_count()`, y el temporizador acumula su sobrepaso: la cadencia real coincide con la tabulada.
- Eventos de cielo: `start_sky_event("blood_moon"|"eclipse"|"full_moon")` (grupo `world_director`, que reenvía al `WeatherDirector`), probabilidad `sky_event_chance + sky_event_chance_per_demonic × demonic_uses`, tinta `DirectionalLight3D` y `ambient_light_color` con **un solo** tween y los restaura; toda luna oscura encadena una luna llena que da `xp_gain`/`luck` temporales a la party. Log `Sky event:`.

## Añadir un jefe

- Qué es: chasis sobre `EnemyBase` con barra de vida en HUD, clamp de arena, escalado Elder/tier/party y pago en anillo de gemas + orbes de vida.
- Archivos: `scripts/enemies/boss_base.gd` (`BossBase`), ejemplos con máquina de estados propia: `rotking.gd`, `sarcognath.gd`, `fenwraith.gd`; telégrafos: `scenes/fx/TelegraphDisc.tscn`; púas de suelo: `scripts/enemies/spike_cluster.gd` con sus escenas `scenes/enemies/BarkSpikes.tscn` y `scenes/enemies/SandSpikes.tscn`.
- **El look de los ataques es de cada escena de jefe**: los colores de telégrafo e impacto y el temblor de cámara son el grupo de exports «Telegrafía» de `BossBase`, que cada jefe fija en su `.tscn` (algunos ataques usan los suyos: los ataúdes del Sarcognato, `coffin_telegraph_color` y `coffin_shake_*`; el parpadeo del Espectro de la Ciénaga, `blink_shake_*`; el escupitajo del Larvón, `glob_flash_time`; el mordisco del Cofre Mímico, `snap_flash_time`); la escena de púas es el export `spike_cluster_scene`. Los puntos que paga un jefe son su `points_value` (25), guardado en cada escena de jefe.
- Escena: raíz en grupos `boss` + `enemies`. En `_ready` el chasis ya hace `call_group("boss_ui", "track_boss", self, boss_title)` — la barra del HUD y la flecha de pantalla (`scripts/ui/game/boss_arrow.gd`) se enganchan solas.
- Sobreescribir **`_scale_attack_damage(mult)`** con los números del moveset. `_apply_elite_damage` delega en él, así que un jefe que pase por `apply_tier_scaling` escala su moveset en vez de quedarse en daño base; `make_elite()` es un no-op en jefes a propósito.
- **`apply_tier(hp_mult, damage_mult = -1.0, payout_mult = -1.0)`**: tres canales separados, `-1.0` = «igual que HP». El spawner los llena así, y la razón está en su comentario: HP lleva revancha × vuelta × dificultad × tamaño de party; **daño** lleva lo mismo **sin** el factor de party (cuatro cuerpos ya absorben más golpes: escalar también el golpe cobra doble); pago lleva revancha × vuelta solamente (`RunState.difficulty_xp_multiplier()` ya paga la parte de dificultad al recolectar). Compone: llamarlo dos veces multiplica dos veces.
- Piezas compartidas del chasis: `_clamp_to_arena` y `_safe_arena_point` (respetan `arena_bounds`), la llegada (`_play_boss_entrance`, `_tick_entrance` / `_play_entrance`), `_consume_thresholds` (umbrales de vida que disparan fases), `_resolve_ground_hit(spots, radio, ventana_y, ...)` (resuelve un golpe de suelo telegrafiado con su destello y su temblor), `_spawn_spike_cluster(centro, radio)` (instancia `spike_cluster_scene`) y **un único slot de tween de señal** (`_play_cue`/`_begin_cue`/`_kill_cue`): dos telégrafos solapados no se pisan el visual.
- Invocaciones: `call_group("enemy_spawner", "spawn_minions", escena, posiciones)`. Los esbirros pasan por **el mismo** escalado que un spawn de anillo (tier, rampa tardía, dificultad, buff temporal, HP de co-op, variante de cielo, tirada de shiny). Instanciarlos a mano se saltaba todo eso.
- Horario: exportado en el spawner y **overrideado por arena** en la escena del mapa — `boss_scene`, `boss_spawn_minute` (5), `elder_spawn_minute` (10), `elder_stat_multiplier`, `elder_title`, `boss_warning_text`. El spawner imprime `Boss spawned:` para los soaks. `stage_boss_scene` cambia **quién** llega en el minuto 11 (ver «Jefe de etapa: Mythos»).
- **No hay maldición por jefe.** El altar demoníaco sube `RunState.difficulty_bonus` para toda la partida y la ficha `DifficultyChip` del HUD (junto al reloj) muestra `+N%` con el icono de dificultad.
- Jefes ocultos: `extends SecretBossBase` (ver Secretos).
- **Un jefe con campo de batalla propio** no aparece en el mapa: el equipo viaja a su arena. Es una fila de `BossArenaCatalog`; ver «Arenas de jefe». Hoy solo viaja el jefe del hueco de minijefe (`mini_boss_scene`).

## Jefe de etapa: Mythos

El **jefe de etapa** es el que abre la puerta de la etapa. Por defecto es la revancha Ancestral del jefe del mapa; una arena puede traer **otro jefe** en ese lugar. Hoy lo hace solo el Bosque Hueco, con Mythos, el fénix de fuego.

### El slot

- `EnemySpawner.stage_boss_scene` (grupo «Jefes»). Vacío: la revancha Ancestral de siempre (`boss_scene` otra vez, con `elder_stat_multiplier` y `elder_title`). Con una escena: **esa** llega en `elder_spawn_minute` (10), con multiplicador de stats 1.0 y el `boss_title` de su propia escena. Solo `HollowWoods.tscn` la pone (`scenes/enemies/Mythos.tscn`); Dunas de Ceniza y Ciénaga Lóbrega siguen con su Ancestral.
- `BossSchedule._spawn_stage_boss` mete al jefe en el grupo `stage_boss` y ata su `Health.died` a `RunState.stage_boss_dead`. El log es `Stage boss slain: <boss_title> at …`, con el título del que cayó. Si el jefe de etapa deja la arena sin morir (algo lo liberó), su hueco se abre otra vez: vuelve a llegar, así los spawns no quedan cortados y la puerta todavía puede abrirse (aviso `BossSchedule: stage boss left without dying at …`).
- **Un jefe a la vez**: mientras viva el jefe de etapa propio de una arena, y durante el respiro de spawns tras su muerte, los rejefes de `boss_repeat_minutes` esperan (`_repeats_held`). Si la pelea se alargó más allá de varios turnos, los atrasados llegan de a uno, separados por `boss_repeat_minutes`, y no todos juntos. Las arenas sin `stage_boss_scene` conservan su horario de siempre. Cuando salen, salen de `boss_scene` con los títulos de siempre («Rey Pútrido Ancestral Ascendente N»): `elder_title` no se tocó.
- **Pelea solo** (`EnemySpawner.stage_boss_fights_alone`, encendido). Mientras vive el jefe de etapa propio, y durante el respiro tras su muerte (`boss_relief_duration`), el spawner no saca nada: `BossSchedule.spawns_held()` corta el flujo, las hordas (`HordeSchedule.hold` da por pasada la que venza en la pelea) y todo lo que pase por `make_enemy_at` (jaurías, lluvia de enemigos). `EnemySpawner.is_holding(tree)` es la misma respuesta para quien solo tiene el árbol: el clima no empieza `enemy_rain` ni `enemy_tsunami`, y un disparador de jefe oculto (`SecretTrigger`) avisa con `held_text` sin gastarse. Los logs son `Spawns held: stage boss fights alone at …` y `Spawns resumed at …`.
- El jefe del bioma (`boss_scene`, en `boss_spawn_minute`: minuto 5, y minuto 8 en el Bosque Hueco, que antes trae a su minijefe) no cambia; si le tocara llegar con el jefe de etapa peleando solo, espera a que termine.
- Para darle un jefe de etapa propio a otro mapa: una escena de jefe (ver «Añadir un jefe») en el `stage_boss_scene` de su spawner. Si debe pelear por vidas y escalar por duración, lleva un `Health` con `guarded_health.gd` y un hijo `Scaling` con `stage_boss_scaling.gd`, como Mythos; ninguno de los dos sabe qué jefe lo usa.

### Las piezas de Mythos

| Pieza                                                                          | Dónde                                                                                                                                                                                                                                                                                                                           | Qué hace                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Mythos`                                                                       | `scripts/enemies/mythos.gd`, `scenes/enemies/Mythos.tscn`                                                                                                                                                                                                                                                                       | `extends MythosBody`. Fases, vidas y cuándo ataca. El nombre del archivo es su id de bestiario (`kills_mythos`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `MythosBody`                                                                   | `scripts/enemies/mythos/mythos_body.gd`                                                                                                                                                                                                                                                                                         | `extends BossBase`. Lo que los ataques le piden al cuerpo: ubicar un punto en la arena, moverlo, golpear el suelo marcar zonas de fuego (`spawn_fire_zone`), posarse y despegar (`land`, `take_off`). Pide el aviso en el suelo y el estallido de cada golpe (`warn_disc`, `blast`). Lleva además el nodo `Feel` (`feel`), le pide la dirección de vuelo a `MythosFlight` (entera entre ataques y, en medio de uno, la parte que ese ataque le deje: `_flight_share`) y decide hacia dónde mira. También apaga lo que los ataques dejaron (`_clear_hazards`, plumas en vuelo incluidas: `EnemyBolt.fizzle()` a cada saeta cuyo `launcher` es él) y lo saca del juego mientras parece muerto: `play_dead()` le quita la colisión y los grupos `enemies`, `boss` y `map_markers`, y `rise_again()` se los devuelve. Su suelo es el real (`AttackFloor`, ver «La regla de apoyado»): `safe_point`, `floor_point`, `glide_to` y `spawn_fire_zone` ven el tablero del Gran Puente y el estrado de una meseta, y su `_is_walkable` acepta además esos suelos altos (aunque queden cerca de un corte), así persigue al raider que se sube ahí. |
| `MythosRig` + `MythosPoses` + `MythosPoseTarget`                               | `scripts/enemies/mythos/mythos_rig.gd` (nodo `Visual`), `mythos_poses.gd`, `mythos_pose_target.gd`, `assets/shaders/phoenix_plumage.gdshader`, `phoenix_body.gdshader`, `phoenix_nova.gdshader`                                                                                                                                 | Lo que vuela. Poses de vuelo (`FLY`, `WINDUP`, `CAST`, `GLIDE`, `NOVA` y `HUNT`, con la que se le viene encima al raider), de tierra (`PERCH`, `REAR`, `SLASH` y `PROWL`, con la que lo acecha a pie), la caída (`DIVE`) y la brasa entre vidas (`ASHES`). El rig guarda dos `MythosPoseTarget`: lo que pide la pose y lo que se ve ahora, que lo persigue (`approach`). Mueve pivotes de nombre único (`%Hover`, `%Body`, `%Neck`, `%Head`, `%Jaw`, `%WingL/R`, `%HandL/R`, `%Tail`, `%Legs`, `%Nova`) y enciende sus chispas (`%Trail`, `%Burst`, `%Aura`). `flap_phase` es la fase de su aleteo, para quien acompañe cada golpe de alas. `ascend()` lo pasa a su forma renacida, `gaze_at()` le da un punto para seguir con la cabeza y `fly_at()` saca el modelo del cuerpo y lo lleva por el aire (la cinemática). La bola de luz es `MythosNova` (`mythos_nova.gd`, nodo `Visual/Hover/Nova`) y el resplandor del cuerpo, `MythosHalo` (`mythos_halo.gd`, nodo `Visual/Hover/Body/Halo`), que cambia de color con la forma sobre una copia propia de su material.                                                                 |
| `MythosGestures`                                                               | `scripts/enemies/mythos/mythos_gestures.gd` (nodo `Visual/Gestures`)                                                                                                                                                                                                                                                            | Gestos sueltos que se suman a la pose (`rig.gesture(&"roar")`, `screech`, `spit`, `flap`, `slam`, `swipe_left`, `swipe_right`, `flinch`, `stagger`, `shake`, `spin`) y el ladeo al moverse de costado. Cada ataque pide el suyo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `MythosMotion`                                                                 | `scripts/enemies/mythos/mythos_motion.gd` (nodo `Visual/Motion`)                                                                                                                                                                                                                                                                | Lo que el fénix hace solo: sigue a su blanco con la cabeza, la cola y las patas van atrasadas con rebote, se inclina y aletea más rápido al volar, CAMINA en tierra y cada tanto ladea la cabeza o mira a los costados. El paso avanza con los metros que recorre (con `leg_length` y `stride_degrees` los pies no patinan): una pata apoya y barre hacia atrás, la otra se recoge y pasa adelante, y el cuerpo baja y sube sobre la pata apoyada y se carga hacia ella. Es el único que mueve los pivotes `%LegL` y `%LegR`, y emite `stepped(left)` en cada pisada. Las manías usan su propio `RandomNumberGenerator`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| `MythosFlight`                                                                 | `scripts/enemies/mythos/mythos_flight.gd` (nodo `Flight`)                                                                                                                                                                                                                                                                       | Las dos posturas (en vuelo y en tierra), hacia dónde se mueve y a qué raider persigue. En vuelo lleva también la persecución (cruza la arena volando hacia un raider que se alejó) y, en la segunda fase, los fogonazos. `pose()` dice con qué pose se mueve ahora (`FLY` o `HUNT` en vuelo, `PERCH` o `PROWL` en tierra); la aplica él entre ataques y es la `rest_pose()` a la que los ataques vuelven.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `MythosPresence`                                                               | `scripts/enemies/mythos/mythos_presence.gd` (nodo `Presence`; las brasas son `Visual/StepEmbers` y `Visual/GustEmbers`)                                                                                                                                                                                                         | Lo que se siente cuando va hacia el raider: cada pisada (`MythosMotion.stepped`) retumba con un golpe sordo, un temblor y brasas bajo la pata; cada golpe de alas de la pose `HUNT` (lo detecta en `MythosRig.flap_phase`) levanta una ráfaga de brasas del suelo; y pide la viñeta de peligro a `MythosFeel.dread` según lo cerca que esté. Todo se apaga con la distancia al raider más cercano.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `MythosFeel`                                                                   | `scripts/enemies/mythos/mythos_feel.gd` (nodo `Feel`, un `CanvasLayer` con el `ColorRect` `Vignette`), `assets/shaders/dread_vignette.gdshader`                                                                                                                                                                                 | Lo que se siente de sus golpes. Los ataques dicen qué pasó: `shock(tamaño, punto)` con `LIGHT`, `HEAVY` o `CATACLYSM` (temblor de cámara que se apaga con la distancia al raider más cercano, pausa de impacto y, en el cataclismo, destello) y `dread(0-1)` en cada frame mientras cargan algo grande (la viñeta de peligro, que se va sola cuando dejan de pedirla).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `MythosArrival`                                                                | `scripts/enemies/mythos/mythos_arrival.gd` (nodo `Arrival`)                                                                                                                                                                                                                                                                     | Trae la cinemática y la transformación del mapa y las cuelga de la arena; sin cinemática, la entrada simple.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `MythosPurge`                                                                  | `scripts/enemies/mythos/mythos_purge.gd` (nodo `Purge`)                                                                                                                                                                                                                                                                         | La ola que quema a la horda al empezar la pelea.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `MythosRebirth`                                                                | `scripts/enemies/mythos/mythos_rebirth.gd` (nodo `Rebirth`)                                                                                                                                                                                                                                                                     | El paso de la primera fase a la segunda. La muerte fingida (`fall`: estalla como un jefe que muere y suelta los orbes de vida), lo que cambia en la forma renacida (nombre, color de la barra y de los avisos) y el renacer cuando no hay cinemática (aviso, columna de fuego, estallido, ondas, destello, cámara lenta y cartel).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `BossBurnout`                                                                  | `scripts/enemies/boss/boss_burnout.gd` (nodo `Burnout`)                                                                                                                                                                                                                                                                         | El desgaste: si una vida se alarga, el jefe pierde vida solo hasta que esa vida se acaba. No sabe qué jefe lo lleva.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `MythosMoveset`                                                                | `scripts/enemies/mythos/mythos_moveset.gd` (nodo `Moves`)                                                                                                                                                                                                                                                                       | Corre las esperas de los ataques y elige el próximo: de los que están listos, el que hace más que no se usa. `follow_up()` devuelve el ataque que otro encadena (`chain_to`), que sale sin pausa y sin mirar su espera.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `MythosMove` y sus ataques                                                     | `scripts/enemies/mythos/mythos_move.gd`, `mythos_volley.gd`, `mythos_fireballs.gd`, `mythos_dive.gd`, `mythos_tornados.gd`, `mythos_waves.gd`, `mythos_ring.gd`, `mythos_strafe.gd`, `mythos_dawn.gd`, `mythos_storm.gd`, `mythos_mill.gd`, `mythos_breath.gd`, `mythos_claws.gd`, `mythos_takeoff.gd` (hijos del nodo `Moves`) | Cada ataque es un nodo con sus exports: enfriamiento, alcance, daño, vida desde la que entra en la rotación (`unlock_life`) y desde la que sale (`retire_life`, 0 = nunca), postura (`stance`: vuelo, tierra o las dos), grito (`call_sfx`), cuánto sigue volando mientras lo hace (`flight_factor`) y qué ataque encadena (`chain_to`, `chain_from_life`, `chain_chance`). Cinco nodos reúsan un script con otros valores: `Deluge` el de `Fireballs`, `DiveChain` el de `Dive` (con `chain`), `Tide` el de `Waves` (con `return_waves`), `Charge` el de `Strafe` (una sola pasada, en la primera fase) y `Scorch` el de `Breath` (con `passes = 2`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `MythosVoice`                                                                  | `scripts/enemies/mythos/mythos_voice.gd` (nodo `Voice`)                                                                                                                                                                                                                                                                         | Sus gritos de pájaro: al empezar, en cada ataque, sueltos, al dolerle y al morir.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `Fireball`, `FireTornado`, `FireWave`                                          | `scripts/fx/fireball.gd`, `fire_tornado.gd`, `fire_wave.gd`, `scenes/fx/Fireball.tscn`, `FireTornado.tscn`, `FireWave.tscn`, `assets/shaders/fireball.gdshader`, `fire_tornado.gdshader`, `fire_wall.gdshader` (filas `fireball`, `fire_tornado`, `fire_wave` de `Pools`)                                                       | Los peligros grandes: la bola que cae en arco y estalla (con su cola de llama, `fire_tail.gdshader`, que apunta contra el rumbo, humo y brasas), el tornado que persigue y la onda que se abre a ras de suelo, seguida de una estela de llamas bajas (`wake_distance`). Cada uno lleva su propio tick; el jefe los apaga todos al morir (`fizzle`, `dissipate`). La bola estalla con un `FireBlast` (abajo), no con el `EmberBurst` de la Vara de brasas. `FireTornado.orbit()` lo hace girar alrededor de un punto mientras se cierra (la jaula) y `FireWave.open()` abre una onda que no salió del pool, y sirve para una que crece o para una que se cierra (radio inicial mayor que el final: la Marea) (la cinemática cuelga las suyas de su propio nodo, porque lo del pool cuelga de la arena y queda congelado durante la calma).                                                                                                                                                                                                                                                                                               |
| `FireBlast`, `FireSigil`                                                       | `scripts/fx/fire_blast.gd`, `fire_sigil.gd`, `scenes/fx/FireBlast.tscn`, `FireSigil.tscn`, `assets/shaders/fire_blast.gdshader`, `fire_shock.gdshader`, `fire_sigil.gdshader` (filas `fire_blast` y `fire_sigil` de `Pools`)                                                                                                    | Lo que se ve de un golpe de Mythos, sin dañar a nadie. `FireSigil` es su aviso en el suelo: un aro que marca desde el principio hasta dónde llega el golpe, una rueda de marcas y un relleno de brasas que crece (`show_disc(centro, radio, segundos, locked)`, `move_to()` para el que persigue); los ataques lo piden con `MythosBody.warn_disc()`. Los discos planos de `Telegraph` quedan para los pies de los tornados y para los demás jefes. `FireBlast` es el estallido en capas (bola que se deshace, anillo de choque, chispas, luz que ilumina el suelo y quemadura con grietas): `FireBlast.spawn(escena, punto, radio)`, o `MythosBody.blast()` desde un ataque.                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `ClawScar`, `PooledTrail`                                                      | `scripts/fx/claw_scar.gd`, `pooled_trail.gd`, `scenes/fx/ClawScar.tscn`, `assets/shaders/claw_scar.gdshader`, `fire_tail.gdshader`, `smoke_puff.gdshader` (fila `claw_scar` de `Pools`)                                                                                                                                         | Detalles que no dañan a nadie. `ClawScar.spawn(escena, punto, rumbo, largo)` deja en el suelo los tres tajos al rojo de un zarpazo, que se enfrían y se apagan (lo piden las Garras). `PooledTrail` es la estela de brasas de la pluma ardiente (`FireFeather.tscn` > `Trail`): arranca limpia cada vez que el pool vuelve a mostrar la pluma. `fire_tail.gdshader` es la cola de llama, sobre un cono, de las plumas, las bolas y la llama que baja del pico en el Aliento; `smoke_puff.gdshader`, el humo de la bola.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `FireBurst`, `FireBeam`                                                        | `scripts/fx/fire_burst.gd`, `fire_beam.gd`, `scenes/fx/FireBurst.tscn`, `FireBeam.tscn` (fila `fire_burst` de `Pools`; el chorro no sale del pool: cada nodo del Aliento instancia el suyo)                                                                                                                                     | Dos efectos hechos con los tramos de llama de `fire_wall.gdshader`, que no dañan a nadie (el shader funde los tramos vecinos donde se pisan, `seam`, y dibuja chispas que suben sobre las llamas). `FireBurst.spawn(escena, punto, radio, alto)` es la columna de fuego de los golpes grandes, con su fogonazo de luz. `FireBeam` es el chorro del Aliento: `warn()` dibuja las dos líneas bajas entre las que va a barrer y `blaze()`, llamado en cada frame con el ángulo de ahora, tres hileras de llamas (los bordes y una más alta al medio) que corren sobre el relieve, la llama `Jet` que une el pico de Mythos con el suelo y las brasas `Embers` que suben de todo el chorro; a quién quema lo decide `MythosBreath`.                                                                                                                                                                                                                                                                                                                                                                                                         |
| `MythosBolts`                                                                  | `scripts/enemies/mythos/mythos_bolts.gd`                                                                                                                                                                                                                                                                                        | Las tandas de plumas que comparten los ataques: abanico apuntado adonde va el raider, anillo a ras de suelo y `shot()`, una pluma suelta en una dirección (la Tormenta).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| `SafeCircle`                                                                   | `scripts/fx/safe_circle.gd`, `scenes/fx/SafeCircle.tscn` (fila `safe_circle` de `Pools`)                                                                                                                                                                                                                                        | El círculo a salvo del Amanecer: anillo y columna de luz dorados, que se distinguen del fuego de las dos fases.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `MythosZones`                                                                  | `scripts/enemies/mythos/mythos_zones.gd` (nodo `Zones`)                                                                                                                                                                                                                                                                         | Tope de zonas de fuego vivas y sus reglas: nunca junto a un raider caído ni pisando un círculo a salvo; bajo un raider en pie solo si el ataque lo pide y con aviso.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `FireZone`                                                                     | `scripts/fx/fire_zone.gd`, `scenes/fx/FireZone.tscn`, `assets/shaders/fire_zone.gdshader`                                                                                                                                                                                                                                       | Zona de fuego del pool: aviso y después lava.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `GuardedHealth`                                                                | `scripts/enemies/boss/guarded_health.gd` (nodo `Health`)                                                                                                                                                                                                                                                                        | Las vidas: frena los golpes en 2 HP hasta la última.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `StageBossScaling`                                                             | `scripts/enemies/boss/stage_boss_scaling.gd` (nodo `Scaling`)                                                                                                                                                                                                                                                                   | Vida de cada vida, agresividad y daño extra.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `MythosCinematic` + `MythosCinematicOverlay` + `BossSong`                      | `scripts/enemies/mythos/mythos_cinematic.gd`, `mythos_cinematic_overlay.gd` (nodo `Overlay`), `boss_song.gd` (nodos `Music` y `MusicReborn`), `scenes/enemies/mythos/MythosCinematic.tscn`                                                                                                                                      | Las dos cinemáticas (actos): la llegada y el renacer. En las dos: mundo congelado, la canción de esa fase, cartel y una cámara propia. El cartel (franjas negras, nombre, subtítulo, la indicación de saltar y los destellos) lo dibuja `Overlay`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `MythosCinematicCamera` + `MythosRebirthCamera` + `MythosSightline`            | `scripts/enemies/mythos/mythos_cinematic_camera.gd` (nodo `Camera`), `mythos_rebirth_camera.gd` (nodo `Rebirth/Camera`), `mythos_sightline.gd`                                                                                                                                                                                  | Las cámaras de los dos actos, con cuatro planos cada una (llegada: cometa, anillo, cielo y héroe; renacer: brasa, marea, columna y héroe). Eligen de qué lado filmar midiendo con `MythosSightline` el pasillo que va de ellas al jefe a la altura de los troncos (la copa de un árbol tapa aunque su tronco quede al costado, y los marcadores del mapa, grupo `map_markers`, también cuentan), buscan un lugar sin árboles delante para los planos a ras de suelo y corren el plano héroe a un costado de la party.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `MythosRebirthAct`                                                             | `scripts/enemies/mythos/mythos_rebirth_act.gd` (nodo `Rebirth` de la cinemática, con sus chispas `Gather` y `Shards`)                                                                                                                                                                                                           | Lo que se ve en el renacer: las cenizas se juntan, sube una columna de fuego del color de la segunda fase, ese color recorre el mapa (`HellTransformation.ascend`), Mythos toma su forma renacida dentro de la columna, estalla y grita. Sus efectos cuelgan de él, no del pool, y no dañan a nadie.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `MythosEntrance` + `MythosEntrancePath` + `MythosFireRing`                     | `scripts/enemies/mythos/mythos_entrance.gd` (nodo `Entrance` de la cinemática), `mythos_entrance_path.gd`, `mythos_fire_ring.gd` (nodo `Entrance/Ring`)                                                                                                                                                                         | Lo que el fénix HACE durante la calma: cae como un cometa, da una vuelta dejando un anillo de fuego, sube en espiral, cae a plomo, golpea el suelo y sale de una columna de fuego. El recorrido es una función del avance de la calma (saltar o pausar no lo desordena). La onda del golpe saca de la vista a la horda congelada (`MythosHordeVeil`, `mythos_horde_veil.gd`: solo toca `visible`) para que no tape el plano final; vuelve a verse al terminar la calma, cuando Mythos la quema.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `HellTransformation` + `HellDressing` + `HellSky` + `HellEmbers` + `HellSound` | `scripts/enemies/mythos/hell_transformation.gd`, `hell_dressing.gd`, `hell_sky.gd`, `hell_embers.gd`, `hell_sound.gd`, `scenes/enemies/mythos/HellTransformation.tscn`, `HellSmoke.tscn`, `assets/shaders/forest_ground.gdshader`, `burnt_prop.gdshader`                                                                        | El bosque se vuelve infierno, toma el color de la segunda fase cuando Mythos renace y después queda carbonizado. `HellEmbers` lleva las brasas y el humo (una nube por raider) y `HellSound`, el cruce del viento al fuego.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `FireTint`                                                                     | `scripts/fx/fire_tint.gd`, el uniform global `fire_ascend` (`project.godot`, `[shader_globals]`), `assets/shaders/fire_spark.gdshader`                                                                                                                                                                                          | El color del fuego para todo lo que arde a la vez: 0 es el de la primera fase y 1 el de la segunda. Los shaders de fuego (`fire_zone`, `fire_wall`, `fire_tornado`, `fireball`, `phoenix_nova`, `fire_spark` para las chispas, y los dos del mapa) mezclan hacia sus colores del grupo «Renacido»; lo que se pinta desde un script (los avisos, el brillo del suelo de un tornado, el cartel) lo lee con `FireTint.amount()`. Lo escribe `HellTransformation`, que lo deja en 0 cuando empieza otra llegada o la arena se va.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `WorldFreeze`                                                                  | `scripts/systems/world_freeze.gd`                                                                                                                                                                                                                                                                                               | Congela arena, raiders, director y reloj sin pausar el árbol.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `PartyPower`                                                                   | `scripts/systems/party/party_power.gd` (nodo `PartyPower` de `RunSystems.tscn`)                                                                                                                                                                                                                                                 | Daño por segundo de la party y puntaje de poder.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |

- **Vuela el rig, no el cuerpo.** El `CharacterBody3D` va por el suelo como todo enemigo: las armas barren el origen del cuerpo contra una ventana de altura, y el detector de voladores del harness no lo ve subir. Lo que flota es `Visual` (`MythosRig`): su nodo `Hover` sube, baja y se inclina, y las alas y la cola se animan ahí. `aim_height` apunta al torso y la cápsula de colisión lo cubre. Los ataques solo piden poses (`rig.set_pose`) y gestos (`rig.gesture`); lo que se mueve solo lo suma `MythosMotion`. El modelo son primitivas dentro de la escena: cintas (`RibbonTrailMesh`) para las plumas y esferas, conos y cilindros de tamaño 1 para el cuerpo, estirados por el transform de cada nodo, así pocos materiales sirven a todas las piezas. Está hecho para dar miedo: cuerpo de placas oscuras con grietas de fuego que laten (`seam_glow` de `phoenix_body.gdshader`), ojos rasgados bajo cejas en V, cuernos, púas en el lomo y los hombros, garras en las alas y patas largas con garras, cada una con su pivote (`LegL`, `LegR`) para caminar. La altura a la que se posa (`perch_height`) va con el largo de esas patas (`MythosMotion.leg_length`). Los dos shaders del fénix lo deshacen en una trama de puntos cerca de la cámara (`fade_near`, `fade_far`) para que no tape la pantalla.
- **Pelea solo.** Al terminar la calma, `MythosPurge` recorre a los enemigos vivos de cerca a lejos (`wave_speed`) y los saca con `EnemyBase.vanish()`: sin crédito, XP, botín ni contador del bestiario. Otro jefe que siguiera vivo muere con su pago de siempre; los siervos poseídos de la party no se tocan. Log: `Mythos purge: burned=… bosses=… took=…` (`bosses` son los jefes que mató). Desde ahí el spawner no saca nada hasta que Mythos muere (ver «El slot»).
- **Dos posturas** (`MythosFlight`). EN VUELO gira rápido alrededor del raider (`orbit_speed_factor`) a una distancia que «respira» alrededor de `air_distance` (`breath_metres`: cuando se achica se le viene encima), sube y baja (`lift_metres`, que llega al rig por `MythosRig.flight_lift`) y sigue girando mientras lanza los ataques que traen `flight_factor`. Si el raider se le acerca retrocede despacio (`retreat_speed_factor`), así corriendo se lo alcanza con armas cortas. Si se le va a más de `chase_from` metros (un portal, una carrera larga), no lo sigue por el suelo, donde las rocas lo trabarían: lo PERSIGUE volando derecho con `glide_to`, sin chocar con nada, hasta `chase_until`, y si en `chase_max_seconds` no lo alcanzó (quedó fuera de su arena) deja de intentarlo un rato. En la segunda fase además da FOGONAZOS (`blink_every`): cruza de un tirón al otro lado del raider. Mientras cruza (`is_crossing`) no empieza ataques. La Picada lo deja EN TIERRA (`Mythos.land`): camina hacia el raider hasta `ground_distance`, usa sus ataques de tierra y, pasados `ground_seconds`, despega con el Aletazo (`Mythos.take_off`). Cambia de raider cada `focus_seconds`. Si el raider se aleja más de `ground_leash` despega antes. Las ventanas para pegarle con armas cortas son los descansos tras la Picada y tras las Garras (`recover` de cada una). **Cuando va hacia el raider se nota**: en vuelo, al dejar de girar para acortar la distancia (o al perseguirlo) toma la pose `HUNT` (baja, se tiende con la cabeza por delante y el pico abierto, bate las alas hondo lanzándose con cada golpe, lleva las garras abiertas y deja una estela) y chilla (`hunt_sfx`); en tierra lo acecha con la pose `PROWL` (cabeza gacha, alas abiertas como un manto) caminando a embestidas (`stride_seconds`, `stride_rest`). `MythosPresence` le pone el peso: pisadas que retumban, ráfagas de brasas y la viñeta que se cierra.
- **Dos fases, y la segunda es una sorpresa** (`GuardedHealth`, `life_shares` con dos entradas). Nada en la primera fase avisa que hay otra: la barra no muestra fases y su nombre es solo «Mythos». Con la guarda armada ningún golpe lo baja de `GUARD_HP` (2): al llegar ahí emite `guard_reached` y Mythos **parece morir** (`Mythos._on_life_spent`): grito de muerte, el estallido de un jefe que cae (`Juice.boss_died`), orbes de vida (`ash_orbs`: la única curación de la pelea), la barra se va, la canción se apaga y las llamas del mapa bajan (`HellTransformation.falter`). Mientras tanto el cuerpo queda fuera del juego (`MythosBody.play_dead`): invulnerable, sin colisión y fuera de los grupos `enemies`, `boss` y `map_markers`, así ningún arma le apunta y el mapa no lo marca. Pasados `fakeout_seconds` empieza el **renacer**: con cinemática es su segundo acto (`MythosCinematic.play_rebirth`, ver «La calma»); sin ella corre en plena pelea desde `MythosRebirth` (disco de aviso, columna de fuego, estallido, ondas, destello, cámara lenta y cartel). Renace en su **forma renacida** (`rig.ascend`): más grande, de otro color (los shaders del fénix mezclan hacia su paleta `ascended_*` con el uniform por instancia `ascend`) y con las piezas de los pivotes `Ascended*`. Sus avisos y destellos pasan a `ascended_telegraph_color` y `ascended_impact_color`, y todo el fuego y el mapa cambian de color con él (`FireTint`, ver «Infierno y bosque carbonizado»). La segunda fase trae más agresividad (`aggression_per_life`) y otro repertorio (`unlock_life = 2`, `retire_life = 2`). Solo la última vida suelta la guarda, así que **`Health.died` se emite una sola vez**: de esa señal cuelgan la puerta de etapa, el alivio de spawns, `bosses_killed`, las gemas y los cofres.
- **Barra del jefe.** `BossBar` se dibuja entera en su `_draw` (marco, rastro del daño, relleno, marcas y, si el jefe lleva la cuenta, un rombo por fase) y lee por duck-typing `bar_title()`, `bar_color()`, `bar_visible_changed(shown)` y, para los rombos, `lives_changed`, `lives_left()` y `lives_total()`. Mythos **no** expone la cuenta de vidas, a propósito: su segunda fase es una sorpresa. Cuando parece morir emite `bar_visible_changed(false)` y la barra se va; al renacer emite `true` y la barra vuelve a leer nombre, color y vida máxima y se llena desde cero («Mythos renacido»). Una vida máxima nueva con otra proporción también es una fase nueva y la barra se llena desde cero; con la misma proporción (así recalcula `LobsterLife`) es la misma barra con más o menos vida detrás, y se reescala sin moverse (`RESCALE_SLACK`). Si el jefe que seguía muere y queda otro vivo, pasa a ese (`_follow_another_boss`).
- **Ataques.** Todos avisan antes de dañar y casi todos apuntan adonde el raider VA a estar (`MythosBolts.predicted`). `MythosMoveset` elige, de los listos para su postura, el que hace más que no se usa, y Mythos deja el log `Mythos move: <nodo> life=… at …`. El tope del adelanto (`max_lead` de cada ataque) es para un raider a su velocidad base y crece en proporción si corre más rápido (`MythosBolts.speed_ratio`, hasta `LEAD_GROWTH_MAX`). Algunos ataques salen encadenados, sin pausa (`chain_to`): el Aletazo encadena Plumas ardientes, la Jaula de tornados a veces Bolas de fuego, el Aliento a veces una Picada y, en la segunda fase, la Pasada de fuego a veces el Diluvio. Un ataque encadenado no encadena otro. Los golpes avisan a `MythosFeel` de su tamaño.
  - En vuelo, en la primera fase: **Plumas ardientes** (`mythos_volley.gd`: tandas en abanico de `FireFeather.tscn`; también las lanza posado), **Bolas de fuego** (`mythos_fireballs.gd`: bolas enormes en arco que estallan donde se avisó y dejan fuego), **Jaula de tornados** (`mythos_tornados.gd`: un anillo de diez o más tornados alrededor de cada raider que gira, se cierra y, al cerrarse, estalla en una onda de fuego; se sale por un hueco a tiempo, cruzando el muro o quedándose en el ojo y saltando la onda), **Ondas de fuego** (`mythos_waves.gd`: anillos de llamas que se abren desde él y se esquivan SALTANDO), **Cerco de brasas** (`mythos_ring.gd`: anillo de zonas con un hueco y estallido del centro) **Picada** (`mythos_dive.gd`: se remonta y el disco de aviso PERSIGUE al raider, `Telegraph.spawn_moving_disc`; a `lock_seconds` del golpe el disco se clava, un segundo aviso lo marca y cae como un cometa: golpe, columna de fuego y onda; lo deja en tierra), **Embestida** (el nodo `Charge`: una pasada rasante por donde va el raider) y **Aliento de fuego** (`mythos_breath.gd`: toma aire mientras dos líneas de llamas marcan entre dónde y dónde va a barrer, y suelta un chorro que barre la arena; quema una vez por pasada a quien alcance en el suelo, y se esquiva saltándolo, saliendo de su alcance o pegándose a Mythos, donde no llega).
  - La segunda fase cambia el repertorio. Plumas ardientes, Bolas de fuego, Ondas de fuego, Picada, Embestida y Aliento de fuego se retiran (`retire_life = 2`) y entran sus versiones grandes: **Tormenta de plumas** (`mythos_storm.gd`: gira sobre sí mismo soltando plumas en varios brazos que rotan, como un aspersor; se esquiva tomando distancia y pasando por los huecos), **Picada en cadena** (el nodo `DiveChain`: `chain` picadas seguidas, cada una con su disco de aviso), **Marea de fuego** (el nodo `Tide`: ondas que se abren y después vuelven desde lejos cerrándose sobre él, `return_waves`) y **Molino de tornados** (`mythos_mill.gd`: aspas de tornados alrededor de él que giran como un molino; se esquiva yendo hacia adentro, pasando entre dos tornados de un aspa o saliendo de su alcance). Siguen la Jaula de tornados y el Cerco de brasas, y se suman **Pasada de fuego** (`mythos_strafe.gd`: vuelo rasante que deja una pared de fuego), **Aliento abrasador** (el nodo `Scorch`: el Aliento que barre, se detiene y vuelve sobre lo barrido), **Diluvio de fuego** (el nodo `Deluge`: bolas que caen del cielo sobre toda la zona, y una sola cada tanto de fondo) y **Amanecer** (`mythos_dawn.gd`: estallido en toda la arena del que solo salvan los círculos a salvo, `SafeCircle`; un raider caído siempre queda dentro de uno).
  - En tierra: **Garras** (`mythos_claws.gd`: zarpazos avisados, avanzando) y **Aletazo** (`mythos_takeoff.gd`: el despegue, con golpe alrededor y una onda de fuego; no entra en la rotación, lo dispara `MythosFlight.wants_takeoff`).
- **Música.** Cada fase tiene su canción (`Music` y `MusicReborn` en `MythosCinematic.tscn`); un hueco vacío deja esa fase sin música. Durante una cinemática la canción la sigue y se detiene con la pausa; desde que empieza la pelea no se corta con ninguna pausa del juego (subidas de nivel, vendedor, menú): `BossSong.set_pausable`.
- **Zonas de fuego** (`FireZone`, fila `fire_zone` de `Pools`). Primero el aviso (un aro y un relleno que crece) y después lava que daña **solo a raiders en pie** dentro del disco. Una zona se apaga sola si un raider cae cerca (`downed_clearance`), así siempre se lo puede reanimar. `MythosZones` respeta `max_live_zones`, nunca deja nacer una junto a un raider caído ni sobre un círculo a salvo, y bajo un raider en pie solo las que el ataque pide así, con al menos `min_warn_on_raiders` segundos de aviso; al morir Mythos las apaga todas.

### Escalado por duración (`StageBossScaling`)

La vida de cada vida es el daño por segundo que la party le hace a **un solo cuerpo**, por los segundos que le tocan a esa vida.

- **Objetivo**: `target_fight_seconds` (165) repartido con `life_shares` (0.18, 0.36, 0.46; la cantidad de entradas es la cantidad de vidas), descontando lo que duran los renaceres.
- **Primera vida**: `PartyPower.focus_dps(dps_window_seconds)` por `focus_on_boss` (la parte del tiempo en que la party lo tiene a tiro: de lejos solo le llegan las armas de alcance). En co-op el aporte de cada jugador extra se rebaja con `extra_player_focus`, porque el jefe acosa a un raider a la vez y los demás no siempre lo tienen a tiro. Ese daño se midió contra la horda, que infla a las builds de área y castiga a las de un solo blanco, así que se acota entre `power_check_low` y `power_check_high` veces lo que predice el puntaje de poder (`jugadores × expected_dps_base × exp(expected_dps_growth × puntaje / jugadores)`).
- **Vidas siguientes**: el daño que el jefe recibió de verdad (el de la vida que terminó mezclado con el de toda la pelea, `recent_life_weight`) y el tiempo que queda del objetivo: una vida que se alargó la pagan las siguientes.
- **Piso**: el `Health.max_hp` de la escena del jefe (2000 en `Mythos.tscn`), ya multiplicado por vuelta, dificultad y tamaño de party en `spawn_boss`, repartido entre las vidas. Con el piso la pelea puede durar más que el objetivo. **Techo**: `max_hp_over_floor` veces el piso.
- **Ventaja**: de lo que la party supere al daño de referencia (piso / objetivo), el jefe absorbe `advantage_absorbed` como vida y el resto acorta la pelea; `min_fight_seconds` es lo mínimo que dura con el daño estimado.
- **Agresividad** (0-1, la leen los ataques: más proyectiles y zonas, pausas más cortas): jugadores extra × `aggression_per_extra_player` + puntaje × `aggression_per_power` + vidas pasadas × `aggression_per_life`. **Daño**: los factores de `spawn_boss` más `damage_per_power` × puntaje, con techo `damage_power_cap`.
- **Desgaste** (`BossBurnout`): cada plan trae `burnout_after` (el tiempo previsto de esa vida por el export `burnout_after`, 1.5) y `burnout_drain` (la vida entera en `burnout_seconds`, 25). Pasado ese tiempo el jefe se consume solo, con el aviso del HUD y el log `Mythos burnout: after=… drain=…`. Es el tope de la pelea: sin horda no hay XP para mejorar a mitad de pelea, y una party que casi no le pega no debe quedar atascada. Ese daño no cuenta como daño de la party al calcular la vida siguiente.

### Poder de la party (`PartyPower`)

- `WeaponBase.deal_damage` avisa cada golpe (`PartyPower.record_weapon_damage`). El medidor lo guarda en baldes de un segundo de `RunState.run_time`, que se detiene con la pausa.
- `dps(ventana)` es el daño **aplicado** por segundo. `focus_dps(ventana)` usa el daño **tirado** y, por arma, solo el golpe más fuerte de cada frame de física: lo que esa arma le haría a un solo cuerpo.
- `score()` suma pesos exportados: arma, niveles de arma, evolución, ascensión, tomos y sus stacks, objetos y power-ups activos. `breakdown()` lo separa por tipo.
- Cada `log_interval` segundos imprime `Party power: t=… players=… dps=… focus=… score=… weapons=… tomes=… items=… powerups=… pets=…`.
- Lo que no pasa por `deal_damage` (veneno, espinas, reflejo, siervos del nigromante, meteoritos, bloques de la suerte) no se mide aquí. Las vidas siguientes del jefe lo corrigen, porque usan el daño que recibió de verdad.

### La calma: cinemática, mundo congelado y canción

- Mythos llega invulnerable y quieto (`Phase.ARRIVAL`) e instancia **bajo la arena** `HellTransformation` y `MythosCinematic`: mueren con ella en el cambio de etapa. El CUERPO no se mueve en toda la calma (congelado, el suelo está fuera de la física); lo que se ve volar es el modelo, que `MythosEntrance` lleva con `MythosRig.fly_at()` hasta que golpea el suelo. Desde ahí vuelve a sus poses, y el frente de fuego del mapa arranca en ese momento (`HellTransformation.begin(origin, seconds, front_delay)`). Los efectos de la entrada (anillo, estela, escombros, onda y columna de fuego) cuelgan del nodo `Entrance`, no del pool, y no dañan a nadie. Al congelar el mundo la cinemática recupera los números de daño que estaban en el aire (`Pools.release_live_of`).
- **El reloj es tiempo de juego.** La llegada dura `calm_seconds` y el renacer `rebirth_seconds` en toda partida, con canción o sin ella, y el menú de pausa los detiene. Cada uno dura lo que la calma con que empieza su canción, así la pelea arranca en el golpe de la música. Cuando termina la llegada, la cinemática llama a `Mythos.finish_calm()`; cuando termina el renacer, a `Mythos.finish_rebirth()`.
- **El renacer es el segundo acto** (`MythosCinematic.play_rebirth`, lo pide `Mythos._begin_rebirth` cuando termina la muerte fingida). El mundo se congela igual que en la llegada, la canción de la primera fase le deja el lugar a la de la segunda (`BossSong.hand_over`, `handover_seconds`) y `MythosRebirthAct` dispara cada momento por fracciones del acto: brasa, columna de fuego (ahí arranca `HellTransformation.ascend`, que termina justo en el estallido), forma renacida, estallido y grito. El cartel muestra `Mythos.reborn_title()` con `reborn_subtitle_text` en el color de la segunda fase. Si la escena de Mythos no trae cinemática, el renacer corre sin congelar nada (`MythosRebirth`) y el mapa cambia de color igual (`Mythos.ascend_world`).
- **Mundo congelado** (`WorldFreeze`): pone `process_mode = DISABLED` a los grupos `arena_root`, `player`, `downed_players` y `world_director` y detiene el reloj de `RunState`. No usa `get_tree().paused`: el menú de pausa no abre sobre un árbol ya pausado, y el harness cuelga la partida de un nodo siempre activo. Lo que debe seguir (la cinemática, Mythos y la transformación) pasa antes a `PAUSABLE`. Durante la calma no hay daño, spawns, eventos ni clima que empiece, ni UI que se abra sola. Dos congelados pueden solaparse, en cualquier orden: todas las instancias llevan una sola cuenta, cada nodo guarda el `process_mode` de antes del primero que lo tocó y sigue congelado (o vivo) mientras algún congelado en curso lo pida; el mundo y el reloj vuelven con el último. Un congelado cuyos nodos ya no existen (una partida liberada sin descongelar) sale de la cuenta. `WorldFreeze.exempt(nodo)` deja un nodo vivo en todo congelado, el actual y los que vengan (la Langosta Azul al morir). Igual que la pantalla (`BossScreen`, ver «Pantalla»), aunque `BossSchedule` tampoco trae dos llegadas juntas.
- **Pantalla**: `hud.set_cinematic(true)` oculta el HUD, los minimapas y el mapa de Tab; el grupo `split_screen` se oculta y la cámara de la cinemática toma el viewport raíz, así en co-op se ve una sola vista a pantalla completa. Al terminar le devuelve al viewport raíz **la misma cámara que tenía antes** (`clear_current(false)` y `make_current()` sobre la anterior): cuando una cámara activa se suelta o sale del árbol, Godot le pasa el turno a cualquier otra del viewport, y sin esto el viewport raíz quedaría con una distinta de la que tenía. No se crean ni se quitan vistas: el conteo de `world_views` no cambia. Todo esto lo hace `BossScreen` (`scripts/enemies/mythos/boss_screen.gd`, con preload), que comparten las dos cinemáticas de jefe (esta y la entrada de la Langosta Azul): si se solapan, el HUD y la pantalla dividida vuelven recién con la última que suelta, la que está en pantalla deja la cámara de la que sigue (o la del raider) y la que suelta debajo de otra le pasa su cámara de antes. El cartel va en la capa 9 (`UiLayers`): franjas negras, el `boss_title`, `subtitle_text` y la indicación de saltar.
- **Saltar**: cualquier raider mantiene `skip_action_name` (`interact`) durante `skip_hold_seconds`. La pelea empieza (o sigue) ya, el mapa salta a como queda al terminar ese acto (`HellTransformation.finish_now`, y en el renacer también `ascend_now`) y la canción al final de su calma. Quien ya traía la acción apretada primero tiene que soltarla.
- **Canciones** (`BossSong`, nodos `Music` y `MusicReborn`): suenan por el bus `Music` y cada una arranca con su acto. `follow(reloj, delta)` la reacomoda con `seek` si se desfasa más de `resync_threshold`; con el driver de audio `Dummy` (corridas sin ventana) nunca lee su posición, que ahí corre con el reloj de pared. Cuando una canción se acaba vuelve al **final de su calma**, no al principio (`loop_offset` sobre una copia del recurso). Cuando Mythos parece morir y cuando muere de verdad, `fade_out()` (`fade_seconds`). Una canción puede ir **adelantada** a su acto (`lead_seconds`): `follow` y `jump_to` suman ese adelanto, así su parte fuerte cae esos segundos antes de que el acto termine. Si el acto se anuncia con tiempo, arranca sola antes que él: al fingir su muerte, `MythosArrival.feign_death(segundos)` le pasa a la cinemática cuánto falta para el renacer (`fade_out_song(rebirth_in)`), esta avisa a la canción de la segunda fase con `cue(espera, loop_from)` y apaga la de la primera antes de que la otra suene; la canción arranca `lead_seconds` antes del renacer (log `Boss music: started ahead of its act lead=…`) y `start()` no la corta. Sin aviso, `start()` la empieza ya avanzada.
- **Salidas**: una sola, `_teardown(reason)`. La disparan `RunManager.run_ended` (muerte de la party o extracción), `_exit_tree` (cambio de etapa, salir al menú) y un jefe que desaparece. Devuelve el mundo, el HUD, la pantalla dividida y la cámara, y corta la canción.

### Infierno y bosque carbonizado (`HellTransformation`)

- **Nunca toca un recurso compartido**: la escena de la arena y los modelos glb comparten sus materiales con la vuelta siguiente, con otros mapas y con el fondo del menú. `HellDressing` duplica el material del suelo (`forest_ground.gdshader`) y pone como override una copia de `prop_material` (`burnt_prop.gdshader`) **por tipo de superficie** en las mallas de `arena_bounds` y `scatter_keepout` (menos los `Interactable`): unas 360 mallas, seis materiales. Ningún prop recibe nodos nuevos.
- **El frente de fuego** son tres uniforms en esas copias (`burn_origin`, `burn_radius`, `burn_edge`), más `heat` y `ash` para enfriar. Avanza desde donde llegó Mythos durante la calma. Un **segundo frente** (`ascend_origin`, `ascend_radius`) lleva el color de la segunda fase desde las cenizas cuando renace (`ascend(origin, seconds)`): detrás de él la lava y las llamas del mapa usan sus colores `ascended_*`, y `FireTint` cambia a la vez el fuego de los ataques (en `ascend_tint_seconds`). Mientras Mythos parece muerto, `falter(seconds)` baja `heat` hasta `falter_heat`; el renacer lo devuelve a 1.
- **Cielo** (`HellSky`): `WorldDirector.rebase_sky()` → `SkyTint.rebase()` entrega el `Environment` propio de la arena (el mismo que tiñen los climas) y cambia el cielo «original» al que vuelven: el del infierno al empezar, el del infierno renacido en la segunda fase (grupo «Cielo renacido») y el carbonizado al enfriarse. Así un clima que empieza o termina durante la pelea o después nunca devuelve el verde, y la transformación nunca escribe en un `Environment` que ya no está puesto. Mientras el cielo está cambiando (el avance del fuego y el enfriamiento) lo reemplaza en **cada frame**: `rebase()` corta el tinte o la vuelta de clima que estuviera en curso, así en esos segundos el sol y el ambiente tienen un solo dueño. El `Sky` y su material se copian. `HellSky` lleva además el **resplandor** del fuego (`set_glow`, que `HellTransformation` mueve con el calor del mapa: sube al encenderse el infierno, baja en la muerte fingida y se apaga al carbonizarse): el glow del `Environment`, con sus valores en el bloque «Edita aquí» de `hell_sky.gd`. Es lo que le da halo a todo lo que arde; fuera de la pelea con Mythos el `Environment` no trae glow.
- **Horizonte y sonido**: tiñe los materiales del `Backdrop` (que ya son de cada instancia), apaga el viento del bosque (`AmbientBed`) y enciende `FireBed` (`hell_fire.wav`); el viento no vuelve con el bosque carbonizado.
- **Partículas**: una nube de brasas y una de humo por raider (cada vista de la pantalla dividida tiene las suyas). El humo vive en `HellSmoke.tscn` porque una escena con dos `GPUParticles3D` con material de proceso deja un shader sin liberar al cerrar sin ventana.
- **Estados** (`state_name()`): `green`, `igniting`, `hell`, `cooling`, `charred`. Por dentro hay dos más, `ASCENDING` y `REBORN` (la segunda fase), que hacia afuera siguen siendo `hell`. Al morir Mythos, `cool_down()`: las llamas se apagan, el follaje quemado se deshace y queda humo hasta que la party cruza el portal.
- **No hay nada que deshacer**: todo cuelga de la arena o es una copia, así que se va con ella. La arena no gana nodos, y `MenuBackdrop.STRIPPED_NODES` no cambia. El color del minimapa se lee de `Backdrop.ground_color` al empezar la etapa y no cambia con el infierno.

### Logs del jefe de etapa

`Boss spawned: Mythos at …`, `Mythos scaling: life=… players=… dps=… power=… hp=… budget=…s source=… measured=… expected=… clamp=… aggression=… damage=x…` (al llegar y en cada renacer), `Mythos calm started:`, `Mythos fight started: calm=…s skipped=…`, `Mythos life over: life=… took=…s`, `Mythos fight over: took=…s lives=…`, `Boss cinematic: started / ended / teardown reason=…` (las dos primeras terminan en `act=arrival` o `act=rebirth`), `Boss music: fading out over …s / stopped`, `Hell transformation: begin / hell / ascending / reborn / cooling / charred` y `Stage boss slain: Mythos at …`. El prefijo es el `boss_title`, así que otro jefe con las mismas piezas imprime el suyo.

## Arenas de jefe

Un jefe puede pelear en un **campo de batalla propio**, fuera del mapa de la etapa. A su hora el equipo deja el mapa, pelea en la arena del jefe y vuelve por un portal **al mismo mapa, tal como lo dejó** (cofres, altares, zona explorada, clima), sin la horda. Qué jefe tiene arena, y con qué escenas, es **dato**: una fila de `BossArenaCatalog`. Hoy la tiene la Langosta Azul (el Cementerio de barcos); los demás jefes llegan al mapa como siempre.

### Las piezas

| Pieza              | Dónde                                                                                 | Qué hace                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `BossArenaCatalog` | `scripts/systems/catalogs/boss_arena_catalog.gd`                                      | Una fila por jefe con arena: `boss_scene` (la escena que nombra el spawner del mapa; con ella se encuentra la fila), `arena_scene`, `omen_scene` y `omen_seconds`, `cinematic_scene`, `portal_scene`, `exit` y `exit_delay`. La cabecera explica cada campo. `instance_of(row, key)` crea cada pieza y le deja su escena en un meta: la instancia mantiene viva la escena de la que salió (en un mapa la sostiene el spawner; aquí, nadie más).                                                                                                                             |
| `BossArenaHost`    | `scripts/world/run/boss_arena/boss_arena_host.gd`, nodo `BossArenaHost` de `Run.tscn` | El anfitrión: decide cuándo pasa cada paso del viaje y lo anuncia con una línea `Boss arena:` y una señal (`omen_beginning`, `trip_began`, `stage_suspending`, `arena_entered`, `arena_leaving`, `stage_restored`, `trip_abandoned`). No tiene nada de ningún jefe en particular.                                                                                                                                                                                                                                                                                           |
| `TripCast`         | `trip_cast.gd`                                                                        | Lo que el viaje pone en escena: crea, guarda y libera el presagio, la cinemática, la arena, el jefe y el portal de la fila, y lleva la cuenta entre la muerte del jefe y su salida. Cada escena cumple su contrato por nombre.                                                                                                                                                                                                                                                                                                                                              |
| `SuspendedStage`   | `suspended_stage.gd`                                                                  | La arena de la etapa mientras espera **fuera del árbol**: la saca, la guarda entera y la vuelve a colgar. También termina la caída de los enemigos que estaban muriendo (`finish_dying`), mata a los otros jefes vivos (`slay_rival_bosses`) y barre la horda que quedó (`sweep_horde`).                                                                                                                                                                                                                                                                                    |
| `TripParty`        | `trip_party.gd`                                                                       | El equipo: dónde estaba cada raider al partir y cómo vuelve ahí (`remember`, `place_back`), lo que cada uno suelta o vuelve a publicar al cambiar de mundo (`clear_weapon_fields`, `notify_world_changed`) y el botín que se lleva de la arena (`collect_loot`). Llega a los raiders por sus grupos, nunca por `Player`.                                                                                                                                                                                                                                                    |
| `BossArena`        | `boss_arena.gd`                                                                       | Raíz de la escena de una arena de jefe (`extends Arena`). No llama a `on_stage_started`: no es una etapa, así que el director, el clima, la niebla y el minimapa siguen siendo los de la etapa.                                                                                                                                                                                                                                                                                                                                                                             |
| `BossField`        | `boss_field.gd`                                                                       | Los límites del campo, en el grupo `arena_bounds`: un claro redondo (`clearing_radius`), las coberturas (cuerpos del grupo `boss_cover`; su huella sale de sus formas de colisión) y un anillo de paredes sin dibujo en el borde. Responde por nombre lo mismo que el scatter de un mapa (`is_walkable`, `can_place`, `nearest_place`, `random_walkable_point`…), más `blocks_path(from, to, clearance)` para un jefe que desliza su cuerpo y `clears_drops()`: lo que el jefe suelta al morir cae en el lugar libre más cercano (`EnemyLoot.drop_point` y `pickup_point`). |
| `CoverPerch`       | `cover_perch.gd`                                                                      | La regla de las coberturas, que `BossField` aplica en cada frame de física: un raider de pie o caído encima de una, a más de `perch_height` de la arena, baja pasados `perch_seconds` al lugar libre más cercano (`Boss field: raider stepped off a cover at …`). Así nadie pelea desde donde el jefe no alcanza, y a un caído se lo reanima desde el suelo.                                                                                                                                                                                                                |
| `GroundedProps`    | `grounded_props.gd`                                                                   | Un grupo de piezas cuya altura en la escena se lee como «metros sobre el suelo»: al entrar al árbol apoya cada hijo en el terreno.                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `BossOmen`         | `boss_omen.gd`                                                                        | El presagio en el mapa: tiñe el cielo (con `HellSky`, como el infierno de Mythos) y muestra la tarjeta del aviso con su cuenta. `release()` devuelve el cielo.                                                                                                                                                                                                                                                                                                                                                                                                              |
| `BossArenaPortal`  | `boss_arena_portal.gd`, `scenes/world/boss_arenas/BossArenaPortal.tscn`               | El portal de regreso (un `Interactable` con el aspecto de `PortalVisual`): tarjeta con cuenta regresiva, flecha de objetivo del HUD y cierre solo.                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `StickerNotice`    | `scripts/ui/game/sticker_notice.gd`, `scenes/ui/StickerNotice.tscn`                   | La tarjeta de aviso (un título y una línea que cambia), con el aspecto de las tarjetas del menú principal. La usan el presagio y el portal; se oculta con el HUD durante una cinemática.                                                                                                                                                                                                                                                                                                                                                                                    |

### El viaje, paso a paso

1. **Presagio.** `omen_seconds` antes de la hora del jefe, `BossSchedule._tick_mini_boss_trip` pide `BossArenaHost.begin_omen(fila, segundos)` (`Boss omen: <jefe> in=…s sun=<antes>-><lleno> at …`). Si queda menos tiempo que eso, el presagio dura lo que quede: nunca se salta. La partida sigue normal; desde aquí los demás jefes del mapa esperan.
2. **Ida.** A su hora, `begin_trip(fila, horario)`. Si no puede empezar (toda la party caída, un fundido o un cambio de etapa en curso) devuelve `false` y el horario reintenta en el próximo tick: **el hueco del jefe se gasta solo cuando el viaje arranca**. Cierra lo que tenga la pausa (`blocking_ui_closable` → `dismiss`), anota dónde está cada raider, mata con su pago a otro jefe que siga vivo (el jefe de etapa y uno de varias vidas se salvan) y arranca la cinemática de la fila. Sin cinemática, el cambio de mundo va dentro de un fundido.
3. **Cambio de mundo.** Con la pantalla tapada, la cinemática pide `prepare_departure()` (el presagio devuelve el cielo y terminan de irse los enemigos que estaban cayendo: eso tiene que asentarse con el mapa todavía en el árbol) y, unos frames después, `enter_arena()`. En ese frame: la arena de la etapa sale del árbol (`Boss arena: left <mapa> for <arena> at … party=N`), la del jefe entra como la arena viva (`RunRoot.set_live_arena`), el equipo aterriza en su `SpawnPoint` (`run_systems.place_party`) y nace el jefe en `BossPoint`, colgado del spawner de la arena (`Boss arena: entered <arena> at …`). `BossSchedule.on_trip_boss` le da el grado, los contadores y la línea `Boss spawned:` de cualquier jefe.
4. **Pelea.** Al empezar a pelear, el jefe pide `sweep_stage_horde()`: la horda normal que quedó en el mapa guardado se va sin pagar nada. Los siervos poseídos se quedan.
5. **Salida.** `exit_delay` segundos después de la muerte del jefe se abre el portal de la fila cerca de `PortalPoint` (`Boss arena: portal opened at … closes_in=…s`). Cualquier raider en pie dentro de su anillo se lleva a todo el equipo, caídos incluidos; si nadie lo toma, a los `close_seconds` se cierra y se los lleva igual. El portal solo pide la salida (`request_exit(reason)`); adónde lleva lo dice el campo `exit` de la fila (hoy `"return"`: `Boss arena: returning reason=portal|timeout at …`).
6. **Vuelta**, dentro de un fundido: las gemas y los orbes que quedaron en la arena se reparten al equipo (un cofre sin abrir se pierde con ella), lo que los pools tenían vivo en la arena vuelve a sus pools (`Pools.release_live_under`: solo lo de esa arena), la arena se libera con `free()`, la de la etapa vuelve a colgarse y cada raider vuelve al punto donde lo tomaron (`Boss arena: back in <mapa> at … away=…s`). El horario se entera (`on_trip_over`) y los spawns vuelven tras el respiro de siempre (`boss_relief_duration`), contado desde la vuelta.

Un viaje que termina con la partida (toda la party caída o alguien extrajo, también durante el rapto) o con un cambio de etapa imprime, en lugar de las dos últimas líneas, `Boss arena: abandoned reason=wipe|extract|advance at …`: la partida terminó en la arena (toda la party caída, o alguien extrajo) o un cambio de etapa se la llevó (`RunRoot._swap_stage` llama a `abandon_trip`, que libera la arena del jefe y deja la de la etapa otra vez como la viva para que el desmontaje de siempre la recorra). «Salir al menú», reintentar o cerrar el juego no imprimen nada: solo liberan la arena guardada (`BossArenaHost._exit_tree`). Un viaje que no puede cambiar de mundo (la escena de la fila no es una `BossArena`) se suelta con un error en el log: el equipo se queda en el mapa, el horario de jefes se entera (`on_trip_over`) y el minijefe se pierde esa etapa.

### Por qué la etapa sale del árbol

- **Un solo mundo a la vez.** Unas veinte llamadas toman el primer nodo de `arena_bounds`, `Terrain.find` toma el primero de `terrain` y los poderes llaman al grupo `enemy_spawner`. Fuera del árbol, la arena de la etapa no procesa, no choca, no se dibuja, no ilumina, no suena y no responde a ningún grupo. Dejarla dentro, dormida y oculta, dejaría dos arenas respondiendo a las mismas búsquedas y dos `WorldEnvironment`.
- **Lo que es de la etapa pero vive en `RunSystems` se duerme a mano, sin reiniciarlo**: el `WorldDirector` (`suspend_stage()` / `resume_stage()`: eventos, clima, balizas y portal de salida quedan donde están), la niebla (`FogOfWar.set_away`) y el minimapa y el mapa de Tab (`hud.set_maps_away`: mientras el equipo está fuera **no se muestran**; solo saben dibujar el mapa de la etapa).
- **Lo que el motor no devuelve solo.** Un nodo que vuelve a entrar al árbol no corre `_ready` otra vez (a propósito: nada se reconstruye); lo que un script arma en `_enter_tree` lleva su propia guarda (`scatter.gd`). Un sonido con autoplay volvería a sonar y uno detenido a mano no: `SuspendedStage` anota cuáles sonaban y deja cada uno igual. Un `Tween` atado a un nodo se detiene mientras el nodo está fuera y sigue al volver.
- **La arena guardada no cuelga de nadie**, así que toda salida la libera: `BossArenaHost._exit_tree` (salir al menú, reintentar, cerrar el juego) llama a `SuspendedStage.discard()`, y un cambio de etapa pasa por `abandon_trip`.
- **Lo que un viaje NO reinicia**: nada pasa por `on_stage_ended` / `on_stage_started`, así que el reparto de la etapa, el clima en curso, el reloj de eventos, la niebla, el minimapa, los POIs y los puestos quedan como estaban. Un viaje no imprime `Stage sweep:` ni `Stage carry:`. El reloj de la etapa se detiene solo durante la cinemática, como en cualquier calma.
- **Lo que un viaje sí se lleva**: la horda (los enemigos normales sin pago, otro jefe vivo con su pago), las saetas enemigas en vuelo y los efectos sueltos de las armas que estaban en el aire.
- **El mundo congelado** (`WorldFreeze`) solo ve los grupos del instante en que corre `freeze()`. Por eso la arena que entra a mitad de la cinemática se suma con `WorldFreeze.hold_late(arena)`, y el jefe que nace ahí sigue vivo con `keep(boss)`.

### Darle una arena a otro jefe

1. **La escena de la arena**, con raíz `BossArena` y lo que su cabecera pide: `map_id` (el nombre de la arena en los logs), un `WorldEnvironment` y un `DirectionalLight3D` propios, un `BossField` (antes del `Terrain` en el árbol), un `Terrain`, un `EnemySpawner` con `dormant` encendido (el Tiempo detenido pasa por él) y los `Marker3D` `SpawnPoint`, `BossPoint` y `PortalPoint`. Las coberturas son `StaticBody3D` en la capa 1 y en el grupo `boss_cover`; ninguna de sus cajas de colisión puede quedar a menos de un metro del suelo (un raider se quedaría parado encima, a ras de suelo dentro de la huella). `ShipGraveyard.tscn` es el ejemplo.
2. **La fila** en `BossArenaCatalog.ARENA_LIBRARY`, con la escena del jefe en `boss_scene`.
3. **El hueco**: el `EnemySpawner` del mapa nombra esa escena en `mini_boss_scene`. Hoy solo ese hueco viaja (`BossSchedule._tick_mini_boss`); un jefe de otro hueco necesita la misma rama en su tick.
4. **Lo opcional**, cada cosa con su contrato por nombre: el presagio (`begin(título, segundos)` y `release()`; `LobsterOmen.tscn` es un `BossOmen` sin cambios: sus colores, textos y sonido son los de `boss_omen.gd`), la cinemática (`play(host)`: con la pantalla tapada pide `host.prepare_departure()` y después `host.enter_arena()`, y al final le dice al jefe que la pelea empieza; está en el grupo `boss_cinematic` y responde lo que lee el harness) y el portal (`open(host, punto)`, que termina en `host.request_exit(reason)`).
5. **Otra forma de salir** (por ejemplo, un portal que lleve directo a la etapa siguiente) es un valor nuevo del campo `exit` y su rama en `BossArenaHost.request_exit`.
6. **Medir el campo**: `godot --headless --path . res://scenes/tests/BossFieldProbe.tscn` (ver «Verificación»).

## Minijefe: la Langosta Azul

El Bosque Hueco tiene un **minijefe** con **campo de batalla propio**. A mitad de la etapa, antes del jefe del bioma, un presagio avisa medio minuto antes (la luz del bosque se pone azul y una tarjeta lo dice); a su minuto, una sola cinemática se lleva al equipo del bosque al **Cementerio de barcos**, en el fondo del mar, donde la langosta sale de la arena. **Pelea sola**: desde que el viaje arranca no aparece ningún enemigo más, y la horda que quedó en el bosque ya no está cuando el equipo vuelve por el portal. Tiene una sola fase. El mecanismo del viaje es el de «Arenas de jefe»; aquí está lo que es de la langosta.

### El hueco del minijefe

- `EnemySpawner.mini_boss_scene` y `mini_boss_spawn_minute` (grupo «Jefes»). Vacío: la arena no tiene minijefe y nada cambia. Solo `HollowWoods.tscn` lo pone (`BlueLobster.tscn`, minuto 5) y por eso mueve su `boss_spawn_minute` a 8; las Dunas de Ceniza y la Ciénaga Lóbrega siguen con su jefe en el minuto 5.
- `BossSchedule._tick_mini_boss` lo trae. Si su escena tiene fila en `BossArenaCatalog` (la langosta), no aparece en el mapa: `_tick_mini_boss_trip` empieza su presagio `omen_seconds` antes de su hora y a su hora pide el viaje; el hueco se gasta cuando el viaje arranca. Sin fila llega al mapa con `spawn_boss(..., warn = false)`: sin el aviso del HUD. En los dos casos entra al grupo `mini_boss`; **no** entra a `stage_boss` ni pasa por `_watch_stage_boss`.
- **El jefe del bioma espera** (`_mini_boss_holds_boss`): desde que al minijefe le toca llegar (con arena propia, desde que empieza su presagio), mientras el equipo está en su arena, mientras vive y durante el respiro de spawns. **El jefe de etapa también espera** (`_mini_boss_holds_stage_boss`): desde ese mismo momento hasta que el cuerpo del minijefe deja la arena o, con arena propia, hasta que el equipo vuelve; sus llegadas nunca coinciden. Los rejefes (`boss_repeat_minutes`) no esperan.
- **Pelea solo** (`EnemySpawner.mini_boss_fights_alone`, grupo «Jefes», `true` por defecto): desde que llega (con arena propia, desde que el viaje arranca; durante el presagio la horda sigue llegando), `BossSchedule.spawns_held()` corta todo spawn normal (flujo, hordas, jaurías y la lluvia de enemigos; log `Spawns held: mini boss fights alone at …`) y lo devuelve `boss_relief_duration` segundos después de su muerte o, con arena propia, de la vuelta al mapa: el spawner del mapa no corre mientras espera fuera del árbol (`Spawns resumed at …`). A la horda que ya estaba en el mapa se la lleva el propio minijefe al empezar a pelear (en la langosta, el nodo `Purge`). En `false`, sin arena propia pelea en medio de la horda; con arena propia pelea sola igual (en su arena no hay horda y la del mapa se barre igual) y solo se pierden el corte de spawns y el respiro al volver.
- **El minijefe espera al jefe de etapa**: con los spawns cortados (`spawns_held()`, Mythos peleando solo) no llega; llega cuando vuelven (`Spawns resumed`).
- Sin arena propia, si el jefe de etapa llega cuando el minijefe acaba de morir, la canción de la langosta, que todavía se apaga, le deja el lugar (`LobsterSongYield`). Con `stage_boss_fights_alone` apagado el minijefe puede llegar en plena pelea del jefe de etapa: su barrido no lo toca. Con arena propia esto no pasa: el jefe de etapa espera a la vuelta, y la vuelta apaga la canción.
- `BONK_MINI_BOSS_AT=<s>` lo trae a ese segundo de la etapa (lo lee `BossSchedule`); si el presagio no cabe entero antes, se acorta. `BONK_MINI_BOSS_AGAIN=<s>` (solo pruebas) abre el hueco una vez más, esos segundos después de la vuelta.
- Para darle un minijefe a otro mapa: una escena de jefe (ver «Añadir un jefe») en el `mini_boss_scene` de su spawner. Para que pelee en una arena propia, ver «Darle una arena a otro jefe».

### Las piezas de la Langosta Azul

| Pieza                                                                                                                                                                    | Dónde                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Qué hace                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `BlueLobster`                                                                                                                                                            | `scripts/enemies/blue_lobster.gd`, `scenes/enemies/BlueLobster.tscn`                                                                                                                                                                                                                                                                                                                                                                                        | `extends LobsterBody`. Fases (`arrival`, `stalk`, `move`, `dead`), cuándo ataca, el atasco y su muerte. El nombre del archivo es su id de bestiario (`kills_blue_lobster`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `LobsterBody`                                                                                                                                                            | `scripts/enemies/blue_lobster/lobster_body.gd`                                                                                                                                                                                                                                                                                                                                                                                                              | `extends BossBase`. Lo que los ataques le piden al cuerpo: caminar (`walk`), deslizarse por tierra o bajo tierra (`glide_to`: por tierra no pisa la pared de un corte del relieve, ni de golpe ni de a poco; se queda al pie o en el borde; en su arena tampoco cruza una cobertura ni termina pegada a una, `BossField.blocks_path`, y enterrada pasa por debajo de ellas), volar en un salto (`fly_to`), mirar (`face_along`), puntos seguros (`safe_point`, que busca el lugar libre más cercano con `arena_bounds.nearest_place` y, con `raider_at`, si el raider pisa un piso elevado (el tablero del Gran Puente) se queda en ese piso donde el cuerpo quepa (`lobster_footing.gd`, con preload); `floor_point`, `core_point`), golpear (`strike_ground`, `strike_along`), el suelo real (`ground_height`; las coberturas de su arena no cuentan como suelo), pasar por debajo de los raiders mientras va enterrada (`pass_under_raiders`) y el detector de atasco. Su máscara de colisión solo ve el mundo y a los raiders. |
| `LobsterPurge`                                                                                                                                                           | `lobster_purge.gd` (nodo `Purge`)                                                                                                                                                                                                                                                                                                                                                                                                                           | El barrido con que abre la pelea, en el mismo instante en que termina la cinemática. En su arena, la horda es la que quedó en el mapa de la etapa: le pide a `BossArenaHost.sweep_stage_horde()` que se la lleve (sin pagar nada) y cuenta como suyos los jefes que murieron con su pago cuando el equipo partió (`rivals_slain`). En un mapa se lleva a la horda que tiene alrededor (`EnemyBase.vanish`) y a las saetas en vuelo, y otro jefe vivo muere con su pago de siempre, salvo el jefe de etapa y uno de varias vidas (`GuardedHealth`). Los siervos poseídos no se tocan. En un mapa no hace nada si `mini_boss_fights_alone` está apagado; en su arena corre siempre (el spawner vivo es el de la arena, `dormant`).                                                                                                                                                                                                                                                                                                   |
| `LobsterLife`                                                                                                                                                            | `lobster_life.gd` (nodo `Life`)                                                                                                                                                                                                                                                                                                                                                                                                                             | La vida durante la pelea: la estima al empezar y la recalcula cada `replan_seconds` con el daño que le hacen de verdad (ver abajo). Arma el desgaste.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `LobsterReach`                                                                                                                                                           | `lobster_reach.gd` (nodo `Reach`)                                                                                                                                                                                                                                                                                                                                                                                                                           | Ataques a la medida del raider: al empezar cada ataque mide al raider al que apunta (ver «La pelea»).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `LobsterStalk`                                                                                                                                                           | `lobster_stalk.gd` (nodo `Stalk`)                                                                                                                                                                                                                                                                                                                                                                                                                           | La ronda: a qué raider sigue (cambia cada `focus_seconds` en co-op), a qué distancia lo rodea y cuándo corre a alcanzarlo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `LobsterMoveset` + `LobsterMove`                                                                                                                                         | `lobster_moveset.gd` (nodo `Moves`), `lobster_move.gd`                                                                                                                                                                                                                                                                                                                                                                                                      | Los ataques son los hijos de `Moves`. `next_ready(distance)` elige, entre los listos para esa distancia, el que hace más que no se usa.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `LobsterPincers`, `LobsterCharge`, `LobsterLeap`, `LobsterTailSpin`, `LobsterBurrow`                                                                                     | `lobster_pincers.gd`, `lobster_charge.gd`, `lobster_leap.gd`, `lobster_tail_spin.gd`, `lobster_burrow.gd`                                                                                                                                                                                                                                                                                                                                                   | Tenazas, Embestida, Salto aplastante, Coletazo y Emboscada. Cada uno lleva sus valores y su coreografía: en todos el cuerpo viaja, el aviso persigue al raider adelantándose a su carrera hasta que se clava, y el golpe viene en cadena (ver «La pelea»).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `LobsterAim`                                                                                                                                                             | `lobster_aim.gd`                                                                                                                                                                                                                                                                                                                                                                                                                                            | Puntería: dónde va a estar un raider (`predicted`), hasta dónde llegar (`within`) y dónde frenar para no quedarle encima (`short_of`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `LobsterFeel`                                                                                                                                                            | `lobster_feel.gd` (nodo `Feel`, un `CanvasLayer` con `Vignette` y `Flash`)                                                                                                                                                                                                                                                                                                                                                                                  | Lo que se siente de sus golpes, en tres tamaños (`Shock.LIGHT`, `HEAVY`, `CRUSHING`): temblor, pausa de impacto, el fogonazo a pantalla completa de los demoledores y la viñeta de peligro (`assets/shaders/lobster_dread.gdshader`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `LobsterFx`                                                                                                                                                              | `lobster_fx.gd` (nodo `Fx`)                                                                                                                                                                                                                                                                                                                                                                                                                                 | Lo que se VE de sus golpes. Los ataques dicen qué pasó y dónde (`snap`, `slam`, `takeoff`, `landing`, `aftershock`, `charge_trail`, `charge_hit`, `skid`, `sweep`, `sweep_hit`, `dig`, `tunnel_trail`, `eruption`) y este nodo decide los chorros de agua, las ondas del suelo, las medialunas y los salpicones, con sus tamaños.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `LobsterVoice`                                                                                                                                                           | `lobster_voice.gd` (nodo `Voice`)                                                                                                                                                                                                                                                                                                                                                                                                                           | Rugido, tableteos, siseo y gruñido de muerte (filas `lobster_*` de `Sfx.SOUND_LIBRARY`, recetas `_gen_lobster_*`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `LobsterRig` + `LobsterPoses` + `LobsterPoseTarget`                                                                                                                      | `lobster_rig.gd` (nodo `Visual`), `lobster_poses.gd`, `lobster_pose_target.gd`, `assets/shaders/lobster_shell.gdshader`                                                                                                                                                                                                                                                                                                                                     | El modelo: primitivas estiradas por nodos, un solo material de caparazón (uniforms por instancia `tone`, `pale`, `anger`, `near_fade`), pivotes por nombre único y una tabla de poses. `lift`, `sink` y `spin` lo levantan, lo entierran y lo hacen girar sin mover el cuerpo físico. `body_setback` deja el cuerpo físico en su cabeza.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `LobsterGestures`, `LobsterMotion`, `LobsterHead`, `LobsterGait`                                                                                                         | nodos `Gestures`, `Motion`, `HeadLife` y `Gait` bajo `Visual`                                                                                                                                                                                                                                                                                                                                                                                               | Gestos sueltos encima de la pose, respiración e inercia, ojos y antenas que siguen un punto, y las ocho patas (pisadas plantadas con IK de dos huesos).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `LobsterArrival`                                                                                                                                                         | `lobster_arrival.gd` (nodo `Arrival`)                                                                                                                                                                                                                                                                                                                                                                                                                       | La llegada. En su arena la trae la cinemática del viaje: la langosta nace escondida, sin barra, flecha ni marcador (`hide_presence`), y espera a que la cinemática le diga que la pelea empieza. Sin cinemática en curso (un mapa que la invoque directo, una prueba suelta), la llegada simple de un jefe: anillo, rugido y `plain_seconds`. Cuando muere le pide a la cinemática que apague la canción (`fade_out_song`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `LobsterTide`                                                                                                                                                            | `lobster_tide.gd`, `scenes/enemies/blue_lobster/LobsterTide.tscn` (el nodo `Tide` de `ShipGraveyard.tscn`), `assets/shaders/tide_coral.gdshader`, `tide_caustics.gdshader`                                                                                                                                                                                                                                                                                  | La marea de su arena: reflejos de agua en el suelo, corales que brotan por el claro y burbujas alrededor de cada raider (ver abajo). Grupo `lobster_tide`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `LobsterOmen`                                                                                                                                                            | `scenes/enemies/blue_lobster/LobsterOmen.tscn` (un `BossOmen`)                                                                                                                                                                                                                                                                                                                                                                                              | El presagio en el bosque (ver abajo). Es la `omen_scene` de su fila.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `ShipGraveyard` y sus piezas                                                                                                                                             | `scenes/world/boss_arenas/ShipGraveyard.tscn`; `scripts/world/boss_arenas/ship_graveyard/` y sus carpetas `galleon/` y `sunken_boat/` (`GalleonWreck` con `GalleonRigging`, `WhaleBones`, `SunkenBoat` con `BoatHull`, `KelpForest`, `CoralReef`, `GiantAnchor`, `HullFragment`, `CoralHead`, `SeabedScatter`, `FishSchool`, `JellyfishBloom`, `LightShafts`); shaders `seabed_sand`, `kelp_sway`, `fish_school`, `jellyfish`, `light_shaft`, `sea_surface` | Su campo de batalla (ver «El Cementerio de barcos»). Es la `arena_scene` de su fila.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `LobsterEntrance` + `LobsterEntranceCamera` + `LobsterEntranceShot` + `LobsterEntranceSight` + `LobsterEntranceActors` + `LobsterAbductionFx` + `LobsterEntranceOverlay` | `lobster_entrance.gd` (el director), `lobster_entrance_camera.gd`, `lobster_entrance_shot.gd`, `lobster_entrance_sight.gd`, `lobster_entrance_actors.gd`, `lobster_abduction_fx.gd`, `lobster_entrance_overlay.gd`, `scenes/enemies/blue_lobster/LobsterEntrance.tscn`, `assets/shaders/flood_cover.gdshader`, `lobster_backdrop.gdshader`                                                                                                                  | La cinemática del viaje, del rapto al cartel (ver abajo). Es la `cinematic_scene` de su fila. Su canción es el nodo `Music` (`BossSong`), con `LobsterSongYield` de hijo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `ShockRing`, `TelegraphLane`, `SplashBurst`                                                                                                                              | `scripts/fx/shock_ring.gd`, `telegraph_lane.gd`, `splash_burst.gd`, `scenes/fx/*.tscn`                                                                                                                                                                                                                                                                                                                                                                      | La onda de choque que se salta (`spare()` le dice a quién no tocar), el carril de galones de la Embestida y el salpicón de arena y gotas de un golpe. Salen de `Pools` (grupos `shock_rings`, `telegraph_lanes`, `splash_bursts`) y se van solos.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `WaterBurst`, `ImpactRipple`                                                                                                                                             | `scripts/fx/water_burst.gd`, `impact_ripple.gd`, `scenes/fx/WaterBurst.tscn`, `ImpactRipple.tscn`, `assets/shaders/water_column.gdshader`, `impact_ripple.gdshader`                                                                                                                                                                                                                                                                                         | El chorro de agua de un golpe (una columna de tramos en círculo que brota, se abre y cae, con gotas y, si es grande, un destello de luz) y la onda que el golpe deja en el suelo (fogonazo, anillos y rayos). Solo efectos, del pool; los lanza `LobsterFx`. Las medialunas son el `SlashArc` de las armas.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |

### La pelea

- **Pelea sola**: al terminar la cinemática, `LobsterPurge` se lleva de una vez a la horda que quedó en el bosque (`Langosta Azul purge: swept=… bosses=… at …`; `bosses` son los jefes que murieron con su pago cuando el equipo partió); los spawns siguen cortados hasta después de la vuelta (ver «El hueco del minijefe»).
- **Junto a una cobertura** cada ataque hace algo distinto. Las **Tenazas** se acercan deslizando el cuerpo: una cobertura en el camino la frena de ese lado, pero sus discos caen donde se clavaron, también detrás de ella (un golpe de suelo no mira coberturas). La **Embestida** se corta contra la cobertura: derrapa ahí, y quien está detrás queda a salvo de esa pasada. El **Salto** pasa por encima, cae en el lugar libre más cercano a su marca y su onda atraviesa las coberturas. El **Coletazo** gira en el lugar: su golpe y sus olas las atraviesan. La **Emboscada** pasa por debajo y sale en un lugar libre. Ningún ataque la deja dentro de una cobertura ni fuera del claro, y pegarse a una cobertura o al borde no es un lugar seguro (`BossField.asked_margin_cap`).
- **Ronda**: entre un ataque y otro rodea al raider a `orbit_distance` con las pinzas en alto, y si se le fue lejos corre (`chase_distance`, `chase_speed_factor`). Pasada su pausa (`attack_pause`, el respiro del raider; más corta con agresividad) suelta el próximo ataque listo.
- **Los avisos persiguen y se adelantan**: el disco (o el carril) sigue al raider durante el aviso, apuntando adonde va a estar (`lead_seconds`, `max_lead`), y se **clava** un instante antes del golpe (`lock_seconds`): ahí cambia de color y ya no se mueve. El golpe cae donde se clavó. Correr derecho no alcanza: se esquiva reaccionando al clavado, con un salto (`height_window`), un derrape o un cambio de rumbo.
- **Cada ataque es una cadena**: las Tenazas son una ráfaga de pinzazos de ritmo irregular (`windup_jitter`) que termina en un remate de las dos pinzas sobre dos discos; la Embestida vuelve a pasar (`passes`) con avisos más cortos; el Salto manda una réplica (`rings`, la anuncia levantando la cola) y su primera onda no toca a quien ya recibió el golpe (`ShockRing.spare`); el Coletazo gira dos veces y cada giro suelta una ola hacia afuera; la Emboscada sale varias veces seguidas (`eruptions`) y la última es la grande. Bajo tierra pasa por debajo de los raiders (`pass_under_raiders`).
- **Al tocar un `lock_seconds`**: entre que el aviso se clava y el golpe tiene que quedar tiempo para reaccionar (unos 0.2 s) y, además, para saltar por encima de `height_window` (un salto tarda unos 0.25 s en pasar 1.5 m) o derrapar fuera del disco. Con menos, el golpe no se puede esquivar reaccionando.
- **A la medida del raider** (`LobsterReach`, nodo `Reach`): los valores de cada ataque son los de un raider sin mejoras de velocidad. Al empezar cada ataque la langosta mide al raider al que apunta, y el ataque pasa sus distancias y velocidades por `LobsterMove.scaled()`: radios de discos y carriles, alcance, distancia del salto, velocidad de la embestida, del túnel y de las ondas crecen como su `move_speed_multiplier` (poderes incluidos, hasta `max_growth`). Los tiempos no cambian: con más velocidad hay que recorrer más, y esquivar cuesta lo mismo. El log de cada ataque lo dice: `move: <ataque> at …s reach=x…`. Los saltos extra no cuentan: el golpe cae antes de que un segundo salto suba más que el primero (subir la altura de los golpes hacía imposible esquivarlos saltando al ver el aviso). El Coletazo y su ola crecen desde la langosta: contra un raider rápido que pelea pegado a ella cuestan algo más que contra uno lento a la misma distancia.
- **El cuerpo va en la cabeza** (`LobsterRig.body_setback`): las distancias, la colisión y la puntería de las armas se miden desde su cara, así las armas cortas la alcanzan cuando ronda y el Salto y la Emboscada frenan antes del raider (`stand_off`) en vez de caerle encima.
- **Suelo real** (`LobsterBody.ground_height`): un ataque que desliza el cuerpo lo deja sobre lo que haya (una formación de roca, una meseta), no a la altura del terreno. Se busca con un rayo hacia abajo; lo angosto (un tronco) y los personajes no cuentan. El Salto y la Emboscada alcanzan a un raider sobre el tablero del Gran Puente: su marca se queda en ese piso donde quepa el cuerpo.
- **Atasco** (`stuck_seconds`, `escape_moves`): si quiere avanzar rondando y no puede, no espera su pausa: sale con un Salto o una Emboscada.
- **Detenida a mitad de un ataque** (un «tiempo detenido», la cinemática de otro jefe): el ataque se corta (`BlueLobster._interrupt_move`, con `NOTIFICATION_DISABLED`). Suelta sus avisos, apaga sus ondas y carriles y, cuando vuelve a moverse, ronda su pausa y elige otro. Sus avisos corren con su propio reloj: sin esto se cumplirían mientras ella está quieta y el golpe llegaría sin aviso.
- **Muerte**: suelta el ataque en curso, apaga lo que dejó en el suelo (`ShockRing.dissipate`, `TelegraphLane.dismiss`) y se retuerce panza arriba antes de liberarse. `Health.died` sale una sola vez.

### La vida: estimar y recalcular (`LobsterLife`)

`StageBossScaling` estima la vida con el daño que la party le hacía a la horda (`plan_first_life`; `Scaling.life_shares` es `[1.0]`: una sola vida), y esa estimación puede errar mucho. Por eso, durante la pelea, `LobsterLife` recalcula cada `replan_seconds` la vida que le queda (`StageBossScaling.plan_rest`): lo que falta de la barra tiene que durar lo que falta de `target_fight_seconds` con el daño que le hacen de verdad. Ese daño es el de toda la pelea mezclado con el de los últimos `recent_seconds` (`recent_weight`), y en los primeros `trust_seconds` de golpes pesa poco frente a la estimación: un primer golpe enorme no la infla. La barra **no se mueve** al recalcular (`current_hp` y `max_hp` cambian en la misma proporción, y `BossBar` lo reconoce por eso: se reescala en vez de llenarse de nuevo). En un recálculo la vida baja como mucho `max_drop_per_replan` (un rato esquivando sin pegarle no la deja de papel), y deja de recalcularse cuando faltan menos de `stop_with_seconds_left` segundos o le queda menos de `stop_with_bar_left` de la barra: casi muerta no vuelve a crecer. El desgaste (`BossBurnout`) mira la pelea entera: empieza a los `target_fight_seconds × burnout_after` segundos, y desde ahí ya no se recalcula.

### El presagio

`LobsterOmen.tscn` es un `BossOmen` sin cambios (sus colores, textos y sonido son los de `boss_omen.gd`). `omen_seconds` (30) antes del viaje, el cielo del bosque va en `tint_seconds` hacia la paleta azul del grupo «Cielo» (hasta `strength`), suena `begin_sfx` y una tarjeta (`StickerNotice`) avisa con su cuenta. La partida sigue normal: la horda sigue llegando y los demás jefes esperan. Usa `HellSky` sobre la copia propia del cielo y le dice al clima cuál es ahora el cielo de base (`HellSky.rebase_weather`): una luna o una lluvia que empiece o termine durante el presagio no rompe el azul. Al soltar (`release()`, que el anfitrión pide con la pantalla ya tapada) el bosque vuelve al cielo del clima en curso: el mapa se guarda con su cielo de siempre.

### La cinemática: del rapto al cartel

- **Una sola pieza en dos actos**, con `LobsterEntrance` de director: lleva el reloj y decide qué plano entra; cada hijo hace lo suyo (`Camera` encuadra, `Actors` mueve a la langosta y al equipo, `Fx` pone el agua del mundo, `Overlay` la de la pantalla y el cartel, `Music` la canción).
  1. **El rapto** (`abduction_seconds`, sin canción), en el bosque: el agua brota del suelo alrededor de cada raider, un remolino se cierra sobre el equipo (`LobsterAbductionFx`) y la pantalla se inunda desde `flood_from` (`LobsterEntranceOverlay`, con `flood_cover.gdshader`).
  2. **El cambio de mundo**, con la pantalla tapada entera: `cover_frames` frames con el equipo todavía en el mapa (`BossArenaHost.prepare_departure`), después `enter_arena()` y `warmup_frames` frames para que la arena se dibuje una vez. Ahí no corre ningún reloj ni suena la canción: el tirón del primer dibujo no atrasa ningún corte.
  3. **El fondo del mar** (`intro_seconds`, lo que dura la introducción de la canción): el equipo cae entre rayos de luz, toca fondo, la langosta sale de la arena y entra el cartel. La pelea empieza cuando la canción entra de lleno.
- **El mundo está congelado de punta a punta** (`WorldFreeze`): el bosque durante el rapto y la arena, que entra congelada (`hold_late`), durante el fondo del mar. El reloj de la etapa no corre. La pantalla se toma en el primer frame del rapto (`BossScreen`: HUD oculto, una sola vista en co-op): el último frame antes de la cinemática es la partida.
- **Los planos** son los hijos `Shot` del nodo `Camera` (`Abduction1`…`Abduction3` y `Seabed1`…`Seabed8`). Cada uno dice de qué acto es (`act`), cuándo entra (`at_seconds`, en segundos de su acto; los del fondo del mar son los golpes de la introducción), a quién filma (`subject`: la langosta, el equipo o la arena), desde dónde, cómo se mueve mientras dura (`push_in`, `rise`, `orbit_degrees`) y qué pasa en la escena al entrar (`event`: `bury` deja a la langosta enterrada bajo un montículo, `land` hace tocar fondo al equipo y `erupt` la saca de la arena: primero sube desde abajo de la arena rompiendo su montículo (`emerge_depth` metros en `emerge_fraction` de `eruption_seconds`) y después salta y vuelve a caer; más `pose`, `gesture` y `sfx`). Los raiders son cuerpos congelados: mientras el equipo «cae» están escondidos (`LobsterEntranceActors`), y vuelven a verse al tocar fondo. Mientras la langosta está bajo la arena (enterrada o saliendo), la cámara mira el lugar por donde va a salir, no un punto bajo tierra.
- **Nada tapa lo que se filma**: en cada corte, `LobsterEntranceSight` oculta la escenografía de la arena viva que quede entre la cámara y su sujeto (a menos de `sight_clearance` metros de la línea a la cabeza, el centro, la cola o las pinzas de la langosta) y la devuelve en el corte siguiente y al terminar. La línea del plano lo cuenta: `Boss cinematic: shot=N at=…s song=… isolated=… hidden=N act=abduction|seabed blocking=N view=a/b`. `blocking` es lo que quedó tapando (tiene que ser 0) y `view`, cuántos raiders entran en cuadro en los planos del equipo.
- **El cartel** (`LobsterEntranceOverlay`, capa 9) entra con el plano `title_shot` del fondo del mar y lleva solo su nombre: una tarjeta como las del menú principal (marco de color con contorno de tinta y sombra dura, apenas girado; el texto no gira).
- **El reloj es tiempo de juego**: el menú de pausa detiene la cinemática y la canción juntas. La canción sigue al reloj (`BossSong.follow`); si un frame tarda de más (el motor le cuenta al juego solo una parte de ese tiempo y la canción lo suena entero), es la cinemática la que salta a alcanzar a la canción cuando queda más de `catch_up_after` segundos detrás: los cortes siguen con sus golpes y la música no retrocede. Al terminar llama a `BlueLobster.finish_entrance()`: ahí se planea la vida, aparecen la barra y la flecha y empieza la pelea.
- **Saltar**: cualquier raider mantiene `skip_action_name` durante `skip_hold_seconds`, desde cualquier punto. El equipo queda en el fondo del mar con la pelea empezada, la canción al final de su introducción y el bosque suspendido y barrido. **Salidas** (`_teardown`): fin de partida, cambio de etapa y «Salir al menú» devuelven el mundo, el HUD, la pantalla y la cámara, y paran la canción. `LobsterSongYield` hace que su canción le deje el lugar a la de otro jefe.
- Sin cinemática en curso (una fila sin `cinematic_scene`, una prueba suelta), la llegada simple de un jefe (anillo, rugido, `plain_seconds`).

### El Cementerio de barcos

- **El campo** (nodo `Field`, un `BossField`): un claro de arena clara de `clearing_radius` metros con cinco coberturas grandes y bien separadas (nodo `Covers`): dos anclas gigantes (`GiantAnchor`), dos trozos de casco (`HullFragment`) y una cabeza de coral (`CoralHead`). El equipo aterriza en `SpawnPoint`, la langosta sale de la arena en `BossPoint` y el portal se abre cerca de `PortalPoint`.
- **El borde**, por fuera del anillo de paredes: un galeón partido en dos (`GalleonStern` y `GalleonBow`), costillas de ballena (`WhaleBones`), botes hundidos (`SunkenBoat`), un bosque de algas altas (`Kelp`) y el arrecife de coral que cierra el claro (`Reef`).
- **Lo que se mueve al fondo**: cardúmenes (`FishSchool`) y medusas (`JellyfishBloom`), cada grupo un `MultiMesh` animado en su shader; rayos de luz que bajan de la superficie (`LightShafts`) y la superficie del mar vista desde abajo (`Surface`).
- **Las piezas se arman en código** en su `_ready`, con mallas fusionadas (`LowPolyMesh`) y `MultiMesh` para todo lo que se repite, y cada una sale de su `shape_seed`: la misma semilla da la misma pieza. De una cobertura solo frena lo que sube más de un metro sobre la arena; lo que apenas asoma (la cadena y el brazo enterrado de un ancla) es adorno. **Nadie se queda parado encima de una cobertura**: un raider que queda apoyado arriba baja solo a la arena libre más cercana (`CoverPerch`, valores en el grupo «Coberturas» de `BossField`), y la langosta no trepa (`can_climb` apagado en `BlueLobster.tscn`): contra una cobertura se desliza por su costado o sale con un Salto o una Emboscada. En la escena, `Scatter` va después de `Covers`: las coberturas arman sus formas en su `_ready`, y lo que se tira en la arena las esquiva.
- **La marea** (nodo `Tide`, `LobsterTide`) empieza sola cuando la arena entra al árbol y sube mientras la cinemática todavía tiene el mundo congelado: cuando la cámara muestra el claro, los corales ya brotaron. Todo cuelga del nodo y nada choca: reflejos de agua sobre el suelo (`Caustics`, una copia de la malla del `Terrain` que solo suma luz), corales por todo el claro (`Branches` y `Bulbs`, dos `MultiMesh` con un material que los hace crecer con `rise`; dejan libres las coberturas y los puntos de llegada) y burbujas alrededor de cada raider, de pie o caído (`Bubbles` es la plantilla; cada nube es de su raider). Se va con la arena.
- **Lo que tiene que leerse sobre el azul va en cálido**: los avisos de la langosta (`telegraph_color` e `impact_color` de `BlueLobster.tscn`), la onda de choque que daña (`danger_color` de `shock_ring.gdshader`; la que es solo un efecto sigue de agua) y el brillo de su caparazón mientras carga un ataque (`anger_color` de `lobster_shell.gdshader`). Los corales de la marea son bajos y se deshacen cerca de la cámara (`fade_near`, `fade_far` de `tide_coral.gdshader`): no tapan la pelea.
- Contrato por nombre de la marea para el harness: grupo `lobster_tide` y `state_name()` (`low`, `rising`, `high`, `ebbing`). Logs: `Lobster tide: rising over …s at …`, `high at …`, `gone at …`.

### Logs del minijefe

Del viaje (ver «Arenas de jefe»): `Boss omen: Langosta Azul in=…s sun=… at …`, `Boss arena: left / entered / portal opened / returning reason=… / back in … away=…s` (o `abandoned reason=…`). De la langosta: `Spawns held: mini boss fights alone at …`, `Boss spawned: Langosta Azul at …`, `Lobster tide: rising / high / gone`, `Langosta Azul entrance started: seconds=… plain=…`, `Boss cinematic: started … act=abduction / shot=N at=…s song=… hidden=N act=… blocking=N view=a/b / ended after=…s skipped=… / teardown reason=…`, `Langosta Azul scaling: life=…` (al empezar, `life=1`, y en cada recálculo que mueve su vida máxima más de `log_change`), `Langosta Azul purge: swept=… bosses=… at …`, `Langosta Azul fight started: entrance=…s skipped=…`, `Langosta Azul move: <ataque> at … reach=x…`, `Langosta Azul burnout:`, `Langosta Azul fight over: took=…s damage=… dps=… burnout=…` (`damage` es el de la party: no cuenta el desgaste), `Boss chests dropped:`, `Boss music: fading out / stopped`, `Spawns resumed at …`. El harness suma las líneas `Probe mini …` (`scenes/tests/mini_boss_probe.gd`, con `mini_boss_calm.gd`, `boss_arena_probe.gd`, `boss_party_probe.gd` y `boss_exit_probe.gd`): `calm` (nada cambió de vida ni nació entre el primer y el último frame de la cinemática, en el bosque y en la arena), `frames` (los frames de más de 33 ms de la cinemática y si cayeron con la pantalla tapada y sin canción), `stage` (cómo quedó la pantalla y en qué anda la marea, `tide=`: en el rapto, en el fondo del mar, al terminar y tras su muerte), `world` (un solo mundo respondiendo, fuera y de vuelta), `trip` (el bosque al volver es el que quedó: `snapshot equal=true diffs=0`, con una línea `trip diff` por diferencia), `party` y `spots` (el equipo no perdió nada y cada raider volvió a su lugar), `fight`, `alone` (si los spawns estaban cortados y cuántos enemigos más hubo como mucho durante la pelea), `states`, `damage` (por arma y por estado), `hits on raiders`, `loot`, `portal`, `portal closed` y `return loot` (dónde cayó el botín, dónde se abrió el portal, cuánto estuvo abierto y qué se repartió), `hazards` (lo que quedó 5 s después de morir), `leftovers` (lo que queda del viaje tras la vuelta: nada), `tide` (en qué quedó la marea al salir) y `trips` (cuántos viajes hubo).

## Añadir un mapa

- Qué es: una fila de catálogo + una escena de arena. **El orden de `MAP_LIBRARY` es el orden de la partida**: una fila nueva insertada en medio cambia la progresión de todos inmediatamente. No hay desbloqueos de mapa ni grados; a un bioma se llega jugando.
- Archivos: `scripts/systems/catalogs/map_catalog.gd` (`MAP_LIBRARY`), `scripts/world/run/run_root.gd`, `scripts/world/run/arena.gd`, `scripts/world/run/scatter.gd`, arenas existentes como plantilla.
- Fila: `id`, `display_name` (topónimo, mayúscula en las dos partes), `blurb`, `scene_path`, `palette`. Nada más.
- Escena de arena (copiar `AshDunes.tscn`): raíz `Node3D` **con `scripts/world/run/arena.gd` y su `map_id`**, `WorldEnvironment` + luz (`Sun`), `Perimeter` (muros, capa 1), `Backdrop` (`scripts/world/run/backdrop.gd`, sus anillos de colinas se derivan de `arena_half_extent`), spots de verticalidad y props a mano (en grupo `scatter_keepout`), nodo de scatter con `scatter.gd` (seed determinista; su `arena_half_extent` es la **fuente única del tamaño de arena** — 120.0 = 240x240 — publicada por el grupo `arena_bounds`: la leen `BossBase` y `EnemySpawner` restando su margen, el `Terrain` (su lado es `2 × arena_half_extent`, leído al construirse) y el propio scatter, que deriva de ahí las zonas de mesetas, interior y perímetro con los márgenes `mesa_edge_margin`, `interior_edge_margin` y `perimeter_edge_margin_min/max`; el scatter además necesita su `formation_style`, un `RockFormationStyle` en `assets/world/rock_style_<mapa>.tres`), `Interactables`, `EnemySpawner` (con `phase_preset` y sus escenas/horario), `AmbientBed`, un nodo **`Terrain`** con `scripts/world/run/terrain.gd`, su `amplitude` del bioma, el `ShaderMaterial` del suelo en `surface_material`, un `backdrop_path` válido (por defecto `../Backdrop`, de donde saca el tinte del minimapa) y, si el mapa lleva relieve por zonas (montañas, cañones, ríos, lagos, puentes), un `relief` (un `ReliefSettings` en `assets/world/relief_<mapa>.tres`; ver «Terreno → Relieve por zonas»: el relieve sortea una **receta** por partida con los pesos de su grupo «Recetas», y con él no se ponen spots de verticalidad a mano, que clavarían el trazado en el mismo sitio en todas las semillas; ahí mismo se eligen sus estructuras, la vegetación del suelo es una `GroundCover.tscn` hija del scatter y, para que pasado el muro el suelo siga en bosque, van una `ForestEdge.tscn` también hija del scatter y `outside_reach` mayor que cero en el `.tres`: ver «El borde: el bosque sigue afuera») (colocado **después** del scatter en orden de árbol), y un `Marker3D` llamado `SpawnPoint` (dónde aterriza el equipo). Los muros del `Perimeter` se escriben **estáticos** en la escena: formas `(1, 17, 242)` / `(242, 17, 1)` centradas en ±120.5 y y = 3.5. Unos **13 POI barajables** bajo `Interactables`. **NO** instancia `RunSystems.tscn`: eso vive una sola vez en `Run.tscn`.
- Las tres arenas guardan en su `.tscn` algunos `@export` del `EnemySpawner` (las escenas de enemigos, `phase_preset`, `boss_scene`, `elder_title` y `boss_warning_text`), y cualquiera puede guardar otro: si un export se muda a un colaborador, el valor que una escena guarda con ese nombre se pierde sin aviso. Por eso `SpawnScaling`, `SpawnPoints`, `HordeSchedule`, `BossSchedule`, `PowerUpDrops` y `EnemyFreeze` (`scripts/systems/spawner/`) tienen la lógica pero leen los exports del spawner. Son `RefCounted` sin proceso propio: el `_physics_process` del spawner los avanza, así que parar el spawner los para a todos.

## Partida por etapas

Una partida es una **secuencia de etapas**, una por mapa, en el orden de `MAP_LIBRARY`, volviendo al primero con **vuelta + 1**. Lo que cruza de etapa es todo lo del equipo — nivel, armas, tomos, objetos, puntos, boons de altar, boons temporales, la dificultad de partida y la inflación de precios de cofre y ruleta —; **no se copia nada, porque no se recrea nada**: los raiders son los mismos nodos. Lo que se reinicia es el mapa y lo que cuelga de él (cofres, altares, portales, balizas, enemigos, props), el reloj de etapa y el horario de jefes.

### Piezas

| Archivo                                                                                              | Qué hace                                                                                                                                                                                                                                                                                                                                                                                |
| ---------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `scenes/world/Run.tscn` + `scripts/world/run/run_root.gd` (`RunRoot`, grupo `run_root`)              | La raíz persistente. Hijos: `RunSystems` y `ArenaHost`. API: `arena_root()` / `current_arena()`, `advance_stage()`, y el estático `RunRoot.stage_parent(tree)`.                                                                                                                                                                                                                         |
| `scripts/world/run/arena.gd` (`Arena`, grupo `arena_root`)                                           | Raíz de cada bioma. `map_id`, `SpawnPoint`, y el **orden** del ciclo de vida.                                                                                                                                                                                                                                                                                                           |
| `scripts/world/run/exit_portal.gd` (`ExitPortal`)                                                    | El portal de salida de la etapa, escena `scenes/world/director/ExitPortal.tscn`.                                                                                                                                                                                                                                                                                                        |
| `scripts/world/run/world_director.gd` (`WorldDirector`, grupo `world_director`)                      | Dura toda la partida: los hooks de etapa, el tick de eventos (`EVENT_LIBRARY`), el portal de salida y las balizas. Sus dos hijos en `RunSystems.tscn` hacen el resto.                                                                                                                                                                                                                   |
| `scripts/world/run/director/weather_director.gd` (`WeatherDirector`, nodo `WorldDirector/Weather`)   | El clima: lunas, lluvias y desastres, el canal de uno a la vez, sus exports y los charcos ácidos.                                                                                                                                                                                                                                                                                       |
| `scripts/world/run/director/weather_catalog.gd` (`WeatherCatalog`, `RefCounted`)                     | La tabla de climas `WEATHER_CATALOG`, `STRETCHABLE_GROUPS`, `COMPASS_WORDS` y las tiradas por peso (`roll_group`, `roll_altar`). `WeatherDirector.WEATHER_CATALOG` y `weather_row()` reenvían aquí.                                                                                                                                                                                     |
| `scripts/world/run/director/sky_tint.gd` (`SkyTint`, `RefCounted`)                                   | El tinte del cielo: cachea el Sol y el `Environment` de la arena, los tiñe y los devuelve con **un solo** tween, creado sobre el nodo `Weather`. `rebase()` cambia el cielo «original» al que vuelven los climas y entrega el `Environment` propio de la arena (lo usa `HellTransformation` por `WorldDirector.rebase_sky`).                                                            |
| `scripts/world/run/director/stage_fixtures.gd` (`StageFixtures`, nodo `WorldDirector/StageFixtures`) | Lo que se pone al empezar cada etapa: inicio irregular, cofres gratis, portales, ruletas, manantiales, vendedores y bloques de la suerte. Todo lo que pone entra a `scatter_keepout`; los portales y los cofres extra buscan su punto con su propio borde (`footprint_reach`; el marco de un portal, unos 4.4 m).                                                                       |
| `scripts/world/run/director/stage_layout.gd` (`StageLayout`, `RefCounted`)                           | Las preguntas de geometría de una etapa: `event_point`, `claim_clear_point(reach)`, `ring_point`, `exit_portal_point`, `ground_height`, `ground_under` (la sonda de suelo, estática), `shuffle_ground_interactables`. Un `StageLayout` nuevo por etapa.                                                                                                                                 |
| `scenes/world/director/`                                                                             | Las escenas que pone el director: `ExitPortal.tscn`, `PortalShrine.tscn`, `PortalVisual.tscn` (`portal_visual.gd`, el aspecto que comparten los dos portales), y `Beacon.tscn` (`beacon.gd`, la baliza).                                                                                                                                                                                |
| `RunState`                                                                                           | `stage_index`, `lap`, `stage_time`, `stage_boss_dead`, `stage_cleared`, `pseudo_infinite_time`, `stages_cleared_total`, `endless_seconds_total`, `laps_completed`, `visited_map_ids`, `cleared_map_ids`, señal `stage_changed(stage_index, map_id)`, y `begin_stage()` / `mark_stage_cleared(map_id)`. Los índices son **0-based**; todo lo que ve el jugador (o un log) imprime `+ 1`. |

### El orden del ciclo de vida de una etapa (es load-bearing)

1. `RunRoot._load_stage()` instancia la arena y la cachea **antes** del `add_child` (el scatter y el `_ready` de la arena ya preguntan por `arena_root()`).
2. Al entrar al árbol, `scatter._enter_tree` siembra su RNG y **construye la máscara** de la etapa.
3. Corren los `_ready` de los hijos (spawner, ambiente, interactuables de escena).
4. `Arena._ready()` llama `world_director.on_stage_started(arena)` por grupo: arma el `StageLayout` de la etapa, el `WeatherDirector` **re-cachea el Sol y el `Environment`** (ver abajo), reinicia la niebla, baraja los POI de suelo (`StageLayout.shuffle_ground_interactables`) y `StageFixtures.place()` aplica el inicio irregular y coloca portales, ruletas y demás objetos de inicio, en ese orden (el orden interno es parte del sorteo).
5. `Arena._ready()` llama `scatter.place_props()`, así que la lista de keepouts ve las posiciones **ya barajadas** — exactamente el orden que producía el viejo reparto `_enter_tree`/`_ready` cuando cada arena tenía su propio director.
6. `RunRoot` coloca al equipo (`run_systems.place_party(origin)`, que reusa la geometría del anillo de co-op y **re-ancla el rescate del vacío** de cada cuerpo) y emite `stage_changed`.

**Por qué el re-cacheo de luces es obligatorio**: `SkyTint.cache()` sale temprano si ya tiene un Sol, y el `_exit_tree` del `WeatherDirector` no se dispara entre etapas, porque el director sobrevive a la arena. Sin `SkyTint.forget()` en `WeatherDirector.begin_stage` (llamado desde `on_stage_started`), la segunda etapa tintaría el Sol liberado de la primera y **ningún evento de cielo se vería** a partir de ahí. El soak lo comprueba: el harness dispara una luna de sangre 5 s después de cada cambio de etapa.

### El cambio de etapa (`advance_stage`)

Corre dentro de `ScreenFade.transition_async(action)` — el hermano que **espera** a la acción entre el fundido de entrada y el de salida, cosa que `transition()` no puede hacer (su acción va en un `tween_callback`, y una corrutina vuelve al tween en su primer `await`). `RunRoot._swap_stage()` es la lista de pasos, cada uno un helper con nombre (`_freeze_world`, `_print_carry`, `_tear_down_stage`, `_print_sweep`, `_free_arena`, `_advance_counters`, `_load_stage`, `_announce_stage`). Pasos:

1. Cierra todo menú bloqueante que acepte cierre por código (`call_group("blocking_ui_closable", "dismiss")`: esas capas cuelgan de la ARENA y el paso 5 las liberaría sin pasar por su `_close()`, que es lo único que devuelve la pausa), pausa el árbol **y para explícitamente el spawner**; el director se detiene **a sí mismo** en `on_stage_ended` (paso 3), no aquí. La pausa sola no basta: los `process_mode` se **heredan**, y el harness de soaks enraiza toda la partida bajo un nodo `ALWAYS`, así que un árbol «pausado» ahí sigue generando enemigos. Un spawner trabajando mientras se desmonta su arena mete enemigos en el `Stage sweep:`.
2. `Stage carry:` con lo que lleva el equipo, leído de los nodos vivos.
3. Desmontaje: liberar todo enemigo con `free()` (no `queue_free()`: el barrido cuenta en el mismo frame), `Pools.release_all_live()` (cada `NodePool` mantiene un conjunto de vivos y los reclama de inmediato), `world_director.on_stage_ended()` y liberar los restos de etapa (cofres, altares, portales, ruletas, manantiales, balizas, gemas, orbes). Los grupos que se liberan enteros están en `RunRoot.STAGE_PROP_GROUPS`: **un tipo nuevo de cosa que vive en la etapa añade ahí su grupo.**
4. `await get_tree().process_frame` y `Stage sweep: enemies=%d gems=%d orbs=%d chests=%d altars=%d beacons=%d pickups=%d boxes=%d vendors=%d possessed=%d` (diez campos; `tools/verificar.sh` greppea el literal completo) — **todos en cero**, o hay una fuga que seguiría al equipo al mapa siguiente.
5. Liberar la arena.
6. Avanzar los contadores (`lap += 1` al envolver) y construir la etapa siguiente por el ciclo de arriba.
7. Banner «Etapa %d — %s», `show_stage_tag`, log `Stage advanced:` y `Stage carry:` otra vez. **Las dos líneas de acarreo tienen que coincidir**: es la prueba de que cruzar no cuesta nada.

### Dónde se parentan las cosas

`RunRoot.stage_parent(tree)` es **el** padre de todo lo que se spawnea al mundo: pooled FX, proyectiles, cofres soltados, púas de jefe, la UI de la ruleta, los minijefes secretos. Antes todos usaban `get_tree().current_scene`, que **era** la arena; ahora `current_scene` es la raíz persistente, así que spawnear ahí arrastraría los dardos y los charcos de la etapa 1 a la etapa 2. `Pools._spawn_parent()` hace lo mismo. Los únicos `current_scene` que quedan son los de esos dos helpers (su fallback fuera de partida) y los del harness.

### La puerta de etapa y el modo pseudo-infinito

- **Puerta** (`RunManager`): la etapa se supera cuando `RunState.stage_time >= stage_goal` (600 s) **y** el jefe de etapa (el Elder, o el `stage_boss_scene` de la arena: Mythos en el Bosque Hueco) está muerto. Una arena sin `boss_scene` cuenta como «jefe muerto». Log `Stage gate: time=%.1f boss=%s`, y `Stage boss slain: <boss_title>` cuando cae (`BossSchedule._watch_stage_boss`, en `scripts/systems/spawner/boss_schedule.gd`, conectado a **esa** instancia: los jefes recurrentes posteriores no reabren nada).
- Superarla abre el **portal de salida** (`WorldDirector._tick_exit_portal`, a `exit_portal_min_distance` 40 m o más de todo raider, con baliza hasta usarse; el aviso del HUD es el export `exit_portal_announce`) y la flecha de jefe lo apunta mientras no viva ningún jefe (`track_objective`). Logs `Exit portal opened at %.1fs` y `Portal used: exit`.
- **Pseudo-infinito**: mientras la etapa está superada, cada minuto de `RunState.pseudo_infinite_time` suma HP +15%, daño +10% y velocidad +4% (con tope `endless_speed_cap` 1.8), comprime el intervalo de spawn ×0.85 y agranda las hordas ×1.5. Exports en el spawner (`endless_*`), aplicados en spawns frescos por `SpawnScaling.scale_fresh_spawn`; la velocidad es su canal propio porque `apply_tier_scaling` cubre HP/daño/pago solamente. Log `Pseudo-infinite: minute %d hp x%.2f dmg x%.2f speed x%.2f`, uno por minuto.
- **Vueltas**: los grados de mapa desaparecieron; su lugar lo ocupa `lap_hp_mult` 1.5 / `lap_damage_mult` 1.3 / `lap_xp_mult` 1.3 por vuelta completa, aplicados por el mismo canal `apply_tier_scaling` / `apply_tier`.
- El horario de jefes y las hordas leen **`RunState.stage_time`**, no `run_time`: cada mapa tiene su jefe en el minuto 5 y su jefe de etapa en el 11 (el Elder; en el Bosque Hueco, Mythos). Las rampas globales (intervalo, conteo, rampa tardía) siguen leyendo `run_time`.

### Interruptores del harness

`BONK_STAGE_FAST=1` supera la etapa a los 60 s y sin jefe; el harness se queda entonces `PSEUDO_INFINITE_DWELL` (70 s) antes de ir al portal, para que la rampa registre al menos un minuto, y después abandona su ruta y va directo. `BONK_ARENA` ya no nombra la escena a instanciar sino el **bioma inicial** (`GameConfig.start_map_id`); el harness siempre arranca `Run.tscn`. `BONK_SAVE_PATH` re-apunta el guardado antes de la primera lectura, para cualquier arranque headless que no sea el probe.

`BONK_MINI_BOSS_AT=<s>` trae al minijefe de la arena a ese segundo de la etapa en vez de en `mini_boss_spawn_minute` (lo lee `BossSchedule`); el soak del minijefe de `tools/verificar.sh` lo usa. Con las variables de la tanda de abajo (`BONK_CINEMATIC_SKIP`, `BONK_PAUSE_AT`, `BONK_EXTRACT_AT`, `BONK_WIPE_AT`, `BONK_ADVANCE_AT`) se prueba su cinemática y su viaje igual que la calma de Mythos: operan sobre cualquier nodo del grupo `boss_cinematic`. Tres más son solo del viaje a la arena de un jefe: `BONK_PORTAL_IGNORE=1` (el recorrido no toma el portal de regreso y lo deja cerrarse solo), `BONK_MINI_BOSS_AGAIN=<s>` (un segundo viaje en la misma partida) y `BONK_TRIP_TAMPER=1` (mueve un cofre y revela una celda de niebla del mapa guardado mientras el equipo está fuera: la comparación `Probe mini trip:` tiene que dar `equal=false`).

`BONK_STAGE_BOSS_AT=<s>` trae al jefe de etapa a ese segundo de **cada** etapa en vez de en el minuto 11 (lo lee `BossSchedule`), y `BONK_STAGE_GOAL=<s>` acorta **solo la mitad de tiempo** de la puerta: la mitad del jefe se conserva, que es justo lo que `BONK_STAGE_FAST` tira. Juntas dejan probar la llegada, la pelea, la muerte y el cruce en unos minutos; el soak del jefe de etapa de `tools/verificar.sh` las usa. `BONK_BOSS_HURT_AT=a,b` agota la vida que el jefe esté peleando en esos segundos del reloj del harness (el de `--quit-after`, que sigue corriendo durante las cinemáticas): con `BONK_STAGE_BOSS_AT=20 BONK_BOSS_HURT_AT=45` la primera fase dura menos de 10 s.

## Terreno

Desde la iteración 51 el suelo de una arena **no es una placa plana**: es
`scripts/world/run/terrain.gd` (`class_name Terrain extends StaticBody3D`, grupo
`terrain`, `static func find(tree)`). Tiene dos formas, según su export `relief`:

- **Sin `relief`** (Dunas de Ceniza, Ciénaga Lóbrega): un heightmap suave de
  amplitud baja (dunas 3.0, ciénaga 1.5) con mesetas encima.
- **Con `relief`** (Bosque Hueco): **relieve por zonas**. Sobre un suelo
  ondulado (amplitud 2.4) va la composición de una **receta** que se sortea
  en cada partida: la Montaña Escalonada (un macizo de tres niveles donde
  aparece el equipo, con un cañón y su río al pie que cruza el Gran
  Puente), el Gran Río (un río de punta a punta con dos o tres puentes), el
  Paso de los Dos Montes (dos montañas y el equipo en el valle entre ellas)
  o el Lago de la Isla (un lago hundido con el Árbol Hueco en su isla), más
  cerros sueltos y las rampas que entran a cada zona. Pasado el muro el
  suelo sigue con el mismo pasto y sube en lomas boscosas. Ver «Relieve por
  zonas» abajo.

**La regla que manda sobre todo relieve.** Esto es un bullet-heaven: la horda no
tiene navmesh, persigue en línea recta, camina hasta 45 grados y trepa lo que
la bloquea desde 60 grados hacia arriba, hasta 10 m de una vez. Un terreno
capaz de esconder a un raider o de cortar una persecución rompería el juego.
Por eso el suelo base es suave, y por eso el relieve por zonas pone su altura
en **cortes que la horda cruza**: ninguno mide más de 8 m (la montaña es alta
porque **apila** cortes de 6 m, no porque alguno sea más alto), toda cara es
claramente caminable o claramente pared (nunca entre 45 y 60 grados), a toda
zona se entra caminando por alguna rampa, y bajo un puente de arcos abiertos
la horda no se queda esperando: entra por sus cabeceras (`ReliefLanes`).
Dentro de cada zona el suelo sigue igual de
suave que antes: los barridos de las armas y los golpes de jefe leen la
altura con ventanas de 1.6 a 2.2 m.

- **Semilla**: la del scatter (`scatter.run_seed()`, válida desde su
  `_enter_tree`, leída por el grupo `arena_bounds`), así que `BONK_SEED`,
  `BONK_GAME_SEED` y la Cacería diaria reproducen el mismo relieve **y** los
  mismos props encima.
  - **De dónde sale esa semilla**: de `randi()`, es decir del **stream de
    la partida**, el que `RunState.reset()` acaba de sembrar. Nunca de
    `_rng.randomize()`, que resiembra desde la entropía del sistema y es
    sorda a `BONK_GAME_SEED`: dos soaks con la misma semilla saldrían con
    máscara, props y relieve distintos. En una partida normal `reset()` hace
    `randomize()` sobre ese mismo stream.
- **Orden de construcción**: se arma en `_ready`, que corre **antes** de
  `Arena._ready` (los hijos primero) y **después** del `_enter_tree` del
  scatter, así que la máscara y los sitios de meseta ya existen. Quien pueda
  correr antes (el `Backdrop` es el hijo #2 y lee `min_height` en su propio
  `_ready`) llama `ensure_built()`, que es idempotente.
- **API**: `height_at(x, z)` (bilineal sobre la misma rejilla que tiene el
  cuerpo físico), `height_at_xz`, `snap(pos)`, `min_height`, `max_height`,
  `map_image(px_per_meter)` (para el minimapa y el mapa de Tab: el
  `ground_color` del nodo en `backdrop_path`, por defecto `../Backdrop`,
  aclarado en las cimas con `map_peak_lighten` y oscurecido en las
  hondonadas con `map_hollow_darken`; la arma `TerrainMap`,
  `scripts/world/run/terrain/terrain_map.gd`).
- **Tamaño**: `Terrain.size` no es un export: es `2 × arena_half_extent`
  del scatter, leído al construir (la fuente única del tamaño de arena).
- **Técnica**: el ruido se muestrea en una retícula de `noise_step` 2 m y se
  interpola a la rejilla de 1 m del `HeightMapShape3D` (que es **fija** en una
  unidad por muestra: 321×321 en el Bosque Hueco, de 320 m, y 241×241 en las
  otras dos arenas, de 240; el nodo sin escalar). La malla se arma con
  `add_surface_from_arrays` sobre arrays empaquetados, no con `SurfaceTool`:
  un vértice por llamada sobre 241×241 son cientos de miles de llamadas de
  GDScript y tarda segundos. Presupuesto: **400 ms**; medido 97-134 ms sin
  relieve por zonas y 119-215 ms con él (las cuatro recetas en cinco
  semillas, con la franja de afuera). Las alturas clásicas (sin relieve por
  zonas) viven en `scripts/world/run/terrain/terrain_heights.gd`
  (`TerrainHeights`) y su malla en `scripts/world/run/terrain/terrain_mesh.gd`
  (`TerrainMesh`).
- **El sentido de los triángulos (iteración 60).** Godot considera **frontal
  la cara horaria vista desde delante**, así que un suelo que se pisa se
  emite **horario visto desde +Y** — lo mismo que decir que
  `cross(v1 − v0, v2 − v0)` apunta **hacia abajo**. De la iteración 51 a la
  59 salió al revés y **el suelo era transparente**: el terreno se
  culeaba por back-face desde cualquier cámara por encima, se caminaba sobre
  un collider invisible y la arena se veía como un puñado de props flotando
  sobre el disco del backdrop. Es lo que el jugador reportó y lo que ninguna
  puerta pudo ver, porque todas corren `--headless` y el renderizador de
  pega no rasteriza nada. `_assert_winding()` comprueba ahora el primer
  triángulo en **cada** construcción y hace `push_error` si mira hacia
  arriba, que es un fallo de `tools/verificar.sh` **sin** necesidad de
  pantalla. Ver «Verificación → La cámara del harness».
- **Pads planos**: bajo el spawn (`spawn_flat_radius`), bajo cada grupo
  autorizado de `Verticality` y bajo cada sitio de meseta, con una banda de
  mezcla de `pad_blend` (6 m). **Nunca bajo los POI barajables**, cuyo XZ cambia después: a
  esos se los apoya en el relieve. Una banda de `rim_flat_band` 10 m aplana el
  borde para que los muros estáticos y el disco del backdrop encuentren suelo
  llano. Con relieve por zonas el relieve vuelve en los `rim_blend` metros
  siguientes y, pasado el muro, la misma malla sigue `outside_reach` metros
  (ver «El borde: el bosque sigue afuera»). Sin relieve por zonas un claro se aplana **hacia 0**; con él, **al
  nivel de su propio suelo** (la altura que el suelo base tiene en su
  centro), y las dos cabeceras de un puente al nivel de su tablero.
- **Regla de nulos**: quien corre desde `on_stage_started` en adelante trata un
  `find()` nulo como un `push_error` una vez; quien corre en construcción
  (Backdrop, HUD, overlay) lo tolera en silencio y se reconstruye al empezar la
  etapa.

### Relieve por zonas (Bosque Hueco)

Opt-in por arena: el nodo `Terrain` lleva en `relief` un `ReliefSettings`
(`assets/world/relief_hollow_woods.tres`; los valores de diseño son exports
de `scripts/world/run/terrain/relief_settings.gd`). Una arena sin él no
ejecuta nada de esto y no saca ni una tirada distinta del RNG.

**Qué arma: una receta por partida.** El planificador sortea primero la
**receta**, la composición del mapa, y después sus piezas. Cada receta tiene
una pieza propia que ninguna otra arma; las demás piezas pueden estar o
faltar:

| Receta (`id`)                          | Pieza propia                                                                                                                                                                                                                                              | Qué más lleva («a veces» = pieza que se sortea)                                                                                                                                   |
| -------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **La Montaña Escalonada** (`massif`)   | Macizo, segundo nivel y cumbre con el Árbol Hueco (tabla de abajo)                                                                                                                                                                                        | El cañón con su río al pie del macizo, un puente y la cascada que baja del macizo al río; a veces, el camino del spawn al puente.                                                 |
| **El Gran Río** (`river`)              | Un río que cruza el mapa de punta a punta por un cañón serpenteante, a 46-64 m del spawn, con 2-3 puentes y un vado entre cada dos                                                                                                                        | Cerros en las dos orillas; a veces, una meseta-manantial río arriba de la que cae la cascada donde nace (`springhead_chance`) y el camino al puente más cercano. Sin Árbol Hueco. |
| **El Paso de los Dos Montes** (`twin`) | Dos montañas de dos niveles enfrentadas, el equipo en el valle entre ellas y el camino antiguo que cruza el paso de punta a punta, con un portal de piedra en cada boca y un círculo de piedras en cada cima                                              | Algún cerro suelto. Sin cañón, río, puentes ni Árbol Hueco.                                                                                                                       |
| **El Lago de la Isla** (`lake`)        | Un lago hundido frente al spawn, alimentado por un brazo de río que entra por una punta y sale por la otra, con una isla en el medio que lleva el Árbol Hueco y un puente-muelle de la orilla a la isla, con escaleras al agua solo del lado de la orilla | Cerros; a veces, una cascada que cae al brazo de río de arriba (`lake_falls_chance`) y el camino al muelle (y en la isla, hacia el Árbol).                                        |

- **Cómo se sortea.** `ReliefRecipes.choose` saca la receta de la semilla de
  partida con su propio RNG (sal `SEED_SALT`) y los pesos del grupo
  «Recetas» de `ReliefSettings` (`massif_weight`, `river_weight`,
  `twin_weight`, `lake_weight`; 0 = nunca); `ReliefRecipes.options`, con
  otro RNG y otra sal, sortea las piezas opcionales: el manantial del río,
  la cascada del lago y el camino (`road_chance`; el Paso de los Dos Montes
  lo lleva siempre). Ninguno saca números del RNG de la partida ni del
  scatter. Medido en las semillas 1-40 con los pesos en 1: 12 lagos, 7
  montañas, 6 ríos y 15 pasos, ningún trazado de reserva, 40 trazados
  distintos, y cada pieza (montaña escalonada, Árbol Hueco, cañón, río,
  puente, cascada, camino) falta en alguna semilla.
- **Cómo se fuerza.** `BONK_RELIEF_RECIPE=<id>` arma esa receta en toda
  etapa del bosque, y `<id>:reserve` su trazado de reserva; un `id` que no
  existe es un `push_error` (rojo en el gate). Para jugar siempre la misma
  sin el interruptor, deja su peso y pon los otros en 0.
- **Cómo se agrega una receta.** (1) Un script `recipe_<nombre>.gd` en
  `scripts/world/run/terrain/recipes/` con `static func try_plan(layout,
rng, calm) -> bool`, que arma sus zonas (`ReliefPlanner.new_zone`,
  `ReliefRamps.place`, `ReliefPlanner.loose_fits`), su cañón si lo lleva
  (`ReliefRavine.set_axis`, `split`, `add_crossing`), sus tramos de camino
  (`layout.road_legs`) y, si tiene cascada, `layout.cascade_zone`. Devuelve
  false si una pieza obligatoria no cupo; con `calm` arma el trazado de
  reserva (cada medida al medio de su rango). (2) Su `id` al final de
  `ReliefRecipes.IDS` (es una llave interna: no se renombra), su rama en
  `try_plan` y en `weight`, sus opcionales en `options` y su pieza propia en
  `own_pieces` (las llaves de `Relief pieces:` que la distinguen; sin ella el
  gate falla). (3) Su peso y sus
  medidas como exports de `ReliefSettings`, en un grupo «Receta: …», con su
  fila en `docs/CAMBIOS-RAPIDOS.md`. (4) Si lleva una estructura propia, su
  rama en `ReliefStructures.raise`, y su pieza en `ReliefPieces` si el
  harness tiene que verla. El paso «recetas» de `tools/verificar.sh` la
  prueba sola (lee `IDS`); antes de abrir el PR, fuérzala en las cinco
  semillas y en su reserva, con un paseo de 150 s y los soaks de Mythos y la
  langosta (`VERIFICAR_PASOS=mythos,minijefe`). Las reglas de abajo valen
  para toda receta: ningún corte sobre 8 m, nada entre 45 y 60 grados,
  rampas a toda zona y el claro del spawn llano.

**La Montaña Escalonada.** Todo gira alrededor de un rumbo al azar, hacia
donde queda la montaña vista desde el punto de aparición:

| Pieza             | Qué es                                                                                                                                                                                                                                                   |
| ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Macizo**        | Un nivel ancho (radio 52-56 m, 6 m sobre el llano), alargado hacia la montaña. **Contiene el punto de aparición.** 3-6 rampas al llano.                                                                                                                  |
| **Segundo nivel** | Una zona apilada sobre el macizo, pegada a su borde lejano (+6 m). 2-3 rampas; la primera mira hacia el spawn.                                                                                                                                           |
| **Cumbre**        | Una zona apilada sobre el segundo nivel (+5.5 m), con 1-2 rampas y el Árbol Hueco. Queda a unos 18 m sobre el llano.                                                                                                                                     |
| **Cañón**         | Un pasillo hundido con río (5.8-6 m de hondo, 24-27 m de ancho, 140-170 m de largo) al pie del macizo por el lado contrario a la montaña, con una rampa en cada punta y el **Gran Puente** más o menos al medio, con cuatro escaleras que bajan al agua. |
| **Cerros**        | 2-3 mesetas chicas sueltas en el llano, con 1-2 rampas.                                                                                                                                                                                                  |
| **Lomas**         | 5 lomas anchas del llano, más la que sostiene a la montaña y la de cada cerro.                                                                                                                                                                           |

Las zonas se **apilan** (`Zone.parent`, `Zone.floor`): una zona puede estar
entera sobre la meseta de otra, y así tres cortes de 6 m hacen una montaña de
18 sin que ninguno pase de lo que la horda trepa.

| Archivo (`scripts/world/run/terrain/` salvo que diga otra cosa)                                                                                                                           | Qué hace                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `relief_planner.gd` (`ReliefPlanner`)                                                                                                                                                     | Arma el trazado con un **RNG propio** sembrado con `run_seed` (no toca el flujo de la partida): pide la receta y sus piezas opcionales a `ReliefRecipes` y su trazado a la receta. La Montaña Escalonada es su `try_massif`: macizo, segundo nivel, cumbre, cañón, rampas del macizo, cerros y lomas, en ese orden. Cada pieza se sortea por rechazo; si una obligatoria no cabe, se tira el trazado y se sortea otro (hasta 60). Si ninguno cabe usa el de reserva de esa receta (`fallback=true` en el log): cada medida toma el medio de su rango (la montaña mira a una esquina).                                                                             |
| `relief_recipes.gd` (`ReliefRecipes`)                                                                                                                                                     | Las recetas: sus `id` (`IDS`), el sorteo de la receta y de sus piezas opcionales, y el interruptor `BONK_RELIEF_RECIPE`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `recipes/recipe_river.gd` (`RecipeRiver`), `recipe_twin.gd` (`RecipeTwin`), `recipe_lake.gd` (`RecipeLake`)                                                                               | El trazado de cada receta que no es la Montaña Escalonada.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `recipes/recipe_kit.gd` (`RecipeKit`)                                                                                                                                                     | Lo que comparten esas recetas: el camino que dejan en `ReliefLayout.road_legs`, los cerros que lo respetan y la meseta-manantial, que se queda solo si su cascada cabe (`ReliefWaters.cascade_spot`): nunca hay meseta sin agua.                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `outside_relief.gd` (`OutsideRelief`), `outside_apron.gd` (`OutsideApron`)                                                                                                                | El suelo de afuera del muro y la franja de la malla del `Terrain` que lo dibuja (ver «El borde: el bosque sigue afuera»).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `relief_ramps.gd` (`ReliefRamps`)                                                                                                                                                         | Las rampas de una zona: dónde caben alrededor de su contorno (dentro de la arena, fuera del claro del spawn, sobre la meseta del padre si la zona está apilada, lejos de otras zonas, de sus rampas y del cañón, y con meseta libre detrás de la boca).                                                                                                                                                                                                                                                                                                                                                                                                           |
| `relief_ravine.gd` (`ReliefRavine`)                                                                                                                                                       | El cañón: su eje (una Bézier que abraza al macizo, cruza el mapa o pasa por el lago), en cuántos tramos se parte su fondo, los collados, los puentes y el muelle de la isla. El lago es un cañón que se ensancha (`Ravine.half_at`).                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `relief_layout.gd` (`ReliefLayout`)                                                                                                                                                       | El trazado y sus preguntas de geometría en planta: `offset_at`, `level_at`, `on_plateau`, `raised_offset`, `ravine_coords`, `ravine_drop`, `digest`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `relief_cuts.gd` (`ReliefCuts`)                                                                                                                                                           | Las **líneas de corte** (`CutPath`): por dónde pasa cada acantilado y cuánto mide en cada punto. Una zona con N rampas da N líneas; el cañón, sus dos paredes, partidas en cada puente y en cada collado. El lado alto queda a la izquierda al recorrerlas.                                                                                                                                                                                                                                                                                                                                                                                                       |
| `relief_field.gd` (`ReliefField`)                                                                                                                                                         | Las alturas: suelo base (ruido + lomas + la vaguada del cañón), borde plano, claros y, encima, las zonas (el padre antes que la hija).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `relief_lattice.gd` (`ReliefLattice`)                                                                                                                                                     | La retícula gruesa del suelo base que `ReliefField` interpola a 1 m: ruido, la loma de cada zona, las lomas sueltas y la vaguada del cañón.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `relief_mesh.gd` (`ReliefMesh`)                                                                                                                                                           | La malla: 2 m, con **parches de 1 m** en los bloques que tocan un corte.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `relief_queries.gd` (`ReliefQueries`)                                                                                                                                                     | Distancia a cortes/rampas/puentes, celdas y barreras para la máscara, la línea `Relief layout:` y la consulta de la etapa.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `scripts/world/cliff_wall.gd` (`CliffWall`)                                                                                                                                               | La **roca** de un corte: una cinta facetada sobre su línea, con una cornisa caminable del lado alto y una cara empinada del lado bajo. La colisión es la malla (prismas convexos, como `RockFormation`).                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `scripts/world/props/bridge.gd` + `scenes/world/props/Bridge.tscn` (`Bridge`)                                                                                                             | El Gran Puente, armado en código: tablero entre barandas, **arcos abiertos** sobre pilas con tajamar, estribos macizos, cuatro torres con brasero unidas por un dintel con estandartes, y cuatro escaleras macizas hasta el fondo (el muelle del Lago de la Isla, solo las dos de la orilla: `stairless_end`). Sus medidas y colores son exports de la escena.                                                                                                                                                                                                                                                                                                    |
| `scripts/world/props/bridge/bridge_masonry.gd` (`BridgeMasonry`)                                                                                                                          | La cantería del puente: su malla, un tono por sillar (`LowPolyMesh.plate`/`block`). Sin colisión: las formas las pone `Bridge`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `relief_lanes.gd` (`ReliefLanes`)                                                                                                                                                         | Los puentes como los ve la horda: hacia dónde camina un enemigo cuando su objetivo está sobre un tablero o él quedó debajo. Lo lee `EnemyBase`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `scripts/world/run/scatter/relief_dressing.gd` (`ReliefDressing`)                                                                                                                         | Lo que hace el scatter con el relieve: levanta las `CliffWall` y los puentes **como hijos suyos** (así arden con el bosque en el infierno de Mythos) y responde `can_place` / `nearest_place`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `scripts/world/run/scatter/relief_structures.gd` (`ReliefStructures`)                                                                                                                     | Las estructuras que visten el relieve (ver «Estructuras y vegetación» abajo).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `scripts/world/run/scatter/relief_road.gd` (`ReliefRoad`)                                                                                                                                 | El camino antiguo: losas que salen del punto de aparición por los tramos de la receta (al puente, al muelle, por el paso), con faroles de piedra. Puede faltar (`road_chance`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `scripts/world/run/scatter/relief_pieces.gd` (`ReliefPieces`)                                                                                                                             | La línea `Relief pieces:`: qué armó de verdad cada consumidor del trazado.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `scripts/world/props/forest_edge.gd` + `scenes/world/props/ForestEdge.tscn` (`ForestEdge`), `forest_edge/edge_flora.gd` (`EdgeFlora`), `forest_edge/edge_canopy.gd` (`EdgeCanopy`)        | El bosque de afuera del muro (ver «El borde: el bosque sigue afuera»).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `scripts/world/run/scatter/relief_waters.gd` (`ReliefWaters`), `scripts/world/props/cascade_flow.gd` (`CascadeFlow`)                                                                      | El agua: el río del cañón, sus nenúfares y juncos, y la cascada que lo alimenta, con la espuma que baja por cada caída.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `scripts/world/run/backdrop/giant_trees.gd` (`GiantTrees`)                                                                                                                                | Los árboles colosales del horizonte, una malla hija del `Backdrop`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `scripts/world/props/giant_mushroom.gd` + `scenes/world/props/GiantMushroom.tscn` (`GiantMushroom`)                                                                                       | El hongo gigante que reparte el scatter (`mushroom_scene`).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `scripts/fx/falling_leaves.gd` (`FallingLeaves`)                                                                                                                                          | Las hojas que caen alrededor de la cámara; es un nodo hijo de la arena.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `scripts/world/run/scatter/mesa_builder.gd` (`MesaBuilder`), `scripts/world/run/scatter/perimeter_ring.gd` (`PerimeterRing`)                                                              | Las mesetas (sorteo, plataforma y rampa) y la franja de props del borde, fuera de `scatter.gd` (`ArenaScatter`) para que ese archivo no crezca. Sus valores siguen siendo los exports del scatter (grupos «Mesetas» y «Borde») y sacan los números del RNG del scatter. `MesaBuilder.plan` sortea cada meseta entera en el `_enter_tree` del scatter (centro; después escala, giro y cara de la rampa) y se queda con ella solo si toda su huella guarda `mesa_clearance` (4 m) de la roca (`ArenaMask.box_clear`, exacta). Guarda esa huella (`Plan.is_clear`): los POI del director, los props y, con relieve, `can_grow` la esquivan con `mesa_footprint_gap`. |
| `scripts/world/run/scatter/scatter_mask.gd` (`ScatterMask`), `interior_props.gd` (`InteriorProps`), `placement_rules.gd` (`PlacementRules`), sin `class_name` (los precarga `scatter.gd`) | Lo que hacía `scatter.gd`, partido por responsabilidad: armar la máscara con los exports «Máscara de la arena» y levantar una `RockFormation` por región; el reparto interior (árboles, rocas, tocones, hongos, árboles antiguos); y las preguntas `can_place` / `can_build` / `can_grow` / `nearest_place`, que `ArenaScatter` reenvía con los mismos nombres. Los exports y los métodos públicos siguen en `ArenaScatter`.                                                                                                                                                                                                                                      |
| `scripts/world/run/scatter/prop_footprints.gd` (`PropFootprints`)                                                                                                                         | La huella en planta de cada prop con colisión que planta el scatter (troncos, rocas, tocones): una grilla de 1 m que `can_place` lee, para que nada se coloque encima de un tronco. Solo se enciende con relieve por zonas.                                                                                                                                                                                                                                                                                                                                                                                                                                       |

- **Dos superficies por corte.** Un heightmap de 1 m por muestra no puede
  dibujar una pared limpia: un escalón entre dos muestras vecinas da una cara
  que, con poca altura, cae justo entre 45 y 60 grados. Por eso el
  colisionador lleva cada corte como un **escalón duro corrido 1.5 m hacia el
  lado alto** (`ReliefLayout.LEDGE_INSET`) y la `CliffWall` lo tapa entero con
  su cornisa: lo que se pisa y se ve junto a un corte es roca. `height_at`
  responde **la superficie donde se pisa** (el escalón en la línea nominal del
  corte, cornisa incluida), no el colisionador. La cara de roca avanza una
  fracción fija de lo que baja (`CliffWall.FACE_RUN`, 76 grados) a cualquier
  altura, así que donde el corte se acaba (el pie de una rampa) la roca baja
  a cero sin pasar por la franja prohibida.
- **El suelo se amansa junto a un corte.** La ondulación del suelo queda al
  35% a menos de 5 m del contorno de una zona y sobre sus rampas, y recupera
  su fuerza a 13 m (`ReliefLattice.EDGE_DETAIL`, `EDGE_FLAT`, `EDGE_REACH`). La
  cornisa de un corte se apoya en ese suelo: sobre una loma fuerte quedaría
  con caras de 45 grados, y una rampa inclinada de más deja de caminarse.
- **Alturas.** El llano queda en 0, el macizo en +6, el segundo nivel en +12 y
  la cumbre en unos +17.5, todo sobre una loma de 2-3 m; el fondo del cañón,
  en −6. Medido en doce semillas: `min` entre −6.4 y −6.6 (no baja de −7:
  el rescate del vacío del raider está en −10), `max` entre 19.3 y 20.9, o
  sea 26-27 m de cima a fondo.
- **Un puente, y si son más, un collado entre cada dos.** La Montaña
  Escalonada lleva un solo puente (`bridge_count_min/max` = 1) y su río
  corre de punta a punta. El Gran Río lleva 2-3 (`river_bridges_min/max`):
  entre cada dos el fondo **sube por una rampa hasta el borde, sigue plano
  10 m y vuelve a bajar** (`Ravine.saddles`, `ReliefRavine.SADDLE_HALF`),
  un vado que se cruza a pie, así cada tramo tiene su salida.
- **Las salidas del río.** Un raider salta 1.5 m y las paredes miden 6: del
  fondo se sale por las rampas de las dos puntas o por las **cuatro
  escaleras del puente**, dos por orilla, una hacia cada lado. Cada escalera
  es un macizo con la cara de afuera en talud (más de 60 grados: la horda
  la trepa); su colisión es una rampa lisa de unos 35 grados y los peldaños
  son dibujo. `bridge_stair_reach` es lo que ocupa cada una a lo largo del
  cañón: de ahí sale su pendiente. El trazado de reserva acorta su cañón
  hasta que cabe (`ReliefRavine.CALM_SHRINK`). En el lago, el muelle a la
  isla es un puente con escaleras solo del lado de la orilla
  (`Crossing.has_stairs`, `Bridge.stairless_end`): una escalera recta se
  despegaría de la orilla curva de la isla, que baja al fondo por sus
  rampas. El muelle se pone antes que esas rampas y ellas lo esquivan, con
  su tablero, sus estribos y sus escaleras (`ReliefRamps`). Sin escena de
  puente (`bridge_scene` vacío) no hay muelle y a la isla se llega por sus
  rampas.
- **El orden.** El scatter llama a `Terrain.plan_relief(run_seed, medio_lado)`
  en su `_enter_tree`, **antes** de armar su máscara y elegir sus mesetas (el
  `Terrain` todavía no entró al árbol: es puro cálculo). La máscara recibe del
  relieve `keep_open` (celdas sobre zonas, cañón y a 9 m de un corte, rampa
  o puente: ahí nunca hay roca) y `barriers` (aristas entre celdas que un
  corte separa): su flood fill ya no cruza un acantilado, así que «alcanzable
  desde el spawn» significa lo mismo para ella que para un raider. Las
  mesetas guardan `relief_mesa_clearance` (18 m) y los props
  `relief_prop_clearance` (5 m).
- **Colocar sobre el relieve.** Nadie pone nada sobre un corte, una rampa o un
  puente. La pregunta es `arena_bounds.can_place(xz, margen)` (máscara +
  lejos del relieve + fuera del faldón de las formaciones, de las mesetas y
  del claro de cada estructura, y nunca sobre la huella de un prop con
  colisión, `PropFootprints`: un portal de salida encima de un tronco de
  8 m no lo alcanza nadie); `is_walkable` sigue siendo **solo** la máscara,
  porque los vigilantes del harness la leen así. `can_grow` es la misma
  pregunta sin la huella de los props, para la vegetación del suelo, que sí
  llega hasta el pie de un tronco. `can_build` (la pregunta del director) es
  `can_place` más: fuera del cañón y, en todo mapa, a su margen de la roca de
  la máscara (distancia exacta, `ArenaMask.rock_distance`) y de la huella de
  cada meseta. El margen se cuenta desde el borde de lo que se pone:
  `Interactable.footprint_reach()` mide sus cuerpos sólidos. La hacen
  `StageLayout.walkable_xz` (POIs, eventos, lluvias, portal de salida; 5 m),
  `SpawnPoints` (4 m, y un spawn tampoco cae sobre la punta de un árbol) y
  `BossBase._safe_arena_point` (su export `relief_margin`, 5 m; además sube el
  punto al suelo si quedó bajo una zona elevada). Un spawn que no encuentra
  lugar en los ocho intentos de su banda se corre al punto libre más cercano
  (`SpawnPoints._off_relief`) en vez de nacer sobre una cornisa.
  `nearest_place` busca en anillos hasta 76 m: con el raider parado sobre
  una formación de roca grande, el punto libre más cercano queda a más de
  20 m, y sin eso el enemigo nacía sobre la roca. `can_build` es
  `can_place` fuera del cañón: el cauce mide 24-27 m, así que su medio queda
  lejos de las paredes y pasa la pregunta de colocar, pero un santuario no
  se levanta en el río. La usa `StageLayout.walkable_xz` (todo lo que pone
  el director); lo que cae al morir y los spawns siguen con `can_place`. Lo que cae
  donde murió alguien pasa por `EnemyLoot.drop_point` →
  `arena_bounds.nearest_place` y se apoya **siempre** en el suelo: un cofre
  soltado en mitad de una rampa aparece al costado, y el de quien murió
  encima de una piedra no queda flotando. La estrella que ronda
  (`PowerUpPickup`) rebota al pie de un corte como contra una roca
  (`roam_max_rise`: el suelo no puede subir más de 2 m en lo que mira
  adelante) y sube por las rampas; bajar, baja por donde sea.
- **El puente no es un refugio: `ReliefLanes`.** Bajo los arcos se pasa
  caminando, así que ahí no hay pared que trepar: un enemigo que persigue
  en línea recta a quien está parado en el tablero se quedaría debajo para
  siempre. `ReliefLanes` le cambia el rumbo en tres casos: si su objetivo
  está **sobre el tablero** y él en una orilla, va a la boca de su
  cabecera y de ahí derecho por el tablero; si él está **en el cañón**, va
  a un punto de la orilla al costado de la obra (trepa la pared o la
  escalera que encuentre) y de ahí a la cabecera; y si quedó **bajo el
  tablero** persiguiendo a alguien de arriba, sale por el costado en vez
  de quedarse contra el estribo. En todo lo demás devuelve la línea recta
  de siempre. `ReliefDressing.raise` lo arma con los puentes ya colocados,
  el scatter lo publica (`arena_bounds.horde_lanes()`) y `EnemyBase` lo pide
  una vez al nacer y llama a `seek()` en cada tick; mientras ningún raider
  anda por un puente cuesta una comparación por enemigo. Las torres y las
  barandas van en un cuerpo aparte (`Bridge/Barriers`): son obstáculos, no
  pisos (el arnés lee como suelo todo lo que choca del `Bridge`, y por una
  baranda nadie camina). El tablero queda 3 cm bajo el claro de sus
  cabeceras: se entra sin escalón.
- **El Backdrop** de una arena con relieve por zonas arma el suelo lejano como
  un **marco** de cuatro `PlaneMesh` alrededor de la arena, al nivel de su
  borde (`rim_drop`). Un plano entero bajo el fondo del cañón dejaría un
  escalón de 6 m en el borde, y al nivel del borde taparía el cañón.
  `PlaneMesh` a propósito: `HellSky` reconoce el suelo lejano por ese tipo.
  En el Bosque Hueco ese marco queda debajo del bosque de afuera: la franja
  de pasto del `Terrain` y el manto de copas de `ForestEdge` lo tapan, y
  desde la arena no se ve (ver «El borde: el bosque sigue afuera»).
  Con `peak_count` mayor que cero levanta además una **cordillera**: picos
  facetados de 55-130 m en un anillo lejano (2.1-3 veces la mitad de la
  arena), en una sola malla con color de vértice y su propio RNG. Es lo que
  le da horizonte al mapa desde cualquier punto.
- **Logs.** `Relief layout: <mapa> zones=N raised=N ravines=N cuts=N tallest=M
peak=M bridges=N ramps=N fallback=B digest=H recipe=<id>` (junto a
  `Terrain built:`; `tallest` es el corte más alto, `peak` la cima sobre el
  llano; el digest se repite con la misma semilla y cambia con otra),
  `Relief dressing: N cuts, N faces, N shapes, tallest=M, N bridges in N ms`
  (un `WARNING` si alguna cara de roca queda entre 45 y 60 grados, con sus
  `Relief dressing detail:`), `Relief pieces: <mapa> recipe=<id>
stepped_mountain=N hollow_tree=N ravine=N river=N bridges=N waterfall=N
road=N twin_mounts=N lake=N island=N springhead=N buttes=N own=… wanted=…`
  (lo que armó de verdad cada consumidor, después del scatter; `own` es
  `ok` si está la pieza propia de la receta (`ReliefRecipes.own_pieces`),
  `missing:<llave>` si falta y `undefined` si la receta no la declara;
  `wanted` son las piezas opcionales que pidió el sorteo, o `none`: una
  pedida que no aparece no cupo), `Relief waters: no room for the cascade off zone N` si la
  cascada de la montaña no cabe, `Forest edge: …` (ver abajo) y `Ground
cover: N chunks, N faces in N ms`.

#### El borde: el bosque sigue afuera

Desde adentro de la arena, un borde o una esquina se lee como el bosque que
sigue, no como el fin de una placa. Tres piezas, todas de la arena con
relieve por zonas (grupo «Borde del mapa» de `ReliefSettings`;
`outside_reach = 0` las apaga):

- **El suelo de afuera (`OutsideRelief`).** Una sola función de altura: sale
  del nivel del borde en el muro, sube `outside_rise` en la franja y sigue
  en lomas boscosas (`outside_far_rise`, `outside_hills`) hasta el
  horizonte. Concuerda con el trazado: detrás de una zona elevada pegada a
  un muro sube más (`outside_follow`: la montaña sigue del otro lado) y
  donde un cañón apunta a un muro se abre un valle que lo continúa
  (`outside_valley`). La distancia al cuadrado de la arena se redondea en
  las esquinas: las curvas de nivel son arcos y nada se lee como la esquina
  de un cuadrado. Sale de la semilla de partida con su sal, sin RNG.
- **La franja (`OutsideApron`).** La malla del `Terrain` sigue
  `outside_reach` (22 m) pasado el muro en una retícula de 2 m que comparte
  los vértices del borde: el mismo pasto (`forest_ground.gdshader`), sin
  costura, que arde con el frente de Mythos (`HellDressing` quema lo que
  cuelga del `Terrain` con ese shader) y lleva los reflejos de la marea de la
  langosta (`LobsterTide` copia `Terrain/MeshInstance3D`). No tiene
  colisión: el `HeightMapShape3D` termina en el muro.
- **El bosque (`ForestEdge`, hijo del scatter).** Sobre la franja, los
  árboles y rocas de la arena (`tree.glb`, `tree-tall.glb`, `rock-a.glb`) en
  mallas unidas por trozo de 20 m, con matas y troncos caídos (`EdgeFlora`);
  del fondo de la franja al horizonte, un manto de copas sobre las lomas en
  trozos de 80 m colgados del `Backdrop` con su propio `StandardMaterial3D`
  (`EdgeCanopy`), que `HellSky` tiñe con el horizonte. Se arma por frames
  desde que empieza la etapa sin pasar de `slice_ms` (3 ms) por frame; al
  terminar avisa (`is_built`, señal `built`, grupo `forest_edge`) e imprime
  `Forest edge: near=N far=N trees=N rocks=N faces=N in N ms slice_max=M
ms`. Sin colisión: lo único que frena son los muros del `Perimeter`, y
  por eso nada de la franja asoma adentro: cada árbol, roca, mata o tronco
  guarda su propio radio más `wall_gap` (0.3 m) con el muro (lo que no cabe
  no se pone). Cada trozo se siembra con la semilla de partida, su sal y su
  lugar.
- **La regla del borde.** Adentro del muro, el suelo que un cuerpo alcanza a
  menos de `rim_flat_band` (10 m) de él queda a menos de 1 m del nivel del
  borde: los muros (y = −5 a 12) siempre alcanzan. El relieve vuelve en los
  `rim_blend` metros siguientes (`ReliefField`), y lo que se acerca al borde
  sigue solo afuera. Lo miden los barridos `rim` y `edge` (ver «El harness
  del relieve por zonas»).
- **Medido** en las cuatro recetas y cinco semillas: entre 285 000 y 300 000
  caras de bosque armadas en 84-94 ms en total, con la porción más larga de
  3.5-3.9 ms.

#### Estructuras y vegetación

Lo que le da altura y carácter al relieve. Las escenas salen del
`ReliefSettings` de la arena (grupo «Estructuras»): una escena vacía apaga
esa pieza. Todo cuelga del scatter, así arde con el bosque, y nada saca
números del RNG de la partida.

| Pieza                    | Dónde va                                                                                                                                                                                                                                                                           | Con qué                                                                                              |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| **Árbol Hueco**          | Al borde de la cumbre que queda más lejos de su rampa, con la boca del hueco hacia el centro; en el Lago de la Isla, en el medio de la isla, de frente al muelle. El Gran Río y el Paso de los Dos Montes no lo llevan. 30 m: se ve desde todo el mapa.                            | `scenes/world/props/HollowTree.tscn` (`hollow_tree.gd`)                                              |
| **Portales**             | En la boca de cada rampa de los niveles altos y de la isla: un pilar detrás de cada esquina de la rampa y el dintel encima. En el Paso de los Dos Montes, además, uno sobre el camino en cada boca del paso (`PASS_GATE_DISTANCE`, 44 m del spawn).                                | `StandingStones.tscn`, `layout = GATE`                                                               |
| **Menhires**             | Una pareja al pie de cada rampa que baja al llano.                                                                                                                                                                                                                                 | `layout = MENHIR`                                                                                    |
| **Círculo de piedras**   | En un claro al nivel donde aparece el equipo, a unos 36 m del spawn; en el Paso de los Dos Montes, uno en cada cima.                                                                                                                                                               | `layout = CIRCLE`                                                                                    |
| **Ruinas**               | Hasta `ruin_count` columnatas rotas en claros del llano, a 18 m o más del borde (`RUIN_EDGE_GAP`) y con sus piedras a 4.5 m o más de la roca de la máscara (`RUIN_ROCK_GAP`): pegada a una roca o al anillo de árboles del borde, una ruina encierra un rincón al que no se entra. | `layout = RUIN`                                                                                      |
| **Monolitos**            | Hasta `monolith_count` piedras de 6.5-9.5 m, sueltas por el mapa.                                                                                                                                                                                                                  | `layout = MENHIR`, con otras medidas                                                                 |
| **Agua**                 | Una cinta a nivel en cada tramo de fondo del cañón, del río o del lago.                                                                                                                                                                                                            | `water_material`                                                                                     |
| **Árboles antiguos**     | 38 por etapa, 2.5 veces más altos que los demás; los planta el scatter (`ancient_tree_scene`, `ancient_tree_count`).                                                                                                                                                               | `scenes/world/props/AncientTree.tscn`                                                                |
| **Vegetación del suelo** | Arbustos, matas, flores, hongos y piedras chicas en todo el mapa.                                                                                                                                                                                                                  | `scenes/world/props/GroundCover.tscn` (`ground_cover.gd`), hija del scatter en la escena de la arena |

- **`LowPolyMesh`** (`scripts/world/props/low_poly_mesh.gd`) arma mallas
  facetadas con color de vértice a partir de piezas simples (caras, prismas
  entre dos anillos, cajas, copas). El material es
  `assets/materials/vertex_paint.tres`: blanco por color de vértice, que es
  lo que `HellDressing` sabe quemar. **No uses `MultiMesh` para nada que
  cuelgue del scatter**: el infierno solo viste `MeshInstance3D`, y lo demás
  quedaría verde en un bosque en llamas.
- **`StandingStones`** hace las cuatro formas de piedra con una sola escena;
  quien la coloca fija `layout`, `span` y `shape_seed` antes de que entre al
  árbol. Cada piedra parada lleva su cilindro de colisión; los dinteles y
  las piedras caídas, no. Nada pasa de 10 m: la horda trepa 10 de una vez, y
  lo que no cruza lo rodea.
- **`GroundCover`** parte el mapa en trozos de 20 m y arma una malla por
  trozo, unos pocos por frame desde que empieza la etapa (unos 135 trozos,
  unas 40 000 caras, 90 ms en total): arbustos, pasto, flores, hongos,
  piedras y helechos. No tiene colisión. No planta sobre roca, cortes,
  rampas, puentes, el fondo del cañón ni el claro de una estructura
  (`arena_bounds.can_grow`).
- **El camino antiguo (`ReliefRoad`)** sale del punto de aparición y sigue
  los tramos que dejó la receta (`ReliefLayout.road_legs`): al puente más
  cercano y un trecho por la otra orilla (Gran Río), al muelle y en la isla
  hacia el Árbol (Lago de la Isla), o el paso de punta a punta (Dos Montes).
  En la Montaña Escalonada baja por la rampa del macizo que queda más cerca
  del puente, llega a su cabecera por el llano (nunca sobre un corte) y
  sigue 28 m por la otra orilla hasta perderse. Puede faltar: sale con
  `road_chance` (0.7) en todas las recetas menos el paso. Las losas se apoyan en el suelo por sus cuatro esquinas
  y no tienen colisión; cada 15 m va un farol de piedra (un solo cuerpo,
  `RoadLamps`, con un poste por farol). Devuelve su franja como claros, así
  ni un prop ni el pasto ni un círculo de piedras caen encima.
- **El agua (`ReliefWaters`)**: el río es una cinta a nivel por tramo hondo
  del cañón, con nenúfares y juncos lejos del puente. La **cascada** nace en
  un manantial sobre el macizo, cae por su acantilado a una poza, cruza el
  llano y vuelve a caer al cañón; se busca a unos 40 m del puente, donde
  el macizo queda cerca y no hay una rampa, y si no cabe en ningún lado no
  se pone. El agua que cae deja la cornisa antes de caer (la roca del corte
  asoma) y `CascadeFlow` hace bajar unos copos de espuma para que se vea
  correr. En el Gran Río y el Lago de la Isla la cascada cae de una
  meseta-manantial junto al cañón (`RecipeKit.place_springhead`), que el
  planificador deja solo si su cascada cabe (`ReliefWaters.cascade_spot`):
  nunca queda una meseta sin agua. Se apagan todas con
  `ReliefSettings.cascade`.
- **Los árboles colosales (`GiantTrees`)** son del `Backdrop` (grupo
  «Árboles colosales», `giant_count`): troncos de 125 a 190 m alrededor de
  la arena, con la copa sobre la niebla. Una malla, sin colisión.
- **`GiantMushroom`** es un prop del scatter (`mushroom_scene`,
  `mushroom_count`): solo frena su pie; el sombrero y los hongos chicos se
  atraviesan. Su forma se siembra con su posición. Ni los hongos ni los
  árboles ni los tocones crecen dentro del cañón; las rocas sí.
- **`FallingLeaves`** es un `GPUParticles3D` hijo de la arena que sigue a la
  cámara y deja de soltar hojas cuando empieza una transformación de etapa.
  Ojo con las semillas: el motor saca un número del RNG global al instanciar
  un nodo de partículas, así que agregar o quitar uno de una arena cambia el
  mundo que arma un mismo `BONK_GAME_SEED` (la Cacería diaria siembra el
  scatter directo y no se mueve).
- Las estructuras entran al grupo `relief_structures` (`ReliefStructures.GROUP`)
  y devuelven su claro al scatter: `can_place` y el reparto de props lo
  esquivan. Se colocan **después** de los POIs y las mesetas (los esquivan) y
  **antes** de los props.

**La consulta de la etapa: `Terrain.relief_features()`.** Solo lectura, para
quien construya encima (mecánicas de mapa, estructuras). Vacía sin relieve
por zonas. Posiciones en el mundo, con su altura real:

| Llave       | Cada fila                                                                                                                                                                                |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `crossings` | `a`, `b` (los dos extremos del tablero), `span`, `width`                                                                                                                                 |
| `cuts`      | `foot`, `rim`, `height`, `normal` (hacia el lado bajo), `zone` (−1 = pared del cañón): un tramo por punto de cada línea de corte                                                         |
| `floors`    | `kind` (`"ravine"` o `"raised"`), `center`, `extent` (largo y ancho), `zone`, `tier` (`"massif"`, `"tier"`, `"summit"` o `"butte"`) y `parent` (la zona sobre la que está apilada, o −1) |
| `ramps`     | `top`, `foot`, `width`, `zone` (−1 = del cañón: las de las dos puntas y las de cada collado)                                                                                             |
| `sites`     | `center`, `radius`: claros casi planos donde cabe una estructura de 10 m lejos de todo corte (no mira rocas ni props: eso se le pregunta a `can_place`)                                  |

Los puentes son escenas sueltas (`Bridge.tscn`, con `span`, `width`, `drop`,
`overlap`, `stair_reach` y `deck_ends()`), hijas del scatter: una mecánica
que los rompa los encuentra ahí. Si un puente deja de servir, hay que
sacarlo también de `ReliefLanes`, o la horda seguirá yendo a su cabecera.

### La regla de apoyado

**Nada se coloca a y = 0.** Todo pasa por `Terrain.height_at`, que responde
la superficie donde se pisa (con relieve por zonas, las cornisas de roca
incluidas).

Lo que se pone **encima** del terreno (el tablero de un puente, el estrado
de una meseta, una roca) no está en `height_at`. Los ataques que miden
contra un raider usan el suelo **real**: `AttackFloor`
(`scripts/fx/attack_floor.gd`, con `preload`) tira un rayo hacia abajo
desde la altura de quien pregunta + `RISE` (2 m), saltándose los cuerpos.
Así un raider en el Gran Puente está sobre el tablero, y una onda que corre
por el cauce pasa por debajo sin tocarlo. Lo usan `MythosBody`, el Aliento,
`FireWave`, `ShockRing`, `FireBeam`, `FireTornado`, `TelegraphLane`, el
anillo de la llegada de Mythos y el Estallido de raíces del Rey Pútrido;
el golpe falla si `|raider.y - suelo| > height_window`.

| Dónde                                                              | Cómo                                                                                                                                                       |
| ------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Props del scatter                                                  | `spawn_prop` **ignora** el `pos.y` que le pasan y usa `ground_height()`                                                                                    |
| Línea de perímetro, mesetas                                        | por el mismo `spawn_prop` (el borde, `PerimeterRing`) y por `ground_height()` (las mesetas, `MesaBuilder`)                                                 |
| Formaciones rocosas de la máscara                                  | `RockFormation.build` levanta cada vértice sobre `height_at` de su propio XZ                                                                               |
| Puntos del director                                                | `StageLayout.claim_clear_point()` → `terrain_height()`                                                                                                     |
| Eventos, portales, ruletas, altares, manantiales, cofres de evento | `StageLayout.event_point()` / `claim_clear_point()`                                                                                                        |
| Minijefe secreto                                                   | `SecretTrigger.miniboss_spawn_point`: el punto libre más cercano a `spawn_offset` donde cabe su cuerpo, apoyado con `StageLayout.ground_under`             |
| Portal de salida                                                   | `StageLayout.exit_portal_point()`, apoyado por `ground_height`                                                                                             |
| POI barajados                                                      | `StageLayout.shuffle_ground_interactables` apoya en el relieve los que la escena deja por debajo de `POI_PLATFORM_Y` 0.5; los de plataforma conservan su y |
| Spawn del equipo                                                   | `Arena.spawn_origin()` y `RunSystems.place_party` (cada offset del anillo lee su propia altura)                                                            |
| Anillo de cofres del jefe                                          | uno por uno en `BossBase._drop_chests`                                                                                                                     |
| Spawns de enemigos                                                 | `EnemySpawner.ring_position` → `SpawnPoints.ground_height`                                                                                                 |
| Cofres soltados por un cuerpo (shiny, anillo del jefe)             | `EnemyLoot.drop_point`: con relieve por zonas, el punto libre más cercano y `height_at`                                                                    |

**Las dos sondas de suelo** (`StageLayout.ground_height`,
`SpawnPoints.ground_height`, en `scripts/systems/spawner/spawn_points.gd`) barren **todo** el relieve —desde sobre la
meseta más alta (`max_height` + margen) hasta bajo la hondonada más honda
(`min_height` − margen)— y su fallback **no es 0** sino `height_at`: cero es
una altura real en un heightmap, así que un fallback a 0 enterraría o
levitaría lo que colocara.

**Las dos puertas del harness se reescribieron con el terreno, no se
aflojaron**: el barrido de máscara centra su cápsula en
`height_at(muestra) + SWEEP_CAPSULE_CENTER_Y` y **excluye el RID del terreno**
de la consulta (una cápsula que toca el suelo no es una apertura; rocas, props
y muros siguen contando); el vigilante de celda bloqueada compara
`y − height_at(xz)` contra `FLOOR_STAND_MAX_Y`.

## Arena irregular

- Qué es: cada partida el cuadrado de la arena (**240x240**; **320x320** en el Bosque Hueco) recibe una **máscara de celdas**. Vive en `scripts/world/run/scatter/arena_mask.gd` (`ArenaMask`, `RefCounted`, sin Inspector): el scatter (`scatter.gd`, grupo `arena_bounds`) la crea en su `_enter_tree` (`ScatterMask.build`, `scripts/world/run/scatter/scatter_mask.gd`), con **su** RNG, y le copia sus exports `mask_*` del grupo «Máscara de la arena» antes de `build()`; ahí vive la acreción, y sus repasos (muescas, rendijas, el flood fill y los pasillos) están al lado, en `MaskPasses` (`mask_passes.gd`). `mask_cell_size` (**5 m**, o sea 48x48 celdas), y entre `mask_blobs_min` y `mask_blobs_max` (**5-8**) formaciones crecen por **acreción** desde una semilla hasta `mask_blob_cells_min..max` (20-50) celdas: cada paso añade una celda de la frontera, con peso hacia el eje propio de la formación (crestas, `mask_ridge_bias`) y hacia celdas ya rodeadas por dos o más lados (masas compactas). Las semillas guardan `mask_blob_spacing` (10 celdas) entre sí, dos formaciones distintas dejan siempre `mask_formation_gap` (2) celdas abiertas entre ellas, el anillo exterior de `mask_border_cells` (2) celdas nunca lleva roca y nada crece a menos de `mask_protect_radius` (15 m, medido al cuadrado de la celda) del spawn ni de los spots de verticalidad. Una celda abierta rodeada por tres lados se rellena (`MaskPasses.fill_notches`) y un flood fill 4-vecinos desde el spawn **sella** cualquier bolsa no alcanzable. Si queda menos de `mask_min_open_fraction` (0.84) abierto se reintenta con menos formaciones. Los enemigos trepadores cruzan la roca; el jugador solo si sube encima (la cresta se camina).
  - **Cuánto tapa.** Medido en 34 arranques (3 biomas × semillas 1-8 más las arenas de un `verificar.sh`): **7.3-15.5%** de las celdas, 5-8 formaciones por etapa; el techo es 16% por `mask_min_open_fraction`.
  - **Una formación por región** (`scripts/world/rock_formation.gd`, `class_name RockFormation`). `ScatterMask.raise_formations()` parte las celdas bloqueadas en regiones 4-conexas y levanta **un** `StaticBody3D` por región: una malla facetada (sombreado plano, un color por faceta) con un acantilado que empieza `margin_min..margin_max` (1-2 m, campos del `RockFormationStyle`) **fuera** de las celdas y una cresta cuya altura sigue la distancia al contorno —una cresta larga se lee como cresta, una masa compacta tiene cumbre—, picos de ruido _ridged_ y un techo suave en `max_height` 8 m (también del estilo), por debajo de los 10 m que un trepador escala de una vez (`EnemyBase.max_climb_height`). Log `Rock formations: %d regions, %d faces, %d shapes, tallest=%.1f in %d ms`.
  - **La colisión ES la malla.** Cada cuadrilátero visible es también un prisma convexo (sus 4 esquinas más las mismas hundidas bajo el terreno), partido por la diagonal **más alta**, que es justo la envolvente superior de las 4 esquinas: el techo del prisma son los dos triángulos que se ven. Nada invisible contra lo que chocar, nada visible que se atraviese. Convexo y no trimesh a propósito: un trimesh no tiene interior, y el barrido de máscara del harness para una cápsula **dentro** de la roca en cada frontera.
  - **El sello es estructural.** El paso de la malla divide exacto el tamaño de celda, así que cada frontera de celda es una fila de aristas de la malla (los vértices sobre una frontera solo se desplazan A LO LARGO de ella), y la huella empieza siempre al menos `margin_min` fuera de la frontera, donde el perfil ya está alto (peor caso del perfil por defecto ≈ 0.95 m). `build()` mide cada vértice de frontera y `push_warning` si queda bajo `SEAL_MIN_HEIGHT` (0.75 m): hace fallar `verificar.sh`.
  - **No hay muros invisibles**: lo que bloquea es lo que se ve, y una formación es roca maciza de borde a borde, sin interior hueco al que un raider pueda saltar ni techo plano por el que un trepador camine.
  - **Paleta por bioma** en el `formation_style` de cada scatter (un `RockFormationStyle`, `scripts/world/run/scatter/rock_formation_style.gd`): `assets/world/rock_style_hollow_woods.tres` (granito con musgo), `assets/world/rock_style_ash_dunes.tres` (arenisca roja con estratos y escalones: `strata_strength`, `terrace_strength`, `terrace_step`) y `assets/world/rock_style_gloomfen.tres` (pizarra oscura musgosa). Para cambiar cómo se ve la roca de un mapa se edita su `.tres` en el Inspector. El color va **horneado en vértices** sobre `assets/materials/rock_formation.tres` (blanco × color de vértice, sRGB), incluido el sombreado por pendiente: con el ambiente y la niebla de las arenas el sol solo no separaba un acantilado de una cresta y la primera versión se leía como una maqueta de papel.
  - Los árboles (`scenes/world/props/Tree.tscn`, script `scripts/world/props/tree_prop.gd`) cambian su `TreeModel` de vista previa por uno de dos modelos al azar con una escala al azar al entrar al juego: los modelos, la probabilidad y los rangos de escala son exports de la escena (tres tiradas del RNG de la partida, siempre en el mismo orden).
  - Los props interiores (`InteriorProps._is_clear`) guardan `formation_clearance` (2.5 m) a cualquier celda bloqueada, y la huella de cada meseta (plataforma y rampa, a su escala y con su giro) guarda `mesa_clearance` (4 m) a toda celda de roca (`ArenaMask.box_clear`, exacta: la roca asoma hasta ~3 m más allá de sus celdas), para que ni un árbol ni una rampa salgan de un acantilado.
  - Las rocas sueltas (`Rock.tscn`, `DuneRock.tscn`) siguen llevando **un `ConvexPolygonShape3D` por blob visible**, con los puntos horneados en la transformación del blob para que `spawn_prop` pueda escalar **uniformemente** (Godot no soporta escalar una forma de colisión de forma no uniforme). `DuneRock.tscn` se pinta con `assets/shaders/faceted_rock.gdshader` (`boulder_red.tres`): normal de cara por derivadas, para que no parezca un canto rodado junto a las formaciones. `Rock.tscn` es el modelo `rock-a.glb`, con el color de su textura `colormap.png`; `boulder.tres` no lo usa ninguna escena. `rock.tres` y `red_rock.tres` siguen en plataformas y santuarios, sin cambios.
- API: `is_walkable(Vector2)`, `random_walkable_point()`, `blocked_cell_count()`, `open_cell_count()`, `blocked_cells()`, `cell_center(Vector2i)`, `cell_of(Vector2)` (las tres últimas las usa el barrido de máscara del harness), más `can_place(Vector2, margen)` y `nearest_place(Vector2, margen)`. Son métodos de `scatter.gd` que reenvían a su `ArenaMask` y, las dos últimas, a `PlacementRules` (`scripts/world/run/scatter/placement_rules.gd`), que también responde `can_build` y `can_grow` y le pregunta al relieve con `ReliefDressing`. **Dos preguntas distintas:** `is_walkable` es solo la máscara (lo que la roca bloquea; la leen los vigilantes del harness); `can_place` es la de quien **coloca** algo, y en una arena con relieve por zonas suma «lejos de cortes, rampas, puentes, faldones de formación y mesetas» (en las demás es idéntica a `is_walkable`). Consumidores de `can_place`: `SpawnPoints.ring_position` / `band_position` (`scripts/systems/spawner/spawn_points.gd`, detrás de `EnemySpawner.ring_position` y `spawn_pressure_burst`) (reintentan hasta hallar un punto que sirva, no clampean), el `StageLayout` del director (un **único** camino, `walkable_xz`, para portales, ruleta, altares, cofres de evento, lluvias y el portal de salida) y `BossBase._safe_arena_point`; `nearest_place` lo usa `EnemyLoot.drop_point`. `InteriorProps._is_clear` y `MesaBuilder.plan` preguntan lo mismo con sus propios márgenes.
- Con relieve por zonas la máscara recibe dos cosas más en `ArenaMask.build(protected_seeds, keep_open, barriers)`: las celdas que el relieve necesita sin roca y las aristas entre celdas que un corte separa. El flood fill desde el spawn no cruza esas aristas, así que sella (o abre un pasillo hasta) cualquier bolsa que quedara encerrada entre una formación y un acantilado. Y **no deja pasillos de una celda**: una celda abierta con roca a los dos lados opuestos se rellena (`MaskPasses.fill_slots`), y si es una de las que el relieve mantiene abiertas, se abre la roca que la aprieta (`MaskPasses.free_squeezed`). Al final, `MaskPasses.seal_pinched` repite el relleno sin cruzar los bordes **apretados** (dos celdas abiertas cuyo borde común tiene roca en sus dos puntas, en rendija o en Z: el faldón de 1-2 m tapa los 5 m) y sella lo abierto que así no alcanza; antes devuelve a suelo toda celda protegida que quedó con roca y le abre a cada una que quedó aislada un pasillo de tres celdas que no cruza un corte. Sin esto la roca encerraba bolsillos de suelo que la máscara contaba como alcanzables. El faldón de dos brazos de roca cierra la boca de un pasillo así y deja adentro un rincón al que no se entra caminando pero donde sí aterriza un raider que vuela. En el Bosque Hueco, además, los props guardan `formation_clearance` 4.5 m con la roca (entre un tronco y un faldón siempre cabe un cuerpo), el borde no planta en las esquinas (`perimeter_corner_gap`) ni sobre el faldón de una formación. La máscara se construye en `_enter_tree` (antes del barajado del director) con el mismo RNG. Log `Arena mask:`, que **imprime la fracción abierta** (la puerta que persigue el bucle de reconstrucción).
- Inicio irregular: `StageFixtures._randomize_starting_pois` (`scripts/world/run/director/stage_fixtures.gd`) elimina cofres/altares colocados con `poi_skip_chance` (conserva al menos el primer cofre) y añade `extra_start_chests_min..max` cofres en puntos libres. Log `Start layout:`.

## Minimapa y mapa (Tab)

Cada vista de jugador tiene **su propio** minimapa en la esquina y **su
propio** mapa a pantalla completa con Tab. En 240×240 con relieve, «¿dónde
estoy y dónde está lo que no he abierto?» no se responde mirando alrededor.

### Las piezas

| Pieza                    | Qué es                                                                         | Dónde vive                                                                                                                                  |
| ------------------------ | ------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `FogOfWar`               | lo que el equipo **ha visto** de la etapa                                      | `scripts/systems/fog_of_war.gd`, nodo de `RunSystems.tscn`, grupo `fog`, `static find(tree)`                                                |
| `MapDraw`                | **el** estado del mapa: texturas de suelo y niebla, marcadores y sus formas    | `scripts/ui/maps/map_draw.gd` (`RefCounted`; `ViewWidgets` crea **uno solo**)                                                               |
| `MapGround`              | la imagen del suelo de la etapa: relieve y formaciones de roca                 | `scripts/ui/maps/map_ground.gd` (funciones estáticas)                                                                                       |
| `MapView`                | **una vista** del mapa: el suelo con su niebla, los marcadores y la proyección | `scripts/ui/maps/map_view.gd`, `scenes/ui/maps/MapView.tscn`, shader `assets/shaders/map_ground.gdshader`                                   |
| `Minimap` / `MapOverlay` | los dos widgets; cada uno lleva un `MapView`                                   | `scenes/ui/maps/Minimap.tscn` (`minimap.gd`) y `scenes/ui/maps/MapOverlay.tscn` (`map_overlay.gd`), ambos creados por `ViewWidgets` del HUD |

**`MapDraw` es uno solo a propósito, y una sola instancia**: `ViewWidgets`
la crea en `build()` y se la pasa a cada minimapa y a cada mapa de Tab con
`set_map()`. Todos los widgets de todos los jugadores muestran el mismo estado
(la niebla es del equipo y el suelo es el mismo), así que se mira una vez por
refresco y no una vez por widget, que en co-op de cuatro serían ocho. Y
escrito dos veces, la única pregunta interesante —«¿por qué el marcador cae
en un sitio distinto en el minimapa?»— tendría respuesta.

Reparto de trabajo, y **cuándo** corre cada cosa:

- `build_background(arena)` — **una vez por etapa**, desde
  `ViewWidgets.on_stage_started`. Pide la imagen a `MapGround.build()`:
  `Terrain.map_image(PIXELS_PER_METER)` (tinte del bioma sombreado por altura;
  1.0 px/m = 240 px para una arena de 240 m) con las **formaciones de roca**
  pintadas encima, para que el mapa tenga la **forma irregular** de la etapa.
  Cada celda que la máscara bloquea toma el `rock_color` del
  `formation_style` del scatter (la roca del mapa es la del mundo); el borde
  sale de interpolar la máscara entre centros de celda, así que una formación
  se ve como una mancha de borde redondo con contorno oscuro y no como una
  escalera de cuadrados de 5 m. Cuesta unos 29 ms por etapa (medido sin
  ventana en los tres biomas), una sola vez para todos los widgets.
- `refresh()` — cada `ViewWidgets.refresh_seconds` (0.1 s). Hace las dos
  cosas de abajo y emite `refreshed`, que es lo que hace redibujar a las vistas.
  - `sync_fog()` sube la `Image` de la niebla a `fog_texture`, **pero solo si
    cambió**: compara la identidad del nodo de niebla y `FogOfWar.revision`
    con lo último que subió. **Contrato**: quien escriba `FogOfWar.image`
    fuera de `fog_of_war.gd` sube `revision`.
  - `collect_markers()` junta quién está dónde, filtrado por la niebla, con
    los de `order` más alto al final (se dibujan encima).

Son **métodos planos sin Control**: un soak headless los ejercita aunque nada
se dibuje bajo el renderer dummy.

**La niebla se mezcla en la GPU**, no en GDScript: el shader
`map_ground.gdshader` lee el suelo y la niebla como dos texturas y las mezcla
al dibujar. Componerlas en una imagen son 57 600 `get_pixel`/`set_pixel` cada
vez que alguien pisa suelo nuevo; subir la niebla tal cual deja el refresco
entero en centésimas de milisegundo. Del
shader salen además el **borde suave** de la niebla (la imagen es de 2 m por
píxel y sin suavizar se ve en escalones), el zoom, el giro y el recorte
circular del minimapa. Lo inexplorado se va hacia `MapView.unexplored_color` con
`unexplored_strength` 0.84, **no** se pinta opaco: la silueta del mapa es una
pista, lo que hay **encima** es la recompensa. Los valores del shader los
pone `map_view.gd` desde sus exports; el `.gdshader` no se edita para cambiar
un color.

### `MapView`: una vista

`MapView.tscn` es un `Control` con dos hijos: `Ground` (un `TextureRect` con
el shader) y `Markers` (un `Control` vacío donde `map_view.gd` dibuja los
marcadores por su señal `draw`). Siempre usa el cuadrado más grande que cabe
en su rectángulo.

- `set_map(map)` le da el `MapDraw`; `look_at_world(centro_xz, giro)` mueve
  y gira la vista. Con `view_radius` 0 muestra toda la arena.
- `to_view(xz)` es **la** proyección mundo→vista (centro, zoom y giro), y el
  shader usa la inversa con los mismos tres números: un marcador nunca cae
  donde no está su suelo.
- Las formas las dibuja `MapDraw.draw_glyph()` (estática, también la usa la
  leyenda): el relleno y un **contorno de tinta** suavizado, para que un
  marcador se lea sobre cualquier suelo. La flecha de un jugador apunta con
  `MapDraw.facing_of(rotation.y)` — un cuerpo camina hacia su −Z local, que en
  el mapa es `(-sin, -cos)`.
- Cada jugador tiene su color (`MapDraw.PLAYER_COLORS`, J1 a J4); un caído
  lleva además un anillo rojo.

### Niebla de guerra

- Estado autoritativo: **una `Image` L8** (255 explorado, 0 desconocido),
  `meters_per_pixel` 2.0 → 121×121 para 240 m. Nada fuera de `FogOfWar`
  escribe en ella.
- Se pinta un disco de `reveal_radius` 18 m por raider **vivo y caído** cada
  `paint_interval` 0.2 s. Los caídos revelan porque su cuerpo sigue ahí.
- **Compartida por todo el equipo**: en co-op, cuatro raiders explorando cuatro
  esquinas están explorando **un** mapa.
- Ámbito de partida: se reconstruye por etapa desde
  `WorldDirector.on_stage_started` (no desde la señal `stage_changed`: por ese
  hook pasa también la etapa 0, así que no hay caso especial de primera etapa)
  y no persiste nada entre incursiones.
- `explored_fraction()` no barre la imagen: `reveal_at` lleva la cuenta de
  píxeles nuevos. El harness la lee.
- API pública: `reveal_at(xz)` (existe para un futuro power-up de «leer el
  mapa»), `is_explored(xz)`, `explored_fraction()`, `pixels()`,
  `half_extent()`.

### Marcadores de mapa

Un nodo aparece en el mapa **poniendo `marker_kind`** y nada más: `Interactable`
se une solo al grupo `map_markers` cuando ese export no está vacío, y expone
`map_marker_kind()`. `Player` y `BossBase` hacen lo mismo por su cuenta.

- La tabla es `MapDraw.MARKER_STYLES`: color, forma (`dot` / `square` /
  `triangle` / `diamond`), tamaño, `always_visible` y, opcionales, `pin` (el
  minimapa lo ancla a su orilla) y `order` (los más altos se dibujan encima).
  **Un kind que no está en la tabla no se dibuja.**
- Solo los raiders y la **salida** son `always_visible`; todo lo demás hay que
  **encontrarlo** (la niebla filtra en `collect_markers`).
- **Los enemigos normales no se dibujan nunca.** Un minimapa con cuarenta
  grunts es ruido, y la horda es justo lo que el jugador ya está mirando. Solo
  los jefes.
- Un altar gastado o un cofre abierto **desaparecen** por el `available` que
  esos nodos ya tenían: no se añadió estado nuevo.
- `secret_trigger.gd` deja `marker_kind` **vacío a propósito** y lo dice en un
  comentario: los secretos siguen siendo secretos.
- Un kind nuevo necesita su fila en `MARKER_STYLES` y otra en `MARKER_LABELS`
  para la leyenda (el lint `marker_labels` lo exige), salvo que sea una
  variante nombrada en `MapDraw.LEGEND_VARIANTS`. El nodo solo pone su
  `marker_kind` (en el script o en su escena).
- Un nodo puede además implementar `map_marker_color()` para pintarse con su
  propio color (rareza de cofre, por ejemplo) sin tocar la tabla.

### Los dos widgets

- **`Minimap`** (`scenes/ui/maps/Minimap.tscn`): un disco con el aspecto de un
  sticker del menú principal (contorno de tinta grueso, aro de papel y sombra
  dura), **centrado en su jugador**. Muestra `view_radius` 55 m
  alrededor del raider y no la arena entera: los 240 m en 150 px dejan cada
  marcador de dos píxeles, y para eso está el mapa de Tab.
  - **Gira con la cámara** (`rotate_with_view`): lo que el jugador tiene
    delante queda arriba, y una chapa «N» en la orilla dice dónde quedó el
    norte. El giro es el de la **cámara** (`Player.view_camera()`), no el del
    cuerpo: en órbita libre no coinciden. Con el export apagado el norte queda
    arriba y solo gira la flecha.
  - Sigue a su jugador **cada cuadro** (`_process`), no en el refresco del
    mapa: a diez pasos por segundo el giro se vería a saltos.
  - **Lo que queda fuera de la vista y vale la pena perseguir se ancla a la
    orilla**: los tipos con `pin` en `MARKER_STYLES` (jugadores, jefe y
    salida). El resto se ve en el mapa de Tab.
  - La flecha propia va al centro, más grande y encima de todo
    (`MapView.own_arrow_scale`).
  - El zoom, la escala de los marcadores y los colores del suelo son exports
    del nodo `View` dentro de `Minimap.tscn`; el grosor total del aro es el
    margen de ese nodo, y `outline_width` / `inner_outline_width` de la raíz
    dicen cuánto de él es tinta.
  - Con el mapa de Tab de su jugador abierto, el minimapa se transparenta
    (`modulate`, no `visible`): quedaría justo bajo los paneles.
  - **Dónde va, exactamente.** El rectángulo del minimapa en las celdas que
    tocan el borde superior de la ventana es el nodo
    `HUD.tscn > ViewWidgets > MinimapSlot`: se mueve y se redimensiona en el
    editor. Las celdas de abajo (co-op) usan el margen superior
    `lower_cell_top_margin`, y en co-op todos miden `coop_size_scale` (0.8)
    de ese tamaño; los dos son exports de `ViewWidgets`.
- **`MapOverlay`** (`scenes/ui/maps/MapOverlay.tscn`): en su propia
  `CanvasLayer` de capa **8** (`UiLayers.MAP_OVERLAY` en `scripts/ui/ui_layers.gd`; bajo
  `UpgradeCardUI` 10 — una carta abierta tiene que verse por encima),
  `PROCESS_MODE_ALWAYS`, grupo `map_overlay`.
  - **Usa el diseño de la primera pantalla del menú** (`MainMenu.tscn`), y solo
    ese: el velo es el mismo oscurecido petróleo con viñeta
    (`assets/ui/menu_backdrop.gdshader`, en un material propio con `reveal` en
    1: el mundo sigue vivo detrás); la cabecera es un `TitleLabel` amarillo con
    contorno de tinta; «Explorado N%» es un `BadgeLabel`; y cada panel es una
    tarjeta como `MenuTile`.
  - A la izquierda, la columna del mapa: cabecera «Etapa N · Vuelta M —
    MM:SS», el mapa de toda la arena con el norte arriba dentro de un marco de
    papel con contorno de tinta y sombra dura (`MapFrame`), con la chapa
    «Explorado N%» en su esquina como el dato vivo de una tarjeta del menú, y
    la leyenda.
  - A la derecha, los paneles. Cada uno es una instancia de
    `scenes/ui/maps/MapSection.tscn` (`map_section.gd`): un marco de **color
    plano con contorno de tinta grueso y sombra dura, apenas girado**, con el
    título y el contenido en tinta. Como en `MenuTile`, solo gira el nodo
    `Frame`, que cuelga de un `Control` que no es contenedor (un contenedor
    endereza a sus hijos en cada acomodo); el texto queda recto. Cada
    instancia pone su `title`, su `tile_color` y su `tilt_degrees`, y su
    contenido se agrega en `MapOverlay.tscn` bajo `Content/Box` («Hijos
    editables»). Al abrir el mapa las tarjetas saltan una tras otra
    (`MapSection.pop`).
  - **Estadísticas** (`map_stats.gd`, tarjeta amarilla): una celda por fila de
    `STAT_ROWS` (al principio de `map_overlay.gd`, que dice qué filas salen y
    en qué orden). Un valor que subió o bajó va dentro de una **chapa oscura**
    (verde o rojo), como el dato vivo de las tarjetas del menú; uno en cero
    queda apagado. Dos claves opcionales por fila: `short`, el nombre para las
    celdas chicas («Vel. de ataque»), y `base_property`, la propiedad de
    `PlayerStats` con el valor de partida (el daño crítico parte en +100% y
    hasta que no sube se ve apagado); el lint `stat_rows` revisa las dos
    propiedades. `cooldown_multiplier` se muestra como **velocidad de ataque
    en positivo** (regla 7 del glosario). Las columnas salen del ancho
    disponible.
  - **Jugadores** (`map_players.gd`, tarjeta de papel, solo en co-op): chapa
    del color de su flecha, personaje, barra de vida (con la rampa de color
    del HUD, pedida por el grupo `hud`) y puntos; los caídos quedan en la
    lista, marcados.
  - **Power-ups** (roja) y **Objetos** (celeste), con `map_chips.gd`: fichas
    `MapChip.tscn`, la misma casilla de color del HUD (`LoadoutTile`) en chico
    más el nombre completo y su etiqueta. Las entradas de armas, tomos y
    objetos las arman **las franjas del HUD**
    (`LoadoutStrip.gather_build(body)` / `gather_bag(body)`), así que glifos y
    colores son los mismos y el mapa sirve para aprender qué es cada casilla.
    Las fichas se rehacen solo cuando cambia cuáles son (biblioteca e id); si
    son las mismas, cada `MapChip` se pone al día en su lugar
    (`update_entry`): la etiqueta o, si cambió, nombre, glifo y color (un
    arma que evoluciona conserva su id).
    `map_entries.gd` (`MapEntries`, estático) junta esas entradas y las de los
    power-ups.
  - **Leyenda** (`map_legend.gd`): una fila por tipo de marcador **que está a
    la vista ahora**, con su forma y su color reales.
  - Al pie de los paneles, la indicación del botón que cierra el mapa
    (`InputHints`, con la acción `map_overlay` de ese jugador), como las del
    pie del menú.
- **Se adapta a la celda** (`MapSection.Density`). Parte en `ROOMY` y baja un
  escalón cada vez que los paneles no caben en su columna: `COMPACT` achica
  la letra, afina y endereza las tarjetas, junta las fichas
  (`compact_h_separation` de `map_chips.gd`), oculta las estadísticas en
  cero, los nombres de las fichas y la indicación de cierre;
  `TIGHT` además quita los títulos, aprieta los
  márgenes y junta las tarjetas (`tight_panel_gap`). El lado del mapa es lo
  que deja el alto de la celda, sin pasar de `map_share` del ancho ni dejar
  la columna de paneles más angosta que `min_side_width` (más angosta,
  estadísticas y jugadores pasan a una sola columna), y en una celda ancha y
  baja (la de dos jugadores) la leyenda baja al pie de los paneles. **Nada se
  sale de la celda**: los paneles van dentro de un `ScrollContainer` sin
  barras (`Side`, `map_side_scroll.gd`) que recorta, y la raíz tiene
  `clip_contents`. Con el equipo lleno (armas y tomos al tope, los
  16 objetos y hasta 4 power-ups) hoy cabe todo en las tres formas de celda
  (1280×720 en solitario, 1280×360 con dos jugadores y 640×360 con tres o
  cuatro). Si en `TIGHT` todavía no cabe (más filas de estadísticas o muchos
  power-ups a la vez), la columna se desliza sola: quieta arriba
  `scroll_pause` segundos, baja a `scroll_speed` px/s hasta el fondo, espera
  y vuelve, así lo de abajo también se lee sin mouse ni foco.
- **No pausa la partida.** Es un mapa, no un menú: el mundo sigue vivo detrás,
  y por eso el overlay tampoco entra en `ui_blocking`. Se oculta solo si la
  partida no está activa, si el árbol está pausado o si el slot no tiene raider.
- **Todo Control de ambos widgets es `FOCUS_NONE` y `MOUSE_FILTER_IGNORE`**:
  **Tab es `ui_focus_next` de Godot**, así que un solo Control enfocable
  dentro del overlay se come la tecla y el mapa deja de cerrarse. Las filas
  que se arman en código pasan por `_own()`; los nodos de las escenas tienen
  foco None por defecto y `mouse_filter = 2`. **Un nodo nuevo en esas escenas
  tiene que quedar con foco None.**
- Los construye `ViewWidgets` (`scripts/ui/game/hud/view_widgets.gd`, nodo
  `HUD.tscn > ViewWidgets`): `build(player_count)` crea el `MapDraw` y un par
  de widgets por jugador, y `_anchor_to_cell` ancla el overlay usando
  **`SplitScreenView.cell_rect(i, n)`** (con un caso `1:` explícito que
  devuelve el rect entero). Sus exports `build_strip` y `bag_strip` apuntan a
  las franjas del HUD que arman las fichas (`LoadoutDock/BuildStrip` y
  `LoadoutDock/BagStrip`): si las mueves, vuelve a elegirlas en el Inspector.

### Entrada

`map_overlay` es una acción nueva de `project.godot` (Tab por keycode físico,
botón **BACK** en control) y está en `Coop.BASE_ACTIONS`, así que cada slot
tiene su `p0_map_overlay`, `p1_map_overlay`… ligado solo a su dispositivo: en
co-op cada jugador abre **su** mapa.

## Power-ups

Hay **power-ups temporales**: efectos ruidosos y
breves (20 s; la estrella 15) que caen de las bajas, salen del manantial y
los vende un vendedor. No son tomos ni objetos: no se acumulan, no se
eligen en una carta y **se sienten sin leer un número**.

### Las cuatro piezas

| Pieza            | Qué es                                                | Dónde                                                                                                                                                                                                                                             |
| ---------------- | ----------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `PowerUpCatalog` | las 10 filas                                          | `scripts/systems/catalogs/powerup_catalog.gd`                                                                                                                                                                                                     |
| `PowerUps`       | componente por raider: qué está activo y cuánto queda | `scripts/systems/power_ups.gd`, hijo de `Player.tscn`, `PowerUps.find_in(body)`                                                                                                                                                                   |
| `PowerUpPickup`  | la gema en el suelo                                   | `scripts/systems/pickups/powerup_pickup.gd` + `scenes/systems/PowerUpPickup.tscn`, grupo `powerup_pickups`. La gema, el glifo, la luz y la forma son nodos de la escena; el script solo los tiñe con el color de la fila                          |
| `EnemySpawner`   | la tirada del drop, el congelado y la puerta de spawn | `roll_powerup_drop` / `spawn_powerup_pickup` (fachadas sobre `scripts/systems/spawner/powerup_drops.gd`, `PowerUpDrops`) y `freeze_enemies(duration, announce := false)` (fachada sobre `scripts/systems/spawner/enemy_freeze.gd`, `EnemyFreeze`) |

### Añadir un power-up

**Una fila.** Si el efecto es estadístico (`effects: [{stat, amount}]`) no
hay que escribir **nada** de código: el canal de boons temporales ya
existe. Si es un comportamiento (`kind`) se añade **una** rama en
`PowerUps`. La estrella lleva `kind` sin `effects`, porque **es** todas
las demás a la vez.

La regla de acumulación es una sola: **distintos se apilan, el mismo se
refresca** (y un refresco nunca acorta). Por eso los consumidores de
`kind` se re-sincronizan desde `has(kind)` después de cada cambio en vez de
apagarse al expirar: con apilado, «se acabó la inmortalidad» y «ya no soy
inmortal» son preguntas distintas — puede seguir corriendo una estrella.

Los boons estadísticos van **etiquetados** (`add_timed_boon(..., tag)` +
`clear_timed_boons(tag)`): sin etiqueta, volver a agarrar
Furia apilaría un segundo +100% y la primera expiración se llevaría la
mitad.

### Las filas de comportamiento

| kind        | Qué hace                                       | Dónde vive el efecto                                                                                                                                |
| ----------- | ---------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `immortal`  | ningún golpe entra                             | `Health.invulnerable` (+ `Health.blocked_hits`, que el soak lee)                                                                                    |
| `reflect`   | el daño recibido vuelve al atacante            | `Health.reflect_fraction` (la fracción es el campo `reflect_fraction` de la fila), evaluado **antes** del rechazo por inmortalidad                  |
| `vampire`   | robo de vida + **HP máx. permanente por baja** | boon de `lifesteal` + `PowerUps.permanent_max_hp` (cuánto por baja: campo `max_hp_per_kill`)                                                        |
| `gold`      | cada baja paga doble                           | `Player.set_points_source(id, mult)` (reenvía al nodo `Wallet`) — un **producto de factores con nombre**; el factor es el campo `points_multiplier` |
| `time_stop` | la horda se congela                            | `EnemySpawner.freeze_enemies(duration, true)`: `PowerUps` pide el anuncio, cuyo texto es `EnemySpawner.time_stop_start_text`                        |
| `star`      | todas las demás, con **su** reloj de 15 s      | `PowerUps.apply` recursivo sobre `star_components()`                                                                                                |

**`permanent_max_hp` es un total guardado**, re-aplicado por
`PlayerStats._apply_powerups()` en cada `recompute()`. Sumarlo a
`bonus_max_hp` lo borraría el siguiente `_reset_derived()`. El componente
pide el recompute con un `call_deferred` coalescido: un arma de área
puede cobrar doce bajas en un frame.

### Tiempo detenido

El spawner es el dueño porque es el único nodo que ya conoce a **todos**:
cuerpos, jefes y los bolts en vuelo.

- Un cuerpo congelado queda en `PROCESS_MODE_DISABLED` con su `velocity`
  **guardada y puesta a cero**. Lo de poner a cero importa dos veces: un
  `CharacterBody3D` deshabilitado conserva la velocidad que tenía (el
  detector de voladores del harness seguiría leyéndolo subiendo) y
  restaurarla al descongelar es lo que evita que un enemigo lanzado
  teletransporte la distancia que «debía».
- **Lo que se genera durante el congelado se congela también**: una horda
  que sigue entrando a través del tiempo detenido no es tiempo detenido.
- **Lo que sale de la pelea durante el congelado sale del congelado**: un
  cuerpo que ya no está en `enemies`, `boss` ni `burrowed` (murió, fingió
  morir como Mythos, cambió de bando) vuelve a `PROCESS_MODE_INHERIT` en el
  siguiente tick, **sin** la capa ni la velocidad de antes: las puso su
  propia lógica. Así la muerte fingida de Mythos corre a tiempo (su canción
  de la segunda fase no se adelanta) y su cuerpo «muerto» no recupera la
  colisión. Si vuelve a la pelea mientras dura el congelado, se congela de
  nuevo.
- **`EnemyBase._on_died` restaura el `process_mode` antes de crear su tween
  de muerte.** Un nodo deshabilitado **sí** recibe llamadas y señales: se
  lo puede matar congelado, y su tween quedaría atado a un nodo que no
  procesa — nunca termina y el cadáver no se libera nunca.
- Los bolts enemigos (grupo `enemy_projectiles`, al que `EnemyBolt` se une
  en `_ready` **y** en `pool_reset`) llevan un **flag** `frozen`, no un
  `set_physics_process(false)`: `NodePool` fotografía el estado de proceso
  al soltar y lo restaura al adquirir, así que un nodo pooled congelado
  así vuelve inerte para siempre. Un bolt congelado además **no golpea**:
  su `Area3D` sigue vigilando (para eso es un flag y no un apagado), y sin
  esa guarda una bala ya en el aire rompería lo único que el tiempo
  detenido promete.
- Los cuerpos congelados quedan **no sólidos** (`collision_layer` 0,
  restaurada al descongelar). «La horda se congela; tú no» tiene que
  significar libre para **moverse**, y un cuerpo deshabilitado no se puede
  empujar: ochenta de ellos cerrados alrededor del raider serían ochenta
  estatuas soldándolo en el sitio. Las armas buscan por **grupo y
  distancia**, nunca por capa de colisión (`WeaponBase.enemies_in_disc`),
  así que un congelado no sólido sigue siendo perfectamente dañable.

### El drop, la estrella y el manantial

- **Drop por baja**: `EnemyLoot.drop_powerup(cuerpo)` →
  `EnemySpawner.roll_powerup_drop(raider, shiny)`. Base
  `base_powerup_drop_chance` 0.001 × (1 + `powerup_drop_chance`/100 del
  raider más cercano) × 5 si el cuerpo era shiny × `BONK_POWERUP_BOOST`.
  **Aquí se consume la estadística `powerup_chance`** («Fortuna menor» en
  los altares).
- **La estrella nunca cae de una baja.** Su única fuente es la fila
  `star_sighting` del `WorldDirector` (peso 0.15): sale en un punto de
  evento y **ronda** el mapa a 6 m/s rebotando contra lo no caminable y
  contra el borde, con tinte arcoíris y 60 s de vida. Log `Star roam:`.
- **Manantial**: cura completa + **un power-up al azar** (nunca la
  estrella). Ya no tira su propio paquete de boons: con un roster de
  power-ups, un manantial que diera +30% de daño mientras una Furia da
  +100% serían dos sistemas para una idea. **Nunca caduca y solo hay uno
  vivo**: su fila de evento pesa 0 mientras el grupo `springs` no esté
  vacío, igual que el cupo de altares (una fila que dispara y no hace nada
  quema toda la ventana de evento).

### Ciclo de vida y UI

El pickup se parenta con `RunRoot.stage_parent`, está en `powerup_pickups`
(que `_free_stage_props()` limpia y `Stage sweep:` cuenta como
`pickups=`), se une solo a `map_markers` con `map_marker_kind()` →
`&"powerup"` y su propio `map_marker_color()`. Vive 45 s (la estrella 60):
el mapa ya carga decenas de marcadores tarde en una etapa y un pickup
eterno solo engordaría esa pila.

En el HUD, una fila de fichas **sobre la barra de HP** con los segundos
que quedan (jugador 1; en co-op los compañeros llevan un contador `◈N` en
su fila compacta), y el mapa de Tab lista «Power-ups» con sus segundos.

## Clima y eventos

Las lunas, las lluvias y los desastres son **un solo canal**: el
`WeatherDirector` (`scripts/world/run/director/weather_director.gd`, nodo
`RunSystems.tscn > WorldDirector > Weather`, donde se ajustan sus exports).
El `WorldDirector` le pasa el `StageLayout` de la etapa y reenvía a él los
hooks de grupo (`start_sky_event`, `spawn_acid_pool`). En código se llama
**weather**, nunca «event»:
`EVENT_LIBRARY` es la tabla de eventos del mundo guardados y los dos sentidos
chocarían en cada lectura. La palabra que ve el jugador sigue siendo
«evento».

**Hay un canal por grupo** (`_channels`: luna, lluvia, desastre; cada uno `{id, group, time_left}`),
así que «como mucho una luna, una lluvia y un desastre a la vez» es una propiedad de la
estructura de datos y no un acuerdo entre tres temporizadores.

### El catálogo

| id                 | grupo    | duración | sigue a | notas                                                                                    |
| ------------------ | -------- | -------- | ------- | ---------------------------------------------------------------------------------------- |
| `blood_moon`       | moon     | 40 s     | —       | tinte rojo, variante `berserker` del spawner                                             |
| `eclipse`          | moon     | 40 s     | —       | tinte violeta, variante `shade`                                                          |
| `full_moon`        | moon     | 40 s     | —       | +50 % XP, +30 de suerte y ×1,3 (`luck_percent`), lluvia de XP (`XpRain`) de ~2,5 niveles |
| `enemy_rain`       | rain     | 40 s     | —       | 2-5 enemigos cada 1.5 s a 18-32 m (~95)                                                  |
| `radioactive_rain` | rain     | 40 s     | —       | charcos ácidos                                                                           |
| `golden_rain`      | rain     | 40 s     | —       | ×2 puntos y mitad de precio                                                              |
| `enemy_tsunami`    | disaster | 11 s     | —       | una ola, puede repetirse                                                                 |
| `earthquake`       | disaster | 25 s     | —       | sacudida + HUD desplazado                                                                |
| `meteor_shower`    | disaster | 30 s     | —       | aviso en el suelo, la roca cae del cielo (`MeteorFall`) e impacta                        |

Todas las lunas y lluvias duran 40 s. La suerte en porcentaje es el stat
`luck_percent` de `PlayerStats`: suma a `luck_multiplier`, que multiplica
la suerte total después de sumar todas las fuentes.

La tabla es `WEATHER_CATALOG`, en `weather_catalog.gd` (`WeatherCatalog`; su encabezado dice qué campos se editan libremente). Campos
de fila: `id`, `group`, `weight` (dentro de su grupo), `duration`,
`start`/`tick`/`stop` (nombres de método de `WeatherDirector`, `tick` y `stop`
opcionales; el lint `director_methods` comprueba que existan), `follow_up` y
`follow_up_only`.

- **Duración**: `weather_duration_overrides` (export del `WeatherDirector`,
  por id; hay un solo director por partida, así que vale para todas las
  arenas, igual que `event_weight_overrides` del `WorldDirector`) y, **solo
  para lunas y lluvias**, `RunState.sky_duration_multiplier`. Los desastres
  son fijos: un pacto que vende «lunas más largas» no debe vender también una
  lluvia de meteoritos más larga.
- **La tirada del tick de eventos** va del grupo más raro al más común:
  desastre (`disaster_chance` 0.08 + `RunState.disaster_chance_bonus`),
  luego lluvia (`rain_chance` 0.12 + `event_chance_bonus`), luego luna (la
  fórmula de siempre + `event_chance_bonus` + por uso demoníaco). Así un
  desastre no queda aplastado por lluvias y lunas más frecuentes.
- **`sky_event_min_gap` vale para los tres grupos**: la exclusividad es
  «una a la vez», el gap es «no una detrás de otra».
- **Las secuelas** arrancan sin gap y **sin restaurar el cielo primero**:
  restaurar lanzaba un tween de 2 s compitiendo con el de 1.5 s de la
  secuela sobre las mismas propiedades, y ganaba el largo.

### La entrada forzada

**`start_sky_event(kind)` sigue siendo el hook público del grupo** y ahora
FUERZA una fila: para lo que esté corriendo (con su `stop`, nunca a la
brava) y arranca aunque el gap no haya pasado. Es la misma puerta para
varios llamadores: el probe tras cada cambio de etapa (que es lo que mide la
puerta `CIELO_TRAS_AVANCE` de `verificar.sh`), `BONK_WEATHER_NOW` y el
la ruleta y el bloque de la suerte. Un invocador que no hiciera nada por el gap se leería
como roto.

**Las lunas conservan su log literal `Sky event: %s for %.0fs`**, que es lo
que esa puerta cuenta. Las lluvias y los desastres no lo imprimen: no
tiñen nada de lo que esa puerta habla.

### Desmontaje

El `stop` de la fila viva corre desde `WeatherDirector.end_stage()` —que
llaman `WorldDirector.on_stage_ended()` y el `_exit_tree()` del propio
`WeatherDirector`— **antes** de `SkyTint.snap_back()`: una lluvia dorada que
terminara con la etapa dejaría un multiplicador de puntos ×2 en cada raider
y un descuento de 0.5 en `RunState`, y los dos sobreviven a la arena.
`begin_stage()` (desde `on_stage_started(arena)`) arranca con el canal vacío, y `RunState.reset()`
devuelve `price_discount` a 1.0.

### Las lluvias

- **`enemy_rain`**: cada 1.5 s elige 3-6 puntos caminables a 12-25 m de un
  raider al azar, los telegrafía (`Telegraph.spawn_disc`, 1 s) y genera un
  enemigo **a ras de suelo** por `EnemySpawner.spawn_at_points()`. **No
  caen desde altura**: un cuerpo cayendo es un cuerpo con velocidad
  vertical fuera del suelo, que es justo lo que el detector de voladores
  del harness existe para atrapar — y ese detector es deliberadamente
  estrecho y no se ensancha por decorado. La «caída» es el disco más una
  ráfaga descendente.
- **`radioactive_rain`**: cada muerte deja un charco ácido en el cadáver
  (`EnemyLoot.drop_acid_pool` → `WorldDirector.spawn_acid_pool`, que reenvía
  a `WeatherDirector.spawn_acid_pool`), más uno
  extra cada 2 s cerca de un raider. `AcidPool` (`scripts/fx/acid_pool.gd`,
  fila `acid_pool` en `Pools`, grupo `acid_pools`) **tiene su propio tick de
  daño**, a diferencia de `BloodPoolFx`, que es solo cosmético porque
  `blood_vial.gd` lleva sus ticks: aquí no hay arma detrás, y un charco que
  necesitara un ticker externo obligaría al director a llevar una lista —
  y esa lista sería lo que se filtra en un cambio de etapa. **Solo daña
  raiders**: ácido que también derritiera a la horda haría del peor clima
  del juego el mejor sitio donde estar. Tope duro `MAX_LIVE_ACID_POOLS` 24
  y separación de 3 m; lo que pasa de ahí **se salta en silencio** (un
  `WARNING:` haría fallar el soak por funcionar como está diseñado, y subir
  el tope no es un arreglo).
- **`golden_rain`** (solo como secuela): `set_points_source("golden_rain", 2.0)`
  en los grupos `player` **y** `downed_players`, y `RunState.price_discount`
  0.5 leído por `chest_price()`, `roulette_price()` y el precio del
  manantial — y por tanto por el vendedor de objetos, que cotiza su
  mostrador al sortearlo.

### Los desastres

- **`enemy_tsunami`**: una ola literal de enemigos (`TsunamiWave`, en
  `director/weather/`). Anuncia el lado («desde el norte»…), arma un muro de
  `tsunami_base` 55 + 6 × minuto de etapa enemigos en `tsunami_rows` filas a
  40 m y lo lanza hacia el jugador a `tsunami_speed`, girando hasta
  `tsunami_turn_speed` por segundo para perseguirlo. Los cuerpos van
  apagados pegados al terreno y solo su dibujo sube (`EnemyBase.set_visual_lift`)
  para formar la cresta; al jugador que alcanza lo lanza sin dañarlo
  (`PlayerKnockback.launch_from`). 14 m después de arrollarlo (o a los
  `tsunami_max_travel` m) los suelta y despiertan. Puede volver a salir más tarde.
- **`earthquake`**: `Juice.shake` cada 0.5 s, polvo en cada raider cada 3 s
  y **el `offset` del CanvasLayer del HUD** oscilando ±14 px a 20 Hz — una
  sola escritura mueve barras, reloj, tiras de equipamiento y los minimapas
  de cada vista, que es lo que significa «los sprites se mueven». El mapa
  de Tab vive en otra capa y se queda quieto a propósito: un mapa temblando
  sería ilegible. `stop` lo devuelve a cero.
- **`meteor_shower`**: cada 0.8 s marca una zona (disco naranja, 1.2 s) y
  luego impacta: los raiders dentro reciben 40 × (1 + minuto × 0.05) y los
  enemigos **el triple**. Un desastre que solo dañara al equipo sería un
  impuesto, y uno que solo dañara a la horda un regalo; siendo los dos, lo
  que se castiga es quedarse quieto. Tope `MAX_LIVE_TELEGRAPHS` 16.

### La insignia del HUD

Debajo del reloj (`HUD.tscn > TimerLabel > WeatherBadge`,
`scripts/ui/game/hud/weather_badge.gd`): nombre y segundos restantes,
teñida por **grupo** (tres colores leen como tres tipos de problema; nueve
leerían como decoración). Los nombres visibles salen de `display_name` en
`WEATHER_CATALOG` (`scripts/world/run/director/weather_catalog.gd`); los
colores por grupo (`group_colors`) son exports de ese nodo. La lee del
director en vez de que el director la empuje: es una vista, y un push
necesitaría una señal disparada desde tres grupos distintos.

## Poseídos (sin arma que los levante)

> El Báculo de nigromante se quitó del juego. La maquinaria de posesión de abajo sigue en los enemigos (`EnemyBase.make_possessed`, `EnemyPossession`), lista para un arma nueva; hoy nada la activa.

Lo que mata el báculo **se levanta de tu lado**.

- **El cadáver muere entero primero.** `Health.died` es síncrona, así que
  cuando `deal_damage` regresa `EnemyBase._on_died` ya corrió: gema de XP,
  puntos, orbes, tirada de cofre de élite y bestiario, todo pagado. El
  siervo es una **copia nueva** de la misma escena en el sitio del muerto,
  así que la baja es baja **y** siervo, nunca una en lugar de la otra.
- **Un siervo no paga nada al expirar.** Ya pagó una vez como cadáver, y
  un arma capaz de cobrar dos veces por el mismo cuerpo dejaría a las demás
  en ruido estadístico. `_on_died` corta todos los pagos cuando el cuerpo es
  un siervo (tiene `EnemyPossession`, creado por `make_possessed`) y conserva
  solo la muerte visual.
- **Solo pueden ser poseídos los cuerpo a cuerpo.** El contrato es
  `EnemyBase.possessable` y el interruptor real es
  **`_pick_target() -> Node3D`**, que `_physics_process` usa en vez de
  llamar a `Coop.nearest_player` directo: todo lo de abajo (el seek, el
  encaramiento y `_combat_tick`, que daña la `Health` que le den) ya es
  agnóstico del objetivo, así que ese único override cambia el bando.

| Script                                                               | ¿Poseíble? | Por qué                                                                        |
| -------------------------------------------------------------------- | ---------- | ------------------------------------------------------------------------------ |
| `grunt`, `tank`                                                      | **sí**     | su `_combat_tick` daña `Health.find_in(target)`, sea quien sea                 |
| `skirmisher`                                                         | no         | dispara `EnemyBolt`s que solo dañan al grupo `player`                          |
| `sunspitter`                                                         | no         | su rayo se filtra por el mismo grupo                                           |
| `duneburrower`                                                       | no         | guarda y restaura sus propias capas y grupo en cada ciclo de excavación        |
| `boss_base` (y `rotking`, `sarcognath`, `fenwraith`, `blue_lobster`) | no         | los jefes llegan al equipo por `damage_players_in_disc` / `Coop.alive_players` |
| `secret_boss_base` (y `grubthing`, `coffer_mimic`)                   | no         | un minijefe secreto es un jefe, y su muerte desbloquea un raider               |

- **Capas**: el siervo sale del grupo `enemies` (que declara la escena), lo
  que de una sola vez lo esconde de las armas del jugador, del conteo vivo
  del spawner y del tiempo detenido — los tres leen ese grupo. Pasa a
  `collision_layer` 8 con máscara 1 (terreno) **más una excepción explícita
  por raider**: los jugadores comparten la capa 1 con el mundo, así que una
  máscara que lo dejara atravesar raiders lo dejaría atravesar el suelo.
- **Cupo** `max_possessed` 12 por portador (export del Báculo, `necro_staff.gd`); el más viejo expira para hacer
  sitio (un cupo que rechazara al nuevo se sentiría roto justo cuando el
  arma funciona). Expira también si el portador muere y en cada cambio de
  etapa. Logs `Possessed spawned:` / `Possessed expired:`.

## Bloques de la suerte

`scripts/world/interactables/lucky_block.gd` (`LuckyBlock extends Interactable`, escena
`scenes/world/chests/LuckyBlock.tscn`, grupo `lucky_blocks`, `marker_kind`
`&"lucky_block"` guardado en la escena). El bloque, el «?» y la luz son nodos
de la escena; `block_color` tiñe el bloque y la luz, y los premios y textos
son exports (grupos «Premios» y «Textos del pozo»). Parece un cofre y no lo es: **gratis, raro y
siempre paga algo**. No hay precio ni rareza — el objeto entero es la
sorpresa, y por eso todos los premios son buenos y se diferencian en
**tipo**, no en tamaño.

`LUCKY_REWARDS` es una tabla con pesos y una rama cada uno: `enemy_explosion`
(todo lo no-jefe a 12 m muere; los jefes pierden 15% de HP máx.), `gem_rain`
(25 gemas), `points` (+80), `free_chest`, `powerup` (nunca la estrella) y
`well`.

**El pozo** es el único premio que hace una pregunta: ofrece hasta 3 de tus
objetos más «Nada» por `open_choice`, y entregar uno devuelve un objeto de
la rareza siguiente (Legendario se queda en Legendario) o, un 30% de las
veces, un power-up. **Sin objetos paga un power-up y no abre menú**:
`open_choice` retorna sin hacer nada con una lista vacía, y un bloque que se
quedara callado se leería como roto. Log `Lucky block: <premio>`, uno por
apertura, nombrando lo que de verdad se pagó.

## Misiones y meta-progresión

- Qué es: misiones que pagan esquirlas; las esquirlas compran personajes y rangos de reliquia de la Armería. Todo persiste en `user://save.json`.
- Archivos: `scripts/systems/catalogs/quest_catalog.gd` (`QUEST_LIBRARY`, 39 filas), `scripts/systems/autoloads/save_data.gd` (autoload `SaveData`), UI: `scripts/ui/meta/quest_log.gd`, fin de partida: `scripts/systems/run_manager.gd`.
- Fila de misión: `id`, `display_name`, `description` (imperativo, tuteo), `stat` (id de contador — **lista canónica en la cabecera de `save_data.gd`**), `target`, `reward`. Un contador nuevo no necesita registro: `bump` crea la clave.
- **Contrato transaccional**: los sistemas en partida acreditan con `SaveData.bump(id)` / `raise_to(id, valor)`, que caen en un **buffer de partida** (`_run_counters` / `_run_highs`). Solo el fin de partida lo funde en el ledger persistido (`fold_run_results`); `RunState.reset()` lo descarta. Consecuencia observable y deliberada: **abandonar una partida con «Salir al menú» no deja rastro de nada** — ni `bosses_killed`, ni `chests_opened`, ni `used_weapon_<id>` para la Colección —, así que esos contadores no se pueden farmear sin terminar partidas.
  - `stat(id)` lee ledger + buffer (para mostrar progreso); la **evaluación de misiones lee solo el ledger**, así que una misión nunca se marca completa con contadores que un abandono va a revertir.
  - Firma: `fold_run_results(victory, character_ids, visited_map_ids, cleared_map_ids, stages_cleared, laps, level, kills, run_seconds)`. Una partida recorre **varios** mapas, así que `runs_on_<map>` se acredita por cada mapa **visitado** y `victories_<map>` por cada mapa **superado** — así `dunes_run_1`, `fen_win_1` y compañía siguen funcionando sin tocarlas. `victory` significa «superó al menos una etapa». Los `Array[String]` tienen que ir **tipados**: un literal sin tipo lanza `Invalid type in function`.
  - Las misiones de grado conservan sus ids (`tier2_win`, `tier3_win`) pero ahora son de **vueltas** (`laps_completed`), y las de `best_endless_minutes` cuentan el tiempo en **pseudo-infinito**. Las claves que este build ya no conoce (`tier_choice`, `victories_<map>_t<n>`, ids de misiones borradas) simplemente no se leen: un guardado viejo carga limpio y en silencio.
  - **Ids de personaje renombrados**: `SaveData.ID_ALIASES` traduce al cargar los ids viejos (desbloqueos y contadores `runs_as_<id>` / `wins_as_<id>`), imprime `Save migrated: <n> character id(s)` y reescribe el archivo una vez, dejando el anterior como `.bak`.
- Escritura en disco: `save()` escribe en `<save>.tmp` y solo renombra al terminar, dejando el anterior como `.bak`. Una escritura interrumpida no puede truncar el archivo real; `load_from_disk()` cae al respaldo e imprime `Save recovered from backup:`.
- El cobro de misiones es manual en el Registro (`claim_quest`). Los harness pueden re-apuntar `SaveData.save_path` a un archivo temporal **antes** de `load_from_disk()`.

## Evoluciones de armas

- Qué es: cada carta invertida en un arma es un nivel de arma (`WeaponBase.upgrade_level`); cada múltiplo de `EvolutionCatalog.EVOLVE_AT_LEVEL` (**10**) es un **hito**. El primero evoluciona el arma si tiene receta; los siguientes —y también el primero para un arma sin receta— son **ascensos**: un escalón plano sin fila de catálogo (`WeaponBase.ASCEND_MULTS`: daño ×1.15, `cooldown_scale` ×0.9, alcance ×1.1, y +1 proyectil en los tiers pares). Así ningún arma deja de mejorar nunca. No intervienen cofres ni tomos.
- `WeaponBase.ascension_tier` cuenta los hitos pasados (la evolución del nivel 10 es el tier 1). El HUD pinta `N%d` (nivel) por debajo del primer hito y `★%d` (tier) desde ahí.
- Archivos: `scripts/systems/catalogs/evolution_catalog.gd` (`EVOLUTION_LIBRARY`, 15 filas, indexada por `weapon_id`; `try_advance_by_level`), `scripts/weapons/weapon_base.gd` (`upgrade_level`, `ascension_tier`, `evolve()`, `ascend()`, y el aplicador genérico `_apply_stat_tables` que comparten), `scripts/systems/catalogs/upgrade_pool.gd` (`apply` llama a `try_advance_by_level` tras cada carta de arma), `scripts/systems/catalogs/evolution_ceremony.gd` (`EvolutionCeremony.play_evolution` / `play_ascension`: fanfarria, sparkle, shake y banner; sus textos y números son consts al principio del archivo) y el banner del HUD (`announce_major`, que `hud.gd` reenvía a `scripts/ui/game/hud/announce_banner.gd`).
- Ceremonia compartida por ambos hitos (fanfarria, sparkle, shake) + banner propio: «¡%s evolucionó a %s!» y «¡%s asciende!». Logs `Weapon evolved:` y `Weapon ascended: <arma> tier <n>`.
- Evolución nueva: una fila con `weapon_id`/`weapon_node`, `evolved_name`, `mults`/`adds` (aplicados genéricamente sobre cualquier propiedad del arma vía get/set) y `flavor` para la Colección. El banner busca el `display_name` traducido en `WEAPON_LIBRARY`, no capitaliza el id. `EvolutionCatalog.try_advance_by_level` (no la ceremonia) suma `evo_<weapon_id>` + `evolutions_total` e imprime `Weapon evolved:`. El nombre del banner sale de `WeaponCatalog`. **Bug conocido, sin arreglar**: el banner de evolución lee el nombre del arma **después** de `evolve()`, así que dice «¡Mandoble del Caudillo evolucionó a Mandoble del Caudillo!» en vez del nombre base primero (el arreglo, que cambia un texto visible, es leer el nombre antes de `weapon.evolve(row)` en `EvolutionCatalog.try_advance_by_level`).
- Los catálogos tienen funciones `static`; para alcanzar autoloads desde ahí usan **un** helper compartido, `AutoloadLookup.find(nombre)` (`scripts/systems/catalogs/autoload_lookup.gd`), no `Engine.get_main_loop()` repetido.

## Cartas de mejora: multi-stat y topes

- Una entrada del pool puede llevar `effects: [{property, op, amount}, ...]` en vez del trío `property/op/amount`: todos los efectos caen sobre el mismo `target` en una sola carta y la descripción lleva un `%d` por efecto. Las cartas por arma son las filas de `UpgradePool.WEAPON_STAT_CARDS` (daño, velocidad de ataque, alcance, y «Temple» y «Ritmo de batalla» como filas con `effects`): `_entries_for_weapon` copia cada fila con el id y el `target` del arma y añade los `extra_entries` de su fila de `WeaponCatalog`.
- Las descripciones genéricas **no nombran el arma** («Aumenta el daño en un %d%%»): la carta muestra el arma en su propia etiqueta.
- Topes por jugador: `Player.max_weapons` (4) y `Player.max_tomes` (4 tomos **distintos**; al llegar, el pool solo ofrece stacks de los ya poseídos — `PlayerStats.distinct_tome_count()`). **No hay tope de stacks ni de nivel de arma**: un tomo se apila indefinidamente y `Tome.stack_label(n)` construye el numeral romano para cualquier `n`, tanto en el título de la carta como en la esquina del HUD.
- **Un lado por subida de nivel**: cada carta de nivel ofrece _o_ armas (cartas de arma poseída + `new_weapon`) _o_ tomos/stats (entradas de tomo + `GENERIC_POOL`), nunca mezclado. `UpgradePool.roll_side(player)` elige el lado al azar ponderado por cuántas entradas tiene cada uno y jamás devuelve un lado vacío; `build_pool(player, side)` lo materializa y el título de la UI lo nombra («Nivel 7 — elige: Armas»). Los picks de bonificación (`open_bonus_pick`; hoy solo lo llama el Altar de codicia, `greed_shrine.gd`) pasan `side = ""` y siguen mezclando.
- **Curva de XP** (`RunState._xp_required`): lineal más un término cuadrático (`XP_PER_LEVEL_SQUARED`); el nivel 10 cuesta 50 y el 20 cuesta 125.
- Rareza: `Rarity.TIERS[].name` (`scripts/systems/catalogs/rarity.gd`) es un **identificador** (`Common`/`Rare`/`Epic`/`Legendary`) que llavea precios de cofre, el campo `rarity` de `ITEM_LIBRARY` y los pisos `min_rarity`. Para pintarla, `Rarity.display_name(id)` (`UpgradePool.rarity_display` reenvía ahí) — ver Convenciones.
- Curva de suerte: `Rarity._weights(luck)` mueve hacia las rarezas superiores una fracción del peso de Común que crece con la suerte (`LUCK_TILT_PER_POINT`) y se acerca a `MAX_LUCK_TILT` (0.5) sin cortarse en seco, así la suerte sigue sirviendo por encima de 50 (consts al principio de `rarity.gd`).

## Colección, Armería y modos meta

- **Colección**: dos pantallas. El submenú (`scenes/ui/Collection.tscn` + `scripts/ui/meta/collection.gd`) son seis `MenuTile` (Personajes, Enemigos, Mapas, Objetos, Tomos, Armas) con su avance; elegir una escribe `CollectionBrowser.category` y abre `scenes/ui/CollectionBrowser.tscn` (`scripts/ui/meta/collection/collection_browser.gd`), que se ve como el selector de personaje: cuadrícula de cartas a la izquierda y detalle a la derecha. B/Escape: cuadrícula → submenú → menú principal. Piezas (todas en `scripts/ui/meta/collection/` y `scenes/ui/meta/collection/`, propias de la Colección; el selector de Cacería no las usa): `CollectionEntries` (estático: convierte las filas de los catálogos en «entradas» con la misma forma y decide qué está descubierto; aquí vive la tabla `BESTIARY`), `CollectionCard`, `CollectionDetail`, `CollectionArt` (el marco del dibujo: foto, postal, icono, sigla, candado o silueta), `MapPostcard` (postal dibujada con la `palette` del bioma), `CollectionFocus` (vecinos de foco), `EnemyStage` (SubViewport con luces y cámara; del enemigo solo entra su nodo `Visual`, así su IA nunca corre), `EnemyStudio` (una foto por enemigo con `UPDATE_ONCE`, en caché toda la sesión) y `EnemyPortrait` (el retrato giratorio del detalle). Las fotos de raiders las saca `PortraitStudio` y su retrato giratorio es `CharacterPortrait`, los dos del selector, usados tal cual. Nunca hay más de un SubViewport vivo. Descubrimiento (contadores de `SaveData`): raiders `is_unlocked`, enemigos `kills_<script>` (bump en `EnemyBase._on_died`, por nombre de archivo del script — un enemigo nuevo entra al bestiario con su fila en `BESTIARY`, y su escena debe ser `scenes/enemies/<IdEnPascalCase>.tscn` con un nodo `Visual`), mapas `runs_on_<id>`, objetos `item_<id>`, armas `used_weapon_<id>`, evoluciones `evo_<id>`; los tomos no tienen contador y se muestran todos. Recuerda el contrato transaccional: una partida abandonada no registra nada aquí. Objetos y tomos usan `ItemIcons` (`scripts/ui/item_icons.gd`): SVG propio por `kind`, o el icono de su estadística.
- **Armería / reliquias** (`scripts/systems/catalogs/relic_catalog.gd`, `scripts/ui/meta/relic_shop.gd`, `extends MetaScreen`): 6 reliquias de stats permanentes por rangos; `SaveData.relic_ranks` + `purchase_relic()`; `PlayerStats._apply_relics()` las aplica en cada `recompute()` por el mismo canal `_apply_effect` que los tomos. Reliquia nueva = una fila (id de stat de `_apply_effect`).
- **Registro de misiones** (`scripts/ui/meta/quest_log.gd`, `extends MetaScreen`): arma los grupos («Para reclamar», uno por tipo, «Reclamadas») y una tarjeta por misión. La tarjeta es `scenes/ui/meta/QuestCard.tscn` (`scripts/ui/meta/quest_log/quest_card.gd`, `QuestCard`, con `enum State` y la señal `claim_pressed`), dueña de todo su aspecto. El tipo de cada misión (título de grupo e icono) sale de su contador `stat` en `scripts/ui/meta/quest_log/quest_types.gd` (`QuestTypes`): una misión nueva con un contador nuevo cae en «Incursiones» hasta que se agregue a `STATS` o `PREFIXES`.
- **Vendedor de la Armería** (`scenes/ui/meta/Shopkeeper.tscn`, `scripts/ui/meta/relic_shop/shopkeeper.gd`, `Shopkeeper`): el herrero a la izquierda de la lista de `RelicShop.tscn` (`%Shopkeeper`). `relic_shop.gd` solo llama `say(Shopkeeper.Line.X)` (OPEN, BOUGHT, CANT_AFFORD, MAXED, SOLD_OUT); las frases, el globo y el movimiento son del vendedor. No toca la compra: `SaveData.purchase_relic` decide igual que antes.
- **Cacería diaria**: `GameConfig.daily_mode/daily_seed/daily_date`; `RunState.reset()` siembra el RNG global con la semilla y `scatter.gd` la adopta, así cartas/spawns/layout/máscara son deterministas por fecha. Score en `GameConfig.daily_score` (estática); `RunManager` lo registra (`daily_best_<fecha>` vía `raise_to`, `daily_runs`). Log `Daily run scored:`.
- **Partida sin reloj**: `RunManager` no termina la partida por tiempo: sigue hasta que cae toda la party o alguien se extrae. `extract_run()` (grupo `run_manager`, lo llama el botón **Extraerse** del `PauseMenu`) cierra la partida con el fold normal. Todo final con **al menos una etapa superada** cuenta como victoria (`stage_goal` 900 s + jefe de etapa, ver «La puerta de etapa»). `RunEndScreen` titula EXTRACCIÓN LOGRADA / INCURSIÓN ABANDONADA cuando alguien sigue en pie. `survival_text` es el aviso del momento en que se supera una etapa y no lleva marcadores de formato.

## Objetos y puntos de partida

- Qué es: economía por jugador dentro de la partida. Cada muerte paga `EnemyBase.points_value` (shiny x5; jefes: `points_value` = 25 guardado en cada escena de jefe, escalado por `apply_tier`) al raider **más cercano** (`Player.add_points`, señal `points_changed`; el saldo vive en el nodo `Wallet` del Player, `scripts/player/components/player_wallet.gd`, y se reinicia cada partida).
- Archivos: `scripts/systems/catalogs/item_catalog.gd` (`ITEM_LIBRARY`, 16 filas), `scripts/systems/item_bag.gd` (`ItemBag`, nodo del Player junto a `Stats`), `scripts/world/interactables/chest.gd`, `scripts/systems/autoloads/run_state.gd` (`chest_price`, `register_chest_opened`, `CHEST_BASE_PRICES`, `CHEST_PRICE_GROWTH`).
- Objeto nuevo: una fila con `id`, `display_name`, `rarity` **fija en inglés** (un `name` de `Rarity.TIERS`), `glyph` (1-2 letras que se declaran en la fila, únicas entre todos los catálogos: lo revisa `glyphs_unique`; `icon` opcional con ruta a textura), `description`, y opcionalmente `effects` y/o `kind` (`magnet`, `poison_on_hit`, `titan`, `spiders`, `shock_dash`, `saiyan`, `zenkai`, y los de santuario `demonic_boost`, `charge_boost`, `portal_recharge`). **Los números de cada objeto viven en su fila** y llenan la descripción por `text_values` (`RowText`): cambiar el número cambia también el texto. Los ids por `kind` se resuelven con el helper del catálogo, no con literales repetidos.
- `ItemBag.remove_item(item_id) -> bool` devuelve UNA copia (lo usa el pozo del bloque de la suerte) y repite los tres seguimientos de `add_item` en el mismo orden: reescala el titán, pide `recompute` y emite `items_changed`.
- **Tres objetos de comportamiento**, cada uno un `kind` con una rama:
  - **Sangre sayayin** (`saiyan`): cuenta bajas y cada 40 (×0.85 por copia, piso 15) enciende 12 s de aura con boons **etiquetados** (`tag = "saiyan"`, así un re-disparo se reemplaza en vez de apilarse) y una carcasa dorada por `material_overlay` a la manera de `Juice.flash` — **nunca** `SealRig.apply_tint`, que es el color de identidad del personaje. Log `Saiyan aura:`.
  - **Zenkai** (`zenkai`): **se arma** con `Health.damaged` por debajo del 10% (es la única señal que significa «algo me hizo daño»: `take_damage` no emite `hp_changed`) y **dispara** con `hp_changed` por encima del 50%. Ignora las señales levantadas durante un `recompute` — `_push_bonus_max_hp_to_health` escribe `max_hp` y cura desde dentro de ese cuerpo, y sin la guarda `PlayerStats.is_recomputing()` el objeto se dispararía con su propia reconstrucción, para siempre. Los stacks son un canal permanente de todas las estadísticas (+8% cada uno). Log `Zenkai triggered:`.
- Hooks de arma: `WeaponBase.deal_damage` avisa a la bolsa del portador con `on_weapon_hit(body)` y `on_weapon_kill(pos, weapon)`. `Projectile.extra_on_hit` + `tint()` sirven para proyectiles especiales (arañas).
- Cofres — **dos modos**:
  - **Sin rareza a la vista**: todos los cofres son iguales; la rareza del objeto se tira **al abrir** (suerte de quien abre + `luck_bonus`, piso `min_rarity`). **De pago**: `RunState.chest_price()` = `CHEST_BASE_PRICE` × multiplicador global que sube `CHEST_PRICE_GROWTH` por cofre de pago abierto; tinte `paid_tint`.
  - **Gratis** (`free_open`): precio 0, prompt «[E] Abrir cofre — gratis», **no** llama `register_chest_opened()` (un cofre gratis no encarece los de pago) y lleva su propio tinte (`free_tint`) y la luz `GlowLight`. Son gratis todos los cofres soltados por un cuerpo (`EnemyBase.spawn_chest`: shiny y anillo de jefe), el del pacto demoníaco y el del bloque de la suerte (`Chest.spawn_free(tree, en, suerte_extra)`) y una parte de los cofres de inicio (`StageFixtures.free_start_chests_min/max`, convertidos con `Chest.make_free()`).
  - **Todo cofre se hunde y se libera** tras entregar el premio (`Interactable.sink_away()`, con `sink_depth` en `Chest.tscn`), de pago o gratis. `WorldDirector._despawn_chest` y las balizas están protegidas contra una instancia ya liberada. Log `Chest opened:`, con ` (free)` al final cuando fue gratis.
- HUD: insignia de puntos (`%PointsLabel`, abajo a la derecha, sobre la barra de vida) y dos tiras de equipamiento apiladas en `LoadoutDock` (abajo a la izquierda), nodos `BuildStrip` (armas y tomos, la fila de abajo) y `BagStrip` (objetos en casillas chicas, encima; pasado `max_tiles` la última casilla es «+N») de `HUD.tscn`, ambos con `scripts/ui/game/hud/loadout_strip.gd` (sondeo cada `refresh_seconds` 0.5 s): armas con nivel (★ si evolucionada), tomos con numeral de stack, objetos con copias. Cada casilla es una instancia de `scenes/ui/hud/LoadoutTile.tscn`.

## Santuarios, cofres y secretos

- Qué es: interactuables de mundo con prompt flotante y acción `interact`.
- **Cómo se ven.** Cada santuario, el puesto del vendedor y los portales se
  arman en código con `ShrineKit` (`scripts/world/props/kit/shrine_kit.gd`:
  zócalos escalonados, columnas, braseros, piedras con runa, velas,
  cristales, monedas, calaveras, musgo, puntales) sobre `LowPolyMesh`. Lo
  hace un nodo `Look` con su propio script (`scripts/world/interactables/
looks/<santuario>_look.gd`; en los portales, `PortalVisual`), que tiene
  las medidas y los colores como exports: hijo de `Visual` en
  `ChargeShrine`, `CurseShrine`, `EventAltar`, `GreedShrine`,
  `RouletteShrine` y `SpringShrine`, y de la raíz en `Vendor`. Las piezas
  que el script de lógica anima siguen en la escena con su nombre (el
  cristal, el anillo y el disco de progreso del altar de carga, la rueda
  de la ruleta, el agua del manantial, la
  figura, el cartel y la luz del vendedor): el `Look` les cambia la forma
  en su `_ready`, que corre antes del `_ready` del interactuable, y arma lo
  demás un frame después (`call_deferred`), cuando el director ya lo puso
  en su lugar: los círculos de piedras se apoyan cada una en el suelo de su
  punto. El cartel del vendedor es el toldo del puesto (lo tiñe el color de
  su fila de `VENDOR_LIBRARY`). La colisión de cada santuario es su
  `Body` (un cilindro o una caja del tamaño de la base); las piedras de los
  portales chocan (cuerpo `FrameStones`) y, en un portal de pareja, quedan
  más afuera que el punto donde aparece quien llega teletransportado; lo
  demás no tiene colisión. Todo se apaga a gris con `dim_visuals()`.
- Archivos: base `scripts/world/interactables/interactable.gd` (`Interactable extends Area3D`); `chest.gd`, `charge_shrine.gd`, `curse_shrine.gd` (extiende `ChargeShrine`), `greed_shrine.gd`, `spring_shrine.gd`, `roulette_shrine.gd` + `scripts/ui/game/roulette_ui.gd`, `portal_shrine.gd`; secretos: `secret_trigger.gd`, `odd_stump.gd`, `humming_skull.gd`, `scripts/enemies/secret_boss_base.gd`.
- Contrato `Interactable`: sobreescribir `_interact(player)` (y opcionalmente `_on_range_entered()` / `_on_range_exited()`); llamar `consume()` al gastarse (bumpea `meta_stat_id` y apaga el prompt); `dim_visuals()` para el gris de «usado» (`spent_color`); `sink_away(keep_alive)` para hundirse y liberarse (exports `sink_duration`, `sink_depth`, `sink_end_scale`, que cada escena ajusta); `_emit_completed()` da destello + sonido (`complete_sound`).
- **Quién está en el anillo**: `_players_in_range` es la lista real; `player_in_range` es solo «alguno». Un raider **derribado sigue en la lista** (su cuerpo nunca sale del árbol, así que `body_exited` no dispara): para saber quién puede sostener un ritual, usar **`live_players_in_range()`** y `nearest_live_player()`. `best_kind_count_in_range(kind)` da el mejor conteo de copias de un `kind` de objeto entre los presentes.
- **Prompts**: el texto por defecto de cada interactuable es su `prompt_text`, guardado en su escena; el tamaño, el contorno, el color y la altura del aviso flotante son los exports del grupo «Aviso flotante» de `Interactable`. El botón se escribe como el literal `[E]` (`Interactable.INTERACT_TOKEN`), que la etiqueta sustituye por el glifo del control (`[Y]`) según el slot que esté en el anillo. Un prompt nuevo **tiene que** escribir `[E]` literal para que el token funcione.
- **Audio en loop**: `_hold_loop(id)` / `_drop_loop()` sobre `Sfx.acquire_loop`/`release_loop`, con refcount y una liberación extra desde `_exit_tree`, así un abandono a mitad de canalización no deja la voz sonando.
- **Altares**: _Carga_ se carga solo mientras un jugador está en el anillo. **No hay sobresaltos de spawn, ni caducidad, ni renuncia**: salir del anillo solo **pausa** la carga y volver a entrar la reanuda; un altar que nadie toca espera para siempre. **Todos** los altares se hunden tras pagar (`spent_lifetime`), de escena o del director. El anillo es grande (zona 9.3 en `ChargeShrine.tscn`, 7.8 en `CurseShrine.tscn`) y se **marca al acercarse**: dentro de `approach_band_scale` (2×) radios —medidos sobre la forma de la zona, `_measure_zone_radius()`— el anillo y el disco brillan y laten, con materiales **por instancia** (`_own_material` duplica el material de la escena y lo tiñe con `accent_color`, porque un `[sub_resource]` es un objeto compartido). El disco de progreso es el nodo `Visual/ProgressDisc` de cada escena. El color de cada altar es su export `accent_color` (azul el de carga, rojo el demoníaco, guardado en `CurseShrine.tscn`). Todo `ChargeShrine` se une al grupo `altars`. Las cartas del altar de carga muestran la **rareza** de su cantidad: la rareza se sortea con `Rarity.roll` y la suerte de quien recibe la elección (la misma curva que cartas y cofres), y la cantidad es el valor de esa rareza en la lista `values` del don (una por rareza, en el orden de `Rarity.TIERS`), y la opción lleva `color` y `ribbon` de esa rareza (`UpgradeCard.show_choice` usa `ribbon` en vez del `choice_tag` si viene).
  - Al completar, el altar **no reparte un boon al azar**: abre un menú de 3 opciones distintas de `ALTAR_BOONS` en el propio `UpgradeCardUI` (`open_choice`, ver UI) con el raider que sostuvo el anillo como destinatario explícito. Lo elegido llega a **toda la party** — `player` **y** `downed_players` — vía `ChargeShrine.grant_boon` → `PlayerStats.add_altar_boon`, escalado por `_effective_boon_scale()` y las Llaves maestras. Log `Altar charged:` (lo cuenta `verificar.sh`).
  - _Demoníaco_ hereda el ritual y sustituye las opciones por **pactos**: cada carta junta una stat al azar de `ChargeShrine.ALTAR_BOONS` (sin repetir en el altar) al **máximo** de su lista × `max_multiplier` (1.0), con un **costo** al azar de `CurseShrine.COST_LIBRARY` cuya cantidad se sortea entre `min` y `max` (dificultad, duración de lunas y lluvias, peso de los climas `bad` con `RunState.bad_weather_bonus`, velocidad de enemigos con `RunState.enemy_speed_multiplier`, o perder un % de puntos). Todo uso suma además `difficulty_per_use`. Una rama por `kind` de costo en `_pay_cost`. Mantiene `demonic_uses += 1`, el escalado por Sangre de demonio (`_blood_scale()`) y los logs `Demonic altar used:` y `Demonic pact:`.
  - `WorldDirector` ya no da vida a los altares: los siembra por el tick de eventos con **cadencia creciente** (el hueco entre eventos se comprime con el minuto hacia `event_gap_floor` ≈ 20 s, y el peso de las filas marcadas `altar` sube con `altar_weight_per_minute`) y un **cupo de altares sin gastar** que crece con el minuto (`altar_cap_base + minuto / altar_cap_minutes`); al tope, el peso del altar cae a 0 y la tirada elige otro evento. La baliza de un altar vive hasta que el altar se gasta (`TimedBeacon` con `INF` + `poi_worth_showing()`). Log `Altar placed: <kind>`. _Codicia_: apuesta de HP (log `Greed shrine:`). _Manantial_: precio fijo en puntos, `heal_full` + **un power-up al azar** vía `PowerUps.apply(PowerUpCatalog.roll_id(true))` — nunca la estrella; dura el `duration` de su fila en `POWERUP_LIBRARY`, como cualquier power-up. _Ruleta_: `RouletteShrine.price` es la **base**; cada giro **duplica** el precio para el resto de la partida y para toda la party (`RunState.roulette_price_multiplier` / `roulette_price()` / `register_roulette_spin()`, reiniciado en `reset()` junto a los precios de cofre). El prompt y el botón releen `current_price()`. `RouletteShrine.OUTCOMES` (clasificador puro `outcome_for(roll)`), `apply_outcome(id, player)`; la UI (`RouletteUi`, `scripts/ui/game/roulette_ui.gd`, escena `scenes/ui/modal/RoulettePanel.tscn`, que hereda de `ModalPanel.tscn`; grupos `ui_blocking` + `blocking_ui_closable`) se instancia **bajo la raíz de la arena** (`RunRoot.stage_parent`), nunca bajo root ni bajo `current_scene`, pausa el árbol y se resuelve sola en headless. _Portal_: `StageFixtures._spawn_portals` crea `portal_count` portales emparejados (el color de cada par sale de `PortalShrine.pair_colors`; el aspecto es `PortalVisual.tscn`); E teletransporta al gemelo y ambos recargan `cooldown / (1 + 0.25 × cosmic_worm)`.
- WorldDirector: los eventos temporizados salen de un **catálogo de filas** (`EVENT_LIBRARY`: hoy solo jauría shiny y estrella, guardadas con peso 0), y cada fila lleva su `scene` y/o `method`, su `announce`, su baliza (`beacon_color`, `beacon_time`) y su cupo (`cap_group` + `cap`). `event_weight_overrides` cambia pesos por id para toda la partida (hay un solo director). Las balizas son `scenes/world/director/Beacon.tscn` y viven en una lista tipada con clase interna. Logs: `Altar charged:`, `Altar left:`, `Altar placed:`, `Demonic altar used:`, `Demonic pact:`, `Roulette spun:`, `Portal used:`, `Portals placed:`, `Spring used:`, `Boss lucky blocks dropped:`.
- Presión vía `call_group("enemy_spawner", "spawn_pressure_burst", centro, n)`; buff temporal de enemigos vía `apply_temp_enemy_buff(mult, s)`.
- Secreto nuevo: `extends SecretTrigger`, define la condición (Tocón raro: 3 interacciones; Cráneo zumbante: canal quieto de 4 s) y llama `_awaken()` — gasta, anuncia por `boss_ui` y spawnea `miniboss_scene` en `miniboss_spawn_point()` (raíz `extends SecretBossBase` con `secret_boss_id` exportado: su muerte bumpea `slain_<id>` y desbloquea el personaje cuya fila tenga ese `unlock_boss`). Logs `Secret miniboss awakened:` / `Secret boss slain:`.

## UI

- Capas (CanvasLayer): SplitScreen (capa por defecto) → viñeta de Juice 4 → HUD 5 → tarjetas de aviso 6 (`StickerNotice`: el presagio y el portal de la arena de un jefe) → MapOverlay 8 → carteles de las cinemáticas de jefe 9 (`MythosCinematic`, `LobsterEntrance`) → UpgradeCardUI 10 → paneles modales (vendedor, ruleta) 15 → RunEndScreen 20 → PauseMenu 30 → ScreenFade 100. Las capas de escena guardan su número en la raíz de su `.tscn`; `UiLayers` (`scripts/ui/ui_layers.gd`) solo tiene las que se crean en código (4, 8 y 100). Las rutas de las escenas entre las que navega la UI están en `ScenePaths` (`scripts/ui/scene_paths.gd`). Archivos en `scripts/ui/` + `scenes/ui/`; los componentes de una pantalla viven junto a su dueña (`scripts/ui/game/hud/`, `scripts/ui/game/modal/`, `scripts/ui/game/upgrade_card_ui/`, `scripts/ui/meta/character_select/`, con sus escenas en `scenes/ui/hud/`, `scenes/ui/modal/`, `scenes/ui/upgrade_card_ui/`, `scenes/ui/meta/character_select/`).
- **`UiTheme`** (`scripts/ui/ui_theme.gd`, todo `static`) es el sistema de diseño: la paleta compartida (`ACCENT`, `ACCENT_AMBER`, `TEXT_BRIGHT`…), radios, `style_card()` (un único constructor de tarjeta de 4 estados), `style_button`, `style_badge`, `style_bar`, `style_toggle`, `attach_motion`, `pop`, `reject()` (la sacudida de «no alcanza»), `spaced_font(spacing)` (con caché por spacing) y los textos compartidos: `LEVEL_ABBREV` («Nv %d»), `WEAPON_LEVEL_ABBREV` («N%d»), `SHARDS_BALANCE`, `POINTS_AMOUNT`, `POINTS_BALANCE`… **No inventes styleboxes nuevas en una pantalla**: si falta un estilo, se añade aquí. Los títulos de los menús se estilan **en sus escenas** (fuente, color, contorno), y los cuatro fondos de menú comparten `assets/ui/menu_backdrop.tres`.
- **Estilo «cómic de kiosko» y Theme global.** La paleta (tinta, papel, amarillo, rojo naranja, menta, petróleo), las dos fuentes (`assets/ui/fonts/`: Lilita One para títulos y botones, Nunito para texto; ambas OFL, con su licencia al lado) y todas las medidas viven en `UiTheme`. De ahí sale `assets/ui/theme/game_theme.tres`, el tema de todo el proyecto (`gui/theme/custom` en `project.godot`): lo escribe `scripts/tools/build_ui_theme.gd` (`godot --headless --path . -s res://scripts/tools/build_ui_theme.gd`), que hay que volver a correr tras cambiar un color, una fuente o una medida en `ui_theme.gd`. Un nodo nuevo nace con el estilo sin código; para un título, un botón principal o una tarjeta se elige una Type Variation (`TitleLabel`, `HeadingLabel`, `DimLabel`, `BadgeLabel`, `PrimaryButton`, `DangerButton`, `CardPanel`). Reglas del estilo: contorno de tinta, sombra dura desplazada (`add_hard_shadow`), colores planos, y el foco del control es SIEMPRE el anillo amarillo (`focus_ring`), que un `Button` dibuja encima de su estado normal. Las fuentes se cargan con `load()` al primer uso y no con `preload`: en un clon recién bajado los scripts se compilan antes de que Godot importe los `.ttf`.
- **Menús y su fondo.** La escena de entrada es `scenes/ui/MainMenu.tscn` (`scripts/ui/menu/main_menu.gd`): cuatro `MenuTile.tscn` (Cacería → selector de personaje, Misiones, Colección, Armería) más Ajustes y Salir. Cada tarjeta lleva un dibujo (`art_texture`): Misiones, Colección y Armería usan un SVG propio de `assets/ui/icons/`, y Cacería la foto del raider de `GameConfig.selected_character_id` que saca `PortraitStudio` (el inicial si su modelo no existe); `assets/ui/sticker_art.gdshader` les dibuja el contorno de tinta y la sombra dura. En `MenuTile` el texto y el dibujo son hijos del marco (`Frame/Content`), así que giran, crecen y se hunden con él en un solo Tween; `Content` usa Texture Filter Linear para que las letras giradas no se vean dentadas. Las pantallas meta y el selector vuelven a ella con su botón Volver o con `ui_cancel`. Toda pantalla de menú está en el grupo `menu_screen` y entra y sale con `MenuNav` (`scripts/ui/menu/menu_nav.gd`: `go(contenido, ruta, dirección)` / `arrive(contenido)`), que desliza el contenido en vez de fundir a negro porque el fondo sigue vivo: el autoload **`MenuBackdrop`** (`scripts/ui/menu/menu_backdrop.gd`) instancia la arena del Bosque Hueco sin spawner, interactuables, viento ni muros, la mira con una cámara que solo gira, y la mantiene mientras la escena actual sea un menú. Cada pantalla le pone encima su nodo `Background` con `assets/ui/menu_backdrop.tres` (oscurecido con viñeta; opaco en color petróleo cuando no hay mapa). **El selector llama a `MenuBackdrop.release()` dentro del corte de `ScreenFade` antes de cargar `Run.tscn`**: la partida busca su arena y su terreno por grupo y no debe encontrar los del menú. En headless el mapa nunca se arma. Mover un `Control` anclado antes de su primer layout se hace con `MenuNav.shift` (desplaza sus offsets); asignarle `position` ahí rompe sus anclas.
- **Caras de las cartas.** `PortraitStudio.tscn` (`portrait_studio.gd`, hijo de `CharacterSelect.tscn`) arma cada cuerpo en un SubViewport que solo dibuja cuando se le pide (`UPDATE_ONCE`), le saca una foto encuadrada en el busto, la recorta a lo dibujado y la guarda en un diccionario estático por id; la carta la muestra con `CharacterCard.set_face`. Sin modelo cargable la carta conserva la inicial. `BodyBounds` (`body_bounds.gd`) mide el cuerpo para el estudio y para `CharacterPortrait`.
- **Iconos de estadística.** `StatIcons` (`scripts/ui/stat_icons.gd`, estático) traduce el nombre de un stat del catálogo (`damage`, `max_hp`…) al SVG de `assets/ui/icons/stats/`; un stat sin icono usa `stat_generic.svg`. `StatIconChip.tscn` (`scripts/ui/meta/stat_icon_chip.gd`) es la ficha que lo dibuja (`show_stat(stat)`); la Armería pone una en cada fila con el `stat` de la reliquia. Un stat nuevo: su SVG en la carpeta y una fila en `ICON_FILES`.
- **`CardFactory`** arma las cartas de oferta del vendedor; **`MetaScreen`** es el chasis de Registro y Armería. Los encabezados de sección de Ajustes son nodos de `SettingsPanel.tscn`.
- **Selector de personaje** (`scenes/ui/CharacterSelect.tscn`): barra de arriba (Volver, Ajustes, título, esquirlas), plantel a la izquierda (lobby co-op y cuadrícula de cartas compactas), detalle a la derecha con el botón Iniciar, y pie con las indicaciones del control, la Cacería diaria y la versión. Piezas: `scripts/ui/meta/character_select.gd` (el cableado, la selección, el flujo de desbloqueo y qué raider muestra el detalle: la carta con foco o mouse, si no la que pide confirmar, si no el elegido), `CharacterCard.tscn` (`scripts/ui/meta/character_select/character_card.gd`, las caras de cada carta, su anillo de foco y su entrada; señales `unlock_confirmed`, `highlighted`, `unhighlighted`), `CharacterDetail.tscn` (`character_detail.gd`: nombre, arma, pasiva, descripción y precio del raider mirado), `CharacterPortrait.tscn` (`character_portrait.gd`: el único SubViewport, con el cuerpo 3D girando; lo arma un `SealRig` y carga los modelos en un hilo; sin modelo cargable muestra la inicial), `CoopLobby.tscn` (`coop_lobby.gd`: tamaño de la party y slots J1-J4; señales `party_changed` y `slots_rebuilt`), `SelectFocus` (`select_focus.gd`, `RefCounted` estático: los vecinos de foco para el control) y `DailyHunt` (`daily_hunt.gd`, `RefCounted`: semilla del día y arranque de la Cacería diaria). El botón Cacería diaria es un nodo de `CharacterSelect.tscn`; Misiones, Colección y Armería se abren desde el menú principal.
- **`ScreenFade`** (autoload): `transition(callable)` funde a negro, ejecuta el callable (el `change_scene`/`reload` y su limpieza) y funde de vuelta; mientras está ocupado **descarta** peticiones repetidas y devuelve `false`, así que la limpieza irreversible va **dentro** del callable, nunca antes. `leave_run(ruta)` es el **único dueño del ritual de fin de partida**: guarda ajustes, para los loops de audio, deja el árbol **pausado durante el swap** (dos frames), llama `RunState.reset()` y cambia de escena. Cualquier botón que saque de una partida debe usarlo.

### Iconos

Cada casilla de la tira de equipamiento (`scenes/ui/hud/LoadoutTile.tscn`, `scripts/ui/game/hud/loadout_tile.gd`) resuelve su arte en este orden:

1. `icon` explícito en la fila de catálogo (`WEAPON_LIBRARY`, `TOME_LIBRARY`, `ITEM_LIBRARY`), si el recurso existe.
2. **Convención por id**: `res://assets/icons/<biblioteca>/<id>.png`, con `biblioteca` ∈ `weapons`, `tomes`, `items` (más adelante `pets`, `powerups`) e `id` = el `id` de la fila de catálogo. **Para poner arte real solo hay que soltar los PNG con ese nombre**: no hay que tocar código ni catálogos.
3. En tomos y objetos, el icono de su estadística o de su `kind` (`ItemIcons` / `StatIcons`, los mismos SVG de la Colección), sacado de la fila de catálogo que la tira pasa en `row`. Una fila sin icono propio no usa el genérico: cae al paso 4.
4. La sigla de dos letras sobre el color de la casilla (o sobre `res://assets/icons/placeholder.png` con `show_placeholder_art`). Las armas llegan aquí mientras no tengan PNG.

La existencia se comprueba con `ResourceLoader.exists(path, "Texture2D")`, **no** con `FileAccess.file_exists`: en una build exportada el PNG viaja empaquetado como `.ctex` y el chequeo de archivo daría falso. El único PNG del repo es el placeholder, generado por `scripts/tools/generate_placeholder_icon.gd` (`godot --headless -s ...`, sin autoloads, hermano de `generate_sfx.gd`) y commiteado junto a su `.import`.

- HUD (`scenes/ui/HUD.tscn`, raíz `scripts/ui/game/hud.gd`): grupos `hud` y `boss_ui`. `hud.gd` se queda con las barras de HP y XP, el nivel, el cronómetro (se repinta solo cuando cambia el segundo), las bajas, los puntos y la etapa, todos con sus colores, formatos y tiempos como exports agrupados («Vida», «Experiencia», «Textos», «Animación»…). Al principio del archivo está la API por grupo (`announce`, `announce_major`, `show_loot`, `track_boss`, `track_objective`, `show_stage_tag`, `on_stage_started`, `set_quake_offset`), que reenvía a los componentes. Cada componente es un nodo de `HUD.tscn` con su script en `scripts/ui/game/hud/`, dueño de su propio look:
  - `StreakLabel` → `streak_popup.gd` (`StreakPopup`): las rachas de bajas, sus palabras, colores y umbrales.
  - `AnnounceLabel` → `announce_banner.gd` (`AnnounceBanner`): los avisos y los banners mayores (`announce_major`: evoluciones, etapa superada).
  - `BossBar` → `boss_bar.gd` (`BossBar`), con su `BossNameLabel`.
  - `BuildStrip` y `BagStrip` → `loadout_strip.gd` (`LoadoutStrip`, export `contents`), apiladas en `LoadoutDock` abajo a la izquierda: armas y tomos en la fila de abajo, objetos encima; cada casilla es `scenes/ui/hud/LoadoutTile.tscn`. Si el equipo no cambió de forma, las casillas se actualizan en su lugar y la que subió recibe un golpe de escala.
  - `RunInfo/DifficultyChip` → `difficulty_chip.gd` (`DifficultyChip`, escena `scenes/ui/hud/DifficultyChip.tscn`): la dificultad extra de la partida, junto al reloj y la etapa.
  - `PowerUpRow` → `powerup_row.gd` (`PowerUpRow`): las fichas de power-ups, abajo al centro (bajo la tarjeta de botín).
  - `MatePanel` → `mate_panel.gd` (`MatePanel`): las filas compactas J2-J4 en co-op, cada una `scenes/ui/hud/MateRow.tscn` (`mate_row.gd`). El daño a un compañero **no** dispara viñeta/shake globales, solo el pop de su fila.
  - `LootToast` (instancia de `scenes/ui/hud/LootToast.tscn`, `loot_toast.gd`): el **toast de botín** (`show_loot`).
  - `FpsBadge` → `fps_badge.gd`: el **badge de FPS** opcional (`SaveData.show_fps`, Ajustes → «Mostrar FPS»; se sondea, no se escucha, porque la opción se cambia con el HUD vivo o antes de que exista).
  - `TimerLabel/WeatherBadge` → `weather_badge.gd`: la chapa de clima.
  - `PerfProbe` → `perf_probe.gd`: el overlay de rendimiento, oculto salvo con su export `enabled` o `BONK_PERF=1`.
  - `ViewWidgets` → `view_widgets.gd`: **construye y ancla** el minimapa y el mapa de Tab de cada jugador, y es dueño del `MapDraw` que todos muestran: lo refresca cada `refresh_seconds` y lo reconstruye en `on_stage_started(arena)` — ver «Minimapa y mapa (Tab)».
  - **Las posiciones son de la escena**: para mover algo del HUD se mueve su nodo en `HUD.tscn` (anclas y offsets), no se toca código. Lo que tiene que respetarse al moverlos:
  - **Arriba a la izquierda**: el cronómetro, y **debajo de su caja** —no encima— la chapa de clima, que es hija de `TimerLabel` y cuelga de su borde inferior: si el reloj cambia de alto, la chapa lo sigue sola.
  - **Arriba a la derecha**: las bajas, la insignia de FPS y el minimapa (`ViewWidgets/MinimapSlot`) debajo de las dos.
  - **Abajo**: la barra de HP con su etiqueta, a la derecha del centro (`HpBar`), y la fila de power-ups centrada, a 104 px del borde inferior (`PowerUpRow`).
  - **Abajo a los lados**: las dos tiras de equipamiento (a 36 px del borde inferior), con la insignia de puntos sobre la tira de objetos.
- Flecha de jefe (`boss_arrow.gd`): `bind_view(camera, carrier)` inyecta la cámara y el raider de esa vista. Sin inyección cae al viewport raíz (solo) — ver la convención de cámaras.
- Cartas (`scenes/ui/UpgradeCardUI.tscn`, `upgrade_card_ui.gd`): en `RunState.leveled_up` pausa el árbol y ofrece 3 tiradas de `UpgradePool.roll_offer()` **de un solo lado del pool** (ver «Cartas de mejora»); los picks extra se encolan. Cada carta es una instancia de `scenes/ui/upgrade_card_ui/UpgradeCard.tscn` (`scripts/ui/game/upgrade_card_ui/upgrade_card.gd`, `UpgradeCard`: cómo se ve una carta), los tiempos de animación son exports del nodo `Motion` de `UpgradeCardUI.tscn` (`pick_motion.gd`) y la rotación de a quién le toca en co-op es `PickRecipients` (`pick_recipients.gd`).
- **`open_choice(title, options, recipient, on_pick, tag)`** es la **única** ampliación del contrato: dibuja opciones que el llamador construyó (`{title, description, color, ...payload}`) y le devuelve la elegida por `on_pick`. No tira rareza, no aplica nada, no es un framework de menús. Existe así a propósito: la pausa, la cola, el título con destinatario de co-op, el look de `UiTheme.style_card` y —sobre todo— el harness de soaks (que responde llamando `_on_card_pressed(0)` sobre cualquier nodo visible del grupo `upgrade_ui`) siguen funcionando **porque una elección ES un pick**. Una UI bloqueante nueva sería una forma nueva de encallar una partida.
- **Toast de botín** (`hud.show_loot(title, description, color, player_index)`, grupo `hud`, que reenvía a `LootToast`): tarjeta abajo al centro `hold_time` 3 s, encolada si llegan varias, con etiqueta `J%d` en co-op; su look se edita en `scenes/ui/hud/LootToast.tscn`. La llama **`ItemBag.add_item`**, que es la única puerta por la que entra un objeto (cofres, ruleta, lo que venga): una llamada por fuente habría que escribirla otra vez en cada fuente nueva. El Tomo del Azar también se anuncia ahí: `PlayerStats.add_tome` **devuelve** los boons que acaba de tirar, `UpgradePool.apply` los propaga y `UpgradeCardUI` los pinta con `Tome.boon_text()`. **`open_bonus_pick(title, luck_bonus, min_rarity, recipient)`** lleva destinatario explícito: en co-op, quien la pide (hoy solo el Altar de codicia, `greed_shrine.gd`) tiene que decir a **quién** le toca la carta, no confiar en «el jugador de turno».
- Contrato de pausa (`BlockingUi`, `scripts/ui/game/modal/blocking_ui.gd`): quien posee la pausa se une a `ui_blocking` y expone `is_blocking() -> bool`; antes de abrir encima de la partida se pregunta `BlockingUi.any_open(tree)`. `pause_menu.gd` mantiene además su propio flag `_pause_owned`, así que nunca devuelve una pausa que no tomó ni roba la de las cartas o el fin de partida. Un panel nuevo que se abre desde el mundo extiende `ModalPanel` y hereda todo eso; si acepta cierre por código entra a `blocking_ui_closable`, que llaman el cambio de etapa (`RunRoot._freeze_world`) y el harness.
- Fin de partida: `run_manager.gd` (señal `run_ended`, cableada dentro de `RunSystems.tscn`) → `run_end_screen.gd`, cuya coreografía sale de una tabla `ENDINGS` (título, subtítulo, color por final) en vez de ramas.
- **Longitud del español**: las superficies del HUD y las tarjetas son tolerantes a etiquetas más largas, pero la regla del glosario sigue vigente — una etiqueta española no debe crecer más de ~10% sobre la inglesa en HUD, insignias y botones.

## Escala de la interfaz

**La interfaz se diseña sobre 1280x720 y se ESTIRA.** `project.godot`
declara desde la iteración 62:

```
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
```

Antes no declaraba nada de `[display]`, y los valores por defecto de Godot
son 1152x648 con `stretch/mode = "disabled"`. **«disabled» quiere decir que
un `Control` mide lo mismo en PÍXELES pase lo que pase con la ventana**: al
darle al botón verde del Mac el viewport pasaba de 1280x720 a la pantalla
entera (3024x1898 medidos) y el HUD, los menús y los botones se quedaban a
menos de la mitad de su tamaño relativo. Lo reportó el jugador; ninguna
puerta podía verlo, por lo mismo que el suelo invisible de la iteración 60.

Las tres decisiones, y por qué:

| Ajuste         | Por qué ese y no otro                                                                                                                                                                                                                                         |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `canvas_items` | escala el sistema de coordenadas **2D** y deja el 3D renderizando a resolución NATIVA: interfaz del mismo tamaño relativo en cualquier ventana y mundo nítido. `viewport` habría escalado también el 3D y lo habría dejado borroso                            |
| `expand`       | la pantalla de un MacBook no es 16:9 (3024x1898 es 1.59:1) y `keep` habría metido barras negras. Con `expand` el factor es el menor de los dos ejes y el sobrante se ve como **más mundo**; el HUD está anclado a las esquinas, así que sigue en sus esquinas |
| base 1280x720  | es la resolución sobre la que está calibrada cada posición de `HUD.tscn` y con la que se verificó la ronda visual entera. Medido: el mismo fotograma a 1280x720 antes y después del cambio difiere en **0 píxeles de 921 600**                                |

**Consecuencia deliberada en el mouse.** `PlayerCamera._apply_look` (`scripts/player/components/player_camera.gd`, nodo `CameraRig` del Player) lee
`InputEventMouseMotion.relative`, y con stretch ese vector llega en unidades
de CANVAS, no en píxeles de ventana. La sensibilidad deja de depender de la
resolución — antes, maximizar la ventana la subía sola. A 1280x720 el factor
es 1 y el número guardado en Ajustes significa exactamente lo que siempre.

**Al añadir interfaz**: se piensa en el lienzo de 1280x720 y se ancla a un
borde o a una esquina. Nada de posiciones absolutas pensadas para una
pantalla concreta, y nada de leer `DisplayServer.window_get_size()` para
colocar un `Control`: eso es lo que el stretch ya resuelve.

## Sistemas transversales

- **Pools** (`scripts/systems/autoloads/pools.gd` + `node_pool.gd`): pooling de los **17** hotspots (gemas, orbes, dardos, flechas, bumerán, bolts enemigos, bursts de muerte, popups, discos de telégrafo, arco de tajo, fogonazo, latigazo, brasas, charcos de sangre, charcos ácidos, zonas de fuego y plumas ardientes). Contrato de uso: spawn = `Pools.acquire_scene(escena)`, despawn = `Pools.release(nodo)`; el script pooled implementa `pool_reset()` restaurando estado recién-spawneado. **Escena nueva de alta rotación = UNA fila en `Pools.POOLS`** (`name`, `scene`, `warm`, `cap`); los tamaños se ajustan en esa misma fila. Sin registrar, `acquire_scene` cae a instanciar normal.
  - Contrato del `NodePool`: `release()` **registra** en el nodo lo que apaga (`process`, `physics_process`, `monitoring`, `monitorable`) y `acquire()` restaura exactamente eso. El pool no inventa estado (no fuerza processing sobre escenas que no definen callbacks) ni deja un `Area3D` aparcado escuchando. Métricas: `total_created` (churn) y `peak_parked`.
- **Juice** (`scripts/systems/autoloads/juice.gd`, autoload cargado desde `scenes/systems/Juice.tscn`): hooks semánticos de una línea — `enemy_died(pos, color)`, `boss_died(...)`, `crit_punch()`, `player_hurt()`, `sparkle(pos)`, `burst(...)`, `flash(visual)`, `shake(...)`, `hit_stop(...)`, `fov_kick_begin(camera)` / `fov_kick_end(camera)`. Una mecánica nueva con impacto debería llamar a uno existente antes que inventar efectos propios; los tunables son exports agrupados que se editan en el Inspector de `Juice.tscn`. `Juice.damp(tasa, delta)` es el peso de suavizado compartido: se usa como `lerp(a, b, Juice.damp(r, d))` y es independiente del framerate (el `tasa * delta` de siempre es su aproximación de Euler y deriva con el frame time). El rig de la foca y la cámara se asientan a la misma velocidad real gracias a él.
- **Sfx** (`scripts/systems/autoloads/sfx.gd`, autoload cargado desde `scenes/systems/Sfx.tscn`, donde se ajustan voces y variación de tono): `Sfx.play(&"id")` sobre un pool de voces con jitter de pitch y rate-limit; loops con `acquire_loop/release_loop`, siempre **con refcount** (un solo camino, sin caso especial para el primer dueño) y `stop_all_loops()` para los cortes de escena. **Cada sonido es una fila de `Sfx.SOUND_LIBRARY`**, que vive en su propio catálogo (`scripts/systems/catalogs/sound_library.gd`, `SoundLibrary.ROWS`): `stream`, `volume_db` y, si aplica, `loop`, `jitter` y `rate_limit`. Sonido nuevo = receta en `scripts/tools/generate_sfx.gd` (síntesis determinista) + una fila en ese catálogo. Los bloques de síntesis viven en `SfxDsp` (`scripts/tools/generate_sfx/sfx_dsp.gd`: osciladores, ruido, pasa-bajos, pasa-altos, pasa-banda que barre, aleteo, saturación, chisporroteo y una reverberación chica) y las recetas de los ataques de Mythos en `SfxMythos` (`sfx_mythos.gd`, una función por sonido, armada por capas: golpe grave, cuerpo de ruido, chasquido, brasas y cola); el generador conserva las demás recetas y llama a los bloques con sus nombres cortos (`_tone`, `_lowpass`…). Cada ataque de Mythos tiene su sonido propio (`claw_swipe`, `dive_fall`, `dive_impact`, `wing_blast`, `strafe_pass`, `fire_wave`, `ring_blast`, `tornado_burst`, `fireball_fall`, `zone_ignite`, `breath_inhale`, `dawn_riser`, `fire_blink`, además de los que ya había), elegido por el export `…_sfx` del ataque. Regenerar todos los wav (efectos y fondos de ambiente): `godot --headless --path . -s res://scripts/tools/generate_sfx.gd`; como regenerar cambia hasta 1 LSB los wav que no tocaste, devuélvelos con `git checkout -- assets/audio` antes de agregar los nuevos.
- **Música**: `Sfx` crea tres buses en código (`Sfx`, `Ambient` y `Music`, `Sfx.MUSIC_BUS_NAME`). `SaveData.music_volume` llega al bus por `SettingsApply.set_music_volume` y el slider «Volumen de música» de `SettingsPanel` (`%MusicSlider`), igual que `ambient_volume`. No hay un sistema de música general: en esta rama solo suena por ese bus la canción del jefe (`BossSong`).
- **Player** (`scenes/player/Player.tscn`, `scripts/player/player.gd`): el raider es un `CharacterBody3D` con un hijo por responsabilidad — `CollisionShape3D`, `SealRig` (el cuerpo), `CameraRig` (`SpringArm3D` + `Camera3D`, script `player_camera.gd`: modos de cámara y mirada), `Weapons` (el montaje de armas), `Health`, `Stats`, `ItemBag`, `PowerUps`, `Revive` (+ `RevivePrompt`; derribo y reanimación, `player_revive.gd`), `Knockback` (empujón al recibir golpe, `player_knockback.gd`) y `Wallet` (puntos de partida, `player_wallet.gd`). Los componentes nuevos están en `scripts/player/components/`; `player.gd` conserva los métodos públicos de siempre (`add_points`, `set_points_source`, `view_camera`…) como reenvíos, así que el resto del juego no cambia de llamada.
- **Capa de stats** (`scripts/systems/player_stats.gd`, nodo `Stats` del Player): guarda stacks de tomos + pasiva + reliquias + objetos + boons y **recalcula todo desde cero** en `recompute()` en cada cambio (nunca acumular sobre valores derivados). `recompute()` está partido en cuatro fases nombradas; `_apply_boons()` recorre gamble/altar/temporales en un solo bucle y `_apply_items()` hace una sola pasada por la bolsa. Stat nuevo: campo derivado + rama en `_apply_effect(stat, amount)` + que el consumidor lo lea (armas vía helpers de `WeaponBase`; `Health` recibe `armor`/`evasion` empujados). Los suelos de multiplicador son const documentadas.
- **Saltos y suerte de power-ups**: `extra_jumps` (id `jumps`) da saltos en el aire extra — `Player._try_jump` gasta un presupuesto `_jumps_left` que se recarga **al pisar suelo** (no dentro del salto, para que quien se cae de un borde conserve los suyos), con tope `PlayerStats.MAX_EXTRA_JUMPS`; y `powerup_drop_chance` (id `powerup_chance`, en porcentaje). Ambos entran al pool de boons de altar y `extra_jumps` además al catálogo de objetos («Botas de resorte», Rara).
- **Knobs de partida que venden los altares y pactos**: `PlayerStats.powerup_drop_chance` lo lee la tirada de drop de power-ups (`PowerUpDrops`) y `RunState.disaster_chance_bonus` la tirada de clima del `WeatherDirector`. Los dos **se reinician** (`recompute()` / `reset()`).
- **Health** (`scripts/systems/health.gd`): componente hijo reutilizable (los números flotantes no son suyos: le dice a `DamagePopup` qué pasó); señales `damaged`, `damaged_by(attacker)` (thorns), `dodged(attacker)` (ejecuciones), `hp_changed(current, max)` y `died`. El **setter de `max_hp` es dueño de la invariante**: un cuerpo a vida llena sigue lleno tras subirle el máximo, uno herido queda clampado, y `hp_changed` reporta ambos valores — ningún sitio que escale HP tiene que acordarse. Un golpe siempre quita al menos `MIN_CHIP_DAMAGE` (o su valor bruto si ya era menor), así que la armadura nunca vuelve a un cuerpo inmortal. Esa armadura plana es la de los enemigos; la del jugador es **porcentual**: `PlayerStats` convierte sus puntos en `damage_reduction` con una curva con techo (`soft_cap`: 80% como máximo) y la escribe en el Health, que la aplica después de la plana. La evasión usa la misma curva, y la velocidad de ataque se suma como velocidad (`cooldown_multiplier = 1 / (1 + bono)`). Un golpe al jugador también está topado por `max_hit_fraction`. `Health.find_in(body)` / `PlayerStats.find_in(body)` son la forma estándar de encontrar componentes.
- **Co-op** (`scripts/systems/autoloads/coop.gd`, autoload `Coop`): `player_count`, `devices`, `character_ids`, `action(slot, base)` (acciones clonadas por slot), `look_vector(slot)`, `nearest_player(tree, from)`, `random_player(tree)`, `alive_players(tree)`, `alive_player_count(tree)`. El snapshot de jugadores está tipado y su invalidación es explícita (`invalidate_players()`): si spawneas o liberas un raider fuera de `RunSystems`, invalídalo.
- **Pantalla dividida** (`scripts/systems/split_screen.gd`): un `SubViewportContainer` por jugador con una cámara que **espeja** la del jugador (transform, `fov`, `h_offset`, `v_offset`, `cull_mask` — la lista completa está en `CameraPair.sync()`; una vista que se saltaba los offsets no temblaba). Las cámaras fuente se apuntan a `Juice.FEEL_CAMERA_GROUP`.

## Rendimiento (iteración 64)

**Cómo se mide.** Cada soak imprime una línea `Perf t=...` cada 600 frames
(media, p50, p95, p99 y máximo del frame, junto a enemigos, nodos, huérfanos,
draw calls y primitivas) y un `Perf summary` al salir (`PerfMeter`,
`scenes/tests/perf_meter.gd`). Bajo `--fixed-fps 60` el reloj de pared de
un frame headless **es** el costo de CPU de ese frame con el renderer
anulado. Con ventana suma la GPU, pero en un Mac solo en **pantalla
completa**: en ventana el compositor la topa a la frecuencia del panel
aunque se pase `--disable-vsync`. Dos corridas con la misma semilla
divergen después de ~38 s, así que una comparación de frame time se hace
con **varias semillas por lado** y medianas, nunca con una corrida.

**Física: Jolt.** `project.godot` fija `3d/physics_engine="Jolt Physics"`.
`DEFAULT` es GodotPhysics3D en 4.7, y con él el `move_and_slide` de cada
enemigo costaba 130-400 µs (95 % de su tick), más cuando la horda se
apretaba: 80 enemigos pasaban los 16,6 ms del frame **solo en CPU**, y un
cuerpo trabado en la masa llegó a 33 ms por tick él solo. Medido con 18
pares de soaks de 360 s (6 semillas × 3 arenas): frame medio 7,8 → 1,9 ms,
p99 27 → 4,9 ms, tirones de más de 33 ms 37 → 0, con la misma progresión
(nivel mediano 14 y 14, bajas 342 y 351, cofres abiertos 7 y 8,5). Sin
enemigos, el raider camina igual con los dos motores (misma velocidad y
mismos atascos por semilla). Lo que cambia y hay que saber:

- Los monitores `PHYSICS_3D_ACTIVE_OBJECTS` y `PHYSICS_3D_COLLISION_PAIRS`
  leen **0** con Jolt: las columnas `bodies`/`pairs` de `Perf` dejaron de
  servir.
- Desde 4.5 un `Area3D` **sí** detecta cuerpos estáticos con Jolt (el ajuste
  que lo apagaba se eliminó), así que proyectiles y bolts siguen chocando
  con el terreno y las rocas.
- El proyecto no usa joints ni `RigidBody3D`, que es donde Jolt más difiere.
- Todo lo medido antes de esta iteración (umbrales de soak, recetas de
  puertas, comportamientos de contacto) se midió con GodotPhysics. Una rama
  abierta antes de la iteración 64 re-corre su puerta con Jolt al
  rebasarse sobre ella.

**`monitorable = false` en los `Area3D`.** Nadie en el proyecto detecta un
área como área (ni `area_entered`, ni `get_overlapping_areas`, ni consultas
con `collide_with_areas`), así que las áreas de pickups, cofres, santuarios,
proyectiles y bolts lo tienen apagado. Si una mecánica nueva necesita
detectar un área, se enciende **en esa escena** y se dice en su cabecera.
`NodePool` registra y restaura el valor, así que el pool no lo pisa.

**Mallas primitivas con teselado explícito.** Un `SphereMesh` sin
`radial_segments`/`rings` son 4 224 triángulos: los dos ojos de 6 cm de un
Grunt eran la mitad de sus 17 536. Toda `SphereMesh`, `CapsuleMesh`,
`CylinderMesh` y `TorusMesh` —en escena o creada con `.new()`— declara sus
segmentos, con la silueta a menos de ~1 cm del círculo real a escala de
autor: cabezas y cuerpos 24×12, orbes y bolts 12×6, ojos y llamitas 8×4,
gemas 4×2, conos y cilindros sin anillos intermedios. El disco de telégrafo
de los jefes declara 64 lados a propósito (el valor por defecto, escrito
para que se vea que es una decisión): su borde **es** la zona de golpe que
el jugador lee. `cast_shadow = 0` en partes de menos de ~0,1 m (ojos,
dientes, gemas, llamitas) y en FX pequeños que brillan (orbes, el orbe de
vida, el anillo de nivel, el disco de telégrafo).

**Separación de la horda en grilla.** `EnemySeparation.push`
(`scripts/enemies/enemy/enemy_separation.gd`) no recorre la horda entera por
cuerpo: una grilla espacial de celdas de `EnemySeparation.CELL_SIZE` (1,25 m,
mayor que el `separation_radius` más grande)
se arma una vez por tick y cada cuerpo mira su celda y las 8 vecinas. Las
celdas guardan índices y la posición de cada cuerpo vive en un arreglo
compacto del tick (`_positions`), que `follow()` actualiza al reubicar: el
escaneo no le pregunta su posición a cada vecino (una llamada al motor por
candidato). Mismos vecinos y misma contribución que antes; solo cambia el
orden de suma en coma flotante. **Invariante**: un enemigo solo se mueve
dentro de su propio `_physics_process` (que reubica su celda) o entre ticks.
Algo que lo teletransporte o lo empuje a mitad de tick desde otro nodo tiene
que reubicarlo también.

**Tope de cofres de recompensa.** `EnemyBase.BOUNTY_CHEST_CAP` (30, alias de `EnemyLoot.BOUNTY_CHEST_CAP`): con
30 cofres de élite **sin abrir** en el mapa, un élite muerto no suelta otro
hasta que se abra alguno o cambie la etapa (`Elite chest capped: ...` en el
log). Antes no expiraban ni tenían tope: un soak de 15 minutos terminaba con
~390 en el suelo. Los cofres de jefe no cuentan. El harness imprime
`Probe bounty chests: max=%d cap=%d` y `verificar.sh` falla si se pasa.

**Calidad gráfica** (Ajustes → «Calidad gráfica», `SaveData.graphics_quality`,
aplicada por `Settings`): Alta es lo de siempre; Media renderiza el 3D al
75 % con FSR 1, MSAA 2x y deja las sombras del sol a 60 m en dos cortes;
Baja, al 50 %, sin MSAA y sin sombras del sol. El MSAA de Alta es el del
proyecto (`msaa_3d`, 4x); el de cada calidad está en `MSAA_BY_QUALITY` y va
solo al viewport raíz: las vistas de pantalla dividida nunca llevaron MSAA. El 2D no se escala nunca (`canvas_items`), así
que el HUD queda nítido en cualquier preset. Las `SubViewport` de la
pantalla dividida no heredan la escala de la raíz: entran al grupo
`world_views` y `Settings` se la aplica. El sol de cada etapa recibe el
preset en `RunState.stage_changed` y guarda lo que su arena tenía de fábrica
(meta `authored_sun_shadow`) para que volver a Alta lo restaure exacto. Log:
`Graphics: quality=%d scale=%.2f suns=%d views=%d msaa=%d` (el MSAA del
viewport raíz); el soak de co-op corre en Media (`BONK_GRAPHICS=1`) y lo exige.

## La horda en PCs modestos

El equipo juega en PCs con Windows, gráficas integradas y GTX 10xx. Con 300 a
400 enemigos la CPU no alcanzaba: cada tick de física costaba ~12,5 ms en un
Apple M5 Pro (unos 30 µs por enemigo, 60 % de eso en `move_and_slide`), en un
PC 3 o 4 veces más lento eso pasa los 20,8 ms que da un tick a 48 Hz, y con
`max_physics_steps_per_frame=10` cada frame intentaba ponerse al día con diez
pasos: frames de medio segundo, 2 FPS. Medido con la horda sostenida en 200 y
400 (sin ventana, `--fixed-fps 60`, pares base/rama alternados en el M5 Pro):

| Escenario | 200 enemigos | 400 enemigos |
| --- | --- | --- |
| Raider quieto en medio de la horda | 7,5 → 5,1 ms | 15,6 → 10,7 ms |
| Raider caminando (la horda se estira detrás) | 7,3 → 3,7 ms | 15,3 → 9,3 ms |

Sin ventana ningún zombi está en cámara, así que esas cifras traen toda su
animación pausada; jugando, los zombis en cámara sí animan (~20 µs por zombi
y por frame dibujado) y la ganancia es algo menor. Con ventana (1080p, Alta,
400 enemigos) los triángulos por frame bajaron de 1,76 M a 1,24 M (visibles)
y de 1,90 M a 1,36 M (sombras). Las piezas:

- **Ritmo lejano** (`EnemyFarTick`, grupo «Ritmo lejano» de `EnemyBase`): un
  enemigo a más de `far_tick_distance` (20 m, sobre el alcance de disparo más
  largo) de todo raider y fuera de toda cámara corre su tick uno de cada
  `far_tick_stride` (2), con el tiempo acumulado: los relojes y la velocidad
  no cambian, `_move_and_slide_for` escala la velocidad por los ticks que
  carga. Las cámaras son la del viewport raíz y la de cada vista de pantalla
  dividida; la prueba es `is_position_in_frustum`, así que sin ventana vale
  igual. `EnemyBase._far_tick_allowed()` se pregunta en cada tick que se
  saltaría: los jefes dicen siempre que no (`BossBase`), y el Escupesol
  mientras apunta o dispara, porque su línea y su rayo llegan hasta el
  raider, que está en pantalla. Un cuerpo que se salta el tick no llama a
  `EnemySeparation.follow`: no se movió.
- **El zombi** (el enemigo más común): la importación del `.glb` salta el
  bigote y la «quemadura», dos mallas que el modelo trae con alfa 0 (5 170 de
  sus 9 788 triángulos, con sombra) y que solo aparecían como un fantasma
  cuando un overlay las pintaba (destello de golpe, shiny, veneno). Se van
  con ellas sus tres `BoneAttachment3D`. Su `AnimationEnabler`
  (`VisibleOnScreenEnabler3D`) pausa la caminata fuera de cámara (animar el
  esqueleto costaba ~20 µs por zombi y por frame dibujado), y el
  `AnimationPlayer` va con `deterministic = false`. Sin ventana no se dibuja
  nada, así que en los soaks los zombis no animan.
- **El borde no proyecta sombra**: `outline.gdshader` descarta sus triángulos
  en el pase de sombras (`IN_SHADOW_PASS`). Antes el casco inflado engordaba
  la sombra de cada cuerpo y se dibujaba en cada corte del sol.
- **Jolt**: `physics/jolt_physics_3d/motion_queries/recovery_iterations` baja
  de 4 a 2: un enemigo apoyado en el suelo hacía las cuatro iteraciones en
  cada `move_and_slide` (−14 % de física con 400). Contra muros el raider se
  mueve igual que con 4: resbala a la misma velocidad, sale de un rincón y
  derrapa igual, y apretado en un rincón por 150 zombis entra menos de 1 mm
  en el muro.
- **Tope de pasos de física**: `max_physics_steps_per_frame` baja de 10 a 4.
  Por debajo de 12 FPS el juego se pone en cámara lenta en vez de caer a 2.
- **MSAA por calidad** (arriba, «Calidad gráfica»).

## Verificación

### `tools/verificar.sh`

La comprobación estándar del proyecto. Desde la raíz:

```sh
tools/verificar.sh            # 360 s de partida por arena (el modo estándar)
tools/verificar.sh 720        # corrida larga, para cambios de ritmo tardío
```

**Nunca la corras con menos de 360 s.** Por debajo de ese umbral la puerta
de cobertura de interactuables se salta en silencio y el script imprime OK
sin haber exigido nada: un soak corto «pasa» aunque ningún cofre, altar
ni portal se haya resuelto en las tres arenas. 360 s es lo que tarda el
recorrido en cruzar una arena de 240x240.

Hace `godot --headless --import`, el **lint de catálogos** y el **harness de UI** (iteración 57, los dos abajo), la **sonda del campo** de las arenas de jefe (`BossFieldProbe`, abajo), un soak de **las tres arenas** (`HollowWoods`, `AshDunes`, `Gloomfen`) con `BONK_GODMODE=1 BONK_SEED=4242 BONK_GAME_SEED=4242`, un **cuarto soak de etapa** (iteración 49): Bosque Hueco con `BONK_STAGE_FAST=1` y **el doble de reloj** (60 s hasta la puerta + 70 s de espera deliberada + cruzar el mapa hasta un portal que sale a 40 m o más no cabe en 240 s, y el RNG del juego se `randomize()`a por corrida, así que la semilla solo fija el paseo del harness). Ese cuarto soak queda **fuera** de la cuenta de interactuables, y `Portal used: exit` no cuenta como portal usado. Y un **sexto soak, el del jefe de etapa**: Bosque Hueco, 450 s, con `BONK_STAGE_BOSS_AT=60 BONK_STAGE_GOAL=90` y la Langosta Azul fuera (`BONK_MINI_BOSS_AT=100000`: su viaje del minuto 5 se llevaba al equipo justo cuando iba al portal), para que Mythos llegue, pelee, muera y la party cruce de etapa. Y un **séptimo soak, el del minijefe**: Bosque Hueco, 390 s, con `BONK_MINI_BOSS_AT=150`. Falla (exit 1) si:

- el import o algún soak imprime errores/warnings de Godot (patrón amplio: `SCRIPT ERROR`, `ERROR:`, `WARNING:`, `null instance`, `previously freed`, `Resource file not found`…),
- una arena no llega al final del soak (se colgó o murió antes) — lo mide contando las líneas `frame N ...` que el harness imprime cada 120 frames,
- **cobertura**: el raider no pasó del nivel 3 (señal de que el arma no hace daño), o —solo en corridas de ≥240 s— ningún interactuable se resolvió. Un soak que no sube de nivel ni toca nada puede pasar «limpio» sin haber ejercitado nada.
- **etapa**: el soak de etapa no abrió su portal, no cruzó de `hollow_woods` a `ash_dunes`, dejó algo vivo en un `Stage sweep:`, perdió progreso entre el par de `Stage carry:` de un cruce, o no produjo ningún `Sky event:` después del cruce (lo que probaría que el director no volvió a cachear las luces del mapa nuevo).
- **co-op** (iteración 57): el quinto soak no arrancó con dos raiders (`ArenaProbe: players=2`), no cruzó de etapa, ensució un `Stage sweep:` o no produjo ningún `Player revived:`. Desde la iteración 64 corre en calidad Media y además falla sin la línea `Graphics: quality=1 scale=0.75 suns=1 views=2 msaa=1` (el preset llegó al sol, a las dos `SubViewport` y al MSAA 2x).
- **jefe de etapa**: al sexto soak le falta `Boss spawned: Mythos at`, la línea `Probe calm:` no termina en `changed=0 born=0` (algo cambió de vida o apareció durante la calma), falta `Probe alone: held=true … others_max_after_purge=0` (quedó o apareció algún enemigo normal durante la pelea), el `Probe stage: reason=calm_end` no muestra el HUD de vuelta, la cámara de cinemática suelta, el mundo descongelado y el reloj corriendo, hay menos de dos líneas `Mythos scaling: life=` (no renació), `Stage boss slain: Mythos at` no sale **exactamente una vez**, o falta `Stage gate: … boss=true`, `Exit portal opened`, el cruce a `ash_dunes` o un `Stage sweep:` limpio.
- **minijefe**: el séptimo soak no muestra el viaje entero a la arena de la Langosta Azul. La función es `revisar_minijefe` y no tiene ramas que se salten nada: cada línea del viaje tiene que salir **exactamente una vez** (`Boss omen:`, `Spawns held: mini boss fights alone`, `Boss arena: left hollow_woods for ship_graveyard`, `entered`, `Boss spawned: Langosta Azul`, `Langosta Azul scaling: life=1`, `purge:`, `fight over:`, `Boss arena: portal opened`, `returning reason=portal|timeout`, `back in hollow_woods`, `Lobster tide: rising` y `gone`); el presagio tiene que cambiar la luz (los dos soles de `sun=` distintos); `Probe mini calm:` termina en `changed=0 born=0` y sus frames cubren la cinemática entera; `Probe mini stage:` muestra la pantalla y el mundo tomados en el rapto (`reason=entrance`, sin canción) y en el fondo del mar (`reason=seabed`, con la canción) y devueltos con la marea alta al terminar (`reason=entrance_end … tide=high`); ningún plano tiene `blocking` distinto de 0; hay un solo mundo fuera y de vuelta (`Probe mini world: where=away … live=ship_graveyard … stage_markers=0 … maps_shown=0` y `where=back … live=hollow_woods`, todos los contadores en 1; la de afuera se toma ya en la pelea, así `maps_shown=0` dice que el minimapa y el mapa de Tab están ocultos por el viaje y no por la cinemática); el bosque vuelve como quedó (`Probe mini trip: snapshot equal=true diffs=0 sky=equal enemies_left=0`); el equipo no pierde nada (`Probe mini party:` tres veces con `lost=0`) y cada raider vuelve a su lugar (`Probe mini spots: … within=true off_floor=0 unanchored=0`); pelea sola (`Probe mini alone: held=true others_max_after_purge=0`; `held` se le pregunta al spawner del bosque suspendido, no al de la arena, que nunca saca a nadie) con al menos tres ataques distintos; el botín cae en arena pisable (`Probe mini loot: … off_sand=0`), el portal se abre bien (`Probe mini portal: can_place=true … arrow=true … prompt=true`) y al salir no quedan gemas ni orbes sin repartir (`Probe mini return loot: gems_left=0 orbs_left=0`); 5 s después de morir no queda nada suyo (`Probe mini hazards: … total=0 body=false song_playing=false died_signals=1`) y tras la vuelta tampoco de la arena (`Probe mini leftovers:` todo en 0, `Probe mini tide: left=none`); no hay líneas `Stage sweep:` ni `Stage carry:`; y los spawns vuelven después de la vuelta (`Spawns resumed at` no antes que `Boss arena: back in`). `tools/verificar.sh --revisar-minijefe <log>` corre solo esa función sobre un log ya escrito (sin log, falla): quitarle a un log que pasa cualquiera de esas líneas tiene que dar FALLO. El soak trae a la langosta a los 150 s (`BONK_MINI_BOSS_AT=150`) y dura 390 s: mientras el equipo está en la arena la niebla del bosque no avanza y a la vuelta la horda ya no deja caminar al recorrido, así que lo que la puerta de niebla exige se explora antes del viaje.
- **campo de las arenas de jefe**: `BossFieldProbe` no termina en `Probe field: done arenas=N failed=0` (ver abajo).
- **tope de cofres** (iteración 64): a cualquiera de los siete soaks le falta `Probe bounty chests: max=N cap=M`, o `N` pasa de `M`. El conteo cuenta los cofres que hay, no pasa por el tope, así que quitar el tope se ve en cuanto un soak deja caer más de 30 — cosa que no pasa siempre: de las dos corridas que cerraron la iteración 64, el soak de etapa llegó a 30 en una y a 6 en la otra.
- **lint / UI**: falta cualquiera de las dieciséis líneas `Catalog lint: check <nombre> ok rows=N` (con `rows` > 0) o de los trece `UiProbe: step <nombre> ok`. Las listas de nombres viven en `tools/verificar.sh` y se greppean **una por una**: una comprobación que deja de ejecutarse desaparece del log sin ruido, y un conteo la daría por buena mientras otra se repite.
- **relieve por zonas**: a un soak que pasa por una arena con relieve por zonas (los cuatro que arrancan en el Bosque Hueco) le falta una línea `Relief sweep:` (`rim` y `edge` incluidas), alguna no da cero, la pendiente pasa de `RELIEVE_PENDIENTE_MAX` (17.76 grados: la p95 de antes del relieve, 12.76, más 5), o —solo en el soak del bosque— falta `Relief sweep: placement at=120`, `Probe relief: stood on raised zone` o `Probe relief: crossed bridge`. La función es `chequear_relieve` y revisa **todas** las líneas del log: el soak de etapa vuelve al bosque con otro trazado. Cada soak largo que arranca en el bosque fija su receta con `BONK_RELIEF_RECIPE`, así toda receta juega una partida larga en cada corrida: el de arena la Montaña Escalonada (`massif`: trae zona elevada y puente en toda semilla), el de co-op el Paso de los Dos Montes (`twin`), el de Mythos el Lago de la Isla (`lake`) y el de la langosta el Gran Río (`river`); el de etapa sortea las suyas. `chequear_receta` falla si alguna etapa del bosque de esos soaks no armó su receta o le falta su pieza propia (`own=ok` en `Relief pieces:`), y en el de arena también si no tiene un puente (`bridges=` de 1 o más). Los chequeos del relieve del soak de arena corren antes que los de conteo, así que se miran aunque esos fallen. Ver «El harness del relieve por zonas».
- **recetas**: el paso que arranca **cada** receta de `ReliefRecipes.IDS` en las semillas 4242 y 7, con `BONK_STAGE_FAST=1` y 300 frames, encuentra errores, no arma la receta pedida entera (`recipe=` en `Relief layout:`, con `fallback=false`, y `own=ok` en `Relief pieces:`) o ensucia un barrido (`chequear_relieve`). Una receta nueva entra sola, y tiene que declarar su pieza propia en `ReliefRecipes.own_pieces`.
- **partida godmode terminada**: cualquier soak inmortal que imprima `Probe fog: skipped` (ver la regla de fin de partida abajo). Un raider con 10M de HP no tiene por qué morirse.

La corrida completa (import + lint + harness de UI + 3×360 s + 1×720 s + 1×360 s de co-op + 1×450 s del jefe de etapa + 1×390 s del minijefe) tarda **entre ~16 y ~75 minutos**, más que el timeout de una llamada de shell: lánzala en segundo plano. El reloj de una corrida lo manda el TAMAÑO DE LA HORDA, no el número de frames: medido en dos corridas de la misma cabeza y las mismas semillas, **16 min** y **75 min**. El soak de co-op es el que más se mueve (la horda escala +50% de HP y +30% de ritmo de spawn por raider extra, y un cuerpo vivo cuesta física cada frame): 78 s en una corrida y 32 min en la otra. Por eso `verificar.sh` imprime los segundos de cada fase y el total — una estimación fija envejece mal. **Desde Jolt (iteración 64)** la corrida completa tardó 3-5 min en las tres medidas de esa iteración: el costo por cuerpo que estiraba el reloj es lo que Jolt se llevó.

Logs en `$TMPDIR/bonkraiders-verify/`. Cada arena imprime su resumen `nivel=… cofres=… altares=… portales=…`.

**Correr solo algunos pasos: `VERIFICAR_PASOS`.** `VERIFICAR_PASOS=mythos,minijefe tools/verificar.sh` corre solo esos pasos, en el orden de siempre (los nombres: `import lint ui selector bosque dunas cienaga recetas etapa coop mythos minijefe`). Sin la variable corre todos. Un nombre que no existe, o un paso vacío (`mythos,`), sale con exit 2 antes de correr nada, y una corrida parcial termina en `VERIFICACIÓN PARCIAL (pasos: …)`, nunca en `VERIFICACIÓN OK`: un PR se cierra con la corrida completa. La cobertura sumada de interactuables se mide solo si corrieron las tres arenas. Con `BONK_RELIEF_RECIPE=<id>` delante, los soaks de co-op, Mythos y la langosta (y el de etapa) arman esa receta en vez de la suya, así se prueban los jefes en cada una; el de arena sigue con la Montaña Escalonada. Esa corrida también termina en `VERIFICACIÓN PARCIAL (…; receta: <id>)`.

### Guardado por corrida (iteración 57)

`tools/verificar.sh` le da a **cada** soak y a cada harness su propio
`BONK_SAVE_PATH` (`$LOGDIR/save_<soak>.json`), borrado junto a sus hermanos
`.bak` y `.tmp` antes de arrancar. Alcance, dicho con honestidad: los soaks
godmode nunca terminan la partida, así que **nunca doblaban meta**; lo que sí
arrastraban era lo que `SaveData.bump` acredita **durante** la corrida
(bestiario `kills_<script>`, `used_weapon_<id>`), y cualquier corrida mortal o
del harness de UI escribía encima esquirlas, misiones y desbloqueos en el mismo
archivo. Borrar solo el `.json` no era un reset: `load_from_disk` cae al `.bak`
(«Save recovered from backup»), así que el borrado tiene que llevarse los tres.

### `scenes/tests/CatalogLint.tscn` + `catalog_lint.gd`

Las referencias cruzadas que **ningún soak puede comprobar**, porque una rota
no revienta: simplemente no hace nada. Un `passive_stat` mal escrito le cuesta
a su raider la pasiva entera y deja un warning enterrado en un log de 20 000
líneas; una ruta `scene` con un typo solo falla el día que alguien tira esa
fila; un glifo repetido entre dos catálogos pinta la sigla equivocada.

Dieciséis comprobaciones (la lista fija es `LINT_CHECKS` en `tools/verificar.sh`), una línea `Catalog lint: check <nombre> ok rows=%d` por
cada una que pasa y un `push_error` por cada fallo:

| Comprobación                | Qué mira                                                                                                                                                                                                                                                                                                                                                                                                       |
| --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ids_unique`                | id repetido dentro de cada librería (13 librerías)                                                                                                                                                                                                                                                                                                                                                             |
| `glyphs_unique`             | glifo repetido **entre** armas, evoluciones, tomos, objetos y power-ups                                                                                                                                                                                                                                                                                                                                        |
| `paths_exist`               | toda ruta `scene` / `weapon_scene` / `scene_path` / `icon`, con `ResourceLoader.exists`                                                                                                                                                                                                                                                                                                                        |
| `stat_ids`                  | todo `passive_stat`, `stat` de objeto/power-up/reliquia y stat de boon de altar o pacto contra las ramas del `match` de `PlayerStats._apply_effect`                                                                                                                                                                                                                                                            |
| `character_weapons`         | el `weapon_node_name` de cada raider existe como `node_name` en `WeaponCatalog.WEAPON_LIBRARY`                                                                                                                                                                                                                                                                                                                 |
| `director_methods`          | todo `method` de `EVENT_LIBRARY` está declarado en `world_director.gd` (y toda fila sin `method` trae una `scene`); todo `start`/`tick`/`stop` de `WEATHER_CATALOG` (`weather_catalog.gd`) está declarado en `weather_director.gd`                                                                                                                                                                             |
| `weapon_properties`         | toda `extra_entries.property` y toda clave `mults`/`adds` de evolución existe en el arma destino (se instancia la escena y se lee su lista de propiedades)                                                                                                                                                                                                                                                     |
| `vendor_lucky_roulette_ids` | ids únicos en `VENDOR_LIBRARY`, `LUCKY_REWARDS` y `OUTCOMES`                                                                                                                                                                                                                                                                                                                                                   |
| `marker_labels`             | todo `marker_kind` que algún `.gd` o `.tscn` asigna y toda clave de `MARKER_STYLES` (salvo `player`/`boss`/`exit`) tiene fila en `MARKER_LABELS`, **a menos que** esté en `MapDraw.LEGEND_VARIANTS`                                                                                                                                                                                                            |
| `id_format`                 | todo id de catálogo es minúsculas, dígitos y guiones bajos: un id con espacios o mayúsculas termina dentro de claves del guardado (`runs_as_<id>`) y de los contadores de las misiones                                                                                                                                                                                                                         |
| `quest_stats`               | toda misión cuyo `stat` lleva un id de otro catálogo tras un prefijo de `SaveData` nombra un id que existe: si no, el contador nunca sube y la misión queda imposible sin ningún error                                                                                                                                                                                                                         |
| `text_numbers`              | los números que un texto repite de su propia fila (la pasiva de cada personaje, el texto de rango de cada reliquia) coinciden con los que de verdad se aplican                                                                                                                                                                                                                                                 |
| `text_values`               | las filas de objetos y power-ups que arman su texto con `RowText`: cada campo de `text_values` es un número (int o float) de la fila, la descripción tiene un `%d` por campo y, en esas filas, ningún `%` suelto (el signo de porcentaje se escribe `%%`); un campo que falta se dibujaría como 0 y un `%` suelto dejaría la plantilla cruda en pantalla                                                       |
| `item_kinds_unique`         | cada `kind` de comportamiento aparece en una sola fila de `ITEM_LIBRARY`: `ItemCatalog.kind_row()` lee los números de la primera, así que una segunda fila mostraría sus números en el texto y jugaría con los de la otra                                                                                                                                                                                      |
| `sfx_ids`                   | todo id de sonido escrito a mano existe como clave de `Sfx.SOUND_LIBRARY`: los `&"…"` de `Sfx.play(…)`, `acquire_loop(…)` y demás llamadas a `Sfx`, los de `MetaScreen.payoff(…)`, las constantes con `SOUND` o `SFX` en el nombre (`FANFARE_SFX`, `SOUND`), los defaults de los exports `*_sound`/`*_loop` y sus valores en escenas: un id mal escrito solo avisa en tiempo de ejecución y el sonido no suena |
| `stat_rows`                 | toda fila de `MapOverlay.STAT_ROWS` (panel «Estadísticas» del mapa de Tab) nombra una propiedad que existe en `PlayerStats` (y su `base_property`, si la trae) y un `show` conocido: una propiedad renombrada se mostraría como `empty_text` sin avisar                                                                                                                                                        |

`rows` es lo que se inspeccionó **de verdad**, y **cero filas es un fallo**: una
comprobación que recorre una lista vacía pasa por el motivo equivocado, que es
exactamente cómo una constante renombrada pasaría desapercibida.

`MapDraw.LEGEND_VARIANTS` nombra las tres variantes que a propósito **no**
llevan fila de leyenda (`chest_free`, `altar_demonic`, `altar_greed`): cada una
es una variante de una familia que ya tiene la suya, y una línea por variante
convertiría una leyenda de un vistazo en una taxonomía. Nombrarlas en una
constante en vez de dejarlas implícitas es lo que le permite al lint distinguir
una omisión deliberada de una olvidada.

### `scenes/tests/UiProbe.tscn` + `ui_probe.gd`

**Siete de las nueve escenas de UI no las arrancaba nada**: CharacterSelect,
Collection, QuestLog, RelicShop y SettingsPanel no se instanciaban nunca, y
PauseMenu y RunEndScreen las instanciaba `RunSystems.tscn` sin que nadie las
abriera. Un handler que revienta en su primera pulsación, un menú que no
devuelve la pausa, un nombre `%` renombrado en un `.tscn`: nada de eso podía
ensuciar un soak, porque ningún soak pasaba por ahí.

```sh
godot --headless --fixed-fps 60 --quit-after 7200 res://scenes/tests/UiProbe.tscn
```

Arquitectura, porque el botón de inicio y los de la pantalla final
**reemplazan `current_scene`**: el script raíz de la escena hace una sola cosa
en su `_ready` — crear el **driver** y añadirlo a `get_tree().root` con
`call_deferred` (añadir un hijo a la raíz desde dentro de un `_ready` da
«Parent node is busy setting up children»). El driver vive como hermano de
`current_scene`, con `process_mode = ALWAYS`, así que sobrevive a todos los
cambios de escena; tras cada corte re-adquiere `current_scene` y **espera a que
la cortina de `ScreenFade` termine** antes de pulsar nada, porque una pulsación
que cae dentro de esa ventana se descarta en silencio.

Pulsa los **controles reales**: por nombre único resuelto contra su propio
dueño (`%SettingsButton` existe en `CharacterSelect.tscn` **y** en
`PauseMenu.tscn`) —incluidos `%CollectionButton`, `%ArmoryButton` y el
`%UnlockYes` («Sí») de cada carta—, y `pause_game` como
`InputEventAction` parseado con la soltada en un frame **posterior**. Antes de
cada `pressed.emit()` comprueba `not disabled and is_visible_in_tree()`:
`pressed.emit()` se salta las dos cosas, así que un harness que solo emite
prueba que el handler corre, no que un jugador pudiera llegar a él. Nunca llama
a un handler con guion bajo.

Trece pasos, cada uno con su `UiProbe: step <nombre> ok`: `collection`,
`quests`, `relics`, `coop_count_reject`, `unlock_confirm`, `cards_all`,
`start_run`, `pause_open`, `settings_toggle`, `pause_close`, `extract`,
`retry`, `done`; cierra con `UiProbe: done steps=%d`.

Cada paso tiene un **plazo en frames** que hace `push_error` con su nombre y
sale. El plazo por defecto son 600 frames y es un detector de **cuelgue**, no
un cronómetro: `start_run` (1200) y `retry` (900) esperan al reloj de partida
(`RunState.run_time` ≥ 10 y ≥ 5, o sea 600 y 300 frames por sí solos), así que
el plazo por defecto se dispararía en una corrida **sana**. Los dos plazos
largos están tabulados en `STEP_DEADLINES` con ese motivo escrito al lado.

### `scenes/tests/SelectProbe.tscn` + `select_probe.gd`

Lo que `UiProbe` no ve del selector de personaje: que **quepa** y que se pueda
**recorrer con control** en cada forma de ventana. Abre `CharacterSelect.tscn`
en cuatro ventanas (16:9, MacBook 16:10, 4:3 y ultrawide 21:9; con el estirado
del proyecto dan los lienzos 1280x720, 1280x831, 1280x960 y 1706x720) y en
cada una comprueba:

- **layout**: ningún texto ni botón sale de la pantalla, ningún texto queda
  cortado, ningún contenedor recibe menos que su mínimo y todas las cartas se
  ven sin desplazar (con holgura para la fila de slots de co-op, que headless
  no puede abrir porque no hay controles);
- **foco**: con `find_valid_focus_neighbor` (la misma búsqueda de
  `ui_left/right/up/down`) se llega a todos los botones desde Iniciar y a
  Iniciar desde todos; cada carta llega a Iniciar por la derecha, a las
  pantallas meta por abajo y al lobby co-op por arriba;
- **detalle**: al enfocar cada carta el panel muestra ese raider, con cuerpo
  3D exactamente cuando su modelo existe (hoy Yandere-chan apunta a una escena
  que no está y muestra la inicial);
- **desbloqueo**: la carta que pide confirmar baja a su «Sí» y de ahí se sale.

```sh
godot --headless --fixed-fps 60 --quit-after 3600 res://scenes/tests/SelectProbe.tscn
```

Imprime `SelectProbe: size <lienzo> ok ...` por ventana y cierra con
`SelectProbe: done sizes=4`; `tools/verificar.sh` busca cada lienzo de su lista
`SELECT_SIZES`. Con `BONK_SHOT_DIR` y sin `--headless` guarda una captura por
ventana, una de la confirmación de desbloqueo y una por raider.

### `scenes/tests/BossFieldProbe.tscn` + `boss_field_probe.gd`

Mide el **campo** de cada arena de jefe (las filas de `BossArenaCatalog`), sin partida y sin raiders: arma la arena con su jefe y comprueba que sirva para pelear. Corre headless en unos segundos (`godot --headless --path . res://scenes/tests/BossFieldProbe.tscn`) y `tools/verificar.sh` la corre después del lint. Por arena imprime:

- `Probe field size:` el radio del claro (45 a 60 m), el ataque más largo del jefe con el raider más rápido (el `max_range` de cada hijo de `Moves` tal cual, y su `max_distance` o `length` por el `max_growth` de `Reach`), el largo de su cuerpo y si el diámetro alcanza.
- `Probe field covers:` cuántas coberturas hay (4 a 6), que choquen en la capa del mundo, que tapen a un raider de pie desde las doce direcciones (`hide_min`), el lugar que queda entre dos coberturas y entre una cobertura y el borde (el cuerpo del jefe más 3 m), que ninguna esté a menos de 12 m de donde aterriza el equipo ni de donde sale el jefe, y `low_tops`: muestras de la parte de arriba de una cobertura a menos de 1 m del suelo, donde un raider se quedaría parado a ras de suelo dentro de su huella (tiene que dar 0).
- `Probe field ground:` muestras del claro fuera de las coberturas donde la columna de un raider (de pie o volando) choca con algo, o donde `BossField` dice que no se camina (0 las dos).
- `Probe field rim:` lugares del borde por donde cabe la cápsula de un raider, a cinco alturas (0).
- `Probe field: arena=<id> ok=true|false` y, al final, `Probe field: done arenas=<n> failed=<n>`.

`BONK_FIELD_ARENA=<res:// de una escena>` mide esa escena en lugar de la arena de cada fila: es la forma de comprobar que la sonda falla con un campo roto (una cobertura corrida al punto de llegada, un estorbo en medio del claro).

### El harness: `scenes/tests/ArenaProbe.tscn` + `arena_probe.gd`

Arranca una arena como **hijo de un nodo siempre activo**, imprime estado cada 2 s (`frame N paused=… run_time=… enemies=… level=… airborne=… explored=…`) y elige sola la primera carta en cada subida de nivel (si no, el soak se queda pausado en la primera carta).

Desde la iteración 45 **el raider camina e interactúa por defecto**. Un raider aparcado se salta en silencio todo sistema condicionado al movimiento — el Rastro de baba solo suelta charcos moviéndose, los altares de carga solo cargan con alguien en el anillo, cofres y portales necesitan que alguien llegue **y** pulse interactuar — así que un soak quieto reporta «sin errores» sobre código que nunca ejecutó. Cómo funciona, y por qué importa si tocas el Player:

- Conduce **manteniendo las acciones de input reales** (`Coop.action(0, &"move_*")`), no escribiendo `velocity`: `Player` reconstruye la velocidad desde `Input.get_vector()` cada frame de física, así que una velocidad escrita se pierde. De paso, el soak ejercita el camino de input real (derrape, gating de sprint, base de la cámara libre).
- El recorrido visita primero los `Interactable` disponibles (`LINGER_TIME` quieto al llegar, pulsando `interact` cada `INTERACT_INTERVAL`, para que los altares de carga completen su canal), con `REVISIT_COOLDOWN` para no hacer ping-pong entre los dos más cercanos, y cae a `random_walkable_point()` del grupo `arena_bounds` cuando no quedan.
- «Llegó» es la condición del propio juego (`player_in_range` del objetivo), no un radio fijo: un cofre sobre un saliente nunca satisfaría una prueba de distancia siendo perfectamente interactuable.
- Se despega solo: si el avance horizontal se estanca (`STALL_WINDOW`/`STALL_DISTANCE`), salta. Sin eso, ni rampas ni muros de máscara son franqueables.
- La pulsación de `interact` se sintetiza con `InputEventAction` y **suelta en un frame posterior**: ambas en el mismo flush y la acción nunca lee como «recién pulsada», que es justo lo que comprueba `Interactable._unhandled_input`.
- Detector de atasco: si el árbol lleva `PAUSE_WEDGE_WARN` segundos pausado sin UI de cartas abierta, imprime un `push_warning` con los bloqueantes **visibles**. Un soak encallado en una UI bloqueante se ve idéntico a uno sano en el contador de frames.
- **Barrido de máscara** (iteración 48, una sola vez en el frame de física 10, cuando los transforms de los props ya llegaron al servidor de física): por cada celda bloqueada recorre en pasos de 0.2 m cada arista que comparte con una celda caminable y prueba ahí una cápsula del tamaño del jugador (radio 0.4, altura 1.8, centrada a 0.9 m) a caballo de la arista contra la capa 1, excluyendo a los raiders. Una muestra que no golpea nada es una **apertura**. Imprime `Mask sweep: blocked=%d samples=%d openings=%d` y hace `push_warning` por cada apertura. Es la prueba de que la roca sella de verdad (desde la iteración 63, las formaciones de `RockFormation`); **jamás se afloja la tolerancia ni la densidad de muestreo** para hacerlo pasar — se cambia la roca.
- **Raider dentro de celda bloqueada** (iteración 48): si el raider líder está **a nivel de suelo** (y ≤ 0.6, no sobre una roca ni una meseta) dentro de una celda no caminable más de 2 s seguidos, `push_warning`. Se reporta una vez por entrada a la celda, no por frame.
- **Detector de enemigos voladores** (iteración 48): un cuerpo cuenta como _airborne_ cuando lleva `velocity.y > 0.5` **en subida y sin piso** durante 0.5 s seguidos. Exactamente dos excepciones, y son las dos que suben a propósito: un enemigo en estado de trepada (`_climbing`) y un Duneburrower en erupción. Cada ocurrencia nueva imprime **un** `push_warning` (una vez por cuerpo) y la línea de estado del harness termina en `airborne=%d` acumulado. Las reglas son fijas: ensancharlas para callar un warning es exactamente lo que este detector existe para impedir.
- **Cobertura de niebla** (iteración 52): la línea de estado termina en
  `explored=` (`FogOfWar.explored_fraction()`) y al terminar el soak imprime
  `Probe fog: explored=%.2f`, avisando si quedó por debajo de
  `FOG_MIN_EXPLORED` **0.09**. La puerta **no** se aplica bajo
  `BONK_STAGE_FAST` (la niebla se reinicia en cada etapa) ni bajo
  `BONK_POWERUP_NOW` (ese interruptor mantiene **un** power-up encendido
  toda la corrida, un estado que ninguna partida real alcanza: con
  `time_stop` la horda nunca entra en alcance, no muere nada y el
  recorrido se arrastra — medido: nivel 2 y 107 cuerpos vivos a los
  360 s). En ambos casos la cobertura mide el interruptor, no el paseo.
  La puerta conserva toda su fuerza donde se calibró: los cuatro soaks de
  `tools/verificar.sh`, que no ponen ninguno de los dos. Ese número se calibró **una sola vez**, con las
  tres arenas a 360 s y las semillas de `verificar.sh`: Bosque Hueco 0.15,
  Dunas de Ceniza 0.32, Ciénaga Lóbrega 0.16 → el **60% de la peor**. Ese 40%
  de margen no es holgura para un recorrido flojo, es **varianza medida**: el
  mundo sí es reproducible (misma máscara, mismo relieve, líneas de frame
  idénticas los primeros ~38 s) pero la partida **no** —el orden de contactos
  de la física diverge y la misma semilla cae entre 0.13 y 0.24 en el mismo
  mapa—, así que una puerta clavada en el mínimo observado sería intermitente.
  Aun así atrapa lo que existe para atrapar: la corrida en la que el raider se
  quedó atascado midió **0.08**. Es un piso: se sube si el recorrido mejora, no
  se baja porque una corrida se quedó corta. La fracción se **cachea mientras la partida vive**: en
  `_exit_tree` el nodo de niebla ya no está y leerla ahí reportaba 0.00. El
  soak de etapa (`BONK_STAGE_FAST`) no pasa por esta puerta: dura 60 s por
  etapa a propósito y no le da tiempo a explorar nada.
  A los dos interruptores se suma, desde la iteración 57, una **regla
  semántica** (no un interruptor nuevo): **una partida terminada no puede
  explorar**. Un soak mortal acaba en la muerte del raider, así que la
  fracción que alcanzó dice cuánto vivió, no cómo camina el recorrido.
  Cuando la regla se aplica el harness imprime
  `Probe fog: skipped (run ended at %.1fs)`, de modo que el salto **nunca es
  silencioso** — y `tools/verificar.sh` **falla** cualquier soak GODMODE que
  imprima esa línea, porque un raider con 10M de HP no tiene por qué morirse.
- **Fin de partida** (iteración 57): sin `BONK_GODMODE`, el harness se conecta
  a `RunManager.run_ended` (por el grupo `run_manager`), imprime
  `Probe: run ended victory=%s` dos frames después de `Meta saved:` y sale.
  Antes de esto una corrida mortal dejaba el árbol pausado bajo la pantalla
  final —que **no** se juega sola en headless, a diferencia de la ruleta y del
  vendedor— hasta que saltaba el `PAUSE_WEDGE_WARN` a los 20 s. La ruta de
  «Reintentar» de esa pantalla es cosa del harness de UI, no de este.
- **Co-op** (iteración 57): con `BONK_PLAYERS=N` el harness llama a
  `Coop.configure` **antes** de instanciar `Run.tscn` (que es lo que
  `RunSystems._spawn_party` lee dentro de su propio `_ready`), con todos los
  slots en el teclado — un soak no tiene controles, y `_rebuild_slot_actions`
  duplica los eventos de teclado por slot, así que `p0_*` y `p1_*` acaban
  siendo dos juegos de acciones distintos sobre las mismas teclas, que es
  justo lo que necesita un harness que sintetiza acciones por nombre.
  `_apply_godmode` cubre **solo al slot 0**: el slot 1 se queda mortal, que es
  lo que permite que `BONK_DOWN_NOW` aterrice. Todo helper que dice «el
  raider» resuelve al líder por `player_index == 0`, nunca por «el primero del
  grupo» (con dos cuerpos el orden del grupo es orden de spawn). Los slots 1+
  **siguen** al líder y no interactúan nunca: dos recorridos duplicarían las
  cuentas de interactuables con las que se calibró cada puerta. Y una **regla
  de rescate** manda por encima de todo lo demás, el rush al portal incluido:
  con un cuerpo de `downed_players` a menos de 6 m, el líder camina hasta él y
  **mantiene** interactuar (`_hold_action`, no la pulsación de un frame:
  `PlayerRevive.tick` quiere 3 s continuos de la acción **del rescatador**)
  hasta que se levanta. Al final imprime `Party: downs=%d revives=%d` y
  `Party pets: p0=%s p1=%s`.
- **Mapa de Tab** (iteración 52): cada `MAP_OVERLAY_INTERVAL` 60 s pulsa
  `map_overlay`, lo mantiene `MAP_OVERLAY_HOLD` 2 s y suelta. Imprime
  `Map overlay: open markers=%d` y `Map overlay: closed`. El conteo se lee
  `MAP_OVERLAY_REPORT_DELAY` 0.5 s **después** de la pulsación, no en el mismo
  frame: el overlay atiende su tecla en su propio `_process`, que cae en un
  frame de idle **posterior** al de física que la sintetizó. El número es el
  del `MapDraw` compartido (`MapOverlay.marker_count()` lo reenvía).
- `_send_action(base, pressed)` es el sintetizador de teclas genérico (antes
  era solo `_send_interact`): misma regla de soltar en un frame posterior.
- **Power-ups** (iteración 53): el recorrido se desvía a la gema más cercana dentro de `PICKUP_DETOUR` 20 m (caminar encima **es** la interacción: ni pulsación ni linger). Bajo `BONK_POWERUP_NOW=time_stop` muestrea hasta tres cuerpos congelados por frame y al descongelar imprime `Time stop: sampled=%d moved=%d damage_events=%d` — `moved` y `damage_events` son las dos formas en que un congelado puede ser mentira, y las dos tienen que salir en cero. Al terminar imprime `Immortal blocked:` con `Health.blocked_hits` (cacheado en vida, como la niebla). Bajo `BONK_POWERUP_NOW=flight` **mantiene el salto** 5 s cada 15 s, porque Vuelo solo hace algo mientras se mantiene; el resto de los soaks conservan el paseo de siempre.
- Nunca toca el guardado real: usa `BONK_SAVE_PATH` si está puesta y `user://soak_save.json` si no, antes de instanciar la partida.

Variables de entorno:

| Variable                                      | Efecto                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| --------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `BONK_ARENA=res://scenes/world/AshDunes.tscn` | **bioma inicial** de la etapa 1 (defecto: Hollow Woods). El probe siempre arranca `Run.tscn`                                                                                                                                                                                                                                                                                                                                                                                            |
| `BONK_CHARACTER=<id>`                         | raider de `CharacterCatalog`. Un id desconocido es un **`push_error`** desde la iteración 54 (antes se ignoraba en silencio, y un soak que creía probar un raider corría el de siempre); el probe imprime `ArenaProbe: character=<id>`                                                                                                                                                                                                                                                  |
| `BONK_PLAYERS=<1-4>`                          | tamaño de la party (iteración 57); `Coop.configure` antes de instanciar `Run.tscn`. El probe imprime `ArenaProbe: players=%d slot1=%s` contado sobre los **grupos**, no sobre el interruptor                                                                                                                                                                                                                                                                                            |
| `BONK_CHARACTER2=<id>`                        | raider del slot 1 (defecto: la fila siguiente del catálogo)                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `BONK_DOWN_NOW=<seg>`                         | golpe letal al slot 1 a ese segundo y cada 60 s después: fuerza el ciclo derribo/reanimación en vez de esperar a que la horda lo elija                                                                                                                                                                                                                                                                                                                                                  |
| `BONK_GODMODE=1`                              | raider con 10M de HP, para que los sistemas tardíos se ejerciten. **Solo el slot 0** desde la iteración 57                                                                                                                                                                                                                                                                                                                                                                              |
| `BONK_WALK=0`                                 | deja el raider quieto (defecto: camina)                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `BONK_SEED=<int>`                             | recorrido determinista, para reproducir un soak                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `BONK_PROBE_DEBUG=1`                          | narra el recorrido (waypoints, llegadas, pulsaciones)                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `BONK_ELITE_BOOST=1`                          | todo spawn sale shiny (`force_elite_spawns` por grupo)                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `BONK_STAGE_FAST=1`                           | la etapa se supera a los 60 s sin jefe; el harness espera 70 s y cruza                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `BONK_SAVE_PATH=<ruta>`                       | re-apunta el guardado. Lo honran `SaveData._ready` (cualquier arranque headless) **y** el propio probe, antes de instanciar la partida; `tools/verificar.sh` le da a cada soak el suyo                                                                                                                                                                                                                                                                                                  |
| `BONK_GAME_SEED=<int>`                        | siembra el RNG **del juego** (cartas, spawns, scatter y relieve): lo que hace reproducible un soak entero                                                                                                                                                                                                                                                                                                                                                                               |
| `BONK_POWERUP_NOW=<id>`                       | concede ese power-up al slot 0 a los 20 s y **lo re-concede en cada expiración**                                                                                                                                                                                                                                                                                                                                                                                                        |
| `BONK_STAR_NOW=1`                             | suelta una estrella **quieta** a los pies del raider a los 30 s                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `BONK_POWERUP_BOOST=1`                        | multiplica ×50 la probabilidad de drop por baja (lo lee `EnemySpawner`)                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `BONK_POI_NOW=a,b,c`                          | siembra esos POIs a 8 m del raider a los 20 s: `vendor_items`, `vendor_powerups`, `spring`, `lucky_block`. Las repeticiones se conservan (seis `lucky_block` siembran seis bloques)                                                                                                                                                                                                                                                                                                     |
| `BONK_LUCKY_REWARD=a,b`                       | cola de recompensas que pagan los bloques siguientes en vez de tirar la tabla (la última se repite); un id desconocido es `push_error`. Cola **estática** en `lucky_block.gd`, porque la tirada es estática y tiene que sobrevivir entre bloques                                                                                                                                                                                                                                        |
| `BONK_SWAP_MENU=1`                            | aserción de auditoría (iteración 58): en la trama en que un menú cerrable tiene la pausa, dispara un cambio de etapa por el grupo `run_root` e informa `Swap menu: paused=%s` cinco segundos después. `true` es el atasco. Necesita que se abra un menú (`BONK_POI_NOW=vendor_items BONK_POINTS=4000`)                                                                                                                                                                                  |
| `BONK_POWERUP_AT=<s>`                         | mueve la primera concesión de `BONK_POWERUP_NOW` fuera de sus 20 s por defecto: una congelación que arranca a los 20 s y se re-concede para siempre atrapa a todos los enemigos **en superficie**, así que los estados que solo existen más tarde en un ciclo (un Duneburrower enterrado) son inalcanzables con el valor por defecto                                                                                                                                                    |
| `BONK_WEATHER_NOW=<id>`                       | fuerza ese clima a los 30 s por la misma entrada forzada que usa el altar                                                                                                                                                                                                                                                                                                                                                                                                               |
| `BONK_WEAPON=<id>`                            | el raider arranca con esa arma en vez de la de su personaje, por la misma vía de concesión                                                                                                                                                                                                                                                                                                                                                                                              |
| `BONK_ITEM_NOW=a,b:2`                         | concede esos objetos al slot 0 a los 10 s (`id:n` para n copias) y hace que el recorrido **derrape** cada ~3 s, único disparador del cinturón                                                                                                                                                                                                                                                                                                                                           |
| `BONK_ZENKAI_TEST=1`                          | a los 60 s: golpe del 95%, 3 s invulnerable y curación completa — el bajón-y-supervivencia con el que Zenkai se arma                                                                                                                                                                                                                                                                                                                                                                    |
| `BONK_POINTS=<n>`                             | le da esos puntos al slot 0 al arrancar, para que un soak de vendedor pueda pagar                                                                                                                                                                                                                                                                                                                                                                                                       |
| `BONK_PERF=1`                                 | enciende el overlay de rendimiento del HUD                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `BONK_GRAPHICS=<0-2>`                         | preset gráfico del soak (iteración 64): 0 Alta, 1 Media, 2 Baja. Se aplica antes de arrancar la partida, así que el sol de la primera etapa ya lo recibe. **No se guarda** en el save del soak, y un valor que no sea 0-2 es un `push_error`, como un `BONK_CHARACTER` desconocido. Sin el interruptor, el harness aplica el preset del save del soak (no el del jugador, que `Settings` aplicó al arrancar)                                                                            |
| `BONK_STAGE_BOSS_AT=<s>`                      | trae al jefe de etapa a ese segundo de cada etapa en vez de en `elder_spawn_minute` (lo lee `BossSchedule`)                                                                                                                                                                                                                                                                                                                                                                             |
| `BONK_STAGE_GOAL=<s>`                         | acorta **solo la mitad de tiempo** de la puerta de etapa; la mitad del jefe se conserva (lo lee `RunManager`). La puerta de niebla no se aplica, como con `BONK_STAGE_FAST`                                                                                                                                                                                                                                                                                                             |
| `BONK_MINI_BOSS_AT=<s>`                       | trae al minijefe de la arena a ese segundo de la etapa en vez de en `mini_boss_spawn_minute` (lo lee `BossSchedule`)                                                                                                                                                                                                                                                                                                                                                                    |
| `BONK_CINEMATIC_SKIP=<s>`                     | mantiene la acción de saltar del slot 0 desde ese segundo de cinemática (`1` = apenas pasa un segundo)                                                                                                                                                                                                                                                                                                                                                                                  |
| `BONK_PORTAL_IGNORE=1`                        | el recorrido del probe no toma el portal de regreso de la arena de un jefe: se cierra solo y devuelve al equipo (`Boss arena: returning reason=timeout`)                                                                                                                                                                                                                                                                                                                                |
| `BONK_MINI_BOSS_AGAIN=<s>`                    | el minijefe con arena propia vuelve una vez más, esos segundos después de que el equipo regresa (lo lee `BossSchedule`)                                                                                                                                                                                                                                                                                                                                                                 |
| `BONK_TRIP_TAMPER=1`                          | con el equipo en la arena de un jefe, mueve 2 m un cofre del mapa guardado y revela una celda de niebla: `Probe mini trip:` tiene que decir `equal=false` y listar las diferencias                                                                                                                                                                                                                                                                                                      |
| `BONK_PAUSE_AT=<s>`                           | a ese segundo abre el menú de pausa de verdad, mueve el slider de Música (`Probe music slider:`), espera 3 s y lo cierra; imprime el reloj de la calma antes y después (`Probe pause:`)                                                                                                                                                                                                                                                                                                 |
| `BONK_EXTRACT_AT=<s>`                         | extrae la party a ese segundo                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| `BONK_WIPE_AT=<s>`                            | golpe letal a toda la party a ese segundo                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `BONK_WEATHER_AT=a,b,c`                       | fuerza el clima de `BONK_WEATHER_NOW` (o `blood_moon`) en esos segundos, en lugar de los 30 s de siempre, y lee el cielo después de cada clima (`Probe sky:`)                                                                                                                                                                                                                                                                                                                           |
| `BONK_ADVANCE_AT=a,b,c`                       | cambia de etapa en esos segundos por `RunRoot.advance_stage`, esté como esté la etapa (en plena cinemática o pelea); imprime `Probe advance:` y, dos frames después del cambio, `Probe stage: reason=stage_change …`                                                                                                                                                                                                                                                                    |
| `BONK_BOSS_HURT_AT=a,b`                       | en esos segundos del reloj del harness le da al jefe de etapa un golpe que agota la vida que esté peleando (si llega o renace, espera a que pelee) e imprime `Probe boss hurt:`. Sirve para llegar rápido a su segunda fase. Ese golpe cuenta como daño de la party, así que la vida siguiente sale más grande que en una pelea real. El reloj del harness no se detiene con la pausa ni con las cinemáticas: deja margen entre cada golpe y el momento en que el jefe empieza a pelear |
| `BONK_UI_DISMISS=1`                           | cierra por código (`dismiss()`) la ruleta o el vendedor que lleve más de 3 s con la pausa tomada e imprime `Probe dismiss:`. Sin ventana esos paneles se resuelven solos; con ventana una corrida larga de capturas se quedaría pausada ahí                                                                                                                                                                                                                                             |
| `BONK_VIEW_SHOTS=1`                           | con `BONK_SHOT_DIR`: fotos desde tres puntos fijos antes del jefe, en la calma, en la pelea, después y tras cada clima (`view_aerial_*`, `view_spawn_*`, `view_raider_*`). Solo con ventana                                                                                                                                                                                                                                                                                             |

Los segundos de las cinco variables `…_AT` y de `BONK_PAUSE_AT` de esta tanda son del **reloj del probe** (frames de física / 60), no de `RunState.run_time`, que se detiene durante la calma: con `run_time` no se podría caer en medio de una cinemática. Viven en `scenes/tests/stage_boss_switches.gd`, salvo las del viaje: `BONK_PORTAL_IGNORE` en `boss_exit_probe.gd`, `BONK_TRIP_TAMPER` en `boss_arena_probe.gd` y `BONK_MINI_BOSS_AGAIN` en `scripts/systems/spawner/boss_schedule.gd`. Lo que el harness **observa** del jefe de etapa (siempre, sin variable) está en `scenes/tests/stage_boss_probe.gd`: `Probe calm:`, `Probe stage:`, `Probe hazards:`, `Probe boss hit:`, `Probe boss damage:`, `Probe boss hits on raiders:` y `Probe sky:`. Lo que observa del minijefe y de su viaje (las líneas `Probe mini …`, ver «Logs del minijefe») está repartido por responsabilidad: `mini_boss_probe.gd` (la pelea y la pantalla), `mini_boss_calm.gd` (la calma y los frames lentos de la cinemática), `boss_arena_probe.gd` (un solo mundo y el bosque antes y después), `boss_party_probe.gd` (el equipo y sus lugares) y `boss_exit_probe.gd` (el botín, el portal y lo que queda).

Uso directo:

```sh
BONK_ARENA=res://scenes/world/Gloomfen.tscn BONK_GODMODE=1 \
  godot --headless --fixed-fps 60 --quit-after 36000 res://scenes/tests/ArenaProbe.tscn
```

Arrancar una arena directamente (`res://scenes/world/Gloomfen.tscn` como
escena principal, o F6 en el editor) **ya no funciona** desde la iteración
49: una arena es solo el mundo. Arranca `res://scenes/world/Run.tscn` y
elige el bioma con `BONK_ARENA` / `GameConfig.start_map_id`.

Para lógica aislada sigue sirviendo un harness desechable `extends SceneTree` (patrón de `generate_sfx.gd`) con `godot --headless --path . -s res://...`. Ojo: en un script `-s` **no hay autoloads**, así que no sirve para nada que toque `RunState`, `SaveData`, `Coop`, `Juice` o `Sfx`. Recuerda además que `Juice` y `Sfx` son autoloads **de escena** (`scenes/systems/Juice.tscn`, `scenes/systems/Sfx.tscn`): un cambio en sus valores se hace en esas escenas, y el import tiene que cargarlas limpias como cualquier otra.

### La cámara del harness: `BONK_SHOT_DIR` (iteración 60)

**El agujero que tapa.** Todo lo que este proyecto verifica corre
`--headless`, y el `DisplayServer` de pega **no compila un shader ni
rasteriza un triángulo**. Eso deja una clase entera de fallo sin puerta
posible: una malla culeada al revés, un material que nunca llega, un panel
dibujado encima del reloj, una etiqueta cortada. Todos dan un log
perfectamente verde. Las iteraciones 51 a 59 pasaron `verificar.sh` con **el
suelo de las tres arenas invisible**, y quien lo vio fue el jugador.

`scenes/tests/shot_camera.gd` (`class_name ShotCamera`, `RefCounted`) es lo
que lo cierra, y lo llevan **los dos** harnesses:

|                      |                                                                                                                                                                                                                                             |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Cómo captura         | `Viewport.get_texture().get_image().save_png()` **tras `await RenderingServer.frame_post_draw`**. Antes de ese await `get_image()` devuelve el fotograma anterior, que para una foto de evento es el de justo antes del evento              |
| Por qué desde dentro | macOS le niega `screencapture` a una terminal sin permiso de Grabación de Pantalla, y un soak no tiene a quién pedírselo. Desde el motor no hace falta permiso ninguno                                                                      |
| Headless             | **se ignora**, con un `Shots skipped: headless` una sola vez. Un PNG vacío sería peor que ninguno                                                                                                                                           |
| Cuándo dispara       | cada `BONK_SHOT_EVERY` s (10 por defecto, 2 en `UiProbe`), en cada cambio de etapa, clima, llegada de vendedor, bloque de la suerte resuelto, power-up recogido, apertura del mapa Tab y en la primera carta de nivel; `final.png` al salir |
| Retardo              | etapa y clima esperan `SHOT_SETTLE` 1.5 s y el mapa 0.6 s (`ShotCamera.request_in`): el overlay abre al fotograma siguiente al Tab, el tinte de un clima entra en rampa y un cambio de etapa va detrás del fundido de `ScreenFade`          |
| Qué NO hace          | nada que una puerta lea. Con la variable sin poner, todas sus líneas son no-ops, y el temporizador se alimenta del delta de física —no de `RunState.run_time`— precisamente para que un menú que congela el reloj **sí** salga fotografiado |

**Los eventos se leen del árbol, no de los logs.** Un `print` no es algo a lo
que otro nodo se pueda suscribir: un vendedor es un miembro nuevo del grupo
`vendors`, la caja y el bloque avisan por el `interaction_completed` que ya
emitían, y un power-up es un id que el líder no llevaba en la muestra
anterior.

**Lo que la cámara no puede juzgar** y sigue necesitando ojos humanos:
sensación, ritmo, legibilidad de un texto sobre un fondo movido y si el arte
gusta. Lo que sí decide sola: si algo se dibuja, dónde, y encima de qué.

### `scenes/tests/TerrainShots.tscn` + `terrain_shots.gd` (iteración 63)

La cámara del soak ve lo que el raider tenga delante mientras camina. Para
juzgar un cambio en **cómo se ve el suelo** hacen falta las mismas
formaciones fotografiadas desde los mismos sitios antes y después. Este
harness arranca una partida, la congela a los 20 fotogramas, oculta todos
los `CanvasLayer` y saca:

| Foto                | Qué es                                                                                  |
| ------------------- | --------------------------------------------------------------------------------------- |
| `map.png`           | ortográfica cenital, sin niebla: el trazado de la máscara                               |
| `aerial.png`        | 3/4 de la arena entera, sin niebla                                                      |
| `spawn.png`         | a la altura de los ojos desde el spawn, con niebla                                      |
| `formation_<n>.png` | a la altura de los ojos, a 26 m de una de las regiones bloqueadas más cercanas al spawn |
| `drone_<n>.png`     | la misma región desde 18 m de altura                                                    |

```sh
BONK_ARENA=res://scenes/world/AshDunes.tscn BONK_GAME_SEED=7 \
BONK_SHOT_DIR="$TMPDIR/terrain/dunas" BONK_SAVE_PATH="$TMPDIR/terrain_save.json" \
godot --path . --resolution 1280x720 res://scenes/tests/TerrainShots.tscn
```

Imprime `Terrain shots: <mapa> formations=<n> props=<n> meshes=<n> blocked=<n>`
y sale. Necesita ventana (headless no guarda nada y lo dice, como
`ShotCamera`). `BONK_GAME_SEED` es lo que hace comparables dos fotos —misma
semilla, mismo mundo— siempre que el cambio no altere cuántas veces se tira
del RNG antes del scatter; uno que cambie la máscara misma da otro trazado y
se compara por estilo, no píxel a píxel.

### `scenes/tests/shader_check.gd`

Compila **todos** los `.gdshader` del proyecto sin ventana (menos `addons/`, `builds/` y carpetas ocultas): carga cada uno y le pide `get_shader_uniform_list()`, que es lo que fuerza la compilación. `load()` solo no compila nada, y un soak puede no llegar a usar el shader.

```sh
godot --headless --script res://scenes/tests/shader_check.gd > shaders.log 2>&1
grep -nE "SHADER ERROR|Shader compilation failed" shaders.log   # sin salida = pasa
```

El código de salida no prueba nada: un shader roto imprime `SHADER ERROR:` y el proceso sale con 0. Para comprobar que el chequeo ve un error, pásale un shader roto después de `--`.

### Fotos desde puntos fijos: `scenes/tests/view_shots.gd`

La cámara del soak solo ve lo que el raider tenga delante; para juzgar cómo cambia el **mapa** hacen falta los mismos encuadres antes y después. Con `BONK_VIEW_SHOTS=1` y `BONK_SHOT_DIR`, `StageBossProbe` pide tres fotos sin HUD por momento (`before`, `calm`, `hell`, `charred`): `view_aerial_<momento>.png` (la arena desde lo alto, sin niebla), `view_spawn_<momento>.png` (a la altura de los ojos desde el spawn) y `view_raider_<momento>.png` (desde arriba y atrás del raider líder). Salen de un `SubViewport` propio con su cámara: mira el mismo mundo 3D que la partida, pero no dibuja nada 2D (ni HUD ni mapa de Tab) y no le quita la cámara a nadie. Nunca sin ventana.

### El harness del relieve por zonas: `scenes/tests/relief_*.gd` y `world_digest.gd`

**`WorldDigest` (`world_digest.gd`) está congelado.** En cada comienzo de
etapa `ArenaProbe` imprime tres líneas que sirven de línea base para probar
que un cambio no movió un mapa: `World digest: <mapa> nodes=N hash=H` (la
transformación al milímetro de cada prop, formación, meseta y POI),
`Hell skip: <mapa> meshes=N total=N` (mallas que la regla de `HellDressing`
no quemaría) y `Ground slope: <mapa> p95=G max=G cells=N`. No se les cambia
el cálculo ni el formato: una medida nueva va en su propia línea.

En una arena con relieve por zonas trabaja además `ReliefProbe`
(`relief_probe.gd`), que `ArenaProbe` solo crea, avanza y consulta:

| Archivo                                      | Qué hace                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `relief_graph.gd` (`ReliefGraph`)            | El mapa como lo ve la física: una celda por metro cuadrado con el piso que encuentra un rayo desde arriba (el `Terrain`, la cornisa de un corte, un puente, una meseta y su rampa; lo demás es obstáculo) y adónde lleva cada una de las ocho direcciones para un raider y para la horda.                                                                                                                                                                                                                                                                                                                                                                                             |
| `relief_search.gd` (`ReliefSearch`)          | Los recorridos sobre el grafo: qué celdas se alcanzan desde una, desde cuáles se llega a una, y el camino de un raider entre dos (una búsqueda repartida en frames; con `walk_only`, sin saltos).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `relief_sweeps.gd` (`ReliefSweeps`)          | Los barridos: una línea `Relief sweep:` cada uno (hueco 45-60, alcance, pendiente, borde, infierno).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `relief_edge_sweeps.gd` (`ReliefEdgeSweeps`) | Los barridos del borde: `rim` (el suelo alcanzable junto al muro, a nivel del borde) y `edge` (el suelo de afuera: material y costura).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `relief_hell_sweep.gd` (`ReliefHellSweep`)   | El barrido del infierno: lo que `HellDressing` y `HellSky` dejarían verde.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `relief_placement.gd` (`ReliefPlacement`)    | El barrido de colocación (`Relief sweep: placement …`): props, POIs, spawns y formaciones contra los cortes, con sus tolerancias.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `relief_nav.gd` (`ReliefNav`)                | El ruteo del bot: el próximo punto del camino a su destino por rampas y puentes, y cuándo saltar. Busca primero un camino solo a pie y, si no hay, uno con saltos: al pie del muro lateral de una rampa, un salto de 1.5 m que el grafo da por bueno puede no alcanzar la cornisa, y el bot se quedaba intentándolo. La celda de un cuerpo es la más cercana **a su altura** (al pie de un corte, la más cercana a secas es una de arriba). La búsqueda del camino (`ReliefSearch.begin` / `advance`) se reparte en frames (`SEARCH_BUDGET` celdas por frame): recorrer el mapa de una vez es un tirón de más de 100 ms en las líneas `Perf`. Sin grafo devuelve el destino tal cual. |
| `relief_hold.gd` (`ReliefHold`)              | La sonda de `BONK_HOLD_AT`: retiene al raider en su punto, cuenta las llegadas e imprime `Probe hold:`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `relief_probe.gd` (`ReliefProbe`)            | Agenda los barridos (10 frames tras el cambio de etapa y la colocación otra vez a los 120 s), el paseo y `BONK_HOLD_AT`. El frame de un barrido (unos 0.7 s el de comienzo de etapa) no entra en las líneas `Perf`: `PerfMeter.skip_frame()`.                                                                                                                                                                                                                                                                                                                                                                                                                                         |

- **Celda abierta**: su piso tiene menos de 45 grados, no cae en una
  formación de la máscara (sus celdas más los 2 m de faldón de roca) y la
  cápsula del raider cabe parada ahí sin tocar nada. Una celda donde la
  cápsula roza el suelo o la roca de un corte es **justa**: se camina por
  ella, no cuenta como lugar donde estar.
- **Pasos**: caminar a la vecina si el desnivel es menor que el avance (en
  diagonal, si un cuerpo cabe por la esquina: la rampa de una meseta toca su
  plataforma así); caer a una celda más baja pasando sobre la cara de un
  corte (de ida solamente); el raider, saltar hasta 1.5 m; la horda, trepar
  hasta 8 m si lo que tiene delante es una cara de 60 grados o más (dos rayos
  horizontales lo comprueban). Son las reglas del barrido: no se tocan para
  hacerlo pasar.
- **Los barridos** (`Relief graph: cells=… open=… tight=… wall=… obstacle=…`
  y después): `gap faces=N ground=N rock=N` (caras entre 45 y 60 grados del
  colisionador del terreno que ninguna roca tapa, y de la roca de los cortes
  que asoma sobre el suelo), `raider open=N unreachable=N no_return=N` y
  `horde …` (celdas abiertas que el spawn no alcanza, o que no vuelven a él),
  `placement at=start|120 … on_relief=N misplaced=N raider_unreachable=N
horde_unreachable=N crowding=N` (props, POIs, 200 spawns muestreados del
  anillo y de la banda de oleadas y 2000 lugares que el director elegiría
  durante la etapa, `places=N`, muestreados con `StageLayout.exit_portal_point`
  y con el anillo de los eventos: sobre un corte, rampa o puente; enterrado
  o flotando; un POI o un lugar que el raider no alcanza; un spawn que la
  horda no alcanza; una meseta o formación a menos de 3 m de un corte; lo arma
  `ReliefPlacement`, y no cuenta como prop lo que ES el relieve: la roca de
  un corte, un puente, una formación, las estructuras del grupo
  `relief_structures` ni la vegetación del suelo, que no tiene colisión: que
  ninguna tape un paso lo dicen los barridos de alcance), `slope p95=G`
  (la medida congelada de `WorldDigest`, lejos de cortes y rampas), `rim
band=10.0 cells=N off_level=N max_off=M` (celdas que el raider o la horda
  alcanzan a menos de `rim_flat_band` de un muro; `off_level` cuenta las que
  se apartan más de 1 m del nivel del borde), `edge material=terrain
reach=M seam_max=M mesh_max=M samples=N bad=N` (el suelo de afuera tiene
  que ser la malla del `Terrain` con su material y encontrar a `height_at`
  sobre los cuatro muros a 0.1 m o menos, y la malla tiene que seguir pasado
  el muro pegada a esa función: `mesh_max` es `inf` si no sigue, y si pasa
  de 0.1 m suma uno a `bad`; `outside=none` si la arena termina en el muro) y
  `hell skipped=N interactable=N backdrop=N bodies=N pooled=N fx=N unburnt=N`
  (las mallas que el infierno no quemaría, por tipo: bajo un interactuable,
  bajo el `Backdrop` con un `StandardMaterial3D` —con otro material
  quedarían verdes y cuentan como resto—, de un cuerpo vivo, de algo que salió del pool —un
  dardo en vuelo lleva la marca `NodePool.META_OWNER`—, un efecto de un solo
  uso —una malla sin nombre ni dueño colgada directo de la arena, como las de
  `WeaponBase.spawn_fx_mesh` o el anillo de nivel de `Juice`— y el resto, que
  es lo que tiene que dar cero; la geometría que no es `MeshInstance3D` bajo
  el `Backdrop` o el bosque de afuera también cuenta como resto). El de
  infierno corre cuando el bosque de afuera avisa que terminó de armarse.
  Cada conteo distinto de cero imprime hasta cuatro
  `Relief sweep detail:` con el lugar. Un interactuable ya gastado no entra
  en la colocación (se está hundiendo), y si a los 120 s una cinemática
  tiene el mundo congelado (`WorldFreeze` saca la arena de la física) la
  colocación espera a que vuelva. **Jamás se afloja una tolerancia para
  hacerlos pasar**: cede el relieve o quien coloca.
- **El paseo**: antes del recorrido de siempre, el bot va a la zona más alta
  (la que la receta marca `top`, o la de cima más alta) y, si la receta
  tiene puentes, de una cabecera del más largo a la otra (`Probe relief:
stood on raised zone …`, `Probe relief: crossed bridge …`; un salto sobre
  el tablero sigue contando como estar en el puente, caer bajo él no); la
  carrera a la salida y un rescate pasan por delante. En el Paso de los Dos
  Montes no hay puente: su paseo se mide sin esa línea.
- **Las recetas en el harness.** `BONK_RELIEF_RECIPE=<id>` (o `<id>:reserve`)
  fuerza la receta de toda etapa del bosque; `Relief layout:` termina en
  `recipe=<id>` y `Relief pieces:` dice qué se armó (y `own=ok` si está su
  pieza propia). El gate fija una receta por soak largo (arena `massif`,
  co-op `twin`, Mythos `lake`, langosta `river`) y prueba todas en su paso
  «recetas».
- **`BONK_HOLD_AT=high|ravine|bridge`**: pone al raider en su punto y lo deja
  quieto; una **llegada** es un enemigo que apareció 3 m o más arriba o abajo
  de ese nivel y se le acercó a 3 m (y a no más de 1.5 m de altura). `Probe
hold: at=… window=A-Bs arrivals=N` por ventana de 20 s desde el segundo 10
  y `Probe hold summary: … empty_after_30=N reached=N` al salir (`reached`:
  todos los enemigos que lo alcanzaron, hayan aparecido en su nivel o no).
  Si la receta de la etapa no tiene ese lugar (un mapa sin cañón ni
  puente), lo dice en `Probe hold: at=… missing (recipe=…)` y no lo retiene.
  En `bridge` es la prueba de `ReliefLanes`: casi toda la horda nace en el
  cañón, 6 m más abajo, y tiene que subir y entrar por una cabecera. Es un soak aparte, no
  del gate; con el raider quieto, el aviso de niebla poco explorada sale y
  es esperado.

## Convenciones

- **GDScript con tipado estático** en el 100% del código (parámetros, retornos, variables con tipo, `:=` solo con tipo inferible), incluidos los `Array`/`Dictionary` tipados (`Array[Dictionary]`, `Dictionary[String, int]`). Mantenerlo: el codebase compila limpio y los soaks dependen de ello. Un `Array` sin tipar cruzando una firma tipada lanza `Invalid type in function` en runtime, no en parseo.
- **Señales y grupos, no referencias duras** entre escenas: `call_group(...)` / `get_first_node_in_group(...)` para todo acoplamiento cruzado; rutas de nodo solo dentro de la propia escena.
- **`resource_local_to_scene = true` en todo sub-recurso que se mute en runtime.** Un `[sub_resource]` de una `.tscn` es **UN objeto compartido por todas las instancias** de esa escena: mutarlo desde el script cambia el de todos los demás y se filtra a la partida siguiente. Casos ya marcados: la `CapsuleShape3D` del Player (el derrape le cambia la altura — sin la marca, derrapar encogía a toda la party), y los `ParticleProcessMaterial` de `DeathBurst`, `BloodPool` y `WhipCrack`, más el `StandardMaterial3D` de `TelegraphDisc` (se tintan por spawn). Si tu script escribe en `mesh`, `shape`, `material`, `process_material` o cualquier `SubResource("...")`, márcalo en la escena y **dilo en la cabecera del script**. Trampa aparte: un `StandardMaterial3D` **sin sombreado** (unshaded) no dibuja emisión: se ve solo `albedo_color` (el alfa es la opacidad), y Godot ni guarda ni duplica sus `emission_*`. No le pongas emisión ni en la escena ni en código.
- **Los repartos «a toda la party» cubren también a los caídos.** Un raider derribado **sale del grupo `player`** y entra en `downed_players` (`PlayerRevive.set_downed`, nodo `Revive` del Player). Un efecto permanente para la partida (boon de altar, evento de cielo, desbloqueo) que solo recorra `player` le deja al caído un déficit que nada repone. Recorre los dos grupos (`for group in ["player", "downed_players"]`, como `ChargeShrine.grant_boon`) salvo que la mecánica exija estar en pie a propósito. Dentro de un `Interactable`, la pregunta correcta es `live_players_in_range()`.
- **Cualquier cosa que actúe sobre una cámara la recibe explícitamente.** En co-op el viewport raíz **no tiene cámara activa**: las cámaras que renderizan viven en los `SubViewport` de `SplitScreen`. `get_viewport().get_camera_3d()` devuelve `null` (o la equivocada) en cuanto hay dos jugadores. Por eso `Juice.fov_kick_begin/end` reciben la cámara del deslizador, la flecha de jefe (`scripts/ui/game/boss_arrow.gd`) recibe la suya por `bind_view(camera, carrier)`, y las cámaras fuente se registran en `Juice.FEEL_CAMERA_GROUP` para que el shake llegue. `Player.view_camera()` es el accesor de la cámara propia de un raider. Nunca busques «la» cámara.
- **Los nombres de rareza son identificadores.** `Rarity.TIERS[].name` (`Common`/`Rare`/`Epic`/`Legendary`, en `scripts/systems/catalogs/rarity.gd`) llavea precios de cofre, el campo `rarity` de `ITEM_LIBRARY` y los pisos `min_rarity`: **no se traduce nunca**. Para mostrarla en pantalla, `Rarity.display_name(id)` (la tabla es `Rarity.DISPLAY_NAMES`; `UpgradePool.rarity_display` reenvía ahí) — es el único punto de traducción, y nada compara contra su resultado.
- **Español latinoamericano para todo lo visible, inglés para todo lo estructural.** La tabla es `docs/GLOSARIO.md`. En inglés y sin tocar: identificadores, ids, `node_name`, grupos, `StringName`, rutas `res://`, claves de `SaveData` y los `print()`/`push_warning()`/`push_error()`. Los marcadores de formato (`%d %s %.1f %02d %%`) conservan número y orden exactos.
- **Los comentarios y los tooltips `##` van en español (es-419)**, en presente y cortos: qué hace el código y por qué cuando no es obvio. Sin historia (números de iteración, «antes era», bugs pasados, valores viejos): eso vive en git y en `CHANGELOG.md`. Se conservan, cortos, los avisos que sostienen algo: orden de operaciones, orden de tiradas del RNG, contratos que se alcanzan por nombre, unidades y «esto tiene que coincidir con X».
- **Lo que se muestra es dueño de cómo se ve.** Un nodo que dibuja algo guarda sus colores, tamaños, tiempos y textos como `@export` en su propio script, y su escena guarda los valores que cambian por instancia. Quien lo llama pasa **significado** (un flag, un enum, un id, una fila de catálogo), nunca presentación: `Health` dice `DamagePopup.Kind.CRIT` y `DamagePopup` decide el color del crítico.
- **Valores de diseño como `@export` agrupados**, al principio del script que los usa, con `@export_group("Nombre en español")` y un tooltip `##` de una línea en español que dice qué es y su unidad (segundos, metros, píxeles, 0-1, por minuto…). `const` solo para lo que nadie ajusta (matemática, llaves, protocolo). Un script que nunca va en una escena (creado con `.new()`, o un catálogo estático) no tiene Inspector: ahí los valores son `const` con nombre en un bloque arriba, con un comentario «edita aquí».
- **Una sola fuente de verdad por valor.** Un script usado por una sola escena no lleva overrides en esa escena: el valor vive en el default del script, así editar el script siempre funciona. Los valores por instancia (la vida de cada enemigo, el scatter de cada mapa, el horario de jefes por arena, las escenas del spawner) viven en cada escena. **Nunca dejes que `_ready` pise un valor del Inspector**: si el código lo sobreescribe, editarlo en la escena no hace nada. Antes de mover un `@export` de sitio, comprueba qué `.tscn` lo overridea: las tres arenas overridean el `EnemySpawner`.
- **Cada catálogo dice en su cabecera qué campos son llaves** («NUNCA las cambies») y cuáles se pueden cambiar libremente. Los ids de personaje son `snake_case` (el lint `id_format` lo exige en todo catálogo); renombrar uno exige una fila en `SaveData.ID_ALIASES` para que los guardados viejos no lo pierdan.
- **Nada de números sueltos.** Un `0.5` repetido en dos archivos es la forma en que dos copias del mismo cálculo se separan: si es diseño, es un `@export` (regla de arriba); si no, una `const` con nombre.
- **Logs de una línea** en eventos clave — son la interfaz de verificación de los soaks headless, van **en inglés** y se conservan. Inventario actual: `Run ended:`, `Meta saved:`, `Save recovered from backup:`, `Boss spawned:`, `Boss omen:`, `Boss arena:`, `Boss lucky blocks dropped:`, `Elite chest dropped:`, `Horde:`, `Sky event:`, `Chest opened:`, `Altar charged:`, `Altar left:`, `Altar placed:`, `Demonic altar used:`, `Demonic pact:`, `Spawn skipped:`, `Stage advanced:`, `Stage sweep:`, `Stage carry:`, `Stage gate:`, `Stage boss slain:`, `Exit portal opened`, `Portal used: exit`, `Pseudo-infinite:`, `Run stages:`, `Terrain built:`, `Probe legs:`, `Greed shrine:`, `Roulette spun:`, `Spring used:`, `Portal used:`, `Portals placed:`, `Weapon evolved:`, `Weapon ascended:`, `Pet joined:`, `Secret miniboss awakened:`, `Secret boss slain:`, `Arena mask:`, `Rock formations:`, `Ground cover:`, `Start layout:`, `Daily run scored:`, `Void rescue:`, `Power-up picked:`, `Power-up dropped:`, `Star roam:`, `Flight landing:`, `Pet box opened:`, `Vendor arrived:`, `Vendor sold:`, `Time stop:`, `Immortal blocked:`, `Weather started:`, `Weather ended:`, `Disaster:`, `Event altar used:`, `Possessed spawned:`, `Possessed expired:`, `Belt bolt:`, `Saiyan aura:`, `Zenkai triggered:`, `Lucky block:`, `Relief layout:`, `Relief dressing:`, `Save path overridden:`, `Save migrated:`, `Player revived:`, `Vendor buyer:`, `Elite chest capped:`, `Graphics:`, `Skirmisher degenerate aim:`. Al crear un evento mayor, añade el tuyo con el mismo formato. Las líneas de los harness van aparte y también se conservan (`tools/verificar.sh` greppea `Probe fog:`, `Probe bounty chests:`, `Catalog lint:` y `UiProbe:`; las otras se leen a mano al revisar un soak): `Probe legs:`, `Probe fog:` (incluida su forma `Probe fog: skipped`), `Probe: run ended`, `Mask sweep:`, `Map overlay:`, `Time stop:`, `Immortal blocked:`, `HUD offset:`, `Party:`, `Party pets:`, `Points sources:`, `Catalog lint:`, `UiProbe:`, `Swap menu:`, `Saiyan boons:`, `Time stop worms:`, `Probe bounty chests:`, `Perf` (y `Perf summary:`, del `PerfMeter`), `World digest:`, `Hell skip:`, `Ground slope:`, `Relief graph:`, `Relief sweep:` (y `Relief sweep detail:`), `Probe relief:`, `Probe hold:`. `tools/verificar.sh` también greppea `Relief sweep:` y `Probe relief:`.
- **Verificar antes de dar por hecho un cambio**: `tools/verificar.sh`. Un cambio que no pasa el import o ensucia el log de un soak no está terminado.
