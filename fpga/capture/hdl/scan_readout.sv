`default_nettype none

module scan_readout 
(

    input wire clk,
    input wire rst, 
    input wire start,
    input wire busy,
    input wire [9:0] rd_data,
    output logic [15:0] rd_addr,
    output logic [9:0] data_out,
    output logic valid_out,
    output logic sending
    );
  
    logic [2:0] rdy_pipe;

    assign data_out = rd_data;
    assign valid_out = sending && !busy && (rdy_pipe == 3'b000);


  

    evt_counter #(.MAX_COUNT(57600)) my_evtcounter
    (   
        .clk(clk),
        .rst(rst || (start && !sending)),
        .evt(valid_out),
        .count(rd_addr)
    );



    always_ff @(posedge clk) begin
        if (rst) begin
            sending <= 0;
        end else begin
            if (start && !sending) begin
                sending <= 1;
            end else if (valid_out && rd_addr == 57599) begin
                sending <= 0;
            end

        end
        rdy_pipe <= {rdy_pipe[1:0], (start && !sending) || valid_out};

    end


endmodule

`default_nettype wire