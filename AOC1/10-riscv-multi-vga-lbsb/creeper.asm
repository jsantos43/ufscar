# Rosto de creeper no frame buffer de 20x15 blocos (cada byte = XXRRGGBB)
#
#   1) pinta a tela inteira de verde (sw, 4 pixels por vez)
#   2) copia o sprite 6x6 do rosto byte a byte (lbu + sb)
#      para as linhas 4..9, colunas 7..12
#   3) repete para sempre: 7 s normal (verde) e depois 5 s "prestes a
#      explodir", piscando branco/cinza (os pixels pretos nao mudam)
#
# Tempo (DE0-CV): CPU a 50 MHz (CLOCK_50); addi/bnez levam 4 ciclos cada (FETCH, WAIT,
# REGS, EXECUTE), entao cada volta do laco de espera gasta 8 ciclos.

.equ WIDTH,  20		# blocos por linha
.equ HEIGHT, 15		# linhas
.equ SPR,    6		# sprite de 6x6
.equ ROW0,   4		# linha onde o sprite comeca
.equ COL0,   7		# coluna onde o sprite comeca

.equ GREEN,  0x19	# verde  (R=01 G=10 B=01)
.equ WHITE,  0x3f	# branco (R=11 G=11 B=11)
.equ GRAY,   0x2a	# cinza  (R=10 G=10 B=10)

.ifndef TICK
.equ TICK, 1562500	# 250 ms = 50 MHz * 0,25 s / 8 ciclos por volta
.endif
.equ NORMAL, 28		# 28 x 250 ms = 7 s normal
.equ BLINKS, 10		# 10 x (250 ms branco + 250 ms cinza) = 5 s piscando

.text	# 0x00000000
.globl _start
_start:
	# --- fundo verde ---
	la   a0, frame_buffer
	la   a1, frame_end
	li   t0, 0x19191919	# verde 00_01_10_01 nos 4 bytes
fill:
	sw   t0, 0(a0)
	addi a0, a0, 4
	bne  a0, a1, fill

	# --- sprite ---
	la   a0, sprite		# a0: origem (sprite)
	la   a1, frame_buffer + ROW0*WIDTH + COL0	# a1: inicio da linha no frame buffer
	li   t2, SPR		# t2: linhas restantes
row:
	li   t1, 0		# t1: coluna
col:
	lbu  t0, 0(a0)		# le um pixel do sprite
	add  t3, a1, t1
	sb   t0, 0(t3)		# escreve no frame buffer
	addi a0, a0, 1
	addi t1, t1, 1
	li   t4, SPR
	bne  t1, t4, col
	addi a1, a1, WIDTH	# proxima linha da tela
	addi t2, t2, -1
	bnez t2, row

	# --- animacao ---
loop:
	li   a2, GREEN		# volta ao normal
	call paint
	li   s0, NORMAL
normal:
	call delay
	addi s0, s0, -1
	bnez s0, normal

	li   s0, BLINKS		# vai explodir: pisca branco/cinza
blink:
	li   a2, WHITE
	call paint
	call delay
	li   a2, GRAY
	call paint
	call delay
	addi s0, s0, -1
	bnez s0, blink
	j    loop

# paint: troca a cor de todos os blocos que nao sao pretos para a2
paint:
	la   a0, frame_buffer
	la   a1, frame_end
paint_px:
	lbu  t0, 0(a0)
	beqz t0, paint_next	# preto (olhos e boca) fica preto
	sb   a2, 0(a0)
paint_next:
	addi a0, a0, 1
	bne  a0, a1, paint_px
	ret

# delay: espera TICK voltas (250 ms)
delay:
	li   t0, TICK
delay_loop:
	addi t0, t0, -1
	bnez t0, delay_loop
	ret

.data	# 0x00000200
.equ G, GREEN		# verde
.equ K, 0x00		# preto
frame_buffer:
	.space WIDTH*HEIGHT
frame_end:
sprite:
	.byte K, K, G, G, K, K	# olhos
	.byte K, K, G, G, K, K
	.byte G, G, K, K, G, G	# nariz
	.byte G, K, K, K, K, G	# boca
	.byte G, K, K, K, K, G
	.byte G, K, G, G, K, G
