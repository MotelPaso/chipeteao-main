class_name SfxLobsterFight
extends SfxMythos
## Recetas de los sonidos de la PELEA con la Langosta Azul que no son de su
## voz: el chasquido sónico y sus burbujas, el remolino, los géiseres, las
## minas del cementerio y su caparazón que se agrieta y se rompe. Las usa el
## sintetizador de efectos (scripts/tools/generate_sfx.gd). Todo pasa bajo el
## agua: los golpes salen apagados hacia lo grave y con burbujas. Lo que es
## del jugador (la mina que estalla contra ella, la grieta y la ruptura del
## caparazón) lleva además campanas claras y consonantes, como las plumas
## solares de Mythos. Usa las piezas de SfxMythos: cada capa se lleva a pico 1
## antes de mezclarla, así el número que la acompaña es cuánto pesa en la
## mezcla. Las semillas del ruido son fijas.

## Notas (Hz) de la campana de la grieta (La mayor) y del acorde de la
## ruptura (Re mayor, como el golpe solar de Mythos).
const CRACK_CHORD: Array[float] = [880.0, 1108.73, 1318.51]
const BREAK_CHORD: Array[float] = [587.33, 739.99, 880.0, 1174.66, 1480.0]
## Parciales desafinados (Hz) del caparazón que se quiebra: suenan a hueso
## y a vidrio, no a campana.
const SHELL_PARTIALS: Array[float] = [1180.0, 1730.0, 2410.0, 3170.0]
## Parciales del golpe metálico de una mina (Hz).
const MINE_PARTIALS: Array[float] = [410.0, 1035.0, 1790.0, 2650.0]


# --- Sus golpes de siempre, con agua -------------------------------------------------

## Un pinzazo (lobster_snap): el chasquido doble y seco de la pinza, el «pop»
## de la burbuja que revienta al cerrarse, un golpe sordo y unas burbujas.
static func claw_snap() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.4)
	_layer(out, _crack(0.03, 1391, 0.004), 0.0, 0.75)
	_layer(out, _crack(0.04, 1392, 0.006), 0.04, 1.0)
	var pop := SfxDsp.tone(0.08, 1400.0, 320.0, SfxDsp.Wave.SINE, 0.5)
	SfxDsp.exp_decay(pop, 0.02)
	_layer(out, pop, 0.042, 0.55)
	_layer(out, _thump(0.2, 190.0, 66.0, 0.04), 0.04, 0.85)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.25, SfxDsp.rng(1393), 36.0, 0.01),
			3200.0, 1400.0)
	_layer(out, bubbles, 0.07, 0.25)
	return _finish(out, 0.12, 0.08, 0.9)


## La caída del Salto y las salidas de la Emboscada (lobster_slam): un
## bombazo grave, la arena y el agua que revientan, el crujido del caparazón
## y una cola de burbujas.
static func ground_slam() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.2)
	_layer(out, _thump(1.0, 105.0, 28.0, 0.22), 0.0, 1.0)
	_layer(out, _boom(0.9, 1401, 3600.0, 200.0, 0.18, 1.6), 0.0, 0.85)
	_layer(out, _crack(0.06, 1402, 0.008), 0.0, 0.7)
	var crash := SfxDsp.bandpass(SfxDsp.noise(0.7, SfxDsp.rng(1403)), 600.0, 1800.0, 500.0, 1.2)
	SfxDsp.adsr(crash, 0.01, 0.15, 0.45, 0.4)
	_layer(out, crash, 0.02, 0.45)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.8, SfxDsp.rng(1404), 30.0, 0.016),
			2200.0, 900.0)
	_layer(out, bubbles, 0.25, 0.3)
	return _finish(out, 0.45, 0.2, 0.95)


## La Embestida y el Coletazo (lobster_whoosh): agua empujada que pasa, un
## grave que la acompaña y unas burbujas al final.
static func water_rush() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.55)
	var rush := _whoosh(0.5, 1411, 350.0, 1600.0, 500.0, 1.1)
	SfxDsp.adsr(rush, 0.06, 0.12, 0.7, 0.22)
	_layer(out, rush, 0.0, 1.0)
	_layer(out, SfxDsp.tone(0.45, 150.0, 58.0, SfxDsp.Wave.SINE, 0.6), 0.0, 0.35)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.3, SfxDsp.rng(1412), 34.0, 0.012),
			2600.0, 1200.0)
	_layer(out, bubbles, 0.25, 0.25)
	return _finish(out, 0.15, 0.1, 0.78)


# --- Chasquido sónico ---------------------------------------------------------------

## Un chasquido de la pinza: el crujido seco, el «pop» de la burbuja que
## revienta y un golpe sordo de agua empujada.
static func sonic_snap() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.5)
	_layer(out, _crack(0.05, 1301, 0.006), 0.0, 1.0)
	var pop := SfxDsp.tone(0.12, 1150.0, 240.0, SfxDsp.Wave.SINE, 0.5)
	SfxDsp.exp_decay(pop, 0.03)
	_layer(out, pop, 0.004, 0.7)
	_layer(out, _thump(0.3, 140.0, 48.0, 0.06), 0.0, 0.8)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.35, SfxDsp.rng(1302), 40.0, 0.012),
			3600.0, 1200.0)
	_layer(out, bubbles, 0.05, 0.35)
	return _finish(out, 0.2, 0.12, 0.88)


