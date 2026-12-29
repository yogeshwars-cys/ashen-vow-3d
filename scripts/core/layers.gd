## 1-based physics layer numbers. mask() is the bit a collision_layer field stores.
class_name Layers
extends Object

const WORLD := 1
const PLAYER := 2
const ENEMY := 3
const ENEMY_HURT := 4
const PLAYER_HURT := 5
const SLICEABLE := 6
const DEBRIS := 7
const INTERACT := 8

static func mask(layer: int) -> int:
	return 1 << (layer - 1)


## Whether a blade goes through it. Scenery made straight in the physics server answers with the land itself, which has no layer.
static func cuttable(body: Object) -> bool:
	return body is CollisionObject3D and ((body.collision_layer & mask(SLICEABLE)) != 0 or body.has_meta(&"clear"))


static func owner_of(collider: Node) -> Node:
	if collider == null:
		return null
	if not collider.has_meta(&"owner_node"):
		return collider
	var tagged: Variant = collider.get_meta(&"owner_node")
	if tagged is Node and is_instance_valid(tagged):
		return tagged
	return collider
