.include "constants.inc"
.include "header.inc"

.segment "ZEROPAGE"
high_byte: .res 1
low_byte: .res 1
card_counter: .res 1
card_draw_dealer: .res 1
card_draw_player: .res 1
limit_card_dealer: .res 1
limit_card_player: .res 1
high_byte_p: .res 1
low_byte_p: .res 1
card_counter_p: .res 1
card_index_dealer: .res 1
card_index_player: .res 1
position: .res 1
position_p: .res 1
pad1:       .res 1    ; Holds the current state of the controller buttons
pad1_prev:  .res 1    ; Holds the previous state of the controller buttons
bet_ammount: .res 1
hundreds: .res 1
deci: .res 1
units: .res 1
cooldown_timer: .res 1
temp : .res 1
DrawnCards : .res 52        ; Tracks which cards have been drawn
RNG_SEED  :  .res 1         ; Random number generator seed
SelectedCard :.res 1        ; Holds the selected card

rng_seed: .res 1               ; RNG seed for the LFSR
drawn_cards: .res 52           ; Array to track drawn cards (52 bytes)
drawn_cards_dealer: .res 52           ; Array to track drawn cards (52 bytes)

drawn_counter: .res 1          ; Counter for the number of drawn cards
frame_counter: .res 1

temp_value: .res 1    ; Temporary storage for the original value
result: .res 1        ; Result of the multiplication
set1: .res 1 ; Use to check what card set to use (range 0-25 or 26-51)

TensDigit: .res 1
UnitsDigit: .res 1
CardValue: .res 1
TotalCardValue: .res 1
TotalCardValue1: .res 1




.exportzp pad1

.segment "CODE"
.import read_controller1
.proc irq_handler
  RTI
.endproc

.proc nmi_handler

  LDA #$00
  STA OAMADDR
  LDA #$02
  STA OAMDMA
  LDA #$00
  
  STA $2005
  STA $2005

  JSR draw_bet

  INC frame_counter
  ; Read controller state
  JSR read_controller1  ; Calls routine to read buttons into pad1

  ; Check for button presses
  JSR check_buttons
  JSR update_bet
  jsr DrawTotalCardValue
  JSR DrawTotalCardValueDealer



  RTI

.endproc

.proc reset_handler
  SEI
  CLD
  LDX #$40
  STX $4017
  LDX #$FF
  TXS
  INX
  STX $2000
  STX $2001
  STX $4010
  BIT $2002
  
vblankwait:
  BIT $2002
  BPL vblankwait

  ; Initialize OAM
  LDX #$00
  LDA #$FF
clear_oam:
  STA $0200,X
  INX
  INX
  INX
  INX
  BNE clear_oam

  ; Wait for second VBlank
vblankwait2:
  BIT $2002
  BPL vblankwait2

  ; Enable NMI on VBlank
  LDA #%10000000    ; Set bit 7 to enable NMI on VBlank
  STA $2000

  LDA #$24
  STA high_byte
  LDA #$A4
  STA low_byte
  LDA #$00
  STA card_counter
  LDA #$00
  STA card_draw_dealer
  LDA #$00
  STA card_draw_player
  LDA #$26
  STA high_byte_p
  LDA #$24
  STA low_byte_p
  LDA #$00
  STA card_counter_p
  LDA #$A4
  STA position
  LDA #$24
  STA position_p
  LDA #%00000001
  STA pad1
  LDA #$00
  STA pad1_prev
  LDA #$00
  STA card_index_dealer
  LDA #$00
  STA card_index_player
  LDA #$00
  STA limit_card_dealer
  LDA #$00
  STA limit_card_player
  LDA #$00
  STA set1

  ; Draw background in name tables
  LDA #$20
  STA $2006
  LDA #$00
  STA $2006
  JSR draw_background1
  JSR draw_background2
  JSR draw_background3
  JSR draw_background4

  JSR ResetCards

.endproc

.proc main
  ; write a palette
  LDX PPUSTATUS
  LDX #$3f
  STX PPUADDR
  LDX #$00
  STX PPUADDR
load_palettes:
  LDA palettes,X
  STA PPUDATA
  INX
  CPX #$20
  BNE load_palettes
    
vblankwait:       ; wait for another vblank before continuing
  BIT PPUSTATUS
  BPL vblankwait

  LDA #%10010000  ; turn on NMIs, sprites use first pattern table
  STA PPUCTRL
  LDA #%00011110  ; turn on screen
  STA PPUMASK

