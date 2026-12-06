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

; Module 13: Score, coin count, lives, health and time HUD.
; add_score accepts AX points and updates the 32-bit score with ADD/ADC.
; HUD uses compact colour bars for health and life/time indicators.

number_x         dw 0
number_y         dw 0
number_temp_hi   dw 0
number_temp_lo   dw 0
digit_masks      db 03Fh,006h,05Bh,04Fh,066h,06Dh,07Dh,007h,07Fh,06Fh
digit_current    db 0

%macro DRAW_SEGMENT 5
    test byte [digit_current], (1 << %1)
    jz %%skip
    mov ax, [number_x]
    add ax, %2
    mov bx, [number_y]
    add bx, %3
    mov cx, %4
    mov dx, %5
    push word 15
    push dx
    push cx
    push bx
    push ax
    call draw_rect
%%skip:
%endmacro

add_score:
    add [mario_score_lo], ax
    adc word [mario_score_hi], 0
    cmp word [mario_score_hi], 000Fh
    ja .maximum
    jb .done
    cmp word [mario_score_lo], 423Fh
    jbe .done
.maximum:
    mov word [mario_score_hi], 000Fh
    mov word [mario_score_lo], 423Fh
.done:
    ret

; draw_digit uses AL and the number_x/number_y scratch coordinates.
draw_digit:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    xor ah, ah
    mov si, ax
    mov al, [digit_masks+si]
    mov [digit_current], al
    DRAW_SEGMENT 0, 1, 0, 6, 2
    DRAW_SEGMENT 1, 6, 1, 2, 3
    DRAW_SEGMENT 2, 6, 5, 2, 3
    DRAW_SEGMENT 3, 1, 8, 6, 2
    DRAW_SEGMENT 4, 0, 5, 2, 3
    DRAW_SEGMENT 5, 0, 1, 2, 3
    DRAW_SEGMENT 6, 1, 4, 6, 2
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; draw_decimal accepts AX=value, BX=x, DX=y. Digits are drawn left-to-right.
draw_decimal:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov [number_x], bx
    mov [number_y], dx
    mov bx, 10
    xor cx, cx
.convert:
    xor dx, dx
    div bx
    push dx
    inc cx
    or ax, ax
    jnz .convert
.print:
    pop ax
    call draw_digit
    add word [number_x], 9
    loop .print
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; draw_score prints the full 32-bit score using repeated long division by ten.
draw_score:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov [number_x], bx
    mov [number_y], dx
    mov ax, [mario_score_hi]
    mov [number_temp_hi], ax
    mov ax, [mario_score_lo]
    mov [number_temp_lo], ax
    xor si, si
.divide:
    mov bx, 10
    xor dx, dx
    mov ax, [number_temp_hi]
    div bx
    mov [number_temp_hi], ax
    mov ax, [number_temp_lo]
    div bx
    mov [number_temp_lo], ax
    push dx
    inc si
    mov ax, [number_temp_hi]
    or ax, [number_temp_lo]
    jnz .divide
.digits:
    pop ax
    call draw_digit
    add word [number_x], 9
    dec si
    jnz .digits
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

draw_hud:
    push ax
    push bx
    push cx
    push dx
    push si
    ; Opaque top strip.
    mov ax, 0
    mov bx, 0
    mov cx, 320
    mov dx, 16
    mov si, 1
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    ; Health hearts.
    mov ax, 70
    mov bx, 4
    mov cx, 8
    mov dx, 8
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    cmp byte [mario_hp], 2
    jne .time
    mov ax, 82
    mov bx, 4
    mov cx, 8
    mov dx, 8
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
.time:
    ; Timer digits sit just before a separate bar that shrinks from 75 pixels.
    mov ax, [game_time]
    xor dx, dx
    mov bx, 4
    div bx
    mov cx, ax
    mov ax, 232
    mov bx, 5
    mov dx, 5
    mov si, 14
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov bx, 8
    mov dx, 3
    call draw_score
    mov ax, [mario_coins]
    mov bx, 120
    mov dx, 3
    call draw_decimal
    xor ax, ax
    mov al, [mario_lives]
    mov bx, 180
    mov dx, 3
    call draw_decimal
    mov ax, [game_time]
    mov bx, 202
    mov dx, 3
    call draw_decimal
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Module 14: Title, playing, paused, dying, life-lost, win and game-over states.
; update_state dispatches one simulation frame and interprets menu/pause controls.

update_state:
    cmp byte [key_pressed+01h], 1
    jne .not_escape
    mov byte [key_pressed+01h], 0
    cmp byte [game_state], STATE_TITLE
    jne .to_title
    mov byte [quit_flag], 1
    ret
.to_title:
    mov byte [game_state], STATE_TITLE
    ret
.not_escape:
    cmp byte [game_state], STATE_TITLE
    jne .not_title
    cmp byte [key_pressed+1Ch], 1
    je .title_start
    jmp .draw
.title_start:
    mov byte [key_pressed+1Ch], 0
    mov byte [game_state], STATE_PLAY
    call new_game
    jmp .draw
.not_title:
    cmp byte [game_state], STATE_PLAY
    jne .not_play
    cmp byte [key_pressed+19h], 1
    jne .playing
    mov byte [key_pressed+19h], 0
    mov byte [game_state], STATE_PAUSE
    jmp .draw
.playing:
    call update_physics
    call update_enemies
    call update_items
    call check_flag
    jmp .draw
.not_play:
    cmp byte [game_state], STATE_PAUSE
    jne .end_states
    cmp byte [key_pressed+19h], 1
    jne .draw
    mov byte [key_pressed+19h], 0
    mov byte [game_state], STATE_PLAY
    jmp .draw
.end_states:
    cmp byte [game_state], STATE_WIN
    je .end_screen
    cmp byte [game_state], STATE_OVER
    je .end_screen
    cmp byte [game_state], STATE_LIFE
    jne .death_state
    inc word [death_ticks]
    cmp word [death_ticks], 36
    jb .draw
    call initialize_level
    call reset_level
    mov byte [game_state], STATE_PLAY
    jmp .draw
.death_state:
    cmp byte [game_state], STATE_DYING
    jne .draw
    inc word [death_ticks]
    cmp word [death_ticks], 27
    jb .draw
    call finish_death
    jmp .draw
.end_screen:
    cmp byte [key_pressed+1Ch], 1
    je .end_confirmed
    jmp .draw
.end_confirmed:
    mov byte [key_pressed+1Ch], 0
    cmp byte [game_state], STATE_OVER
    jne .return_title
.return_title:
    mov byte [game_state], STATE_TITLE
    jmp .draw
.draw:
    call render_frame
    ret

render_frame:
    call clear_frame
    cmp byte [game_state], STATE_TITLE
    jne .check_win
    jmp .title
.check_win:
    cmp byte [game_state], STATE_WIN
    jne .check_over
    jmp .win_screen
.check_over:
    cmp byte [game_state], STATE_OVER
    jne .check_life
    jmp .over_screen
.check_life:
    cmp byte [game_state], STATE_LIFE
    jne .draw_world
    jmp .life_screen
.draw_world:
    call draw_sky_and_clouds
    call draw_level
    call draw_entities
    call draw_mario
    call draw_hud
    cmp byte [game_state], STATE_PAUSE
    je .pause_overlay
    jmp .present
.pause_overlay:
    mov ax, 90
    mov bx, 82
    mov cx, 140
    mov dx, 28
    mov si, 14
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    jmp .present
.title:
    mov byte [title_text_color], 15
    mov bx, 116
    mov dx, 28
    mov si, title_game
    call draw_text
    mov bx, 124
    mov dx, 58
    mov si, title_controls
    call draw_text
    mov bx, 96
    mov dx, 82
    mov si, title_w
    call draw_text
    mov bx, 96
    mov dx, 98
    mov si, title_a
    call draw_text
    mov bx, 92
    mov dx, 114
    mov si, title_d
    call draw_text
    mov bx, 68
    mov dx, 130
    mov si, title_s
    call draw_text
    mov bx, 124
    mov dx, 146
    mov si, title_p
    call draw_text
    mov bx, 108
    mov dx, 162
    mov si, title_enter
    call draw_text
    mov bx, 120
    mov dx, 178
    mov si, title_esc
    call draw_text
.present:
    call present_frame
    ret
.win_screen:
.over_screen:
.result_screen:
    ; Thin red frame around a black results panel.
    mov ax, 30
    mov bx, 28
    mov cx, 260
    mov dx, 2
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov ax, 30
    mov bx, 178
    mov cx, 260
    mov dx, 2
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov ax, 30
    mov bx, 28
    mov cx, 2
    mov dx, 152
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov ax, 288
    mov bx, 28
    mov cx, 2
    mov dx, 152
    mov si, 4
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov byte [title_text_color], 12
    cmp byte [game_state], STATE_WIN
    je .won_title
    mov bx, 124
    mov dx, 54
    mov si, game_over_title
    call draw_text
    jmp .result_stats
.won_title:
    mov bx, 96
    mov dx, 54
    mov si, won_title
    call draw_text
.result_stats:
    mov byte [title_text_color], 15
    mov bx, 68
    mov dx, 82
    mov si, final_score_label
    call draw_text
    mov bx, 168
    mov dx, 82
    call draw_score
    mov byte [title_text_color], 14
    mov bx, 88
    mov dx, 104
    mov si, result_coins_label
    call draw_text
    mov ax, [mario_coins]
    mov bx, 136
    mov dx, 104
    call draw_decimal
    mov bx, 188
    mov dx, 104
    mov si, result_time_label
    call draw_text
    mov ax, [game_time]
    mov bx, 228
    mov dx, 104
    call draw_decimal
    mov byte [title_text_color], 10
    mov bx, 76
    mov dx, 140
    mov si, result_prompt
    call draw_text
    jmp .present
