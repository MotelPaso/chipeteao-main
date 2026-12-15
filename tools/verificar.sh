#!/usr/bin/env bash
# Verificación headless del proyecto: import limpio + lint de catálogos +
# sonda de fusión de gemas + sonda del campo de las arenas de jefe +
# harness de UI + harness del selector
# + soak por arena + arranques de cada receta del relieve + soak de etapa +
# soak de co-op + soak del jefe de etapa (Mythos y su viaje al Templo del
# sol) + soak del jefe de etapa sin su arena (Mythos en el bosque) + soak del
# minijefe (la Langosta Azul y el viaje a su arena).
# Uso: tools/verificar.sh [segundos_por_arena]   (por defecto 360)
#      tools/verificar.sh --revisar-minijefe <log>   (solo revisar_minijefe
#      sobre un log ya escrito; ver esa función)
#      tools/verificar.sh --revisar-mythos <log>   (solo revisar_mythos, de
#      tools/revisar_mythos.sh, sobre un log ya escrito)
#
# PASOS: VERIFICAR_PASOS=mythos,minijefe corre solo esos pasos, en el orden
# de siempre; sin la variable corre todos. Los nombres: import lint gemas campo ui
# selector bosque dunas cienaga recetas etapa coop mythos mythos_bosque minijefe.
# Un nombre
# que no existe sale con exit 2 antes de correr nada, y una corrida parcial
# termina en «VERIFICACIÓN PARCIAL (pasos: …)», nunca en «VERIFICACIÓN OK».
# Con BONK_RELIEF_RECIPE delante también es parcial: los soaks de co-op,
# Mythos y la langosta juegan esa receta en vez de la que fija cada uno.
#
# 360 s no es arbitrario: por debajo, el recorrido del harness no da tiempo a
# cruzar una arena de 240x240 y la puerta de cobertura no puede exigir nada.
# La corrida completa tarda ~52 min (3 x 360 s + 1 x 720 s + 1 x 360 s de
# co-op + 1 x 450 s del jefe de etapa + 1 x 390 s del minijefe + los
# arranques de las recetas + la sonda del campo + el lint + el harness de UI
# + import).
#
# BONK_GAME_SEED fija el RNG del juego (cartas, spawns, scatter y por tanto
# el relieve). Sin él cada soak es un mundo distinto y cualquier comparación
# entre dos corridas mide ruido, no el cambio.
#
# GUARDADO: cada soak y cada harness recibe su PROPIO BONK_SAVE_PATH,
# borrado —con sus hermanos .bak y .tmp— antes de arrancar. Un guardado
# compartido acumularía los contadores que SaveData.bump acredita durante la
# corrida (bestiario kills_<script>, used_weapon_<id>) y, desde una corrida
# mortal o de UI, esquirlas, misiones y desbloqueos. Se borra también el
# .bak porque load_from_disk cae a él cuando falta el .json.
#
# Falla (exit 1) si:
#   - el import, el lint, el harness de UI, el del selector o algún soak
#     reporta errores/warnings de Godot
#   - el lint de catálogos no imprime CADA una de sus comprobaciones con
#     rows > 0, la sonda de fusión no conserva la XP, o el harness de UI no
#     completa CADA uno de sus pasos
#   - el harness del selector no aprueba CADA tamaño de ventana (layout sin
#     cortes y navegación con control completa)
#   - una arena no llega al final del soak (se colgó o murió antes)
#   - un soak no ejercita los sistemas clave (cobertura): sin esto un soak
#     puede pasar "limpio" por no haber ejecutado nada.
#   - un soak GODMODE termina su partida (`Probe fog: skipped`): una
#     corrida inmortal no tiene por qué acabarse, y la puerta de niebla se
#     saltaría en silencio si no lo dijéramos aquí.
#   - el soak de ETAPA no cruza de mapa, deja algo vivo al
#     cruzar, o pierde progreso al hacerlo.
#   - el soak de CO-OP no arranca con dos raiders, no cruza
#     de etapa, ensucia un barrido o no reanima a nadie.
#   - el soak del JEFE DE ETAPA no muestra el viaje entero de Mythos a su
#     arena (revisar_mythos): el presagio, la cinemática con el mundo
#     congelado del bosque a la plaza, el botín del bosque, un solo mundo,
#     la pelea con sus dos vidas y el infierno del templo, la puerta con su
#     muerte, el portal que no se cierra, los relojes quietos mientras
#     espera y el cruce de etapa; o el soak SIN SU ARENA (BONK_ARENA_OFF=mythos)
#     no ve llegar a Mythos al bosque, la calma no congela el mundo, no
#     renace, su muerte no sale exactamente una vez, o no abre la puerta, el
#     portal y el cruce de etapa.
#   - una etapa con RELIEVE POR ZONAS (el Bosque Hueco) no imprime sus
#     barridos, alguno no da cero, la pendiente pasa de su cota, o el bot
#     del soak del bosque no pisa una zona elevada ni cruza un puente.
#   - un soak largo del bosque no arma la receta que fija (RECETA_PASEO,
#     RECETA_COOP, RECETA_MYTHOS, RECETA_MINIJEFE) con su pieza propia (el
#     de arena, además, con al menos un puente), o un arranque del paso de
#     RECETAS no arma la receta que pide entera (sin trazado de reserva y con
#     su pieza propia), reporta errores o ensucia un barrido del relieve.
#   - el soak del MINIJEFE no muestra el viaje entero a la arena de la
#     Langosta Azul (presagio, cinemática con el mundo congelado, ida, pelea
#     a solas, portal y vuelta), el bosque no vuelve tal como quedó, o tras
#     la vuelta queda algo de la arena, de la langosta o de su cinemática.
#   - la sonda del CAMPO encuentra una arena de jefe donde no se puede
#     pelear (claro chico, coberturas mal puestas, un estorbo, un hueco).

set -uo pipefail
# Modo de una sola revisión: la ruta del log se resuelve antes del cd.
SOLO_MINIJEFE=""
SOLO_MYTHOS=""
if [ "${1:-}" = "--revisar-minijefe" ]; then
	SOLO_MINIJEFE="$(cd "$(dirname "${2:?uso: tools/verificar.sh --revisar-minijefe <log>}")" && pwd)/$(basename "$2")"
	shift 2
elif [ "${1:-}" = "--revisar-mythos" ]; then
	SOLO_MYTHOS="$(cd "$(dirname "${2:?uso: tools/verificar.sh --revisar-mythos <log>}")" && pwd)/$(basename "$2")"
	shift 2
fi
cd "$(dirname "$0")/.."
# revisar_mythos y sus listas (el viaje del jefe de etapa a su arena).
# shellcheck source=tools/revisar_mythos.sh
source tools/revisar_mythos.sh

SECS="${1:-360}"
FRAMES=$(( SECS * 60 ))
LOGDIR="${TMPDIR:-/tmp}/bonkraiders-verify"
mkdir -p "$LOGDIR"
FALLOS=0
INTERACCIONES=0

# --- Selector de pasos ------------------------------------------------------
PASOS_TODOS=(import lint gemas campo ui selector bosque dunas cienaga recetas etapa coop mythos mythos_bosque
	minijefe)
PASOS="${VERIFICAR_PASOS:-}"
PASOS="${PASOS// /}"
if [ -n "$PASOS" ]; then
	if [[ "$PASOS" == ,* || "$PASOS" == *, || "$PASOS" == *,,* ]]; then
		echo "VERIFICAR_PASOS: hay un paso vacío en '$PASOS'. Los pasos son: ${PASOS_TODOS[*]}" >&2
		exit 2
	fi
	IFS=',' read -r -a PASOS_PEDIDOS <<< "$PASOS"
	for PASO in ${PASOS_PEDIDOS[@]+"${PASOS_PEDIDOS[@]}"}; do
		if [[ " ${PASOS_TODOS[*]} " != *" $PASO "* ]]; then
			echo "VERIFICAR_PASOS: paso desconocido '$PASO'. Los pasos son: ${PASOS_TODOS[*]}" >&2
			exit 2
		fi
	done
fi
# Éxito si el paso $1 corre en esta verificación.
corre() {
	[ -z "$PASOS" ] && return 0
	[[ ",$PASOS," == *",$1,"* ]]
}

PATRON_ERROR='SCRIPT ERROR|ERROR:|WARNING:|Parse Error|Invalid call|Invalid get index|Invalid set index|Invalid access|null instance|Cannot call method|Trying to assign|USER ERROR|USER WARNING|Attempt to call|previously freed|nonexistent|Resource file not found|Failed to load'
PATRON_SHUTDOWN='ObjectDB instances were leaked at exit|resources still in use at exit'
log_has_errors() {
	grep -vE "$PATRON_SHUTDOWN" "$1" | grep -qE "$PATRON_ERROR"
}
show_log_errors() {
	grep -nE "$PATRON_ERROR" "$1" | grep -vE "$PATRON_SHUTDOWN" | head -30
}

