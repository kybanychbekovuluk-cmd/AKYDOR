extends Node
## Global run state + event bus. Registered as the "GameState" autoload.

signal task_completed(id: String)
signal catches_changed(caught: int)
signal run_state_changed(new_state: int)
signal noise_made(pos: Vector3, loudness: float)
signal message_requested(text: String, seconds: float)

enum RunState { MENU, PLAYING, PAUSED, WON, LOST }

const MAX_CATCHES := 3
const GAME_TITLE := "AKYDOR"

## What was never finished in the building. Each floor asks for a different
## handful of it - see FLOOR_TASKS.
const TASKS := [
	{"id": "bed", "name": "Собрать вещи с кровати", "room": "Спальня"},
	{"id": "bed2", "name": "Собрать вещи с дальней кровати", "room": "Дальняя спальня"},
	{"id": "dishes", "name": "Собрать посуду", "room": "Кухня"},
	{"id": "trash", "name": "Собрать мусор", "room": "Кухня"},
	{"id": "laundry", "name": "Вытащить бельё из машины", "room": "Прачечная"},
	{"id": "fold", "name": "Разобрать бельё", "room": "Прачечная"},
	{"id": "mop", "name": "Поднять хлам с пола", "room": "Общий зал"},
	{"id": "window", "name": "Заколотить окно", "room": "Спальня"},
	{"id": "dust", "name": "Стереть пыль с полки", "room": "Комната с бумагами"},
	{"id": "books", "name": "Разобрать книги", "room": "Комната с бумагами"},
	{"id": "shower", "name": "Перекрыть воду", "room": "Душевая"},
	{"id": "bulb", "name": "Сменить лампу", "room": "Коридор"},
	{"id": "boxes", "name": "Разобрать коробки", "room": "Склад"},
]

## Three nights, three floors. Each list is what that floor demands before the
## exit door comes off the chain.
const FLOOR_TASKS := [
	["bed", "dishes", "trash", "laundry", "mop", "dust"],
	["window", "shower", "fold", "bulb", "bed2", "books"],
	["mop", "dust", "boxes", "fold", "shower", "window", "trash"],
]

var state: int = RunState.MENU
var catches: int = 0
var completed: Dictionary = {}
var floor_index: int = 0


func reset_run() -> void:
	catches = 0
	completed = {}
	floor_index = 0
	state = RunState.MENU


func complete_task(id: String) -> void:
	if completed.has(id):
		return
	completed[id] = true
	task_completed.emit(id)


func is_task_done(id: String) -> bool:
	return completed.has(id)


# ---------------------------------------------------------------- floors

func floor_count() -> int:
	return FLOOR_TASKS.size()


func is_last_floor() -> bool:
	return floor_index >= FLOOR_TASKS.size() - 1


func floor_name() -> String:
	return "ЭТАЖ %d" % (floor_index + 1)


func active_tasks() -> Array:
	return FLOOR_TASKS[clampi(floor_index, 0, FLOOR_TASKS.size() - 1)]


func task_name(id: String) -> String:
	if id == "exit":
		return "Выход из здания"
	for t in TASKS:
		if str(t["id"]) == id:
			return str(t["name"])
	return id


## Which room of the building this chore stands in, so the HUD can point the
## player at the right place instead of leaving them to search every room.
func task_room(id: String) -> String:
	if id == "exit":
		return "Коридор"
	for t in TASKS:
		if str(t["id"]) == id:
			return str(t["room"])
	return ""


## Steps up to the next floor and wipes the chore list for it. False when there
## is nowhere left to go — which is the win.
func advance_floor() -> bool:
	if is_last_floor():
		return false
	floor_index += 1
	completed = {}
	return true


func tasks_done_count() -> int:
	var n := 0
	for id in active_tasks():
		if completed.has(str(id)):
			n += 1
	return n


func tasks_total() -> int:
	return active_tasks().size()


func all_tasks_done() -> bool:
	for id in active_tasks():
		if not completed.has(str(id)):
			return false
	return true


func add_catch() -> int:
	catches += 1
	catches_changed.emit(catches)
	return catches


func set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	run_state_changed.emit(new_state)


func emit_noise(pos: Vector3, loudness: float) -> void:
	noise_made.emit(pos, loudness)


func request_message(text: String, seconds: float = 3.0) -> void:
	message_requested.emit(text, seconds)
