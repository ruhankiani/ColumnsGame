######################## Bitmap Display Configuration ########################
# - Unit width in pixels:       8
# - Unit height in pixels:      8
# - Display width in pixels:    256
# - Display height in pixels:   256
# - Base Address for Display:   0x10008000 ($gp)
##############################################################################

    .data
##############################################################################
# Immutable Data
##############################################################################
# The address of the bitmap display. Don't forget to connect it!
displayAddress: 
    .word 0x10008000
# The address of the keyboard. Don't forget to connect it!
ADDR_KBRD:
    .word 0xffff0000

# colors
white: .word 0xffffff
gray: .word 0xA9A9A9   

colors_array:
    .word 0xff0000   # red
    .word 0xffa500   # orange
    .word 0xffff00   # yellow
    .word 0x00ff00   # green
    .word 0x0000ff   # blue
    .word 0xff00ff   # purple

# play map
play_map_start_x: .word 3
play_map_start_y: .word 4
play_map_length: .word 6
play_map_height: .word 13

# current player block
start_x: .word 6  
start_y: .word 4
current_pos: .word 0x10008000

# one word per cell in the play map: 6 * 13 = 78 cells -> 78 * 4 = 312 bytes
match_flags:
    .space 312
    
fall_counter: .word 0
fall_speed: .word 500000
easy_speed:     .word 300000
medium_speed:   .word 150000
hard_speed:     .word 80000    # adjust to set falling speed

input_lockout: .word 0       # Counter for input lockout period
lockout_duration: .word 1000000  # How many frames to ignore input (adjust as needed)


# Music data - CLASSIC ARCADE
music_counter: .word 0
music_delay: .word 45000       # Bouncy tempo
music_index: .word 0

# Track 1: Lead Melody
track1_notes: .byte 64, 69, 72, 76, 72, 69, 74, 79, 64, 69, 72, 76, 81, 79, 76, 72
track1_instrument: .word 80    # Lead 1 (square) - pure chiptune
track1_volume: .word 100
track1_duration: .word 280     # Bouncy notes

# Track 2: Harmony
track2_notes: .byte 52, 57, 60, 64, 60, 57, 62, 67, 52, 57, 60, 64, 69, 67, 64, 60
track2_instrument: .word 80    # Lead 1 (square) - harmony
track2_volume: .word 75
track2_duration: .word 260     # Slightly shorter

# Track 3: Bass
track3_notes: .byte 40, 0, 45, 0, 48, 0, 45, 0, 40, 0, 45, 0, 48, 0, 45, 40
track3_instrument: .word 80    # Lead 1 (square) - bass
track3_volume: .word 80
track3_duration: .word 300     # Bass punch

# Track 4: Drums
track4_notes: .byte 36, 42, 42, 42, 38, 42, 42, 42, 36, 42, 42, 42, 38, 42, 42, 49
track4_instrument: .word 115   # Woodblock
track4_volume: .word 70
track4_duration: .word 200     # Quick taps

music_length: .word 16


score: .word 0
score_multiplier: .word 1
digit_buffer: .space 10 



##############################################################################
# Mutable Data
##############################################################################

##############################################################################
# Code
##############################################################################
	.text
	.globl main

    # Run the game.
    

menu: 
 jal flush_keyboard
 jal draw_menu
 
    # 1a. Check if key has been pressed
    lw $a0, ADDR_KBRD               # $t0 = base address for keyboard
    lw $t0, 0($a0)                  # Load first word from keyboard
    bne $t0, 1, menu_keyboard_skip      # If first word is not 1, key is not pressed
    
    # 1b. Check which key has been pressed  
    jal handle_menu_keyboard_input
    jal clear_screen
    j main
    
    menu_keyboard_skip:
    j menu
main:
    # Initialize the game
   
    jal make_play_map
    jal draw_score
    
    match_destroy_drop_loop:
        jal check_board_for_matches
        
        # check no matches in match_flag
        la $t0, match_flags # load base address
        lb $t1, 0($t0) # load first element (byte)
        beq $t1, $zero, end_match_destroy_drop_loop
        
    destory_and_drop:
        jal clear_blocks_in_match_flags
        jal apply_gravity
        
        jal draw_score
        
        j match_destroy_drop_loop
    end_match_destroy_drop_loop:
    
    jal check_game_end_condition
    
    jal generate_playing_block
        
    li $v0, 11
    li $a0, 10
    syscall
game_loop:

    jal play_music
    
    # 1a. Check if key has been pressed
    lw $a0, ADDR_KBRD               # $t0 = base address for keyboard
    lw $t0, 0($a0)                  # Load first word from keyboard
    bne $t0, 1, keyboard_skip      # If first word is not 1, key is not pressed
    
    # 1b. Check which key has been pressed
    
    jal handle_keyboard_input
    keyboard_skip:
    
    # 2a. Check for collisions
    jal check_bottom_collision # returns v0 = 0 of false, if true v0 = 1
    bne $v0, $zero, main
    
   # 3. FALL TIMER (instead of delay loop)
    lw $t1, fall_counter
    addi $t1, $t1, 1
    sw $t1, fall_counter

    lw $t2, fall_speed
    blt $t1, $t2, skip_fall   # haven't reached the delay limit yet

        # Perform the fall
        sw $zero, fall_counter
        jal move_one_down

skip_fall:
    j game_loop
    
game_end:
    jal clear_screen
    jal draw_score
    jal draw_game_end_text
    
    
    # Set input lockout when entering game end screen
    lw $t0, lockout_duration
    sw $t0, input_lockout 
    
    game_end_screen_loop:
        # Decrement lockout counter if active
        jal flush_keyboard
        lw $t0, input_lockout
        beq $t0, $zero, game_end_check_input  # If lockout expired, check input
        addi $t0, $t0, -1
        sw $t0, input_lockout
        j game_end_screen_loop            # Skip input this frame
        
    game_end_check_input:
        lw $a0, ADDR_KBRD               
        lw $t0, 0($a0)                  
        bne $t0, 1, game_end_check_input
        lw $t0, 4($a0)
        beq $t0, 0x71, Exit
        bne $t0, 0x72, game_end_check_input
    
    jal clear_screen
    jal flush_keyboard
    
    sw $zero, score
    j menu


draw_horizontal_line:
    #a0 stores memory location of first pixel
    #a1 stores length of this line 
    #a2 stores the color of pixel in this line
    #t0 stores index of current pixel being draw, accumulator
    
    add $t0, $zero, $zero
    draw_horizontal_line_loop:
        beq $t0, $a1, end_draw_horizontal_line
        sw $a2 0($a0)
        addi $a0, $a0, 4
        addi $t0, $t0, 1
        j draw_horizontal_line_loop
    end_draw_horizontal_line:
    
    jr $ra # end fucntion, jump back 

draw_vertical_line:
    #a0 stores memory location of first pixel
    #a1 stores height downwards of this line 
    #a2 stores the color of pixel in this line
    #t0 stores index of current pixel being draw, accumulator
    
    add $t0, $zero, $zero
    draw_vertical_line_loop:
        beq $t0, $a1, end_draw_vertical_line
        sw $a2 0($a0)
        addi $a0, $a0, 128
        addi $t0, $t0, 1
        j draw_vertical_line_loop
    end_draw_vertical_line:
    
    jr $ra # end fucntion, jump back 

go_to_coordinate:
    # a0 stores the x position in pixels
    # a1 stores the y position in pixels
    # v0 stores the address of the current position
    
    lw $v0, displayAddress
    sll $a0, $a0, 2 # multiply by 4
    sll $a1, $a1, 7 # multiply by 128
    add $v0, $v0, $a0 # move right by pixels
    add $v0, $v0, $a1 # move down by pixels
    
    jr $ra # jump back to where fucntion called

make_play_map:
    # create a 8 x 15 gray box that will be the boundary for playing map
    # t0 stores the address of the initial position
    # t1 stores the length of the play map
    # t2 stores the height of the play map
    # WRITE THE REGISTERS USED 
    
    # store return address
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    
    # load the height and length
    lw $t1, play_map_length
    lw $t2, play_map_height
    
    # go to start position of boundary
    li $a0, 3 # starting x position per unit
    addi $a0, $a0, -1
    li $a1, 4 # starting y position per unit
    addi $a1, $a1, -1
    jal go_to_coordinate
    
    # create an 7 pixel, gray horizontal line
    add $a0, $zero, $v0 # location of first pixel to be drawn
    addi $a1, $t1, 1 # length(6) + 1 
    lw $a2, gray 
    jal draw_horizontal_line
    
    # create an 14 pixel, gray vertical line
    addi $a1, $t2, 1 # height(13) + 1
    jal draw_vertical_line
    
    # go to start position
    addi $a0, $zero, 2 # starting x position in pixels
    addi $a1, $zero, 3 # starting y position in pixels
    jal go_to_coordinate
    
    # create an 14 pixel, gray vertical line
    add $a0, $zero, $v0 # location of first pixel to be drawn
    addi $a1, $t2, 1 # height(13) + 1
    jal draw_vertical_line
    
    # create an 8 pixel, gray horizontal line
    addi $a1, $t1, 2 # length(6) + 2
    jal draw_horizontal_line
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    
    jr $ra # end fucntion, jump back 