# --- Guardado por corrida ---------------------------------------------------
# Devuelve la ruta de guardado de un soak, ya borrada junto a sus hermanos.
# El .bak importa: load_from_disk cae a él, así que borrar solo el .json
# deja la partida anterior intacta.
save_path_for() {
	local nombre="$1"
	local ruta="$LOGDIR/save_$nombre.json"
	rm -f "$ruta" "$ruta.bak" "$ruta.tmp"
	printf '%s' "$ruta"
}

# --- Reloj por fase ---------------------------------------------------------
# El costo real de cada soak depende del tamaño de la horda, y en co-op la
# horda escala por jugador: sin esta medida, "tarda ~40 min" es una
# suposición que envejece mal.
FASE_INICIO=$SECONDS
fase() {
	FASE_INICIO=$SECONDS
}
fase_fin() {
	printf '  (%d s)\n' "$(( SECONDS - FASE_INICIO ))"
}

# --- Tope de cofres de élite ------------------------------------------------
# Cada soak imprime `Probe bounty chests: max=N cap=M` al salir. Falla si la
# línea falta o si hubo más cofres de élite SIN ABRIR que el tope a la vez.
# El conteo no pasa por el tope (cuenta los cofres que hay), así que quitar
# el tope se ve en cuanto un soak deja caer más de M, lo que no pasa en
# toda corrida: la cantidad de cofres varía mucho de una a otra.
chequear_tope_cofres() {
	local log="$1"
	local tope
	tope=$(sed -n 's/^Probe bounty chests: max=\([0-9]\{1,\}\) cap=\([0-9]\{1,\}\)$/\1 \2/p' "$log")
	if [ -z "$tope" ]; then
		echo "  FALLO: falta la línea 'Probe bounty chests:' del harness"
		FALLOS=$((FALLOS + 1))
	elif [ "${tope% *}" -gt "${tope#* }" ]; then
		echo "  FALLO: max=${tope% *} cap=${tope#* } — más cofres de élite sin abrir que el tope"
		FALLOS=$((FALLOS + 1))
	fi
}

# --- Relieve por zonas ------------------------------------------------------
# Toda etapa en una arena con relieve por zonas (hoy, el Bosque Hueco)
# imprime los barridos `Relief sweep:` de relief_sweeps.gd. Falla si falta
# alguno, si un conteo no da cero en CUALQUIERA de sus líneas (el soak de
# etapa vuelve al bosque con otro trazado), si la pendiente p95 del suelo
# abierto pasa de su cota, si una celda alcanzable junto al muro se aparta
# del nivel del borde (rim), si el suelo de afuera del muro no es la malla
# del Terrain o deja costura (edge) o si queda una malla que el infierno no
# quemaría. Con "paseo" exige además la colocación a los 120 s y que el bot
# haya pisado una zona elevada y cruzado un puente.
#
# La cota de pendiente es la p95 del suelo de antes del relieve (12.76
# grados, semilla 4242) más 5. No se sube para hacer pasar un cambio.
RELIEVE_PENDIENTE_MAX="17.76"
RELIEVE_BARRIDOS=("gap faces=" "raider open=" "horde open=" "placement at=start"
	"slope p95=" "rim band=" "edge " "hell skipped=")
chequear_relieve() {
	local log="$1"
	local paseo="${2:-}"
	local mal=0
	local clave
	for clave in "${RELIEVE_BARRIDOS[@]}"; do
		if ! grep -q "^Relief sweep: $clave" "$log"; then
			echo "  FALLO (relieve): falta el barrido '$clave'"
			mal=1
		fi
	done
	if grep '^Relief sweep: gap ' "$log" | grep -qv ' faces=0 '; then
		echo "  FALLO (relieve): hay caras tocables entre 45 y 60 grados"
		grep -n '^Relief sweep\( detail\)\{0,1\}: gap ' "$log" | head -6
		mal=1
	fi
	if grep '^Relief sweep: \(raider\|horde\) ' "$log" | grep -qv ' unreachable=0 no_return=0$'; then
		echo "  FALLO (relieve): hay suelo abierto que el raider o la horda no alcanzan"
		grep -n '^Relief sweep\( detail\)\{0,1\}: \(raider\|horde\) ' "$log" | head -8
		mal=1
	fi
	if grep '^Relief sweep: placement ' "$log" \
		| grep -qv ' on_relief=0 misplaced=0 raider_unreachable=0 horde_unreachable=0 crowding=0$'; then
		echo "  FALLO (relieve): algo quedó mal colocado"
		grep -n '^Relief sweep\( detail\)\{0,1\}: placement ' "$log" | head -10
		mal=1
	fi
	if grep '^Relief sweep: rim ' "$log" | grep -qv ' off_level=0 '; then
		echo "  FALLO (relieve): hay suelo alcanzable junto al muro fuera del nivel del borde"
		grep -n '^Relief sweep\( detail\)\{0,1\}: rim ' "$log" | head -6
		mal=1
	fi
	# Sin suelo de afuera (outside=none) la arena termina en el muro y no hay
	# nada que medir; con él, tiene que ser la malla del Terrain y sin costura.
	if grep '^Relief sweep: edge ' "$log" | grep -v ' outside=none$' \
		| grep -qv ' material=terrain .* bad=0$'; then
		echo "  FALLO (relieve): el suelo de afuera del muro no es el del Terrain o deja costura"
		grep -n '^Relief sweep\( detail\)\{0,1\}: edge ' "$log" | head -6
		mal=1
	fi
	if grep '^Relief sweep: hell ' "$log" | grep -qv ' unburnt=0$'; then
		echo "  FALLO (relieve): hay mallas que el infierno de Mythos no quemaría"
		grep -n '^Relief sweep\( detail\)\{0,1\}: hell ' "$log" | head -6
		mal=1
	fi
	if ! grep '^Relief sweep: slope ' "$log" | sed -n 's/.* p95=\([0-9.]*\) .*/\1/p' \
		| awk -v max="$RELIEVE_PENDIENTE_MAX" '$1 + 0 > max + 0 { bad = 1 } END { exit bad }'; then
		echo "  FALLO (relieve): la pendiente p95 del suelo abierto pasa de $RELIEVE_PENDIENTE_MAX grados"
		grep -n '^Relief sweep: slope ' "$log" | head -3
		mal=1
	fi
	if [ -n "$paseo" ]; then
		if ! grep -q '^Relief sweep: placement at=120 ' "$log"; then
			echo "  FALLO (relieve): falta el barrido de colocación de los 120 s"
			mal=1
		fi
		if ! grep -q '^Probe relief: stood on raised zone ' "$log"; then
			echo "  FALLO (relieve): el bot nunca pisó una zona elevada"
			mal=1
		fi
		if ! grep -q '^Probe relief: crossed bridge ' "$log"; then
			echo "  FALLO (relieve): el bot nunca cruzó un puente"
			mal=1
		fi
	fi
	if [ "$mal" -ne 0 ]; then
		FALLOS=$((FALLOS + 1))
	fi
}

# Los soaks largos que arrancan en el Bosque Hueco fijan su receta, así toda
# receta juega al menos una partida larga en cada corrida. El de arena juega
# la Montaña Escalonada: el bot tiene que pisar una zona elevada y cruzar un
# puente, y ella trae las dos cosas en toda semilla. Co-op, Mythos y la
# langosta juegan las otras tres; el de etapa sortea las suyas (con la
# semilla 4242, la Montaña Escalonada y, a la vuelta, el Lago de la Isla).
# Con BONK_RELIEF_RECIPE delante, esos tres (no el de arena) juegan esa.
RECETA_PASEO="massif"
RECETA_COOP="${BONK_RELIEF_RECIPE:-twin}"
RECETA_MYTHOS="${BONK_RELIEF_RECIPE:-lake}"
RECETA_MINIJEFE="${BONK_RELIEF_RECIPE:-river}"
# Falla si alguna etapa del bosque del log no armó la receta `$2` (sin su
# sufijo :reserve) o le falta su pieza propia (`own=ok` en `Relief pieces:`);
# con "puente", también si no tiene al menos un puente. Si el interruptor
# dejara de forzarla, el soak mediría otro mapa sin avisar.
chequear_receta() {
	local log="$1"
	local receta="${2%:reserve}"
	local puente="${3:-}"
	local mal=0
	if ! grep -q '^Relief layout: hollow_woods ' "$log" \
			|| grep '^Relief layout: hollow_woods ' "$log" | grep -qv " recipe=$receta\$"; then
		echo "  FALLO (relieve): el soak no armó la receta '$receta' en todas sus etapas del bosque"
		mal=1
	elif [ -n "$puente" ] && ! grep -qE '^Relief layout: hollow_woods .* bridges=[1-9][0-9]* ' "$log"; then
		echo "  FALLO (relieve): el soak no armó la receta '$receta' con al menos un puente"
		mal=1
	fi
	if ! grep -q '^Relief pieces: hollow_woods ' "$log" \
			|| grep '^Relief pieces: hollow_woods ' "$log" | grep -qv ' own=ok '; then
		echo "  FALLO (relieve): una etapa del bosque no armó la pieza propia de su receta"
		mal=1
	fi
	if [ "$mal" -ne 0 ]; then
		grep -n '^Relief layout: \|^Relief pieces: ' "$log" | head -4
		FALLOS=$((FALLOS + 1))
	fi
}

