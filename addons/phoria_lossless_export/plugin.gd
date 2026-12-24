@tool
extends EditorPlugin
const Exporter=preload("res://addons/phoria_lossless_export/exporter.gd")
var packer:EditorExportPlugin
func _enter_tree()->void:
	packer=Exporter.new();add_export_plugin(packer)
func _exit_tree()->void:
	if packer!=null:remove_export_plugin(packer);packer=null
