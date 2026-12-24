extends Node
var api
func phoria_start(extension_api)->void:
 api=extension_api
 api.register_tab("Example add-on",_build)
func _build(parent:Control)->void:
 var label:=Label.new()
 label.text="Hello from a Phoria add-on!"
 parent.add_child(label)
func phoria_stop()->void:
 api=null