# --- Minijefe: el viaje a su arena ------------------------------------------
# Lo que el soak del minijefe tiene que mostrar de la Langosta Azul, de punta
# a punta: el presagio, la cinemática entera con el mundo congelado, la ida
# al Cementerio de barcos, la pelea a solas, el portal, la vuelta y el Bosque
# Hueco tal como quedó. Suma un fallo por cada cosa que falte: aquí no hay
# ramas que se salten una comprobación porque falte su línea de guarda.
# Corre también sola, sobre un log ya escrito (así se comprueba que falla
# cuando al log le falta una línea):
#     tools/verificar.sh --revisar-minijefe <log>
#
# Cada una de estas líneas sale EXACTAMENTE una vez por viaje.
MINIJEFE_UNA_VEZ=(
	'^Boss omen: Langosta Azul in=[0-9.]+s sun=\([0-9.,]+\)->\([0-9.,]+\) at [0-9.]+s'
	'^Spawns held: mini boss fights alone at [0-9.]+s'
	'^Boss arena: left hollow_woods for ship_graveyard at [0-9.]+s party=[1-9][0-9]*'
	'^Boss arena: entered ship_graveyard at [0-9.]+s'
	'^Boss spawned: Langosta Azul at [0-9.]+s'
	'^Probe mini world: where=away arena_root=1 arena_bounds=1 terrain=1 enemy_spawner=1 world_environments=1 live=ship_graveyard map_markers=[0-9]+ stage_markers=0 overlay_markers=-?[0-9]+ maps_shown=0$'
	'^Probe mini calm: frames=[0-9]+ seconds=[0-9.]+ healths=[0-9]+ changed=0 born=0 '
	'^Boss cinematic: ended after=[0-9.]+s skipped=false '
	'^Langosta Azul scaling: life=1 '
	'^Langosta Azul purge: swept=[0-9]+ bosses=[0-9]+ at '
	'^Langosta Azul fight over: took='
	'^Probe mini alone: held=true others_max_after_purge=0$'
	'^Boss arena: portal opened at [0-9.]+s closes_in=[0-9]+s'
	'^Probe mini loot: chests=[0-9]+ gems=[0-9]+ orbs=[0-9]+ pickups=[0-9]+ off_sand=0$'
	'^Probe mini portal: can_place=true cover_gap=[0-9.]+ rim_gap=[0-9.]+ arrow=true closes_in=[0-9.]+s prompt=true$'
	'^Probe mini hazards: .* total=0 body=false song_playing=false died_signals=1$'
	'^Boss arena: returning reason=(portal|timeout) at [0-9.]+s'
	'^Probe mini return loot: gems_left=0 orbs_left=0 chests_lost=[0-9]+$'
	'^Probe mini portal closed: reason=(portal|timeout) '
	'^Probe mini trip: snapshot equal=true diffs=0 sky=equal enemies_left=0 '
	'^Probe mini spots: raiders=[1-9][0-9]* moved_max=[0-9.]+m within=true off_floor=0 unanchored=0$'
	'^Boss arena: back in hollow_woods at [0-9.]+s away=[0-9.]+s'
	'^Probe mini leftovers: boss_arenas=0 cinematics=0 portals=0 tides=0 covers=0$'
	'^Probe mini world: where=back arena_root=1 arena_bounds=1 terrain=1 enemy_spawner=1 world_environments=1 live=hollow_woods$'
	'^Lobster tide: rising over '
	'^Lobster tide: gone at '
	'^Probe mini tide: left=none$'
	'^Probe mini trips: 1$'
)
# La pantalla y el mundo en cada parte de la cinemática: tomados en el bosque
# y en el fondo del mar, y devueltos enteros (con la marea alta) al terminar.
MINIJEFE_PANTALLA=(
	'^Probe mini stage: reason=entrance hud_visible=false .*cinematic_camera=true song_playing=false world_frozen=true clock_running=false tide=[a-z]+$'
	'^Probe mini stage: reason=seabed hud_visible=false .*cinematic_camera=true song_playing=true world_frozen=true clock_running=false tide=[a-z]+$'
	'^Probe mini stage: reason=entrance_end hud_visible=true .*cinematic_camera=false song_playing=true world_frozen=false clock_running=true tide=high$'
)
revisar_minijefe() {
	local log="$1"
	local patron veces
	# Sin log no hay nada que revisar: con grep -c sobre un archivo que no
	# existe, cada conteo saldría vacío y ninguna comprobación fallaría.
	if [ ! -s "$log" ]; then
		echo "  FALLO (minijefe): no hay log del soak ($log)"
		FALLOS=$((FALLOS + 1))
		return
	fi
	for patron in "${MINIJEFE_UNA_VEZ[@]}"; do
		veces=$(grep -cE "$patron" "$log")
		if [ "$veces" -ne 1 ]; then
			echo "  FALLO (minijefe): salió $veces vez/veces y debe salir 1: $patron"
			FALLOS=$((FALLOS + 1))
		fi
	done
	for patron in "${MINIJEFE_PANTALLA[@]}"; do
		if ! grep -qE "$patron" "$log"; then
			echo "  FALLO (minijefe): la cinemática no tomó o no devolvió la pantalla y el mundo: $patron"
			grep -n '^Probe mini stage: ' "$log" | head -4
			FALLOS=$((FALLOS + 1))
		fi
	done
	# El presagio tiñe la luz: el Sol de antes y el del presagio lleno difieren.
	local soles
	soles=$(sed -n 's/^Boss omen: .* sun=\(([0-9.,]*)\)->\(([0-9.,]*)\) at .*/\1 \2/p' "$log" | head -1)
	if [ -z "$soles" ] || [ "${soles% *}" = "${soles#* }" ]; then
		echo "  FALLO (minijefe): el presagio no cambió la luz del mapa (sun=${soles:-?})"
		FALLOS=$((FALLOS + 1))
	fi
	# La ventana de la calma cubre la cinemática entera: 60 frames por segundo.
	if ! sed -n 's/^Probe mini calm: frames=\([0-9]*\) seconds=\([0-9.]*\) .*/\1 \2/p' "$log" \
		| awk 'NF == 2 { seen = 1; if ($1 + 0 < $2 * 60 - 1) bad = 1 } END { exit (seen && !bad) ? 0 : 1 }'; then
		echo "  FALLO (minijefe): la calma no cubrió la cinemática entera"
		grep -n '^Probe mini calm: ' "$log" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Ningún plano de la cinemática deja decoración entre la cámara y la langosta.
	if ! grep -q '^Boss cinematic: shot=' "$log" \
		|| grep '^Boss cinematic: shot=' "$log" | grep -qv ' blocking=0 '; then
		echo "  FALLO (minijefe): falta un plano de la cinemática, o alguno tiene decoración tapando a la langosta"
		grep -n '^Boss cinematic: shot=' "$log" | grep -v ' blocking=0 ' | head -4
		FALLOS=$((FALLOS + 1))
	fi
	# El equipo viaja entero: al llegar, al empezar la pelea y al volver.
	veces=$(grep -cE '^Probe mini party: at=(arrived|fight|back) raiders=[1-9][0-9]* lost=0 ' "$log")
	if [ "$veces" -ne 3 ] || grep '^Probe mini party: ' "$log" | grep -qv ' lost=0 '; then
		echo "  FALLO (minijefe): el equipo perdió algo en el viaje, o falta una de sus tres líneas"
		grep -n '^Probe mini party: ' "$log" | head -4
		FALLOS=$((FALLOS + 1))
	fi
	# Un viaje no es un cambio de etapa: no barre ni compara el progreso.
	if grep -qE '^Stage (sweep|carry):' "$log"; then
		echo "  FALLO (minijefe): el viaje imprimió líneas de cambio de etapa"
		grep -nE '^Stage (sweep|carry):' "$log" | head -4
		FALLOS=$((FALLOS + 1))
	fi
	veces=$(sed -n 's/^Langosta Azul move: \([a-z_]*\) at .*/\1/p' "$log" | sort -u | wc -l | tr -d ' ')
	if [ "$veces" -lt 3 ]; then
		echo "  FALLO (minijefe): la langosta usó $veces ataque(s) distinto(s) (se esperan al menos 3)"
		FALLOS=$((FALLOS + 1))
	fi
	# Los spawns vuelven DESPUÉS de la vuelta: el respiro se cuenta desde ahí.
	local vuelta reanudan
	vuelta=$(sed -n 's/^Boss arena: back in [a-z_]* at \([0-9.]*\)s .*/\1/p' "$log" | head -1)
	reanudan=$(sed -n 's/^Spawns resumed at \([0-9.]*\)s.*/\1/p' "$log" | head -1)
	if [ -z "$vuelta" ] || [ -z "$reanudan" ] \
		|| ! awk -v a="$vuelta" -v b="$reanudan" 'BEGIN { exit (b + 0 >= a + 0) ? 0 : 1 }'; then
		echo "  FALLO (minijefe): los spawns no volvieron después de la vuelta al mapa (vuelta=${vuelta:-?} reanudan=${reanudan:-?})"
		FALLOS=$((FALLOS + 1))
	fi
}

