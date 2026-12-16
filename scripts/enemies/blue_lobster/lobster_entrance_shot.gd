class_name LobsterEntranceShot
extends Node
## Un PLANO de la cinemática de la Langosta Azul (los hijos Shot del nodo
## Camera de LobsterEntrance.tscn, en orden). Cada plano entra de golpe en su
## segundo (at_seconds, del reloj de su acto) y dura hasta el siguiente. Dice
## a quién encuadra, dónde se para la cámara, cómo se mueve mientras dura, qué
## pasa en la escena cuando entra y con cuánta fuerza cae en la pantalla.
## Un plano con `continues` encendido no corta: es un MOMENTO dentro del plano
## anterior (la cámara sigue como iba y solo pasa lo de «La escena» y «El
## golpe»).
## Los valores de cada plano se editan en su nodo de la escena.

## En qué acto va: el rapto en el mapa (sin canción) o el fondo del mar (cada
## plano entra en un golpe de la canción).
enum Act { ABDUCTION, SEABED }
## A quién encuadra: a la langosta, al equipo, al centro de la arena o al primer
## raider del equipo (un plano desde adentro de su remolino).
enum Subject { BOSS, PARTY, ARENA, RAIDER }
## Qué mira de la langosta: la cara, la pinza grande, el lomo o la cola.
enum Focus { FACE, CLAW, BODY, TAIL }

@export_group("Cuándo")
## Acto al que pertenece el plano.
@export var act: Act = Act.SEABED
## Segundo de su acto en que entra el plano (en el fondo del mar, un golpe de la canción).
@export var at_seconds: float = 0.0
## Encendido, no corta: la cámara sigue con el plano anterior y solo pasa lo de «La escena» y «El golpe».
@export var continues: bool = false

@export_group("Cámara")
## A quién encuadra el plano.
@export var subject: Subject = Subject.BOSS
## Qué mira de la langosta (solo con subject = BOSS, o con aim_at_boss).
@export var focus: Focus = Focus.FACE
## Encendido con subject = PARTY o ARENA, la cámara se para donde dice el plano pero MIRA a la langosta: el equipo queda en primer plano y ella detrás (así se ve cuánto más grande es).
@export var aim_at_boss: bool = false
## Metros de la cámara a lo que mira. Con el equipo, se aleja lo que haga falta para que entren todos.
@export var distance: float = 3.0
## Giro de la cámara alrededor de lo que mira, en grados: 0 = de frente, 90 = desde su izquierda, 180 = desde atrás. El frente del equipo es hacia donde mira (en la arena, hacia el jefe); el de la arena, hacia donde aterriza el equipo.
@export var around_degrees: float = 0.0
## Altura de la cámara sobre lo que mira, en metros (negativo = desde abajo).
@export var height: float = 0.0
## Encendido, esa altura se mide desde el suelo y no desde lo que mira: la cámara se queda abajo aunque la langosta salte, y la sigue con la mirada.
@export var from_ground: bool = false
## Metros que sube (o baja) el punto al que apunta la cámara.
@export var look_lift: float = 0.0
## Apertura de la cámara, en grados (menos = más teleobjetivo).
@export var fov: float = 40.0
## Metros que la cámara se acerca de a poco mientras dura el plano.
@export var push_in: float = 0.0
## Metros que la cámara sube (positivo) o baja (negativo) mientras dura el plano.
@export var rise: float = 0.0
## Grados que la cámara gira alrededor de lo que mira mientras dura el plano.
@export var orbit_degrees: float = 0.0
## Grados que la cámara queda ladeada.
@export var roll_degrees: float = 0.0
## Solo con la langosta: sola contra el fondo oscuro (encendido) o en el mundo (apagado).
@export var isolated: bool = false

@export_group("El golpe")
## Temblor de cámara (0-1) en el golpe con que entra el plano.
@export_range(0.0, 1.0) var hit_shake: float = 0.0
## Grados que la apertura entra de más (positivo: entra abierta y se cierra de golpe, como un zoom brusco; negativo: al revés).
@export var fov_punch: float = 0.0
## Fuerza con que el golpe sacude la imagen entera (0-1; desde la fuerza que diga el nodo Punch queda un par de cuadros a dos tintas).
@export_range(0.0, 1.0) var screen_hit: float = 0.0
## Fuerza de la onda de choque que cruza la pantalla desde la langosta (0 = ninguna).
@export_range(0.0, 1.0) var shockwave: float = 0.0
## Líneas de velocidad mientras dura el plano (0-1).
@export_range(0.0, 1.0) var rush: float = 0.0
## Cuánto se oscurecen los bordes mientras dura el plano (0-1): algo acecha.
@export_range(0.0, 1.0) var dread: float = 0.0
## Metros que la cámara se mece mientras dura el plano, como llevada a mano (0 = fija).
@export var sway: float = 0.0

@export_group("La escena")
## Lo que pasa en la escena cuando entra el plano (ver LobsterEntranceActors): "bury" (espera enterrada bajo su montículo), "land" (el equipo toca fondo), "prowl" (ronda bajo la arena hacia el equipo: solo asoman las antenas), "submerge" (se hunde y no queda nada a la vista), "erupt" (sale de la arena de golpe y queda en el aire), "slam" (cae y golpea el suelo), "dart" (retrocede de un coletazo hasta donde pelea); vacío = nada.
@export var event: StringName = &""
## Pose que toma la langosta en este plano: un nombre de LobsterRig.Pose en mayúsculas (vacío = sigue como estaba).
@export var pose: StringName = &""
## Encendido, entra a esa pose de golpe; apagado, llega a ella en unos frames.
@export var snap_pose: bool = true
## Gesto que hace la langosta al entrar el plano (ver LobsterGestures; vacío = ninguno).
@export var gesture: StringName = &""
## Sonido al entrar el plano (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var sfx: StringName = &""
