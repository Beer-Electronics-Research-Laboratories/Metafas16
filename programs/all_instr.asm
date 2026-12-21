; Uses every instruction and every pseudo-instruction at least once.
; R1 = running checksum, R2..R5 scratch. Checksum is stored to M[0].
        CLR  R1
        LI   R2, 0x1234
        LI   R3, 0x00F7
        ADD  R4, R2, R3
        ADD  R1, R1, R4
        SUB  R4, R2, R3
        ADD  R1, R1, R4
        AND  R4, R2, R3
        ADD  R1, R1, R4
        OR   R4, R2, R3
        ADD  R1, R1, R4
        XOR  R4, R2, R3
        ADD  R1, R1, R4
        SLT  R4, R3, R2          ; 1
        ADD  R1, R1, R4
        NEG  R5, R3              ; -247
        SLT  R4, R5, R3          ; signed: 1
        ADD  R1, R1, R4
        LI   R3, 4
        SLL  R4, R2, R3          ; 0x2340
        ADD  R1, R1, R4
        SRL  R4, R2, R3          ; 0x0123
        ADD  R1, R1, R4
        ADDI R4, R2, -3
        ADD  R1, R1, R4
        MOV  R4, R1
        INC  R4
        INC  R4
        DEC  R4
        ADD  R1, R1, R4
        SW   R2, 5(R0)
        LW   R4, 5(R0)
        ADD  R1, R1, R4
        LLI  R5, 0x5A
        LUI  R5, 0xA5            ; R5 = 0xA55A
        ADD  R1, R1, R5
        ; branches (skipped ADDIs would change the checksum if a branch misbehaves)
        CLR  R4
        BEQ  R4, R0, b1          ; taken
        ADDI R1, R1, 31
b1:     BNE  R4, R0, b2          ; not taken
        ADDI R1, R1, 7
b2:     BNE  R2, R0, b3          ; taken
        ADDI R1, R1, 31
b3:     B    b4
        ADDI R1, R1, 31
b4:     BLT  R3, R2, b5, t=R4    ; 4 < 0x1234: taken
        ADDI R1, R1, 31
b5:     BGE  R3, R2, b6, t=R4    ; not taken
        ADDI R1, R1, 11
b6:     BGE  R2, R3, b7, t=R4    ; taken
        ADDI R1, R1, 31
b7:     ; stack and calls
        LI   R2, 0x0102
        PUSH R2
        LI   R3, 0x0304
        PUSH R3
        PEEK R4, 0               ; 0x0304
        ADD  R1, R1, R4
        PEEK R4, 1               ; 0x0102
        ADD  R1, R1, R4
        MOV  R5, SP              ; 0xFFFE
        ADD  R1, R1, R5
        POP  R4
        ADD  R1, R1, R4
        POP  R5
        ADD  R1, R1, R5
        ADDSP -3
        ADDSP 3
        CALL fn
        ADD  R1, R1, R4          ; R4 = 0x00AB from fn
        NOP
        J    fin
        ADDI R1, R1, 31          ; skipped
fn:     PUSH LR
        LI   R4, 0x00AA
        JAL  fn2
        POP  LR
        RET
fn2:    ADDI R4, R4, 1
        JR   LR
fin:    SW   R1, 0(R0)
        HALT
