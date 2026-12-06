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





; Module 12: Coin pickup, question-block rewards and mushroom collection.
; hit_block changes the working map. award_coin applies the +200 and 100-coin life.

hit_block:
    push ax
    push bx
    push si
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .small_head_row
    sub ax, 33
    jmp .head_row
.small_head_row:
    sub ax, 17
.head_row:
    shr ax, 1
    shr ax, 1
    shr ax, 1
    shr ax, 1
    mov bx, MAP_W
    mul bx
    mov bx, [mario_x]
    add bx, 6
    shr bx, 1
    shr bx, 1
    shr bx, 1
    shr bx, 1
    add ax, bx
    mov si, ax
    cmp byte [world_map+si], 3
    je .coin_block
    cmp byte [world_map+si], 4
    je .mushroom_block
    cmp byte [world_map+si], 2
    jne .done
    cmp byte [super_form], 1
    jne .done
    mov byte [world_map+si], 0
    mov ax, 50
    call add_score
    jmp .done
.coin_block:
    mov byte [world_map+si], 5
    call award_coin
    jmp .done
.mushroom_block:
    mov byte [world_map+si], 5
    mov byte [item_active], 1
    mov byte [item_kind], 1
    mov ax, [mario_x]
    mov [item_x], ax
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .small_spawn
    sub ax, 44
    jmp .spawn_y_ready
.small_spawn:
    sub ax, 28
.spawn_y_ready:
    mov [item_y], ax
.done:
    pop si
    pop bx
    pop ax
    ret

update_items:
    push ax
    push bx
    push si
    xor si, si
.coin_loop:
    cmp si, MAP_SIZE
    jae .mushroom
    cmp byte [world_map+si], 11
    jne .coin_next
    ; World tile overlap with Mario.
    mov ax, si
    xor dx, dx
    mov bx, MAP_W
    div bx
    shl ax, 1
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add ax, 8
    mov bx, [mario_y]
    cmp byte [super_form], 1
    jne .small_coin_top
    sub bx, 32
    jmp .coin_top_ready
.small_coin_top:
    sub bx, 16
.coin_top_ready:
    cmp ax, bx
    jb .coin_next
    mov bx, [mario_y]
    cmp ax, bx
    ja .coin_next
    shl dx, 1
    shl dx, 1
    shl dx, 1
    shl dx, 1
    add dx, 8
    sub dx, [mario_x]
    cmp dx, 0FFF8h
    jl .coin_next
    cmp dx, 12
    jg .coin_next
    mov byte [world_map+si], 0
    call award_coin
.coin_next:
    inc si
    jmp .coin_loop
.mushroom:
    cmp byte [item_active], 1
    jne .done
    inc word [item_x]
    mov ax, [item_x]
    add ax, 12
    cmp ax, [mario_x]
    jbe .done
    mov ax, [mario_x]
    add ax, 12
    cmp ax, [item_x]
    jbe .done
    mov ax, [item_y]
    add ax, 12
    mov bx, [mario_y]
    cmp byte [super_form], 1
    jne .small_mario_top
    sub bx, 32
    jmp .mario_top_ready
.small_mario_top:
    sub bx, 16
.mario_top_ready:
    cmp ax, bx
    jbe .done
    mov ax, [item_y]
    mov bx, [mario_y]
    cmp ax, bx
    jae .done
    mov byte [item_active], 0
    cmp byte [super_form], 1
    je .mushroom_score
    mov byte [super_form], 1
    mov byte [mario_hp], 2
.mushroom_score:
    mov ax, 1000
    call add_score
.done:
    pop si
    pop bx
    pop ax
    ret

award_coin:
    push ax
    inc word [mario_coins]
    mov ax, 200
    call add_score
    cmp word [mario_coins], 100
    jb .done
    mov word [mario_coins], 0
    cmp byte [mario_lives], 99
    jae .done
    inc byte [mario_lives]
.done:
    pop ax
    ret

