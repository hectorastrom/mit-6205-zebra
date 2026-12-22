// Hector's event counter from lab 7
`default_nettype none
module evt_counter
    #(
        parameter MAX_COUNT = 8000,
        parameter COUNT_WIDTH = 16
    )
    (   input wire          clk,
        input wire          rst,
        input wire          evt,
        output logic[COUNT_WIDTH-1:0] count 
    );
    always_ff @(posedge clk) begin
        if (rst) begin
            count <= 23'b0;
        end else begin
           if (evt) begin
               count <= (count+1==MAX_COUNT) ? 0 :count + 1;
           end else begin
               count <= count;
           end
        end
    end
endmodule
`default_nettype wire