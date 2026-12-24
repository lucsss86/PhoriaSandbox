extends SceneTree
## The same native check runs from the editor and the exported Linux package.
func _initialize()->void:run.call_deferred()
func run()->void:root.add_child(load("res://linux_skate_check.tscn").instantiate())