forever:
; Check if SELECT button is pressed
    LDA CONTROLLER1          ; Load controller input
    AND #%00100000           ; Mask for SELECT button
    BEQ No_Select_Press      ; Branch if SELECT is not pressed

; Jump to reset_mri to handle reset actions
    JSR reset_handler            ; Jump to subroutine that resets the screen and deletes cards

No_Select_Press:
    ; Continue with the rest of the game loop
  JMP forever
.endproc

.proc check_buttons
    ; --- Now load the card data into the second nametable ($2400) ---
    LDA #$24             ; High byte of $2400
    STA $2006
    LDA #$00             ; Low byte of $2400
    STA $2006

    ; Step 1: Load current controller state
    LDA pad1

    ; Check if "A" button was just pressed (transition from 0 to 1)
    AND #BTN_A
    BEQ check_b                   ; If "A" is not pressed, skip to check "B"
    LDA pad1_prev                 ; Load previous state
    AND #BTN_A
    BNE check_b                   ; If "A" was already pressed in the last frame, skip
    JSR NextCardDealer                  ; Get the next card index
    LDA card_index_dealer         ; Load the card index for the player
    CMP #27                       ; Check if card_index_player > 27
    BCC NoSubtract                ; If not, skip subtraction
    SBC #27                       ; Subtract 27 from card_index_player
    STA card_index_dealer         ; Store the updated value back
    LDA #$01
    STA set1
    LDA card_index_dealer
    STA card_index_player

NoSubtract:
    JSR MultiplyBy6               ; Multiply card_index_player by 6
    JSR draw_card                 ; Call draw_card routine for dealer               ; Call draw_card routine for dealer

check_b:
    LDA pad1                      ; Reload current controller state

    ; Check if "B" button was just pressed (transition from 0 to 1)
    AND #BTN_B
    BEQ end_buttons               ; If "B" is not pressed, skip to end
    LDA pad1_prev                 ; Load previous state
    AND #BTN_B
    BNE end_buttons               ; If "B" was already pressed in the last frame, skip
    JSR NextCard                  ; Get the next card index
    LDA card_index_player         ; Load the card index for the player
    CMP #27                       ; Check if card_index_player > 27
    BCC NoSubtract_p                ; If not, skip subtraction
    SBC #27                       ; Subtract 27 from card_index_player
    STA card_index_player         ; Store the updated value back
    LDA #$01
    STA set1

NoSubtract_p:
    JSR MultiplyBy6               ; Multiply card_index_player by 6
    JSR draw_card_player          ; Call draw_card_player routine for player

end_buttons:
    ; Step 2: Update pad1_prev to the current state for the next frame
    LDA pad1
    STA pad1_prev
    RTS
.endproc



.proc  draw_background1
    LDX #$00                     ; X register = 0 (loop index)

TileLoop1:
    LDA TileMap, X               ; Load the tile at the current index (no offset)
    STA $2007                     ; Write the tile index to PPU

    INX                           ; Increment X to move to the next tile in the tilemap
    CPX #$00                      ; Check if we've wrapped around
    BEQ EndLoop1                 ; If wrapped around, exit the loop

    JMP TileLoop1                ; Repeat the loop to write the next tile

EndLoop1:
    RTS                           ; Return from subroutine
.endproc

.proc  draw_background2
    LDX #$00                     ; X register = 0 (loop index)

TileLoop2:
    LDA TileMap + $0100, X       ; Load the tile at the current index with +256 offset
    STA $2007                     ; Write the tile index to PPU

    INX                           ; Increment X to move to the next tile in the tilemap
    CPX #$00                      ; Check if we've wrapped around
    BEQ EndLoop2                 ; If wrapped around, exit the loop

    JMP TileLoop2                ; Repeat the loop to write the next tile

EndLoop2:
    RTS                           ; Return from subroutine
.endproc

.proc  draw_background3
    LDX #$00                     ; X register = 0 (loop index)

TileLoop3:
    LDA TileMap + $0200, X       ; Load the tile at the current index with +512 offset
    STA $2007                     ; Write the tile index to PPU

    INX                           ; Increment X to move to the next tile in the tilemap
    CPX #$00                      ; Check if we've wrapped around
    BEQ EndLoop3                 ; If wrapped around, exit the loop

    JMP TileLoop3                ; Repeat the loop to write the next tile

EndLoop3:
    RTS                           ; Return from subroutine
.endproc

.proc  draw_background4
    LDX #$00                     ; X register = 0 (loop index)

