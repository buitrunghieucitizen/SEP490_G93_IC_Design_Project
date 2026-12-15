# Educational XTEA, 32 cycles, one 64-bit block, public fixed 128-bit key.
# x6=7 encrypt; x6=0 decrypt; x7/x8 low/high input words.
# x28=0x1000 MMIO base. Results low then high through two SW.
# No RAM scratch, EEPROM, I2C, slots or authentication tag.
crypto_entry:
  addi x10,x7,0
  addi x11,x8,0
  lui x1,0x10
  addi x1,x1,0x203
  lui x2,0x4050
  addi x2,x2,0x607
  lui x3,0x8091
  addi x3,x3,-1525
  lui x4,0xc0d1
  addi x4,x4,-497
  lui x13,0x9e378
  addi x13,x13,-1607
  addi x14,x0,32
  addi x15,x0,4
  addi x16,x0,5
  addi x17,x0,11
  addi x12,x0,0
  beq x6,x0,decrypt_init
encrypt_loop:
  addi x19,x11,0
  addi x22,x12,0
  jal x30,mix
  add x10,x10,x20
  add x12,x12,x13
  addi x19,x10,0
  srl x22,x12,x17
  jal x30,mix
  add x11,x11,x20
  addi x14,x14,-1
  bne x14,x0,encrypt_loop
  jal x0,reply
decrypt_init:
  # sum = delta * 32 modulo 2^32
  sll x12,x13,x16
decrypt_loop:
  addi x19,x10,0
  srl x22,x12,x17
  jal x30,mix
  sub x11,x11,x20
  sub x12,x12,x13
  addi x19,x11,0
  addi x22,x12,0
  jal x30,mix
  sub x10,x10,x20
  addi x14,x14,-1
  bne x14,x0,decrypt_loop
reply:
  sw x10,16(x28)
  sw x11,16(x28)
  jal x0,legacy_poll
mix:
  # ((v<<4 XOR v>>5)+v) XOR (sum+key[index & 3])
  sll x20,x19,x15
  srl x21,x19,x16
  xor x20,x20,x21
  add x20,x20,x19
  andi x22,x22,3
  addi x25,x1,0
  beq x22,x0,key_ready
  addi x25,x2,0
  addi x5,x0,1
  beq x22,x5,key_ready
  addi x25,x3,0
  addi x5,x0,2
  beq x22,x5,key_ready
  addi x25,x4,0
key_ready:
  add x25,x25,x12
  xor x20,x20,x25
  jalr x0,0(x30)
