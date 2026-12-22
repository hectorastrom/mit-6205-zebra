// Module to compute z values from calibration values + 9 bit codes
`timescale 1ns / 1ps
`default_nettype none

module depth_calculator
    #(
        parameter Z_BITS = 12, // bit resolution of depth in mm. 12 = 4096mm = 4m
        parameter Z_MIN = 200 // min depth to be valid in mm; 200 = 20cm
    ) (
        input wire clk,
        input wire rst,
        input wire [8:0] code_x,
        input wire [7:0] code_y,
        input wire [8:0] code,
        input wire code_valid,
        output logic [Z_BITS-1:0] z,
        output logic [8:0] z_x,
        output logic [7:0] z_y,
        output logic z_valid
    );

    // Port Python-generated calibration constants
    `include "depth_consts.svh"

    // cast to signed so there's no funny business
    logic signed [9:0] x_s, code_s;
    logic signed [8:0] y_s;
    assign x_s = $signed({1'b0, code_x});
    assign y_s = $signed({1'b0, code_y});
    assign code_s = $signed({1'b0, code});

    // All the math we have to do is the following, carefully pipelined to meet
    // timing
    // A = ax*x_s + ay*y_s + a0;
    // B = bx*x_s + by*y_s + b0;
    // n = N0 + N1 * code_s;
    // m = A - B * code_s;

    // ------------------ INTERMEDIATE VARIABLES ------------------
    // 4 pipeline stages before the divider. metadata ({y, x, valid}) rides
    // along in meta_1-4 so it stays aligned with n / m into the divider

    // stage 1: multiply by x, y, code
    logic signed [33:0] ax_x;  // ax*x_s (24 + 10 bits)
    logic signed [27:0] ay_y;  // ay*y_s (19 + 9 bits)
    logic signed [21:0] bx_x;  // bx*x_s (12 + 10 bits)
    logic signed [17:0] by_y;  // by*y_s (9 + 9 bits)
    logic signed [38:0] N1_c;  // N1*code_s (29 + 10 bits)
    logic signed [9:0] code_s_1;
    logic [17:0] meta_1;       // {code_y, code_x, code_valid}

    // stage 2: sum into A, B, n
    logic signed [A_W-1:0] A;
    logic signed [B_W-1:0] B;
    logic [N_W-1:0] n_2;
    logic signed [9:0] code_s_2;
    logic [17:0] meta_2;

    // stage 3: B * code
    logic signed [B_W+9:0] B_c; // B*code_s_2 (B_W + 10 bits)
    logic signed [A_W-1:0] A_3;
    logic [N_W-1:0] n_3;
    logic [17:0] meta_3;

    // stage 4: m = A - B*code. n, m, meta_4 goes to the divider
    logic signed [M_S_W-1:0] m;
    logic [N_W-1:0] n;
    logic [17:0] meta_4;

    always_ff @(posedge clk) begin
        if (rst) begin
            meta_1 <= '0;
            meta_2 <= '0;
            meta_3 <= '0;
            meta_4 <= '0;
        end
        else begin
            // 1. products
            ax_x <= ax * x_s;
            ay_y <= ay * y_s;
            bx_x <= bx * x_s;
            by_y <= by * y_s;
            N1_c <= N1 * code_s;
            code_s_1 <= code_s;
            meta_1 <= {code_y, code_x, code_valid};

            // 2. sums
            A <= ax_x + ay_y + a0;
            B <= bx_x + by_y + b0;
            n_2 <= N0 + N1_c;
            code_s_2 <= code_s_1;
            meta_2 <= meta_1;

            // 3. B * code
            B_c <= B * code_s_2;
            A_3 <= A;
            n_3 <= n_2;
            meta_3 <= meta_2;

            // 4. m
            m <= A_3 - B_c;
            n <= n_3;
            meta_4 <= meta_3;
        end
    end

    // we still pass rejected values through divider, maintaining a tag that
    // they're garbage on the way out. rejected values are rendered black.
    // NOTE: (n >> 12) >= m is an unsigned compare (n is unsigned); correct
    // because m <= 0 is rejected first.
    logic rejected;
    assign rejected = ~meta_4[0] || m <= 0 || (n >> Z_BITS) >= m;
    logic tag_valid;

    // take max width of num or denominator
    localparam int DIV_W = (N_W > M_U_W) ? N_W : M_U_W;
    logic [DIV_W-1:0] quotient;
    // divider HANDLES THE PIPELINING FOR US with a delay line that carries our
    // metadata (tag) with each division
    divider #(
        .WIDTH(DIV_W),
        .TAG_WIDTH(18) // 9 + 8 + 1
    ) depth_divider (
        .clk(clk),
        .rst(rst),
        .dividend_in(n),
        .divisor_in(m),
        .data_valid_in(1'b1), // running continuously
        .tag_in({meta_4[17:1], ~rejected}), // {code_y, code_x} from meta_4
        .quotient_out(quotient),
        .remainder_out(), // don't need remainder
        .tag_out({z_y, z_x, tag_valid}),
        .data_valid_out() // unused when running continuously
    );

    // safe to truncate: rejecting n >= (m << Z_BITS) guarantees quotient < 2**Z_BITS
    assign z = quotient[Z_BITS-1:0];

    // any scan with depth < Z_MIN is invalid
    assign z_valid = tag_valid && (z >= Z_MIN);

endmodule
`default_nettype wire
