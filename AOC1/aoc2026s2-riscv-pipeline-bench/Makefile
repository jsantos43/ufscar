# make sim     compara os 4 processadores com deslocador e fibo
# make synth   mede recursos e Fmax (1 a 2 minutos)
# make hex     gera os .hex a partir dos .asm (precisa do binutils RISC-V)
# make clean   apaga os arquivos gerados

FONTES = testbench.sv mem.sv riscvmono.sv riscvmulti.sv riscvpipeline1.sv riscvpipeline2.sv

# Ubuntu: riscv64-unknown-elf-*, Arch: riscv64-elf-*
CROSS ?= $(shell command -v riscv64-unknown-elf-as >/dev/null && echo riscv64-unknown-elf || echo riscv64-elf)

sim:
	@mkdir -p build
	@iverilog -g2012 -o build/deslocador.vvp $(FONTES) && vvp -n build/deslocador.vvp
	@iverilog -g2012 -DFIBO -o build/fibo.vvp $(FONTES) && vvp -n build/fibo.vvp

synth:
	./sintese.sh

hex: deslocador_code.hex fibo_code.hex

# endereco dos dados de cada programa
deslocador_code.hex: DADOS = 0x100
fibo_code.hex:       DADOS = 0x0

%_code.hex: %.asm
	@mkdir -p build
	$(CROSS)-as -march=rv32i -o build/$*.o $<
	$(CROSS)-ld -m elf32lriscv --no-check-sections -Ttext=0 -Tdata=$(DADOS) -e _start -o build/$*.elf build/$*.o
	$(CROSS)-objcopy -O verilog --verilog-data-width=4 -j .text build/$*.elf $*_code.hex
	$(CROSS)-objcopy -O verilog --verilog-data-width=4 -j .data build/$*.elf $*_data.hex

clean:
	rm -rf build

.PHONY: sim synth hex clean
