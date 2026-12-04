@tool
extends EditorPlugin

const _GifImportPlugin := preload("res://addons/gif_importer/gif_import_plugin.gd")

var _import_plugin: EditorImportPlugin


func _enter_tree() -> void:
	_import_plugin = _GifImportPlugin.new()
	add_import_plugin(_import_plugin)


func _exit_tree() -> void:
	if _import_plugin != null:
		remove_import_plugin(_import_plugin)
		_import_plugin = null
