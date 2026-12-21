setup:    
    ADDI    R1, R0, 0
    ADDI    R2, R0, 15      ; count up to x value
    J       loop

loop: 
    ADDI    R1, R1, 1
    ADDI    R2, R2, -1
    CALL    delay
    CALL    delay
    BNE     R2, R0, loop
    SW      R1, 0(R0)
    CALL    delay
    CALL    delay
    CALL    delay
    CALL    delay
    J       setup

; --- R4 * R5 times of delay ---
delay:
    PUSH    LR
    ADDI    R5, R0, 31
    ADDI    R4, R0, 31
    CALL    super_delay
    POP     LR
    RET

super_delay:
    PUSH    LR
    ADDI    R5, R5, -1
    CALL    cnt_delay
    BNE     R5, R0, super_delay
    POP     LR
    RET

; Delay by counting nothing
cnt_delay:
    ADDI    R3, R3, 1
    BNE     R3, R4, cnt_delay
    RET