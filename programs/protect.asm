; Write-guard and reserved-opcode checks. Illegal encodings use .word so the
; assembler's own checks do not block them.
; Expect: PC=00c SP=fffe R1=fffc R2..R5=0 R7=0001 M[00]=0009
        JAL  1              ; R7 = 1
        ADDI R1, R0, 9
        SW   R1, 0(R0)      ; M[0] = 9
        .word 0x1E05        ; ADDI R7, R0, 5   -> R7 must stay 1
        .word 0x1C05        ; ADDI R6, R0, 5   -> SP must stay 0
        .word 0x2E00        ; LW   R7, 0(R0)   -> R7 must stay 1 (M[0]=9)
        ADDSP -4            ; SP = 0xFFFC
        ADDI R1, R6, 0      ; R1 = SP = 0xFFFC
        .word 0xCC00        ; POP R6  -> SP+1, no register changes
        .word 0xC000        ; POP R0  -> SP+1 only
        .word 0xE000        ; reserved -> NOP
        .word 0xF123        ; reserved -> NOP
done:   HALT
