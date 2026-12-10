class_name SfxMythosRite
extends SfxMythos
## Recetas de los sonidos de las plumas solares y del Rito del sol de Mythos,
## para el sintetizador de efectos (scripts/tools/generate_sfx.gd). Las plumas,
## los sellos, el golpe solar y la ruptura del rito son del jugador: dorados,
## claros y consonantes. Solo la carga del rito es del jefe y amenaza. Usa las
## mismas piezas que SfxMythos: cada capa se lleva a pico 1 antes de mezclarla,
## así el número que la acompaña es cuánto pesa en la mezcla. Las semillas del
## ruido son fijas.

## Notas (Hz) de las campanas doradas: Mi6 y Si6 para la pluma; un acorde de
## Do mayor para el sello y uno de Re mayor para el golpe solar.
const FEATHER_NOTES: Array[float] = [1318.5, 1975.5]
const SEAL_CHORD: Array[float] = [523.25, 659.25, 783.99, 1046.5]
const STRIKE_CHORD: Array[float] = [587.33, 739.99, 880.0, 1174.66, 1760.0]
## Parciales desafinados (Hz) de la ruptura: ninguno cae en una escala, así
## suena a vidrio que se rompe y no a campana.
const SHATTER_PARTIALS: Array[float] = [1650.0, 2213.0, 2790.0, 3371.0, 4120.0]


# --- Plumas solares -----------------------------------------------------------------

## Pluma solar recogida: dos campanitas que suben una quinta (Mi6 y Si6), con un
## soplo corto de aire que sube debajo. Suena hasta cinco veces seguidas: sin
## golpe, sin agudos duros y casi sin cola.
static func sun_feather() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.3)
	var air := _whoosh(0.13, 1201, 1200.0, 2400.0, 4200.0, 1.5)
	SfxDsp.fade_in(air, 0.04)
	SfxDsp.fade_out(air, 0.06)
	_layer(out, air, 0.0, 0.3)
	_layer(out, SfxDsp.chime(0.26, FEATHER_NOTES[0], 0.05), 0.005, 0.8)
	_layer(out, SfxDsp.chime(0.23, FEATHER_NOTES[1], 0.06), 0.07, 0.7)
	# Una octava abajo de la primera nota: le da tibieza y la aleja de una gema.
	_layer(out, SfxDsp.chime(0.2, FEATHER_NOTES[0] * 0.5, 0.04), 0.005, 0.25)
	_layer(out, _crack(0.01, 1202, 0.0015), 0.0, 0.05)
	var clean := SfxDsp.highpass(out, DC_CUT_HZ, DC_CUT_HZ)
	var spaced := SfxDsp.reverb(clean, 0.06, 0.1)
	SfxDsp.fade_out(spaced, 0.04)
	SfxDsp.normalize(spaced, 0.7)
	return spaced


## Golpe solar: un rayo dorado cae del cielo sobre el jefe. Un soplo agudo que
## baja muy rápido y, al pegar, golpe hondo, racimo de campanas en Re mayor,
## chasquido limpio y un brillo que titila y se apaga. Tonal, no una explosión.
static func solar_strike() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.0)
	var fall := _whoosh(0.13, 1221, 6500.0, 3200.0, 1000.0, 2.5)
	SfxDsp.fade_in(fall, 0.015)
	SfxDsp.swell(fall, 1.2)
	_layer(out, fall, 0.0, 0.55)
	var hit := 0.12
	_layer(out, _thump(0.8, 125.0, 38.0, 0.17), hit, 1.0)
	_layer(out, _crack(0.06, 1222, 0.009), hit, 0.45)
	var bells := SfxDsp.silence(0.88)
	for i in STRIKE_CHORD.size():
		var half_life := 0.34 - 0.04 * float(i)
		SfxDsp.mix_at(bells, SfxDsp.chime(0.88, STRIKE_CHORD[i], half_life), 0.0,
				1.0 - 0.13 * float(i))
	_layer(out, bells, hit, 0.75)
	var shimmer := SfxDsp.tone(0.85, 2349.3, 2349.3, SfxDsp.Wave.SINE)
	SfxDsp.mix_at(shimmer, SfxDsp.tone(0.85, 2960.0, 2960.0, SfxDsp.Wave.SINE), 0.0, 0.6)
	SfxDsp.tremolo(shimmer, 9.0, 0.7)
	SfxDsp.exp_decay(shimmer, 0.22)
	SfxDsp.fade_in(shimmer, 0.03)
	SfxDsp.fade_out(shimmer, 0.05)
	_layer(out, shimmer, hit + 0.02, 0.18)
	var glow := _whoosh(0.8, 1223, 3200.0, 2000.0, 1200.0, 1.0)
	SfxDsp.exp_decay(glow, 0.14)
	SfxDsp.fade_in(glow, 0.003)
	SfxDsp.fade_out(glow, 0.05)
	_layer(out, glow, hit, 0.3)
	return _finish(out, 0.4, 0.22, 0.92)