## El remate: las dos pinzas a la vez abren un anillo de burbujas. Dos
## crujidos, un estallido grave y una cola de burbujas que sube.
static func sonic_snap_big() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.1)
	_layer(out, _crack(0.06, 1311, 0.008), 0.0, 1.0)
	_layer(out, _crack(0.06, 1312, 0.008), 0.035, 0.9)
	_layer(out, _thump(0.7, 110.0, 32.0, 0.14), 0.0, 1.0)
	_layer(out, _boom(0.6, 1313, 2600.0, 220.0, 0.12, 1.4), 0.01, 0.6)
	var rise := SfxDsp.tone(0.5, 300.0, 900.0, SfxDsp.Wave.SINE, 0.5)
	SfxDsp.tremolo(rise, 22.0, 0.6)
	SfxDsp.adsr(rise, 0.05, 0.1, 0.5, 0.3)
	_layer(out, rise, 0.12, 0.25)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.8, SfxDsp.rng(1314), 46.0, 0.014),
			3400.0, 900.0)
	_layer(out, bubbles, 0.1, 0.45)
	return _finish(out, 0.4, 0.18, 0.92)


# --- Remolino -----------------------------------------------------------------------

## El remolino entero (unos 5,5 s): el agua empieza a girar, gira cada vez
## más rápido y más agudo, con un grave que sube y espuma arriba.
static func vortex() -> PackedFloat32Array:
	var seconds := 5.6
	var out := SfxDsp.silence(seconds)
	var swirl := SfxDsp.lowpass_lfo(SfxDsp.noise(seconds, SfxDsp.rng(1321)), 800.0, 600.0, 3.2)
	swirl = SfxDsp.lowpass(swirl, 600.0, 3200.0)
	SfxDsp.tremolo(swirl, 7.5, 0.45)
	_layer(out, swirl, 0.0, 1.0)
	_layer(out, SfxDsp.tone(seconds, 42.0, 96.0, SfxDsp.Wave.SINE), 0.0, 0.8)
	_layer(out, SfxDsp.tone(seconds, 84.0, 190.0, SfxDsp.Wave.TRIANGLE), 0.0, 0.22)
	var foam := SfxDsp.highpass(SfxDsp.noise(seconds, SfxDsp.rng(1322)), 2400.0, 4200.0)
	SfxDsp.tremolo(foam, 11.0, 0.6)
	_layer(out, foam, 0.0, 0.22)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(seconds, SfxDsp.rng(1323), 30.0, 0.014),
			2200.0, 3600.0)
	_layer(out, bubbles, 0.0, 0.3)
	SfxDsp.swell(out, 1.3)
	SfxDsp.fade_in(out, 0.35)
	SfxDsp.fade_out(out, 0.4)
	return _finish(out, 0.4, 0.16, 0.85)


# --- Géiseres -----------------------------------------------------------------------

## Un géiser que brota de la arena: corto y seco (salen varios por segundo).
static func geyser() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.55)
	_layer(out, _thump(0.3, 150.0, 50.0, 0.05), 0.0, 0.8)
	var jet := SfxDsp.bandpass(SfxDsp.noise(0.45, SfxDsp.rng(1331)), 700.0, 3200.0, 1200.0, 1.3)
	SfxDsp.adsr(jet, 0.01, 0.1, 0.45, 0.25)
	_layer(out, jet, 0.0, 1.0)
	var spray := SfxDsp.highpass(SfxDsp.noise(0.4, SfxDsp.rng(1332)), 3600.0, 2400.0)
	SfxDsp.adsr(spray, 0.03, 0.1, 0.35, 0.2)
	_layer(out, spray, 0.04, 0.3)
	return _finish(out, 0.15, 0.1, 0.8)


# --- Minas del cementerio -------------------------------------------------------------

## Una mina estalla contra la langosta: un golpe metálico, el estallido
## apagado por el agua, el grave que empuja y las burbujas que suben. Es del
## jugador: al final suena una campana clara.
static func mine_blast() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.8)
	for index: int in MINE_PARTIALS.size():
		_layer(out, SfxDsp.chime(0.5, MINE_PARTIALS[index], 0.08), 0.0,
				0.35 / float(index + 1))
	_layer(out, _crack(0.08, 1341, 0.01), 0.0, 0.8)
	_layer(out, _thump(1.3, 90.0, 24.0, 0.3), 0.0, 1.0)
	_layer(out, _boom(1.2, 1342, 2200.0, 140.0, 0.22, 1.8), 0.0, 0.9)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(1.3, SfxDsp.rng(1343), 30.0, 0.018),
			1400.0, 3000.0)
	SfxDsp.adsr(bubbles, 0.2, 0.3, 0.6, 0.6)
	_layer(out, bubbles, 0.25, 0.4)
	_layer(out, SfxDsp.chime(1.0, CRACK_CHORD[0], 0.25), 0.18, 0.25)
	return _finish(out, 0.7, 0.24, 0.95)


