#!/bin/sh
# Mede os recursos e a Fmax dos 4 processadores na FPGA da Tang Nano 20K.
# Uso: ./sintese.sh [seed]    (padrao: 1)
cd "$(dirname "$0")" || exit 1
SEED=${1:-1}
CPUS="mono multi pipeline1 pipeline2"
mkdir -p build

medir() {
  cpu=$1
  macro=$(echo "$cpu" | tr a-z A-Z)

  # Recursos: sintetiza so a CPU
  yosys -q -p "read_verilog -sv riscv$cpu.sv
    synth_gowin -family gw2a -top riscv$cpu
    tee -q -o build/$cpu.stat stat" > "build/$cpu.yosys.log" 2>&1 || return 1

  # CPU + memorias. A ROM vira logica e a RAM fica distribuida em todos, para o
  # Yosys nao escolher um tipo de memoria diferente para cada processador.
  if [ "$cpu" = multi ]; then rom=""; else rom="memory_map top/rom.RAM; opt"; fi
  yosys -q -p "read_verilog -sv -defer mem.sv
    read_verilog -sv -D $macro riscv$cpu.sv top.sv
    hierarchy -top top; proc; flatten; opt_clean; opt_mem; memory_collect
    $rom
    synth_gowin -family gw2a -nobram -top top -json build/$cpu.json" \
    >> "build/$cpu.yosys.log" 2>&1 || return 1

  # Fmax: posiciona e conecta o circuito no chip
  nextpnr-himbaechel --json "build/$cpu.json" --write /dev/null \
    --device GW2AR-LV18QN88C8/I7 --vopt family=GW2A-18C --vopt cst=pinos.cst \
    --freq 27 --seed "$SEED" > "build/$cpu.nextpnr.log" 2>&1
}

echo "Sintetizando os 4 processadores com a seed $SEED (1 a 2 minutos)..."
for cpu in $CPUS; do
  rm -f "build/$cpu.ok"
  (medir "$cpu" && touch "build/$cpu.ok") &
done
wait

echo "processador | LUTs | flip-flops | Fmax"
falhou=0
for cpu in $CPUS; do
  if [ ! -f "build/$cpu.ok" ]; then
    echo "$cpu: FALHOU, veja build/$cpu.yosys.log e build/$cpu.nextpnr.log"
    falhou=1
    continue
  fi
  luts=$(awk '$2 ~ /^LUT/ {n += $1} END {print n+0}' "build/$cpu.stat")
  ffs=$(awk '$2 ~ /^DFF/ {n += $1} END {print n+0}' "build/$cpu.stat")
  # o nextpnr imprime uma estimativa antes; a ultima e a Fmax final
  fmax=$(sed -n 's/.*Max frequency.*: \([0-9.]*\) MHz.*/\1/p' "build/$cpu.nextpnr.log" | tail -1)
  printf '%-11s | %4d | %10d | %s MHz\n' "$cpu" "$luts" "$ffs" "$fmax"
done
echo "AVISO: Fmax de uma unica seed. Ela varia com a seed, entao diferencas"
echo "       pequenas nao sao conclusivas. Veja o README."
exit $falhou
