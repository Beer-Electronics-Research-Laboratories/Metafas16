; R1 counts up forever. Slow mode with SW = 0001 shows R1's low byte on the LEDs.
loop:   ADDI R1, R1, 1
        J    loop
