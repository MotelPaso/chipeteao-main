#!/usr/bin/env bash
# revisar_mythos <log>: lo que el soak del jefe de etapa tiene que mostrar del
# VIAJE de Mythos a su arena, de punta a punta: el presagio rojo, la
# cinemática entera con el mundo congelado (del bosque a la plaza del
# templo), el botín del bosque, un solo mundo mientras el equipo está fuera,
# la pelea en el Templo del sol con su infierno y su Rito del sol, el portal
# que no se cierra, los relojes quietos mientras espera y el cruce a la etapa
# siguiente. Suma un fallo por cada cosa que falte: no hay ramas que se salten
# una comprobación porque falte su línea de guarda.
#
# No se corre sola: tools/verificar.sh la carga (paso `mythos`) y también la
# corre sobre un log ya escrito: tools/verificar.sh --revisar-mythos <log>.
# Usa FALLOS, la cuenta de tools/verificar.sh.
#
# Las cuentas EXACTAS y las ausencias se toman en el tramo del log anterior a
# `Stage advanced: 1 -> 2`: los interruptores del soak siguen puestos después
# del cruce, y en las Dunas de Ceniza su Ancestral abre su propia puerta y su
# propio portal. Lo demás se lee en el log entero.

# Cada una de estas líneas sale EXACTAMENTE una vez antes del cruce.
MYTHOS_UNA_VEZ=(
	'^Boss omen: Mythos in=[0-9.]+s sun=\([0-9.,]+\)->\([0-9.,]+\) at [0-9.]+s$'
	'^Spawns held: stage boss fights alone at [0-9.]+s$'
	'^Boss arena: took stage loot gems=[0-9]+ orbs=[0-9]+ at [0-9.]+s$'
	'^Boss arena: left hollow_woods for sun_temple at [0-9.]+s party=[1-9][0-9]*$'
	'^Boss arena: entered sun_temple at [0-9.]+s$'
	'^Boss spawned: Mythos at [0-9.]+s$'
	'^Stage boss slain: Mythos at [0-9.]+s$'
	'^Stage gate: time=[0-9.]+ boss=true$'
	'^Boss arena: portal opened at [0-9.]+s closes_in=never$'
	'^Boss arena: advancing reason=portal at [0-9.]+s$'
	'^Stage sweep: enemies=0 gems=0 orbs=0 chests=0 altars=0 beacons=0 pickups=0 vendors=0 possessed=0$'
)
# Ninguna de estas sale antes del cruce: la puerta no se abre sin su jefe, el
# portal del mapa no aparece y el viaje termina por su salida, no abandonado.
MYTHOS_NUNCA=(
	'^Stage gate: .* boss=false$'
	'Exit portal opened'
	'^Boss arena: abandoned'
)
# Cada una sale exactamente una vez en el log entero (lo que se mide del viaje).
MYTHOS_VIAJE=(
	'^Probe trip loot: gems_left=0 orbs_left=0 banked_xp=[0-9]+ chests_kept=[0-9]+$'
	'^Probe trip party: at=abduction raiders=[1-9][0-9]* lost=0 '
	'^Probe trip party: at=arrived raiders=[1-9][0-9]* lost=0 '
	'^Probe trip party: at=fight raiders=[1-9][0-9]* lost=0 '
	'^Probe trip world: where=away arena_root=1 arena_bounds=1 terrain=1 enemy_spawner=1 world_environments=1 live=sun_temple map_markers=[0-9]+ stage_markers=0 overlay_markers=-?[0-9]+ maps_shown=0 director=suspended$'
	'^Probe stage: reason=forest hud_visible=false .*cinematic_camera=true .*world_frozen=true clock_running=false$'
	'^Probe stage: reason=plaza hud_visible=false .*cinematic_camera=true .*world_frozen=true clock_running=false$'
	'^Probe stage: reason=calm_end hud_visible=true .* cinematic_camera=false .* world_frozen=false clock_running=true$'
	'^Probe alone: held=true .* others_max_after_purge=0 '
	'^Boss cinematic: started calm=[0-9.]+s song=[a-z]+ audio=[A-Za-z]+ act=forest$'
	'^Boss cinematic: started calm=[0-9.]+s song=[a-z]+ audio=[A-Za-z]+ act=rebirth$'
	'^Boss cinematic: journey over after=[0-9.]+s skipped=false forest=[0-9.]+s$'
	'^Probe trip field: max_distance=[0-9.]+m clearing=[0-9.]+m outside_longest=[0-9.]+s inside_solid=0$'
	'^Probe trip hell: hell skipped=[0-9]+ interactable=[0-9]+ backdrop=[0-9]+ bodies=[0-9]+ pooled=[0-9]+ fx=[0-9]+ unburnt=0$'
	'^Probe trip braziers: total=([1-9][0-9]*) lit_at_arrival=0 lit_at_fight=\1$'
	'^Probe sky: tag=fight look=hell '
	'^Probe sky: tag=reborn look=hell '
	'^Probe sky: tag=charred look=charred '
	'^Probe trip drops: chests=[0-9]+ gems=[0-9]+ orbs=[0-9]+ pickups=[0-9]+ off_floor=0$'
	'^Probe trip portal: can_place=true near_point=[0-9.]+m cover_gap=[0-9.inf]+ rim_gap=[0-9.]+ arrow=true closes_in=never countdown=false prompt=true$'
	'^Probe portal wait: waited=[0-9.]+s run_time=\+0\.0 stage_time=\+0\.0 pseudo=0\.0 endless=\+0\.0 enemies=0 events=0$'
	'^Probe trip credit: stages_cleared_total=1 cleared_maps=hollow_woods stage_cleared=true$'
	'^Probe trip leftovers: tracked=[1-9][0-9]* alive=0 boss_arenas=0 cinematics=0 portals=0 transformations=0 orphans=0$'
	'^Probe hazards: reason=aftermath live=0 burning=0 tornados=0 waves=0 fireballs=0$'
	'^Stage advanced: 1 -> 2 \(ash_dunes\)'
	'^Stage boss slain: Mythos at [0-9.]+s$'
)
# El infierno del templo, en este orden, una vez cada uno.
MYTHOS_INFIERNO=(begin hell ascending reborn cooling charred)

