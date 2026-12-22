`default_nettype none 
module heatmap #(
        parameter DOWNSAMPLE_HALVING_STEPS = 2,
        parameter WORD_WIDTH = 10,
        parameter WORD_ADDR_WIDTH = 16
    ) (
        input wire pixel_clk,
        input wire rst,
        input wire [10:0] h_count,
        input wire [9:0] v_count,
        // read port to ask from code BRAM 
        output logic [WORD_ADDR_WIDTH-1:0] word_addr,
        input wire [WORD_WIDTH-1:0] word, // valid 2 cycles after word_addr (BRAM latency)
        output logic [7:0] pixel_red,
        output logic [7:0] pixel_green,
        output logic [7:0] pixel_blue
    );

    // word = {code[8:0], code_valid};
    logic code_valid;
    assign code_valid = word[0]; // LSB is valid bit
    localparam CODE_WIDTH = WORD_WIDTH - 1;
    logic [CODE_WIDTH-1:0] code;
    assign code = word[WORD_WIDTH-1:1]; // top 9 bits
    
    localparam shift = DOWNSAMPLE_HALVING_STEPS; // shorter rename

    assign word_addr = (v_count >> shift) * 320 + (h_count >> shift);

    logic show; // draw only when the word is valid and we're not in reset
    assign show = code_valid & ~rst;

    // TODO: these sizes are hard-coded knowing that our code is 9
    // bits; if this ever changes then this needs to be updated
    // These match 3d-viewer/heatmap.py test code
    assign pixel_red   = show ? code[7:0] : 8'b0;
    assign pixel_green = 8'b0;
    assign pixel_blue  = show ? {1'b0, code[8], 6'b0} : 8'b0;

endmodule
`default_nettype wire