generate_playing_block:
    # Generate 3 stacked blocks starting from (start_x, start_y) with random color
    # a0 stores x starting position for input to helper (we get this from memory)
    # a1 stores y starting position for input to helper (we get this from memory)
    # t0 used by helper function
    # t1 stores address of current block we are working with
    # v0 return of helper functions
    
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    
    # go to starting position for top block
    lw $a0, start_x # stores the x position in pixels
    lw $a1, start_y # stores the y position in pixels
    jal go_to_coordinate  # v0 = address of top block
    add $t1, $zero, $v0 # store address of top block in t1 (chose t1 as t0 is used by get_random_color)
    
    #get a random_color and put in top block 
    jal  get_random_color # v0 = random color
    sw $v0, 0($t1) # draw pixel
    
    # go to position for second block and color
    addi $t1, $t1, 128
    jal  get_random_color # v0 = random color
    sw $v0, 0($t1) # draw pixel
    
    # go to position for third block and color
    addi $t1, $t1, 128
    jal  get_random_color # v0 = random color
    sw $v0, 0($t1) # draw pixel
    
    # store the address of the bottom block in current_pos
    sw $t1, current_pos    
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    
    jr $ra # end fucntion, jump back 

get_random_color:
    # v0 will store the color value at the end
    # a0 wil store the random index and offset
    # a1 wil store the max range
    # t0 will store the address of colors_array
    
    # Generate random integer from 0 to 12
    li $v0, 42 # syscall: random int in [0, a1-1]
    li $a0, 0 # start range
    li $a1, 12 # max = 12 => values 0..12
    syscall # result in $a0
    
    lw $v0, white 
    beq $a0, $zero, end_get_random_color
    
    # Generate random integer from 0 to 5
    li $v0, 42 # syscall: random int in [0, a1-1]
    li $a0, 0 # start range
    li $a1, 6 # max = 6 => values 0..5
    syscall # result in $a0

    # get the color at the random index from array in memory
    la $t0, colors_array # address of colors_array
    sll $a0, $a0, 2 # index * 4 (byte offset)
    add $t0, $t0, $a0 # t0 = &colors_array[index]
    lw $v0, 0($t0) # v0 = color
    
    end_get_random_color:
    jr $ra # end fucntion, jump back 
    
move_one_down:
    # t0 stores the address of third block
    # t1 stoers the address of second block
    # t2 stores the address of first block
    # t3 temporarily stores the current color we are moving

    lw $t0, current_pos # third block address
    addi $t1, $t0, -128 # second block address
    addi $t2, $t1, -128 # first block address
    
    # move third block color one down
    lw $t3, 0($t0) # load the color of third block
    addi $t0, $t0, 128
    sw $t3, 0($t0) # draw it one unit below (128 pixels)
    sw $t0, current_pos # update value of current_pos
    
    # move second block color down
    lw $t3, 0($t1) # load the color of second block
    sw $t3, 128($t1) # draw it one unit below (128 pixels)
    
    # move first block down
    lw $t3, 0($t2) # load the color of second block
    sw $t3, 128($t2) # draw it one unit below (128 pixels)
    
    # make original first block color black
    sw $zero, 0($t2) # draw it at previous first block
    
    jr $ra # end fucntion, jump back 
    
move_one_left:
    # t0 stores the address of third block
    # t1 stoers the address of second block
    # t2 stores the address of first block
    # t3 temporarily stores the current color we are moving
    
    lw $t0, current_pos # third block address
    addi $t1, $t0, -128 # second block address
    addi $t2, $t1, -128 # first block address
    
    #check collision to left
    lw $t3, -4($t0) # load the color of left block
    bne $t3, $zero, end_move_one_left # if the left block is colored skip this
    
    # move third block color one left
    lw $t3, 0($t0) # load the color of third block
    sw $zero, 0($t0) # draw the original block black
    addi $t0, $t0, -4
    sw $t3, 0($t0) # draw it one unit left (-4 pixels)
    sw $t0, current_pos # update value of current_pos
    
    # move second block color one left
    lw $t3, 0($t1) # load the color of second block
    sw $zero, 0($t1) # draw the original block black
    sw $t3, -4($t1) # draw it one unit left (-4 pixels)
    
    # move first block color one left
    lw $t3, 0($t2) # load the color of second block
    sw $zero, 0($t2) # draw the original block black
    sw $t3, -4($t2) # draw it one unit left (-4 pixels)
    
    end_move_one_left:
    jr $ra # end fucntion, jump back 

move_one_right:
    # t0 stores the address of third block
    # t1 stoers the address of second block
    # t2 stores the address of first block
    # t3 temporarily stores the current color we are moving
    
    lw $t0, current_pos # third block address
    addi $t1, $t0, -128 # second block address
    addi $t2, $t1, -128 # first block address
    
    #check collision to right
    lw $t3, 4($t0) # load the color of right block
    bne $t3, $zero, end_move_one_right # if the right block is colored skip this
    
    # move third block color one right
    lw $t3, 0($t0) # load the color of third block
    sw $zero, 0($t0) # draw the original block black
    addi $t0, $t0, 4 # move register to pixel to right
    sw $t3, 0($t0) # draw it one unit right (4 pixels)
    sw $t0, current_pos # update value of current_pos
    
    # move second block color one right
    lw $t3, 0($t1) # load the color of second block
    sw $zero, 0($t1) # draw the original block black
    sw $t3, 4($t1) # draw it one unit right (4 pixels)
    
    # move first block color one right
    lw $t3, 0($t2) # load the color of second block
    sw $zero, 0($t2) # draw the original block black
    sw $t3, 4($t2) # draw it one unit right (4 pixels)
    
    end_move_one_right:
    jr $ra # end fucntion, jump back 

rotate_colors:
    # t0 stores the address of third block
    # t1 stoers the address of second block
    # t2 stores the address of first block
    # t3 temporarily stores the color of block 
    # t4 temporarily stores the color of block
    
    lw $t0, current_pos # third block address
    addi $t1, $t0, -128 # second block address
    addi $t2, $t1, -128 # first block address
    
    # switch first with third 
    lw $t3, 0($t2) # load the color of first block
    lw $t4, 0($t0) # load color of the third block
    sw $t4, 0($t2) # color first block with color of third t4
    
    # switch second with first
    lw $t4, 0($t1) # load the color of second block
    sw $t3, 0($t1) # color second block with color of first t3
    
    # switch third with second
    sw $t4, 0($t0) # color third block with color of second t4
    
    jr $ra
    
handle_keyboard_input:
    # a0 stores address of keyboard
    
    lw $t0, 4($a0) # Load second word from keyboard
    
    beq $t0, 0x71, Exit # Check if the key q was pressed
    beq $t0, 0x61, move_one_left  # Check if the key a was pressed
    beq $t0, 0x73, move_one_down # Check if the key s was pressed
    beq $t0, 0x64, move_one_right # Check if the key d was pressed
    beq $t0, 0x77, rotate_colors # Check if the key w was pressed
    
    jr $ra
  
check_bottom_collision:
    # t0 stores the address of third block
    # v0 returns 1 if collision and 0 if not
    
    li $v0, 0
    lw $t0, current_pos # third block address
    lw $t3, 128($t0) # load the color of the block below
    beq $t3, $zero, end_check_bottom_collision # if the block below is empty skip
    li $v0, 1
    
    end_check_bottom_collision:
    jr $ra


check_board_for_matches:
    # a0 initially input for go_to_coordinate then used as current position on grid
    # a1 initially input for go_to_coordinate
    # t6 lenght of the play field
    # t7 lenght of the play field
    # t8 colummn loop accumulator
    # t9 row loop accumulator
    
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe


    lw $a0, play_map_start_x # 3
    lw $a1, play_map_start_y # 4
    jal go_to_coordinate # v0 is at address of the first block in play map
    add $a0, $v0, $zero #t0 is current block pointer
    
    lw $t6, play_map_length # 6 
    lw $t7, play_map_height # 13

    li $t8, 0 # column loop accumulator 
    column_loop:
        bge $t8, $t7, end_column_loop # if it is equal to lenght of play map go to loop end
        li $t9, 0 # row loop accumulator
        
        row_loop:
            bge $t9, $t6, end_row_loop # if it is equal to lenght of play map go to loop end
            lw $t4, 0($a0) # load color at pixel
            beq $t4, $zero, row_loop_skip_empty # skip if black
 
            jal  check_block_match # check if this block has any matches
            
            row_loop_skip_empty:
            add $a0, $a0, 4 # go on to next pixel
            addi $t9, $t9, 1
            j row_loop
            end_row_loop:   
            
    
        addi $a0, $a0, -24 # subtract offset (lenght of map * 4)
        addi $a0, $a0, 128 # go on to next row
        addi $t8, $t8, 1
        j column_loop
        end_column_loop: 
        
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra


check_block_match:
    # a0 be an input block address
    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $a0, 0($sp) # push a0 on to stack to keep it safe
    
    # call horizontal match check
    jal  check_block_match_horizontal
    
    lw $a0, 0($sp)
    # call vertical match check
    jal  check_block_match_vertical
    
    lw $a0, 0($sp)
    # call / diagonal 
    jal check_block_match_diagonal_bl_tr
    
    lw $a0, 0($sp)
    # call / diagonal 
    jal check_block_match_diagonal_tl_br

    check_block_match_done:
    lw $a0, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    
    jr $ra

check_block_match_horizontal:    
    # a0 be an input block address
    # t3 be number of right matches
    # t2 be number of left matches
    # v1 is number of matches in line
    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $a0, 0($sp) # save original a0
    
    #check number of mathces to right
    jal check_block_match_right # a0 has been moved
    add $t3, $zero, $v0 # move v0 to t1

    lw $a0, 0($sp) # restore original a0
    
    #check number of mathces to left
    jal check_block_match_left 
    # a0 is at left most match
    add $t2, $zero, $v0 # move v0 to t2
    
    
    # v1 = left + right + 1
    addu $v1, $t3, $t2
    addiu $v1, $v1, 1
    
    # check if we have 3 or more matches, if not then go to end
    ble $v1, 2, end_check_block_match_horizontal
    
    lw $t4, 0($a0)
    beq $t4, 0xffffff, flag_all_blocks_in_play_area
    
    move $t3, $v1 # t3 as loop counter
    insert_horizontal_matches_loop:
        beq  $t3, $zero, end_check_block_match_horizontal # check if we have loop over all matches
        jal  insert_match_flag # insert the memory address of a0 to memory
        addiu $a0, $a0, 4 # move to next block to the right (4 bytes per block)
        addiu $t3, $t3, -1 # decrement remaining count
        j insert_horizontal_matches_loop
        
    end_check_block_match_horizontal:
    
    lw $a0, 0($sp) # pops off a0 from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra

