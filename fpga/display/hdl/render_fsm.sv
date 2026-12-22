// Two-state FSM to handle separation of CLEARing frame buffer (between
// re-renders on updated camera views or new scans) and RENDERing from code_bram
// directly to frame_buffer.
`timescale 1ns / 1ps
`default_nettype none

module render_fsm #(
        parameter X_MAX = 319,
        parameter Y_MAX = 179,
        parameter ADDR_WIDTH = 16 // ceil(log2(57600)) = 16
    )(
        input wire clk,
        input wire rst,
        input wire start, // one-cycle pulse to re-render from CLEAR
        output logic [ADDR_WIDTH-1:0] code_addr, // code_bram read address
        output logic [8:0] code_x,
        output logic [7:0] code_y,
        output logic streaming, // RENDER: pixel entering pipeline is real
        output logic clear_we // CLEAR: frame_buffer writes 0 at code_addr
    );
    typedef enum {
        CLEAR = 0,
        RENDER = 1
    } state_t;
    state_t state;

    logic last_pix;
    always_comb begin
        last_pix = (code_x == X_MAX) && (code_y == Y_MAX);
        streaming = (state == RENDER);
        clear_we = (state == CLEAR);
    end

    always_ff @(posedge clk) begin
        if (rst || start) begin
            // start behaves like a reset: it restarts the clear sweep from
            // pixel 0
            state <= CLEAR;
            code_addr <= 0;
            code_x <= 0;
            code_y <= 0;
        end 
        else begin
            // x, y, addr advance in raster order forever
            if (last_pix) begin
                code_addr <= 0;
                code_x <= 0;
                code_y <= 0;
                state <= RENDER; // CLEAR finishes here and RENDER stays RENDER
            end else begin
                code_addr <= code_addr + 1;
                if (code_x == X_MAX) begin
                    code_x <= 0;
                    code_y <= code_y + 1;
                end else begin
                    code_x <= code_x + 1;
                end
            end
        end
    end
endmodule
`default_nettype wire