## Baja una mina nueva al claro: el golpe de la cadena que se tensa, su
## tintineo y unas burbujas.
static func mine_drop() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.0)
	for index: int in MINE_PARTIALS.size():
		_layer(out, SfxDsp.chime(0.7, MINE_PARTIALS[index] * 0.8, 0.12), 0.0,
				0.4 / float(index + 1))
	var chain := SfxDsp.highpass(SfxDsp.crackle(0.5, SfxDsp.rng(1351), 60.0, 0.004),
			2200.0, 2200.0)
	SfxDsp.exp_decay(chain, 0.12)
	_layer(out, chain, 0.04, 0.5)
	_layer(out, _thump(0.4, 120.0, 60.0, 0.08), 0.0, 0.5)
	var bubbles := SfxDsp.lowpass(SfxDsp.crackle(0.7, SfxDsp.rng(1352), 22.0, 0.016),
			2000.0, 900.0)
	_layer(out, bubbles, 0.2, 0.3)
	return _finish(out, 0.45, 0.22, 0.75)


# --- El caparazón -------------------------------------------------------------------

## Se le abre una grieta al caparazón: el crujido del caparazón y una
## campana clara que sube (es del jugador).
static func shell_crack() -> PackedFloat32Array:
	var out := SfxDsp.silence(0.9)
	_layer(out, _crack(0.07, 1361, 0.01), 0.0, 1.0)
	var crunch := SfxDsp.highpass(SfxDsp.crackle(0.25, SfxDsp.rng(1362), 160.0, 0.003),
			1500.0, 1500.0)
	SfxDsp.exp_decay(crunch, 0.06)
	_layer(out, crunch, 0.0, 0.8)
	for index: int in SHELL_PARTIALS.size():
		_layer(out, SfxDsp.chime(0.3, SHELL_PARTIALS[index], 0.05), 0.005,
				0.3 / float(index + 1))
	_layer(out, _thump(0.3, 180.0, 70.0, 0.05), 0.0, 0.5)
	for index: int in CRACK_CHORD.size():
		_layer(out, SfxDsp.chime(0.6, CRACK_CHORD[index], 0.14), 0.06 + 0.05 * float(index),
				0.32)
	return _finish(out, 0.4, 0.18, 0.85)


## El caparazón se rompe del todo y queda panza arriba: un crujido enorme,
## esquirlas, el golpe contra la arena y un acorde que celebra.
static func shell_break() -> PackedFloat32Array:
	var out := SfxDsp.silence(2.0)
	_layer(out, _crack(0.1, 1371, 0.014), 0.0, 1.0)
	var crunch := SfxDsp.highpass(SfxDsp.crackle(0.6, SfxDsp.rng(1372), 220.0, 0.003),
			1200.0, 1200.0)
	SfxDsp.exp_decay(crunch, 0.12)
	_layer(out, crunch, 0.0, 0.9)
	for index: int in SHELL_PARTIALS.size():
		_layer(out, SfxDsp.chime(0.5, SHELL_PARTIALS[index] * 0.9, 0.08),
				0.01 * float(index), 0.35 / float(index + 1))
	_layer(out, _thump(1.0, 100.0, 28.0, 0.2), 0.18, 1.0)
	_layer(out, _boom(0.8, 1373, 1800.0, 160.0, 0.16, 1.5), 0.18, 0.6)
	for index: int in BREAK_CHORD.size():
		_layer(out, SfxDsp.chime(1.3, BREAK_CHORD[index], 0.4), 0.3 + 0.03 * float(index),
				0.3)
	return _finish(out, 0.8, 0.26, 0.95)


## Se le endurece el caparazón otra vez: un crujido que crece y un gruñido.
static func shell_regrow() -> PackedFloat32Array:
	var out := SfxDsp.silence(1.1)
	var grow := SfxDsp.highpass(SfxDsp.crackle(1.0, SfxDsp.rng(1381), 70.0, 0.004),
			1800.0, 900.0)
	SfxDsp.swell(grow, 1.8)
	_layer(out, grow, 0.0, 0.7)
	var growl := SfxDsp.tone(1.0, 70.0, 110.0, SfxDsp.Wave.SAW, 0.5)
	growl = SfxDsp.lowpass(growl, 500.0, 900.0)
	SfxDsp.tremolo(growl, 24.0, 0.5)
	SfxDsp.adsr(growl, 0.3, 0.2, 0.7, 0.3)
	_layer(out, growl, 0.0, 0.6)
	_layer(out, _crack(0.05, 1382, 0.008), 0.9, 0.6)
	return _finish(out, 0.35, 0.14, 0.82)
