# Comparação de processadores RISC-V

O objetivo é melhorar o processador RISC-V pipeline da última simulação e comparar o desempenho e os recursos ocupados na FPGA com os das outras versões.

| Processador | Arquivo | Descrição |
|---|---|---|
| mono | `riscvmono.sv` | Monociclo: cada instrução leva 1 ciclo |
| multi | `riscvmulti.sv` | Multiciclo: cada instrução leva de 4 a 6 ciclos |
| pipeline1 | `riscvpipeline1.sv` | Pipeline de 5 estágios original, com forwarding e stall |
| pipeline2 | `riscvpipeline2.sv` | Pipeline melhorado, com previsão de desvios |

## A melhoria

No pipeline1, um desvio só é resolvido no estágio E. Até lá, 2 instruções erradas
já foram buscadas e precisam ser descartadas: **cada desvio tomado custa 2 ciclos**.

O pipeline2 prevê o desvio já na busca (estágio F):

- `jal` sempre salta;
- desvio condicional para trás (loop) é previsto como tomado;
- desvio condicional para frente é previsto como não tomado.

Se a previsão acerta, nenhum ciclo é perdido. Se erra, o custo continua sendo de
2 ciclos.

## Programas

- **`deslocador.asm`**: desloca um bit até a esquerda e de volta. Medimos uma ida e
  volta completa, com a entrada fixa em 1.
- **`fibo.asm`**: calcula a sequência de Fibonacci. Medimos 20 voltas do loop.

## Resultados

Os quatro processadores produziram as mesmas saídas nos dois programas.

### Ciclos e tempo

| | Fmax | Deslocador: ciclos | CPI | Tempo | Fibo: ciclos | CPI | Tempo |
|---|---|---|---|---|---|---|---|
| mono | 70,7 MHz | 59 | 1,00 | 0,83 µs | 120 | 1,00 | 1,70 µs |
| multi | 81,3 MHz | 258 | 4,37 | 3,18 µs | 500 | 4,17 | 6,15 µs |
| pipeline1 | 71,4 MHz | 95 | 1,61 | 1,33 µs | 160 | 1,33 | 2,24 µs |
| pipeline2 | 71,8 MHz | 69 | 1,17 | 0,96 µs | 120 | 1,00 | 1,67 µs |

CPI = ciclos / instruções. Tempo = ciclos / Fmax. A cada medida, são executadas
59 instruções no deslocador e 120 no fibo, em todos os processadores.

A Fmax foi medida com **uma única seed**, então é aproximada (veja a seção sobre seed).

### Recursos na FPGA (só a CPU, sem as memórias)

| | LUTs | Flip-flops |
|---|---|---|
| mono | 1469 | 32 |
| multi | 1369 | 131 |
| pipeline1 | 2035 | 409 |
| pipeline2 | 2636 | 411 |

## Análise

O tempo de execução depende de três fatores:

> tempo = instruções × CPI / Fmax

O número de instruções é o mesmo para todos, então a disputa é entre gastar poucos
ciclos por instrução (CPI baixo) e ter um clock rápido (Fmax alta).

### O que se espera de cada implementação

| | CPI | Fmax | Costuma ser melhor em |
|---|---|---|---|
| mono | 1 | Baixa: a instrução mais lenta (`lw`) precisa caber inteira em um ciclo | Simplicidade |
| multi | 4 a 6 nesta versão | Alta: cada ciclo faz só uma etapa | Economia de hardware, reaproveitando a memória e a ULA |
| pipeline | Pouco acima de 1 | Alta: cada estágio faz só uma etapa | Desempenho |

O esperado é o pipeline ser o mais rápido, por juntar CPI baixo e clock alto. Entre o
multi e o mono não há vencedor garantido: o multi só ganha se a Fmax dele compensar os
ciclos a mais.

### O que aconteceu nestes programas

**A Fmax dos quatro ficou próxima**, de 71 a 81 MHz, e isso explica a maior parte dos
resultados. Dividir a instrução em etapas só compensa se o clock subir bastante, o que
não ocorreu por dois motivos:

