// Max STEPS cycle restoring divider
// Incomplete since we opted for Joe's Lecture 10 pipelined divider3 instead
// divider3 add cycles over this one,
// but Joe has looked over it so I have more trust in it to get something up and
// running 

`default_nettype none
module restoring_divider
    #(
        parameter STEPS = 12,
        parameter DIVIDEND_BITS = 40,
        parameter DIVISOR_BITS = 32
    )
    (   input wire clk,
        input wire rst,
        input wire data_in_valid,
        input wire [DIVIDEND_BITS-1:0] dividend,
        input wire [DIVISOR_BITS-1:0] divisor,
        output logic [STEPS-1:0] quotient,
        output logic data_out_valid,
        output logic busy_out
    );
    
    // Before entering restoring divider, all m <= 0 or n >= (m << 12)

    // always_ff @(posedge clk) begin
    //     if (rst) begin

    //     end
    //     else begin
    //         if (data_in_valid) begin
                
    //         end

    //     end
    // end


endmodule
`default_nettype wire