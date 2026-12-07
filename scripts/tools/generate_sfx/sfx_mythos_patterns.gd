class_name SfxMythosPatterns
extends SfxMythos
## Recetas de los sonidos de los ataques de PATRONES de Mythos (Corona,
## Telón, Espiral, dardos, Rayo solar y Juicio), para el sintetizador de
## efectos (scripts/tools/generate_sfx.gd). Usa las mismas piezas que
## SfxMythos (golpe grave, cuerpo de ruido, chasquido, brasas, cola): cada
## capa se lleva a pico 1 antes de mezclarla, así el número que la acompaña es
## cuánto pesa en la mezcla. Las semillas del ruido son fijas.


# --- Corona -------------------------------------------------------------------------

## Carga de la Corona: un sol que se arma sobre su cabeza. Un zumbido grave
## parejo y, encima, un brillo y un aire que suben y se aclaran.
static func corona_charge() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.0)
	var hum := SfxDsp.tone(1.0, 55.0, 82.0, SfxDsp.Wave.SAW, 0.8)
	SfxDsp.mix_at(hum, SfxDsp.tone(1.0, 55.0, 82.0, SfxDsp.Wave.SINE, 0.8), 0.0, 1.5)
	hum = SfxDsp.lowpass(hum, 260.0, 520.0)
	SfxDsp.tremolo(hum, 7.0, 0.3)
	SfxDsp.fade_in(hum, 0.15)
	_layer(out, hum, 0.0, 0.2)
	var rise := SfxDsp.silence(1.0)
	var shimmer := SfxDsp.tone(1.0, 880.0, 1760.0, SfxDsp.Wave.SINE, 1.4)
	SfxDsp.mix_at(shimmer, SfxDsp.tone(1.0, 1324.0, 2650.0, SfxDsp.Wave.TRIANGLE, 1.4), 0.0, 0.5)
	SfxDsp.tremolo(shimmer, 13.0, 0.6)
	_layer(rise, shimmer, 0.0, 0.5)
	_layer(rise, _whoosh(1.0, 1101, 400.0, 1500.0, 6000.0, 2.0), 0.0, 1.0)
	SfxDsp.swell(rise, 1.5)
	_layer(out, rise, 0.0, 1.0)
	SfxDsp.fade_out(out, 0.04)
	SfxDsp.normalize(out, 0.8)
	return out


## Cada anillo de orbes de la Corona: un florecer de fuego. Golpe grave suave,
## campana corta y un soplo que se abre. Suena hasta ocho veces seguidas, así
## que no lleva chasquido ni agudos que cansen.
static func corona_ring() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.45)
	_layer(out, _thump(0.3, 120.0, 48.0, 0.08), 0.0, 1.0)
	var bloom := _whoosh(0.45, 1111, 300.0, 1100.0, 2000.0, 1.2)
	SfxDsp.fade_in(bloom, 0.03)
	SfxDsp.exp_decay(bloom, 0.13)
	SfxDsp.fade_out(bloom, 0.05)
	_layer(out, bloom, 0.0, 0.9)
	_layer(out, SfxDsp.chime(0.44, 784.0, 0.1), 0.01, 0.16)
	_layer(out, SfxDsp.chime(0.44, 1174.7, 0.08), 0.01, 0.08)
	return _finish(out, 0.25, 0.15, 0.8)


# --- Telón --------------------------------------------------------------------------

## Telón: Mythos recorre el borde de la arena dejando una pared de orbes. Un
## soplo que pasa volando y sube, con rugido de llama y chisporroteo.
static func curtain_lay() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.75)
	_layer(out, _whoosh(0.75, 1121, 500.0, 1700.0, 3800.0, 1.8), 0.0, 1.0)
	_layer(out, _roar(0.75, 1122, 400.0, 2200.0, 1300.0, 20.0, 0.4), 0.0, 0.5)
	var rumble := SfxDsp.lowpass(SfxDsp.tone(0.75, 65.0, 105.0, SfxDsp.Wave.SAW), 300.0, 300.0)
	_layer(out, rumble, 0.0, 0.35)
	_layer(out, _embers(0.7, 1123, 70.0, 1.5), 0.03, 0.3)
	SfxDsp.swell(out, 1.3)
	SfxDsp.fade_out(out, 0.08)
	return _finish(out, 0.15, 0.12, 0.85)


