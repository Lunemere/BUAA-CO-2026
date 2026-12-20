ori $t0, $zero, 0x1234
sw  $t0, 0($zero)        # 内存地址 0 初始化为 0x1234
lui $t1, 0x8000          # t1 = 0x80000000
sw  $t0, -4($t1)        # 地址计算溢出，触发 AdES