# --- Listas fijas de líneas esperadas ---------------------------------------
# Se greppean UNA POR UNA, no por conteo: una comprobación que deja de
# ejecutarse desaparece del log sin ruido, y un conteo la daría por buena
# mientras otra se repite.
LINT_CHECKS=(ids_unique glyphs_unique paths_exist stat_ids character_weapons
	director_methods weapon_properties vendor_lucky_roulette_ids marker_labels
	id_format quest_stats text_numbers text_values item_kinds_unique sfx_ids
	stat_rows)
UI_STEPS=(collection quests relics hunt_back hunt coop_count_reject unlock_confirm cards_all
	start_run pause_open settings_toggle pause_close extract retry done)
# Lienzos que resultan de las ventanas de select_probe.gd (WINDOWS).
SELECT_SIZES=(1280x720 1280x831 1280x960 1706x720)

if [ -n "$SOLO_MYTHOS" ]; then
	revisar_mythos "$SOLO_MYTHOS"
	if [ "$FALLOS" -eq 0 ]; then
		echo "REVISIÓN OK — $SOLO_MYTHOS"
		exit 0
	fi
	echo "REVISIÓN FALLIDA: $FALLOS problema(s) — $SOLO_MYTHOS"
	exit 1
fi
if [ -n "$SOLO_MINIJEFE" ]; then
	revisar_minijefe "$SOLO_MINIJEFE"
	if [ "$FALLOS" -eq 0 ]; then
		echo "REVISIÓN OK — $SOLO_MINIJEFE"
		exit 0
	fi
	echo "REVISIÓN FALLIDA: $FALLOS problema(s) — $SOLO_MINIJEFE"
	exit 1
fi

if corre import; then
echo "== import =="
fase
IMPORT_LOG="$LOGDIR/import.log"
godot --headless --import >"$IMPORT_LOG" 2>&1
if log_has_errors "$IMPORT_LOG"; then
	echo "  FALLO: el import reportó problemas"
	show_log_errors "$IMPORT_LOG"
	FALLOS=$((FALLOS + 1))
else
	echo "  ok"
fi
fase_fin
fi  # import

# --- Lint de catálogos ------------------------------------------------------
# Las referencias cruzadas que ningún soak puede comprobar: una rota no
# revienta, simplemente no hace nada.
if corre lint; then
echo "== lint de catálogos =="
fase
LINT_LOG="$LOGDIR/catalog_lint.log"
BONK_SAVE_PATH="$(save_path_for lint)" \
	godot --headless --fixed-fps 60 --quit-after 600 \
	res://scenes/tests/CatalogLint.tscn >"$LINT_LOG" 2>&1
if log_has_errors "$LINT_LOG"; then
	echo "  FALLO: el lint reportó problemas"
	show_log_errors "$LINT_LOG"
	FALLOS=$((FALLOS + 1))
else
	LINT_FALTAN=0
	for CHECK in "${LINT_CHECKS[@]}"; do
		if ! grep -qE "^Catalog lint: check $CHECK ok rows=[1-9][0-9]*$" "$LINT_LOG"; then
			echo "  FALLO: la comprobación '$CHECK' no pasó (o inspeccionó 0 filas)"
			LINT_FALTAN=$((LINT_FALTAN + 1))
		fi
	done
	if [ "$LINT_FALTAN" -ne 0 ]; then
		FALLOS=$((FALLOS + 1))
	else
		echo "  ok (${#LINT_CHECKS[@]} comprobaciones)"
	fi
fi
fase_fin
fi  # lint

if corre gemas; then
# --- Fusión de gemas de XP ---------------------------------------------------
# Comprueba que juntar gemas conserva la XP, no la recoge al fusionar y deja
# intactas las gemas que ya vuelan hacia un raider.
echo "== fusión de gemas de XP =="
fase
GEM_LOG="$LOGDIR/xp_gem_merge_probe.log"
BONK_SAVE_PATH="$(save_path_for gemas)" \
	godot --headless --fixed-fps 60 --quit-after 240 \
	res://scenes/tests/XpGemMergeProbe.tscn >"$GEM_LOG" 2>&1
GEM_ESPERADO='^Probe gem merge: done ok=1 before=24 after=20 merged=4 xp_before=48 xp_after=48 homing=1 pooled=4 scaled=1 xp_unchanged=1$'
if log_has_errors "$GEM_LOG" || ! grep -qE "$GEM_ESPERADO" "$GEM_LOG"; then
	echo "  FALLO: la sonda de fusión de gemas no pasó"
	grep -n '^Probe gem merge:\|ERROR:\|SCRIPT ERROR' "$GEM_LOG" | head -12
	FALLOS=$((FALLOS + 1))
else
	echo "  ok"
fi
fase_fin
fi  # gemas

if corre campo; then
# --- Campo de las arenas de jefe --------------------------------------------
# Arma cada arena de BossArenaCatalog con su jefe, sin partida, y mide que
# se pueda pelear en ella: el claro, las coberturas, el suelo y el borde
# (scenes/tests/boss_field_probe.gd). Tarda unos segundos; --quit-after es
# un techo.
echo "== campo de las arenas de jefe =="
fase
FIELD_LOG="$LOGDIR/boss_field_probe.log"
BONK_SAVE_PATH="$(save_path_for campo)" \
	godot --headless --fixed-fps 60 --quit-after 7200 \
	res://scenes/tests/BossFieldProbe.tscn >"$FIELD_LOG" 2>&1
if log_has_errors "$FIELD_LOG"; then
	echo "  FALLO: la sonda del campo reportó problemas"
	show_log_errors "$FIELD_LOG"
	FALLOS=$((FALLOS + 1))
elif ! grep -qE '^Probe field: done arenas=[1-9][0-9]* failed=0$' "$FIELD_LOG"; then
	echo "  FALLO: una arena de jefe no cumple su campo (o la sonda no llegó al final)"
	grep -n '^Probe field' "$FIELD_LOG" | grep -v ' ok=true$' | head -12
	FALLOS=$((FALLOS + 1))
else
	echo "  ok ($(grep -c '^Probe field: arena=' "$FIELD_LOG") arena(s))"
fi
fase_fin
fi  # campo

# --- Harness de UI ----------------------------------------------------------
# Abre las escenas de UI que ningún soak visita. --quit-after es un
# techo de dos minutos: el harness se va solo mucho antes.
if corre ui; then
echo "== harness de UI =="
fase
UI_LOG="$LOGDIR/ui_probe.log"
BONK_SAVE_PATH="$(save_path_for ui_probe)" \
	godot --headless --fixed-fps 60 --quit-after 7200 \
	res://scenes/tests/UiProbe.tscn >"$UI_LOG" 2>&1
if log_has_errors "$UI_LOG"; then
	echo "  FALLO: el harness de UI reportó problemas"
	show_log_errors "$UI_LOG"
	FALLOS=$((FALLOS + 1))
else
	UI_FALTAN=0
	for STEP in "${UI_STEPS[@]}"; do
		if ! grep -qF "UiProbe: step $STEP ok" "$UI_LOG"; then
			echo "  FALLO: el paso de UI '$STEP' no se completó"
			UI_FALTAN=$((UI_FALTAN + 1))
		fi
	done
	if ! grep -qE "^UiProbe: done steps=[0-9]+$" "$UI_LOG"; then
		echo "  FALLO: el harness de UI no llegó al final"
		UI_FALTAN=$((UI_FALTAN + 1))
	fi
	if [ "$UI_FALTAN" -ne 0 ]; then
		FALLOS=$((FALLOS + 1))
	else
		echo "  ok (${#UI_STEPS[@]} pasos)"
	fi
	# Con todos los raiders gratis no hay compra que probar: unlock_confirm
	# revisa las caras de las cartas y lo dice en el log.
	if grep -q '^UiProbe: unlock_confirm: every raider is free' "$UI_LOG"; then
		echo "  aviso: ningún raider tiene precio; la compra de un raider no se probó"
	fi
fi
fase_fin
fi  # ui

# --- Harness del selector de personaje ---------------------------------------
# El layout y la navegación con control del selector en cada forma de
# ventana: lo que el harness de UI no mide.
if corre selector; then
echo "== harness del selector =="
fase
SELECT_LOG="$LOGDIR/select_probe.log"
BONK_SAVE_PATH="$(save_path_for select_probe)" \
	godot --headless --fixed-fps 60 --quit-after 3600 \
	res://scenes/tests/SelectProbe.tscn >"$SELECT_LOG" 2>&1
if log_has_errors "$SELECT_LOG"; then
	echo "  FALLO: el harness del selector reportó problemas"
	show_log_errors "$SELECT_LOG"
	FALLOS=$((FALLOS + 1))
