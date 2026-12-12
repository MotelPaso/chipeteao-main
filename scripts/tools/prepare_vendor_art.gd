extends SceneTree
## Prepara los dibujos del herrero de la Armería a partir de las imágenes de
## Gemini (fondo blanco): quita el fondo de afuera rellenando desde los bordes
## de la imagen (el contorno negro del sticker separa fondo y personaje), sin
## halo blanco, y conserva el borde blanco del sticker y la sombra del piso.
## Después alinea las tres expresiones por los pies y el yunque, las recorta
## con el mismo marco (así el herrero no se mueve al cambiar de cara) y las
## guarda en assets/ui/vendor/.
##
## Córrelo desde la raíz del proyecto y luego reimporta:
##   godot --headless --path . -s res://scripts/tools/prepare_vendor_art.gd -- <carpeta de las jpg>
##   godot --headless --import
## No usa autoloads ni class_name del proyecto: es una herramienta suelta.

## Archivos de entrada (en la carpeta del argumento) y de salida, por expresión.
const SOURCES: Dictionary[String, String] = {
	"normal": "herrero_normal.jpg",
	"happy": "herrero_contento.jpg",
	"angry": "herrero_molesto.jpg",
}
const OUTPUT_DIR: String = "res://assets/ui/vendor/"
const OUTPUT_PREFIX: String = "blacksmith_"
## La expresión que manda: las otras se alinean contra ella.
const REFERENCE: String = "normal"

## Un píxel cuenta como fondo si su canal más oscuro pasa este valor (0-255)
## y no tiene color (diferencia entre canales menor a BACKGROUND_CHROMA).
const BACKGROUND_MIN: int = 228
const BACKGROUND_CHROMA: int = 24
## Un píxel con su canal más oscuro bajo este valor (0-255) es contorno. El
## contorno se engorda CLOSE_RADIUS píxeles antes de rellenar, así un corte de
## la línea (el antialias de un trazo fino) no deja escapar el relleno al
## borde blanco del sticker.
const OUTLINE_MAX: int = 170
const CLOSE_RADIUS: int = 2
## Un contorno abierto de verdad (las nubes de vapor del herrero furioso traen
## cortes de ~50 px) se cierra con una figura de sticker: todo lo que queda a
## menos de GAP_RADIUS píxeles del contorno, sin entrantes más angostos que
## el doble de eso. El relleno que se escapó adentro de esa figura vuelve a ser
## sticker blanco, con un borde suavizado de FEATHER píxeles.
const GAP_RADIUS: int = 40
const FEATHER: float = 1.5
## Solo se corrige una región escapada de al menos estos píxeles (el borde del
## sticker entero); los entrantes chicos entre partes del dibujo son fondo.
const MIN_GAP_AREA: int = 30000
## Donde el contorno venía abierto se dibuja la línea que falta: este grosor,
## en píxeles de entrada, y este color (el del contorno del dibujo).
const GAP_OUTLINE_WIDTH: float = 7.0
const GAP_OUTLINE_COLOR: Color = Color8(22, 20, 26)
## Pesos de la distancia chaflán 3-4 (paso recto y en diagonal).
const STEP_STRAIGHT: int = 3
const STEP_DIAGONAL: int = 4
## Ancho máximo, en píxeles, de la franja del borde donde se recupera la
## transparencia del antialias (el gris claro que mezcla el contorno con el
## blanco). La franja se detiene al llegar a contorno sólido.
const EDGE_BAND: int = 5
## Margen transparente alrededor del recorte final, en píxeles de salida.
const PADDING: int = 8
## Lado mayor del PNG final, en píxeles (se ve a ~520 px en 1080p y a ~1040 en 4K).
const OUTPUT_MAX_SIDE: int = 1100
## Búsqueda de la alineación: desplazamiento máximo, en píxeles de entrada.
const ALIGN_RANGE: int = 48
## Fracción inferior del dibujo que se compara para alinear (pies, yunque, sombra).
const ALIGN_BOTTOM_FRACTION: float = 0.34


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("prepare_vendor_art: pass the folder with the jpg files after --")
		quit(1)
		return
	var folder := args[0]
	var cutouts: Dictionary[String, Image] = {}
	var boxes: Dictionary[String, Rect2i] = {}
	for key: String in SOURCES:
		var image := Image.load_from_file(folder.path_join(SOURCES[key]))
		if image == null:
			push_error("prepare_vendor_art: cannot load %s" % SOURCES[key])
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		_cut_background(image)
		cutouts[key] = image
		boxes[key] = image.get_used_rect()
		print("Vendor art: %s size=%s used=%s" % [key, image.get_size(), boxes[key]])
	var offsets := _align(cutouts, boxes)
	_write(cutouts, boxes, offsets)
	quit()


# --- fondo ---------------------------------------------------------------------

