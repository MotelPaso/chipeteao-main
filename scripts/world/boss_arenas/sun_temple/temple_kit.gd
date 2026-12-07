class_name TempleKit
extends RefCounted
## Lo que comparten las piezas del Templo del sol: los dos materiales con que
## se dibujan (temple_surface.gdshader: la piedra y la jungla, que arden con
## un infierno dibujado para esta arena) y el papel que cada cara puede pedir
## en ese shader (LowPolyMesh.role). Ninguna escena usa este script.
##
## Cada pieza arma su malla con LowPolyMesh, como siempre, y al terminar su
## _ready llama a dress_stone(self) o dress_jungle(self): cambia el material
## compartido de sus mallas por el del templo. Los colores del infierno de la
## arena se editan en esos dos materiales.

# --- Edita aquí ---------------------------------------------------------------
## Material de la piedra: losas, pirámide, ruinas, coberturas, braseros, rocas.
const STONE_PATH := "res://assets/materials/temple_stone.tres"
## Material de la jungla: lo verde arde con llamas y se deshace al enfriarse.
const JUNGLE_PATH := "res://assets/materials/temple_jungle.tres"

## Papeles de una cara (LowPolyMesh.role): lo de siempre, oro que se pone al
## rojo, acequia (un canal ancho: agua en la arena verde, lava en el infierno)
## y canal fino por donde corre la lava (juntas, surcos).
const ROLE_PLAIN: float = 1.0
const ROLE_GOLD: float = 0.5
const ROLE_CANAL: float = 0.15
const ROLE_CHANNEL: float = 0.0


## Viste de piedra del templo las mallas de `owner` armadas con LowPolyMesh.
static func dress_stone(owner: Node3D) -> void:
	_dress(owner, STONE_PATH)


## Viste de jungla del templo las mallas de `owner` armadas con LowPolyMesh.
static func dress_jungle(owner: Node3D) -> void:
	_dress(owner, JUNGLE_PATH)


# Por ruta y no con preload: un Shader guardado en una constante de script se
# libera tarde al cerrar.
static func _dress(owner: Node3D, path: String) -> void:
	var material := load(path) as ShaderMaterial
	if material == null:
		return
	for node: Node in owner.find_children("*", "MeshInstance3D", true, false):
		var view := node as MeshInstance3D
		if view.material_override == LowPolyMesh.MATERIAL:
			view.material_override = material