.life_screen:
    mov ax, 56
    mov bx, 76
    mov cx, 208
    mov dx, 44
    mov si, 1
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov bx, 132
    mov dx, 82
    mov si, life_message
    call draw_text
    mov bx, 80
    mov dx, 98
    mov si, life_remaining
    call draw_text
    xor ax, ax
    mov al, [mario_lives]
    mov bx, 216
    mov dx, 98
    call draw_decimal
    jmp .present

; Draw a NUL-terminated string from DS:SI at BX,DX using the BIOS 8x8 font.
draw_text:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    mov [title_text_x], bx
    mov [title_text_y], dx
    cmp word [title_font_seg], 0
    jne .font_ready
    push bx
    push dx
    push si
    mov ax, 1130h
    mov bh, 03h
    int 10h
    mov [title_font_seg], es
    mov [title_font_off], bp
    pop si
    pop dx
    pop bx
.font_ready:
.next_char:
    lodsb
    or al, al
    jz .text_done
    xor ah, ah
    mov di, ax
    shl di, 1
    shl di, 1
    shl di, 1
    add di, [title_font_off]
    mov [title_char_off], di
    mov byte [title_row], 0
.next_row:
    mov ax, [title_font_seg]
    mov es, ax
    mov di, [title_char_off]
    xor bx, bx
    mov bl, [title_row]
    add di, bx
    mov al, [es:di]
    mov [title_row_bits], al
    xor ax, ax
    mov al, [title_row]
    add ax, [title_text_y]
    mov bx, 320
    mul bx
    add ax, [title_text_x]
    mov di, ax
    mov ax, [frame_seg]
    mov es, ax
    mov al, [title_row_bits]
    mov cx, 8
.next_pixel:
    test al, 80h
    jz .pixel_off
    mov ah, [title_text_color]
    mov [es:di], ah
.pixel_off:
    inc di
    shl al, 1
    loop .next_pixel
    inc byte [title_row]
    cmp byte [title_row], 8
    jne .next_row
    add word [title_text_x], 8
    jmp .next_char
.text_done:
    pop es
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

title_font_seg dw 0
title_font_off dw 0
title_char_off dw 0
title_text_x dw 0
title_text_y dw 0
title_row db 0
title_row_bits db 0
title_text_color db 15
title_game db 'SUPER MARIO', 0
title_controls db 'CONTROLS', 0
title_w db 'W / SPACE : JUMP', 0
title_a db 'A / LEFT  : LEFT', 0
title_d db 'D / RIGHT : RIGHT', 0
title_s db 'S : BRAKE   SHIFT : RUN', 0
title_p db 'P : PAUSE', 0
title_enter db 'ENTER : START', 0
title_esc db 'ESC : QUIT', 0
game_over_title db 'GAME OVER', 0
won_title db 'YOU WON THE GAME', 0
final_score_label db 'FINAL SCORE:', 0
result_coins_label db 'COINS:', 0
result_time_label db 'TIME:', 0
result_prompt db 'PRESS ENTER TO PLAY AGAIN', 0
life_message db 'MARIO DIED', 0
life_remaining db 'LIVES REMAINING:', 0
lives_zero_message db '0 LIVES REMAINING', 0
game_over_message db 'GAME OVER', 0

; Module 15: damage, death/life reset, win and clean exit.
; clean_exit restores IRQ vectors, returns to text mode, frees the frame segment and exits DOS.

reset_level:
    mov word [mario_x], 32
    mov word [mario_y], 160
    mov word [mario_vx], 0
    mov word [mario_vy], 0
    mov byte [mario_hp], 1
    mov byte [super_form], 0
    mov byte [on_ground], 1
    mov word [camera_x], 0
    mov word [game_time], 300
    mov word [seconds_ticks], 0
    mov word [invuln_ticks], 0
    mov byte [enemy_active], 1
    mov byte [enemy_active+1], 1
    mov byte [enemy_active+2], 1
    mov byte [enemy_active+3], 1
    mov byte [enemy_active+4], 1
    mov byte [enemy_active+5], 1
    mov byte [enemy_active+6], 1
    mov byte [enemy_active+7], 1
    mov byte [enemy_flattened], 0
    mov byte [enemy_flattened+1], 0
    mov byte [enemy_flattened+2], 0
    mov byte [enemy_flattened+3], 0
    mov byte [enemy_flattened+4], 0
    mov byte [enemy_flattened+5], 0
    mov byte [enemy_flattened+6], 0
    mov byte [enemy_flattened+7], 0
    mov byte [enemy_falling], 0
    mov byte [enemy_falling+1], 0
    mov byte [enemy_falling+2], 0
    mov byte [enemy_falling+3], 0
    mov byte [enemy_falling+4], 0
    mov byte [enemy_falling+5], 0
    mov byte [enemy_falling+6], 0
    mov byte [enemy_falling+7], 0
    mov byte [enemy_fall_timer], 0
    mov byte [enemy_fall_timer+1], 0
    mov byte [enemy_fall_timer+2], 0
    mov byte [enemy_fall_timer+3], 0
    mov byte [enemy_fall_timer+4], 0
    mov byte [enemy_fall_timer+5], 0
    mov byte [enemy_fall_timer+6], 0
    mov byte [enemy_fall_timer+7], 0
    mov word [enemy_fall_vy], 0
    mov word [enemy_fall_vy+2], 0
    mov word [enemy_fall_vy+4], 0
    mov word [enemy_fall_vy+6], 0
    mov word [enemy_fall_vy+8], 0
    mov word [enemy_fall_vy+10], 0
    mov word [enemy_fall_vy+12], 0
    mov word [enemy_fall_vy+14], 0
    mov byte [enemy_flat_timer], 0
    mov byte [enemy_flat_timer+1], 0
    mov byte [enemy_flat_timer+2], 0
    mov byte [enemy_flat_timer+3], 0
    mov byte [enemy_flat_timer+4], 0
    mov byte [enemy_flat_timer+5], 0
    mov byte [enemy_flat_timer+6], 0
    mov byte [enemy_flat_timer+7], 0
    mov word [enemy_x], 260
    mov word [enemy_x+2], 500
    mov word [enemy_x+4], 448
    mov word [enemy_x+6], 624
    mov word [enemy_x+8], 800
    mov word [enemy_x+10], 832
    mov word [enemy_x+12], 200
    mov word [enemy_x+14], 320
    mov word [enemy_y], 144
    mov word [enemy_y+2], 144
    mov word [enemy_y+4], 144
    mov word [enemy_y+6], 144
    mov word [enemy_y+8], 144
    mov word [enemy_y+10], 144
    mov word [enemy_y+12], 144
    mov word [enemy_y+14], 144
    mov byte [enemy_dir], 1
    mov byte [enemy_dir+1], 0FFh
    mov byte [enemy_dir+2], 1
    mov byte [enemy_dir+3], 0FFh
    mov byte [enemy_dir+4], 1
    mov byte [enemy_dir+5], 1
    mov byte [enemy_dir+6], 0FFh
    mov byte [enemy_dir+7], 1
    mov byte [enemy_type], 0
    mov byte [enemy_type+1], 1
    mov byte [enemy_type+2], 0
    mov byte [enemy_type+3], 0
    mov byte [enemy_type+4], 0
    mov byte [enemy_type+5], 1
    mov byte [enemy_type+6], 0
    mov byte [enemy_type+7], 1
    mov byte [item_active], 0
    mov byte [shell_active], 0
    mov word [shell_x], 0
    mov word [shell_y], 150
    mov byte [shell_falling], 0
    mov byte [shell_fall_timer], 0
    mov word [shell_fall_vy], 0
    mov byte [shell_dir], 1
    mov byte [shell_grace], 0
    ret

new_game:
    mov byte [mario_lives], 3
    mov word [mario_coins], 0
    mov word [mario_score_lo], 0
    mov word [mario_score_hi], 0
    call initialize_level
    call reset_level
    ret

hurt_player:
    cmp byte [super_form], 1
    jne begin_death
    mov byte [super_form], 0
    mov byte [mario_hp], 1
    mov word [invuln_ticks], 36
    ret

begin_death:
    cmp byte [game_state], STATE_DYING
    je .done
    mov byte [game_state], STATE_DYING
    mov word [death_ticks], 0
.done:
    ret

finish_death:
    dec byte [mario_lives]
    cmp byte [mario_lives], 0
    je .game_over
    mov word [death_ticks], 0
    mov byte [game_state], STATE_LIFE
    ret
.game_over:
    mov byte [game_state], STATE_OVER
    ret

check_flag:
    cmp word [mario_x], 920
    jb .done
    mov byte [game_state], STATE_WIN
    ; High flag contact gives 5000; low contact gives 100 style points.
    mov ax, [mario_y]
    cmp ax, 112
    ja .low_flag
    mov ax, 5000
    jmp .flag_score
.low_flag:
    mov ax, 100
.flag_score:
    call add_score
    ; Add remaining-time bonus (50 points/second).
    mov ax, [game_time]
    mov bx, 50
    mul bx
    ; Saturate the extra time award to the 16-bit AddScore input.
    or dx, dx
    jz .time_bonus
    mov ax, 0FFFFh
.time_bonus:
    call add_score
.done:
    ret

clean_exit:
    push ax
    push dx
    push ds
    ; Restore original IRQ vectors even when initialization failed part-way.
    push cs
    pop ds
    cmp word [old08_seg], 0
    je .skip08
    mov dx, [old08_off]
    mov ax, [old08_seg]
    mov ds, ax
    mov ax, 2508h
    int 21h
    push cs
    pop ds
