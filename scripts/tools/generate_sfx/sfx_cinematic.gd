class_name SfxCinematic
extends RefCounted
## Recetas de los sonidos de las CINEMÁTICAS de jefe, para el sintetizador de
## efectos (scripts/tools/generate_sfx.gd, que escribe un wav por cada una):
## el suelo que se moja antes del rapto, la caída por el vórtice de agua, el
## túnel de fuego que se lleva al equipo, el gran golpe de una llegada y el
## cartel que cae como un sello. Cada capa se lleva a pico 1 antes de
## mezclarla, así el número que la acompaña es cuánto pesa en la mezcla. Las
## semillas del ruido son fijas: volver a correrlo da lo mismo.


## El suelo se moja bajo el equipo: una gota grave y un chapoteo apagado.
static func drip() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.55)
	_layer(out, _thump(0.4, 190.0, 62.0, 0.07), 0.0, 1.0)
	var plop := SfxDsp.bandpass(SfxDsp.noise(0.3, SfxDsp.rng(2001)), 900.0, 420.0, 260.0, 2.2)
	SfxDsp.adsr(plop, 0.01, 0.08, 0.3, 0.18)
	_layer(out, plop, 0.01, 0.5)
	var beads := SfxDsp.lowpass(SfxDsp.crackle(0.35, SfxDsp.rng(2002), 14.0, 0.012),
			1800.0, 700.0)
	_layer(out, beads, 0.1, 0.22)
	return _finish(out, 0.5, 0.3, 0.6)


## La caída por el vórtice: agua que gira y se va hacia lo grave, con un tono
## que cae y burbujas, y que al final se apaga de golpe.
static func dive() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.25)
	var rush := SfxDsp.lowpass(SfxDsp.noise(1.25, SfxDsp.rng(2011)), 5200.0, 260.0)
	SfxDsp.tremolo(rush, 9.0, 0.45)
	SfxDsp.adsr(rush, 0.05, 0.3, 0.75, 0.35)
	_layer(out, rush, 0.0, 1.0)
	var pull := SfxDsp.bandpass(SfxDsp.noise(1.1, SfxDsp.rng(2012)), 2400.0, 800.0, 180.0, 2.6)
	SfxDsp.adsr(pull, 0.1, 0.3, 0.6, 0.3)
	_layer(out, pull, 0.0, 0.55)
	_layer(out, SfxDsp.tone(1.2, 170.0, 34.0, SfxDsp.Wave.SINE, 0.7), 0.0, 0.8)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(1.0, SfxDsp.rng(2013), 30.0, 0.016),
			2000.0, 500.0)
	_layer(out, bubbles, 0.15, 0.35)
	SfxDsp.fade_out(out, 0.18)
	return _finish(out, 0.5, 0.25, 0.9)


## El túnel de fuego que se lleva al equipo: llamas que rugen cada vez más
## agudas sobre un tono que sube, con chispas.
static func fire_rush() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.4)
	var roar := SfxDsp.bandpass(SfxDsp.noise(1.4, SfxDsp.rng(2041)), 260.0, 900.0, 2600.0, 1.3)
	SfxDsp.flutter(roar, SfxDsp.rng(2042), 22.0, 0.5)
	SfxDsp.adsr(roar, 0.08, 0.3, 0.8, 0.3)
	_layer(out, roar, 0.0, 1.0)
	var body := SfxDsp.lowpass(SfxDsp.noise(1.4, SfxDsp.rng(2043)), 300.0, 700.0)
	SfxDsp.flutter(body, SfxDsp.rng(2044), 14.0, 0.4)
	_layer(out, body, 0.0, 0.7)
	_layer(out, SfxDsp.tone(1.3, 52.0, 150.0, SfxDsp.Wave.SINE, 1.4), 0.0, 0.6)
	var sparks := SfxDsp.highpass(SfxDsp.crackle(1.2, SfxDsp.rng(2045), 40.0, 0.006),
			3000.0, 3000.0)
	_layer(out, sparks, 0.1, 0.25)
	SfxDsp.fade_out(out, 0.15)
	return _finish(out, 0.5, 0.22, 0.9)


