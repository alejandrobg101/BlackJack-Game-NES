.include "constants.inc"
.segment "ZEROPAGE"

.export draw_background

.proc draw_background
LoadBackground:

    LDX #$00                  ; X register = 0 (will be our index for the loop)
    LDY #$00                  ; Y register = 0 (will help for counting)

    ; Set PPU to start writing to the name table ($2000, top-left corner)
    LDA #$20                  ; High byte of PPU address (name table 0)
    STA $2006                 ; Write high byte of address
    LDA #$00                  ; Low byte (start at address $2000)
    STA $2006                 ; Write low byte of address

TileLoop:
    ; Load a tile index from the tilemap
    LDA TileMap, X            ; Load the tile at the current index (X)
    STA $2007                 ; Write the tile index to PPU (current name table position)

    INX                       ; Increment X to move to the next tile in the tilemap
    CPX #$00                  ; Check if we've wrapped around (for 32x32 grid, X will roll over)
    BEQ EndLoop               ; If X wrapped around (all 32x32 tiles written), exit the loop

    JMP TileLoop              ; Repeat the loop to write the next tile

EndLoop:
    RTS                       ; Return from subroutine


.endproc