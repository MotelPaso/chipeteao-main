class_name PromptGlyph3D
extends RefCounted
## Pone el ícono del botón (el del mando de ESE jugador) dentro de un aviso
## flotante: "[E] Abrir cofre" se dibuja como [ícono Y/Triángulo/X/E] Abrir
## cofre. El Label3D original muestra el texto de antes del botón y dos hijos
## (un Sprite3D con el ícono y otro Label3D con el resto) completan la línea,
## centrada como antes. Sin pantalla (pruebas headless) no hay íconos y el
## botón se escribe con su nombre: "[Y] Abrir cofre", "[Triángulo] ...".

## Lado del ícono respecto del tamaño de letra del aviso.
const ICON_SCALE := 1.4
## Espacio entre el ícono y el texto, respecto del tamaño de letra.
const GAP_SCALE := 0.22
const ICON_NAME := &"GlyphIcon"
const AFTER_NAME := &"GlyphAfter"
const META_ALIGN := &"glyph_orig_align"
const META_OFFSET := &"glyph_orig_offset"


## Escribe `text` en `label` cambiando la primera marca `token` por el botón
## de `action` en el dispositivo `device` (-1 = teclado). Llamar de nuevo con
## otro dispositivo o texto rehace el aviso.
static func apply(label: Label3D, text: String, device: int, action: String = "interact",
		token: String = PadGlyphs.LEGACY_INTERACT_TOKEN) -> void:
	var at := text.find(token)
	var tex: Texture2D = null
	if at >= 0 and not "\n" in text:
		tex = PadGlyphs.texture_for_device(device, action)
	if tex == null or tex.get_height() <= 0:
		plain(label, text if at < 0 else
				text.replace(token, "[%s]" % PadGlyphs.button_name_for_device(device, action)))
		return
	var before := text.substr(0, at).strip_edges(false, true)
	var after := text.substr(at + token.length()).strip_edges(true, false)
	if not label.has_meta(META_ALIGN):
		label.set_meta(META_ALIGN, label.horizontal_alignment)
		label.set_meta(META_OFFSET, label.offset)
	var base_offset: Vector2 = label.get_meta(META_OFFSET)
	var font := _font_of(label)
	var size := label.font_size
	# Se mide lo que se dibuja: con uppercase el texto sale en mayúsculas.
	var wb := _width(font, before.to_upper() if label.uppercase else before, size)
	var wa := _width(font, after.to_upper() if label.uppercase else after, size)
	var icon := float(size) * ICON_SCALE
	var gap := float(size) * GAP_SCALE
	var gap_b := gap if wb > 0.0 else 0.0
	var gap_a := gap if wa > 0.0 else 0.0
	var left := -(wb + gap_b + icon + gap_a + wa) / 2.0 + base_offset.x

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.text = before
	label.offset = Vector2(left, base_offset.y)

	var sprite := _icon_node(label)
	sprite.texture = tex
	var texel := icon / float(tex.get_height())  # píxeles del aviso por píxel del ícono
	sprite.pixel_size = label.pixel_size * texel
	sprite.offset = Vector2(left + wb + gap_b + icon / 2.0, base_offset.y) / texel
	sprite.visible = true

	var tail := _after_node(label)
	_copy_style(label, tail)
	tail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tail.text = after
	tail.offset = Vector2(left + wb + gap_b + icon + gap_a, base_offset.y)
	tail.visible = not after.is_empty()


## Quita el ícono y deja el aviso como un Label3D común con `text`.
static func plain(label: Label3D, text: String) -> void:
	if label.has_meta(META_ALIGN):
		label.horizontal_alignment = label.get_meta(META_ALIGN)
		label.offset = label.get_meta(META_OFFSET)
		label.remove_meta(META_ALIGN)
		label.remove_meta(META_OFFSET)
	label.text = text
	var sprite := label.get_node_or_null(NodePath(ICON_NAME)) as Sprite3D
	if sprite:
		sprite.visible = false
	var tail := label.get_node_or_null(NodePath(AFTER_NAME)) as Label3D
	if tail:
		tail.visible = false


static func _icon_node(label: Label3D) -> Sprite3D:
	var sprite := label.get_node_or_null(NodePath(ICON_NAME)) as Sprite3D
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = ICON_NAME
		label.add_child(sprite)
	sprite.billboard = label.billboard
	sprite.no_depth_test = label.no_depth_test
	sprite.fixed_size = label.fixed_size
	sprite.double_sided = label.double_sided
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	# Encima del texto y su contorno (los dos van sin prueba de profundidad).
	sprite.render_priority = maxi(label.render_priority, label.outline_render_priority) + 1
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sprite


static func _after_node(label: Label3D) -> Label3D:
	var tail := label.get_node_or_null(NodePath(AFTER_NAME)) as Label3D
	if tail == null:
		tail = Label3D.new()
		tail.name = AFTER_NAME
		label.add_child(tail)
	return tail


static func _copy_style(from: Label3D, to: Label3D) -> void:
	to.font = from.font
	to.font_size = from.font_size
	to.outline_size = from.outline_size
	to.outline_modulate = from.outline_modulate
	to.modulate = from.modulate
	to.billboard = from.billboard
	to.no_depth_test = from.no_depth_test
	to.fixed_size = from.fixed_size
	to.double_sided = from.double_sided
	to.pixel_size = from.pixel_size
	to.render_priority = from.render_priority
	to.outline_render_priority = from.outline_render_priority
	to.uppercase = from.uppercase
	to.vertical_alignment = from.vertical_alignment
	to.alpha_cut = from.alpha_cut
	to.texture_filter = from.texture_filter
	to.cast_shadow = from.cast_shadow


## Mismo orden que Label3D: su fuente, la del tema del proyecto, la de Godot.
static func _font_of(label: Label3D) -> Font:
	if label.font != null:
		return label.font
	var theme := ThemeDB.get_project_theme()
	if theme != null:
		if theme.has_font(&"font", &"Label3D"):
			return theme.get_font(&"font", &"Label3D")
		if theme.has_default_font():
			return theme.default_font
	return ThemeDB.fallback_font


static func _width(font: Font, s: String, size: int) -> float:
	if s.is_empty() or font == null:
		return 0.0
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
