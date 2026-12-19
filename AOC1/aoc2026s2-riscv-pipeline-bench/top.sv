// Processador + memorias + E/S, usado so para medir a Fmax na sintese.
// O processador e escolhido com -D MONO, MULTI, PIPELINE1 ou PIPELINE2.
module top (
    input        clk,
    input        reset,
    input  [0:0] KEY,              // entrada do deslocador (0x100)
    output [9:0] LEDR);            // saida do deslocador   (0x104)

  wire [31:0] addr, writedata, readdata, MEM_readdata;
  wire        memwrite;
  wire        isIO = addr[8];

`ifdef MULTI
  riscvmulti cpu(clk, reset, addr, writedata, memwrite, readdata);
`else
  wire [31:0] pc, instr;
  mem #(.FILENAME("deslocador_code.hex")) rom(clk, 1'b0, pc, 32'b0, instr);
  `ifdef MONO
  riscvmono      cpu(clk, reset, pc, instr, addr, writedata, memwrite, readdata);
  `elsif PIPELINE1
  riscvpipeline1 cpu(clk, reset, pc, instr, addr, writedata, memwrite, readdata);
  `else
  riscvpipeline2 cpu(clk, reset, pc, instr, addr, writedata, memwrite, readdata);
  `endif
`endif

  mem #(.FILENAME("deslocador_code.hex")) ram(clk, memwrite & !isIO, addr, writedata, MEM_readdata);

  reg [9:0] leds = 0;
  always @(posedge clk)
    if (memwrite & isIO & addr[2])
      leds <= writedata[9:0];

  assign readdata = isIO ? {31'b0, KEY} : MEM_readdata;
  assign LEDR     = leds;
endmodule
