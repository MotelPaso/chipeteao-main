# Créditos de la música

Cada tema que suena en el juego, con su autor, su licencia y de dónde salió.
Aunque la licencia sea CC0 (no pide crédito), lo dejamos anotado. Si agregas
un tema, agrega su fila aquí.

| Tema en el juego | Archivo | Título original | Autor | Licencia | Enlace |
| --- | --- | --- | --- | --- | --- |
| Menú (todas las pantallas fuera de la partida) | `assets/audio/music/menu_theme.ogg` | Peace At Last (Loop) | Trex0n | CC0 | https://opengameart.org/content/peace-at-last-loop |
| Nivel 1, Bosque Hueco (`hollow_woods`) | `assets/audio/music/stage_hollow_woods.ogg` | Forest Stage | MintoDog | CC0 | https://opengameart.org/node/168830 |
| Nivel 2, Dunas de Ceniza (`ash_dunes`) | `assets/audio/music/stage_ash_dunes.ogg` | Desert Loop | iamoneabe | CC0 | https://opengameart.org/content/desert-loop |

La Ciénaga Lóbrega (`gloomfen`) todavía no tiene tema y suena en silencio.

## Cómo se prepararon

Los tres archivos se pasaron a Ogg Vorbis (calidad 6) con ffmpeg, con un
limitador para que los picos no pasen de 0 dBFS. Los temas de mapa quedan
igualados con las canciones de jefe: −12,5 LUFS integrados.

- **Menú.** El wav original dura 96,000 s y el bucle no tiene hueco: no se
  recortó nada. Es un tema tranquilo y muy suave (−22,9 LUFS): se subió
  8,6 dB, hasta −15 LUFS, a propósito más bajo que los de mapa para que el
  limitador apenas lo toque (menos del 0,2 % del tema) y conserve su
  dinámica.
- **Bosque Hueco.** El mp3 suma silencio de códec al principio y al final; al
  decodificarlo sin ese relleno queda en 55,579 s, 88 tiempos exactos a
  95 BPM, sin nada más que recortar.
- **Dunas de Ceniza.** Lo mismo con el mp3: queda en 64,000 s exactos. La
  unión del final con el principio se suavizó en los últimos 6 ms para que
  no se oiga un clic.
