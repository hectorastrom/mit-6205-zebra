`timescale 1ns / 1ps
`default_nettype none
 
module uart_receive
  #(
    parameter INPUT_CLOCK_FREQ = 100_000_000,
    parameter BAUD_RATE = 9600
    )
   (
    input wire 	       clk,
    input wire 	       rst,
    input wire 	       din,
    output logic       dout_valid,
    output logic [7:0] dout
    );

    localparam BAUD_BIT_PERIOD = INPUT_CLOCK_FREQ/BAUD_RATE; 
  typedef enum {
    IDLE = 0,
    START = 1,
    DATA = 2,
    STOP = 3,
    TRANSMIT = 4
    // TODO: define the rest of the states your receiver needs to operate
  } uart_state;
 
  // note: for the online checker, don't rename this variable
  uart_state state;

    logic [31:0] count;
    logic local_rst;
    logic [7:0] data_buffer;
    // logic waiting_for_half;
    logic [4:0] bit_count;

    counter baud_counter (.clk(clk),
                .rst(local_rst),
                .period(BAUD_BIT_PERIOD),
                .count(count));
 
    always_ff @(posedge clk) begin
        
        if (rst) begin
            state <= IDLE;
            local_rst <= 1;
            data_buffer <= 0;
            bit_count <= 0;
            dout_valid <= 0;
            dout <= 0;
        end else begin
            case (state)
                IDLE: begin // default case is IDLE
                
                    if (din == 0) begin
                        local_rst <= 0;
                        state <= START;
                        dout_valid <= 0;
                        bit_count <= 0;
                        dout <= 0;
                        // $display(dout)
                        // dout_valid, dout, local_rst, data_buffer
                    end else begin
                        state <= IDLE;
                        dout_valid <= 0;
                        dout <= 0;
                        local_rst <= 1;
                        // dout_valid, dout, local_rst, data_buffer
                    end
                
                end 

                START: begin
                    
                    if (count == BAUD_BIT_PERIOD / 2) begin
                        if (din == 0) begin
                            state <= DATA;
                            local_rst <= 1;
                            dout_valid <= 0;
                            // dout_valid, dout, local_rst, data_buffer
                        end else begin
                            state <= IDLE;
                            dout_valid <= 0;
                            // dout_valid, dout, local_rst, data_buffer
                        end
                    end else begin
                        state <= START;
                    end
                
                end

                DATA: begin
                    
                    local_rst <= 0; // non-blocking statement
                    if (bit_count < 8) begin
                        if (count == BAUD_BIT_PERIOD - 1) begin // need a check for if we are done
                    
                        // bit count 1 as the first real bit goes in
                        // bit count goes to 8 as the 8th real bit goes in
                        // state goes to STOP on next iteration (the iteration when the stop bit is din)
                        bit_count <= bit_count + 1; 
                        dout_valid <= 0;
                    
                        state <= DATA;
                        data_buffer <= {din, data_buffer[7:1]};
                            // $display("here 1");

                        end else begin
                            state <= DATA;
                        end
                        
                    end else begin
                        state <= STOP;
                    end 
                       
                    
                   
                end

                STOP: begin
                    // $display("here 4");
                    // $display(BAUD_BIT_PERIOD - count);
                    if (count == BAUD_BIT_PERIOD - 1) begin // we must wait until the period after we have din being the stop bit for this to be satisfied 
                        if (din != 1) begin
                            state <= IDLE;
                            dout_valid <= 0;
                            // $display("here 3");
                            // state, dout_valid, dout, local_rst, data_buffer
                        end else begin
                            state <= TRANSMIT;
                            $display("here 5");
                        end
                    end else begin
                        state <= STOP;
                        dout_valid <= 0;
                    end
                
                end

                TRANSMIT: begin  
                    $display("here");

                    dout <= data_buffer;
                    dout_valid <= 1;
                    // state, dout_valid, dout, local_rst, data_buffer
                    state <= IDLE;
                
                end     

                default: begin
                    state <= IDLE;
                end
            endcase
        end
    end
    
   // TODO: module to read UART rx wire
 
endmodule // uart_receive

`default_nettype wire