else
	SELECT_FALTAN=0
	for SIZE in "${SELECT_SIZES[@]}"; do
		if ! grep -qE "^SelectProbe: size $SIZE ok " "$SELECT_LOG"; then
			echo "  FALLO: el selector no aprobó el tamaño '$SIZE'"
			SELECT_FALTAN=$((SELECT_FALTAN + 1))
		fi
	done
	if ! grep -qE "^SelectProbe: done sizes=[0-9]+$" "$SELECT_LOG"; then
		echo "  FALLO: el harness del selector no llegó al final"
		SELECT_FALTAN=$((SELECT_FALTAN + 1))
	fi
	if [ "$SELECT_FALTAN" -ne 0 ]; then
		FALLOS=$((FALLOS + 1))
	else
		echo "  ok (${#SELECT_SIZES[@]} tamaños)"
	fi
	if grep -q '^SelectProbe: .*: every raider is free' "$SELECT_LOG"; then
		echo "  aviso: ningún raider tiene precio; la confirmación de desbloqueo no se probó"
	fi
fi
fase_fin
fi  # selector

for ARENA in HollowWoods AshDunes Gloomfen; do
	case "$ARENA" in
		HollowWoods) PASO=bosque ;;
		AshDunes) PASO=dunas ;;
		*) PASO=cienaga ;;
	esac
	corre "$PASO" || continue
	echo "== soak $ARENA (${SECS}s de partida) =="
	fase
	LOG="$LOGDIR/soak_$ARENA.log"
	RECETA_ARENA=""
	if [ "$ARENA" = "HollowWoods" ]; then
		RECETA_ARENA="$RECETA_PASEO"
	fi
	BONK_ARENA="res://scenes/world/$ARENA.tscn" BONK_GODMODE=1 BONK_SEED=4242 \
		BONK_GAME_SEED=4242 BONK_SAVE_PATH="$(save_path_for "$ARENA")" \
		env ${RECETA_ARENA:+BONK_RELIEF_RECIPE=$RECETA_ARENA} \
		godot --headless --fixed-fps 60 --quit-after "$FRAMES" \
		res://scenes/tests/ArenaProbe.tscn >"$LOG" 2>&1

	# El relieve primero: sus barridos se miran aunque un chequeo de abajo
	# corte la vuelta con `continue`.
	if [ "$ARENA" = "HollowWoods" ]; then
		chequear_receta "$LOG" "$RECETA_PASEO" puente
		chequear_relieve "$LOG" paseo
	fi

	if log_has_errors "$LOG"; then
		echo "  FALLO: errores en tiempo de ejecución"
		show_log_errors "$LOG"
		FALLOS=$((FALLOS + 1))
		fase_fin
		continue
	fi

	# El harness imprime "frame N ..." cada 120 frames dibujados, los mismos
	# que cuenta --quit-after (no ticks de física); la última debe alcanzar el
	# total pedido, si no la corrida murió o se colgó antes.
	REPORTES=$(grep -c '^frame ' "$LOG")
	ESPERADO=$(( FRAMES / 120 ))
	if [ "$REPORTES" -lt "$ESPERADO" ]; then
		echo "  FALLO: terminó antes de tiempo ($REPORTES/$ESPERADO reportes)"
		tail -15 "$LOG"
		FALLOS=$((FALLOS + 1))
		continue
	fi

	# Una corrida GODMODE no se acaba. Si el probe saltó la puerta de
	# niebla por partida terminada, el raider inmortal murió: eso es un
	# fallo, no una exención.
	if grep -q '^Probe fog: skipped' "$LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		grep -n '^Probe fog: skipped\|^Run ended: ' "$LOG" | head -3
		FALLOS=$((FALLOS + 1))
		continue
	fi

	NIVEL=$(grep '^frame ' "$LOG" | tail -1 | sed -n 's/.*level=\([0-9]\{1,\}\).*/\1/p')
	if [ -z "$NIVEL" ]; then
		echo "  FALLO: no se pudo leer el nivel del log (¿cambió el formato de ArenaProbe?)"
		FALLOS=$((FALLOS + 1))
		continue
	fi
	CHESTS=$(grep -c 'Chest opened:' "$LOG")
	ALTARES=$(grep -c 'Altar charged:' "$LOG")
	# "Portal used: exit" es un cambio de etapa, no un teletransporte
	# dentro del mapa: no cuenta como interactuable ejercitado.
	PORTALES=$(grep 'Portal used:' "$LOG" | grep -vc 'Portal used: exit')
	echo "  nivel=$NIVEL cofres=$CHESTS altares=$ALTARES portales=$PORTALES"
	fase_fin

	chequear_tope_cofres "$LOG"

	# Cobertura: un soak que no sube de nivel ni toca un interactuable no
	# probó gran cosa, aunque no haya reventado.
	if [ "$NIVEL" -lt 3 ]; then
		echo "  FALLO (cobertura): el raider no pasó de nivel $NIVEL — ¿el arma no hace daño?"
		FALLOS=$((FALLOS + 1))
	fi
	INTERACCIONES=$(( INTERACCIONES + CHESTS + ALTARES + PORTALES ))
done

# --- Recetas del relieve ------------------------------------------------------
# El Bosque Hueco arma una receta distinta según la semilla (ReliefRecipes):
# cada soak largo juega una sola (ver RECETA_PASEO). Este paso arranca CADA
# receta, forzada con BONK_RELIEF_RECIPE, en dos semillas y le pasa el grep
# de errores y los barridos del relieve, y exige su trazado de verdad (no el
# de reserva) con su pieza propia, así ninguna receta queda sin probar. La
# lista sale de ReliefRecipes.IDS: una receta nueva entra sola. BONK_STAGE_FAST=1
# apaga el aviso de niebla de una corrida corta (en 5 s nadie explora nada).
RECETAS_SEMILLAS=(4242 7)
RECETAS_FRAMES=300
if corre recetas; then
echo "== recetas del relieve (HollowWoods, ${#RECETAS_SEMILLAS[@]} semillas por receta) =="
fase
RECETAS=()
# Los ids de IDS, desde su línea hasta la que cierra la lista: así sirve
# aunque la lista ocupe varias líneas.
read -r -a RECETAS <<< "$(awk '/^const IDS: /{on=1} on{print} on && /\]$/{exit}' \
	scripts/world/run/terrain/relief_recipes.gd | grep -o '&"[a-z_]*"' | tr -d '&"' | tr '\n' ' ')"
if [ "${#RECETAS[@]}" -eq 0 ]; then
	echo "  FALLO: no se pudo leer la lista de recetas (IDS en relief_recipes.gd)"
	FALLOS=$((FALLOS + 1))
fi
for RECETA in ${RECETAS[@]+"${RECETAS[@]}"}; do
	for SEMILLA in "${RECETAS_SEMILLAS[@]}"; do
		RECETA_LOG="$LOGDIR/receta_${RECETA}_$SEMILLA.log"
		BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED="$SEMILLA" \
			BONK_GAME_SEED="$SEMILLA" BONK_STAGE_FAST=1 BONK_RELIEF_RECIPE="$RECETA" \
			BONK_SAVE_PATH="$(save_path_for "receta_${RECETA}_$SEMILLA")" \
			godot --headless --fixed-fps 60 --quit-after "$RECETAS_FRAMES" \
			res://scenes/tests/ArenaProbe.tscn >"$RECETA_LOG" 2>&1
		echo "  $RECETA semilla=$SEMILLA: $(grep -m1 '^Relief pieces: ' "$RECETA_LOG" \
			| sed 's/^Relief pieces: hollow_woods recipe=[a-z_]* //')"
		if log_has_errors "$RECETA_LOG"; then
			echo "  FALLO: errores en tiempo de ejecución ($RECETA, semilla $SEMILLA)"
			show_log_errors "$RECETA_LOG"
			FALLOS=$((FALLOS + 1))
		fi
		chequear_receta "$RECETA_LOG" "$RECETA"
		# Con las semillas fijas, cada receta cabe entera: el de reserva es un
		# trazado de emergencia y probarlo aquí escondería una receta rota.
		if ! grep -qE "^Relief layout: hollow_woods .* fallback=false .* recipe=$RECETA\$" \
				"$RECETA_LOG"; then
			echo "  FALLO: el arranque de '$RECETA' cayó en su trazado de reserva (semilla $SEMILLA)"
			grep -n '^Relief layout: ' "$RECETA_LOG" | head -3
			FALLOS=$((FALLOS + 1))
		fi
		chequear_relieve "$RECETA_LOG"
	done
done
fase_fin
fi  # recetas

# --- Soak de etapa ------------------------------------------------------
# El cuarto soak es el único que cruza de mapa: con BONK_STAGE_FAST=1 la
# etapa se supera a los 60 s sin jefe, el harness se queda 70 s más (para
# que la rampa pseudo-infinita registre un minuto) y cruza el portal.
# Queda FUERA de la cuenta de interactuables a propósito: mide el cambio
# de etapa, no la cobertura de un mapa.
# Este soak necesita el DOBLE de reloj que los otros: 60 s hasta la puerta,
# 70 s de espera deliberada para que la rampa pseudo-infinita registre un
# minuto, y después cruzar el mapa hasta un portal que aparece a 40 m o más.
# Con 240 s el recorrido llega justo y falla por varianza: el mundo SÍ es
# reproducible (BONK_GAME_SEED fija cartas, spawns, scatter y relieve),
# pero el orden de contactos de la física diverge y la partida con él.
if corre etapa; then
STAGE_SECS=$(( SECS * 2 ))
STAGE_FRAMES=$(( STAGE_SECS * 60 ))
echo "== soak etapa (HollowWoods, BONK_STAGE_FAST, ${STAGE_SECS}s de partida) =="
fase
STAGE_LOG="$LOGDIR/soak_stage.log"
BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED=4242 \
	BONK_GAME_SEED=4242 BONK_STAGE_FAST=1 BONK_SAVE_PATH="$(save_path_for stage)" \
	godot --headless --fixed-fps 60 --quit-after "$STAGE_FRAMES" \
	res://scenes/tests/ArenaProbe.tscn >"$STAGE_LOG" 2>&1

