; Super Mario Engine - 8086 NASM .COM entry point
; Build from this directory: nasm -f bin mario.asm -o MARIO.COM
[org 0x0100]
    jmp start

; Module 1: COM entry, shared game data and main frame loop.
; Procedures: start (initialise), main_loop (advance state once per timer tick).
; Inputs: none. Outputs: runs until clean quit. Clobbers registers across top-level loop.

%define SCREEN_W 320
%define SCREEN_H 200
%define TILE 16
%define MAP_W 60
%define MAP_H 12
%define MAP_SIZE 720
%define STATE_TITLE 0
%define STATE_PLAY 1
%define STATE_PAUSE 2
%define STATE_DYING 3
%define STATE_LIFE 4
%define STATE_WIN 5
%define STATE_OVER 6

game_state       db STATE_TITLE
quit_flag        db 0
tick_count       dw 0
seen_tick        dw 0
seconds_ticks    dw 0
game_time        dw 300
frame_seg        dw 0
old08_off        dw 0
old08_seg        dw 0
old09_off        dw 0
old09_seg        dw 0
key_state        times 128 db 0
key_pressed      times 128 db 0
key_e0           db 0

world_map        times MAP_SIZE db 0
mario_x          dw 32
mario_y          dw 160             ; feet coordinate; sprite top depends on form
mario_vx         dw 0
mario_vy         dw 0
mario_hp         db 1
mario_lives      db 3
mario_coins      dw 0
mario_score_lo   dw 0
mario_score_hi   dw 0
camera_x         dw 0
on_ground        db 1
invuln_ticks     dw 0
stomp_chain      db 0
facing_right     db 1
super_form       db 0
item_x           dw 0
item_y           dw 0
item_active      db 0
item_kind        db 0
enemies_left     db 8
enemy_x          dw 260, 500, 448, 624, 800, 832, 200, 320
enemy_y          dw 144, 144, 144, 144, 144, 144, 144, 144
enemy_dir        db 1, 0FFh, 1, 0FFh, 1, 1, 0FFh, 1
enemy_active     db 1, 1, 1, 1, 1, 1, 1, 1
enemy_type       db 0, 1, 0, 0, 0, 1, 0, 1
enemy_flattened  db 0, 0, 0, 0, 0, 0, 0, 0
enemy_flat_timer db 0, 0, 0, 0, 0, 0, 0, 0
enemy_falling    db 0, 0, 0, 0, 0, 0, 0, 0
enemy_fall_timer db 0, 0, 0, 0, 0, 0, 0, 0
enemy_fall_vy    dw 0, 0, 0, 0, 0, 0, 0, 0
shell_active      db 0
shell_x           dw 0
shell_y           dw 150
shell_dir         db 1
shell_grace       db 0
shell_falling     db 0
shell_fall_timer  db 0
shell_fall_vy     dw 0
shell_candidate_x dw 0
death_ticks      dw 0
level_won        db 0

start:
    push cs
    pop ds
    cld
    ; Keep the COM stack inside the resized program block before releasing memory.
    mov sp, program_end+256
    call reserve_frame_memory
    jc fatal_exit
    call install_interrupts
    jc fatal_exit
    call set_video_mode
    call new_game
    mov byte [game_state], STATE_TITLE

main_loop:
    call wait_for_tick
    call update_clock
    call update_state
    cmp byte [quit_flag], 1
    jne main_loop
    call clean_exit

fatal_exit:
    call clean_exit
enemy_candidate_x dw 0
