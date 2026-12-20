.text 0x3000
    ori $1, $0, 7
    lui $2, 4660
    ori $2, $2, 22136
    add $3, $1, $2
    sw $3, 0($0)
    lw $4, 0($0)
    sub $5, $4, $2
    beq $5, $1, call
    sw $5, 4($0)
    ori $6, $0, 65535
call:
    jal function
    add $7, $31, $0
    beq $0, $0, done
    nop
function:
    jr $31
    add $8, $7, $1
done:
test_end:
    beq $0, $0, test_end
    nop
