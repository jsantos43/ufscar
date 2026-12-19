// Roda o mesmo programa nos 4 processadores e compara os ciclos e o CPI.
// A medida vai da escrita INICIO ate a escrita FIM na memoria (contando de 0).
module testbench;
`ifdef FIBO
  localparam CODE = "fibo_code.hex", DATA = "fibo_data.hex";
  localparam INICIO = 0, FIM = 20;   // 20 voltas do loop
`else
  localparam CODE = "deslocador_code.hex", DATA = "deslocador_data.hex";
  localparam INICIO = 18, FIM = 36;  // uma ida e volta completa do bit
`endif

  logic clk = 0, reset = 1;
  always #5 clk = ~clk;
  initial #22 reset = 0;

  // sinais de cada processador: 0 = mono, 1 = multi, 2 = pipeline1, 3 = pipeline2
  wire [31:0] pc [0:3], instr [0:3], addr [0:3], wdata [0:3], ram [0:3], rdata [0:3];
  wire [3:0]  we, concluiu; // concluiu: uma instrucao terminou neste ciclo

  riscvmono      mono (clk, reset, pc[0], instr[0], addr[0], wdata[0], we[0], rdata[0]);
  riscvmulti     multi(clk, reset,                  addr[1], wdata[1], we[1], rdata[1]);
  riscvpipeline1 pipe1(clk, reset, pc[2], instr[2], addr[2], wdata[2], we[2], rdata[2]);
  riscvpipeline2 pipe2(clk, reset, pc[3], instr[3], addr[3], wdata[3], we[3], rdata[3]);

  localparam BOLHA = 32'h00000033; // NOP que o pipeline insere ao perder um ciclo
  assign concluiu = {pipe2.EM_instr != BOLHA, pipe1.EM_instr != BOLHA,
                     multi.state == multi.EXECUTE, 1'b1};

  // o multi tem um barramento so: nos estados de busca ele le a memoria de codigo
  wire buscando = (multi.state == multi.FETCH_INSTR) || (multi.state == multi.WAIT_INSTR);
  assign pc[1] = addr[1];

  int escritas [0:3], ciclos [0:3], instrucoes [0:3];
  logic [63:0] saida [0:3][0:FIM]; // endereco e dado de cada escrita

  genvar g;
  generate
    for (g = 0; g < 4; g = g + 1) begin : p
      mem #(CODE) code(clk, 1'b0,  pc[g],   32'b0,    instr[g]);
      mem #(DATA) data(clk, we[g], addr[g], wdata[g], ram[g]);

      // 0x100 e a entrada do deslocador, mantida em 1
      assign rdata[g] = (g == 1 && buscando)  ? instr[g] :
                        (addr[g] == 32'h100)  ? 32'd1    : ram[g];

      initial begin escritas[g] = 0; ciclos[g] = 0; instrucoes[g] = 0; end
      always @(posedge clk)
        if (!reset && escritas[g] <= FIM) begin
          if (escritas[g] > INICIO) begin
            ciclos[g]     <= ciclos[g] + 1;
            instrucoes[g] <= instrucoes[g] + concluiu[g];
          end
          if (we[g]) begin
            saida[g][escritas[g]] <= {addr[g], wdata[g]};
            escritas[g] <= escritas[g] + 1;
          end
        end
    end
  endgenerate

  function [8*9-1:0] nome(input int i);
    case (i)
      0: nome = "mono";
      1: nome = "multi";
      2: nome = "pipeline1";
      default: nome = "pipeline2";
    endcase
  endfunction

  int i, k, erros;
  initial begin
    #50000;
    $write("\n%s\nescritas:", CODE);
    for (k = INICIO; k <= FIM; k = k + 1) $write(" %0d", saida[0][k][31:0]);
    $display("\n\nprocessador | saida | instrucoes | ciclos | CPI");
    for (i = 0; i < 4; i = i + 1) begin
      erros = (escritas[i] != FIM + 1);
      for (k = 0; k <= FIM; k = k + 1) // todos devem escrever o mesmo que o mono
        if (saida[i][k] !== saida[0][k] || ^saida[i][k] === 1'bx) erros = erros + 1;
      $display("%-11s | %s | %10d | %6d | %4.2f", nome(i), erros ? "ERRO " : "ok   ",
               instrucoes[i], ciclos[i], 1.0 * ciclos[i] / instrucoes[i]);
    end
    $finish;
  end
endmodule