check_block_match_vertical:    
    # a0 = input block address
    # t3 = number of matches below
    # t2 = number of matches above
    # v1 = number of matches in vertical line (including starting block)
    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $a0, 0($sp) # save original a0
    
    # check number of matches BELOW
    jal  check_block_match_below # this moves a0 downward as it scans
    add  $t3, $zero, $v0 # t3 = matches below

    lw $a0, 0($sp) #restore original a0

    # check number of matches ABOVE
    jal  check_block_match_above # AFTER this, a0 is at TOPMOST match
    add  $t2, $zero, $v0 # t2 = matches above
    
    # v1 = above + below + 1 (the original center)
    addu $v1, $t3, $t2
    addiu $v1, $v1, 1
    
    # if fewer than 3 matches, skip inserting
    ble  $v1, 2, end_check_block_match_vertical
    
    lw $t4, 0($a0)
    beq $t4, 0xffffff, flag_all_blocks_in_play_area
    
    move $t3, $v1 # t3 = loop counter
    insert_vertical_matches_loop:
        beq  $t3, $zero, end_check_block_match_vertical  # done inserting
        # insert current address (a0) into match_flags (if not already there)
        jal  insert_match_flag
        addiu $a0, $a0, 128 # move to next block DOWN (one row = 128 bytes)
        addiu $t3, $t3, -1 # decrement loop counter
        j insert_vertical_matches_loop

    end_check_block_match_vertical:
    lw $a0, 0($sp) # pops off a0 from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr   $ra

check_block_match_diagonal_bl_tr:    
    # a0 = input block address
    # t3 = number of matches in top-right direction
    # t2 = number of matches in bottom-left direction
    # v1 = total matches on this diagonal (including starting block)
    
    addi $sp, $sp, -4        # make space for ra
    sw   $ra, 0($sp)         # save ra
    addi $sp, $sp, -4        # make space for a0
    sw   $a0, 0($sp)         # save original a0
            
    #### 1. check number of matches towards TOP-RIGHT
    jal  check_block_match_top_right    # this moves a0 to top-right as it scans
    add  $t3, $zero, $v0                # t1 = matches to top-right
            
    #### 2. restore original a0
    lw   $a0, 0($sp)
    
    #### 3. check number of matches towards BOTTOM-LEFT
    jal  check_block_match_bottom_left  # AFTER this, a0 is at BOTTOM-LEFT-most match
    add  $t2, $zero, $v0                # t2 = matches to bottom-left
            
    #### 4. v1 = top-right + bottom-left + 1 (center)
    addu $v1, $t3, $t2
    addiu $v1, $v1, 1
            
    #### 5. if fewer than 3 matches, skip inserting
    ble  $v1, 2, end_check_block_match_diagonal_bl_tr
    
    #### 6. a0 is now at BOTTOM-LEFT-most match.
    ####    Insert v1 consecutive blocks along the diagonal up-right.
    move $t3, $v1                      # t3 = loop counter
        
    insert_diagonal_bl_tr_matches_loop:
        beq  $t3, $zero, end_check_block_match_diagonal_bl_tr  # done inserting
    
        # insert current address (a0) into match_flags (if not already there)
        jal  insert_match_flag
    
        # move to next block in TOP-RIGHT direction: offset -124 ( -128 + 4 )
        addiu $a0, $a0, -124
    
        # decrement loop counter
        addiu $t3, $t3, -1
    
        j    insert_diagonal_bl_tr_matches_loop
        
        end_check_block_match_diagonal_bl_tr:
    lw   $a0, 0($sp)         # restore original a0
    addi $sp, $sp, 4
    lw   $ra, 0($sp)         # restore ra
    addi $sp, $sp, 4
    jr   $ra
    
check_block_match_diagonal_tl_br:    
    # a0 = input block address
    # t3 = number of matches in bottom-right direction
    # t2 = number of matches in top-left direction
    # v1 = total matches on this diagonal (including starting block)
    
    addi $sp, $sp, -4        # make space for ra
    sw   $ra, 0($sp)         # save ra
    addi $sp, $sp, -4        # make space for a0
    sw   $a0, 0($sp)         # save original a0
            
    #### 1. check number of matches towards BOTTOM-RIGHT
    jal  check_block_match_bottom_right    # moves a0 to bottom-right as it scans
    add  $t3, $zero, $v0                   # t3 = matches to bottom-right

    #### 2. restore original a0
    lw   $a0, 0($sp)

    #### 3. check number of matches towards TOP-LEFT
    jal  check_block_match_top_left        # AFTER this, a0 is at TOP-LEFT-most match
    add  $t2, $zero, $v0                   # t2 = matches to top-left
            
    #### 4. v1 = top-left + bottom-right + 1 (center)
    addu $v1, $t3, $t2
    addiu $v1, $v1, 1
    
    #### 5. if fewer than 3 matches, skip inserting
    ble  $v1, 2, end_check_block_match_diagonal_tl_br
    
    #### 6. a0 is now at TOP-LEFT-most match.
    ####    Insert v1 consecutive blocks along the diagonal down-right.
    move $t3, $v1                      # t3 = loop counter
    
    insert_diagonal_tl_br_matches_loop:
        beq  $t3, $zero, end_check_block_match_diagonal_tl_br  # done inserting
    
        # insert current address (a0) into match_flags (if not already there)
        jal  insert_match_flag
    
        # move to next block in BOTTOM-RIGHT direction: offset +132 ( +128 + 4 )
        addiu $a0, $a0, 132
    
        # decrement loop counter
        addiu $t3, $t3, -1
    
        j    insert_diagonal_tl_br_matches_loop
        end_check_block_match_diagonal_tl_br:
    lw   $a0, 0($sp)         # restore original a0
    addi $sp, $sp, 4
    lw   $ra, 0($sp)         # restore ra
    addi $sp, $sp, 4
    jr   $ra
        
check_block_match_right:    
    # a0 be an input block address
    # a1 be compare block address
    # t1 color of input block
    # t2 color of compare block
    # v0 is number of matching blocks to the right

    li $v0, 0 # count = 0

    check_block_match_right_loop:
        lw $t1, 0($a0) # load color of the starting block
        addi $a1, $a0, 4 # address of block to the right
        lw $t2, 0($a1) # load color of right block
        
        beq $t1, $zero, end_check_block_match_right_loop
        bne $t1, $t2, end_check_block_match_right_loop # stop if color differs
        
        # colors match:
        addiu $v0, $v0, 1 # increment count
        move $a0, $a1 # shift block
        j check_block_match_right_loop # check next block
    
    end_check_block_match_right_loop:
    jr $ra

check_block_match_left:
    # a0 be an input block address
    # a1 be compare block address
    # t1 color of input block
    # t2 color of compare block
    # v0 is number of matching blocks to the left

    li $v0, 0 # count = 0

    check_block_match_left_loop:
        lw $t1, 0($a0) # load color of the starting block
        addi $a1, $a0, -4 # address of block to the left
        lw $t2, 0($a1) # load color of left block
        beq $t1, $zero, end_check_block_match_left_loop
        bne $t1, $t2, end_check_block_match_left_loop   # stop if color differs
    
        # colors match:
        addiu $v0, $v0, 1 # increment count
        move  $a0, $a1 # shift block
        j check_block_match_left_loop   # check next block
    
    end_check_block_match_left_loop:
    jr $ra
    

check_block_match_above:    
    # a0 be an input block address
    # a1 be compare block address
    # t1 color of input block
    # t2 color of compare block
    # v0 is number of matching blocks above

    li $v0, 0 # count = 0

    check_block_match_above_loop:
        lw $t1, 0($a0) # load color of the starting block
        addi $a1, $a0, -128 # address of block above
        lw $t2, 0($a1) # load color of block above
        beq $t1, $zero, end_check_block_match_above_loop
        bne $t1, $t2, end_check_block_match_above_loop # stop if color differs
        
        # colors match:
        addiu $v0, $v0, 1 # increment count
        move $a0, $a1 # shift block
        j check_block_match_above_loop # check next block
    
    end_check_block_match_above_loop:
    jr $ra
    
check_block_match_below:    
    # a0 be an input block address
    # a1 be compare block address
    # t1 color of input block
    # t2 color of compare block
    # v0 is number of matching blocks below

    li $v0, 0 # count = 0

    check_block_match_below_loop:
        lw $t1, 0($a0) # load color of the starting block
        addi $a1, $a0, 128 # address of block below
        lw $t2, 0($a1) # load color of block below
        beq $t1, $zero, end_check_block_match_below_loop
        bne $t1, $t2, end_check_block_match_below_loop # stop if color differs
        
        # colors match:
        addiu $v0, $v0, 1 # increment count
        move $a0, $a1 # shift block
        j check_block_match_below_loop # check next block
    
    end_check_block_match_below_loop:
    jr $ra

check_block_match_top_right:    
    # a0 be an input block address
    # a1 be compare block address
    # t1 color of input block
    # t2 color of compare block
    # v0 is number of matching blocks in top right

    li $v0, 0 # count = 0

    check_block_match_top_right_loop:
        lw $t1, 0($a0) # load color of the starting block
        addi $a1, $a0, -124 # address of block top right
        lw $t2, 0($a1) # load color of block top right
        beq $t1, $zero, end_check_block_match_top_right_loop
        bne $t1, $t2, end_check_block_match_top_right_loop # stop if color differs
        
        # colors match:
        addiu $v0, $v0, 1 # increment count
        move $a0, $a1 # shift block
        j check_block_match_top_right_loop # check next block
    
    end_check_block_match_top_right_loop:
    jr $ra
    