TileLoop4:
    LDA TileMap + $0300, X       ; Load the tile at the current index with +768 offset
    STA $2007                     ; Write the tile index to PPU

    INX                           ; Increment X to move to the next tile in the tilemap
    CPX #$00                      ; Check if we've wrapped around
    BEQ EndLoop4                 ; If wrapped around, exit the loop

    JMP TileLoop4                ; Repeat the loop to write the next tile

EndLoop4:
    RTS                           ; Return from subroutine
.endproc


.proc draw_card
  LDA #$0b
  CMP limit_card_dealer
  BEQ end_draw

; Loads starting position
  LDA high_byte
  STA PPUADDR
  LDA low_byte
  STA PPUADDR         

  LDX card_index_dealer ;Loads card index into x
  LDY #$00 ; sets y register to zero

  draw_card_row:
    ; Check if set1 equals 1 to choose between card sets
    LDA set1            ; Load the value of set1
    CMP #$01            ; Compare set1 with 1
    BNE first_set       ; If set1 is not 1, branch to use CardTiles

    ; Use CardTiles2
    LDA CardTiles2, X
    STA PPUDATA
    INX

    LDA CardTiles2, X
    STA PPUDATA
    INX
    JMP continue_row

first_set:
    ; Use CardTiles
    LDA CardTiles, X
    STA PPUDATA
    INX

    LDA CardTiles, X
    STA PPUDATA
    INX

continue_row:
    INY               
    CPY #$03
    BEQ next_card       ; After printing last row, ends 

    ; Sets PPUADDR to next row
    LDA high_byte
    STA PPUADDR
    LDA low_byte
    CLC
    ADC row_offset, Y   ; Adds the row offset to move down a row
    STA PPUADDR

    JMP draw_card_row   ; Repeats process
  

  next_card:
    LDA #$00
    STA set1
    ; Increment card counter
    INC card_draw_dealer
    INC limit_card_dealer
    INC card_counter
    LDA card_counter  ;Load card_counter to check value
    CMP #$08          ;Check if 8 cards have been drawn
    BEQ draw_next_cr
    LDA card_draw_dealer
    CMP #$01
    BEQ end_draw

    draw_next_cr:
    LDA #$00
    STA card_counter
    LDA #$21
    STA high_byte
    LDA #$24
    STA low_byte
    LDA #$24
    STA position
    LDY #$00
    LDA high_byte
    STA PPUADDR
    LDA low_byte
    STA PPUADDR

    JMP end_draw

  end_draw:
    LDA #$00
    STA card_draw_dealer
    ; Reset low_byte to original position
    LDA position
    STA low_byte

    ; Adds column offset to draw next card
    LDA low_byte
    LDY card_counter
    CLC
    ADC column_offset, Y
    STA low_byte
    LDA high_byte
    STA PPUADDR
    LDA low_byte
    STA PPUADDR

    ; Reset Y register for new card row positioning
    LDY #$00
    STX card_index_dealer
    RTS
.endproc

.proc draw_card_player
  
  LDA #$0b
  CMP limit_card_player
  BEQ end_draw

; Loads starting position
  LDA high_byte_p
  STA PPUADDR
  LDA low_byte_p
  STA PPUADDR         

; Set registers to zero
  LDX card_index_player
  LDY #$00

  draw_card_row_p:
    ; Check if set1 equals 1 to choose between card sets
    LDA set1            ; Load the value of set1
    CMP #$01            ; Compare set1 with 1
    BNE first_set_p       ; If set1 is not 1, branch to use CardTiles

    ; Use CardTiles2
    LDA CardTiles2, X
    STA PPUDATA
    INX

    LDA CardTiles2, X
    STA PPUDATA
    INX
    JMP continue_row_p

first_set_p:
    ; Use CardTiles
    LDA CardTiles, X
    STA PPUDATA
    INX

    LDA CardTiles, X
    STA PPUDATA
    INX

continue_row_p:
    INY               
    CPY #$03
    BEQ next_card_p       ; After printing last row, ends 

    ; Sets PPUADDR to next row
    LDA high_byte_p
    STA PPUADDR
    LDA low_byte_p
    CLC
    ADC row_offset, Y   ; Adds the row offset to move down a row
    STA PPUADDR

    JMP draw_card_row_p   ; Repeats process
  

  next_card_p:
    LDA #$00
    STA set1
    ; Increment card counter
    INC card_draw_player
    INC limit_card_player
    INC card_counter_p
    LDA card_counter_p  ;Load card_counter to check value
    CMP #$08          ;Check if 8 cards have been drawn
    BEQ draw_next_cr
    LDA card_draw_player
    CMP #$01
    BEQ end_draw

    draw_next_cr:
    LDA #$00
    STA card_counter_p
    LDA #$26
    STA high_byte_p
    LDA #$A4
    STA low_byte_p
    LDA #$A4
    STA position_p
    LDY #$00
    LDA high_byte_p
    STA PPUADDR
    LDA low_byte_p
    STA PPUADDR

    JMP end_draw

  end_draw:
    LDA #$00
    STA card_draw_player
    ; Reset low_byte to original position
    LDA position_p
    STA low_byte_p

    ; Adds column offset to draw next card
    LDA low_byte_p
    LDY card_counter_p
    CLC
    ADC column_offset, Y
    STA low_byte_p
    LDA high_byte_p
    STA PPUADDR
    LDA low_byte_p
    STA PPUADDR

    ; Reset Y register for new card row positioning
    LDY #$00
    STX card_index_player
    RTS
