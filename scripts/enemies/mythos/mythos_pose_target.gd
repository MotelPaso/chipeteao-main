class_name MythosPoseTarget
extends RefCounted
## Lo que una pose le pide al rig del fénix (MythosRig): altura en metros,
## ángulos y aleteo en grados, escala y segundos de un aleteo. reset() deja
## el vuelo normal y cada pose cambia solo lo suyo. El rig guarda dos: lo que
## pide la pose y lo que se ve ahora, que lo persigue: la postura del cuerpo y
## de las alas como un resorte, que se pasa un poco y vuelve (spring), y lo
## demás acercándose parejo (approach).

var height: float = 0.0
var pitch: float = 0.0
var wing: float = 0.0
var hand: float = 0.0
var sweep: float = 0.0
var fold: float = 0.0
var legs: float = 0.0
var flap: float = 0.0
var hand_flap: float = 0.0
var scale: float = 1.0
var period: float = 1.0
## Grados que lleva el pico abierto.
var jaw: float = 0.0
## Metros que el cuerpo se lanza hacia adelante con cada golpe de alas.
var lunge: float = 0.0
## Grados que le cuelga el cuello (negativo = la cabeza gacha).
var neck: float = 0.0


func reset(fly_height: float, fly_pitch: float, fly_flap: float, fly_hand_flap: float,
		fly_period: float) -> void:
	height = fly_height
	pitch = fly_pitch
	wing = 0.0
	hand = -6.0
	sweep = 0.0
	fold = 0.0
	legs = -fly_pitch * 0.45
	flap = fly_flap
	hand_flap = fly_hand_flap
	scale = 1.0
	period = fly_period
	jaw = 0.0
	lunge = 0.0
	neck = 0.0


## Lleva la postura (altura, inclinación, alas y patas) hacia la de `target`
## como un resorte de dureza `stiffness` y freno `damping`: llega, se pasa un
## poco y vuelve. `rates` guarda la velocidad de cada valor entre un frame y
## el siguiente. Lo demás (aleteo, escala, pico) se acerca en la fracción `blend`.
func spring(target: MythosPoseTarget, rates: MythosPoseTarget, stiffness: float,
		damping: float, delta: float, blend: float) -> void:
	rates.height += ((target.height - height) * stiffness - rates.height * damping) * delta
	height += rates.height * delta
	rates.pitch += ((target.pitch - pitch) * stiffness - rates.pitch * damping) * delta
	pitch += rates.pitch * delta
	rates.wing += ((target.wing - wing) * stiffness - rates.wing * damping) * delta
	wing += rates.wing * delta
	rates.hand += ((target.hand - hand) * stiffness - rates.hand * damping) * delta
	hand += rates.hand * delta
	rates.sweep += ((target.sweep - sweep) * stiffness - rates.sweep * damping) * delta
	sweep += rates.sweep * delta
	rates.fold += ((target.fold - fold) * stiffness - rates.fold * damping) * delta
	fold += rates.fold * delta
	rates.legs += ((target.legs - legs) * stiffness - rates.legs * damping) * delta
	legs += rates.legs * delta
	rates.neck += ((target.neck - neck) * stiffness - rates.neck * damping) * delta
	neck += rates.neck * delta
	flap = lerpf(flap, target.flap, blend)
	hand_flap = lerpf(hand_flap, target.hand_flap, blend)
	scale = lerpf(scale, target.scale, blend)
	jaw = lerpf(jaw, target.jaw, blend)
	lunge = lerpf(lunge, target.lunge, blend)
	period = target.period


## Deja en cero las velocidades que usa spring() (cuando este objeto las guarda).
func still() -> void:
	height = 0.0
	pitch = 0.0
	wing = 0.0
	hand = 0.0
	sweep = 0.0
	fold = 0.0
	legs = 0.0
	neck = 0.0


## Acerca cada valor al de `target` en la fracción `blend` (0-1). El período
## no se persigue: la fase del aleteo ya es continua.
func approach(target: MythosPoseTarget, blend: float) -> void:
	height = lerpf(height, target.height, blend)
	pitch = lerpf(pitch, target.pitch, blend)
	wing = lerpf(wing, target.wing, blend)
	hand = lerpf(hand, target.hand, blend)
	sweep = lerpf(sweep, target.sweep, blend)
	fold = lerpf(fold, target.fold, blend)
	legs = lerpf(legs, target.legs, blend)
	neck = lerpf(neck, target.neck, blend)
	flap = lerpf(flap, target.flap, blend)
	hand_flap = lerpf(hand_flap, target.hand_flap, blend)
	scale = lerpf(scale, target.scale, blend)
	jaw = lerpf(jaw, target.jaw, blend)
	lunge = lerpf(lunge, target.lunge, blend)
	period = target.period