check_block_match_bottom_right:
    # a0 starting block address
    # v0 count of matching blocks bottom-right

    li $v0, 0

    check_block_match_bottom_right_loop:
        lw $t1, 0($a0)
        addi $a1, $a0, 132     # block bottom-right (128 + 4)
        lw   $t2, 0($a1)
        beq $t1, $zero, end_check_block_match_bottom_right_loop
        bne  $t1, $t2, end_check_block_match_bottom_right_loop
    
        addiu $v0, $v0, 1
        move  $a0, $a1
        j     check_block_match_bottom_right_loop
    
    end_check_block_match_bottom_right_loop:
    jr $ra

check_block_match_top_left:
    # a0 starting block address
    # v0 count of matching blocks top-left

    li $v0, 0

    check_block_match_top_left_loop:
        lw $t1, 0($a0)
        addi $a1, $a0, -132    # block top-left (-128 - 4)
        lw   $t2, 0($a1)
        beq $t1, $zero, end_check_block_match_top_left_loop
        bne  $t1, $t2, end_check_block_match_top_left_loop
    
        addiu $v0, $v0, 1
        move  $a0, $a1
        j     check_block_match_top_left_loop
    
    end_check_block_match_top_left_loop:
    jr $ra

check_block_match_bottom_left:
    # a0 starting block address
    # v0 count of matching blocks bottom-left

    li $v0, 0
    
    check_block_match_bottom_left_loop:
        lw $t1, 0($a0)
        addi $a1, $a0, 124     # block bottom-left (128 - 4)
        lw   $t2, 0($a1)
        beq $t1, $zero, end_check_block_match_bottom_left_loop
        bne  $t1, $t2, end_check_block_match_bottom_left_loop
    
        addiu $v0, $v0, 1
        move  $a0, $a1
        j check_block_match_bottom_left_loop
    
    end_check_block_match_bottom_left_loop:
    jr $ra
    
insert_match_flag:
    # a0 = block address to insert
    # t1 holds current scan pointer 
    # t2 holds current entry
    
    la $t1, match_flags     # t1 = current scan pointer

    insert_match_flag_loop:
        lw   $t2, 0($t1)          # t2 = current entry
    
        beq  $t2, $a0, insert_match_flag_done  # already in list -> done
        beq  $t2, $zero, insert_here           # empty slot -> use it
    
        addi $t1, $t1, 4          # move to next entry
        j    insert_match_flag_loop
    
    insert_here:
        sw   $a0, 0($t1)          # store address here
    
    insert_match_flag_done:
    jr   $ra
    
    
clear_blocks_in_match_flags:
    # t0 = pointer to match_flags
    # t1 = current entry value (address of block)
    # t6 = flash counter
    # t7 = white color for flash
    
    addi $sp, $sp, -4
    sw $ra, 0($sp)
    
    # === FLASH ANIMATION: 3 flashes ===
    li $t6, 3                     # Number of flashes
    lw $t7, white                 # White color for flash
    
flash_loop:
    beq $t6, $zero, clear_blocks_start  # Done flashing, start clearing
    
    # Flash WHITE
    la $t0, match_flags
flash_white_loop:
    lw $t1, 0($t0)
    beq $t1, $zero, flash_white_done
    sw $t7, 0($t1)                # Flash block WHITE
    addiu $t0, $t0, 4
    j flash_white_loop
flash_white_done:
    
    # Delay to see white flash
    li $t5, 500000
flash_white_delay:
    addi $t5, $t5, -1
    bne $t5, $zero, flash_white_delay
    
    # Flash BLACK
    la $t0, match_flags
flash_black_loop:
    lw $t1, 0($t0)
    beq $t1, $zero, flash_black_done
    sw $zero, 0($t1)              # Flash block BLACK
    addiu $t0, $t0, 4
    j flash_black_loop
flash_black_done:
    
    # Delay to see black flash
    li $t5, 300000
flash_black_delay:
    addi $t5, $t5, -1
    bne $t5, $zero, flash_black_delay
    
    addi $t6, $t6, -1             # Decrement flash counter
    j flash_loop

clear_blocks_start:
    # === NOW ACTUALLY CLEAR AND UPDATE SCORE ===
    la $t0, match_flags

clear_blocks_loop:
    lw $t1, 0($t0)
    beq $t1, $zero, clear_blocks_done
    
    # Clear the block
    sw $zero, 0($t1)
    
    # Clear this entry in match_flags
    sw $zero, 0($t0)
    
    # Update score
    lw $t2, score
    lw $t3, score_multiplier

    li $t4, 2
    beq $t3, $t4, increment_score_by_two
    li $t4, 4
    beq $t3, $t4, increment_score_by_four
    
    j increment_score_by_one
    
    increment_score_by_four:
    addi $t2, $t2, 2
    
    increment_score_by_two:
    addi $t2, $t2, 1
    
    increment_score_by_one:
    addi $t2, $t2, 1
    
    sw $t2, score

    addiu $t0, $t0, 4
    j clear_blocks_loop

clear_blocks_done:
    lw $ra, 0($sp)
    addi $sp, $sp, 4
    jr $ra

apply_gravity:
    #a0 starting block address
    # a0 initially input for go_to_coordinate then used as current position on grid
    # a1 initially input for go_to_coordinate
    # t6 lenght of the play field
    # t7 lenght of the play field
    # t8 row loop accumulator
    
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe


    lw $a0, play_map_start_x # 3
    lw $a1, play_map_start_y # 4
    addi $a1, $a1, 12
    
    jal go_to_coordinate # v0 is at address of the first block in play map
    add $a0, $v0, $zero #t0 is current block pointer
    
    lw $t6, play_map_length # 6 
    lw $t7, play_map_height # 13

    apply_gravity_column_loop:
        beq $t7, $zero, apply_gravity_end_column_loop # if it is equal to height of play map (0) go to loop end
        li $t8, 0 # row loop accumulator
        
        apply_gravity_row_loop:
            bge $t8, $t6, apply_gravity_end_row_loop # if it is equal to length of play map go to loop end
                
            lw $t4, 128($a0) # load color below pixel
            bne $t4, $zero, apply_gravity_row_loop_skip_empty # skip if pixel below is not black
            lw $t4, 0($a0) # load color if current pixel
            beq $t4, $zero, apply_gravity_row_loop_skip_empty # skip if pixel is black
                
                #increment a0 down
                jal apply_gravity_on_block
                   
            
            apply_gravity_row_loop_skip_empty:
            add $a0, $a0, 4 # go on to next pixel
            addi $t8, $t8, 1
            j apply_gravity_row_loop
            apply_gravity_end_row_loop:   
            
    
        addi $a0, $a0, -24 # subtract offset (lenght of map(6) * 4)
        addi $a0, $a0, -128 # go on to previous row
        addi $t7, $t7, -1
        j apply_gravity_column_loop
        apply_gravity_end_column_loop: 
        
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra
 
apply_gravity_on_block:
    # a0 is the current block to move down
    # t0 is the temporary block used to hold current block
    # t1 used to hold block below
    # t2 used to hold color gray
    
    addi $sp, $sp, -4
    sw $ra, 0($sp)
    
    add $t0, $zero, $a0
    lw $t2, gray
    
    apply_gravity_on_block_loop:
        addi $t1, $t0, 128
        
        lw $t4, 0($t1) # load color below pixel
        bne $t4, $zero, end_apply_gravity_on_block_loop # skip if pixel below is not black
        lw $t4, 0($t0) # load color of current pixel
        beq $t4, $zero, end_apply_gravity_on_block_loop # skip if pixel is black
        beq $t4, $t2, end_apply_gravity_on_block_loop # skip if pixel is gray
        
            sw $t4, 0($t1) # color pixel below 
            sw $zero, 0($t0) # make the above pixel black
            
            # === ADD DELAY HERE ===
            li $t5, 500000  # Adjust this number for speed (smaller = faster, larger = slower)
            
        apply_gravity_block_delay:
            addi $t5, $t5, -1
            bne $t5, $zero, apply_gravity_block_delay
            # === END DELAY ===
            
            add $t0, $zero, $t1 # make t0 equal to address of pixel below   
            j apply_gravity_on_block_loop
        
    end_apply_gravity_on_block_loop:
    lw $ra, 0($sp)
    addi $sp, $sp, 4
    jr $ra
# ============================================================
# DIGIT DRAWING FUNCTIONS (0-9)
# ============================================================
# All digit functions take:
#   $a0 = x position (in units)
#   $a1 = y position (in units)
#   $a2 = height (in units)
#   $a3 = color
# ============================================================

