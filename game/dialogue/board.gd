extends RefCounted

## 선택 편집은 cell, choice(미선택은 null), changed(표시가 바뀐 주소 목록)를 함께 보낸다.
signal changed(edit: Dictionary)

var _cards: Dictionary
var _acquired: Dictionary = {}
var _cells: Dictionary = {}
var _threads: Array = []
var _choices: Dictionary = {}
var _values: Dictionary = {}
var _dependents: Dictionary = {}


## 컴파일한 카드 ID → 관찰·칸 표를 받는다. 칸 주소는 카드ID.칸ID다.
func _init(cards: Dictionary) -> void:
	_cards = cards.duplicate(true)


func acquire(id: String) -> Dictionary:
	if not _cards.has(id):
		return {"error": "등록되지 않은 카드입니다."}
	if not _acquired.has(id):
		_acquired[id] = true
		for key: String in _cards[id]["칸"]:
			var address := id + "." + key
			_cells[address] = _cards[id]["칸"][key]
			_values[address] = null
			_dependents[address] = {}
		changed.emit({"acquired": id})
	return {}


func acquired() -> Array:
	var ids := _acquired.keys()
	ids.sort()
	return ids


func candidates(address: String) -> Array:
	var result := []
	for option: Dictionary in _cells.get(address, {}).get("선지", []):
		if not option.has("참조") or _cells.has(option["참조"]):
			result.append(option.duplicate())
	return result


## 화면에는 미획득 카드로 향하는 선지도 내보내지 않는다.
func view() -> Dictionary:
	var cards := {}
	for id: String in acquired():
		var cells := {}
		for key: String in _cards[id]["칸"]:
			var address := id + "." + key
			cells[key] = {
				"options": candidates(address),
				"choice": _choices.get(address),
				"value": _values[address],
			}
		cards[id] = {"observation": _cards[id]["관찰"], "cells": cells}
	return {"cards": cards, "threads": _threads}.duplicate(true)


func set_thread(a: String, b: String, linked: bool) -> Dictionary:
	if a == b or not _acquired.has(a) or not _acquired.has(b):
		return {"error": "획득한 서로 다른 카드 두 장을 고르세요."}
	var pair := [a, b]
	pair.sort()
	if _threads.has(pair) != linked:
		if linked:
			_threads.insert(_threads.bsearch(pair), pair)
		else:
			_threads.erase(pair)
		changed.emit({"thread": pair.duplicate(), "linked": linked})
	return {}


func choose(address: String, option: Variant) -> Dictionary:
	if not _cells.has(address):
		return {"error": "획득한 카드의 칸이 아닙니다."}
	if option != null:
		if not option is Dictionary:
			return {"error": "잘못된 선지입니다."}
		var target: Variant = option.get("참조")
		if target is String and target == address:
			return _cycle(address, target)
		if not candidates(address).has(option):
			return {"error": "고를 수 없는 선지입니다."}
		if target != null:
			var failure := _cycle(address, target)
			if not failure.is_empty():
				return failure
	if _choices.get(address) != option:
		_replace(address, option)
	return {}


func _cycle(address: String, target: String) -> Dictionary:
	var path := [address]
	while true:
		path.append(target)
		if target == address:
			return {"error": "순환 참조입니다.", "path": path}
		var choice: Dictionary = _choices.get(target, {})
		if not choice.has("참조"):
			break
		target = choice["참조"]
	return {}


func _replace(address: String, option: Variant) -> void:
	var old: Dictionary = _choices.get(address, {})
	if old.has("참조"):
		_dependents[old["참조"]].erase(address)
	if option == null:
		_choices.erase(address)
	else:
		_choices[address] = option.duplicate()
		if option.has("참조"):
			_dependents[option["참조"]][address] = true
	var updates := _recalculate(address)
	changed.emit(
		{
			"cell": address,
			"choice": option.duplicate() if option != null else null,
			"changed": updates
		}
	)


func _recalculate(address: String) -> Array:
	var updates := []
	var pending := [address]
	while not pending.is_empty():
		var current: String = pending.pop_back()
		var choice: Dictionary = _choices.get(current, {})
		var value: Variant = choice.get("고정")
		if choice.has("참조"):
			value = _values[choice["참조"]]
		if _values[current] != value:
			_values[current] = value
			updates.append(current)
			pending.append_array(_dependents[current].keys())
	updates.sort()
	return updates


## 슬롯에는 선택한 칸만 기록한다. 획득 집합은 전역에서 따로 복원한다.
func snapshot() -> Dictionary:
	return {"threads": _threads, "choices": _choices}.duplicate(true)


## 현재 획득 집합으로 임시 보드를 구성해 전체 검증을 마친 뒤 한 번에 교체한다.
func restore(data: Dictionary) -> Dictionary:
	if (
		data.size() != 2
		or not data.get("threads") is Array
		or not data.get("choices") is Dictionary
	):
		return {"error": "보드 사본의 실 또는 선택 표가 잘못되었습니다."}
	var draft: RefCounted = get_script().new(_cards)
	for id: String in acquired():
		draft.acquire(id)
	var failure: Dictionary = draft._load_edits(data)
	if not failure.is_empty():
		return failure
	_threads = draft._threads
	_choices = draft._choices
	_values = draft._values
	_dependents = draft._dependents
	changed.emit({"restored": true})
	return {}


func _load_edits(data: Dictionary) -> Dictionary:
	for pair: Variant in data.threads:
		if not pair is Array or pair.size() != 2 or not pair[0] is String or not pair[1] is String:
			return {"error": "실의 형식이 잘못되었습니다."}
		var result: Dictionary = set_thread(pair[0], pair[1], true)
		if not result.is_empty():
			return result
	if _threads != data.threads:
		return {"error": "실이 중복되거나 정렬되지 않았습니다."}
	for address: Variant in data.choices:
		if not address is String or data.choices[address] == null:
			return {"error": "칸의 선택 형식이 잘못되었습니다."}
		var result: Dictionary = choose(address, data.choices[address])
		if not result.is_empty():
			return result
	return {}
