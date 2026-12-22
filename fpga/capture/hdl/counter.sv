`default_nettype none
module counter
    #(
        parameter PERIOD_SIZE = 32
    )
    (     
    input wire clk,
    input wire rst,
    input wire [PERIOD_SIZE - 1:0] period,
    output logic [PERIOD_SIZE - 1:0] count
    );

  logic [31:0] c;
  
  always_comb begin
    if (count >= period - 1 || rst == 1) begin
      c = 0;
    end else begin
      c = 1 + count;
    end
  end

  
  always_ff @(posedge clk)begin
    count <= c;
  end
  
endmodule
`default_nettype wire