- as memórias são pequenas e respondem no mesmo ciclo, o que favorece o mono. Com
  memórias maiores e mais lentas, o ciclo dele teria que ser mais longo;
- as etapas não estão bem equilibradas. No pipeline, o estágio E faz forwarding, ULA e
  decisão do desvio no mesmo ciclo. No multi, o cálculo do endereço, a leitura da
  memória e o caminho até o banco de registradores ficam em um ciclo só.

**mono: melhor que o esperado.** Com a Fmax parecida com a dos outros e CPI 1, ele
venceu no deslocador e praticamente empatou com o pipeline2 no fibo (a diferença é menor
que a variação da Fmax entre seeds).

**multi: o mais lento nos dois programas.** Para empatar com o mono, precisaria de uma
Fmax 4,37 vez maior no deslocador e 4,17 no fibo, mas ela foi só 15% maior. Em
compensação, foi o que usou menos LUTs, embora por pouco.

**pipeline1: prejudicado pelos loops.** Cada desvio tomado custa 2 ciclos, e os dois
programas passam quase todo o tempo em loops curtos:

- no deslocador, dos 95 ciclos, 34 são perdidos com desvios e 2 com stalls, pois o
  `beqz` usa o valor que o `lw` anterior acabou de ler;
- no fibo, cada volta tem 6 instruções e perde 2 ciclos no `j`: 8 ciclos por volta.

**pipeline2: corrige o principal problema do pipeline1.** Ficou 1,38 vez mais rápido no
deslocador e 1,34 no fibo, com praticamente a mesma Fmax:

- no fibo, o único desvio é o `j`, sempre previsto corretamente. Nenhum ciclo é perdido
  e o CPI chega a 1,00, o melhor caso possível;
- no deslocador, a previsão erra 4 vezes por volta: na saída dos dois loops e nos dois
  `beqz` de espera, que não saltam porque a entrada está em 1. São 8 ciclos perdidos,
  mais os 2 de stall, e por isso o CPI é 1,17.

O custo é a área: cerca de 30% mais LUTs que o pipeline1, pela lógica que reconhece o
desvio e calcula o destino no estágio F. Os dois pipelines também têm mais flip-flops
que os demais, por causa dos registradores entre os estágios.

### Conclusão

- A previsão de desvios compensou: o pipeline2 foi mais rápido que o pipeline1 nos dois
  programas, em troca de mais área.
- O pipeline não abriu vantagem sobre o mono porque a Fmax não subiu. O próximo passo
  seria dividir melhor o trabalho do estágio E.
- Os dois programas são pequenos e feitos de loops, o que favorece a previsão. Em
  programas com desvios menos previsíveis, o ganho tende a ser menor.

## O que é seed e por que ela importa

Para saber a Fmax, o nextpnr precisa escolher onde cada parte do circuito fica dentro
do chip. Existem possibilidades demais para testar todas, então ele parte de um
posicionamento aleatório e vai melhorando. A **seed** (semente) é o número que define
esse sorteio: com a mesma seed, o resultado se repete; com outra, o posicionamento
muda, os fios ficam mais curtos ou mais longos, e a Fmax muda junto.

Por simplicidade, usamos só a **seed 1** para todos os processadores. O ideal seria
repetir com várias seeds e usar a média, porque uma seed pode dar sorte ou azar. Em um
teste com 5 seeds, a Fmax de um mesmo processador variou cerca de 10%:

| | Seed 1 | Média de 5 seeds | Mínima a máxima |
|---|---|---|---|
| mono | 70,7 MHz | 68,6 MHz | 63,1 a 70,7 |
| multi | 81,3 MHz | 76,6 MHz | 71,8 a 81,2 |
| pipeline1 | 71,4 MHz | 70,7 MHz | 66,0 a 74,8 |
| pipeline2 | 71,8 MHz | 70,5 MHz | 65,7 a 71,8 |

A seed 1 favoreceu um pouco o mono e principalmente o multi, mas as conclusões são as
mesmas com a média. Diferenças pequenas, como a do mono para o pipeline2 no fibo, não
permitem dizer quem é mais rápido. Os ciclos, o CPI e os recursos da CPU não dependem
da seed.

## Correções nos arquivos originais

