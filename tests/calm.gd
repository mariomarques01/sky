extends RefCounted

## Switches the enemies' leap off and shortens their sight and territory, for tests that measure routes
## or a single mechanic. tests/combat.gd covers the same enemies with their attacks on.
static func enemies(tree: SceneTree, sight := Vector2(3.6, 1.65)) -> void:
	tree.node_added.connect(_calm.bind(sight))
	for node in tree.root.find_children("*", "Area3D", true, false):
		_calm(node, sight)

static func _calm(node: Node, sight: Vector2) -> void:
	if "pounce_range" in node:
		node.pounce_range = -1.0
		node.chase_margin = minf(node.chase_margin, .95)
		if not "hop_length" in node or sight == Vector2.ZERO:
			node.sight = sight