if log_has_errors "$STAGE_LOG"; then
	echo "  FALLO: errores en tiempo de ejecución"
	show_log_errors "$STAGE_LOG"
	FALLOS=$((FALLOS + 1))
else
	AVANCES=$(grep -c '^Stage advanced: ' "$STAGE_LOG")
	SWEEPS_SUCIOS=$(grep '^Stage sweep: ' "$STAGE_LOG" | grep -cv 'enemies=0 gems=0 orbs=0 chests=0 altars=0 beacons=0 pickups=0 vendors=0 possessed=0')
	CARRIES=$(grep -c '^Stage carry: ' "$STAGE_LOG")
	# Las líneas van en PARES (una antes del cruce y otra después). Cada
	# par tiene que coincidir consigo mismo; entre un cruce y el siguiente
	# el equipo sí crece, así que compararlas todas contra todas sería
	# exigir que la partida no avance.
	PARES_ROTOS=$(grep '^Stage carry: ' "$STAGE_LOG" \
		| awk 'NR % 2 == 1 { prev = $0; next } { if ($0 != prev) bad++ } END { print bad + 0 }')
	CIELO_TRAS_AVANCE=$(sed -n '/^Stage advanced: /,$p' "$STAGE_LOG" | grep -c '^Sky event: ')
	echo "  avances=$AVANCES sweeps_sucios=$SWEEPS_SUCIOS carries=$CARRIES pares_rotos=$PARES_ROTOS cielo_tras_avance=$CIELO_TRAS_AVANCE"
	fase_fin
	if grep -q '^Probe fog: skipped' "$STAGE_LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -q 'Exit portal opened' "$STAGE_LOG"; then
		echo "  FALLO: la etapa nunca abrió su portal de salida"
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -q '^Stage advanced: 1 -> 2 (ash_dunes)' "$STAGE_LOG"; then
		echo "  FALLO: no se cruzó de Bosque Hueco a Dunas de Ceniza"
		FALLOS=$((FALLOS + 1))
	fi
	if [ "$SWEEPS_SUCIOS" -ne 0 ]; then
		echo "  FALLO: un cambio de etapa dejó objetos vivos"
		grep '^Stage sweep: ' "$STAGE_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	# Dos líneas por avance (antes y después) e idénticas entre sí: si el
	# equipo perdiera algo al cruzar, el par no coincidiría.
	if [ "$CARRIES" -lt 2 ] || [ $((CARRIES % 2)) -ne 0 ] || [ "$PARES_ROTOS" -ne 0 ]; then
		echo "  FALLO: el equipo no cruzó intacto ($CARRIES línea(s), $PARES_ROTOS par(es) roto(s))"
		grep '^Stage carry: ' "$STAGE_LOG" | head -6
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -qE '^Stage carry: level=([2-9]|[0-9]{2,}) weapons=[1-9]' "$STAGE_LOG"; then
		echo "  FALLO: el equipo cruzó sin nivel ni armas"
		FALLOS=$((FALLOS + 1))
	fi
	# El director sobrevive al cambio de mapa: si no volviera a cachear
	# el Sol de la arena nueva, este evento de cielo no saldría.
	chequear_tope_cofres "$STAGE_LOG"
	chequear_relieve "$STAGE_LOG"
	if [ "$CIELO_TRAS_AVANCE" -eq 0 ]; then
		echo "  FALLO: ningún evento de cielo tras el cambio de etapa"
		FALLOS=$((FALLOS + 1))
	fi
fi
fi  # etapa

# --- Soak de co-op ------------------------------------------------------
# El quinto soak es el único con DOS raiders: prueba el reparto de party
# (RunSystems._spawn_party lee Coop antes de instanciar), la pantalla
# dividida, el cruce de etapa con dos cuerpos y —lo que ningún soak solo
# puede alcanzar— el ciclo derribo/reanimación. BONK_DOWN_NOW derriba al
# slot 1 a propósito: esperar a que la horda lo elija no es una prueba.
# Fuera de la cuenta de interactuables, como el de etapa.
if corre coop; then
echo "== soak co-op (HollowWoods, 2 raiders, ${SECS}s de partida) =="
fase
COOP_LOG="$LOGDIR/soak_coop.log"
# BONK_GRAPHICS=1: el co-op corre en calidad Media porque
# es el único soak con pantalla dividida, y el preset tiene que llegar a
# las SubViewports además del sol de cada etapa.
BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_PLAYERS=2 BONK_STAGE_FAST=1 \
	BONK_GODMODE=1 BONK_DOWN_NOW=45 BONK_SEED=4242 BONK_GAME_SEED=4242 \
	BONK_GRAPHICS=1 BONK_SAVE_PATH="$(save_path_for coop)" BONK_RELIEF_RECIPE="$RECETA_COOP" \
	godot --headless --fixed-fps 60 --quit-after "$FRAMES" \
	res://scenes/tests/ArenaProbe.tscn >"$COOP_LOG" 2>&1
chequear_receta "$COOP_LOG" "$RECETA_COOP"

if log_has_errors "$COOP_LOG"; then
	echo "  FALLO: errores en tiempo de ejecución"
	show_log_errors "$COOP_LOG"
	FALLOS=$((FALLOS + 1))
else
	COOP_REPORTES=$(grep -c '^frame ' "$COOP_LOG")
	COOP_ESPERADO=$(( FRAMES / 120 ))
	COOP_AVANCES=$(grep -c '^Stage advanced: ' "$COOP_LOG")
	COOP_REVIVES=$(grep -c '^Player revived: ' "$COOP_LOG")
	COOP_SUCIOS=$(grep '^Stage sweep: ' "$COOP_LOG" | grep -cv 'enemies=0 gems=0 orbs=0 chests=0 altars=0 beacons=0 pickups=0 vendors=0 possessed=0')
	echo "  avances=$COOP_AVANCES reanimaciones=$COOP_REVIVES sweeps_sucios=$COOP_SUCIOS"
	fase_fin
	if [ "$COOP_REPORTES" -lt "$COOP_ESPERADO" ] && [ "$COOP_AVANCES" -eq 0 ]; then
		echo "  FALLO: terminó antes de tiempo ($COOP_REPORTES/$COOP_ESPERADO reportes)"
		tail -15 "$COOP_LOG"
		FALLOS=$((FALLOS + 1))
	fi
	# Contado sobre los GRUPOS después de _spawn_party, no sobre el
	# interruptor: una party que salió corta es justo lo que esto detecta.
	if ! grep -q '^ArenaProbe: players=2 ' "$COOP_LOG"; then
		echo "  FALLO: la party no arrancó con dos raiders"
		grep -n '^ArenaProbe: players=' "$COOP_LOG" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	if [ "$COOP_AVANCES" -lt 1 ]; then
		echo "  FALLO: la party de dos no cruzó de etapa"
		FALLOS=$((FALLOS + 1))
	fi
	if [ "$COOP_SUCIOS" -ne 0 ]; then
		echo "  FALLO: un cambio de etapa en co-op dejó objetos vivos"
		grep '^Stage sweep: ' "$COOP_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	if [ "$COOP_REVIVES" -lt 1 ]; then
		echo "  FALLO: nadie reanimó a nadie (¿BONK_DOWN_NOW no derribó, o el rescate no llega?)"
		grep -n '^Party: \|forced down' "$COOP_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	if grep -q '^Probe fog: skipped' "$COOP_LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		FALLOS=$((FALLOS + 1))
	fi
	chequear_tope_cofres "$COOP_LOG"
	chequear_relieve "$COOP_LOG"
	# El preset Media aplicado a un sol real con las dos vistas ya armadas, y
	# su MSAA 2x (msaa=1) en el viewport raíz.
	if ! grep -q '^Graphics: quality=1 scale=0.75 suns=1 views=2 msaa=1$' "$COOP_LOG"; then
		echo "  FALLO: el preset gráfico no llegó al sol, a las dos vistas o al MSAA"
		grep -n '^Graphics: ' "$COOP_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
fi
fi  # coop

