extends RefCounted

signal completed

const Part = preload("res://scenes/dialogue/part.gd")

var pending: int
var winner: Part
var choice := -1
var dispatching := true
var done := false
var invalidated := false
var is_options := false


func _init(count: int) -> void:
	pending = count


func complete() -> void:
	if done:
		return
	done = true
	completed.emit()