## Vuelve transparente el fondo conectado a los bordes de la imagen y suaviza
## la franja del contorno para que no quede halo blanco.
func _cut_background(image: Image) -> void:
	var w := image.get_width()
	var h := image.get_height()
	var data := image.get_data()
	var bg := _closed_outline(data, w, h)
	var queue := PackedInt32Array()
	for x in w:
		_seed(data, bg, queue, x, w)
		_seed(data, bg, queue, (h - 1) * w + x, w)
	for y in h:
		_seed(data, bg, queue, y * w, w)
		_seed(data, bg, queue, y * w + w - 1, w)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		if x > 0:
			_seed(data, bg, queue, i - 1, w)
		if x < w - 1:
			_seed(data, bg, queue, i + 1, w)
		if i >= w:
			_seed(data, bg, queue, i - w, w)
		if i < (h - 1) * w:
			_seed(data, bg, queue, i + w, w)
	var band := PackedByteArray()
	band.resize(w * h)
	_restore_sticker_gaps(data, bg, band, w, h)
	# Franja del borde: desde el fondo hacia adentro, hasta el contorno sólido.
	var frontier := PackedInt32Array()
	for i in w * h:
		if bg[i] == 1:
			data[i * 4 + 3] = 0
			continue
		if band[i] != 0:
			continue
		if _touches(bg, i, w, h):
			band[i] = 1
			frontier.append(i)
	for i in frontier:
		_unmix_from_white(data, i)
	for step in range(2, EDGE_BAND + 1):
		var next := PackedInt32Array()
		for i in frontier:
			if data[i * 4 + 3] >= 250:
				continue  # contorno sólido: la franja no sigue más adentro
			for j: int in [i - 1, i + 1, i - w, i + w]:
				if j >= 0 and j < w * h and bg[j] != 1 and band[j] == 0:
					band[j] = step
					_unmix_from_white(data, j)
					next.append(j)
		frontier = next
	image.set_data(w, h, false, Image.FORMAT_RGBA8, data)


## Lo que el relleno se llevó por un corte del contorno vuelve a ser sticker:
## la figura cerrada (contorno engordado GAP_RADIUS, sin el afuera, y
## adelgazada otra vez GAP_RADIUS) marca dónde termina el sticker de verdad.
## Esos píxeles quedan opacos con su color y un borde suave hacia el fondo; se
## marcan en `band` para que la franja del contorno no los toque.
func _restore_sticker_gaps(data: PackedByteArray, bg: PackedByteArray,
		band: PackedByteArray, w: int, h: int) -> void:
	var dark := PackedByteArray()
	dark.resize(w * h)
	for i in w * h:
		if mini(data[i * 4], mini(data[i * 4 + 1], data[i * 4 + 2])) < OUTLINE_MAX:
			dark[i] = 1
	var reach := GAP_RADIUS * STEP_STRAIGHT
	var to_dark := _chamfer(dark, w, h)
	# Afuera de la figura engordada, rellenando desde los bordes de la imagen.
	var outside := PackedByteArray()
	outside.resize(w * h)
	var queue := PackedInt32Array()
	for i in w * h:
		var x := i % w
		var y := i / w
		if (x == 0 or y == 0 or x == w - 1 or y == h - 1) and to_dark[i] > reach:
			outside[i] = 1
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if j >= 0 and j < w * h and outside[j] == 0 and to_dark[j] > reach:
				outside[j] = 1
				queue.append(j)
	var to_outside := _chamfer(outside, w, h)
	# Candidatos: fondo que queda adentro de la figura cerrada. Se agrupan en
	# regiones de 4 vecinos y solo vuelven las grandes.
	var seen := PackedByteArray()
	seen.resize(w * h)
	var restored := 0
	for start in w * h:
		if seen[start] == 1 or bg[start] != 1 or to_outside[start] <= reach:
			continue
		var region := PackedInt32Array([start])
		seen[start] = 1
		var k := 0
		while k < region.size():
			var i := region[k]
			k += 1
			var x := i % w
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if j >= 0 and j < w * h and seen[j] == 0 and bg[j] == 1 and to_outside[j] > reach:
					seen[j] = 1
					region.append(j)
		if region.size() < MIN_GAP_AREA:
			continue
		for i in region:
			var depth := float(to_outside[i] - reach) / float(STEP_STRAIGHT)
			bg[i] = 0
			band[i] = 255
			data[i * 4 + 3] = int(clampf(depth / FEATHER, 0.0, 1.0) * 255.0)
			if depth <= GAP_OUTLINE_WIDTH:
				# Mezcla suave entre la línea y el blanco en su borde interior.
				var ink := clampf(GAP_OUTLINE_WIDTH + 1.0 - depth, 0.0, 1.0)
				data[i * 4] = int(lerpf(data[i * 4], GAP_OUTLINE_COLOR.r8, ink))
				data[i * 4 + 1] = int(lerpf(data[i * 4 + 1], GAP_OUTLINE_COLOR.g8, ink))
				data[i * 4 + 2] = int(lerpf(data[i * 4 + 2], GAP_OUTLINE_COLOR.b8, ink))
		restored += region.size()
	if restored > 0:
		print("Vendor art: restored %d sticker pixels through outline gaps" % restored)