draw_0:
    addi $sp, $sp, -16          # Allocate 16 bytes on stack
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0 (we'll use it for height)
    sw $s1, 8($sp)              # Save $s1 (we'll use it for color)
    sw $s2, 12($sp)             # Save $s2 (we'll use it for base address)
    
    move $s0, $a2               # $s0 = height (save for later use)
    move $s1, $a3               # $s1 = color (save for later use)
    jal go_to_coordinate        # Convert (x,y) to screen address
    move $s2, $v0               # $s2 = base address (top-left pixel of digit)
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = start address (base address)
    move $a1, $s0               # $a1 = height (full height)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = start at base address
    srl $t0, $s0, 1             # $t0 = height / 2 (e.g., 5/2 = 2)
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (convert to byte offset)
    add $a0, $a0, $t0           # $a0 = base + offset (move right)
    move $a1, $s0               # $a1 = height (full height)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = start at base address
    srl $a1, $s0, 1             # $a1 = height / 2 (e.g., 5/2 = 2)
    addi $a1, $a1, 1            # $a1 = 2 + 1 = 3 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top segment
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = start at base address
    addi $t0, $s0, -1           # $t0 = height - 1 (e.g., 5-1 = 4)
    sll $t0, $t0, 7             # $t0 = 4 * 128 (move down 4 rows)
    add $a0, $a0, $t0           # $a0 = base + offset (bottom row)
    srl $a1, $s0, 1             # $a1 = height / 2 = 2
    addi $a1, $a1, 1            # $a1 = 3 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom segment
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore original $s0
    lw $s1, 8($sp)              # Restore original $s1
    lw $s2, 12($sp)             # Restore original $s2
    addi $sp, $sp, 16           # Deallocate stack space
    jr $ra                      # Return to caller

draw_1:
    addi $sp, $sp, -16          # Allocate 16 bytes on stack
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Convert (x,y) to address
    move $s2, $v0               # $s2 = base address
    
    # ===== Right vertical line (only segment for digit 1) =====
    move $a0, $s2               # $a0 = start at base
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 bytes
    add $a0, $a0, $t0           # $a0 = move to right side
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge only
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_2:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Right vertical (top half) =====
    move $a0, $s2               # $a0 = start at base
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right side position
    srl $a1, $s0, 1             # $a1 = height / 2 (half height)
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-right segment
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Left vertical (bottom half) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = middle-left position
    srl $a1, $s0, 1             # $a1 = height / 2 (half height)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw bottom-left segment
    
    # ===== Bottom horizontal segment =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (move to bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_3:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top (2 pixels for height=5)
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle (2 pixels)
    
    # ===== Bottom horizontal segment =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom (2 pixels)
    
    # ===== Right vertical (full height) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = offset * 4 (convert to bytes)
    add $a0, $a0, $t0           # $a0 = right side position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_4:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical (top half) =====
    move $a0, $s2               # $a0 = base address (left side)
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-left segment
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Right vertical (full height) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right side position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_5:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Left vertical (top half) =====
    move $a0, $s2               # $a0 = base address (left side)
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-left segment
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Right vertical (bottom half) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right side
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = bottom-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw bottom-right segment
    
    # ===== Bottom horizontal segment =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_6:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Left vertical (full height) =====
    move $a0, $s2               # $a0 = base address (left side)
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Right vertical (bottom half) =====
    add $a0, $a0, -4         # $a0 = bottom-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw bottom-right segment
    
    # ===== Bottom horizontal segment =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_7:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Top horizontal segment =====
    addi $a0, $a0, -4            # $a0 = pervious position - 1
    add $a1, $s0, $zero         # $a1 = height 
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line    # Draw top
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_8:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical (full height) =====
    move $a0, $s2               # $a0 = base address (left side)
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Bottom horizontal segment =====
    addi $a0, $a0, -128
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
        # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    
    # ===== Right vertical (top half) =====
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-right segment
    
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

draw_9:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Left vertical (top half) =====
    move $a0, $s2               # $a0 = base address (left side)
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-left segment
    
    # ===== Middle horizontal segment =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle
    
    # ===== Right vertical (full height) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right side position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return
    
# ============================================================
# DRAW_DIGIT - Dispatcher function
# ============================================================
# Input:
#   $t1 = digit value (0-9)
#   $a0 = x position
#   $a1 = y position
#   $a2 = height
#   $a3 = color
# ============================================================
draw_digit:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)

    # Branch based on digit value in $t1
    beq $t1, 0, dd_0
    beq $t1, 1, dd_1
    beq $t1, 2, dd_2
    beq $t1, 3, dd_3
    beq $t1, 4, dd_4
    beq $t1, 5, dd_5
    beq $t1, 6, dd_6
    beq $t1, 7, dd_7
    beq $t1, 8, dd_8
    beq $t1, 9, dd_9
    j dd_end  # Invalid digit, do nothing

dd_0: jal draw_0
      j dd_end
dd_1: jal draw_1
      j dd_end
dd_2: jal draw_2
      j dd_end
dd_3: jal draw_3
      j dd_end
dd_4: jal draw_4
      j dd_end
dd_5: jal draw_5
      j dd_end
dd_6: jal draw_6
      j dd_end
dd_7: jal draw_7
      j dd_end
dd_8: jal draw_8
      j dd_end
dd_9: jal draw_9

dd_end:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# ============================================================
# CLEAR_SCORE_AREA - Clears the score display region
# ============================================================
# Clears a rectangular area at x=4, y=20, width=25, height=5
# This matches the score display area (5 digits * 5 units wide)
# ============================================================
clear_score_area:
    addi $sp, $sp, -16
    sw   $ra, 0($sp)
    sw   $s0, 4($sp)    # base address
    sw   $s1, 8($sp)    # row counter
    sw   $s2, 12($sp)   # black color

    # Get starting position
    li   $a0, 4         # x = 4
    li   $a1, 20        # y = 20
    jal  go_to_coordinate
    move $s0, $v0       # save base address

    li   $s1, 0         # row counter
    li   $s2, 0         # black color (0x000000)

clear_score_row_loop:
    li   $t0, 5         # height = 5
    beq  $s1, $t0, clear_score_done

    # Draw horizontal black line
    move $a0, $s0
    li   $a1, 25        # width = 25 units (5 digits * 5 units each)
    move $a2, $s2       # black color
    jal  draw_horizontal_line

    # Move to next row
    addi $s0, $s0, 128  # move down one row (128 bytes)
    addi $s1, $s1, 1    # increment counter
    j    clear_score_row_loop

clear_score_done:
    lw   $ra, 0($sp)
    lw   $s0, 4($sp)
    lw   $s1, 8($sp)
    lw   $s2, 12($sp)
    addi $sp, $sp, 16
    jr   $ra

# ============================================================
# DRAW_SCORE - Display score as 5 digits (with clearing)
# ============================================================
# Clears previous score then displays new score
# Position: x=4, y=20, height=5, color=white
# ============================================================
draw_score:
    addi $sp, $sp, -24
    sw   $ra, 0($sp)
    sw   $s0, 4($sp)     # score working value
    sw   $s1, 8($sp)     # color (white)
    sw   $s2, 12($sp)    # height (5)
    sw   $s3, 16($sp)    # y position (20)
    sw   $s4, 20($sp)    # x position (increments)

    # CLEAR PREVIOUS SCORE FIRST
    jal  clear_score_area

    # Load score and setup constants
    lw   $s0, score
    lw   $s1, white
    li   $s2, 5          # height
    li   $s3, 20         # y position
    li   $s4, 4          # starting x position

    # ---------- Digit 1: ten-thousands ----------
    li   $t2, 10000
    div  $s0, $t2
    mflo $t1             # digit in $t1
    mfhi $s0             # remainder back in $s0
    
    move $a0, $s4        # x position
    move $a1, $s3        # y position
    move $a2, $s2        # height
    move $a3, $s1        # color
    jal  draw_digit
    
    addi $s4, $s4, 5     # move x right

    # ---------- Digit 2: thousands ----------
    li   $t2, 1000
    div  $s0, $t2
    mflo $t1
    mfhi $s0
    
    move $a0, $s4
    move $a1, $s3
    move $a2, $s2
    move $a3, $s1
    jal  draw_digit
    
    addi $s4, $s4, 5

    # ---------- Digit 3: hundreds ----------
    li   $t2, 100
    div  $s0, $t2
    mflo $t1
    mfhi $s0
    
    move $a0, $s4
    move $a1, $s3
    move $a2, $s2
    move $a3, $s1
    jal  draw_digit
    
    addi $s4, $s4, 5

    # ---------- Digit 4: tens ----------
    li   $t2, 10
    div  $s0, $t2
    mflo $t1
    mfhi $s0
    
    move $a0, $s4
    move $a1, $s3
    move $a2, $s2
    move $a3, $s1
    jal  draw_digit
    
    addi $s4, $s4, 5

    # ---------- Digit 5: ones ----------
    move $t1, $s0        # remainder is the last digit
    
    move $a0, $s4
    move $a1, $s3
    move $a2, $s2
    move $a3, $s1
    jal  draw_digit

    # Restore and return
    lw   $ra, 0($sp)
    lw   $s0, 4($sp)
    lw   $s1, 8($sp)
    lw   $s2, 12($sp)
    lw   $s3, 16($sp)
    lw   $s4, 20($sp)
    addi $sp, $sp, 24
    jr   $ra
    

# ============================================================
# LETTER DRAWING FUNCTIONS (A-Z)
# ============================================================
# All letter functions take:
#   $a0 = x position (in units)
#   $a1 = y position (in units)
#   $a2 = height (in units)
#   $a3 = color
# ============================================================

# Letter A
draw_A:
    addi $sp, $sp, -16          # Allocate 16 bytes on stack
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0 (will hold height)
    sw $s1, 8($sp)              # Save $s1 (will hold color)
    sw $s2, 12($sp)             # Save $s2 (will hold base address)
    
    move $s0, $a2               # $s0 = height (save for later)
    move $s1, $a3               # $s1 = color (save for later)
    jal go_to_coordinate        # Convert (x,y) to screen address
    move $s2, $v0               # $s2 = base address (top-left of letter)
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = start at base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge of A
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = start at base address
    srl $t0, $s0, 1             # $t0 = height / 2 (e.g., 5/2 = 2)
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 bytes (move right)
    add $a0, $a0, $t0           # $a0 = right side position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge of A
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = start at base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top of A
    
    # ===== Middle horizontal line (crossbar) =====
    move $a0, $s2               # $a0 = start at base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw crossbar of A
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore original $s0
    lw $s1, 8($sp)              # Restore original $s1
    lw $s2, 12($sp)             # Restore original $s2
    addi $sp, $sp, 16           # Deallocate stack space
    jr $ra                      # Return to caller

