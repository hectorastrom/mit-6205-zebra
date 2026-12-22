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
    logic [4:0] tally;
    logic [4:0] next_tally;
    logic [3:0] num_ones;
    logic q_m_not;
    logic [9:0] tmds_next;
 
    tm_choice mtm(
        .d(video_data),
        .q_m(q_m)
    );



    always_comb begin
        if (!rst) begin
            if (video_enable) begin
                num_ones = 4'b0000;
                for (int i = 0; i < 8; i = i + 1) begin
                    num_ones = num_ones + q_m[i];
                end
                if (tally == 0 || num_ones == 4) begin
                    // first true path
                    tmds_next[9] = ~q_m[8];
                    tmds_next[8] = q_m[8];
                    tmds_next[7:0] = q_m[8] ? q_m[7:0]:~q_m[7:0];
                    if (q_m[8] == 0) begin
                        // true true path
                        next_tally = tally + 8 - 2*num_ones;
                    end else begin
                        // true false path
                        next_tally = tally + 2*num_ones - 8;

                    end
                end else begin
                    // first false path
                    if ((tally[4] == 0 && num_ones > 4) || (tally[4] == 1 && num_ones < 4)) begin
                        // false => true path
                        tmds_next[9] = 1;
                        tmds_next[8] = q_m[8];
                        tmds_next[7:0] = ~q_m[7:0];
                        next_tally = tally + 2*q_m[8] + 8 - 2*num_ones;
                    end else begin
                        //false => false path
                        tmds_next[9] = 0;
                        tmds_next[8] = q_m[8];
                        tmds_next[7:0] = q_m[7:0];
                        q_m_not = ~q_m[8];
                        next_tally = tally - 2*q_m_not + 2*num_ones - 8;
                    end
                end
            end else begin // ve in is 0
                case (control)
                    2'b00 : tmds_next = 10'b1101010100;
                    2'b01 : tmds_next = 10'b0010101011;
                    2'b10 : tmds_next = 10'b0101010100;
                    default : tmds_next = 10'b1010101011;

                endcase
                
            end
        end else begin
            next_tally = 0;
            tmds_next = 10'b0;
        end
    end

    always_ff @(posedge clk) begin
        tmds <= tmds_next;
        if (!rst && video_enable) begin
            tally <= next_tally;
        end else begin
            tally <= 0;
            
        end
    end
 
  //your code here.
 
endmodule
 
`default_nettype wire