# --- Soak del jefe de etapa ------------------------------------------------
# El sexto soak es el único que llega a un JEFE DE ETAPA y lo mata. Ningún
# otro llega a su hora (el minuto 7), y BONK_STAGE_FAST quita la mitad de jefe de la
# puerta. Aquí BONK_STAGE_BOSS_AT trae a Mythos a los 60 s (con su presagio
# desde los 30) y BONK_STAGE_GOAL acorta SOLO la mitad de tiempo. Mythos tiene
# arena propia: el soak mide su VIAJE entero al Templo del sol en
# revisar_mythos (tools/revisar_mythos.sh): presagio, cinemática, botín del
# bosque, un solo mundo, la pelea con su infierno, la puerta que abre su
# muerte, el portal que no se cierra, los relojes quietos y el cruce. Los
# chequeos de errores, reportes, partida terminada, receta, barridos, cofres
# y relieve del bosque quedan aquí, como siempre. Fuera de la cuenta de
# interactuables, como el de etapa.
# A los 60 s y no más tarde: la pelea dura entre 2 y 3 minutos y el raider
# tiene que cruzar el portal después. BONK_MINI_BOSS_AT deja a la Langosta
# Azul fuera de este soak (su viaje del minuto 5 se llevaba al equipo justo
# cuando iba hacia el portal); la mide el soak del minijefe.
if corre mythos; then
MYTHOS_SECS=450
MYTHOS_FRAMES=$(( MYTHOS_SECS * 60 ))
echo "== soak jefe de etapa (HollowWoods, Mythos, ${MYTHOS_SECS}s de partida) =="
fase
MYTHOS_LOG="$LOGDIR/soak_mythos.log"
BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED=4242 \
	BONK_GAME_SEED=4242 BONK_STAGE_BOSS_AT=60 BONK_STAGE_GOAL=90 BONK_MINI_BOSS_AT=100000 \
	BONK_BOSS_HURT_AT=80,150 \
	BONK_SAVE_PATH="$(save_path_for mythos)" BONK_RELIEF_RECIPE="$RECETA_MYTHOS" \
	godot --headless --fixed-fps 60 --quit-after "$MYTHOS_FRAMES" \
	res://scenes/tests/ArenaProbe.tscn >"$MYTHOS_LOG" 2>&1
chequear_receta "$MYTHOS_LOG" "$RECETA_MYTHOS"

if log_has_errors "$MYTHOS_LOG"; then
	echo "  FALLO: errores en tiempo de ejecución"
	show_log_errors "$MYTHOS_LOG"
	FALLOS=$((FALLOS + 1))
else
	MYTHOS_REPORTES=$(grep -c '^frame ' "$MYTHOS_LOG")
	MYTHOS_ESPERADO=$(( MYTHOS_FRAMES / 120 ))
	MYTHOS_VIDAS=$(grep -c '^Mythos scaling: life=' "$MYTHOS_LOG")
	MYTHOS_MUERTES=$(grep -c '^Stage boss slain: Mythos at ' "$MYTHOS_LOG")
	MYTHOS_SUCIOS=$(grep '^Stage sweep: ' "$MYTHOS_LOG" | grep -cv 'enemies=0 gems=0 orbs=0 chests=0 altars=0 beacons=0 pickups=0 vendors=0 possessed=0')
	MYTHOS_PELEA=$(sed -n 's/^Mythos fight over: took=\([0-9.]*\)s.*/\1/p' "$MYTHOS_LOG" | head -1)
	echo "  vidas=$MYTHOS_VIDAS muertes=$MYTHOS_MUERTES pelea=${MYTHOS_PELEA:-?}s sweeps_sucios=$MYTHOS_SUCIOS"
	fase_fin
	if [ "$MYTHOS_REPORTES" -lt "$MYTHOS_ESPERADO" ] \
		&& ! grep -q '^Stage advanced: 1 -> 2 ' "$MYTHOS_LOG"; then
		echo "  FALLO: terminó antes de tiempo ($MYTHOS_REPORTES/$MYTHOS_ESPERADO reportes)"
		tail -15 "$MYTHOS_LOG"
		FALLOS=$((FALLOS + 1))
	fi
	if grep -q '^Probe fog: skipped' "$MYTHOS_LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		FALLOS=$((FALLOS + 1))
	fi
	# El viaje entero: ver tools/revisar_mythos.sh.
	revisar_mythos "$MYTHOS_LOG"
	if [ "$MYTHOS_SUCIOS" -ne 0 ]; then
		echo "  FALLO: el cambio de etapa dejó objetos vivos"
		grep '^Stage sweep: ' "$MYTHOS_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	chequear_tope_cofres "$MYTHOS_LOG"
	chequear_relieve "$MYTHOS_LOG"
fi
fi  # mythos

# --- Soak del jefe de etapa sin su arena -----------------------------------
# El camino de un jefe de etapa SIN fila en BossArenaCatalog: BONK_ARENA_OFF
# saca la fila de Mythos de la búsqueda y Mythos llega al Bosque Hueco como
# un jefe sin arena propia (el mismo camino de los Ancestrales de los otros
# mapas). Lo que sigue es el paso del jefe de etapa en el mapa, tal como era
# antes del viaje, con el interruptor delante.
# El sexto soak es el único que llega a un JEFE DE ETAPA y lo mata. Ningún
# otro alcanza el minuto 11, y BONK_STAGE_FAST quita la mitad de jefe de la
# puerta. Aquí BONK_STAGE_BOSS_AT trae a Mythos a los 60 s y BONK_STAGE_GOAL
# acorta SOLO la mitad de tiempo: la puerta sigue esperando su muerte. Mide
# la llegada con su calma (el mundo congelado), al menos un renacer, la
# muerte final, la puerta, el portal y el cruce de etapa. Fuera de la cuenta
# de interactuables, como el de etapa.
# A los 60 s y no más tarde: la pelea dura entre 2 y 3 minutos y el raider
# tiene que cruzar el portal después. BONK_MINI_BOSS_AT deja a la Langosta
# Azul fuera de este soak (su viaje del minuto 5 se llevaba al equipo justo
# cuando iba hacia el portal); la mide el soak del minijefe.
# BONK_LUCKY_REWARD=points: los dos bloques de la suerte que suelta Mythos
# pagan puntos. Con la tabla al azar, uno de cada diez despierta a un jefe,
# que detiene el reloj de etapa mientras vive: el raider no alcanza a matarlo
# y la puerta no se abre dentro del soak.
if corre mythos_bosque; then
MYTHOS_SECS=450
MYTHOS_FRAMES=$(( MYTHOS_SECS * 60 ))
echo "== soak jefe de etapa sin su arena (HollowWoods, Mythos en el bosque, ${MYTHOS_SECS}s de partida) =="
fase
MYTHOS_LOG="$LOGDIR/soak_mythos_bosque.log"
BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED=4242 \
	BONK_GAME_SEED=4242 BONK_STAGE_BOSS_AT=60 BONK_STAGE_GOAL=90 BONK_MINI_BOSS_AT=100000 \
	BONK_BOSS_HURT_AT=80,150 \
	BONK_ARENA_OFF=mythos BONK_LUCKY_REWARD=points \
	BONK_SAVE_PATH="$(save_path_for mythos_bosque)" BONK_RELIEF_RECIPE="$RECETA_MYTHOS" \
	godot --headless --fixed-fps 60 --quit-after "$MYTHOS_FRAMES" \
	res://scenes/tests/ArenaProbe.tscn >"$MYTHOS_LOG" 2>&1
chequear_receta "$MYTHOS_LOG" "$RECETA_MYTHOS"

if log_has_errors "$MYTHOS_LOG"; then
	echo "  FALLO: errores en tiempo de ejecución"
	show_log_errors "$MYTHOS_LOG"
	FALLOS=$((FALLOS + 1))