.endproc

.proc update_bet
  PHP                   ; Save processor flags
  PHA                   ; Save accumulator
  TXA
  PHA                   ; Save X register
  TYA
  PHA                   ; Save Y register
  ; Constants for minimum and maximum bets
  MIN_BET = 0
  MAX_BET = 40         ; Set maximum bet to 45
  ; Cooldown timer
  LDX cooldown_timer
  CPX #10               ; Check if enough time has passed (10 frames)
  BNE done_checking     ; If not enough time has passed, finish
  ; Reset the cooldown timer
  LDX #0
  STX cooldown_timer
  ; Check if UP is released to increase the bet
  LDA pad1
  AND #BTN_UP
  BEQ check_down        ; If UP is not pressed (released), check DOWN
  ; Increment the bet amount on button release
  LDA bet_ammount
  CLC
  ADC #5
  CMP #MAX_BET
  BCC store_increase    ; If bet is within limit, store it
  LDA #MAX_BET          ; Otherwise, set it to maximum
store_increase:
  STA bet_ammount
check_down:
  ; Check if DOWN is released to decrease the bet
  LDA pad1
  AND #BTN_DOWN
  BEQ done_checking     ; If DOWN is not pressed (released), finish
  ; Decrement the bet amount on button release
  LDA bet_ammount
  SEC
  SBC #5
  ; Ensure bet doesn't go below MIN_BET
  BCS store_decrease    ; If bet is within limit, store it
  LDA #MIN_BET          ; Otherwise, set it to minimum
store_decrease:
  STA bet_ammount
done_checking:
  ; Increment the cooldown timer
  INC cooldown_timer
  ; Ensure the cooldown timer doesn't exceed 10
  LDX cooldown_timer
  CPX #10
  BCC end               ; If less than 10, skip the reset
  LDX #10               ; Set it to maximum of 10
  STX cooldown_timer
end:
  ; Update digit tiles based on bet amount
  LDA bet_ammount
  ; Check bet amount using ranges instead of exact values
  CMP #0
  BEQ display_zero
  CMP #5
  BEQ display_five
  CMP #10
  BEQ display_ten
  CMP #15
  BEQ display_fifteen
  CMP #20
  BEQ display_twenty
  CMP #25
  BEQ display_twentyfive
  CMP #30
  BEQ display_thirty
  CMP #35
  BEQ display_thirtyfive
  CMP #40
  BEQ display_forty
  JMP done              ; Fallback to default if no matches found
display_zero:
  LDA #$50              ; Tile for '0'
  STA hundreds
  STA deci
  STA units
  JMP done
display_five:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$50              ; Tile for '0' in tens place
  STA deci
  LDA #$55              ; Tile for '5' in units place
  STA units
  JMP done
display_ten:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$51              ; Tile for '1' in tens place
  STA deci
  LDA #$50              ; Tile for '0' in units place
  STA units
  JMP done
display_fifteen:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$51              ; Tile for '1' in tens place
  STA deci
  LDA #$55              ; Tile for '5' in units place
  STA units
  JMP done
display_twenty:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$52              ; Tile for '2' in tens place
  STA deci
  LDA #$50              ; Tile for '0' in units place
  STA units
  JMP done
display_twentyfive:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$52              ; Tile for '2' in tens place
  STA deci
  LDA #$55              ; Tile for '5' in units place
  STA units
  JMP done
display_thirty:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$53              ; Tile for '3' in tens place
  STA deci
  LDA #$50              ; Tile for '0' in units place
  STA units
  JMP done
display_thirtyfive:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$53              ; Tile for '3' in tens place
  STA deci
  LDA #$55              ; Tile for '5' in units place
  STA units
  JMP done
