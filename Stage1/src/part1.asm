.include "constants.inc"
.include "header.inc"

.segment "ZEROPAGE"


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

  ; Draw background in name tables
  LDA #$20
  STA $2006
  LDA #$00
  STA $2006
  JSR draw_background1
  JSR draw_background2
  JSR draw_background3
  JSR draw_background4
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

  ; write sprite data
  LDX #$00
load_sprites: ;Shows sprites
  LDA sprites,X
  STA $0200,X
  INX
  CPX #$ff ;How many sprites it shows
  BNE load_sprites
    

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



.segment "VECTORS"
.addr nmi_handler, reset_handler, irq_handler

.segment "RODATA"
palettes:
.byte $0f, $1a, $2d, $30
.byte $0f, $11, $31, $30
.byte $0f, $11, $31, $30
.byte $0f, $19, $09, $30

.byte $0f, $1A, $2d, $30
.byte $0f, $19, $09, $30
.byte $0f, $19, $09, $30
.byte $0f, $19, $09, $30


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

sprites:
.segment "CHR"
.incbin "sprites.chr"