else
	MYTHOS_REPORTES=$(grep -c '^frame ' "$MYTHOS_LOG")
	MYTHOS_ESPERADO=$(( MYTHOS_FRAMES / 120 ))
	MYTHOS_VIDAS=$(grep -c '^Mythos scaling: life=' "$MYTHOS_LOG")
	MYTHOS_MUERTES=$(grep -c '^Stage boss slain: Mythos at ' "$MYTHOS_LOG")
	MYTHOS_SUCIOS=$(grep '^Stage sweep: ' "$MYTHOS_LOG" | grep -cv 'enemies=0 gems=0 orbs=0 chests=0 altars=0 beacons=0 pickups=0 vendors=0 possessed=0')
	MYTHOS_PELEA=$(sed -n 's/^Mythos fight over: took=\([0-9.]*\)s.*/\1/p' "$MYTHOS_LOG" | head -1)
	echo "  vidas=$MYTHOS_VIDAS muertes=$MYTHOS_MUERTES pelea=${MYTHOS_PELEA:-?}s sweeps_sucios=$MYTHOS_SUCIOS"
	fase_fin
	if [ "$MYTHOS_REPORTES" -lt "$MYTHOS_ESPERADO" ] \
		&& ! grep -q '^Stage advanced: 1 -> 2 ' "$MYTHOS_LOG"; then
		echo "  FALLO: terminó antes de tiempo ($MYTHOS_REPORTES/$MYTHOS_ESPERADO reportes)"
		tail -15 "$MYTHOS_LOG"
		FALLOS=$((FALLOS + 1))
	fi
	if grep -q '^Probe fog: skipped' "$MYTHOS_LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -q '^Boss spawned: Mythos at ' "$MYTHOS_LOG"; then
		echo "  FALLO: Mythos nunca llegó (¿HollowWoods perdió su stage_boss_scene?)"
		grep -n '^Boss spawned: ' "$MYTHOS_LOG" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# La calma: ninguna vida cambió y nada apareció mientras duró la cinemática.
	if ! grep -qE '^Probe calm: .* changed=0 born=0 ' "$MYTHOS_LOG"; then
		echo "  FALLO: el mundo no quedó congelado durante la calma de llegada"
		grep -n '^Probe calm: ' "$MYTHOS_LOG" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Mythos pelea solo: quemó a la horda que quedaba y no apareció nadie más.
	if ! grep -qE '^Probe alone: held=true .* others_max_after_purge=0 ' "$MYTHOS_LOG"; then
		echo "  FALLO: hubo enemigos normales durante la pelea con Mythos"
		grep -n '^Probe alone: \|^Mythos purge: \|^Spawns ' "$MYTHOS_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	# ...y al terminar devolvió el HUD, el mundo y el reloj.
	if ! grep -qE '^Probe stage: reason=calm_end hud_visible=true .* cinematic_camera=false .* world_frozen=false clock_running=true$' "$MYTHOS_LOG"; then
		echo "  FALLO: la cinemática no devolvió el HUD, el mundo o el reloj"
		grep -n '^Probe stage: ' "$MYTHOS_LOG" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Una línea de escalado por vida: la de llegada y la de cada renacer.
	if [ "$MYTHOS_VIDAS" -lt 2 ]; then
		echo "  FALLO: Mythos no renació ni una vez ($MYTHOS_VIDAS línea(s) de escalado)"
		FALLOS=$((FALLOS + 1))
	fi
	# Health.died sale UNA vez: de ahí cuelgan la puerta, el respiro y el botín.
	if [ "$MYTHOS_MUERTES" -ne 1 ]; then
		echo "  FALLO: 'Stage boss slain: Mythos' salió $MYTHOS_MUERTES vez/veces (debe ser 1)"
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -qE '^Stage gate: time=[0-9.]+ boss=true$' "$MYTHOS_LOG"; then
		echo "  FALLO: la puerta de etapa no se abrió con la muerte del jefe"
		grep -n '^Stage gate: ' "$MYTHOS_LOG" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -q 'Exit portal opened' "$MYTHOS_LOG"; then
		echo "  FALLO: la etapa nunca abrió su portal de salida"
		FALLOS=$((FALLOS + 1))
	fi
	if ! grep -q '^Stage advanced: 1 -> 2 (ash_dunes)' "$MYTHOS_LOG"; then
		echo "  FALLO: no se cruzó de Bosque Hueco a Dunas de Ceniza"
		FALLOS=$((FALLOS + 1))
	fi
	if [ "$MYTHOS_SUCIOS" -ne 0 ]; then
		echo "  FALLO: el cambio de etapa dejó objetos vivos"
		grep '^Stage sweep: ' "$MYTHOS_LOG" | head -5
		FALLOS=$((FALLOS + 1))
	fi
	chequear_tope_cofres "$MYTHOS_LOG"
	chequear_relieve "$MYTHOS_LOG"
fi
fi  # mythos_bosque

# --- Soak del minijefe ------------------------------------------------------
# El séptimo soak es el único que ve al MINIJEFE del Bosque Hueco (la Langosta
# Azul) y revisa el VIAJE a su arena. Su minuto es el 3: BONK_MINI_BOSS_AT lo trae a
# los 150 s, con el presagio desde los 120. Lo que tiene que mostrar está en
# revisar_minijefe: el presagio, la cinemática, la ida, la pelea a solas, el
# portal, la vuelta y el bosque intacto. Fuera de la cuenta de interactuables,
# como el del jefe de etapa. Pasa igual con la canción puesta o sin ella.
#
# A los 150 s y no antes: mientras el equipo está en la arena del jefe (unos
# dos minutos entre la cinemática, la pelea y el portal) la niebla del bosque
# no avanza, y a la vuelta la horda ya no deja caminar al recorrido. Lo que
# la puerta de niebla del harness exige se explora antes del viaje, y con el
# viaje al minuto no alcanza. 390 s dejan ver la vuelta, el respiro y los
# spawns de regreso aunque el portal se cierre solo.
if corre minijefe; then
LOBSTER_SECS=390
LOBSTER_FRAMES=$(( LOBSTER_SECS * 60 ))
echo "== soak minijefe (HollowWoods, Langosta Azul, ${LOBSTER_SECS}s de partida) =="
fase
LOBSTER_LOG="$LOGDIR/soak_minijefe.log"
BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED=4242 \
	BONK_GAME_SEED=4242 BONK_MINI_BOSS_AT=150 \
	BONK_SAVE_PATH="$(save_path_for minijefe)" BONK_RELIEF_RECIPE="$RECETA_MINIJEFE" \
	godot --headless --fixed-fps 60 --quit-after "$LOBSTER_FRAMES" \
	res://scenes/tests/ArenaProbe.tscn >"$LOBSTER_LOG" 2>&1
chequear_receta "$LOBSTER_LOG" "$RECETA_MINIJEFE"

if log_has_errors "$LOBSTER_LOG"; then
	echo "  FALLO: errores en tiempo de ejecución"
	show_log_errors "$LOBSTER_LOG"
	FALLOS=$((FALLOS + 1))
else
	LOBSTER_REPORTES=$(grep -c '^frame ' "$LOBSTER_LOG")
	LOBSTER_ESPERADO=$(( LOBSTER_FRAMES / 120 ))
	LOBSTER_PELEA=$(sed -n 's/^Langosta Azul fight over: took=\([0-9.]*\)s.*/\1/p' "$LOBSTER_LOG" | head -1)
	LOBSTER_FUERA=$(sed -n 's/^Boss arena: back in .* away=\([0-9.]*\)s$/\1/p' "$LOBSTER_LOG" | head -1)
	echo "  pelea=${LOBSTER_PELEA:-?}s fuera_del_bosque=${LOBSTER_FUERA:-?}s"
	# Informativo: los frames de más de 33 ms de la cinemática y dónde cayeron.
	grep '^Probe mini frames: ' "$LOBSTER_LOG" | sed 's/^/  /' | head -1
	fase_fin
	if [ "$LOBSTER_REPORTES" -lt "$LOBSTER_ESPERADO" ] \
		&& ! grep -q '^Boss arena: back in ' "$LOBSTER_LOG"; then
		echo "  FALLO: terminó antes de tiempo ($LOBSTER_REPORTES/$LOBSTER_ESPERADO reportes)"
		tail -15 "$LOBSTER_LOG"
		FALLOS=$((FALLOS + 1))
	fi
	if grep -q '^Probe fog: skipped' "$LOBSTER_LOG"; then
		echo "  FALLO: la partida godmode terminó sola"
		FALLOS=$((FALLOS + 1))
	fi
	revisar_minijefe "$LOBSTER_LOG"
	chequear_tope_cofres "$LOBSTER_LOG"
fi
fi  # minijefe

# La cobertura de interactuables se mide SUMANDO las tres arenas, no por
# arena: el recorrido es aleatorio y la máscara irregular puede dejar una
# arena concreta muy fragmentada (hasta mask_min_open_fraction), así que
# exigirlo arena por arena falla por varianza legítima y entrena a ignorar
# la puerta de calidad. Que ninguna de las tres resuelva nada sí es señal.
# Por eso se mide solo cuando corrieron las tres.
if [ "$SECS" -ge 240 ] && corre bosque && corre dunas && corre cienaga \
		&& [ "$INTERACCIONES" -eq 0 ]; then
	echo "FALLO (cobertura): ningún interactuable se resolvió en NINGUNA arena"
	FALLOS=$((FALLOS + 1))
fi

echo
echo "Tiempo total: $(( SECONDS / 60 )) min $(( SECONDS % 60 )) s"
# Una corrida con VERIFICAR_PASOS (unos pasos) o con BONK_RELIEF_RECIPE (una
# sola receta en los soaks del bosque) no probó todo: nunca dice OK.
PARCIAL=""
[ -n "$PASOS" ] && PARCIAL="pasos: $PASOS"
[ -n "${BONK_RELIEF_RECIPE:-}" ] && PARCIAL="${PARCIAL:+$PARCIAL; }receta: $BONK_RELIEF_RECIPE"
if [ -n "$PARCIAL" ]; then
	if [ "$FALLOS" -eq 0 ]; then
		echo "VERIFICACIÓN PARCIAL ($PARCIAL) — logs en $LOGDIR"
		exit 0
	fi
	echo "VERIFICACIÓN FALLIDA: $FALLOS problema(s) ($PARCIAL) — logs en $LOGDIR"
	exit 1
fi
if [ "$FALLOS" -eq 0 ]; then
	echo "VERIFICACIÓN OK — logs en $LOGDIR"
	exit 0
fi
echo "VERIFICACIÓN FALLIDA: $FALLOS problema(s) — logs en $LOGDIR"
exit 1
