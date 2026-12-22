`timescale 1ns / 1ps
`default_nettype none

// Module to automate the pipelining of k stages
// Only pipeline if it's at least one stage
module pipeline #(
    parameter STAGES=1,
    parameter PACK_WIDTH = 8 // number of bits in pipelined signal
)
(
    input wire clk,
    input wire [PACK_WIDTH-1:0] zero_stage,
    output logic [PACK_WIDTH-1:0] final_stage
);
    // data pipe starts empty
    logic [PACK_WIDTH-1:0] data_pipe [STAGES-1:0]; 
    assign final_stage = data_pipe[STAGES-1];

    always_ff @(posedge clk) begin
        data_pipe[0] <= zero_stage;
        for (int i = 1; i < STAGES; i++) begin
            data_pipe[i] <= data_pipe[i-1];
        end
    end

endmodule


`default_nettype wire