# --- Rito del sol -------------------------------------------------------------------

## Sello encendido: un soplo corto que sube y cae en un acorde de Do mayor de
## campanas, con un golpe grave suave debajo. Es el «quedó trabado».
static func sun_seal() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.55)
	var rise := _whoosh(0.16, 1211, 500.0, 1500.0, 4000.0, 2.0)
	SfxDsp.swell(rise, 1.5)
	_layer(out, rise, 0.0, 0.55)
	var land := 0.15
	_layer(out, _thump(0.3, 110.0, 55.0, 0.07), land, 0.6)
	var chord := SfxDsp.silence(0.4)
	for i in SEAL_CHORD.size():
		SfxDsp.mix_at(chord, SfxDsp.chime(0.4, SEAL_CHORD[i], 0.13), 0.0, 1.0 - 0.15 * float(i))
	_layer(out, chord, land, 0.8)
	_layer(out, _crack(0.02, 1212, 0.003), land, 0.08)
	return _finish(out, 0.2, 0.18, 0.85)


## Carga del rito: Mythos empieza a juntar la supernova. Un zumbido grave
## desafinado que crece, ruido filtrado que sube y un latido que se acelera.
## Termina sin resolver y se apaga al final: la carga sigue con otras capas.
static func rite_charge() -> PackedFloat32Array:
	var length := 3.0
	var out := SfxDsp.silence(length)
	# Mi1 y Fa1 juntos: medio tono de distancia, laten y se ensucian.
	var drone := SfxDsp.tone(length, 41.2, 49.0, SfxDsp.Wave.SAW, 1.5)
	SfxDsp.mix_at(drone, SfxDsp.tone(length, 43.65, 52.0, SfxDsp.Wave.SAW, 1.5), 0.0, 0.8)
	SfxDsp.mix_at(drone, SfxDsp.tone(length, 58.3, 69.3, SfxDsp.Wave.SAW, 1.5), 0.0, 0.3)
	drone = SfxDsp.lowpass(drone, 150.0, 700.0)
	SfxDsp.mix_at(drone, SfxDsp.tone(length, 41.2, 49.0, SfxDsp.Wave.SINE, 1.5), 0.0, 0.6)
	SfxDsp.swell(drone, 1.0)
	_layer(out, drone, 0.0, 1.0)
	var hiss := _whoosh(length, 1231, 200.0, 600.0, 2600.0, 1.5)
	SfxDsp.swell(hiss, 2.0)
	_layer(out, hiss, 0.0, 0.55)
	var at := 0.15
	var gap := 0.6
	while at < length - 0.3:
		var gain := 0.25 + 0.5 * at / length
		_layer(out, _thump(0.22, 75.0, 40.0, 0.05), at, gain)
		at += gap
		gap = maxf(gap * 0.82, 0.12)
	var clean := SfxDsp.highpass(out, DC_CUT_HZ, DC_CUT_HZ)
	_glue(clean)
	SfxDsp.fade_out(clean, 0.25)
	SfxDsp.normalize(clean, 0.85)
	return clean


## Rito roto: la guardia de Mythos estalla y él cae al suelo. Un estallido de
## vidrio (chisporroteo denso y campanitas desafinadas), un quejido que baja en
## medio segundo y un golpe de cuerpo pesado a los 0,45 s.
static func rite_break() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.9)
	var shards := SfxDsp.highpass(SfxDsp.crackle(0.3, SfxDsp.rng(1241), 400.0, 0.003),
			3000.0, 2500.0)
	SfxDsp.exp_decay(shards, 0.06)
	_layer(out, shards, 0.0, 0.7)
	_layer(out, _crack(0.05, 1242, 0.008), 0.0, 0.5)
	var glass := SfxDsp.silence(0.35)
	for i in SHATTER_PARTIALS.size():
		SfxDsp.mix_at(glass, SfxDsp.chime(0.35, SHATTER_PARTIALS[i], 0.05 + 0.01 * float(i)),
				0.006 * float(i), 1.0 - 0.12 * float(i))
	_layer(out, glass, 0.0, 0.5)
	var cry := SfxDsp.tone(0.55, 1400.0, 330.0, SfxDsp.Wave.TRIANGLE, 0.7)
	SfxDsp.tremolo(cry, 7.0, 0.3)
	SfxDsp.adsr(cry, 0.02, 0.1, 0.8, 0.15)
	_layer(out, cry, 0.03, 0.35)
	var fall := 0.45
	_layer(out, _thump(0.45, 95.0, 34.0, 0.12), fall, 1.0)
	_layer(out, _boom(0.35, 1243, 1200.0, 120.0, 0.06, 2.0), fall, 0.45)
	return _finish(out, 0.3, 0.2, 0.92)
