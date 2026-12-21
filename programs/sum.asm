; Sum 1..10 -> M[0] = 0x0037, halts at 0x006
        ADDI R1, R0, 0
        ADDI R2, R0, 10
loop:   ADD  R1, R1, R2
        ADDI R2, R2, -1
        BNE  R2, R0, loop
        SW   R1, 0(R0)
done:   J    done