## Distancia chaflán 3-4 de cada píxel al más cercano con `seeds` = 1.
func _chamfer(seeds: PackedByteArray, w: int, h: int) -> PackedInt32Array:
	var far := (w + h) * STEP_DIAGONAL
	var d := PackedInt32Array()
	d.resize(w * h)
	for i in w * h:
		d[i] = 0 if seeds[i] == 1 else far
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if x > 0:
				v = mini(v, d[i - 1] + STEP_STRAIGHT)
			if y > 0:
				v = mini(v, d[i - w] + STEP_STRAIGHT)
				if x > 0:
					v = mini(v, d[i - w - 1] + STEP_DIAGONAL)
				if x < w - 1:
					v = mini(v, d[i - w + 1] + STEP_DIAGONAL)
			d[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if x < w - 1:
				v = mini(v, d[i + 1] + STEP_STRAIGHT)
			if y < h - 1:
				v = mini(v, d[i + w] + STEP_STRAIGHT)
				if x < w - 1:
					v = mini(v, d[i + w + 1] + STEP_DIAGONAL)
				if x > 0:
					v = mini(v, d[i + w - 1] + STEP_DIAGONAL)
			d[i] = v
	return d


## Máscara inicial del relleno: 2 en el contorno engordado (el relleno no
## pasa), 0 en lo demás. El relleno marca 1 en el fondo.
func _closed_outline(data: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(w * h)
	for y in h:
		for x in w:
			var i := y * w + x
			var lo := mini(data[i * 4], mini(data[i * 4 + 1], data[i * 4 + 2]))
			if lo >= OUTLINE_MAX:
				continue
			for dy in range(maxi(y - CLOSE_RADIUS, 0), mini(y + CLOSE_RADIUS, h - 1) + 1):
				for dx in range(maxi(x - CLOSE_RADIUS, 0), mini(x + CLOSE_RADIUS, w - 1) + 1):
					mask[dy * w + dx] = 2
	return mask


func _seed(data: PackedByteArray, bg: PackedByteArray, queue: PackedInt32Array,
		i: int, _w: int) -> void:
	if bg[i] != 0:
		return
	var r := data[i * 4]
	var g := data[i * 4 + 1]
	var b := data[i * 4 + 2]
	var lo := mini(r, mini(g, b))
	var hi := maxi(r, maxi(g, b))
	if lo < BACKGROUND_MIN or hi - lo > BACKGROUND_CHROMA:
		return
	bg[i] = 1
	queue.append(i)


func _touches(bg: PackedByteArray, i: int, w: int, h: int) -> bool:
	var x := i % w
	return (x > 0 and bg[i - 1] == 1) or (x < w - 1 and bg[i + 1] == 1) \
			or (i >= w and bg[i - w] == 1) or (i < (h - 1) * w and bg[i + w] == 1)


## Un píxel del borde es el color del contorno mezclado con el blanco del
## fondo: se separa la mezcla (alfa = cuánto se aleja del blanco) y se le
## devuelve el color sin blanco. El contorno y la sombra son oscuros, así que
## basta con el canal más claro.
func _unmix_from_white(data: PackedByteArray, i: int) -> void:
	var r := data[i * 4] / 255.0
	var g := data[i * 4 + 1] / 255.0
	var b := data[i * 4 + 2] / 255.0
	var alpha := clampf((1.0 - minf(r, minf(g, b))) / 0.88, 0.0, 1.0)
	if alpha <= 0.0:
		data[i * 4 + 3] = 0
		return
	var keep := 1.0 - alpha
	data[i * 4] = int(clampf((r - keep) / alpha, 0.0, 1.0) * 255.0)
	data[i * 4 + 1] = int(clampf((g - keep) / alpha, 0.0, 1.0) * 255.0)
	data[i * 4 + 2] = int(clampf((b - keep) / alpha, 0.0, 1.0) * 255.0)
	data[i * 4 + 3] = int(alpha * 255.0)


# --- alineación ------------------------------------------------------------------

## Desplazamiento de cada expresión para que sus pies, yunque y sombra caigan
## sobre los de la referencia: compara la máscara de la franja inferior en una
## versión reducida y después afina a tamaño real.
func _align(cutouts: Dictionary[String, Image], boxes: Dictionary[String, Rect2i]) -> Dictionary[String, Vector2i]:
	var offsets: Dictionary[String, Vector2i] = {}
	var ref_box := boxes[REFERENCE]
	var band_top := ref_box.position.y + int(ref_box.size.y * (1.0 - ALIGN_BOTTOM_FRACTION))
	var region := Rect2i(ref_box.position.x, band_top, ref_box.size.x, ref_box.end.y - band_top)
	for key: String in cutouts:
		if key == REFERENCE:
			offsets[key] = Vector2i.ZERO
			continue
		var coarse := _best_offset(cutouts[REFERENCE], cutouts[key], region,
				Vector2i.ZERO, ALIGN_RANGE, 4)
		var fine := _best_offset(cutouts[REFERENCE], cutouts[key], region, coarse, 5, 1)
		offsets[key] = fine
		print("Vendor art: %s aligned offset=%s" % [key, fine])
	return offsets


## El desplazamiento (en píxeles de entrada) que minimiza la diferencia de
## alfa y brillo entre `ref` y `other` dentro de `region`, buscando ±`reach`
## alrededor de `center` con muestras cada `stride` píxeles.
func _best_offset(ref: Image, other: Image, region: Rect2i, center: Vector2i,
		reach: int, stride: int) -> Vector2i:
	var best := center
	var best_cost := INF
	var step := maxi(stride, 1)
	for dy in range(-reach, reach + 1, step):
		for dx in range(-reach, reach + 1, step):
			var offset := center + Vector2i(dx, dy)
			var cost := _cost(ref, other, region, offset, stride * 3)
			if cost < best_cost:
				best_cost = cost
				best = offset
	return best


func _cost(ref: Image, other: Image, region: Rect2i, offset: Vector2i, sample: int) -> float:
	var total := 0.0
	var count := 0
	var ow := other.get_width()
	var oh := other.get_height()
	for y in range(region.position.y, region.end.y, sample):
		var oy := y + offset.y
		if oy < 0 or oy >= oh:
			total += 1.0
			count += 1
			continue
		for x in range(region.position.x, region.end.x, sample):
			var ox := x + offset.x
			var a := ref.get_pixel(x, y)
			var b := other.get_pixel(ox, oy) if ox >= 0 and ox < ow else Color(0, 0, 0, 0)
			total += absf(a.a - b.a) + absf(a.get_luminance() * a.a - b.get_luminance() * b.a)
			count += 1
	return total / maxf(count, 1)


# --- salida ----------------------------------------------------------------------

## Un mismo marco para las tres (la unión de sus dibujos ya alineados), con
## margen, escalado a OUTPUT_MAX_SIDE y guardado como PNG.
func _write(cutouts: Dictionary[String, Image], boxes: Dictionary[String, Rect2i],
		offsets: Dictionary[String, Vector2i]) -> void:
	var frame := Rect2i()
	for key: String in cutouts:
		# En coordenadas de la referencia: el dibujo de `key` cae corrido -offset.
		var box := Rect2i(boxes[key].position - offsets[key], boxes[key].size)
		frame = box if frame.size == Vector2i.ZERO else frame.merge(box)
	var scale := minf(1.0, float(OUTPUT_MAX_SIDE - PADDING * 2) / float(maxi(frame.size.x, frame.size.y)))
	var out_size := Vector2i(roundi(frame.size.x * scale) + PADDING * 2,
			roundi(frame.size.y * scale) + PADDING * 2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	for key: String in cutouts:
		var source := cutouts[key]
		var canvas := Image.create_empty(frame.size.x, frame.size.y, false, Image.FORMAT_RGBA8)
		var src_rect := Rect2i(frame.position + offsets[key], frame.size)
		canvas.blit_rect(source, src_rect, Vector2i.ZERO)
		canvas.premultiply_alpha()
		canvas.resize(out_size.x - PADDING * 2, out_size.y - PADDING * 2, Image.INTERPOLATE_LANCZOS)
		_unpremultiply(canvas)
		var final := Image.create_empty(out_size.x, out_size.y, false, Image.FORMAT_RGBA8)
		final.blit_rect(canvas, Rect2i(Vector2i.ZERO, canvas.get_size()), Vector2i(PADDING, PADDING))
		var path := OUTPUT_DIR + OUTPUT_PREFIX + key + ".png"
		final.save_png(ProjectSettings.globalize_path(path))
		print("Vendor art: wrote %s size=%s" % [path, out_size])


## Lanczos sobre colores premultiplicados no arrastra el blanco del fondo hacia
## el borde; aquí se deshace la premultiplicación para guardar el PNG normal.
func _unpremultiply(image: Image) -> void:
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		var a := data[i + 3]
		if a == 0:
			data[i] = 0
			data[i + 1] = 0
			data[i + 2] = 0
			continue
		if a == 255:
			continue
		for c in 3:
			data[i + c] = mini(255, roundi(data[i + c] * 255.0 / a))
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
