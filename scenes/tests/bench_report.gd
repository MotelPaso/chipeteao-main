class_name BenchReport
extends RefCounted
## Resultados del benchmark de reescalado: estadísticas de cada modo, la tabla
## en Markdown, el JSON de la máquina y la comparación entre máquinas (lee
## todos los JSON que haya en la carpeta de resultados).
## Solo escribe archivos; no toca la partida.

## Un frame más lento que esto (ms) es un tirón que el jugador nota.
const HITCH_MS: float = 33.3
## Prefijo de los archivos por máquina (la comparación los busca por él).
const FILE_PREFIX := "reescalado-"
const COMPARISON_FILE := "COMPARACION.md"

var target_fps: float = 60.0
var machine: Dictionary = {}
## [{players, rows: [{id, label, scale, render, fps_avg, fps_low1, ...}]}]
var groups: Array[Dictionary] = []


func _init(fps_goal: float, temporal_name: String) -> void:
	target_fps = fps_goal
	machine = _machine_info(temporal_name)


## Agrega el resultado de un grupo de jugadores ya medido.
func add_group(players: int, rows: Array[Dictionary]) -> void:
	groups.append({"players": players, "rows": rows})


## Fila de la tabla a partir de los tiempos de frame (ms) de un modo.
static func make_row(mode: Dictionary, label: String, scale: float, render: String,
		samples: PackedFloat32Array, enemies_avg: float) -> Dictionary:
	var row := {"id": mode.id, "label": label, "scale": scale, "render": render,
			"frames": samples.size(), "enemies": roundf(enemies_avg)}
	if samples.is_empty():
		row.merge({"fps_avg": 0.0, "fps_low1": 0.0, "p95_ms": 0.0, "hitches_min": 0.0})
		return row
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	var hitches := 0
	for ms in sorted:
		total += ms
		if ms > HITCH_MS:
			hitches += 1
	# 1% bajo: el promedio del 1% de frames más lentos, pasado a FPS.
	var worst := maxi(sorted.size() / 100, 1)
	var worst_total := 0.0
	for i in worst:
		worst_total += sorted[sorted.size() - 1 - i]
	row.fps_avg = snappedf(1000.0 * sorted.size() / total, 0.1)
	row.fps_low1 = snappedf(1000.0 * worst / worst_total, 0.1)
	row.p95_ms = snappedf(sorted[int((sorted.size() - 1) * 0.95)], 0.01)
	row.hitches_min = snappedf(hitches / (total / 60000.0), 0.1)
	return row


## Escribe el .md y el .json de esta máquina y rehace la comparación.
## Devuelve la ruta del .md.
func write(out_dir: String) -> String:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stem := out_dir.path_join(FILE_PREFIX + String(machine.slug))
	_save_text(stem + ".json", JSON.stringify(
			{"machine": machine, "target_fps": target_fps, "groups": groups}, "  "))
	_save_text(stem + ".md", markdown())
	_save_text(out_dir.path_join(COMPARISON_FILE), comparison(out_dir))
	return stem + ".md"


func markdown() -> String:
	var lines: PackedStringArray = []
	lines.append("# Benchmark de reescalado: %s" % machine.gpu)
	lines.append("")
	lines.append("- Fecha: %s" % machine.date)
	lines.append("- Sistema: %s · %s" % [machine.os, machine.cpu])
	lines.append("- Driver: %s (%s) · reescalado temporal: %s"
			% [machine.driver, machine.method, machine.temporal])
	lines.append("- Pantalla: %s a %s Hz · ventana del juego: %s"
			% [machine.screen, machine.refresh, machine.window])
	lines.append("- Partida: bot del soak, inmortal, semilla fija, sin vsync ni tope de FPS.")
	lines.append("- «1%% bajo» = FPS del 1%% de frames más lentos. Meta: %d FPS." % int(target_fps))
	for group: Dictionary in groups:
		lines.append("")
		lines.append("## %s" % _players_title(int(group.players)))
		lines.append("")
		lines.append("| Modo | Escala 3D | Resolución 3D | FPS prom. | 1% bajo | p95 (ms) | Tirones/min | Enemigos | ¿Fluido? |")
		lines.append("|---|---|---|---|---|---|---|---|---|")
		for row: Dictionary in group.rows:
			lines.append("| %s | %d%% | %s | %.0f | %.0f | %.1f | %.1f | %d | %s |" % [
					row.label, roundi(float(row.scale) * 100.0), row.render,
					row.fps_avg, row.fps_low1, row.p95_ms, row.hitches_min,
					int(row.enemies), _verdict(row)])
		lines.append("")
		lines.append("**Recomendado:** %s" % _best_label(group.rows))
	lines.append("")
	return "\n".join(lines)