display_forty:
  LDA #$50              ; Tile for '0' in hundreds place
  STA hundreds
  LDA #$54              ; Tile for '4' in tens place
  STA deci
  LDA #$50              ; Tile for '0' in units place
  STA units
  JMP done
done:
  PLA                   ; Restore Y register
  TAY
  PLA                   ; Restore X register
  TAX
  PLA                   ; Restore accumulator
  PLP                   ; Restore processor flags
  RTS                   ; Return from subroutine
.endproc

.proc draw_bet
    ; Define positions for each digit's sprite
    SPRITE_X_POS_1 = 215        ; X position for units
    SPRITE_X_POS_2 = 222        ; X position for tens
    SPRITE_X_POS_3 = 229        ; X position for hundreds
    SPRITE_Y_POS   = 109        ; Y position for all sprites
    ; Load sprite data into OAM
    ; Hundreds sprite
    LDA #SPRITE_Y_POS          ; Set Y position
    STA $0200                   ; OAM address for sprite Y position
    LDA #SPRITE_X_POS_1         ; X position for sprite 1
    STA $0203                   ; OAM address for sprite X position
    LDA hundreds                   ; Tile ID for sprite 1 (units digit)
    STA $0201                   ; OAM address for tile ID
    LDA #$00                    ; Set attribute for sprite 1 (palette, flip)
    STA $0202                   ; OAM address for attributes
    ; Tens sprite (deci)
    LDA #SPRITE_Y_POS          ; Set Y position
    STA $0204                   ; OAM address for sprite Y position
    LDA #SPRITE_X_POS_2         ; X position for sprite 2
    STA $0207                   ; OAM address for sprite X position
    LDA deci                    ; Tile ID for sprite 2 (deci digit)
    STA $0205                   ; OAM address for tile ID
    LDA #$00                    ; Set attribute for sprite 2
    STA $0206                   ; OAM address for attributes
    ; Units sprite
    LDA #SPRITE_Y_POS          ; Set Y position
    STA $0208                   ; OAM address for sprite Y position
    LDA #SPRITE_X_POS_3         ; X position for sprite 3
    STA $020B                   ; OAM address for sprite X position
    LDA units                ; Tile ID for sprite 3 (hundreds digit)
    STA $0209                   ; OAM address for tile ID
    LDA #$00                    ; Set attribute for sprite 3
    STA $020A                   ; OAM address for attributes
    RTS                         ; Return from subroutine
.endproc

.proc ResetCards
    LDX #$00
ResetLoop:
    LDA #$00
    STA drawn_cards, X
    INX
    CPX #52
    BNE ResetLoop

    ; Combine frame counter and player input for seed
    LDA #$01                 ; Load fixed value
    EOR frame_counter        ; XOR with frame counter
    EOR CONTROLLER1                ; XOR with controller input (adds randomness)
    STA rng_seed             ; Set as RNG seed

    ; Reset the drawn counter
    LDA #$00
    STA drawn_counter
    RTS
.endproc


.proc GenerateRNG
    LDA rng_seed
    ROR                     ; Rotate right to mix bits
    EOR frame_counter        ; XOR with frame counter for more variability
    ADC #$07                ; Add a small increment for randomness
    STA rng_seed
    RTS
.endproc

.proc RandomCard
RandomCardLoop:
    JSR GenerateRNG            ; Generate a new RNG value
    LDA rng_seed
    AND #$3F                   ; Limit value to 0–63 (6-bit mask for wider range)
    CMP #52                   ; Check if value is within 0–52
    BCC ValidCard              ; If valid (0–52), continue
    JMP RandomCardLoop         ; Otherwise, generate again

ValidCard:
    STA SelectedCard           ; Store the valid card index
    RTS                        ; Return
.endproc


.proc NextCard
    LDA drawn_counter          ; Check if all 52 cards are drawn
    CMP #52
    BEQ AllCardsDrawn          ; If all cards are drawn, handle appropriately

NextCardLoop:
    JSR RandomCard             ; Generate a random card index
    LDA SelectedCard           ; Load the selected card index
    TAX                        ; Transfer to X for indexing
    LDA drawn_cards, X         ; Check if the card is marked as drawn
    BEQ MarkCard               ; If not drawn, proceed to mark it

    JMP NextCardLoop           ; Otherwise, try again

MarkCard:
    LDA #$01                   ; Mark card as drawn
    STA drawn_cards, X         ; Store in drawn_cards array
    INC drawn_counter          ; Increment the drawn counter
    LDA SelectedCard
    STA card_index_player       ; Store the result for player
    STA card_index_dealer
    RTS                        ; Return

