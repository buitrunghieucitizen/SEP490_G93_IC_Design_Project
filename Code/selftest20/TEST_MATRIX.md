# SELFTEST20 – 20-instruction check table on CPU/MMIO (SEP490_G93)

| Test ID | Mnemonic | Test data and condition | Expected value / condition | Error code on FAIL |
|---:|---|---|---|---:|
| 01 | ADD | 5 + 3 | 8 | -1 |
| 02 | SUB | 5 - 3 | 2 | -2 |
| 03 | AND | 5 & 3 | 1 | -3 |
| 04 | OR | 5 \| 3 | 7 | -4 |
| 05 | XOR | 5 ^ 3 | 6 | -5 |
| 06 | SLL | 5 << 3 | 40 | -6 |
| 07 | SRL | 0x80000000 >> 3 (logical) | 0x10000000 | -7 |
| 08 | SRA | 0x80000000 >> 3 (arithmetic) | 0xF0000000 | -8 |
| 09 | ADDI | 5 + (-2) | 3 | -9 |
| 10 | ANDI | 5 & 3 | 1 | -10 |
| 11 | ORI | 5 \| 8 | 13 | -11 |
| 12 | XORI | 5 ^ 3 | 6 | -12 |
| 13 | SW | STORE 8 at RAM[0], read it back | 8 | -13 |
| 14 | LW | LOAD 2 from RAM[1] | 2 | -14 |
| 15 | BEQ | Branch taken when 5==5; not taken when 5!=3 | correct PC path | -15 |
| 16 | BNE | Branch taken when 5!=3; not taken when 5==5 | correct PC path | -16 |
| 17 | JAL | Valid target and link = PC+4 | correct PC path and link register | -17 |
| 18 | JALR | Target=(rs1+imm)&~1 and link=PC+4 | correct target/link, bit 0 cleared | -18 |
| 19 | LUI | LUI 0x1 | 4096 | -19 |
| 20 | AUIPC | Two AUIPC in a row, result addresses 4 apart | delta = 4 | -20 |

PASS: the program writes 20 to MMIO `0x1010` (after all 20 checks finish). FAIL: it writes -N. This sample check table does not replace exhaustive verification, branch fault injection, or timing checks on the FPGA.
