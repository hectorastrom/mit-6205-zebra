`default_nettype none

module scan_decoder 
(

    input wire clk,
    input wire rst, 
    input wire valid_in,
    input wire [8:0] h_in,
    input wire [7:0] v_in,
    input wire [7:0] gray_in,
    input wire [5:0] thresh,
    input wire en, 
    input wire [1:0] phase, // 00 for a black frame, 11 for a white frame, else regular frame
    input wire [3:0] bit_idx,
    input wire [15:0] rd_addr,
    output logic [9:0] rd_data

    );

    // code is 11, sum is 9, valid is 1, so temp[20:10], temp[9:1], temp[0]
    
    logic [20:0] douta;
    logic [20:0] douta_r;
    logic [8:0] hf;
    logic [15:0] vv;
    logic [20:0] dina;
    logic [2:0] timer;
    logic [15:0] addra;
    logic bt;
    logic wea;
    logic [10:0] hold_gray_out;
    logic [20:0] doutb;



    graycode_decoder my_decoder (
        .graycode_index(bit_idx),
        .value_in(gray_in > douta_r[9:2]),
        .gray(douta_r[20:10]),
        .gray_out(hold_gray_out)
    );


    always_ff @(posedge clk) begin
        douta_r <= douta;
        hf <= 319 - h_in;
        vv <= 320*v_in;
        addra <= vv + hf;
        if (rst) begin
            timer <= 3'b111;
            wea <= 0;

        end else begin
            if (en && valid_in) begin
                timer <= 3'b000;
            end else begin
                if (timer < 3'b111) begin
                    timer <= timer + 1;
                end
            end



            if (timer == 3'b100) begin// ding...data is ready
                if (phase == 2'b00) begin
                    dina[20:10] <= douta_r[20:10];
                    dina[0] <= douta_r[0];
                    dina[9:1] <= {1'b0, gray_in}; 
                end else if (phase == 2'b11) begin
                    dina[20:10] <= douta_r[20:10];
                
                    dina[0] <= ({2'b0, gray_in}  > {4'b0, thresh} + {1'b0, douta_r[9:1]});
                    dina[9:1] <= douta_r[9:1] + {1'b0, gray_in};

                end else begin
                    // Bit frame: bit = (2·gray_in > sum), then code = graycode_decoder(code, bit_idx, bit)
                    dina[0] <= douta_r[0];
                    dina[9:1] <= douta_r[9:1];
                    dina[20:10] <= hold_gray_out;
                end
                wea <= 1'b1;
            end else begin
                wea <= 1'b0;
            end
        end
    end





    xilinx_true_dual_port_read_first_2_clock_ram #(
        .RAM_WIDTH(21), //each entry in this memory is 21 bits
        .RAM_DEPTH(320*180)) //there are 320*180 or 57600 entries for full frame
    frame_buffer (
        .addra(addra), 
        .clka(clk), 
        .wea(wea),
        .dina(dina),
        .ena(1'b1),
        .regcea(1'b1),
        .rsta(rst),
        .douta(douta), 

        .addrb(rd_addr),
        .dinb(21'b0),
        .clkb(clk),
        .web(1'b0),
        .enb(1'b1),
        .rstb(rst),
        .regceb(1'b1),
        .doutb(doutb)
    );

    assign rd_data = {doutb[20:12], doutb[0]};


endmodule

`default_nettype wire