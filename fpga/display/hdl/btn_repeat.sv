// debounces one button and emits a one-cycle step pulse on press, then
// auto-repeats every REPEAT_MS once held past HOLD_DELAY_MS
`timescale 1ns / 1ps
`default_nettype none

module btn_repeat #(
    parameter CLK_PERIOD_NS = 10,
    parameter DEBOUNCE_TIME_MS = 5,
    parameter HOLD_DELAY_MS = 300,
    parameter REPEAT_MS = 5
) (
    input wire clk,
    input wire rst,
    input wire btn,
    output logic step
);
    localparam int HOLD_CYCLES = HOLD_DELAY_MS * 1_000_000 / CLK_PERIOD_NS;
    localparam int REPEAT_CYCLES = REPEAT_MS * 1_000_000 / CLK_PERIOD_NS;
    localparam int HOLD_W = $clog2(HOLD_CYCLES + 1);

    logic pressed, pressed_prev;
    debouncer #(
        .CLK_PERIOD_NS(CLK_PERIOD_NS),
        .DEBOUNCE_TIME_MS(DEBOUNCE_TIME_MS)
    ) db (
        .clk(clk),
        .rst(rst),
        .dirty(btn),
        .clean(pressed)
    );

    // hold_count counts cycles since press; once it hits HOLD_CYCLES it
    // reloads to HOLD_CYCLES - REPEAT_CYCLES so next step is REPEAT later
    logic [HOLD_W-1:0] hold_count;
    always_comb begin
        step = (pressed && !pressed_prev) // rising edge
            || (pressed && hold_count == HOLD_CYCLES); // auto-repeat
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            pressed_prev <= 1'b0;
            hold_count <= '0;
        end else begin
            pressed_prev <= pressed;
            if (!pressed) begin
                hold_count <= '0;
            end else if (hold_count == HOLD_CYCLES) begin
                hold_count <= HOLD_CYCLES - REPEAT_CYCLES;
            end else begin
                hold_count <= hold_count + 1;
            end
        end
    end
endmodule

`default_nettype wire
