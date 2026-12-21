; Nested call with LR saved on the stack. Expect M[0]=3, SP=0, halts at 0x002.
        CALL outer          ; JAL 4
        SW   R1, 0(R0)
halt:   J    halt
        .org 4
outer:  PUSH LR
        ADDI R1, R1, 1
        CALL inner          ; JAL 0xA
        POP  LR
        RET                 ; JR R7
        .org 0xA
inner:  ADDI R1, R1, 2
        RET