## El gran golpe de una llegada (la langosta que sale de la arena, el fénix
## que cae sobre el ídolo): un chasquido, el golpe, un subgrave largo debajo y
## escombros que caen después.
static func boom() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.7)
	_layer(out, _thump(1.4, 120.0, 34.0, 0.2), 0.0, 1.0)
	_layer(out, _thump(1.6, 58.0, 26.0, 0.45), 0.0, 0.9)
	var crack := SfxDsp.noise(0.05, SfxDsp.rng(2021))
	SfxDsp.exp_decay(crack, 0.008)
	_layer(out, crack, 0.0, 0.8)
	var blast := SfxDsp.lowpass(SfxDsp.noise(1.2, SfxDsp.rng(2022)), 3800.0, 160.0)
	SfxDsp.adsr(blast, 0.005, 0.25, 0.3, 0.7)
	_layer(out, blast, 0.0, 0.85)
	var rubble := SfxDsp.lowpass(SfxDsp.crackle(1.0, SfxDsp.rng(2023), 26.0, 0.02),
			1600.0, 500.0)
	_layer(out, rubble, 0.2, 0.3)
	SfxDsp.normalize(out, 1.0)
	SfxDsp.saturate(out, 1.7)
	return _finish(out, 0.9, 0.3, 0.97)


## El cartel con el nombre del jefe cae como un sello: un golpe seco, un
## bronce grave y corto, y un brillo arriba.
static func title_stamp() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.1)
	_layer(out, _thump(0.5, 150.0, 48.0, 0.07), 0.0, 1.0)
	var click := SfxDsp.noise(0.03, SfxDsp.rng(2031))
	SfxDsp.exp_decay(click, 0.004)
	_layer(out, click, 0.0, 0.8)
	# El bronce: sierras a la octava y a la quinta, filtradas, que se cierran rápido.
	var brass := SfxDsp.silence(0.9)
	var voices: Array[Vector2] = [Vector2(55.0, 1.0), Vector2(82.4, 0.7), Vector2(110.0, 0.6),
			Vector2(164.8, 0.35)]
	for voice: Vector2 in voices:
		SfxDsp.mix_at(brass, SfxDsp.tone(0.9, voice.x, voice.x * 0.985, SfxDsp.Wave.SAW), 0.0,
				voice.y)
	brass = SfxDsp.lowpass(brass, 1400.0, 260.0)
	SfxDsp.adsr(brass, 0.012, 0.2, 0.45, 0.5)
	SfxDsp.normalize(brass, 1.0)
	SfxDsp.saturate(brass, 2.2)
	_layer(out, brass, 0.0, 0.8)
	_layer(out, SfxDsp.chime(0.8, 660.0, 0.16), 0.02, 0.22)
	_layer(out, SfxDsp.chime(0.8, 990.0, 0.12), 0.02, 0.14)
	return _finish(out, 0.7, 0.28, 0.9)


# --- bloques ------------------------------------------------------------------------

## Suma `src` (llevada a pico 1) a `dst` desde el segundo `at`, con peso `weight`.
static func _layer(dst: PackedFloat32Array, src: PackedFloat32Array, at: float,
		weight: float) -> void:
	SfxDsp.normalize(src, 1.0)
	SfxDsp.mix_at(dst, src, at, weight)


## Cierra una receta: le da `tail` segundos de cola de reverberación (con
## `wet` de eco) y la deja a pico `peak`.
static func _finish(out: PackedFloat32Array, tail: float, wet: float,
		peak: float) -> PackedFloat32Array:
	SfxDsp.normalize(out, 1.0)
	var spaced := SfxDsp.reverb(out, tail, wet)
	SfxDsp.fade_out(spaced, minf(tail, 0.3))
	SfxDsp.normalize(spaced, peak)
	return spaced


## Golpe grave: un seno que cae de f0 a f1 y se apaga a la mitad cada `half_life`.
static func _thump(seconds: float, f0: float, f1: float, half_life: float) -> PackedFloat32Array:
	var out := SfxDsp.tone(seconds, f0, f1, SfxDsp.Wave.SINE, 0.5)
	SfxDsp.exp_decay(out, half_life)
	SfxDsp.fade_in(out, 0.002)
	SfxDsp.fade_out(out, 0.02)
	return out