.skip08:
    cmp word [old09_seg], 0
    je .video
    mov dx, [old09_off]
    mov ax, [old09_seg]
    mov ds, ax
    mov ax, 2509h
    int 21h
    push cs
    pop ds
.video:
    mov ax, 0003h
    int 10h
    mov ax, [frame_seg]
    or ax, ax
    jz .exit
    mov es, ax
    mov ah, 49h
    int 21h
.exit:
    pop ds
    pop dx
; Module 2: VGA mode 13h setup and drawing helpers.
; Procedures: set_video_mode, draw_rect. draw_rect stack arguments: x,y,w,h,color.
; draw_rect preserves all registers. The off-screen segment is selected for each call.

set_video_mode:
    mov ax, 0013h
    int 10h
    ret

; DrawRect(x,y,width,height,color), signed screen coordinates are clipped.
draw_rect:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    mov ax, [bp+4]
    mov bx, [bp+6]
    mov cx, [bp+8]
    mov dx, [bp+10]
    mov si, [bp+12]
    or cx, cx
    jz .done
    or dx, dx
    jz .done
    cmp ax, 0
    jge .x_nonnegative
    mov bx, ax
    neg bx
    cmp cx, bx
    jbe .done
    sub cx, bx
    mov [bp+8], cx
    mov ax, 0
    mov [bp+4], ax
.x_nonnegative:
    mov bx, [bp+6]
    cmp bx, 0
    jl .done
    cmp ax, SCREEN_W
    jae .done
    cmp bx, SCREEN_H
    jae .done
    mov ax, SCREEN_H
    sub ax, bx
    cmp dx, ax
    jbe .height_ok
    mov dx, ax
.height_ok:
    mov [bp+10], dx
    mov es, [frame_seg]
.row:
    push ax
    push bx
    push cx
    push dx
    mov ax, bx
    mov dx, 320
    mul dx
    add ax, [bp+4]
    mov di, ax
    mov al, byte [bp+12]
    mov cx, [bp+8]
    mov dx, SCREEN_W
    sub dx, [bp+4]
    cmp cx, dx
    jbe .width_ok
    mov cx, dx
.width_ok:
    rep stosb
    pop dx
    pop cx
    pop bx
    pop ax
    inc bx
    dec word [bp+10]
    jnz .row
.done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10
; Module 4: Pixel-art Mario and rectangle-drawn entities.
; draw_mario and draw_entities use screen coordinates and preserve registers.

draw_mario:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    mov ax, [mario_x]
    sub ax, [camera_x]
    mov [mario_draw_x], ax
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .small_sprite
    sub ax, 32
    jmp .sprite_top_ready
.small_sprite:
    sub ax, 16
.sprite_top_ready:
    mov [mario_draw_y], ax
    cmp word [invuln_ticks], 0
    je .sprite_visible
    test byte [tick_count], 4
    jnz .sprite_visible
    jmp .done
.sprite_visible:
    mov ax, [frame_seg]
    mov es, ax
    mov byte [mario_sprite_row], 0
.sprite_row:
    cmp byte [mario_sprite_row], 16
    jb .sprite_row_draw
    jmp .done
.sprite_row_draw:
    ; Find this row in the 12 by 16 sprite and mirror it when facing left.
    xor ax, ax
    mov al, [mario_sprite_row]
    mov bx, 12
    mul bx
    mov si, mario_bitmap
    add si, ax
    cmp byte [facing_right], 1
    je .source_ready
    add si, 11
.source_ready:
    mov [mario_sprite_source], si
    ; The large form doubles each sprite row to match its 32 pixel height.
    xor ax, ax
    mov al, [mario_sprite_row]
    cmp byte [super_form], 1
    jne .sprite_row_scale_ready
    shl ax, 1
.sprite_row_scale_ready:
    add ax, [mario_draw_y]
    mov bx, 320
    mul bx
    add ax, [mario_draw_x]
    mov [mario_sprite_dest], ax
    mov byte [mario_sprite_pass], 0
.sprite_row_pass:
    mov si, [mario_sprite_source]
    mov di, [mario_sprite_dest]
    cmp byte [mario_sprite_pass], 0
    je .sprite_pixels_start
    add di, 320
.sprite_pixels_start:
    mov byte [mario_sprite_col], 0
.sprite_pixel:
    cmp byte [facing_right], 1
    jne .read_mirrored_pixel
    lodsb
    jmp .pixel_ready
.read_mirrored_pixel:
    mov al, [si]
    dec si
.pixel_ready:
    or al, al
    jz .pixel_transparent
    mov [es:di], al
.pixel_transparent:
    inc di
    inc byte [mario_sprite_col]
    cmp byte [mario_sprite_col], 12
    jb .sprite_pixel
    inc byte [mario_sprite_pass]
    cmp byte [super_form], 1
    jne .sprite_row_done
    cmp byte [mario_sprite_pass], 2
    jb .sprite_row_pass
.sprite_row_done:
    inc byte [mario_sprite_row]
    jmp .sprite_row
.done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

mario_draw_x       dw 0
mario_draw_y       dw 0
mario_sprite_source dw 0
mario_sprite_dest   dw 0
mario_sprite_row    db 0
mario_sprite_col    db 0
mario_sprite_pass   db 0
; VGA colors: red hat/shirt, blue overalls, tan face, white eyes, brown shoes.
mario_bitmap:
    db 0,0,4,4,4,4,4,4,4,4,0,0
    db 0,4,4,4,4,4,4,15,15,4,4,0
    db 4,4,4,4,4,4,14,14,4,4,4,4
    db 4,4,4,4,4,4,4,4,4,4,4,4
    db 0,4,4,4,4,4,4,4,4,4,4,0
    db 0,0,6,6,14,14,14,14,14,6,0,0
    db 0,6,6,14,15,14,15,14,14,14,6,0
    db 0,6,6,14,15,0,15,14,14,14,14,0
    db 0,0,6,14,14,14,14,14,14,14,0,0
    db 0,0,0,14,14,14,14,14,14,15,15,0
    db 0,4,4,4,1,1,4,4,1,1,4,0
    db 4,4,4,4,1,1,1,1,4,4,4,0
    db 4,4,4,4,1,1,1,1,1,4,4,0
    db 0,0,6,6,1,1,1,1,6,6,0,0
    db 0,6,6,6,0,0,1,1,6,6,6,0
    db 6,6,6,0,0,0,0,1,6,6,6,0
draw_entities:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    xor si, si
.enemy:
    cmp si, 8
    jb .enemy_index_valid
    jmp .done
.enemy_index_valid:
    cmp byte [enemy_active+si], 0
    jne .enemy_is_active
    jmp .next
.enemy_is_active:
    mov di, si
    shl di, 1
    cmp byte [enemy_flattened+si], 1
    jne .check_enemy_type
    mov ax, [enemy_x+di]
    sub ax, [camera_x]
    mov bx, [enemy_y+di]
    add bx, 8
    mov cx, 14
    mov dx, 6
    mov byte [entity_sprite_mirror], 0
    push si
    mov si, goomba_flat_bitmap
    call draw_entity_bitmap
    pop si
    jmp .next
.check_enemy_type:
    cmp byte [enemy_type+si], 1
    jne .red_enemy
    mov ax, [enemy_x+di]
    sub ax, [camera_x]
    mov bx, [enemy_y+di]
    mov cx, 14
    mov dx, 14
    mov byte [entity_sprite_mirror], 0
    cmp byte [enemy_dir+si], 1
    je .koopa_direction_ready
    mov byte [entity_sprite_mirror], 1
.koopa_direction_ready:
    push si
    mov si, turtle_bitmap
    call draw_entity_bitmap
    pop si
    jmp .next
.red_enemy:
    mov ax, [enemy_x+di]
    sub ax, [camera_x]
    mov bx, [enemy_y+di]
    mov cx, 14
    mov dx, 14
    mov byte [entity_sprite_mirror], 0
    push si
    mov si, goomba_bitmap
    call draw_entity_bitmap
    pop si
.next:
    inc si
    jmp .enemy
.done:
    cmp byte [item_active], 1
    jne .shell
    mov ax, [item_x]
    sub ax, [camera_x]
    mov bx, [item_y]
    mov cx, 12
    mov dx, 12
    mov byte [entity_sprite_mirror], 0
    mov si, mushroom_bitmap
    call draw_entity_bitmap
.shell:
    cmp byte [shell_active], 1
    jne .exit
    mov ax, [shell_x]
    sub ax, [camera_x]
    mov bx, [shell_y]
    mov cx, 14
    mov dx, 8
    mov byte [entity_sprite_mirror], 0
    mov si, shell_bitmap
    call draw_entity_bitmap
.exit:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw a transparent byte bitmap. AX,BX position; CX,DX size; SI bitmap.
draw_entity_bitmap:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    mov [entity_sprite_x], ax
    mov [entity_sprite_y], bx
    mov [entity_sprite_width], cx
    mov [entity_sprite_height], dx
    mov [entity_sprite_source], si
    mov ax, [entity_sprite_x]
    test ax, 8000h
    jz .entity_x_nonnegative
    jmp .entity_done
.entity_x_nonnegative:
    cmp ax, 320
    jb .entity_x_inside
    jmp .entity_done
.entity_x_inside:
    add ax, [entity_sprite_width]
    cmp ax, 320
    jbe .entity_x_visible
    jmp .entity_done
.entity_x_visible:
    mov ax, [frame_seg]
    mov es, ax
    xor bp, bp
