# Rendimiento: la meta de 240 FPS en 4K nativo

Meta pedida: **240 FPS estables** (cada frame en 4.17 ms o menos), **4K nativo**
(con 4 jugadores, 4 vistas de 1920x1080), **horda grande** y **4 jugadores**.

Máquina: portátil con RTX 4060 Laptop, i7-13700H (14 núcleos), 64 GB, monitor
Samsung Odyssey OLED G8 G80SH (3840x2160 a 240 Hz). Godot 4.7 (binario del
editor), Forward+, Vulkan, física Jolt a 48 Hz.

## Cómo se midió

- `tools/BenchRendimiento.tscn` juega la misma partida (el bot del soak, semilla
  fija) y mide el tiempo real de cada frame, la GPU de cada vista y el paso de
  física. Con `--fixed-fps 240` cada frame avanza 1/240 s de partida, como una
  partida real a 240 FPS: la física de 48 Hz cae en uno de cada cinco frames.
- Horda grande = el tope del juego (240 vivos), sostenida con la horda
  inmortal del benchmark (`BONK_BENCH_IMMORTAL=1`), así cada corrida mide la
  misma carga.
- «Antes» corre en una copia del código original (commit `06e8573`) y
  «después» en el código nuevo, intercalados.
- El monitor topa la presentación en 240 Hz aunque el vsync esté apagado:
  ningún frame baja de 4.17 ms en pantalla. Por eso el costo real se lee en el
  tiempo de GPU por vista y en el paso de física.

## Antes y después (4 jugadores, 4K nativo, ~250 enemigos, ritmo de 240 FPS)

| | Antes | Después |
|---|---|---|
| ms por frame (FPS) | 23.0 (43) | 16.3 (61) |
| p50 | 20.0 ms | 13.5 ms |
| 1 % bajo | 23 FPS | 28 FPS |
| GPU | 18.3 ms | 11.9 ms |
| CPU del render | 9.0 ms | 5.9 ms |
| Draw calls | 12 755 | 5 072 |
| Triángulos | 52 M | 12.8 M |

(Medido antes de aligerar a Caballerita, el raider por defecto: ver abajo.)

Con todo integrado (rendimiento + monitor + ramas de Andrés y Matías), otra
corrida intercalada con el original, misma carga:

| | Original | Integrado |
|---|---|---|
| ms por frame | 19.1 | 17.7 |
| GPU | 12.2 ms | 9.2 ms |
| CPU del render | 7.0 ms | 5.9 ms |
| Draw calls | 8 021 | 4 183 |
| Triángulos | 28.3 M | 7.8 M |
| Paso de física | 15.9 ms | 15.8 ms |

Entre corridas el promedio varía ~15 % (la partida diverge); lo estable es la
GPU, los draws y los triángulos. El frame queda limitado por el paso de física.

## Qué cambió

1. **Sombras de la horda**: los enemigos comunes ya no proyectan la sombra del
   sol (cada una se redibujaba en cada corte del sol y en cada vista: unas 8000
   de las ~11 000 llamadas de dibujo por frame). Un disco suave bajo sus pies
   (`HordeShadows`, una sola MultiMesh) la reemplaza. Los jefes la conservan.
2. **Oleadas por tandas**: una oleada de horda creaba ~49 enemigos en el mismo
   frame; ahora salen 6 por tick de física.
3. **Poses de zombi**: cada esqueleto recalcula su pose a lo más 60 veces por
   segundo, repartido entre la horda, cuando el juego va a más de 75 FPS.
4. **Radio de golpe en caché** (se pedía ~380 veces por frame).
5. **Caballerita y Chupacabras livianos**: los cuerpos viejos de IA traían
   501 340 y 411 044 triángulos; ahora usan los modelos animados de Matías,
   de 35 394 y 28 000. Caballerita es el raider por defecto.
   `scripts/tools/aligerar_modelo.gd` queda para el próximo cuerpo estático
   pesado.
6. **Vulkan en Windows**: D3D12 (necesario para HDR) costaba ~13 % por frame
   con 4 jugadores.

## El piso: por qué 240 FPS estables no se alcanzan

`tools/PisoHorda.tscn` arma el juego **mínimo** con la carga pedida: suelo
plano, 240 zombis reales (malla, esqueleto y caminata) que persiguen a 4
puntos, 4 vistas de 1920x1080, renderer Mobile, sin sombras ni MSAA. Sin
mapa, sin HUD, sin armas, sin IA. Todo juego con esa horda cuesta al menos eso.

| Variante (ritmo de 240 FPS) | Resultado |
|---|---|
| 4 vistas vacías | 240 FPS (tope del monitor) |
| 240 zombis animados, **sin cuerpo físico** | 240 FPS, 100 % de frames a tiempo |
| 240 `CharacterBody3D` quietos, sin modelo ni script | **4.70 ms por tick de física** |
| Los mismos con el modelo del zombi | 5.4–5.6 ms por tick |
| Los mismos sin chocar con nada (máscara 0) | 2.1 ms por tick |
| 240 cuerpos moviéndose con `move_and_slide` | 5.5 ms por tick; 20 % de frames a ~9.5 ms |

La física corre a 48 Hz: a 240 FPS uno de cada cinco frames lleva el tick
entero, y tiene que terminar en 4.17 ms junto con todo lo demás. **Solo Jolt,
con 240 cuerpos cinemáticos quietos y sin una línea del juego, ya tarda 4.7 ms.**
Mientras cada enemigo sea un `CharacterBody3D` (así está construido todo el
combate: armas y proyectiles los detectan como cuerpos físicos), ese frame no
llega. Descartado con mediciones:

- Ajustes de Jolt (eliminación mejorada de bordes, sueño): 5.2–5.6 ms igual.
- Física en hilo aparte: el hilo principal espera el paso igual (8.9 vs 9.1 ms).
- GodotPhysics3D en vez de Jolt: peor (12.8 ms por frame con los cuerpos quietos).
- Renderer Mobile: baja la GPU (3.1 vs 4.5 ms con todo apagado), no la física.
- Render en hilo separado: experimental en 4.7, con errores y más lento (51 ms).

Pisos del render (partida congelada, cero simulación, 4 vistas 4K nativas):

| Qué se dibuja | GPU (Forward+) | GPU (Mobile) |
|---|---|---|
| Motor vacío con el ambiente del Bosque Hueco | 1.3 ms | — |
| Mapa + 240 enemigos, sin sombras, MSAA, luces, niebla ni borde | 4.48 ms | 3.12 ms |
| Solo el mapa, igual de pelado | 3.25 ms | 2.39 ms |

**Conclusión**: en esta máquina, con Godot 4.7, 240 FPS estables con 240
enemigos y 4 jugadores en 4K nativo son imposibles mientras cada enemigo sea
un cuerpo físico: el paso de física solo ya supera el frame. Lo único que lo
permitiría es reescribir la horda sin un cuerpo de física por enemigo
(posiciones como datos, dibujo instanciado y golpes por grilla): el piso sin
cuerpos sí corre a 240 FPS. Es una reescritura de enemigos, armas y
proyectiles.

## Reproducir

```
godot --fixed-fps 240 --path . res://tools/BenchRendimiento.tscn
```
con `BONK_BENCH_FPS=240 BONK_BENCH_PLAYERS=4 BONK_BENCH_NATIVE=1
BONK_BENCH_BOOST=40 BONK_BENCH_IMMORTAL=1 BONK_BENCH_FAST_WARMUP=1` (ver la
cabecera de `tools/bench_rendimiento.gd`). El piso: `tools/PisoHorda.tscn`
con las variables de `tools/piso_horda.gd`.
