# Коридор - заброшенное учреждение

Отдельная сцена-коридор: `res://scenes/corridor.tscn`. Основной уровень (`res://scenes/main.tscn`) она не трогает, игра запускается как раньше.

Открыть: File System -> `scenes/corridor.tscn` -> F6 (Play Scene). Проверяет сцену в изоляции, не меняя main scene проекта.

## Структура сцены

```
Corridor (Node3D)                  res://scripts/corridor/corridor.gd
├── WorldEnvironment               Environment (tonemap ACES, glow, fog, volatile fog, SSAO)
├── Geometry (Node3D)              res://scripts/corridor/corridor_geometry.gd
│   ├── Shell          пол, потолок, стены, плинтус-полоса, Collision (StaticBody3D)
│   ├── Doors          DoorPivot_0..5 + наличники, одна дверь приоткрыта
│   ├── Lights         CeilingLight_0..N (каждый = CorridorLight, внутри Fixture + Tube + Omni)
│   ├── Wear           потёки, трещины, облупившаяся краска (тонкие боксы на стенах)
│   ├── Props          стулья, тележка, шкафы, кабели, вентиляционные решётки
│   └── Litter         бумаги, мусор, лужи
├── Player (CharacterBody3D)       res://scripts/player.gd - существующий контроллер игры
│   └── Head -> Camera3D -> Flashlight (SpotLight3D), InteractRay
├── Audio (Node3D)                 res://scripts/corridor/corridor_audio.gd
└── Events (Node3D)                res://scripts/corridor/corridor_events.gd
```

Геометрия собирается кодом в `_ready()` - в сцене намеренно нет сотни узлов, чтобы файл оставался читаемым. Всё, что ниже, доступно в Inspector у `Geometry`, `Audio`, `Events`.

## Что создаётся автоматически

- Пол, потолок, стены, задняя и дальняя стены, плинтус.
- 6 дверей в проёмах по обеим сторонам, с наличниками и ручками.
- Потолочные светильники с мерцанием (режимы STEADY / SLOW_FLICKER / FAST_FLICKER / DEAD).
- Износ: 16 потёков и облупившихся пятен, 7 трещин, мусор, лужи, бумаги.
- Мебель и хлам: стулья, перевёрнутый стул, металлическая тележка, шкафы, труба под потолком, вентиляционные решётки, оголённый кабель.
- Коллизии стен, пола, потолка и мебели (простые боксы).
- Звуковой слой: гул вентиляции, ветер у решётки, гудение ламп, капли, скрипы, шаги за дверью. Если своего аудио нет - берутся существующие файлы из `res://assets/generated/audio/`.
- Шина шинной реверберации `CorridorSpace` для шагов игрока (создаётся в рантайме, если её нет).
- События: силуэт в конце коридора (пропадает, если повернуть камеру), смерть лампы, дверь, которая сама закрывается, шаги вдалеке, всплеск тишины, сместившийся предмет. Звуки сами по себе не делают скример.

## Что нужно добавить руками

### Аудио (необязательно, есть фолбэки)

Положить wav-файлы в `res://assets/audio/corridor/` с такими именами:

| Ключ | Файл | Фолбэк, если файла нет |
|---|---|---|
| hum | `hum.wav` | `generated/audio/ambient.wav` |
| wind | `vent_wind.wav` | тишина |
| drip | `water_drip.wav` / `drip.wav` | тишина |
| creak | `metal_creak.wav` / `creak.wav` | `generated/audio/static.wav` |
| buzz | `lamp_buzz.wav` | `generated/audio/static.wav` |
| step_a/b/c | `step_a.wav`, `step_b.wav`, `step_c.wav` | `footstep_0/1.wav`, `monster_step_0.wav` |

Формат: 16-bit PCM WAV, моно или стерео. Загрузка идёт через `AssetUtil.load_wav`, т.е. файлы работают сразу после копирования, без пересборки импорта.

### Текстуры (необязательно)

`Geometry` по умолчанию берёт уже существующие текстуры проекта (`floor_concrete.png`, `wall_plaster.png`, `ceiling_panel.png`, `door_wood.png`, `dorm_wood_grain.png`). Свои можно подставить в полях `@export` группы Textures.

## Настройки в Inspector

`Geometry`:
- `corridor_length` (48), `corridor_width` (3.6), `corridor_height` (3.1), `wall_thickness`
- `light_spacing` (5.0) - шаг потолочных ламп
- `empty_start_z` (-24), `empty_end_z` (-40) - участок, который остаётся намеренно пустым
- `rng_seed` - фиксирует раскладку износа и мусора

`Audio`:
- `ambience_db`, `reverb_wet`, `reverb_room_size`
- `drip_min_gap` / `drip_max_gap`, `creak_min_gap` / `creak_max_gap`

`Events`:
- `first_delay` (15 с), `min_gap` (20), `max_gap` (38) - события редкие и нерегулярные
- `silhouette_reveal_distance`, `silhouette_lifetime`, `silhouette_min_distance`

`Corridor` (корень):
- `player_spawn`, `player_yaw`, `capture_mouse`

## Подключение к существующему контроллеру

Сцена уже использует настоящий `res://scripts/player.gd`: вход, бег, приседание, фонарик, покачивание камеры и raycast для взаимодействия работают как в основной игре.

Чтобы перенести коридор в `main.tscn`:

1. Удалить из `main.tscn` узел `Player` и его потомков (либо не создавать его в `main.gd`).
2. Instance -> `scenes/corridor.tscn` внутри `main`, затем перетащить узел `Player` из коридора в `main` (Reparent with keep transform).
3. В `main.gd` заменить `player = Player.new()` на `player = $Corridor/Player` (или `get_node("Corridor/Player")`).
4. Оставить вызовы `player.active = true`, `player.reset_look()` - они уже есть в `main.gd`.
5. Удалить из `main.gd` `_setup_environment()`, если хотите окружение коридора; иначе `WorldEnvironment` коридора перебьёт настройки `main`.

Esc освобождает курсор (`_unhandled_input` в `corridor.gd`).

## Производительность

- Тени включены только у 3 ламп из ~10 (`cast_shadow` в `_build_lights`), остальные без карт теней.
- Материалы создаются один раз в `_make_materials()` и переиспользуются всеми мешами.
- Меши - общие `BoxMesh`/`CylinderMesh`, без уникальных ресурсов на каждый объект.
- `_process` есть только у ламп с мерцанием, у событий и у звукового планировщика; мёртвые и ровные лампы ничего не считают.
- Туман: обычный fog + volumetric fog с малой плотностью (0.014) - на слабых GPU можно выключить `volumetric_fog_enabled` в Environment.