AllCardsDrawn:
    ; Handle the case where all cards are drawn (e.g., shuffle/reset)
    RTS                        ; For now, just return
.endproc

.proc NextCardDealer
    LDA drawn_counter          ; Check if all 52 cards are drawn
    CMP #52
    BEQ AllCardsDrawn          ; If all cards are drawn, handle appropriately

NextCardLoop:
    JSR RandomCard             ; Generate a random card index
    LDA SelectedCard           ; Load the selected card index
    TAX                        ; Transfer to X for indexing
    LDA drawn_cards, X         ; Check if the card is marked as drawn
    BEQ MarkCard               ; If not drawn, proceed to mark it

    JMP NextCardLoop           ; Otherwise, try again

MarkCard:
    LDA #$01                   ; Mark card as drawn
    STA drawn_cards, X         ; Store in drawn_cards array
    INC drawn_counter          ; Increment the drawn counter
    LDA #$01                   ; Mark card as drawn
    STA drawn_cards_dealer, X         ; Store in drawn_cards array
    LDA SelectedCard
    STA card_index_player       ; Store the result for player
    STA card_index_dealer
    RTS                        ; Return

AllCardsDrawn:
    ; Handle the case where all cards are drawn (e.g., shuffle/reset)
    RTS                        ; For now, just return
.endproc

.proc MultiplyBy6
    LDA card_index_player    ; Load the random number
    STA temp_value           ; Store it temporarily

    ; Multiply by 4 (left shift by 2)
    ASL                      ; Shift left once (x2)
    ASL                      ; Shift left again (x4)
    STA result               ; Store the result (Value * 4)

    ; Multiply by 2 (left shift by 1)
    LDA temp_value           ; Reload the original value
    ASL                      ; Shift left once (x2)

    ; Add (Value * 4) + (Value * 2)
    CLC                      ; Clear carry before addition
    ADC result               ; Add (Value * 4) to (Value * 2)
    STA result               ; Store the final result
    LDA result
    STA card_index_player
    STA card_index_dealer

    RTS                      ; Return with result in "result"
.endproc

; MapCardToValue: Maps the SelectedCard (1–52) to CardValue based on poker rules
.proc MapCardToValue
    LDA SelectedCard          ; Load the selected card value (1–52)

CheckRange1To13:
    CMP #14                   ; Compare if card is greater than 13
    BCC AssignValue           ; If less than 14, it's in range 1–13
    SEC                       ; Set carry for subtraction
    SBC #13                   ; Subtract 13
    JMP CheckRange1To13       ; Repeat until in range 1–13

AssignValue:
    ; Assign poker values: Ace = 1, 2–10 = face value, Jack/Queen/King = 10
    CMP #2
    BEQ CardAce
    CMP #3
    BEQ Card2
    CMP #4
    BEQ Card3
    CMP #5
    BEQ Card4
    CMP #6
    BEQ Card5
    CMP #7
    BEQ Card6
    CMP #8
    BEQ Card7
    CMP #9
    BEQ Card8
    CMP #10
    BEQ Card9
    CMP #11
    BEQ Card10
    CMP #12
    BEQ CardFace              ; Jack
    CMP #13
    BEQ CardFace              ; Queen
    CMP #1
    BEQ CardFace              ; King

DefaultCard:
    LDA #0                    ; Default value (error case)
    STA CardValue
    RTS

CardAce:
    LDA #1                    ; Ace = 1
    STA CardValue
    RTS

Card2:
    LDA #2
    STA CardValue
    RTS

Card3:
    LDA #3
    STA CardValue
    RTS

Card4:
    LDA #4
    STA CardValue
    RTS

Card5:
    LDA #5
    STA CardValue
    RTS

Card6:
    LDA #6
    STA CardValue
    RTS

Card7:
    LDA #7
    STA CardValue
    RTS

Card8:
    LDA #8
    STA CardValue
    RTS

Card9:
    LDA #9
    STA CardValue
    RTS

Card10:
    LDA #10
    STA CardValue
    RTS

CardFace:
    LDA #10                   ; Jack, Queen, King = 10
    STA CardValue
    RTS
.endproc

.proc AccumulateCardValues
    LDX #0                    ; Start at the beginning of the array
    LDA #0                    ; Initialize the total value to 0
    STA TotalCardValue

