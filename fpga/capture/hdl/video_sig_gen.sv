module video_sig_gen
#(
  parameter ACTIVE_H_PIXELS = 1280,
  parameter H_FRONT_PORCH = 110,
  parameter H_SYNC_WIDTH = 40,
  parameter H_BACK_PORCH = 220,
  parameter ACTIVE_LINES = 720,
  parameter V_FRONT_PORCH = 5,
  parameter V_SYNC_WIDTH = 5,
  parameter V_BACK_PORCH = 20,
  parameter FPS = 60)
(
  input wire pixel_clk,
  input wire rst,
  output logic [$clog2(ACTIVE_H_PIXELS + H_FRONT_PORCH + H_SYNC_WIDTH + H_BACK_PORCH)-1:0] h_count,
  output logic [$clog2(ACTIVE_LINES + V_FRONT_PORCH + V_SYNC_WIDTH + V_BACK_PORCH)-1:0] v_count,
  output logic v_sync, //vertical sync out
  output logic h_sync, //horizontal sync out
  output logic active_draw,
  output logic new_frame, //single cycle enable signal
  output logic [5:0] frame_count); //frame

    localparam TOTAL_LINES = ACTIVE_LINES + V_FRONT_PORCH + V_SYNC_WIDTH + V_BACK_PORCH; //figure this out
    localparam TOTAL_H_PIXELS = (ACTIVE_H_PIXELS + H_FRONT_PORCH + H_SYNC_WIDTH + H_BACK_PORCH);
    localparam TOTAL_PIXELS = TOTAL_H_PIXELS * TOTAL_LINES; //figure this out

    logic single_cycle_new_line;

    always_comb begin
        if (!rst) begin
            if (h_count == TOTAL_H_PIXELS - 1) begin
                single_cycle_new_line = 1;
            end else begin
                single_cycle_new_line = 0;
            end
            if (h_count > ACTIVE_H_PIXELS + H_FRONT_PORCH - 1 & h_count < TOTAL_H_PIXELS - H_BACK_PORCH) begin
                h_sync = 1;
            end else begin
                h_sync = 0;
            end
            if (v_count > ACTIVE_LINES + V_FRONT_PORCH - 1 & v_count < TOTAL_LINES - V_BACK_PORCH) begin
                v_sync = 1;
            end else begin
                v_sync = 0;
            end
            if (h_count < ACTIVE_H_PIXELS && v_count < ACTIVE_LINES) begin
                active_draw = 1;
            end else begin 
                active_draw = 0;
            end
            if (h_count == ACTIVE_H_PIXELS && v_count == ACTIVE_LINES - 1) begin
                new_frame = 1;
            end else begin 
                new_frame = 0;
            end

        end else begin // on rst
            single_cycle_new_line = 0;
            h_sync = 0;
            v_sync = 0;
            active_draw = 0;
            new_frame = 0;

        end

    end

    counter  #(
        .PERIOD_SIZE($clog2(TOTAL_H_PIXELS))
    ) h_count_counter (
        .clk(pixel_clk), .rst(rst), .period(TOTAL_H_PIXELS),
        .count(h_count)
    );
    evt_counter #(
        .MAX_COUNT(FPS)
    ) frame_count_counter (
        .clk(pixel_clk), .rst(rst), .evt(new_frame),
        .count(frame_count)
    );
    evt_counter #(
        .MAX_COUNT(TOTAL_LINES)
    ) v_count_counter (
        .clk(pixel_clk), .rst(rst), .evt(single_cycle_new_line),
        .count(v_count)
    );
    

endmodule
