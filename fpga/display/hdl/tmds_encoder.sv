`timescale 1ns / 1ps
`default_nettype none
 
module tmds_encoder(
        input wire clk,
        input wire rst,
        input wire [7:0] video_data,  // video data (red, green or blue)
        input wire [1:0] control,   //for blue set to {vs,hs}, else will be 0
        input wire video_enable,    //choose between control (0) or video (1)
        output logic [9:0] tmds
    );
    logic [8:0] q_m;
 
    tm_choice mtm(
        .d(video_data),
        .q_m(q_m)
    );

    logic [3:0] sum_zeros;
    logic [3:0] sum_ones;

    assign sum_ones = q_m[0] + q_m[1] + q_m[2] + q_m[3] + q_m[4] + q_m[5] + q_m[6] + q_m[7];
    assign sum_zeros = 8-sum_ones;
    
    logic [4:0] tally; 
    logic is_negative;
    assign is_negative = tally[4];

    always_ff @(posedge clk) begin
        if (rst) begin
            tally <= 0;
            tmds <= 0; 
        end else if (!video_enable) begin
            tally <= 0;
            case (control) 
                2'b00: tmds <= 10'b1101010100;
                2'b01: tmds <= 10'b0010101011;
                2'b10: tmds <= 10'b0101010100;
                2'b11: tmds <= 10'b1010101011;
            endcase 
        end else begin
            // tally accessible in always_ff is t-1 tally 
            if (tally == 0 || sum_ones == sum_zeros) begin // first diamond
                // True: balanced q_m, minimize harm
                tmds <= {~q_m[8], q_m[8], q_m[8] ? q_m[7:0] : ~q_m[7:0]};
                if (q_m[8] == 0) begin
                    tally <= tally + sum_zeros - sum_ones;
                end else begin
                    tally <= tally + sum_ones - sum_zeros;
                end
            end else begin
                // False: imbalanced q_m or tally
                
                // Second triangle: will using q_m as is push tally in wrong direction?
                if ((!is_negative && (sum_ones > sum_zeros)) || (is_negative && (sum_zeros > sum_ones))) begin
                    // True: wrong direction for tally as is
                    tmds <= {1'b1, q_m[8], ~q_m[7:0]};
                    tally <= tally + (q_m[8] << 1) + (sum_zeros - sum_ones);
                end else begin
                    // False: right direction for tally as is
                    tmds <= {1'b0, q_m[8], q_m[7:0]};
                    tally <= tally - ((!q_m[8]) << 1) + (sum_ones - sum_zeros);
                end
            end
        end 
    end

endmodule
 
`default_nettype wire