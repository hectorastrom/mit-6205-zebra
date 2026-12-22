`default_nettype none

module downsample (

    input wire clk,
    input wire rst, 
    input wire valid_in,
    input wire [10:0] h_in,
    input wire [9:0] v_in,
    input wire [7:0] gray_in,
    output logic valid_out,
    output logic [8:0] h_out,
    output logic [7:0] v_out,
    output logic [7:0] gray_out

    );

    // 320 cols by 180 rows, we get data along the row before moving to the next column. if this is not the case the code won't work
    // code will also break if we skip an important corner pixel (where we would be resetting etc.)
    logic [11:0] box_acc [319:0]; // could parameterize these if we wanted to do something other than 4x downsampling
    logic valid_r;
    logic [10:0] h_r;
    logic [9:0] v_r;
    logic [7:0] gray_r;
    logic [11:0] acc_r;
    

    // when we reach the column boundary | moving into the next box, we switch which col_acc we are adding to
    // when the bottom two bits of both the row and the column are 11, we have all the data in that box that we need, we can output
    // we can reset a box acc when both the bottom bits are 0

    always_ff @(posedge clk) begin

        valid_r <= valid_in;
        h_r <= h_in;
        v_r <= v_in;
        gray_r <= gray_in;
        acc_r <= box_acc[h_in[10:2]];
        if (rst) begin
            valid_out <= 0;
        end else begin
            if (valid_r) begin
                // box_acc_ind = h_in[10:2]
                if (h_r[1:0] == 2'b00 && v_r[1:0] == 2'b00) begin
                    valid_out <= 0; 
                    box_acc[h_r[10:2]] <= {4'b0000, gray_r[7:0]};
                end else if (h_r[1:0] == 2'b11 && v_r[1:0] == 2'b11) begin 
                    valid_out <= 1;
                    gray_out[7:0] <= ((acc_r + gray_r[7:0]) >> 4);
                    h_out[8:0] <= h_r[10:2];
                    v_out[7:0] <= v_r[9:2];
                end
                else begin
                    valid_out <= 0;
                    box_acc[h_r[10:2]] <= acc_r + gray_r[7:0];
                end
                
            end else begin
                valid_out <= 0;
            end
        end
    end

endmodule

`default_nettype wire