# Letter B
draw_B:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine of B) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top curve start
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle separator
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom curve start
    
    # ===== Right vertical line (top half - upper bump) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    addi $t0, $t0, -1           # $t0 = (height/2) - 1
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right edge position
    srl $a1, $s0, 1             # $a1 = height / 2 (half height)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top bump right edge
    
    # ===== Right vertical line (bottom half - lower bump) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    addi $t0, $t0, -1           # $t0 = (height/2) - 1
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    srl $t1, $s0, 1             # $t1 = height / 2
    sll $t1, $t1, 7             # $t1 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t1           # $a0 = bottom-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw bottom bump right edge
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter C
draw_C:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address (left opening)
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge of C
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top opening of C
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom opening of C
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter D
draw_D:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine of D) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top curve
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom curve
    
    # ===== Right vertical line (curved part of D) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    addi $t0, $t0, -1           # $t0 = (height/2) - 1
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    addi $a0, $a0, 128          # $a0 = move down one row (skip top corner)
    move $a1, $s0               # $a1 = height
    addi $a1, $a1, -2           # $a1 = height - 2 (skip corners)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right curve of D
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter E
draw_E:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine of E) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top arm
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle arm
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom arm
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter F
draw_F:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine of F) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top arm
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle arm (no bottom arm for F)
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter G
draw_G:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    # ===== Middle horizontal line (inner shelf of G) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    sll $t0, $t0, 2             # $t0 = (height/4) * 4 (start from quarter in)
    add $a0, $a0, $t0           # $a0 = move right quarter width
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row, quarter in
    srl $a1, $s0, 2             # $a1 = height / 4
    addi $a1, $a1, 1            # $a1 = (height/4) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw inner shelf
    
    # ===== Right vertical line (bottom half) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = bottom-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2 (bottom half only)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge (bottom half)
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter H
draw_H:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left post
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right post
    
    # ===== Middle horizontal line (crossbar) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw crossbar
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter I
draw_I:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top serif
    
    # ===== Middle vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    sll $t0, $t0, 2             # $t0 = (height/4) * 4 (move to center)
    add $a0, $a0, $t0           # $a0 = center position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw center stem
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom serif
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter J
draw_J:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Right vertical line (drops down) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = height
    addi $a1, $a1, -1           # $a1 = height - 1 (leave room for bottom)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw descending line
    
    # ===== Bottom horizontal line (hook) =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw hook bottom
    
    # ===== Left bottom vertical line (hook up) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle-left starting position
    srl $a1, $s0, 1             # $a1 = height / 2
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw hook left edge
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter K
draw_K:
    addi $sp, $sp, -20          # Allocate 20 bytes (need $s3)
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3 (will hold half-height)
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine of K) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Draw upper diagonal (from middle-left to top-right) =====
    srl $s3, $s0, 1             # $s3 = height / 2 (save for both diagonals)
    li $t0, 0                   # $t0 = row counter (starts at 0)
draw_K_upper_diagonal:
    beq $t0, $s3, draw_K_lower_diagonal_start  # If counter == half height, done with upper
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    sll $t1, $t0, 2             # $t1 = row * 4 (move right as we go down)
    add $a0, $a0, $t1           # $a0 = diagonal position
    addi $a0, $a0, 4            # $a0 = +4 (one pixel right of spine)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment row counter
    j draw_K_upper_diagonal     # Continue loop
    
draw_K_lower_diagonal_start:
    li $t0, 0                   # $t0 = reset counter for lower diagonal
    
    # ===== Draw lower diagonal (from middle to bottom-right) =====
draw_K_lower_diagonal:
    beq $t0, $s3, draw_K_end    # If counter == half height, done
    move $a0, $s2               # $a0 = base address
    srl $t1, $s0, 1             # $t1 = height / 2
    sll $t1, $t1, 7             # $t1 = (height/2) * 128 (start at middle)
    add $a0, $a0, $t1           # $a0 = middle row
    sll $t1, $t0, 7             # $t1 = row * 128 (move down from middle)
    add $a0, $a0, $t1           # $a0 = current row position
    sub $t1, $s3, $t0           # $t1 = (half_height - row) (decrease as we go down)
    addi $t1, $t1, -1           # $t1 = (half_height - row - 1)
    sll $t1, $t1, 2             # $t1 = offset * 4 (move right)
    add $a0, $a0, $t1           # $a0 = diagonal position
    addi $a0, $a0, 4            # $a0 = +4 (one pixel right of spine)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_K_lower_diagonal     # Continue loop
    
draw_K_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter L
draw_L:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom base
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter M
draw_M:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left post
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right post
    
    # ===== Draw left diagonal (forms left part of V in middle) =====
    srl $s3, $s0, 1             # $s3 = height / 2
    li $t0, 0                   # $t0 = row counter
draw_M_left_diagonal:
    beq $t0, $s3, draw_M_right_diagonal_start  # Done with left diagonal
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row
    srl $t1, $t0, 1             # $t1 = row / 2 (gradual right movement)
    sll $t1, $t1, 2             # $t1 = (row/2) * 4
    add $a0, $a0, $t1           # $a0 = diagonal position
    addi $a0, $a0, 4            # $a0 = +4 (one pixel right)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_M_left_diagonal      # Continue loop
    
draw_M_right_diagonal_start:
    li $t0, 0                   # $t0 = reset counter
    
    # ===== Draw right diagonal (forms right part of V in middle) =====
draw_M_right_diagonal:
    beq $t0, $s3, draw_M_end    # Done with right diagonal
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row
    srl $t1, $s0, 1             # $t1 = height / 2
    sub $t1, $t1, $t0           # $t1 = (height/2) - row (decrease as we go down)
    srl $t1, $t1, 1             # $t1 = ((height/2) - row) / 2
    sll $t1, $t1, 2             # $t1 = offset * 4
    add $a0, $a0, $t1           # $a0 = partial position
    srl $t2, $s0, 2             # $t2 = height / 4
    sll $t2, $t2, 2             # $t2 = (height/4) * 4 (offset to center)
    add $a0, $a0, $t2           # $a0 = diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_M_right_diagonal     # Continue loop
    
draw_M_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter N
draw_N:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left post
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right post
    
    # ===== Draw diagonal (from top-left to bottom-right) =====
    li $t0, 0                   # $t0 = row counter (starts at 0)
draw_N_diagonal:
    beq $t0, $s0, draw_N_end    # If counter == height, done
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    mul $t1, $t0, $s0           # $t1 = row * height
    srl $t1, $t1, 1             # $t1 = (row * height) / 2
    div $t1, $t1, $s0           # $t1 = ((row * height) / 2) / height (proportional offset)
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = diagonal position
    addi $a0, $a0, 4            # $a0 = +4 (one pixel right of left post)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment row counter
    j draw_N_diagonal           # Continue loop
    
draw_N_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter O
draw_O:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter P
draw_P:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top of P bump
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom of P bump
    
    # ===== Right vertical line (top half only) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    addi $t0, $t0, -1           # $t0 = (height/2) - 1
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 (top half only)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge of bump
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter Q
draw_Q:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Draw O shape first =====
    # Left vertical line
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left edge
    
    # Right vertical line
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge
    
    # Top horizontal line
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # Bottom horizontal line
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
    # ===== Draw tail (diagonal line from bottom-right) =====
    srl $s3, $s0, 2             # $s3 = height / 4 (quarter height for tail)
    li $t0, 0                   # $t0 = counter for tail
draw_Q_tail:
    beq $t0, $s3, draw_Q_end    # If counter == quarter height, done
    move $a0, $s2               # $a0 = base address
    srl $t1, $s0, 1             # $t1 = height / 2
    add $t1, $t1, $s0           # $t1 = height + (height/2) = 1.5*height
    srl $t1, $t1, 2             # $t1 = 1.5*height / 4 ≈ 3/8 height (start position)
    sll $t1, $t1, 7             # $t1 = start * 128 (move down)
    add $a0, $a0, $t1           # $a0 = starting row for tail
    sll $t1, $t0, 7             # $t1 = row * 128 (move down more)
    add $a0, $a0, $t1           # $a0 = current tail row
    srl $t1, $s0, 2             # $t1 = height / 4
    add $t1, $t1, $t0           # $t1 = (height/4) + row (move diagonally right)
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = tail diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_Q_tail               # Continue loop
    
draw_Q_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter R
draw_R:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line (spine) =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left spine
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    addi $a1, $a1, 1            # $a1 = (height / 2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top of R bump
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2 pixels long
    addi $a1, $a1, 1            # $a1 = (height / 2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom of R bump
    
    # ===== Right vertical line (top half) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    srl $a1, $s0, 1             # $a1 = height / 2 (top half)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right edge of bump
    
    # ===== Diagonal leg (from middle to bottom-right) =====
    srl $s3, $s0, 1             # $s3 = height / 2 (for leg length)
    li $t0, 0                   # $t0 = counter for leg
draw_R_leg:
    beq $t0, $s3, draw_R_end    # If counter == half height, done
    move $a0, $s2               # $a0 = base address
    srl $t1, $s0, 1             # $t1 = height / 2
    sll $t1, $t1, 7             # $t1 = (height/2) * 128 
    add $t1, $t1, 128           # $t1 = (height/2) * 128 + 1(start at middle)
    add $a0, $a0, $t1           # $a0 = middle row
    sll $t1, $t0, 7             # $t1 = row * 128 (move down from middle)
    add $a0, $a0, $t1           # $a0 = current row position
    sll $t1, $t0, 2             # $t1 = row * 4 (move right as we go down)
    add $a0, $a0, $t1           # $a0 = diagonal position
    addi $a0, $a0, 4            # $a0 = +4 (one pixel right)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_R_leg                # Continue loop
    