.entity_row:
    cmp bp, [entity_sprite_height]
    jb .entity_row_draw
    jmp .entity_done
.entity_row_draw:
    mov ax, bp
    mul word [entity_sprite_width]
    mov si, [entity_sprite_source]
    add si, ax
    cmp byte [entity_sprite_mirror], 0
    je .entity_source_ready
    mov ax, [entity_sprite_width]
    dec ax
    add si, ax
.entity_source_ready:
    mov [entity_sprite_row_source], si
    mov ax, [entity_sprite_y]
    add ax, bp
    mov bx, 320
    mul bx
    add ax, [entity_sprite_x]
    mov di, ax
    mov si, [entity_sprite_row_source]
    mov cx, [entity_sprite_width]
.entity_pixel:
    cmp byte [entity_sprite_mirror], 0
    jne .entity_pixel_mirror
    lodsb
    jmp .entity_pixel_ready
.entity_pixel_mirror:
    mov al, [si]
    dec si
.entity_pixel_ready:
    or al, al
    jz .entity_pixel_transparent
    mov [es:di], al
.entity_pixel_transparent:
    inc di
    loop .entity_pixel
    inc bp
    jmp .entity_row
.entity_done:
    pop es
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

entity_sprite_x          dw 0
entity_sprite_y          dw 0
entity_sprite_width      dw 0
entity_sprite_height     dw 0
entity_sprite_source     dw 0
entity_sprite_row_source dw 0
entity_sprite_mirror     db 0

; Flattened Goomba shown briefly after Mario stomps it.
goomba_flat_bitmap:
    db 0,0,0,0,0,6,6,6,6,0,0,0,0,0
    db 0,0,0,6,6,6,6,6,6,6,0,0,0,0
    db 0,0,6,6,15,1,1,1,15,6,6,0,0,0
    db 0,6,6,1,15,15,6,6,15,15,1,6,0,0
    db 0,6,6,6,6,6,6,6,6,6,6,6,0,0
    db 1,1,1,0,0,0,0,0,0,0,1,1,1,0

; Brown Goomba enemy with eyebrows, eyes and feet.
goomba_bitmap:
    db 0,0,0,6,6,6,6,6,6,0,0,0,0,0
    db 0,0,6,6,6,6,6,6,6,6,0,0,0,0
    db 0,6,6,6,6,6,6,6,6,6,6,0,0,0
    db 6,6,6,6,6,6,6,6,6,6,6,6,0,0
    db 6,6,1,1,6,6,6,6,1,1,6,6,0,0
    db 6,6,1,15,6,6,6,6,1,15,6,6,0,0
    db 6,6,1,15,6,6,6,6,1,15,6,6,0,0
    db 6,6,6,6,14,14,14,14,6,6,6,6,0,0
    db 0,6,6,14,14,14,14,14,14,6,6,0,0,0
    db 0,0,6,6,6,6,6,6,6,6,0,0,0,0
    db 0,0,0,1,1,1,1,1,1,0,0,0,0,0
    db 0,0,1,1,1,1,1,1,1,1,0,0,0,0
    db 0,1,1,1,0,0,0,0,1,1,1,0,0,0
    db 1,1,1,0,0,0,0,0,0,1,1,1,0,0,0

; Green turtle enemy: shell, head, face and feet.
turtle_bitmap:
    db 0,0,0,0,0,0,0,0,14,14,0,0,0,0
    db 0,0,0,0,0,0,0,10,14,14,14,0,0,0
    db 0,0,0,2,10,10,10,10,14,14,14,0,0,0
    db 0,0,2,10,10,2,10,10,10,14,14,14,0,0
    db 0,2,10,10,10,2,10,10,10,10,14,14,14,0
    db 2,10,10,10,10,10,10,10,10,10,14,14,1,0
    db 2,10,10,10,10,10,10,10,10,10,14,14,1,0
    db 2,10,10,10,10,2,10,10,10,10,14,14,14,0
    db 0,2,10,10,10,10,10,10,10,10,14,14,0,0
    db 0,0,2,2,2,2,2,2,2,2,14,0,0,0
    db 0,0,0,14,14,0,0,0,0,14,14,0,0,0
    db 0,0,0,14,14,0,0,0,0,14,14,0,0,0
    db 0,0,15,15,0,0,0,0,0,0,15,15,0,0
    db 0,15,15,15,0,0,0,0,0,0,15,15,15,0

; Green shell shown after a successful stomp.
shell_bitmap:
    db 0,0,0,2,10,10,10,10,10,10,2,0,0,0
    db 0,0,2,10,10,2,10,10,2,10,10,2,0,0
    db 0,2,10,10,10,10,10,10,10,10,10,10,2,0
    db 2,10,10,10,10,2,10,10,2,10,10,10,10,2
    db 2,10,10,10,10,10,10,10,10,10,10,10,10,2
    db 0,2,10,10,10,10,10,10,10,10,10,10,2,0
    db 0,0,2,2,2,2,2,2,2,2,2,2,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0

; Red-and-white mushroom power-up sprite.
mushroom_bitmap:
    db 0,0,4,4,4,4,4,4,4,4,0,0
    db 0,4,4,4,15,15,4,4,15,4,4,0
    db 4,4,15,15,15,15,15,4,4,4,4,4
    db 4,4,15,15,15,15,15,4,4,4,4,4
    db 4,4,4,4,4,4,4,4,4,4,4,4
    db 0,4,4,4,4,4,4,4,4,4,4,0
    db 0,0,0,15,15,15,15,15,15,0,0,0
    db 0,0,0,15,14,14,14,14,15,0,0,0
    db 0,0,0,15,14,14,14,14,15,0,0,0
    db 0,0,0,15,15,15,15,15,15,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0
    pop ax
    mov ax, 4C00h
    int 21h

program_end:
; Module 9: Horizontal acceleration, friction, 8.8 vertical velocity and jumping.
; update_physics reads arrows or WASD (A=1Eh, D=20h, W=11h); S brakes. Shift runs; Space also jumps.

update_physics:
    push ax
    push bx
    push cx
    cmp byte [key_state+04Bh], 0
    jne .left
    cmp byte [key_state+01Eh], 0
    je .right
.left:
    mov byte [facing_right], 0
    mov ax, [mario_vx]
    sub ax, 0020h
    cmp byte [key_state+02Ah], 0
    je .walk_left_limit
    cmp ax, 0FD00h
    jae .save_left
    mov ax, 0FD00h
    jmp .save_left
.walk_left_limit:
    cmp ax, 0FE00h
    jae .save_left
    mov ax, 0FE00h
.save_left:
    mov [mario_vx], ax
    jmp .vertical
.right:
    cmp byte [key_state+04Dh], 0
    jne .move_right
    cmp byte [key_state+20h], 0
    je .brake
.move_right:
    mov byte [facing_right], 1
    mov ax, [mario_vx]
    add ax, 0020h
    cmp byte [key_state+02Ah], 0
    jne .run_right_limit
    cmp ax, 0200h
    jbe .write_vx
    mov ax, 0200h
    jmp .write_vx
.run_right_limit:
    cmp ax, 0300h
    jbe .write_vx
    mov ax, 0300h
.write_vx:
    mov [mario_vx], ax
    jmp .vertical
.brake:
    cmp byte [key_state+01Fh], 0
    je .friction
    mov word [mario_vx], 0
    jmp .vertical
.friction:
    mov ax, [mario_vx]
    or ax, ax
    jz .vertical
    test ax, 8000h
    jnz .friction_left
    sub ax, 0010h
    jnc .friction_save
    xor ax, ax
    jmp .friction_save
.friction_left:
    add ax, 0010h
    js .friction_save
    xor ax, ax
.friction_save:
    mov [mario_vx], ax
.vertical:
    cmp byte [key_state+39h], 0
    jne .jump_check
    cmp byte [key_state+11h], 0
    je .jump_cut
.jump_check:
    cmp byte [on_ground], 1
    jne .jump_cut
    mov word [mario_vy], 0FA80h
    mov byte [on_ground], 0
.jump_cut:
    cmp byte [key_state+39h], 0
    jne .gravity
    cmp byte [key_state+11h], 0
    jne .gravity
    cmp word [mario_vy], 0
    jge .gravity
    cmp word [mario_vy], 0FE00h
    jge .gravity
    mov word [mario_vy], 0FE00h
.gravity:
    mov ax, [mario_vy]
    add ax, 0040h
    cmp ax, 0400h
    jle .vy_save
    mov ax, 0400h
.vy_save:
    mov [mario_vy], ax
    ; Keep positions in whole pixels; velocity high byte is signed pixel delta.
    mov ax, [mario_vx]
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    add [mario_x], ax
    mov ax, [mario_vy]
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    add [mario_y], ax
    call collide_world
    call update_camera
    cmp word [invuln_ticks], 0
    je .done
    dec word [invuln_ticks]
.done:
; Module 10: Tile collision, pits, head hits and entity overlap.
; collide_world snaps Mario to the floor and triggers blocks on upward contact.

collide_world:
    push ax
    push bx
    push cx
    push si
    ; Stop horizontal motion at solid side tiles.
    cmp word [mario_vx], 0
    jge .check_right_wall
    cmp word [mario_x], 0
    jne .left_wall_test
    mov word [mario_vx], 0
    jmp .floor
.left_wall_test:
    mov bx, [mario_x]
    dec bx
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .left_small_height
    sub ax, 24
    jmp .left_query
.left_small_height:
    sub ax, 8
.left_query:
    call get_tile
    call is_solid_tile
    jnc .check_right_wall
    mov ax, [mario_x]
    and ax, 0FFF0h
    add ax, 16
    mov [mario_x], ax
    mov word [mario_vx], 0
    jmp .floor
