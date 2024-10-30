.include "constants.inc"
.include "header.inc"

.segment "ZEROPAGE"
high_byte: .res 1
low_byte: .res 1
card_counter: .res 1
maximum_cd: .res 1
maximum_player_cd: .res 1
high_byte_p: .res 1
low_byte_p: .res 1
card_counter_p: .res 1
position: .res 1
position_p: .res 1
pad1: .res 1
bet_ammount: .res 1
hundreds: .res 1
deci: .res 1
units: .res 1
cooldown_timer: .res 1
temp : .res 1



.export pad1

.segment "CODE"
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
  JSR read_controller1
  JSR update_bet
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
  STA maximum_cd
  LDA #$00
  STA maximum_player_cd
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

  ; Draw background in name tables
  LDA #$20
  STA $2006
  LDA #$00
  STA $2006
  JSR draw_background1
  JSR draw_background2
  JSR draw_background3
  JSR draw_background4

  ; --- Now load the card data into the second nametable ($2400) ---
  LDA #$24             ; High byte of $2400
  STA $2006
  LDA #$00             ; Low byte of $2400
  STA $2006

  JSR draw_card
  JSR draw_card_player

  LDA #$00
  STA bet_ammount
  LDA #$50      ; Load the tile value $50
  STA hundreds  ; Store into hundreds
  STA deci      ; Store into deci
  STA units     ; Store into units

.endproc

.import read_controller1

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
  JMP forever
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
; Loads starting position
  LDA high_byte
  STA PPUADDR
  LDA low_byte
  STA PPUADDR         

; Set registers to zero
  LDX #$00
  LDY #$00

  draw_card_row:
  ; Prints first two tiles
    LDA CardTiles, X
    STA PPUDATA
    INX

    LDA CardTiles, X 
    STA PPUDATA
    INX 

    INY               
    CPY #$03
    BEQ next_card  ; After printing last row, ends 

;   Sets PPUADDR to next row
    LDA high_byte
    STA PPUADDR
    LDA low_byte
    CLC
    ADC row_offset, Y    ; Adds the row offset to move down a row
    STA PPUADDR

    JMP draw_card_row    ; Repeats process
  

  next_card:
    ; Increment card counter
    INC maximum_cd
    INC card_counter
    LDA card_counter  ;Load card_counter to check value
    CMP #$08          ;Check if 8 cards have been drawn
    BEQ draw_next_cr
    LDA maximum_cd
    CMP #$0A
    BEQ end_draw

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


    JMP draw_card_row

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

    JMP draw_card_row

  end_draw:
    RTS
.endproc

.proc draw_card_player
; Loads starting position
  
  LDA high_byte_p
  STA PPUADDR
  LDA low_byte_p
  STA PPUADDR         

; Set registers to zero
  LDX #$00
  LDY #$00

  draw_card_row_p:
  ; Prints first two tiles
    LDA CardTiles2, X
    STA PPUDATA
    INX

    LDA CardTiles2, X 
    STA PPUDATA
    INX 

    INY               
    CPY #$03
    BEQ next_card_p  ; After printing last row, ends 

;   Sets PPUADDR to next row
    LDA high_byte_p
    STA PPUADDR
    LDA low_byte_p
    CLC
    ADC row_offset, Y    ; Adds the row offset to move down a row
    STA PPUADDR

    JMP draw_card_row_p    ; Repeats process
  

  next_card_p:
    ; Increment card counter
    INC maximum_player_cd
    INC card_counter_p
    LDA card_counter_p  ;Load card_counter to check value
    CMP #$08          ;Check if 8 cards have been drawn
    BEQ draw_next_cr
    LDA maximum_player_cd
    CMP #$0A
    BEQ end_draw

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


    JMP draw_card_row_p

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

    JMP draw_card_row_p

  end_draw:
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
    SPRITE_Y_POS   = 111        ; Y position for all sprites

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
  .byte $16, $17, $18, $19, $1A, $1B, $1C, $1D, $28, $29, $20, $21, $1C, $1D, $44, $45, $26, $27, $1C, $1D, $46, $47, $24, $25, $1C, $1D, $2E, $2F, $22, $23, $1C, $1D, $30, $31, $20, $21, $1C, $1D, $4C, $4D, $26, $27, $1C, $1D, $34, $35, $22, $23,$1C, $1D, $36, $37, $22, $23, $1C, $1D, $38, $39, $22, $23

CardTiles2:
  .byte $1C, $1D, $3A, $3B, $20, $21, $1C, $1D, $28, $29, $20, $21, $1C, $1D, $44, $45, $26, $27, $1C, $1D, $46, $47, $24, $25, $1C, $1D, $2E, $2F, $22, $23, $1C, $1D, $30, $31, $20, $21, $1C, $1D, $54, $55, $26, $27, $1C, $1D, $3C, $3D, $22, $23, $1C, $1D, $58, $59, $26, $27, $1C, $1D, $40, $41, $22, $23

row_offset:
  .byte $00, $20, $40  ;Offset for each row in a card (0, +32, +64 for y movement) 

column_offset:
  .byte $00, $03, $06, $09, $0C, $0F, $12, $15 ; Offsets for up to seven cards in a row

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