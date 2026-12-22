`timescale 1ns / 1ps
`default_nettype none

module spi_con
     #(parameter DATA_WIDTH = 8,
       parameter DATA_CLK_PERIOD = 100
      )
      (input wire   clk,
       input wire   rst,
       input wire   [DATA_WIDTH-1:0] data_in, // from perspective of FPGA module (the data WE want to send OUT from controller).
       input wire   trigger, // load tx_buffer (what controller sends) with whatever's at data_in when high & not busy.
       output logic [DATA_WIDTH-1:0] data_out, // from persepctive of FPGA module (the data WE recieve as IN to our controller).
       output logic data_valid, //high when output data is present.

       output logic copi, // next bit to send controller -> peripheral.
       input wire   cipo, // next bit to read controller <- peripheral.
       output logic dclk,
       output logic cs
      );
      
    // Cast DATA_CLK_PERIOD to even (down).
    localparam int CLK_PERIOD_EVEN = DATA_CLK_PERIOD & ~1; // 0 just at end, 1's elsewhere
    localparam int HALF_PERIOD = CLK_PERIOD_EVEN >> 1; // div by 2, used to find rise/fall time

    // Protect for period=2
    localparam int CNT_W = (CLK_PERIOD_EVEN > 1) ? $clog2(CLK_PERIOD_EVEN) : 1;
    localparam int BIT_W = (DATA_WIDTH > 1) ? $clog2(DATA_WIDTH) : 1;

    logic [CNT_W-1:0] count;    // position within one dclk period
    logic [BIT_W-1:0] bit_idx;  // index of bit currently on the wire (MSB -> 0)
    logic [DATA_WIDTH-1:0] tx_buffer;
    logic [DATA_WIDTH-1:0] rx_buffer;

    always_ff @(posedge clk) begin
        if (rst) begin
            data_out <= 0;
            data_valid <= 0;
            copi <= 0;
            count <= 0;
            dclk <= 0;
            bit_idx <= 0;
            cs <= 1;
        end else begin // all transmission logic in this block.
            // CS# high
            if (cs) begin
                data_valid <= 0;
                count <= 0;
                if (trigger) begin // cs# high = not busy
                    tx_buffer <= data_in; // we'll send tx_buffer as COPI
                    copi <= data_in[DATA_WIDTH - 1]; // load COPI on CS# drop
                    bit_idx <= BIT_W'(DATA_WIDTH-1); // MSB idx to start
                    cs <= 0; // start!
                end

            // CS# low (currently sending)
            end else begin 
                // DCLK starts low 
                if (count == HALF_PERIOD - 1) begin // Rising edge:
                    // read serialized data into CIPO
                    rx_buffer[bit_idx] <= cipo; 
                    dclk <= 1; // rise halfway
                    count <= count + 1;
                end else if (count == CNT_W'(CLK_PERIOD_EVEN - 1)) begin // period complete: falling edge
                    count <= 0;
                    dclk <= 0;
                    // Control logic:
                    if (bit_idx == 0) begin // message complete:
                        cs <= 1;
                        data_valid <= 1;
                        data_out <= rx_buffer;
                    end else begin
                        // load data to send into COPI
                        copi <= tx_buffer[bit_idx - 1];
                        bit_idx <= bit_idx - 1;
                    end
                end else begin 
                    count <= count + 1; // avoid double assignment with else block.
                end
            end
        end
    end
endmodule

`default_nettype wire