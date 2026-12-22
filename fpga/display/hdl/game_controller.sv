// sets camera yaw (theta). btn_inc steps theta +1, btn_dec steps -1. a press
// steps once and holding past HOLD_DELAY_MS auto-repeats every REPEAT_MS.
// pressing both at once cancels out (no change)
`timescale 1ns / 1ps
`default_nettype none

module game_controller #(
    parameter CLK_PERIOD_NS = 10,
    parameter DEBOUNCE_TIME_MS = 5,
    parameter HOLD_DELAY_MS = 300, // hold this long before auto-repeat
    parameter REPEAT_MS = 5, // auto-repeat step period (must be > ~1.2ms for full re-render)
    parameter THETA_BITS = 10
) (
    input wire clk,
    input wire rst,
    input wire btn_inc,
    input wire btn_dec,
    output logic [THETA_BITS-1:0] theta,
    output logic view_changed
);
    logic step_inc, step_dec;

    btn_repeat #(
        .CLK_PERIOD_NS(CLK_PERIOD_NS),
        .DEBOUNCE_TIME_MS(DEBOUNCE_TIME_MS),
        .HOLD_DELAY_MS(HOLD_DELAY_MS),
        .REPEAT_MS(REPEAT_MS)
    ) inc_rep (
        .clk(clk),
        .rst(rst),
        .btn(btn_inc),
        .step(step_inc)
    );

    btn_repeat #(
        .CLK_PERIOD_NS(CLK_PERIOD_NS),
        .DEBOUNCE_TIME_MS(DEBOUNCE_TIME_MS),
        .HOLD_DELAY_MS(HOLD_DELAY_MS),
        .REPEAT_MS(REPEAT_MS)
    ) dec_rep (
        .clk(clk),
        .rst(rst),
        .btn(btn_dec),
        .step(step_dec)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            theta <= '0;
            view_changed <= 1'b0;
        end else begin
            // xor so simultaneous inc + dec doesn't do anything
            view_changed <= step_inc ^ step_dec;
            if (step_inc && !step_dec) theta <= theta + 1;
            else if (step_dec && !step_inc) theta <= theta - 1;
        end
    end

endmodule

`default_nettype wire