draw_R_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter S
draw_S:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top curve
    
    # ===== Left vertical line (top half) =====
    move $a0, $s2               # $a0 = base address (left side)
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw top-left edge
    
    # ===== Middle horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move to middle)
    add $a0, $a0, $t0           # $a0 = middle row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw middle curve
    
    # ===== Right vertical line (bottom half) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t0           # $a0 = bottom-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2 (bottom half)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw bottom-right edge
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom curve
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter T
draw_T:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top bar
    
    # ===== Middle vertical line (stem) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    sll $t0, $t0, 2             # $t0 = (height/4) * 4 (move to center)
    add $a0, $a0, $t0           # $a0 = center position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw center stem
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter U
draw_U:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left post
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right post
    
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom curve
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter V
draw_V:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Draw left diagonal (from top-left to bottom-center) =====
    li $t0, 0                   # $t0 = row counter (starts at 0)
draw_V_left:
    beq $t0, $s0, draw_V_right_start  # If counter == height, done with left
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    srl $t1, $t0, 1             # $t1 = row / 2 (gradual right movement)
    sll $t1, $t1, 2             # $t1 = (row/2) * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = left diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment row counter
    j draw_V_left               # Continue loop
    
draw_V_right_start:
    li $t0, 0                   # $t0 = reset counter for right diagonal
    
    # ===== Draw right diagonal (from top-right to bottom-center) =====
draw_V_right:
    beq $t0, $s0, draw_V_end    # If counter == height, done
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    srl $t1, $s0, 1             # $t1 = height / 2 (calculate offset)
    sub $t1, $t1, $t0           # $t1 = (height/2) - row (decrease as we go down)
    srl $t1, $t1, 1             # $t1 = ((height/2) - row) / 2
    add $t1, $t1, $s0           # $t1 = ... + height (shift to right side)
    srl $t1, $t1, 1             # $t1 = ... / 2
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = right diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_V_right              # Continue loop
    
draw_V_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter W
draw_W:
    addi $sp, $sp, -16          # Allocate stack space
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Left vertical line =====
    move $a0, $s2               # $a0 = base address
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw left post
    
    # ===== Middle-left vertical line (starts at middle height) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    sll $t0, $t0, 2             # $t0 = (height/4) * 4 (move right by quarter)
    add $a0, $a0, $t0           # $a0 = quarter position
    srl $t1, $s1, 1             # (Note: This looks like a bug, should be $s0)
    sll $t1, $t1, 7             # $t1 = ... * 128 (move down)
    add $a0, $a0, $t1           # $a0 = middle-left starting position
    srl $a1, $s0, 1             # $a1 = height / 2 (bottom half only)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw middle-left post
    
    # ===== Middle-right vertical line (starts at middle height) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    addi $t0, $t0, 1            # $t0 = (height/4) + 1
    sll $t0, $t0, 2             # $t0 = offset * 4 (move right past quarter)
    add $a0, $a0, $t0           # $a0 = three-quarter position
    srl $t1, $s0, 1             # $t1 = height / 2
    sll $t1, $t1, 7             # $t1 = (height/2) * 128 (move down to middle)
    add $a0, $a0, $t1           # $a0 = middle-right starting position
    srl $a1, $s0, 1             # $a1 = height / 2 (bottom half)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw middle-right post
    
    # ===== Right vertical line =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 2             # $t0 = (height/2) * 4 (move right)
    add $a0, $a0, $t0           # $a0 = right position
    move $a1, $s0               # $a1 = full height
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw right post
    
    # ===== Bottom connection line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom connection
    
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    addi $sp, $sp, 16           # Deallocate stack
    jr $ra                      # Return

# Letter X
draw_X:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Draw left-to-right diagonal (top-left to bottom-right) =====
    li $t0, 0                   # $t0 = row counter
draw_X_lr:
    beq $t0, $s0, draw_X_rl_start  # If counter == height, done with L-to-R
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    mul $t1, $t0, $s0           # $t1 = row * height
    srl $t1, $t1, 1             # $t1 = (row * height) / 2
    div $t1, $t1, $s0           # $t1 = ... / height (proportional offset)
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_X_lr                 # Continue loop
    
draw_X_rl_start:
    li $t0, 0                   # $t0 = reset counter
    
    # ===== Draw right-to-left diagonal (top-right to bottom-left) =====
draw_X_rl:
    beq $t0, $s0, draw_X_end    # If counter == height, done
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    sub $t1, $s0, $t0           # $t1 = height - row (decrease as we go down)
    addi $t1, $t1, -1           # $t1 = (height - row) - 1
    srl $t1, $t1, 1             # $t1 = ((height - row) - 1) / 2
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_X_rl                 # Continue loop
    
draw_X_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter Y
draw_Y:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Draw upper V part (left diagonal to middle) =====
    srl $s3, $s0, 1             # $s3 = height / 2 (upper half)
    li $t0, 0                   # $t0 = row counter
draw_Y_left:
    beq $t0, $s3, draw_Y_right_start  # Done with left diagonal
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    srl $t1, $t0, 1             # $t1 = row / 2 (gradual right movement)
    sll $t1, $t1, 2             # $t1 = (row/2) * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = left diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_Y_left               # Continue loop
    
draw_Y_right_start:
    li $t0, 0                   # $t0 = reset counter
    
    # ===== Draw upper V part (right diagonal to middle) =====
draw_Y_right:
    beq $t0, $s3, draw_Y_stem   # Done with right diagonal
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    srl $t1, $s0, 1             # $t1 = height / 2
    sub $t1, $t1, $t0           # $t1 = (height/2) - row (decrease as we go down)
    srl $t1, $t1, 1             # $t1 = ... / 2
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = right diagonal position
    addi $a0, $a0, -4           # $a0 = -4 (shift left one pixel)
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_Y_right              # Continue loop
    
draw_Y_stem:
    # ===== Draw vertical stem (from middle to bottom) =====
    move $a0, $s2               # $a0 = base address
    srl $t0, $s0, 2             # $t0 = height / 4
    sll $t0, $t0, 2             # $t0 = (height/4) * 4 (center position)
    add $a0, $a0, $t0           # $a0 = center horizontally
    srl $t0, $s0, 1             # $t0 = height / 2
    sll $t0, $t0, 7             # $t0 = (height/2) * 128 (start at middle)
    add $a0, $a0, $t0           # $a0 = middle-center position
    srl $a1, $s0, 1             # $a1 = height / 2 (bottom half)
    move $a2, $s1               # $a2 = color
    jal draw_vertical_line      # Draw center stem
    
draw_Y_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return

# Letter Z
draw_Z:
    addi $sp, $sp, -20          # Allocate 20 bytes
    sw $ra, 0($sp)              # Save return address
    sw $s0, 4($sp)              # Save $s0
    sw $s1, 8($sp)              # Save $s1
    sw $s2, 12($sp)             # Save $s2
    sw $s3, 16($sp)             # Save $s3
    
    move $s0, $a2               # $s0 = height
    move $s1, $a3               # $s1 = color
    jal go_to_coordinate        # Get screen address
    move $s2, $v0               # $s2 = base address
    
    # ===== Top horizontal line =====
    move $a0, $s2               # $a0 = base address
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw top
    
    # ===== Draw diagonal (from top-right to bottom-left) =====
    li $t0, 0                   # $t0 = row counter
draw_Z_diagonal:
    beq $t0, $s0, draw_Z_bottom  # If counter == height, done with diagonal
    move $a0, $s2               # $a0 = base address
    sll $t1, $t0, 7             # $t1 = row * 128 (move down)
    add $a0, $a0, $t1           # $a0 = current row position
    sub $t1, $s0, $t0           # $t1 = height - row (decrease as we go down)
    addi $t1, $t1, -1           # $t1 = (height - row) - 1
    srl $t1, $t1, 1             # $t1 = ... / 2
    sll $t1, $t1, 2             # $t1 = offset * 4 (convert to bytes)
    add $a0, $a0, $t1           # $a0 = diagonal position
    sw $s1, 0($a0)              # Draw pixel
    addi $t0, $t0, 1            # Increment counter
    j draw_Z_diagonal           # Continue loop
    
draw_Z_bottom:
    # ===== Bottom horizontal line =====
    move $a0, $s2               # $a0 = base address
    addi $t0, $s0, -1           # $t0 = height - 1
    sll $t0, $t0, 7             # $t0 = (height-1) * 128 (bottom row)
    add $a0, $a0, $t0           # $a0 = bottom row position
    srl $a1, $s0, 1             # $a1 = height / 2
    addi $a1, $a1, 1            # $a1 = (height/2) + 1 pixels long
    move $a2, $s1               # $a2 = color
    jal draw_horizontal_line    # Draw bottom
    
draw_Z_end:
    lw $ra, 0($sp)              # Restore return address
    lw $s0, 4($sp)              # Restore $s0
    lw $s1, 8($sp)              # Restore $s1
    lw $s2, 12($sp)             # Restore $s2
    lw $s3, 16($sp)             # Restore $s3
    addi $sp, $sp, 20           # Deallocate stack
    jr $ra                      # Return
    

