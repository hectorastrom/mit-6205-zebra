`default_nettype none

module scan_fsm #(parameter N = 5) 
(

    input wire clk,
    input wire rst, 
    input wire start,
    input wire frame_edge,
    output logic en,
    output logic [1:0] phase,
    output logic [3:0] bit_idx,
    output logic solid,
    output logic white,
    output logic done


    );

    logic [3:0] pattern_idx;
    logic [$clog2(N):0] frame_count;

    typedef enum logic {
        IDLE  = 1'b0,
        RUNNING = 1'b1
    } state_t;

    state_t state;

    evt_counter #(.MAX_COUNT(N+1))
    my_counter (
        .clk(clk),
        .rst(rst),
        .evt(frame_edge && state == RUNNING),
        .count(frame_count)
    );


    always_ff @(posedge clk) begin
        if (rst) begin
            pattern_idx <= 12;
            done <= 0;
            en <= 0;
            state <= IDLE;
        end else begin
            if (done == 1) begin
                done <= 0;
            end
            if (state == IDLE) begin
                en <= 1'b0;
                if (start) begin
                    pattern_idx <= 12;
                    state <= RUNNING;
                end
            end else begin
                if (pattern_idx == 12) begin
                    phase <= 2'b00;
                end else if (pattern_idx == 11) begin
                    phase <= 2'b11;
                end else begin
                    phase <= 2'b10;
                    
                end
                if (frame_edge && frame_count == N) begin
                  if (pattern_idx == 0) begin
                      done <= 1;
                      state <= IDLE;
                  end else begin
                      pattern_idx <= pattern_idx - 1;
                  end
              end
                if (frame_count == N) begin
                    en <= 1'b1;
                end else begin
                    en <= 1'b0;
                end
                bit_idx <= pattern_idx;
            end
        end
    end

    assign solid = (pattern_idx >= 11);
    assign white = (pattern_idx == 11);

endmodule

`default_nettype wire