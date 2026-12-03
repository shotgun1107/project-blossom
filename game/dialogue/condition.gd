extends RefCounted


## Godot의 JSON 파서는 수를 float으로 읽는다. 대본의 정수는 부호 있는 32비트다.
static func is_script_integer(value: Variant) -> bool:
	if value is float:
		return value >= -2147483648 and value <= 2147483647 and floor(value) == value
	return value is int and value >= -2147483648 and value <= 2147483647


## 조건의 참·거짓을 반환한다. 해석할 수 없는 조건이나 상태는 null을 반환한다.
static func evaluate(tree: Variant, state: Dictionary) -> Variant:
	if not tree is Array or tree.is_empty() or not tree[0] is String:
		return null
	var op: String = tree[0]
	match op:
		"not":
			if tree.size() != 2:
				return null
			var child: Variant = evaluate(tree[1], state)
			return not child if child is bool else null
		"and", "or":
			if tree.size() != 3:
				return null
			var left: Variant = evaluate(tree[1], state)
			if not left is bool or (op == "and" and not left) or (op == "or" and left):
				return left
			return evaluate(tree[2], state)
		_:
			if tree.size() != 3 or not tree[1] is String:
				return null
			return _compare(op, state.get(tree[1]), tree[2])


static func _compare(op: String, left: Variant, right: Variant) -> Variant:
	if (left is bool and right is bool) or (left is String and right is String):
		match op:
			"==":
				return left == right
			"!=":
				return left != right
		return null
	if not is_script_integer(left) or not is_script_integer(right):
		return null
	var current := int(left)
	var literal := int(right)
	match op:
		"==":
			return current == literal
		"!=":
			return current != literal
		"<":
			return current < literal
		"<=":
			return current <= literal
		">":
			return current > literal
		">=":
			return current >= literal
	return null
