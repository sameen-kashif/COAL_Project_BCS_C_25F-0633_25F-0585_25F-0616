# Super Mario Engine — 16-Bit x86 Assembly (`MARIO.COM`)

## Team Members & Module Allocation (BCS-3C)

| Member | Roll Number | Modules Built |
| :--- | :--- | :--- |
| **Sameen Kashif** | `25F-0633` | **Modules 1, 12, 13, 14, 15** — `.COM` entry skeleton, block/coin/mushroom interactions, 32-bit scoring & 7-segment HUD, 7-state game FSM & screen renderers, damage/death/win flows & clean DOS exit. |
| **Rida Fatima** | `25F-0585` | **Modules 2, 4, 9, 10, 11** — VGA Mode 13h setup & clipped `draw_rect`, pixel-art sprite rendering & mirroring, 8.8 fixed-point physics, axis-separated tile collision, and 8-enemy / Koopa shell AI. |
| **Husnain Farid** | `25F-0616` | **Modules 3, 5, 6, 7, 8** — 60×12 level map & scenery/tile renderer, 64 KB off-screen framebuffer & blitting, monotonic camera scrolling, `INT 09h` keyboard ISR, and `INT 08h` timer ISR. |

---

## Build & Run Steps (DOSBox v0.74-3)

1. Mount the project directory in DOSBox:
   `mount c C:\path\to\project` then `c:`
2. Assemble into a flat binary `.COM` executable using NASM:
   `nasm -f bin mario.asm -o MARIO.COM`
3. Run the executable:
   `MARIO.COM`

---

## Controls (Appendix A.3)

| Key | Action |
| :--- | :--- |
| `A` / `Left Arrow` | Move Left |
| `D` / `Right Arrow` | Move Right |
| `Left Shift` | Hold to Run (`±3.0 px/frame` vs. `±2.0 px/frame` walk) |
| `S` | Immediate Horizontal Brake |
| `W` / `Space` | Jump (variable height on early release) |
| `P` | Pause / Resume Gameplay |
| `Enter` | Start Game (Title) / Confirm Result Screen |
| `Esc` | Return to Title (in-game) / Quit to DOS (from Title) |

---

## Memory Architecture

* **`.COM` Segment & Stack Relocation:** Because a DOS `.COM` program loads into a single 64 KB segment (`[org 0x0100]`) with `SP` initially near `FFFEh`, `start` moves `SP` down to `program_end + 256` before resizing memory so stack pushes never collide with released memory.
* **Off-Screen Frame Buffer Reservation:** `reserve_frame_memory` shrinks the `.COM` PSP memory block via `INT 21h AH=4Ah` (rounded up to paragraphs from `program_end + 271`) and allocates `1000h` paragraphs (`64 KB`) via `INT 21h AH=48h`, storing the returned segment in `[frame_seg]`.
* **Double-Buffered Blitting:** All drawing routines (`clear_frame`, `draw_rect`, sprite/font blitters) write to `[frame_seg]`. `present_frame` then copies `32,000` words (`64,000` bytes) in a single `REP MOVSW` pass to VGA Mode 13h video memory (`0A000h`), and `clean_exit` releases `[frame_seg]` via `INT 21h AH=49h`.

---

## Game States & Debug Keys

### Finite State Machine (`game_state`)
* **`STATE_TITLE` (`0`):** Displays `SUPER MARIO` and the control layout via BIOS 8×8 ROM font; `Enter` resets game state and transitions to `STATE_PLAY`, `Esc` exits to DOS.
* **`STATE_PLAY` (`1`):** Active gameplay running physics, 8-enemy/shell AI, item updates, flagpole checks, and the 18-tick/sec countdown timer.
* **`STATE_PAUSE` (`2`):** Freezes physics and timer updates while drawing a yellow pause overlay; `P` resumes `STATE_PLAY`.
* **`STATE_DYING` (`3`):** Triggered by pit falls (`y >= 192`), Small Mario enemy damage, or timer expiration; holds for `27` ticks (~1.5 s) before calling `finish_death`.
* **`STATE_LIFE` (`4`):** Displays `MARIO DIED` and `LIVES REMAINING` for `36` ticks (~2.0 s) when lives remain, then rebuilds and resets the stage into `STATE_PLAY`.
* **`STATE_WIN` (`5`):** Triggered upon reaching the flagpole (`mario_x >= 920`); awards height points (`5000` or `100`) plus `game_time * 50` bonus and renders the red-framed summary panel.
* **`STATE_OVER` (`6`):** Triggered when `mario_lives` reaches `0`; renders the red-framed `GAME OVER` summary screen (`Enter` returns to `STATE_TITLE`).

### Debug Keys
* **None:** No undocumented debug keys or cheat shortcuts are active in the release build.

---

## Deviations, Bonus Features & Known Limitations

### Deviations from Manual
* **BIOS Font Screen Text vs. Custom Font:** Instead of building a custom bitmap alphabet for UI screens, `draw_text` reads the BIOS 8×8 ROM character table via `INT 10h AX=1130h BH=03h` to render crisp multi-colored text on the Title, Life-Lost, Win, and Game Over screens.
* **Minimalist Pause Overlay:** The pause state draws a solid yellow indicator banner (`draw_rect`) rather than rendering `"PAUSED"` text strings.

### Bonus Features
* **Transparent Pixel-Art Bitmaps & Mirroring:** Uses hand-crafted 2D color arrays (`mario_bitmap`, `goomba_bitmap`, `goomba_flat_bitmap`, `turtle_bitmap`, `shell_bitmap`, `mushroom_bitmap`) with horizontal direction mirroring and 2× scanline doubling for Super Mario instead of plain rectangles.
* **Extended 8-Enemy Roster & Pit-Falling Physics:** Expands the stage to 8 patrolling enemies and adds vertical gravity (`enemy_falling`, `shell_falling`) so both enemies and kicked shells fall into pits rather than walking across empty gaps.
* **Dual Control Scheme & High-Flag Style Bonus:** Supports both Arrow keys and `WASD` simultaneously, plus a 5000-point high-flag vs. 100-point low-flag contact check.

### Known Limitations
* **Single Hardcoded Stage:** The 60×12 level layout is compiled into `initialize_level` with no external level file loader.
* **Single-Slot Active Mushroom & Shell:** Only one spawned mushroom (`item_active`) and one kicked Koopa shell (`shell_active`) can be active at a time.
* **No Audio Output or VSync Polling:** Runs without PC speaker sound effects and blits directly to `0A000h` without waiting for VGA vertical retrace (`3DAh`).
* **Static Enemy Walk Cycles & Mushroom Movement:** Goombas and Koopas use single walking frames, and spawned mushrooms move horizontally (`+1 px/frame`) without wall/pit collision checks.
