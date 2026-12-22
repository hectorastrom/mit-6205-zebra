`default_nettype none

module graycode_generator (
    input wire clk,
    input wire rst,
    input wire [10:0] h_count,
    input wire [3:0] graycode_index,
    input wire black_white_bool, // 1 if you want an all black or all white thing
    input wire black_or_white, // 0 for all black and 1 for all white
    input wire valid_in,
    output logic valid_out,
    output logic [7:0] red,
    output logic [7:0] green, 
    output logic [7:0] blue
);

// gray = n ^ (n >> 1)
    logic [10:0] gray;
    assign gray = h_count ^ (h_count >> 1);
    
    always_ff @(posedge clk) begin

        if (rst) begin
            red <= 0;
            green <= 0;
            blue <= 0;
            valid_out <= 0;
        
        end else begin 
            if (valid_in) begin
                if (black_white_bool) begin 
                    if (black_or_white) begin 
                        red <= 8'b1111_1111;
                        green <= 8'b1111_1111;
                        blue <= 8'b1111_1111;
                    end else begin
                        red <= 8'b0000_0000;
                        green <= 8'b0000_0000;
                        blue <= 8'b0000_0000;
                    end
                end else begin
                    if (gray[graycode_index] == 1'b1) begin
                        red <= 8'b1111_1111;
                        green <= 8'b1111_1111;
                        blue <= 8'b1111_1111;
                    end else begin
                        red <= 8'b0000_0000;
                        green <= 8'b0000_0000;
                        blue <= 8'b0000_0000;
                    end
                end
                valid_out <= 1;
            end else begin
                valid_out <= 0;
            end 
            
            // white and black logic, or else use the gray_code index to tell you what you should be showing. 
        end

    end

endmodule



`default_nettype wire


