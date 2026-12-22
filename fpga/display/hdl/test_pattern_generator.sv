module test_pattern_generator(
        input wire [1:0] pattern_select,
        input wire [10:0] h_count,
        input wire [9:0] v_count,
        output logic [7:0] pixel_red,
        output logic [7:0] pixel_green,
        output logic [7:0] pixel_blue
    );
    
    logic [7:0] sum;
    always_comb begin
        case (pattern_select)
            2'b00: begin
                // My favorite color
                pixel_red = 255;
                pixel_green = 27;
                pixel_blue = 111;
            end
            2'b01: begin
                if (v_count == 360 || h_count == 640) begin
                    // White
                    pixel_red = 255;
                    pixel_green = 255;
                    pixel_blue = 255;
                end else begin
                    // Black
                    pixel_red = 0;
                    pixel_green = 0;
                    pixel_blue = 0;
                end
            end
            2'b10: begin
                pixel_red = h_count[7:0];
                pixel_green = pixel_red;
                pixel_blue = pixel_red;
            end
            2'b11: begin
                sum = h_count + v_count; // only 8 bits wide, so I assume this truncates
                pixel_red = h_count[7:0];
                pixel_green = v_count[7:0];
                pixel_blue = sum;
            end 
        endcase

    end

endmodule