.check_right_wall:
    cmp word [mario_vx], 0
    jle .floor
    mov bx, [mario_x]
    add bx, 12
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .right_small_height
    sub ax, 24
    jmp .right_query
.right_small_height:
    sub ax, 8
.right_query:
    call get_tile
    call is_solid_tile
    jnc .floor
    mov ax, [mario_x]
    add ax, 12
    and ax, 0FFF0h
    sub ax, 12
    mov [mario_x], ax
    mov word [mario_vx], 0
.floor:
    ; Floor / pipe landing: query tile at Mario's feet.
    mov ax, [mario_y]
    mov bx, [mario_x]
    add bx, 6
    call get_tile
    call is_solid_tile
    jnc .head
    mov ax, [mario_y]
    and ax, 0FFF0h
    mov [mario_y], ax
    mov word [mario_vy], 0
    mov byte [on_ground], 1
    mov byte [stomp_chain], 0
    jmp .pit
.head:
    mov byte [on_ground], 0
    cmp word [mario_vy], 0
    jge .pit
    mov ax, [mario_y]
    cmp byte [super_form], 1
    jne .small_head
    sub ax, 33
    jmp .head_query
.small_head:
    sub ax, 17
.head_query:
    mov bx, [mario_x]
    add bx, 6
    call get_tile
    cmp al, 2
    je .block_hit
    cmp al, 3
    je .block_hit
    cmp al, 4
    je .block_hit
    jmp .pit
.block_hit:
    call hit_block
    mov word [mario_vy], 0
.pit:
    cmp word [mario_y], 192
    jb .done
    call begin_death
.done:
    pop si
    pop cx
    pop bx
    pop ax
    ret

; AL tile. Carry set for codes treated as solid.
is_solid_tile:
    cmp al, 0
    je .no
    cmp al, 11
    je .no
    cmp al, 12
    je .no
    stc
    ret
.no:
    clc
    ret
; Module 11: Goomba / Koopa walking, stomp detection and shell behaviour.
; update_enemies changes world coordinates and checks Mario overlap.

update_enemies:
    push ax
    push bx
    push cx
    push si
    push di
    xor si, si
.loop:
    cmp si, 8
    jb .enemy_step
    jmp .shell
.enemy_step:
    cmp byte [enemy_active+si], 0
    jne .active_enemy
    jmp .next
.active_enemy:
    cmp byte [enemy_falling+si], 1
    jne .check_flattened
    jmp .falling_enemy
.check_flattened:
    cmp byte [enemy_flattened+si], 1
    jne .walking_enemy
    cmp byte [enemy_flat_timer+si], 0
    je .remove_flat_goomba
    dec byte [enemy_flat_timer+si]
    jnz .flat_goomba_wait
.remove_flat_goomba:
    mov byte [enemy_active+si], 0
    mov byte [enemy_flattened+si], 0
    jmp .next
.flat_goomba_wait:
    jmp .next
.falling_enemy:
    mov di, si
    shl di, 1
    add word [enemy_fall_vy+di], 0080h
    cmp word [enemy_fall_vy+di], 0600h
    jbe .fall_velocity_ready
    mov word [enemy_fall_vy+di], 0600h
.fall_velocity_ready:
    mov ax, [enemy_fall_vy+di]
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    add [enemy_y+di], ax
    dec byte [enemy_fall_timer+si]
    jz .fall_expired
    jmp .next
.fall_expired:
    mov byte [enemy_active+si], 0
    mov byte [enemy_falling+si], 0
    jmp .next
.walking_enemy:
    mov di, si
    shl di, 1
    mov ax, [enemy_x+di]
    cmp byte [enemy_dir+si], 1
    jne .move_left
    inc ax
    cmp ax, 944
    jb .check_right_obstacle
    jmp .turn_left
.check_right_obstacle:
    mov [enemy_candidate_x], ax
    mov bx, ax
    add bx, 14
    mov ax, [enemy_y+di]
    add ax, 7
    push si
    call get_tile
    call is_solid_tile
    pop si
    jnc .right_path_clear
    jmp .turn_left
.right_path_clear:
    mov ax, [enemy_candidate_x]
    jmp .save
.turn_left:
    mov byte [enemy_dir+si], 0FFh
    mov ax, [enemy_x+di]
    jmp .save
.move_left:
    dec ax
    cmp ax, 8
    ja .check_left_obstacle
    jmp .turn_right
.check_left_obstacle:
    mov [enemy_candidate_x], ax
    mov bx, ax
    mov ax, [enemy_y+di]
    add ax, 7
    push si
    call get_tile
    call is_solid_tile
    pop si
    jnc .left_path_clear
    jmp .turn_right
.left_path_clear:
    mov ax, [enemy_candidate_x]
    jmp .save
.turn_right:
    mov byte [enemy_dir+si], 1
    mov ax, [enemy_x+di]
.save:
    mov [enemy_x+di], ax
    ; Check the tile beneath the enemy after moving; missing ground starts a fall.
    push ax
    mov bx, [enemy_x+di]
    add bx, 7
    mov ax, [enemy_y+di]
    add ax, 16
    push si
    call get_tile
    call is_solid_tile
    pop si
    pop ax
    jc .enemy_has_ground
    mov byte [enemy_falling+si], 1
    mov byte [enemy_fall_timer+si], 18
    mov di, si
    shl di, 1
    mov word [enemy_fall_vy+di], 0
.enemy_has_ground:
    ; A simple 14 by 14 overlap test against Mario's 12 by 16 hitbox.
    mov bx, [mario_x]
    add bx, 12
    cmp ax, bx
    jb .enemy_horizontal_overlap
    jmp .next
.enemy_horizontal_overlap:
    mov bx, ax
    add bx, 14
    mov cx, [mario_x]
    cmp bx, cx
    ja .enemy_vertical_overlap
    jmp .next
.enemy_vertical_overlap:
    ; Check vertical hitbox overlap before deciding on damage or a stomp.
    mov ax, [mario_y]
    mov bx, [enemy_y+di]
    cmp ax, bx
    ja .enemy_body_overlap
    jmp .next
.enemy_body_overlap:
    mov cx, ax
    cmp byte [super_form], 1
    jne .small_mario_height
    sub cx, 32
    jmp .mario_height_ready
.small_mario_height:
    sub cx, 16
.mario_height_ready:
    mov bx, [enemy_y+di]
    add bx, 14
    cmp cx, bx
    jb .enemy_vertical_overlap_ok
    jmp .next
.enemy_vertical_overlap_ok:
    ; Only stomp while falling and when Mario reaches the enemy from above.
    cmp word [mario_vy], 0
    jle .hurt
    mov bx, [enemy_y+di]
    add bx, 4
    cmp ax, bx
    ja .hurt
    cmp byte [enemy_type+si], 1
    je .stomp_koopa
    mov byte [enemy_flattened+si], 1
    mov byte [enemy_flat_timer+si], 54
    jmp .stomp_bounce
.stomp_koopa:
    mov byte [enemy_active+si], 0
    mov byte [shell_active], 1
    mov byte [shell_dir], 0
    mov byte [shell_grace], 8
    mov ax, [enemy_x+di]
    mov [shell_x], ax
    mov word [shell_y], 150
    mov byte [shell_falling], 0
    mov byte [shell_fall_timer], 0
    mov word [shell_fall_vy], 0
.stomp_bounce:
    mov word [mario_vy], 0FD00h
.stomp_points:
    mov ax, 100
    xor cx, cx
    mov cl, [stomp_chain]
    cmp cl, 6
    jbe .chain_scale
    mov cl, 6
.chain_scale:
    jcxz .award_stomp
.scale_again:
    shl ax, 1
    loop .scale_again
.award_stomp:
    call add_score
    cmp byte [stomp_chain], 6
    jae .next
    inc byte [stomp_chain]
    jmp .next
.hurt:
    cmp word [invuln_ticks], 0
    jne .next
    call hurt_player
.next:
    inc si
    jmp .loop
.shell:
    cmp byte [shell_active], 1
    je .shell_active
    jmp .done
.shell_active:
    cmp byte [shell_grace], 0
    je .shell_player
    dec byte [shell_grace]
.shell_player:
    mov ax, [shell_x]
    mov bx, [mario_x]
    add bx, 12
    cmp ax, bx
    jae .shell_move
    add ax, 14
    cmp ax, [mario_x]
    jbe .shell_move
    ; Check overlap against the shell's current vertical position.
    mov bx, [mario_y]
    mov ax, [shell_y]
    cmp bx, ax
    ja .shell_mario_not_above
    jmp .shell_move
.shell_mario_not_above:
    mov cx, bx
    cmp byte [super_form], 1
    jne .small_shell_mario
    sub cx, 32
    jmp .shell_height_ready
.small_shell_mario:
    sub cx, 16
.shell_height_ready:
    mov ax, [shell_y]
    add ax, 8
    cmp cx, ax
    jb .shell_vertical_overlap
    jmp .shell_move
.shell_vertical_overlap:
    cmp byte [shell_dir], 0
    jne .shell_damage
    cmp byte [facing_right], 0
    je .kick_left
    mov byte [shell_dir], 1
    jmp .kicked
.kick_left:
    mov byte [shell_dir], 0FFh
.kicked:
    mov byte [shell_grace], 8
    mov ax, 400
    call add_score
    jmp .shell_move
.shell_damage:
    cmp byte [shell_grace], 0
    jne .shell_move
    cmp word [invuln_ticks], 0
    jne .shell_move
    call hurt_player
.shell_move:
    ; Move horizontally and reverse when the shell meets a solid tile.
    cmp byte [shell_dir], 1
    je .shell_try_right
    cmp byte [shell_dir], 0FFh
    jne .shell_support_check
