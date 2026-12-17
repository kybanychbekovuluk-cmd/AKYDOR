# Game concept
**AKYDOR** — *Horror*.
The player explores a three-story house while being hunted by a monster and must finish cleaning tasks before escaping. If the monster catches the player three times, the player dies.

# Current progress
- [x] Three-story house layout and exploration
- [x] Monster hunting mechanic and three-hit death condition
- [x] Jumpscare sequence when caught by the monster
- [x] Main menu screen
- [x] Player movement: running, crouching/sneaking, and flashlight
- [ ] Cleaning tasks on each floor and final escape sequence
- [ ] Full audio polish, balance tuning, and final bug fixes
# Prototype screenshots
<img width="1710" height="1107" alt="Снимок экрана — 2026-12-17 в 20 19 28" src="https://github.com/user-attachments/assets/0def997b-a780-4d6a-b33c-238829c17be0" />
*Jumpscare screen when caught by the monster.*
<img width="1600" height="1036" alt="menu_shot" src="https://github.com/user-attachments/assets/437ae1c2-d8f0-468a-9837-0f98e734f7b5" />
*Main menu screen showing start/exit buttons, controls, and survival rules.*

# How one feature works
- **File path:** `res://scripts/floor_monster.gd`
- **Function / Node:** `floor_monster.gd` / floor monster node
- **Trigger:** Activated during gameplay on a floor when the monster detects, pursues, or catches the player.
- **How it works:** Updates the floor monster's state, movement/hunting behavior, and catch/survival counter in GDScript.
- **What the player sees:** The monster hunting across the floor and triggering the jumpscare sequence when it catches the player (up to three catches before death).
- **Effect of one change:** Changing the monster's chase speed, detection range, or catch handling makes surviving and cleaning each floor either much tenser or more forgiving.

# Semester 2 roadmap
| Feature | Description | Priority |
| --- | --- | --- |
| Cleaning tasks & escape | Complete cleaning tasks on all three floors before unlocking the escape route | High |
| Monster AI & navigation | Improve monster patrol, chase logic, and movement across floors | High |
| Sound & horror atmosphere | Add sound effects, footsteps, breathing, and ambient audio | Medium |
| HUD & UI feedback | Improve on-screen prompts, cleaning progress display, and menus | Medium |
| Polish & extra details | Add extra props, lighting details, and minor fixes | Low |