## La pared del Telón empieza a barrer: una oleada grave que crece, un rugido
## hondo y un siseo encima.
static func curtain_go() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.0)
	_layer(out, _roar(1.0, 1131, 200.0, 900.0, 1300.0, 8.0, 0.35), 0.0, 1.0)
	_layer(out, SfxDsp.tone(1.0, 36.0, 58.0, SfxDsp.Wave.SINE, 0.7), 0.0, 0.3)
	var growl := SfxDsp.lowpass(SfxDsp.tone(1.0, 45.0, 70.0, SfxDsp.Wave.SAW, 0.7), 240.0, 240.0)
	_layer(out, growl, 0.0, 0.35)
	_layer(out, SfxDsp.highpass(SfxDsp.noise(1.0, SfxDsp.rng(1132)), 4000.0, 4000.0), 0.0, 0.22)
	SfxDsp.adsr(out, 0.55, 0.15, 0.85, 0.3)
	return _finish(out, 0.2, 0.18, 0.9)


# --- Espiral y dardos ---------------------------------------------------------------

## Cada pulso de la Espiral: un destello que gira, suave. Suena cada ~0,9 s
## durante varios segundos, así que va bajito y sin golpe.
static func spiral_pulse() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.5)
	var sparkle := _whoosh(0.5, 1141, 2400.0, 4200.0, 3000.0, 4.0)
	SfxDsp.tremolo(sparkle, 16.0, 0.75)
	_layer(out, sparkle, 0.0, 0.8)
	var glint := SfxDsp.tone(0.5, 1320.0, 1480.0, SfxDsp.Wave.SINE)
	SfxDsp.tremolo(glint, 16.0, 0.75)
	_layer(out, glint, 0.0, 0.18)
	_layer(out, _whoosh(0.5, 1142, 400.0, 900.0, 600.0, 2.0), 0.0, 0.4)
	SfxDsp.adsr(out, 0.08, 0.12, 0.55, 0.28)
	_layer(out, _thump(0.2, 150.0, 85.0, 0.05), 0.0, 0.25)
	SfxDsp.fade_in(out, 0.008)
	SfxDsp.fade_out(out, 0.03)
	SfxDsp.normalize(out, 0.6)
	return out


## Abanico de dardos: cuatro escupidas cortas y filosas, una tras otra.
static func dart_volley() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.35)
	for i in 4:
		var at := 0.055 * float(i)
		var spit := _whoosh(0.08, 1151 + i, 3600.0 - 300.0 * float(i), 5200.0, 1800.0, 2.0)
		SfxDsp.fade_in(spit, 0.001)
		SfxDsp.exp_decay(spit, 0.014)
		SfxDsp.fade_out(spit, 0.01)
		_layer(out, spit, at, 0.9)
		_layer(out, _crack(0.03, 1161 + i, 0.004), at, 0.35)
		_layer(out, _thump(0.06, 280.0, 150.0, 0.015), at, 0.3)
	_glue(out)
	SfxDsp.fade_out(out, 0.04)
	SfxDsp.normalize(out, 0.75)
	return out


# --- Rayo solar ---------------------------------------------------------------------

## Aviso del Rayo solar: un zumbido enfocado que sube de tono y se aclara,
## con una toma de aire que crece.
static func sunbeam_charge() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.3)
	var hum := SfxDsp.tone(1.3, 90.0, 180.0, SfxDsp.Wave.SAW, 1.5)
	SfxDsp.mix_at(hum, SfxDsp.tone(1.3, 135.4, 270.6, SfxDsp.Wave.SAW, 1.5), 0.0, 0.6)
	hum = SfxDsp.lowpass(hum, 300.0, 2400.0)
	SfxDsp.tremolo(hum, 11.0, 0.25)
	_layer(out, hum, 0.0, 0.75)
	_layer(out, SfxDsp.tone(1.3, 440.0, 880.0, SfxDsp.Wave.SINE, 1.5), 0.0, 0.15)
	var intake := _whoosh(1.3, 1171, 500.0, 1300.0, 3400.0, 1.5)
	SfxDsp.swell(intake, 2.2)
	_layer(out, intake, 0.0, 0.8)
	SfxDsp.swell(out, 1.2)
	_glue(out)
	SfxDsp.fade_out(out, 0.03)
	SfxDsp.normalize(out, 0.8)
	return out


