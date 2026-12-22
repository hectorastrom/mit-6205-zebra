`default_nettype none

module graycode_decoder (
    input wire [3:0] graycode_index,
    input wire value_in, // 1 for white
    input wire [10:0] gray, //  gray becomes our gray from before beceause we have to interface with the bram
    output logic [10:0] gray_out

);
// gray = n ^ (n >> 1)

    // we want these to come in msb first


    always_comb begin
        gray_out = gray;
        if (graycode_index == 4'd10) begin
            gray_out[10] = value_in;
        end else begin
            gray_out[graycode_index] = gray[graycode_index + 1] ^ value_in;
        end
    end

endmodule

`default_nettype wire