revisar_mythos() {
	local log="$1"
	local patron veces
	if [ ! -s "$log" ]; then
		echo "  FALLO (mythos): no hay log del soak ($log)"
		FALLOS=$((FALLOS + 1))
		return
	fi
	local tramo
	tramo="$(sed -n '1,/^Stage advanced: 1 -> 2 /p' "$log")"
	for patron in "${MYTHOS_UNA_VEZ[@]}"; do
		veces=$(printf '%s\n' "$tramo" | grep -cE "$patron")
		if [ "$veces" -ne 1 ]; then
			echo "  FALLO (mythos): antes del cruce salió $veces vez/veces y debe salir 1: $patron"
			FALLOS=$((FALLOS + 1))
		fi
	done
	for patron in "${MYTHOS_NUNCA[@]}"; do
		veces=$(printf '%s\n' "$tramo" | grep -cE "$patron")
		if [ "$veces" -ne 0 ]; then
			echo "  FALLO (mythos): antes del cruce salió $veces vez/veces y no debe salir: $patron"
			FALLOS=$((FALLOS + 1))
		fi
	done
	for patron in "${MYTHOS_VIAJE[@]}"; do
		veces=$(grep -cE "$patron" "$log")
		if [ "$veces" -ne 1 ]; then
			echo "  FALLO (mythos): salió $veces vez/veces y debe salir 1: $patron"
			FALLOS=$((FALLOS + 1))
		fi
	done
	# El presagio tiñe la luz: el Sol de antes y el del presagio lleno difieren.
	local soles
	soles=$(sed -n 's/^Boss omen: Mythos .* sun=\(([0-9.,]*)\)->\(([0-9.,]*)\) at .*/\1 \2/p' "$log" | head -1)
	if [ -z "$soles" ] || [ "${soles% *}" = "${soles#* }" ]; then
		echo "  FALLO (mythos): el presagio no cambió la luz del mapa (sun=${soles:-?})"
		FALLOS=$((FALLOS + 1))
	fi
	# La puerta se abre con la muerte del jefe, no antes.
	local muere puerta
	muere=$(grep -nE '^Stage boss slain: Mythos at ' "$log" | head -1 | cut -d: -f1)
	puerta=$(grep -nE '^Stage gate: time=[0-9.]+ boss=true$' "$log" | head -1 | cut -d: -f1)
	if [ -z "$muere" ] || [ -z "$puerta" ] || [ "$puerta" -le "$muere" ]; then
		echo "  FALLO (mythos): la puerta de etapa no se abrió después de la muerte de Mythos (muerte=${muere:-?} puerta=${puerta:-?})"
		FALLOS=$((FALLOS + 1))
	fi
	# Un viaje no es un cambio de etapa hasta su salida: ningún barrido ni
	# acarreo antes de "advancing".
	local sale
	sale=$(grep -nE '^Boss arena: advancing reason=' "$log" | head -1 | cut -d: -f1)
	if [ -z "$sale" ] || sed -n "1,${sale}p" "$log" | grep -qE '^Stage (sweep|carry):'; then
		echo "  FALLO (mythos): hubo líneas de cambio de etapa antes de la salida del viaje (o no hubo salida)"
		FALLOS=$((FALLOS + 1))
	fi
	# La calma cubre el viaje entero: el bosque y la plaza, a 60 frames por segundo.
	if ! sed -n 's/^Probe calm: frames=\([0-9]*\) seconds=\([0-9.]*\) .* changed=0 born=0 .*/\1 \2/p' "$log" \
		| awk 'NF == 2 { n++; if ($1 + 0 < $2 * 60 - 1 || $2 + 0 < 20) bad = 1 } END { exit (n == 1 && !bad) ? 0 : 1 }'; then
		echo "  FALLO (mythos): la calma no cubrió el viaje entero, cambió una vida o nació algo"
		grep -n '^Probe calm: ' "$log" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Lo que el equipo se llevó del bosque se pagó entero, con el mundo ya devuelto.
	if ! grep -qE '^Probe trip loot paid: xp=([0-9]+) gained=\1 heals=[0-9]+ calm_active=false$' "$log"; then
		echo "  FALLO (mythos): el botín del bosque no se pagó entero, o se pagó dentro de la calma"
		grep -n '^Probe trip loot' "$log" | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Cada plano del viaje dice su línea, y ninguno deja decoración entre la
	# cámara y lo que filma.
	if ! grep -q '^Boss cinematic: shot=' "$log" \
		|| grep '^Boss cinematic: shot=' "$log" | grep -qv ' blocking=0 '; then
		echo "  FALLO (mythos): falta un plano de la cinemática, o alguno tiene decoración tapando lo que filma"
		grep -n '^Boss cinematic: shot=' "$log" | grep -v ' blocking=0 ' | head -4
		FALLOS=$((FALLOS + 1))
	fi
	# El infierno del templo: sus seis pasos, una vez cada uno y en orden.
	local paso previo=0 linea
	for paso in "${MYTHOS_INFIERNO[@]}"; do
		veces=$(printf '%s\n' "$tramo" | grep -cE "^Hell transformation: $paso ")
		linea=$(grep -nE "^Hell transformation: $paso " "$log" | head -1 | cut -d: -f1)
		if [ "$veces" -ne 1 ] || [ -z "$linea" ] || [ "$linea" -le "$previo" ]; then
			echo "  FALLO (mythos): el paso '$paso' del infierno salió $veces vez/veces o fuera de orden"
			FALLOS=$((FALLOS + 1))
		fi
		previo=${linea:-$previo}
	done
	# El cielo del templo cambia en cada paso: el infierno, el renacer y lo carbonizado.
	local cielos
	cielos=$(grep -E '^Probe sky: tag=(fight look=hell|reborn look=hell|charred look=charred) ' "$log" \
		| sed -n 's/.* sun=(\([0-9.,]*\)).*/\1/p' | sort -u | wc -l | tr -d ' ')
	if [ "$cielos" -ne 3 ]; then
		echo "  FALLO (mythos): el sol del templo no cambió en cada paso del infierno ($cielos soles distintos de 3)"
		grep -nE '^Probe sky: ' "$log" | head -4
		FALLOS=$((FALLOS + 1))
	fi
	# Cada Amanecer deja sus círculos a salvo en suelo pisable, fuera de toda cobertura.
	if grep -E '^Probe trip dawn: ' "$log" | grep -qvE ' off_walkable=0 over_cover=0 at '; then
		echo "  FALLO (mythos): un círculo a salvo del Amanecer cayó fuera del suelo pisable o sobre una cobertura"
		grep -nE '^Probe trip dawn: ' "$log" | grep -vE ' off_walkable=0 over_cover=0 at ' | head -3
		FALLOS=$((FALLOS + 1))
	fi
	# Mythos nunca pasa más de 3 s seguidos fuera del claro.
	if ! sed -n 's/^Probe trip field: .* outside_longest=\([0-9.]*\)s .*/\1/p' "$log" \
		| awk 'NF == 1 { n++; if ($1 + 0 > 3.0) bad = 1 } END { exit (n == 1 && !bad) ? 0 : 1 }'; then
		echo "  FALLO (mythos): Mythos pasó más de 3 s seguidos fuera del claro"
		grep -n '^Probe trip field: ' "$log" | head -2
		FALLOS=$((FALLOS + 1))
	fi
	# El Rito del sol sale al menos una vez en la pelea, con sus sellos, y
	# ninguno termina más veces de las que empezó (un golpe solar puede cortarlo).
	local ritos finales
	ritos=$(grep -cE '^Mythos rite: seals=[1-9][0-9]* charge=[0-9.]+s at [0-9.]+s$' "$log")
	finales=$(grep -cE '^Mythos rite: result=(broken|nova) lit=[0-9]+/[1-9][0-9]* ' "$log")
	if [ "$ritos" -lt 1 ] || [ "$finales" -gt "$ritos" ]; then
		echo "  FALLO (mythos): el Rito del sol no salió, o terminó más veces de las que empezó (ritos=$ritos finales=$finales)"
		FALLOS=$((FALLOS + 1))
	fi
	# Al menos dos vidas: la de llegada y la del renacer.
	veces=$(grep -c '^Mythos scaling: life=' "$log")
	if [ "$veces" -lt 2 ]; then
		echo "  FALLO (mythos): Mythos no renació ni una vez ($veces línea(s) de escalado)"
		FALLOS=$((FALLOS + 1))
	fi
	# El equipo cruzó entero: el par de acarreo del cruce coincide.
	local carry
	carry=$(grep '^Stage carry: ' "$log" | head -2 | sort -u | wc -l | tr -d ' ')
	if [ "$(grep -c '^Stage carry: ' "$log")" -lt 2 ] || [ "$carry" -ne 1 ]; then
		echo "  FALLO (mythos): el equipo no cruzó intacto a la etapa siguiente"
		grep -n '^Stage carry: ' "$log" | head -2
		FALLOS=$((FALLOS + 1))
	fi
	# Las Dunas de Ceniza tienen sus eventos de cielo.
	if ! sed -n '/^Stage advanced: 1 -> 2 /,$p' "$log" | grep -q '^Sky event: '; then
		echo "  FALLO (mythos): ningún evento de cielo tras el cruce"
		FALLOS=$((FALLOS + 1))
	fi
}