## Disparo del Rayo solar: un chasquido y un golpe, y después el rayo que ruge
## parejo y late despacio, con cola larga. Suena al disparar y al dar la vuelta.
static func sunbeam_fire() -> PackedFloat32Array:
	var out := SfxDsp.silence(2.1)
	var body := SfxDsp.silence(2.1)
	_layer(body, _roar(2.1, 1181, 900.0, 2600.0, 1500.0, 0.0, 0.0), 0.0, 1.0)
	var core := SfxDsp.tone(2.1, 112.0, 104.0, SfxDsp.Wave.SAW)
	SfxDsp.mix_at(core, SfxDsp.tone(2.1, 168.5, 156.5, SfxDsp.Wave.SAW), 0.0, 0.5)
	_layer(body, SfxDsp.lowpass(core, 900.0, 700.0), 0.0, 0.4)
	_layer(body, SfxDsp.highpass(SfxDsp.noise(2.1, SfxDsp.rng(1182)), 4000.0, 4000.0), 0.0, 0.12)
	SfxDsp.tremolo(body, 2.5, 0.35)
	SfxDsp.adsr(body, 0.03, 0.3, 0.75, 0.7)
	_layer(out, body, 0.0, 1.0)
	_layer(out, _thump(0.5, 130.0, 45.0, 0.12), 0.0, 0.8)
	_layer(out, _crack(0.08, 1183, 0.012), 0.0, 0.55)
	return _finish(out, 0.7, 0.22, 0.9)


# --- Juicio -------------------------------------------------------------------------

## Aviso del Juicio: un tañido grave y ominoso y un tic que se acelera y sube.
static func judgement_warn() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.75)
	var toll := SfxDsp.chime(0.75, 98.0, 0.3)
	# 2,75 y 5,4 veces la fundamental: parciales desafinados, los de una campana.
	SfxDsp.mix_at(toll, SfxDsp.chime(0.75, 269.5, 0.15), 0.0, 0.5)
	SfxDsp.mix_at(toll, SfxDsp.chime(0.75, 529.2, 0.1), 0.0, 0.2)
	_layer(out, toll, 0.0, 1.0)
	_layer(out, _thump(0.3, 90.0, 49.0, 0.1), 0.0, 0.5)
	for i in 6:
		# Raíz cuadrada: los tics se juntan hacia el final.
		var at := 0.22 + 0.48 * sqrt(float(i) / 5.0)
		_layer(out, SfxDsp.chime(0.05, 1400.0 + 260.0 * float(i), 0.008), at,
				0.18 + 0.05 * float(i))
	return _finish(out, 0.25, 0.25, 0.85)


## Erupción del Juicio: el golpe más grande de la pelea. Chasquido, un trueno
## que cae hasta el subgrave, una explosión de todo el espectro, columnas de
## fuego que suben, escombros que crepitan y cola de reverberación.
static func judgement_burst() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.0)
	_layer(out, _crack(0.1, 1191, 0.015), 0.0, 0.6)
	_layer(out, _thump(1.0, 110.0, 24.0, 0.28), 0.0, 1.0)
	_layer(out, _boom(1.0, 1192, 8000.0, 150.0, 0.2, 2.5), 0.0, 1.0)
	var columns := _roar(0.9, 1193, 1500.0, 3200.0, 600.0, 18.0, 0.4)
	SfxDsp.fade_in(columns, 0.04)
	SfxDsp.exp_decay(columns, 0.3)
	SfxDsp.fade_out(columns, 0.1)
	_layer(out, columns, 0.03, 0.55)
	var debris := SfxDsp.lowpass(SfxDsp.crackle(0.9, SfxDsp.rng(1194), 55.0, 0.008), 4000.0, 700.0)
	SfxDsp.exp_decay(debris, 0.4)
	SfxDsp.fade_out(debris, 0.15)
	_layer(out, debris, 0.06, 0.45)
	var embers := _embers(0.85, 1195, 40.0, 0.35)
	SfxDsp.fade_out(embers, 0.15)
	_layer(out, embers, 0.1, 0.25)
	return _finish(out, 0.6, 0.3, 0.95)