AccumulateLoop:
    LDA drawn_cards, X         ; Check if the current card is marked as drawn
    BEQ SkipCard               ; Skip if the card isn't drawn
    LDA drawn_cards_dealer, X  ; Check if the card is drawn by the dealer
    BNE SkipCard               ; Skip if it is marked as drawn by the dealer

    ; Map the card to its poker value
    TXA                        ; Transfer index to A (0–51)
    CLC
    ADC #1                     ; Adjust to 1–52 range
    STA SelectedCard           ; Set as SelectedCard
    JSR MapCardToValue         ; Get poker value in CardValue

    ; Add the value of the card to the total
    LDA CardValue
    CLC                        ; Clear carry for addition
    ADC TotalCardValue         ; Add to the total value
    STA TotalCardValue         ; Update the total

SkipCard:
    INX                        ; Move to the next card
    CPX #52                    ; Check if we've processed all 52 cards
    BNE AccumulateLoop         ; If not, continue looping

    RTS                        ; Return with TotalCardValue updated
.endproc

.proc AccumulateCardValuesDealer
    LDX #0                    ; Start at the beginning of the array
    LDA #0                    ; Initialize the total value to 0
    STA TotalCardValue1

AccumulateLoop:
    LDA drawn_cards_dealer, X         ; Check if the current card is marked as drawn
    BEQ SkipCard               ; Skip if the card isn't drawn

    ; Map the card to its poker value
    TXA                        ; Transfer index to A (0–51)
    CLC
    ADC #1                     ; Adjust to 1–52 range
    STA SelectedCard           ; Set as SelectedCard
    JSR MapCardToValue         ; Get poker value in CardValue

    ; Add the value of the card to the total
    LDA CardValue
    CLC                        ; Clear carry for addition
    ADC TotalCardValue1         ; Add to the total value
    STA TotalCardValue1         ; Update the total

SkipCard:
    INX                        ; Move to the next card
    CPX #52                    ; Check if we've processed all 52 cards
    BNE AccumulateLoop         ; If not, continue looping

    RTS                        ; Return with TotalCardValue updated
.endproc

; Update DrawCardValue to display TotalCardValue
.proc DrawTotalCardValue
    JSR AccumulateCardValues  ; Update TotalCardValue

    ; Extract tens and units from TotalCardValue
    LDA TotalCardValue
    LDX #0                    ; Start with tens = 0
DivideBy10:
    CMP #10
    BCC StoreUnits            ; If less than 10, we're done dividing
    SEC
    SBC #10
    INX                       ; Increment X (tens digit)
    JMP DivideBy10

StoreUnits:
    STA UnitsDigit            ; Store the remainder (units digit)
    STX TensDigit             ; Store the quotient (tens digit)

    ; Draw tens digit sprite
    LDA #109                  ; Y position for both digits
    STA $0210                 ; Set OAM Y position for tens digit
    LDA #65                   ; X position for tens digit
    STA $0213                 ; Set OAM X position for tens digit
    LDX TensDigit             ; Load tens digit
    LDA number_tile_table, X  ; Get tile for tens
    STA $0211                 ; Set OAM tile for tens digit

    ; Draw units digit sprite
    LDA #109                  ; Y position for both digits
    STA $0214                 ; Set OAM Y position for units digit
    LDA #72                   ; X position for units digit
    STA $0217                 ; Set OAM X position for units digit
    LDX UnitsDigit            ; Load units digit
    LDA number_tile_table, X  ; Get tile for units
    STA $0215                 ; Set OAM tile for units digit

    RTS
.endproc

; Update DrawCardValue to display TotalCardValue
.proc DrawTotalCardValueDealer
    JSR AccumulateCardValuesDealer  ; Update TotalCardValue

    ; Extract tens and units from TotalCardValue
    LDA TotalCardValue1
    LDX #0                    ; Start with tens = 0
DivideBy10:
    CMP #10
    BCC StoreUnits            ; If less than 10, we're done dividing
    SEC
    SBC #10
    INX                       ; Increment X (tens digit)
    JMP DivideBy10

StoreUnits:
    STA UnitsDigit            ; Store the remainder (units digit)
    STX TensDigit             ; Store the quotient (tens digit)

    ; Draw tens digit sprite
    LDA #13                  ; Y position for both digits
    STA $0220                 ; Set OAM Y position for tens digit
    LDA #65                   ; X position for tens digit
    STA $0223                 ; Set OAM X position for tens digit
    LDX TensDigit             ; Load tens digit
    LDA number_tile_table, X  ; Get tile for tens
    STA $0221                 ; Set OAM tile for tens digit

    ; Draw units digit sprite
    LDA #13                  ; Y position for both digits
    STA $0224                 ; Set OAM Y position for units digit
    LDA #72                   ; X position for units digit
    STA $0227                 ; Set OAM X position for units digit
    LDX UnitsDigit            ; Load units digit
    LDA number_tile_table, X  ; Get tile for units
    STA $0225                 ; Set OAM tile for units digit

    RTS
