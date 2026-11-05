ori $t1, $0, 1134
ori $t2, $0, 34

add $t3, $t1, $t2
sub $t3, $t1, $t2

beq $t1, $t2, print1
ori $t1, $t1, 34
beq $t1, $t2, print2

print1:
ori $t2, 67
print2:
ori $t2, 68

sw $t3, 0
lw $t4, 0

j print3

sw $t2, 4

print3:

jal pr

pr:

ori $t1, $0, 16
ori $t2, $0, 49

slt $t3, $t1, $t2
and $t5, $t1, $t2