draw_menu:
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    
    li $a0, 4      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_C
    
    li $a0, 8      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_O
    
    li $a0, 12      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_L
    
    li $a0, 16      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_U
    
    li $a0, 20      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_N
    
    li $a0, 22      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_N
    
    li $a0, 26      # x position
    li $a1, 4      # y position  
    li $a2, 4       # height
    lw $a3, white   # color
    jal draw_N
    
    li $a0, 4      # x position
    li $a1, 10      # y position  
    li $a2, 5       # height
    lw $a3, white   # color
    jal draw_S
    
    li $a0, 8      # x position
    li $a1, 10      # y position  
    li $a2, 5       # height
    lw $a3, white   # color
    jal draw_T
    
    li $a0, 12      # x position
    li $a1, 10      # y position  
    li $a2, 5       # height
    lw $a3, white   # color
    jal draw_A
    
    li $a0, 16      # x position
    li $a1, 10      # y position  
    li $a2, 5       # height
    lw $a3, white   # color
    jal draw_R
    
    li $a0, 20      # x position
    li $a1, 10      # y position  
    li $a2, 5       # height
    lw $a3, white   # color
    jal draw_T
    
    li $a0, 4      # x position
    li $a1, 22      # y position  
    li $a2, 5       # height
    li $a3,  0x00ff00  # color
    jal draw_1
    
    li $a0, 10     # x position
    li $a1, 22      # y position  
    li $a2, 5       # height
    li $a3, 0x0000ff   # color
    jal draw_2
    
    li $a0, 16     # x position
    li $a1, 22      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_3
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra
    

handle_menu_keyboard_input:
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    
    # 0x31 = 1, 0x32 = 2, 0x33 = 3
    lw $t0, 4($a0) # Load second word from keyboard
    
    beq $t0, 0x71, Exit # Check if the key q was pressed
    
    # make score multplier 1
    addi $t2, $zero 1
    sw $t2, score_multiplier
    # make fall speed to easy
    lw $t1, easy_speed
    sw $t1, fall_speed
    beq $t0, 0x31, end_handle_menu_keyboard_input  # Check if the key 1 was pressed
    
    # make score multplier 4
    addi $t2, $zero 4
    sw $t2, score_multiplier
    # make fall speed to hard
    lw $t1, hard_speed
    sw $t1, fall_speed
    beq $t0, 0x33, end_handle_menu_keyboard_input # Check if the key 3 was pressed
    
    # make score multplier 2
    addi $t2, $zero 2
    sw $t2, score_multiplier
    # make fall speed to medium
    lw $t1, medium_speed
    sw $t1, fall_speed
    
    # if neither is pressed the last set value was a medium
    end_handle_menu_keyboard_input:
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra
    
    
clear_screen:
    # Wipes screen from left to right with cool animation
    # t0 = current column start address
    # t1 = current pixel in column
    # t2 = row counter
    # t3 = black color
    # t4 = column counter
    # t5 = delay counter
    
    lw $t0, displayAddress      # $t0 = start address
    li $t3, 0x000000            # $t3 = black color
    li $t4, 0                   # $t4 = column counter (0-31)
    
clear_screen_column_loop:
    li $t5, 32                  # 32 columns total
    beq $t4, $t5, clear_screen_done
    
    # Draw one vertical column (32 pixels tall)
    move $t1, $t0               # $t1 = current position
    li $t2, 0                   # $t2 = row counter
    
clear_screen_row_loop:
    li $t5, 32                  # 32 rows total
    beq $t2, $t5, clear_screen_next_column
    
    sw $t3, 0($t1)              # Draw black pixel
    addi $t1, $t1, 128          # Move down one row (32 pixels * 4 bytes)
    addi $t2, $t2, 1
    j clear_screen_row_loop
    
clear_screen_next_column:
    addi $t0, $t0, 4            # Move right one pixel
    addi $t4, $t4, 1
    
    # MUCH BIGGER delay for visible animation
    li $t5, 500000              # Way slower now!
clear_screen_delay:
    addi $t5, $t5, -1
    bne $t5, $zero, clear_screen_delay
    
    j clear_screen_column_loop
    
clear_screen_done:
    jr $ra
    
check_game_end_condition:
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe

    lw $a0, play_map_start_x # 3
    lw $a1, play_map_start_y # 4
    addi $a1, $a1, 2
    addi $a0, $a0, 3
    jal go_to_coordinate # v0 is at address of the first block in play map
    add $a0, $v0, $zero #t0 is current block pointer
    lw $t4, 0($a0) # load color at the check position
    
    bne $t4, $zero, game_end
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra

draw_game_end_text:
    # save return address    
    addi $sp, $sp, -4 # moves stack pointer to one integer empty location
    sw $ra, 0($sp) # push ra on to stack to keep it safe
    
    li $a0, 4     # x position
    li $a1, 4      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_G
    
    li $a0, 8     # x position
    li $a1, 4      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_A
    
    li $a0, 12     # x position
    li $a1, 4      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_M
    
    li $a0, 14     # x position
    li $a1, 4      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_M
    
    li $a0, 18      # x position
    li $a1, 4      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_E
    
   
    li $a0, 4     # x position
    li $a1, 12      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_E
    
    li $a0, 8     # x position
    li $a1, 12      # y position  
    li $a2, 5       # height
    li $a3, 0xff0000   # color
    jal draw_N
    
    li $a0, 13      # x position
    li $a1, 12      # y position  
    li $a2, 5      # height
    li $a3, 0xff0000   # color
    jal draw_0
    
    lw $ra, 0($sp) # pops off ra from stack
    addi $sp, $sp, 4 # moves stack pointer back to top
    jr $ra

flush_keyboard:
    # Clears the keyboard buffer by reading and discarding any pending input
    # No inputs or outputs
    # Uses: $t0, $t1
    
    lw $t0, ADDR_KBRD           # $t0 = keyboard base address
    
flush_keyboard_loop:
    lw $t1, 0($t0)              # $t1 = keyboard status (1 if key pressed)
    beq $t1, $zero, flush_keyboard_done  # If no key pressed, done
    lw $t1, 4($t0)              # Read the key value (and discard it)
    j flush_keyboard_loop       # Check again
    
flush_keyboard_done:
    jr $ra                      # Return
    
flag_all_blocks_in_play_area:
    # Flag ALL non-black, non-gray blocks in the play area
    # Called when a white match is detected
    # Uses: a0, a1, t0-t9, v0
    
    # Get start of play area
    lw $a0, play_map_start_x
    lw $a1, play_map_start_y
    jal go_to_coordinate
    move $a0, $v0               # a0 = start address
    
    lw $t6, play_map_length     # 6
    lw $t7, play_map_height     # 13
    lw $t2, gray                # gray color to skip
    
    li $t8, 0                   # column counter
flag_all_column_loop:
    bge $t8, $t7, flag_all_done
    li $t9, 0                   # row counter
    
flag_all_row_loop:
    bge $t9, $t6, flag_all_end_row
    
    lw $t4, 0($a0)              # Load color at position
    beq $t4, $zero, flag_all_skip    # Skip black
    beq $t4, $t2, flag_all_skip      # Skip gray border
    
    # Flag this block
    jal insert_match_flag       # a0 has the block address
    
flag_all_skip:
    addi $a0, $a0, 4            # Next pixel right
    addi $t9, $t9, 1
    j flag_all_row_loop
    
flag_all_end_row:
    addi $a0, $a0, -24          # Reset to left (-6*4)
    addi $a0, $a0, 128          # Move down one row
    addi $t8, $t8, 1
    j flag_all_column_loop
    
flag_all_done:
    j destory_and_drop
    
play_music:
    # Universal multi-track music player
    # All settings controlled by .data section
    # No inputs/outputs
    # Uses: t0-t9, a0-a3, s0
    
    addi $sp, $sp, -4
    sw $s0, 0($sp)
    
    # Check if it's time to play next note
    lw $t0, music_counter
    lw $t1, music_delay
    blt $t0, $t1, music_increment_counter
    
    # Reset counter
    sw $zero, music_counter
    
    # Get current note index
    lw $s0, music_index            # s0 = current position in song
    
    # ===== PLAY TRACK 1 =====
    lw $t9, track1_instrument
    bltz $t9, skip_track1          # Skip if instrument < 0
    
    la $t1, track1_notes
    add $t1, $t1, $s0
    lb $a0, 0($t1)                 # Note pitch
    lw $a1, track1_duration        # Duration
    lw $a2, track1_instrument      # Instrument
    lw $a3, track1_volume          # Volume
    li $v0, 31
    syscall
skip_track1:
    
    # ===== PLAY TRACK 2 =====
    lw $t9, track2_instrument
    bltz $t9, skip_track2
    
    la $t1, track2_notes
    add $t1, $t1, $s0
    lb $a0, 0($t1)
    lw $a1, track2_duration
    lw $a2, track2_instrument
    lw $a3, track2_volume
    li $v0, 31
    syscall
skip_track2:
    
    # ===== PLAY TRACK 3 =====
    lw $t9, track3_instrument
    bltz $t9, skip_track3
    
    la $t1, track3_notes
    add $t1, $t1, $s0
    lb $a0, 0($t1)
    lw $a1, track3_duration
    lw $a2, track3_instrument
    lw $a3, track3_volume
    li $v0, 31
    syscall
skip_track3:
    
    # ===== PLAY TRACK 4 (OPTIONAL) =====
    lw $t9, track4_instrument
    bltz $t9, skip_track4
    
    la $t1, track4_notes
    add $t1, $t1, $s0
    lb $a0, 0($t1)
    lw $a1, track4_duration
    lw $a2, track4_instrument
    lw $a3, track4_volume
    li $v0, 31
    syscall
skip_track4:
    
    # Move to next note
    addi $s0, $s0, 1
    lw $t8, music_length
    bge $s0, $t8, music_reset
    sw $s0, music_index
    j music_done
    
music_reset:
    sw $zero, music_index
    j music_done
    
music_increment_counter:
    addi $t0, $t0, 1
    sw $t0, music_counter
    
music_done:
    lw $s0, 0($sp)
    addi $sp, $sp, 4
    jr $ra
    
Exit:
li $v0, 10
syscall