.endproc

.segment "VECTORS"
.addr nmi_handler, reset_handler, irq_handler

.segment "RODATA"
palettes:
.byte $0f, $1a, $2d, $30
.byte $0f, $11, $31, $30
.byte $0f, $11, $31, $30
.byte $0f, $19, $15, $30

.byte $0f, $1A, $2d, $30
.byte $0f, $19, $15, $30
.byte $0f, $19, $15, $30
.byte $0f, $19, $15, $30

CardTiles:
  .byte $16, $17, $18, $19, $1A, $1B, $1C, $1D, $42, $43, $26, $27, $1C, $1D, $44, $45, $26, $27, $1C, $1D, $46, $47, $26, $27, $1C, $1D, $48, $49, $26, $27, $1C, $1D, $4A, $4B, $26, $27, $1C, $1D, $4C, $4D, $26, $27, $1C, $1D, $4E, $4F, $26, $27, $1C, $1D, $50, $51, $26, $27, $1C, $1D, $52, $53, $26, $27, $1C, $1D, $54, $55, $26, $27, $1C, $1D, $56, $57, $26, $27, $1C, $1D, $58, $59, $26, $27, $1C, $1D, $5A, $5B, $26, $27
  .byte $1C, $1D, $42, $43, $24, $25, $1C, $1D, $44, $45, $24, $25, $1C, $1D, $46, $47, $24, $25, $1C, $1D, $48, $49, $24, $25, $1C, $1D, $4A, $4B, $24, $25, $1C, $1D, $4C, $4D, $24, $25, $1C, $1D, $4E, $4F, $24, $25, $1C, $1D, $50, $51, $24, $25, $1C, $1D, $52, $53, $24, $25, $1C, $1D, $54, $55, $24, $25, $1C, $1D, $56, $57, $24, $25, $1C, $1D, $58, $59, $24, $25, $1C, $1D, $5A, $5B, $24, $25

CardTiles2:
  .byte $1C, $1D, $28, $29, $22, $23, $1C, $1D, $2A, $2B, $22, $23, $1C, $1D, $2C, $2D, $22, $23, $1C, $1D, $2E, $2F, $22, $23, $1C, $1D, $30, $31, $22, $23, $1C, $1D, $32, $33, $22, $23, $1C, $1D, $34, $35, $22, $23, $1C, $1D, $36, $37, $22, $23, $1C, $1D, $38, $39, $22, $23, $1C, $1D, $3A, $3B, $22, $23, $1C, $1D, $3C, $3D, $22, $23, $1C, $1D, $3E, $3F, $22, $23, $1C, $1D, $40, $41, $22, $23
  .byte $1C, $1D, $28, $29, $20, $21, $1C, $1D, $2A, $2B, $20, $21, $1C, $1D, $2C, $2D, $20, $21, $1C, $1D, $2E, $2F, $20, $21, $1C, $1D, $30, $31, $20, $21, $1C, $1D, $32, $33, $20, $21, $1C, $1D, $34, $35, $20, $21, $1C, $1D, $36, $37, $20, $21, $1C, $1D, $38, $39, $20, $21, $1C, $1D, $3A, $3B, $20, $21, $1C, $1D, $3C, $3D, $20, $21, $1C, $1D, $3E, $3F, $20, $21, $1C, $1D, $40, $41, $20, $21

row_offset:
  .byte $00, $20, $40  ;Offset for each row in a card (0, +32, +64 for y movement) 

column_offset:
  .byte $00, $03, $06, $09, $0C, $0F, $12, $15 ; Offsets for up to seven cards in a row

number_tile_table:
  .byte $50, $51, $52, $53, $54, $55, $56, $57, $58, $59




TileMap:
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01,$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01,$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
  .byte $01, $07, $08, $04, $0c, $08, $10, $14, $01, $01, $01, $01, $01, $01, $01, $01,$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
  .byte $01, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $01
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $06, $04, $11, $09, $14, $01, $01, $01, $01, $01
  .byte $01, $0f, $0c, $04, $15, $08, $10, $14, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $05, $0a, $07, $14, $01, $01, $01, $01, $01
  .byte $01, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $01
  .byte $01, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $02, $01
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $04, $0c, $08, $0b, $04, $0d, $07, $10, $0e
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $0e, $10, $0c, $04, $0d, $07, $0e
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01,$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01
  .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01,$01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01

sprites:
.segment "CHR"
.incbin "sprites.chr"