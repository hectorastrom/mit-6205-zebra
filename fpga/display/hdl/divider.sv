// Pipelined WIDTH-latency divider3 from Lecture 10
// Modified so WIDTH is a real parameter everywhere

`timescale 1ns / 1ps
`default_nettype none

module divider #(
        parameter WIDTH = 32,
        parameter TAG_WIDTH = 18 // {y=8, x=9, valid=1} delayed by WIDTH
    ) (
        input wire clk,
        input wire rst,
        input wire[WIDTH-1:0] dividend_in,
        input wire[WIDTH-1:0] divisor_in,
        input wire[TAG_WIDTH-1:0] tag_in,
        input wire data_valid_in,
        output logic[WIDTH-1:0] quotient_out,
        output logic[WIDTH-1:0] remainder_out,
        output logic[TAG_WIDTH-1:0] tag_out,
        output logic data_valid_out
    );

    logic [WIDTH-1:0] p[WIDTH-1:0]; // WIDTH stages to be piped thru.
    logic [WIDTH-1:0] dividend [WIDTH-1:0];
    logic [WIDTH-1:0] divisor [WIDTH-1:0];
    logic data_valid [WIDTH-1:0];

    assign data_valid_out = data_valid[WIDTH-1];
    assign quotient_out = dividend[WIDTH-1];
    assign remainder_out = p[WIDTH-1];

    // Divider
    always_ff @(posedge clk)begin
        data_valid[0] <= data_valid_in;

        if (data_valid_in) begin
            divisor[0] <= divisor_in;
            if ({{(WIDTH-1){1'b0}},dividend_in[WIDTH-1]}>=divisor_in[WIDTH-1:0])begin
                p[0] <= {{(WIDTH-1){1'b0}},dividend_in[WIDTH-1]} - divisor_in[WIDTH-1:0];
                dividend[0] <= {dividend_in[WIDTH-2:0],1'b1};
            end else begin
                p[0] <= {{(WIDTH-1){1'b0}},dividend_in[WIDTH-1]};
                dividend[0] <= {dividend_in[WIDTH-2:0],1'b0};
            end
        end

        for (int i=1; i<WIDTH; i=i+1)begin
            data_valid[i] <= data_valid[i-1];
            if ({p[i-1][WIDTH-2:0],dividend[i-1][WIDTH-1]}>=divisor[i-1][WIDTH-1:0])begin
                p[i] <= {p[i-1][WIDTH-2:0],dividend[i-1][WIDTH-1]} - divisor[i-1][WIDTH-1:0];
                dividend[i] <= {dividend[i-1][WIDTH-2:0],1'b1};
            end else begin
                p[i] <= {p[i-1][WIDTH-2:0],dividend[i-1][WIDTH-1]};
                dividend[i] <= {dividend[i-1][WIDTH-2:0],1'b0};
            end
            divisor[i] <= divisor[i-1];
        end
    end

    // Delay line, to keep providence of coordinate division is for
    logic [TAG_WIDTH-1:0] delay_line [WIDTH-1:0];
    assign tag_out = delay_line[WIDTH-1];
    always_ff @(posedge clk) begin
        if (rst) begin
            for (int i = 0; i < WIDTH; i++) begin
                delay_line[i] <= '0;
            end
        end else begin
            delay_line[0] <= tag_in;
            for (int i = 1; i < WIDTH; i++) begin
                delay_line[i] <= delay_line[i-1];
            end
        end
    end

endmodule

`default_nettype wire
