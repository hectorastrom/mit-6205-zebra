`timescale 1ns / 1ps
`default_nettype none

module uart_transmit
  #(
    parameter INPUT_CLOCK_FREQ = 100_000_000,
    parameter BAUD_RATE = 9600
    )
   (
    input wire 	     clk,
    input wire 	     rst,
    input wire [7:0] din,
    input wire 	     trigger,
    output logic     busy,
    output logic     dout
    );

    localparam BAUD_BIT_PERIOD = INPUT_CLOCK_FREQ/BAUD_RATE;

    logic [7:0] data_buffer;
    logic [$clog2(BAUD_BIT_PERIOD) - 1:0] baud_counter; // counter for where we are in the buad period
    logic [4:0] bit_counter; // tracks which bit we are on
    
    always_ff @(posedge clk) begin

      if (!rst) begin
        // when we get the signal from trigger and we are not busy 
        if (trigger && !busy) begin
          data_buffer <= din; // capture what din is at the moment of trigger
          baud_counter <= 0; // reset the baud_counter to 0;
          bit_counter <= 0;
          busy <= 1'b1;
          dout <= 1'b0; // start bit
        end else if (busy) begin // if !(trigger && !busy) = !trigger or busy
          if (baud_counter == BAUD_BIT_PERIOD) begin
            if (bit_counter == 0) begin // when bit counter is 0 we want to START sending the first (0th) real bit of data
              dout <= data_buffer[0];
              data_buffer <= data_buffer >> 1;
            end else if (bit_counter == 8) begin // which means when bit counter is 8 we want to start sending the end bit
              dout <= 1'b1;
            end else if (bit_counter == 9) begin // and then when that is done sending we can set the busy to 0
              busy <= 1'b0;
            end else begin
              dout <= data_buffer[0];
              data_buffer <= data_buffer >> 1;
            end
            bit_counter <= bit_counter + 1;
            baud_counter <= 0;
          end else begin
            baud_counter <= baud_counter + 1;
          end
        end else if (!busy && !trigger) begin
          dout <= 1;
          busy <= 0;
        end
      end else begin // the else of the reset
        dout <= 1;
        busy <= 0;
        bit_counter <= 0;
        baud_counter <= 0;
        data_buffer <= 0;
      end
    end
   // TODO: module to transmit on UART

endmodule // uart_transmit

`default_nettype wire