.shell_try_left:
    mov ax, [shell_x]
    cmp ax, 3
    jb .shell_bounce_right
    sub ax, 3
    mov [shell_candidate_x], ax
    mov bx, ax
    mov ax, [shell_y]
    add ax, 4
    push si
    call get_tile
    call is_solid_tile
    pop si
    jc .shell_bounce_right
    mov ax, [shell_candidate_x]
    mov [shell_x], ax
    jmp .shell_support_check
.shell_bounce_right:
    mov byte [shell_dir], 1
    jmp .shell_support_check
.shell_try_right:
    mov ax, [shell_x]
    add ax, 3
    cmp ax, 946
    ja .shell_bounce_left
    mov [shell_candidate_x], ax
    mov bx, ax
    add bx, 13
    mov ax, [shell_y]
    add ax, 4
    push si
    call get_tile
    call is_solid_tile
    pop si
    jc .shell_bounce_left
    mov ax, [shell_candidate_x]
    mov [shell_x], ax
    jmp .shell_support_check
.shell_bounce_left:
    mov byte [shell_dir], 0FFh
    jmp .shell_support_check
.shell_support_check:
    ; Check below the shell so it drops when its center passes over a pit.
    cmp byte [shell_falling], 1
    je .shell_fall_step
    mov bx, [shell_x]
    add bx, 7
    mov ax, [shell_y]
    add ax, 10
    push si
    call get_tile
    call is_solid_tile
    pop si
    jc .shell_supported
    mov byte [shell_falling], 1
    mov byte [shell_fall_timer], 18
    mov word [shell_fall_vy], 0
.shell_supported:
    cmp byte [shell_falling], 1
    jne .shell_hits
.shell_fall_step:
    add word [shell_fall_vy], 0080h
    cmp word [shell_fall_vy], 0600h
    jbe .shell_fall_velocity_ready
    mov word [shell_fall_vy], 0600h
.shell_fall_velocity_ready:
    mov ax, [shell_fall_vy]
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    sar ax, 1
    add [shell_y], ax
    dec byte [shell_fall_timer]
    jz .shell_fall_expired
    jmp .shell_hits
.shell_fall_expired:
    mov byte [shell_active], 0
    mov byte [shell_falling], 0
    jmp .done
.shell_hits:
    xor si, si
.shell_loop:
    cmp si, 8
    jae .done
    cmp byte [enemy_active+si], 0
    je .shell_next
    mov di, si
    shl di, 1
    mov ax, [enemy_x+di]
    mov bx, [shell_x]
    add bx, 14
    cmp ax, bx
    jae .shell_next
    mov byte [enemy_active+si], 0
    mov ax, 500
    call add_score
.shell_next:
    inc si
    jmp .shell_loop
.done:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
    pop cx
    pop bx
    pop ax
    ret


    ; Module 3: 60 by 12 tile map and level drawing.
; Codes: 0 sky, 1 ground, 2 brick, 3 coin block, 4 mushroom block, 5 used, 6-9 pipes, 10 stair, 11 coin, 12 flag, 13 black end tile, 14 brown end tile.
; initialize_level builds the working map; draw_level paints visible tiles.

initialize_level:
    push ax
    push bx
    push cx
    push di
    mov di, world_map
    mov cx, MAP_SIZE
    xor al, al
    rep stosb
    ; Ground rows, with later cutouts for fall/death gameplay.
    mov bx, 600
    mov cx, 120
.ground:
    mov byte [world_map+bx], 1
    inc bx
    loop .ground
    ; Two-tile pit three tiles ahead of Mario start.
    mov byte [world_map+605], 0
    mov byte [world_map+606], 0
    mov byte [world_map+665], 0
    mov byte [world_map+666], 0
    ; Two-tile pit after the second pipe.
    mov byte [world_map+647], 0
    mov byte [world_map+648], 0
    mov byte [world_map+707], 0
    mov byte [world_map+708], 0
    ; Platforms, blocks, pipes, coins and stairs.
    mov byte [world_map+246], 2
    mov byte [world_map+247], 2
    mov byte [world_map+248], 11
    mov byte [world_map+249], 2
    ; Question blocks and rewards.
    mov byte [world_map+370], 4
    ; The mushroom at row 6 is early in the level; these additions stay jump-reachable.
    mov byte [world_map+374], 3
    mov byte [world_map+376], 0
    mov byte [world_map+378], 3
    ; Brick groups between the pipes and after the second pipe, each with a coin block.
    mov byte [world_map+391], 2
    mov byte [world_map+392], 2
    mov byte [world_map+393], 4
    mov byte [world_map+394], 2
    mov byte [world_map+395], 2
    mov byte [world_map+409], 0
    mov byte [world_map+410], 2
    mov byte [world_map+411], 3
    mov byte [world_map+412], 2
    mov byte [world_map+413], 0
    mov byte [world_map+371], 2
    mov byte [world_map+490], 11
    mov byte [world_map+491], 11
    ; Seven more free coins: two above each pit and three above the raised brick group.
    mov byte [world_map+485], 11
    mov byte [world_map+486], 11
    mov byte [world_map+527], 11
    mov byte [world_map+528], 11
    mov byte [world_map+331], 11
    mov byte [world_map+332], 11
    mov byte [world_map+333], 11
    ; Three-tile pipe at columns 24-25, rows 7-9.
    mov byte [world_map+444], 6
    mov byte [world_map+445], 7
    mov byte [world_map+504], 8
    mov byte [world_map+505], 9
    mov byte [world_map+564], 8
    mov byte [world_map+565], 9
    ; Two-tile pipe at columns 43-44, rows 8-9.
    mov byte [world_map+523], 6
    mov byte [world_map+524], 7
    mov byte [world_map+583], 8
    mov byte [world_map+584], 9
    ; Four ascending stair steps, rising one tile at each column.
    mov byte [world_map+593], 10
    mov byte [world_map+594], 10
    mov byte [world_map+595], 10
    mov byte [world_map+596], 10
    mov byte [world_map+534], 10
    mov byte [world_map+535], 10
    mov byte [world_map+536], 10
    mov byte [world_map+475], 10
    mov byte [world_map+476], 10
    mov byte [world_map+416], 10
    ; Flag top sits at row 2; the base tile below leaves seven visible pole tiles.
    mov byte [world_map+178], 12
    mov byte [world_map+598], 10
    ; Three-tile end column after the flag: brown, brown, black at ground level.
    mov byte [world_map+479], 14
    mov byte [world_map+539], 14
    mov byte [world_map+599], 13
    pop di
    pop cx
    pop bx
    pop ax
    ret

; GetTile: BX=x pixels, AX=y pixels. Returns AL=tile, out-of-range is solid.
get_tile:
    shr bx, 1
    shr bx, 1
    shr bx, 1
    shr bx, 1
    shr ax, 1
    shr ax, 1
    shr ax, 1
    shr ax, 1
    cmp bx, MAP_W
    jae .solid
    cmp ax, MAP_H
    jae .solid
    mov cx, MAP_W
    mul cx
    add ax, bx
    mov si, ax
    mov al, [world_map+si]
    ret
.solid:
    mov al, 1
    ret

; Fill the gameplay viewport with sky and place clouds every 80 world pixels.
draw_sky_and_clouds:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov ax, 0
    mov bx, 0
    mov cx, 320
    mov dx, 200
    mov si, 9
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    ; Continue the dirt to the bottom edge so sky never shows below the floor.
    mov ax, 0
    mov bx, 192
    mov cx, 320
    mov dx, 8
    mov si, 6
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov ax, 8
.bottom_dirt_fleck:
    mov bx, 195
    call draw_ground_fleck
    add ax, 32
    cmp ax, 320
    jb .bottom_dirt_fleck
    ; Keep the two pits open through the bottom eight-pixel dirt strip.
    mov ax, 80
    sub ax, [camera_x]
    mov bx, 192
    mov cx, 32
    mov dx, 8
    mov si, 9
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    mov ax, 752
    sub ax, [camera_x]
    mov bx, 192
    mov cx, 32
    mov dx, 8
    mov si, 9
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    ; Background bushes stay anchored to the world and are covered by foreground tiles.
    mov ax, 120
    sub ax, [camera_x]
    mov bx, 142
    call draw_bush_shape
    mov ax, 560
    sub ax, [camera_x]
    mov bx, 142
    call draw_bush_shape
    mov ax, 816
    sub ax, [camera_x]
    mov bx, 142
    call draw_bush_shape
    mov word [cloud_world_x], 40
    mov byte [cloud_index], 0
.cloud_loop:
    cmp word [cloud_world_x], 960
    jae .clouds_done
    mov ax, [cloud_world_x]
    sub ax, [camera_x]
    cmp ax, 320
    jae .next_cloud
    mov bx, 30
    test byte [cloud_index], 1
    jz .cloud_y_ready
    mov bx, 54
.cloud_y_ready:
    call draw_cloud_shape
.next_cloud:
    add word [cloud_world_x], 160
    inc byte [cloud_index]
    jmp .cloud_loop
