// Renders the 3D pointcloud from depth_calculator into a grayscale frame_buffer 
`default_nettype none
module pc_renderer
    #(
        parameter Z_BITS = 12, // bit resolution of depth in mm. 12 = 4096mm = 4m
        parameter Z_MIN = 200, // min depth to be valid in mm; 200 = 20cm
        parameter LUM_SHIFT = 8, // brightness -> distance map parameter
        parameter R_SHIFT = 24 // recipricol scaling param; affects divider cycles
    )
    (   input wire clk,
        input wire rst,
        // yaw rotation from the yaw bram in top_level
        input wire signed [15:0] C,
        input wire signed [15:0] S,
        // x,y,z,valid from depth_calculator
        input wire [8:0] x,
        input wire [7:0] y,
        input wire [Z_BITS-1:0] z,
        input wire valid_in, // depth calculator validity
        // where and what to write in frame_buffer
        output logic [8:0] u,
        output logic [7:0] v,
        output logic [7:0] lum,
        output logic we
    );

    // Port Python-generated calibration camera intrinsics
    `include "render_consts.svh"
    localparam int Z_MIN_s = Z_MIN * f; // f from .svh; int so compares against Z_r stay signed

    // ------------------ INTERMEDIATE VARIABLES ------------------
    // widths are conservative worst cases across reasonable recalibrations
    // (f 150-600, o_x/o_y anywhere in frame, pivot/rho 0.5-4m), not the
    // current calibration

    // stage 0: scaling
    logic signed [21:0] X_s;
    logic signed [20:0] Y_s; // delayed through the pipeline; Y_r = Y_s
    logic [21:0] Z_s;
    logic valid_0;

    // stage 1: pivot adjustment
    logic signed [21:0] d_X;
    logic signed [22:0] d_Z; // signed since Z_s is unsigned
    logic valid_1;

    // stage 2: rotate. accumulators are the pre-shift sums
    logic signed [36:0] X_acc; // d_X*C + d_Z*S
    logic signed [36:0] Z_acc; // d_Z*C - d_X*S
    logic signed [22:0] X_r;   // X_acc >>> ROTATION_FRAC_BITS
    logic signed [23:0] Z_r;   // (Z_acc >>> ROTATION_FRAC_BITS) + rho_f
    logic signed [20:0] Y_r_1; // Y_s delay line, 3 deep to line up with X_r/Z_r
    logic signed [20:0] Y_r_2;
    logic signed [20:0] Y_r;
    logic valid_2;
    logic valid_2_5;

    // stage 3: proximity highpass. combinational (not registered) so the
    // valid tag lines up with Z_r/X_r/Y_r entering the divider immediately
    logic valid_3;
    assign valid_3 = valid_2_5 & (Z_r >= Z_MIN_s); // signed compare; implicitly rejects Z_r < 0

    // stage 4: divide
    logic [16:0] r; // quotient
    logic signed [22:0] X_r_d; // delay line
    logic signed [20:0] Y_r_d; // delay line
    logic valid_4;
    localparam TAG_WIDTH = 23 + 21 + 1; // X_r, Y_r, valid_3

    // R_NUM is pre-computed in Python since it's fixed and written to render_consts.svh
    localparam int DIV_W = $clog2(33'(R_NUM) + 1);
    divider #(
        .WIDTH(DIV_W), // r is quotient
        .TAG_WIDTH(TAG_WIDTH)
    ) depth_divider (
        .clk(clk),
        .rst(rst),
        .dividend_in(R_NUM),
        .divisor_in(Z_r),
        .data_valid_in(1'b1), // running continuously
        .tag_in({X_r, Y_r, valid_3}),
        .quotient_out(r),
        .remainder_out(), // don't need remainder
        .tag_out({X_r_d, Y_r_d, valid_4}),
        .data_valid_out() // unused when running continuously
    );

    // stage 5: project. products are pre-shift (>>> R_SHIFT)
    logic signed [40:0] X_p; // X_r * r (23 + 18 bits, full width)
    logic signed [38:0] Y_p; // Y_r * r (21 + 18 bits, full width)
    logic signed [17:0] u_full; // post-shift + o_x; bounds check before truncating to u
    logic signed [15:0] v_full; // post-shift + o_y; bounds check before truncating to v
    logic [16:0] r_d1; 
    logic [16:0] r_d2; 

    logic valid_5;
    logic valid_5_5;

    always_ff @(posedge clk) begin
        if (rst) begin
            X_s <= '0;
            Y_s <= '0;
            Z_s <= '0;
            valid_0 <= 1'b0;
            valid_1 <= 1'b0;
            valid_2 <= 1'b0;
            valid_2_5 <= 1'b0;
            valid_5 <= 1'b0;
            valid_5_5 <= 1'b0;
            we <= 1'b0;
        end
        else begin
            // 0. scale by z (signed casts so x - o_x can go negative)
            X_s <= $signed({1'b0, z}) * ($signed({1'b0, x}) - $signed({1'b0, o_x}));
            Y_s <= $signed({1'b0, z}) * ($signed({1'b0, y}) - $signed({1'b0, o_y}));
            Z_s <= z * f;
            valid_0 <= valid_in;

            // 1. pivot coordinate adjustment 
            d_X <= X_s - X_Ps; // both are signed terms
            d_Z <= $signed({1'b0, Z_s}) - Z_Ps; // explicit signed, else whole expr is unsigned
            valid_1 <= valid_0;

            // 2. rotate
            // I worry about this stage passing timing...
            X_acc <= d_X * C + d_Z * S;
            Z_acc <= d_Z * C - d_X * S;
            Y_r_1 <= Y_s; // copy forward Y_s (aligned w/ d_X)
            valid_2 <= valid_1;

            // 2.5 rotate shift
            X_r <= X_acc >>> ROTATION_FRAC_BITS; // from .svh
            Z_r <= (Z_acc >>> ROTATION_FRAC_BITS) + rho_f; // both from .svh
            Y_r_2 <= Y_r_1; // aligned w/ X_acc
            Y_r <= Y_r_2; // aligned w/ X_r, Z_r
            valid_2_5 <= valid_2;

            // 3. proximity highpass is combinational (valid_3 assign above)

            // 4. division happens outside in divider; output is r with
            //    associated tag of {X_r_d, Y_r_d, valid_4}

            // 5. pinhole projection
            X_p <= X_r_d * $signed({1'b0, r}); // r is unsigned so we have to cast so product is signed
            Y_p <= Y_r_d * $signed({1'b0, r});
            valid_5 <= valid_4;
            r_d1 <= r;

            // 5.5 projection shift
            u_full <= (X_p >>> R_SHIFT) + $signed({1'b0, o_x});
            v_full <= (Y_p >>> R_SHIFT) + $signed({1'b0, o_y});
            r_d2 <= r_d1;
            valid_5_5 <= valid_5;

            // 6. luminosity and final outputs
            u <= u_full[8:0]; // unsigned deliberately
            v <= v_full[7:0];
            // saturate instead of wrapping with shift
            lum <= ((r_d2 >> LUM_SHIFT) > 17'd255) ? 8'd255 : 8'(r_d2 >> LUM_SHIFT);
            // bounds check on the signed full-width values
            we <= valid_5_5 & (u_full >= 0) & (u_full < 320) & (v_full >= 0) & (v_full < 180);
        end
    end

endmodule
`default_nettype wire