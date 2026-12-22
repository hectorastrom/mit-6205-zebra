`timescale 1ns / 1ps
`default_nettype none

// SPI peripheral (MSB first) for the "display" FPGA, built to receive bits.
// Counterpart of spi_con (run on the "capture" FPGA). Signal directions
// are inverted relative to spi_con
//   spi_con copi (out) -> spi_receiver copi (in)
//   spi_con dclk (out) -> spi_receiver dclk (in)
//   spi_con cs   (out) -> spi_receiver cs   (in)
//   spi_con data_in/trigger/cipo are removed as peripheral never sends data
// dclk/cs/copi are from a different clk, so they are synchronized first and
// dclk edges are detected in the clk domain (clk must be well faster than dclk).

module spi_receiver
     #(parameter DATA_WIDTH = 8
      )
      (input wire   clk,
       input wire   rst,

       output logic [DATA_WIDTH-1:0] data_received, // data WE receive from the controller (its COPI).
       output logic data_valid, // single-cycle pulse meaning data_received holds a full new word.

       input wire   copi, // next bit to read controller -> peripheral.
       input wire   dclk, // controller's data clock, idles low.
       input wire   cs    // active low, meaning low = controller is sending.
      );

    localparam int BIT_W = (DATA_WIDTH > 1) ? $clog2(DATA_WIDTH) : 1;

    // 2-flop synchronizers.
    // Add an extra stage on dclk for edge detection.
    logic [1:0] copi_sync, cs_sync;
    logic [2:0] dclk_sync;
    always_ff @(posedge clk) begin
        copi_sync <= {copi_sync[0], copi};
        cs_sync   <= {cs_sync[0], cs};
        dclk_sync <= {dclk_sync[1:0], dclk};
    end

    logic copi_s, cs_s, dclk_rise;
    always_comb begin
        copi_s = copi_sync[1];
        cs_s   = cs_sync[1];
        dclk_rise = (dclk_sync[2:1] == 2'b01); // was 0, is now 1; needed cuz were sampling, not producing, this clock.
    end

    logic [BIT_W-1:0] bit_idx;  // index of the bit we expect next (MSB -> 0).
    logic [DATA_WIDTH-1:0] rx_buffer;

    always_ff @(posedge clk) begin
        if (rst) begin
            data_received <= 0;
            data_valid <= 0;
            bit_idx <= BIT_W'(DATA_WIDTH-1);
            rx_buffer <= 0;
        end else begin
            data_valid <= 0;
            if (cs_s) begin // CS# high: idle and prepare for next word.
                bit_idx <= BIT_W'(DATA_WIDTH-1);
            end else if (dclk_rise) begin // controller holds COPI stable at the rising edge.
                rx_buffer[bit_idx] <= copi_s;
                if (bit_idx == 0) begin // message complete.
                    data_received <= {rx_buffer[DATA_WIDTH-1:1], copi_s};
                    data_valid <= 1;
                    bit_idx <= BIT_W'(DATA_WIDTH-1);
                end else begin
                    bit_idx <= bit_idx - 1;
                end
            end
        end
    end
endmodule

`default_nettype wire