.clouds_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw a rounded green bush at AX,BX; ground and characters render in front of it.
draw_bush_shape:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    mov [bush_draw_x], ax
    mov [bush_draw_y], bx
    ; Broad lower foliage.
    mov ax, [bush_draw_x]
    mov bx, [bush_draw_y]
    add bx, 9
    mov cx, 30
    mov dx, 9
    mov si, 2
    call draw_tile_rect
    ; Rounded upper left and right lobes.
    mov ax, [bush_draw_x]
    add ax, 4
    mov bx, [bush_draw_y]
    add bx, 4
    mov cx, 22
    mov dx, 7
    mov si, 2
    call draw_tile_rect
    ; Top lobe.
    mov ax, [bush_draw_x]
    add ax, 10
    mov bx, [bush_draw_y]
    mov cx, 12
    mov dx, 7
    mov si, 2
    call draw_tile_rect
    ; Small bright-green pixel highlights.
    mov ax, [bush_draw_x]
    add ax, 11
    mov bx, [bush_draw_y]
    add bx, 2
    mov cx, 7
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    mov ax, [bush_draw_x]
    add ax, 5
    mov bx, [bush_draw_y]
    add bx, 7
    mov cx, 3
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
; Draw a chunky white cloud at AX,BX.
draw_cloud_shape:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov [cloud_draw_x], ax
    mov [cloud_draw_y], bx
    mov ax, [cloud_draw_x]
    add ax, 3
    mov bx, [cloud_draw_y]
    add bx, 7
    mov cx, 30
    mov dx, 8
    mov si, 15
    call draw_tile_rect
    mov ax, [cloud_draw_x]
    add ax, 6
    mov bx, [cloud_draw_y]
    add bx, 4
    mov cx, 10
    mov dx, 8
    mov si, 15
    call draw_tile_rect
    mov ax, [cloud_draw_x]
    add ax, 13
    mov bx, [cloud_draw_y]
    mov cx, 13
    mov dx, 12
    mov si, 15
    call draw_tile_rect
    mov ax, [cloud_draw_x]
    add ax, 23
    mov bx, [cloud_draw_y]
    add bx, 5
    mov cx, 10
    mov dx, 8
    mov si, 15
    call draw_tile_rect
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

cloud_world_x dw 0
cloud_draw_x  dw 0
cloud_draw_y  dw 0
cloud_index   db 0
bush_draw_x  dw 0
bush_draw_y  dw 0

draw_level:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    mov si, [camera_x]
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    mov di, si
    xor bp, bp
.row:
    xor cx, cx
.col:
    mov ax, bp
    mov bx, MAP_W
    mul bx
    add ax, di
    add ax, cx
    cmp ax, MAP_SIZE
    jb .tile_index_valid
    jmp .next_col
.tile_index_valid:
    mov bx, ax
    mov al, [world_map+bx]
    mov [tile_draw_type], al
    or al, al
    jnz .tile_nonzero
    jmp .next_col
.tile_nonzero:
    mov si, 7
    cmp al, 1
    jne .tile_color
    mov si, 6
.tile_color:
    mov bx, cx
    shl bx, 1
    shl bx, 1
    shl bx, 1
    shl bx, 1
    mov dx, [camera_x]
    and dx, 15
    sub bx, dx
    mov ax, bp
    shl ax, 1
    shl ax, 1
    shl ax, 1
    shl ax, 1
    mov [tile_draw_x], bx
    mov [tile_draw_y], ax
    mov ax, di
    add ax, cx
    mov [tile_world_col], ax
    mov [tile_world_row], bp
    mov ax, [tile_draw_y]
    mov bx, [tile_draw_x]
    cmp byte [tile_draw_type], 11
    jne .check_flag_tile
    call draw_coin_tile
    jmp .next_col
.check_flag_tile:
    cmp byte [tile_draw_type], 12
    jne .check_pipe_tile
    call draw_flagpole
    jmp .next_col
.check_pipe_tile:
    cmp byte [tile_draw_type], 2
    jb .draw_regular_tile
    cmp byte [tile_draw_type], 5
    ja .check_pipe_types
    call draw_block_tile
    jmp .next_col
.check_pipe_types:
    cmp byte [tile_draw_type], 6
    jb .draw_regular_tile
    cmp byte [tile_draw_type], 9
    ja .check_stairs
    call draw_pipe_tile
    jmp .next_col
.check_stairs:
    cmp byte [tile_draw_type], 10
    jne .check_end_column_tiles
    call draw_stair_tile
    jmp .next_col
.check_end_column_tiles:
    cmp byte [tile_draw_type], 13
    jb .draw_regular_tile
    cmp byte [tile_draw_type], 14
    ja .draw_regular_tile
    call draw_end_column_tile
    jmp .next_col
.draw_regular_tile:
    push si
    push word 16
    push word 16
    push ax
    push bx
    call draw_rect
    cmp byte [tile_draw_type], 1
    jne .next_col
    call draw_ground_details
.next_col:
    inc cx
    cmp cx, 22
    jb .col
    inc bp
    cmp bp, 12
    jb .row
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Ground tile details: green surface on the top ground row and dirt flecks.
draw_ground_details:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    cmp word [tile_world_row], 10
    jne .flecks
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 3
    push word 2
    push dx
    push cx
    push bx
    push ax
    call draw_rect
.flecks:
    test word [tile_world_col], 1
    jnz .alternate_flecks
    mov ax, [tile_draw_x]
    add ax, 3
    mov bx, [tile_draw_y]
    add bx, 6
    call draw_ground_fleck
    mov ax, [tile_draw_x]
    add ax, 10
    mov bx, [tile_draw_y]
    add bx, 11
    call draw_ground_fleck
    jmp .ground_details_done
.alternate_flecks:
    mov ax, [tile_draw_x]
    add ax, 7
    mov bx, [tile_draw_y]
    add bx, 9
    call draw_ground_fleck
    mov ax, [tile_draw_x]
    add ax, 12
    mov bx, [tile_draw_y]
    add bx, 4
    call draw_ground_fleck
.ground_details_done:
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw a 2 by 2 dark dirt pixel at AX,BX.
draw_ground_fleck:
    mov cx, 2
    mov dx, 2
    push word 4
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    ret

; Draw a coin pickup centered in its map tile.
draw_coin_tile:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    mov byte [entity_sprite_mirror], 0
    mov ax, [tile_draw_x]
    add ax, 4
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 8
    mov dx, 12
    mov si, coin_bitmap
    call draw_entity_bitmap
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret


; Draw an empty brown block or an active question block.
draw_block_tile:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    cmp byte [tile_draw_type], 2
    je .brick_block
    jmp .other_block
.brick_block:
    ; Brick base with dark border.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 16
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 1
    mov bx, [tile_draw_y]
    add bx, 1
    mov cx, 14
    mov dx, 14
    mov si, 6
    call draw_tile_rect
    ; Horizontal mortar seam.
    mov ax, [tile_draw_x]
    add ax, 1
    mov bx, [tile_draw_y]
    add bx, 7
    mov cx, 14
    mov dx, 2
    mov si, 4
    call draw_tile_rect
    ; Staggered vertical seams on alternating rows.
    mov ax, [tile_draw_x]
    add ax, 7
    mov bx, [tile_draw_y]
    add bx, 1
    mov cx, 2
    mov dx, 6
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 4
    mov bx, [tile_draw_y]
    add bx, 9
    mov cx, 2
    mov dx, 6
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 10
    mov bx, [tile_draw_y]
    add bx, 9
    mov cx, 2
    mov dx, 6
    mov si, 4
    call draw_tile_rect
    jmp .block_done
.other_block:
    ; Dark brown frame.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 16
    mov si, 4
    call draw_tile_rect
    ; Brown empty blocks and golden active blocks.
    mov ax, [tile_draw_x]
    add ax, 2
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 12
    mov dx, 12
    mov si, 6
    cmp byte [tile_draw_type], 3
    je .question_fill
    cmp byte [tile_draw_type], 4
    jne .block_fill
.question_fill:
    mov si, 14
.block_fill:
    call draw_tile_rect
    ; Small dark corner rivets.
    mov ax, [tile_draw_x]
    add ax, 3
    mov bx, [tile_draw_y]
    add bx, 3
    mov cx, 2
    mov dx, 2
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 11
    mov bx, [tile_draw_y]
    add bx, 3
    mov cx, 2
    mov dx, 2
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 3
    mov bx, [tile_draw_y]
    add bx, 11
    mov cx, 2
    mov dx, 2
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 11
    mov bx, [tile_draw_y]
    add bx, 11
    mov cx, 2
    mov dx, 2
    mov si, 4
    call draw_tile_rect
    cmp byte [tile_draw_type], 3
    je .draw_question
    cmp byte [tile_draw_type], 4
    jne .block_done
.draw_question:
    mov byte [entity_sprite_mirror], 0
    mov ax, [tile_draw_x]
    add ax, 4
    mov bx, [tile_draw_y]
    add bx, 4
    mov cx, 8
    mov dx, 8
    mov si, question_bitmap
    call draw_entity_bitmap
.block_done:
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

question_bitmap:
    db 0,15,15,15,15,15,0,0
    db 15,15,0,0,0,15,15,0
    db 0,0,0,0,15,15,0,0
    db 0,0,0,15,15,0,0,0
    db 0,0,15,15,0,0,0,0
    db 0,0,15,0,0,0,0,0
    db 0,0,15,0,0,0,0,0
    db 0,0,0,0,0,0,0,0

; Draw the final vertical stack: black (13) or brown (14), each with a contrasting edge.
draw_end_column_tile:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 16
    mov si, 6
    cmp byte [tile_draw_type], 13
    je .fill_outer
    mov si, 0
.fill_outer:
    call draw_tile_rect
    mov ax, [tile_draw_x]
    inc ax
    mov bx, [tile_draw_y]
    inc bx
    mov cx, 14
    mov dx, 14
    mov si, 0
    cmp byte [tile_draw_type], 13
    je .fill_inner
    mov si, 6