## Tabla con todas las máquinas que dejaron su JSON en out_dir.
func comparison(out_dir: String) -> String:
	var runs: Array[Dictionary] = []
	for file in DirAccess.get_files_at(out_dir):
		if file.begins_with(FILE_PREFIX) and file.ends_with(".json"):
			var data: Variant = JSON.parse_string(
					FileAccess.get_file_as_string(out_dir.path_join(file)))
			if data is Dictionary and (data as Dictionary).has("groups"):
				runs.append(data)
	var lines: PackedStringArray = ["# Comparación de reescalado entre máquinas", ""]
	lines.append("Cada celda: FPS promedio / 1%% bajo. Meta: %d FPS en el 1%% bajo." % int(target_fps))
	for players: int in _all_player_counts(runs):
		lines.append("")
		lines.append("## %s" % _players_title(players))
		lines.append("")
		var header := "| Modo |"
		var rule := "|---|"
		for run: Dictionary in runs:
			header += " %s (%s) |" % [run.machine.gpu, run.machine.temporal]
			rule += "---|"
		lines.append(header)
		lines.append(rule)
		for mode_id: String in _all_mode_ids(runs):
			var line := "| %s |" % _generic_label(mode_id)
			for run: Dictionary in runs:
				var row := _find_row(run, players, mode_id)
				line += (" %.0f / %.0f |" % [row.fps_avg, row.fps_low1]) if not row.is_empty() else " — |"
			lines.append(line)
		var best := "| **Recomendado** |"
		for run: Dictionary in runs:
			best += " %s |" % _best_label(_group_rows(run, players))
		lines.append(best)
	lines.append("")
	return "\n".join(lines)


func _verdict(row: Dictionary) -> String:
	if float(row.fps_low1) >= target_fps:
		return "Sí"
	if float(row.fps_avg) >= target_fps:
		return "Con tirones"
	return "No"


## El modo de mejor imagen (las filas vienen ordenadas por calidad) cuyo 1%
## bajo llega a la meta.
func _best_label(rows: Array) -> String:
	for row: Dictionary in rows:
		if float(row.fps_low1) >= target_fps:
			return "%s (%.0f FPS prom., %.0f en el 1%% bajo)" % [row.label, row.fps_avg, row.fps_low1]
	return "ninguno llega a %d FPS estables" % int(target_fps)


static func _players_title(players: int) -> String:
	return "1 jugador" if players == 1 else "%d jugadores (pantalla dividida)" % players


## Nombre del modo sin la marca del reescalador (FSR 2.2 o MetalFX según la máquina).
static func _generic_label(mode_id: String) -> String:
	match mode_id:
		"nativo": return "Nativo (sin reescalar)"
		"temporal_calidad": return "Temporal Calidad (67%)"
		"temporal_equilibrado": return "Temporal Equilibrado (59%)"
		"temporal_rendimiento": return "Temporal Rendimiento (50%)"
		"fsr1_75": return "FSR 1 + preset Media (75%)"
		"fsr1_50": return "FSR 1 + preset Baja (50%)"
	return mode_id


static func _group_rows(run: Dictionary, players: int) -> Array:
	for group: Dictionary in run.groups:
		if int(group.players) == players:
			return group.rows
	return []


static func _find_row(run: Dictionary, players: int, mode_id: String) -> Dictionary:
	for row: Dictionary in _group_rows(run, players):
		if String(row.id) == mode_id:
			return row
	return {}


static func _all_player_counts(runs: Array[Dictionary]) -> Array[int]:
	var counts: Array[int] = []
	for run: Dictionary in runs:
		for group: Dictionary in run.groups:
			if not counts.has(int(group.players)):
				counts.append(int(group.players))
	counts.sort()
	return counts


static func _all_mode_ids(runs: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for run: Dictionary in runs:
		for group: Dictionary in run.groups:
			for row: Dictionary in group.rows:
				if not ids.has(String(row.id)):
					ids.append(String(row.id))
	return ids


static func _machine_info(temporal_name: String) -> Dictionary:
	var screen := DisplayServer.window_get_current_screen()
	var gpu := RenderingServer.get_video_adapter_name()
	var slug := gpu.to_lower().replace(" ", "-").validate_filename()
	return {
		"gpu": gpu,
		"slug": slug if not slug.is_empty() else "desconocida",
		"os": OS.get_name(),
		"cpu": OS.get_processor_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"method": RenderingServer.get_current_rendering_method(),
		"temporal": temporal_name,
		"screen": _size_text(DisplayServer.screen_get_size(screen)),
		"refresh": "%.0f" % DisplayServer.screen_get_refresh_rate(screen),
		"window": _size_text(DisplayServer.window_get_size()),
		"date": Time.get_datetime_string_from_system(false, true),
	}


static func _size_text(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


static func _save_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("BenchReport: cannot write '%s' (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(text)