- **`riscvmono.sv`**: não executava branches nem `jalr`, então não rodava o
  deslocador. Isso foi adicionado, e a escrita nos registradores passou para a borda
  de subida do clock.
- **`riscvpipeline1.sv`**: o módulo foi renomeado e o trecho que só serve para
  simulação agora é ignorado na síntese. O funcionamento é o mesmo.

## Como replicar

Ferramentas, todas incluídas no
[OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build):

- **Simulação:** Icarus Verilog (`iverilog` e `vvp`)
- **Síntese:** Yosys (recursos) e nextpnr (Fmax)

Também é preciso ter `make`. Não é necessário ter a placa.

```sh
make sim      # ciclos e CPI dos 4 processadores
make synth    # recursos e Fmax com a seed 1 (1 a 2 minutos)
./sintese.sh 2   # o mesmo, com outra seed
```

Os `.hex` já estão prontos. Para gerá-los de novo depois de alterar um `.asm`, use
`make hex`, que precisa do GNU binutils para RISC-V.

A FPGA usada é a da Tang Nano 20K (Gowin GW2AR-18). A Fmax é medida com o `top.sv`,
que liga o processador às memórias, configuradas do mesmo jeito para todos.

### Passo a passo manual

Os comandos abaixo fazem o mesmo que `make sim` e `make synth`. Rode-os na pasta do
projeto, começando por:

```sh
mkdir -p build
```

**1. Simulação (ciclos e CPI).** O testbench roda os quatro processadores juntos.

Deslocador:

```sh
iverilog -g2012 -o build/deslocador.vvp testbench.sv mem.sv riscvmono.sv riscvmulti.sv riscvpipeline1.sv riscvpipeline2.sv
vvp -n build/deslocador.vvp
```

Fibo (a diferença é o `-DFIBO`):

```sh
iverilog -g2012 -DFIBO -o build/fibo.vvp testbench.sv mem.sv riscvmono.sv riscvmulti.sv riscvpipeline1.sv riscvpipeline2.sv
vvp -n build/fibo.vvp
```

Na tabela impressa, `ok` indica que o processador escreveu os mesmos valores que o mono.

**2. Recursos.** Um processador por vez. Exemplo com o pipeline2:

```sh
yosys -p "read_verilog -sv riscvpipeline2.sv; synth_gowin -family gw2a -top riscvpipeline2; stat"
```

A tabela de recursos aparece duas vezes; use só a **última**. Some as linhas `LUT1` a
`LUT4` para obter as LUTs e as linhas que começam com `DFF` para obter os flip-flops.

**3. Fmax.** Primeiro, sintetize o processador junto com as memórias:

```sh
yosys -p "read_verilog -sv -defer mem.sv; read_verilog -sv -D PIPELINE2 riscvpipeline2.sv top.sv; hierarchy -top top; proc; flatten; opt_clean; opt_mem; memory_collect; memory_map top/rom.RAM; opt; synth_gowin -family gw2a -nobram -top top -json build/pipeline2.json"
```

Depois, posicione e conecte o circuito no chip (cerca de 1 minuto):

```sh
nextpnr-himbaechel --json build/pipeline2.json --write /dev/null --device GW2AR-LV18QN88C8/I7 --vopt family=GW2A-18C --vopt cst=pinos.cst --freq 27 --seed 1
```

A Fmax é a da **última** linha `Max frequency`; a anterior é só uma estimativa.

Para os outros processadores, troque o arquivo, o módulo, o `-D` e o nome do `.json`:

| Processador | Arquivo e módulo | `-D` |
|---|---|---|
| mono | `riscvmono` | `MONO` |
| multi | `riscvmulti` | `MULTI` |
| pipeline1 | `riscvpipeline1` | `PIPELINE1` |
| pipeline2 | `riscvpipeline2` | `PIPELINE2` |

No multi, retire também o trecho `memory_map top/rom.RAM; opt;`, porque ele não tem uma
memória separada de instruções.

**4. Tempo de execução.** Calcule `tempo (µs) = ciclos / Fmax (MHz)`. Por exemplo, o
pipeline2 no deslocador: 69 / 71,75 = 0,96 µs.