.fill_inner:
    call draw_tile_rect
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
; Draw a tan staircase block with a dark frame and light upper edge.
draw_stair_tile:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 16
    mov si, 4
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 2
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 12
    mov dx, 12
    mov si, 6
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 2
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 12
    mov dx, 1
    mov si, 14
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 13
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 1
    mov dx, 12
    mov si, 14
    call draw_tile_rect
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret


; Draw the four connected pipe tiles (6-9).
draw_pipe_tile:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    ; Solid green pipe surface.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 16
    mov dx, 16
    mov si, 10
    call draw_tile_rect
    cmp byte [tile_draw_type], 6
    jne .not_left_cap
    jmp .pipe_top_left
.not_left_cap:
    cmp byte [tile_draw_type], 7
    jne .not_right_cap
    jmp .pipe_top_right
.not_right_cap:
    cmp byte [tile_draw_type], 8
    jne .pipe_body_right
    jmp .pipe_body_left
.pipe_body_right:
    ; Outer right edge of the shaft.
    mov ax, [tile_draw_x]
    add ax, 14
    mov bx, [tile_draw_y]
    mov cx, 2
    mov dx, 16
    mov si, 0
    call draw_tile_rect
    jmp .pipe_done
.pipe_body_left:
    ; Outer left edge of the shaft.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 2
    mov dx, 16
    mov si, 0
    call draw_tile_rect
    jmp .pipe_done
.pipe_top_left:
    ; Black frame around the overhanging left half of the cap.
    mov ax, [tile_draw_x]
    sub ax, 2
    mov bx, [tile_draw_y]
    mov cx, 18
    mov dx, 6
    mov si, 0
    call draw_tile_rect
    mov ax, [tile_draw_x]
    dec ax
    mov bx, [tile_draw_y]
    inc bx
    mov cx, 17
    mov dx, 4
    mov si, 10
    call draw_tile_rect
    ; Continuous green interior with only the outer left edge.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    add bx, 6
    mov cx, 2
    mov dx, 10
    mov si, 0
    call draw_tile_rect
    jmp .pipe_done
.pipe_top_right:
    ; Black frame around the overhanging right half of the cap.
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    mov cx, 18
    mov dx, 6
    mov si, 0
    call draw_tile_rect
    mov ax, [tile_draw_x]
    mov bx, [tile_draw_y]
    inc bx
    mov cx, 17
    mov dx, 4
    mov si, 10
    call draw_tile_rect
    ; Outer edge of the cap.
    mov ax, [tile_draw_x]
    add ax, 16
    mov bx, [tile_draw_y]
    mov cx, 2
    mov dx, 6
    mov si, 0
    call draw_tile_rect
    ; Outer edge of the shaft, set in from the wider cap.
    mov ax, [tile_draw_x]
    add ax, 14
    mov bx, [tile_draw_y]
    add bx, 6
    mov cx, 2
    mov dx, 10
    mov si, 0
    call draw_tile_rect
.pipe_done:
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret


; Draw a flag pennant and pole at the finishing tile.
draw_flagpole:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    ; Green triangular flag, extending left from the pole.
    mov ax, [tile_draw_x]
    add ax, 8
    mov bx, [tile_draw_y]
    add bx, 2
    mov cx, 5
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 5
    mov bx, [tile_draw_y]
    add bx, 4
    mov cx, 8
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 2
    mov bx, [tile_draw_y]
    add bx, 6
    mov cx, 11
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 5
    mov bx, [tile_draw_y]
    add bx, 8
    mov cx, 8
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 8
    mov bx, [tile_draw_y]
    add bx, 10
    mov cx, 5
    mov dx, 2
    mov si, 10
    call draw_tile_rect
    ; White center in the pennant.
    mov ax, [tile_draw_x]
    add ax, 8
    mov bx, [tile_draw_y]
    add bx, 4
    mov cx, 3
    mov dx, 2
    mov si, 15
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 5
    mov bx, [tile_draw_y]
    add bx, 6
    mov cx, 6
    mov dx, 2
    mov si, 15
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 8
    mov bx, [tile_draw_y]
    add bx, 8
    mov cx, 3
    mov dx, 2
    mov si, 15
    call draw_tile_rect
    ; Finial and tall green pole down to the grass.
    mov ax, [tile_draw_x]
    add ax, 11
    mov bx, [tile_draw_y]
    sub bx, 3
    mov cx, 5
    mov dx, 4
    mov si, 10
    call draw_tile_rect
    mov ax, [tile_draw_x]
    add ax, 12
    mov bx, [tile_draw_y]
    mov cx, 3
    mov dx, 128
    mov si, 2
    call draw_tile_rect
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw a rectangle using AX=x, BX=y, CX=width, DX=height, SI=color.
draw_tile_rect:
    push si
    push dx
    push cx
    push bx
    push ax
    call draw_rect
    ret

tile_draw_x   dw 0
tile_draw_y   dw 0
tile_world_col dw 0
tile_world_row dw 0
tile_draw_type db 0

; Gold coin pickup sprite.
coin_bitmap:
    db 0,0,6,6,6,0,0,0
    db 0,6,14,14,14,6,0,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 6,14,14,15,14,14,6,0
    db 0,6,14,14,14,6,0,0
    db 0,0,6,6,6,0,0,0



    ; Module 5: Allocate a 64 KB off-screen segment and copy one frame to VGA.
; reserve_frame_memory preserves registers and reports carry on DOS allocation error.
; present_frame uses REP MOVSW and preserves caller registers.

reserve_frame_memory:
    push ax
    push bx
    push es
    mov ax, cs
    mov es, ax
    mov bx, program_end
    add bx, 271
    mov cl, 4
    shr bx, cl
    mov ah, 4Ah
    int 21h
    jc .error
    mov bx, 1000h
    mov ah, 48h
    int 21h
    jc .error
    mov [frame_seg], ax
    clc
    jmp .done
.error:
    stc
.done:
    pop es
    pop bx
    pop ax
    ret

clear_frame:
    push ax
    push cx
    push di
    push es
    mov ax, [frame_seg]
    mov es, ax
    xor di, di
    xor ax, ax
    mov cx, 32000
    rep stosw
    pop es
    pop di
    pop cx
    pop ax
    ret

present_frame:
    push ax
    push cx
    push ds
    push es
    push si
    push di
    mov ax, [frame_seg]
    mov ds, ax
    mov ax, 0A000h
    mov es, ax
    xor si, si
    xor di, di
    mov cx, 32000
    rep movsw
    push cs
    pop ds
    pop di
    pop si
    pop es
    pop ds
    pop cx
    pop ax
    ret



    ; Module 6: Monotonic horizontal camera. World width=960, maximum camera=640.
; update_camera preserves registers and clamps Mario to the screen's left wall.

update_camera:
    push ax
    push bx
    mov ax, [mario_x]
    sub ax, [camera_x]
    cmp ax, 160
    jbe .left_wall
    mov bx, [mario_x]
    sub bx, 160
    cmp bx, 640
    jbe .clamp
    mov bx, 640
.clamp:
    cmp bx, [camera_x]
    jbe .left_wall
    mov [camera_x], bx
.left_wall:
    mov ax, [mario_x]
    cmp ax, [camera_x]
    jae .done
    mov ax, [camera_x]
    mov [mario_x], ax
    mov word [mario_vx], 0
.done:
    pop bx
    pop ax
    ret



    ; Module 7: IRQ1 scan-code handler. Tracks arrows, WASD, Shift, Space, P, Enter and Esc.
; It consumes E0 prefixes, stores make/break state, acknowledges the PIC and IRETs.

install_interrupts:
    push ax
    push dx
    push ds
    mov ax, 3508h
    int 21h
    mov [old08_off], bx
    mov [old08_seg], es
    mov ax, 3509h
    int 21h
    mov [old09_off], bx
    mov [old09_seg], es
    push cs
    pop ds
    mov dx, timer_irq
    mov ax, 2508h
    int 21h
    mov dx, keyboard_irq
    mov ax, 2509h
    int 21h
    pop ds
    pop dx
    pop ax
    clc
    ret

keyboard_irq:
    push ax
    push bx
    push ds
    push cs
    pop ds
    in al, 60h
    cmp al, 0E0h
    jne .scan
    mov byte [key_e0], 1
    jmp .ack
.scan:
    mov byte [key_e0], 0
    xor bh, bh
    mov bl, al
    and bx, 007Fh
    cmp bx, 128
    jae .ack
    test al, 80h
    jnz .release
    cmp byte [key_state+bx], 0
    jne .ack
    mov byte [key_pressed+bx], 1
    mov byte [key_state+bx], 1
    jmp .ack
.release:
    mov byte [key_state+bx], 0
.ack:
    mov al, 20h
    out 20h, al
    pop ds
    pop bx
    pop ax
    iret



    ; Module 8: IRQ0 increments the frame counter and chains the BIOS timer.
; wait_for_tick blocks on timer ticks, never on a fixed delay loop.

timer_irq:
    push ax
    push ds
    push cs
    pop ds
    inc word [tick_count]
    pop ds
    pop ax
    pushf
    call far [cs:old08_off]
    iret

wait_for_tick:
    mov ax, [tick_count]
.wait:
    cmp ax, [tick_count]
    je .wait
    mov ax, [tick_count]
    mov [seen_tick], ax
    ret

update_clock:
    push ax
    cmp byte [game_state], STATE_PLAY
    jne .done
    inc word [seconds_ticks]
    cmp word [seconds_ticks], 18
    jb .done
    mov word [seconds_ticks], 0
    cmp word [game_time], 0
    je .done
    dec word [game_time]
    cmp word [game_time], 0
    jne .done
    cmp byte [game_state], STATE_PLAY
    jne .done
    call begin_death
.done:
    pop ax
    ret
