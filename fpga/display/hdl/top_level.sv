`timescale 1ns / 1ps
`default_nettype none 

// For BRAM loading from .rom files
`ifdef SYNTHESIS
`define FPATH(X) `"X`"
`else /* ! SYNTHESIS */
`define FPATH(X) `"../data/X`"
`endif  /* ! SYNTHESIS */
 
module top_level(
        input wire clk_100mhz, //crystal reference clock
        input wire [15:0] sw, //all 16 input slide switches
        input wire [3:0] btn, //all four momentary button switches
        output logic [15:0] led, //16 green output LEDs (located right above switches)
        output logic [2:0] rgb0, //rgb led
        output logic [2:0] rgb1, //rgb led
        output logic [2:0] hdmi_tx_p, //hdmi output signals (positives) (blue, green, red)
        output logic [2:0] hdmi_tx_n, //hdmi output signals (negatives) (blue, green, red)
        output logic hdmi_clk_p, hdmi_clk_n, //differential hdmi clock
        input wire copi, // data (bit) output of controller (this fpga's input)
        input wire dclk, // controller's data clock
        input wire cs // CS# line from incoming SPI bus
    );
    assign led = sw; //to verify the switch values
    //shut up those rgb LEDs (active high):
    assign rgb1= 0;
    assign rgb0 = 0;
 
    //have btn[0] control system reset
    logic sys_rst;
    assign sys_rst = btn[0]; //reset is btn[0]
    logic game_rst;
    assign game_rst = btn[3]; //game reset (theta -> 0) is btn[3]; btn[1]/btn[2] step theta +/-
 
    logic clk_pixel, clk_5x; //clock lines
    // once clk_100mhz serves as wiz source it can't be used to clock modules,
    // so we make a copy of it for modules
    logic clk_100_passthrough; //buffered 100mhz from clock wizard
    logic locked; //locked signal (we'll leave unused but still hook it up)
 
    //clock manager...creates 74.25 Hz and 5 times 74.25 MHz for pixel and TMDS
    hdmi_clk_wiz_720p mhdmicw (
        .reset(0),
        .locked(locked),
        .clk_ref(clk_100mhz),
        .clk_pixel(clk_pixel),
        .clk_tmds(clk_5x),
        .clk_100_passthrough(clk_100_passthrough));
 
    logic [10:0] h_count; //h_count of system! (log_2(1280) > 10)
    logic [9:0] v_count; //v_count of system!
    logic h_sync; //horizontal sync signal
    logic v_sync; //vertical sync signal
    logic active_draw; //ative draw! 1 when in drawing region.0 in blanking/sync
    logic new_frame; //one cycle active indicator of new frame of info!
    logic [5:0] frame_count; //0 to 59 then rollover frame counter
 
    //default instantiation so making signals for 720p
    video_sig_gen mvg(
        .pixel_clk(clk_pixel),
        .rst(sys_rst),
        .h_count(h_count),
        .v_count(v_count),
        .v_sync(v_sync),
        .h_sync(h_sync),
        .active_draw(active_draw),
        .new_frame(new_frame),
        .frame_count(frame_count));
 
    logic [7:0] red, green, blue; // rgb pixel values for final output
    logic [7:0] tp_r, tp_g, tp_b;  // colors from test pattern
    logic [7:0] hm_r, hm_g, hm_b; // colors from synthetic heatmap
 
    test_pattern_generator mtpg(
    .pattern_select(sw[1:0]), 
       .h_count(h_count),
       .v_count(v_count),
       .pixel_red(tp_r),
       .pixel_green(tp_g),
       .pixel_blue(tp_b));


    // constants needed for code_BRAM_heatmap
    localparam WORD_WIDTH = 10;
    localparam WORD_DEPTH = 180 * 320; // 57600
    localparam WORD_ADDR_WIDTH = $clog2(WORD_DEPTH);
    localparam CODE_WIDTH = WORD_WIDTH - 1; // word = {code, code_valid}
    localparam BRAM_LATENCY = 2; // read latency of HIGH_PERFORMANCE code BRAMs

    logic [WORD_ADDR_WIDTH-1:0] spi_word_addr;
    logic [WORD_ADDR_WIDTH-1:0] heatmap_word_addr; // read address from heatmap
    logic [WORD_WIDTH-1:0]      heatmap_word; // read data to heatmap (2-cycle latency)

    // ------------ START SPI --------------
    // SPI receiver outputs (need to declare now so bram can use)
    logic [WORD_WIDTH-1:0] spi_word;
    logic spi_word_valid;

    // spi_receiever watches for cs line to go low. once low, it receives each
    // code in 10 bit messages. those are written directly to the heatmap BRAM
    spi_receiver #(
        .DATA_WIDTH(WORD_WIDTH)
    ) rx (
        // receiever samples at overclocked clk_100_passthrough, turning external dclk
        // signal into consistent clk_100_passthrough outputs of packets.
        .clk(clk_100_passthrough), 
        .rst(sys_rst),
        .copi(copi),
        .dclk(dclk),
        .cs(cs),
        .data_received(spi_word),
        .data_valid(spi_word_valid)
    );
    // Synchronize cs (async, from other FPGA) + detect its rising edge.
    // cs frames each 10 bit word, so it does NOT resync the write address;
    // it only marks the end of a word (used to start render_fsm).
    logic [2:0] cs_sync;
    logic cs_rise;
    always_ff @(posedge clk_100_passthrough) begin
        cs_sync <= {cs_sync[1:0], cs};
    end
    assign cs_rise = (cs_sync[2:1] == 2'b01);

    // Counter tracks write address spi -> BRAM each time data_recieved pulses
    // high. Resets on sys_rst only, and wraps at MAX_COUNT.
    evt_counter #(
        .MAX_COUNT(WORD_DEPTH),
        .COUNT_WIDTH(WORD_ADDR_WIDTH)
    ) addr_ticker ( // keeps track of h_count v_count addr
        .clk(clk_100_passthrough),
        .rst(sys_rst),
        .evt(spi_word_valid),
        .count(spi_word_addr)
    );
    // ------------ END SPI --------------

    // ------------ START HEATMAP --------------
    // Port A = write
    // Port B = read on clk_pixel (data for heatmap)
        // We sync this to clk_pixel since heatmap is a combinational output
        // read directly by HDMI on clk_pixel
    // code BRAM: 320x180 words from capture FPGA, {9-bit code, 1 valid bit}
    xilinx_true_dual_port_read_first_2_clock_ram #(
        .RAM_WIDTH(WORD_WIDTH),
        .RAM_DEPTH(WORD_DEPTH),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(`FPATH(code_bram.mem)) // start contents; SPI overwrites later
    ) code_bram_heatmap (
        // Port A: write side (spi_receive)
        .clka(clk_100_passthrough), 
        .addra(spi_word_addr),
        .dina(spi_word),
        .wea(spi_word_valid),
        .ena(1'b1),
        .rsta(1'b0),
        .regcea(1'b1),
        .douta(), // nothing b/c port a is write

        // Port B: read (heatmap), pixel clock domain
        .clkb(clk_pixel),
        .addrb(heatmap_word_addr),
        .dinb('0),
        .web(1'b0),
        .enb(1'b1),
        .rstb(sys_rst),
        .regceb(1'b1),
        .doutb(heatmap_word)
    );

    heatmap #(
        .DOWNSAMPLE_HALVING_STEPS(2), // 2 steps = 4x downsample
        .WORD_WIDTH(WORD_WIDTH),
        .WORD_ADDR_WIDTH(WORD_ADDR_WIDTH)
    ) hm (
        .pixel_clk(clk_pixel),
        .rst(sys_rst),
        .h_count(h_count),
        .v_count(v_count),
        .word_addr(heatmap_word_addr),
        .word(heatmap_word),
        .pixel_red(hm_r),
        .pixel_green(hm_g),
        .pixel_blue(hm_b)
    );
 
    // Heatmap color lags h_count/v_count by BRAM_LATENCY. Everything that
    // travels with the pixel must be delayed to match including sync, enable,
    // and combinational test patterns

    logic h_sync_d, v_sync_d, active_draw_d;
    pipeline #(
        .STAGES(BRAM_LATENCY),
        .PACK_WIDTH(3)
    ) sync_pipe (
        .clk(clk_pixel),
        .zero_stage({h_sync, v_sync, active_draw}),
        .final_stage({h_sync_d, v_sync_d, active_draw_d})
    );

    logic [7:0] tp_r_d, tp_g_d, tp_b_d;
    pipeline #(
        .STAGES(BRAM_LATENCY),
        .PACK_WIDTH(24)
    ) tp_pipe (
        .clk(clk_pixel),
        .zero_stage({tp_r, tp_g, tp_b}),
        .final_stage({tp_r_d, tp_g_d, tp_b_d})
    );
    // ------------ END HEATMAP --------------


    // TODO:
    // ------------ START DEPTH_CALCULATION --------------
    // render_fsm outputs (clk_100_passthrough): camera-grid pixel address + coordinates
    logic [WORD_ADDR_WIDTH-1:0] code_addr;
    logic [8:0] code_x;
    logic [7:0] code_y;
    // codes assigned as output of port B of BRAM below
    logic [CODE_WIDTH-1:0] code;
    logic code_valid; 
    logic streaming, clear_we;
    logic view_changed; // from game_controller, pulses when theta changes

    render_fsm #(.ADDR_WIDTH(WORD_ADDR_WIDTH)) rfsm (
        .clk(clk_100_passthrough),
        .rst(sys_rst),
        .start(cs_rise | view_changed), // re-render on new scan or new view
        .code_addr(code_addr),
        .code_x(code_x),
        .code_y(code_y),
        .streaming(streaming),
        .clear_we(clear_we)
    );

    // Second copy of code_bram for the render path.
    // Port A = same SPI write as code_bram_heatmap
    // Port B = read on clk_100_passthrough, addressed by render_fsm (2-cycle latency)
    xilinx_true_dual_port_read_first_2_clock_ram #(
        .RAM_WIDTH(WORD_WIDTH),
        .RAM_DEPTH(WORD_DEPTH),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(`FPATH(code_bram.mem)) // start contents; SPI overwrites later
    ) code_bram_render (
        // Port A: write side (spi_receive)
        .clka(clk_100_passthrough),
        .addra(spi_word_addr),
        .dina(spi_word),
        .wea(spi_word_valid),
        .ena(1'b1),
        .rsta(1'b0),
        .regcea(1'b1),
        .douta(), // nothing b/c port a is write

        // Port B: read (render path), clk_100_passthrough domain
        .clkb(clk_100_passthrough),
        .addrb(code_addr),
        .dinb('0),
        .web(1'b0),
        .enb(1'b1),
        .rstb(sys_rst),
        .regceb(1'b1),
        .doutb({code, code_valid})
    );

    // code_bram port B has 2 cycle (BRAM_LATENCY) read latency, so delay every
    // render_fsm output by the same amount to stay aligned with {code, code_valid}
    logic [WORD_ADDR_WIDTH-1:0] code_addr_d;
    logic [8:0] code_x_d;
    logic [7:0] code_y_d;
    logic streaming_d, clear_we_d;
    pipeline #(
        .STAGES(BRAM_LATENCY),
        .PACK_WIDTH(WORD_ADDR_WIDTH + 9 + 8 + 2)
    ) render_pipe (
        .clk(clk_100_passthrough),
        .zero_stage({code_addr, code_x, code_y, streaming, clear_we}),
        .final_stage({code_addr_d, code_x_d, code_y_d, streaming_d, clear_we_d})
    );

    // depth_calculator outputs (clk_100_passthrough), delayed by divider latency
    localparam Z_BITS = 12; // range: 0-4095 mm
    localparam Z_MIN = 200; // 200 mm
    logic [Z_BITS-1:0] z;
    logic [8:0] z_x;
    logic [7:0] z_y;
    logic z_valid;
    depth_calculator #(
        .Z_BITS(Z_BITS),
        .Z_MIN(Z_MIN)
    ) depth_calc (
        .clk(clk_100_passthrough),
        .rst(sys_rst),
        .code_x(code_x_d),
        .code_y(code_y_d),
        .code(code),
        // gate with streaming_d so CLEAR sweep doesn't produce valid depths
        .code_valid(code_valid & streaming_d),
        .z(z),
        .z_x(z_x),
        .z_y(z_y),
        .z_valid(z_valid)
    );

    // ------------ END DEPTH_CALCULATION --------------

    // ------------ START RENDERING --------------

    // ROTATION_ADDR_BITS / ROTATION_FRAC_BITS from render_consts.py
    `include "render_consts.svh"

    // yaw bram: one {C[15:0], S[15:0]} word per theta (signed, ROTATION_FRAC_BITS
    // fractional bits). theta is held by the game controller and only changes
    // on a button push so C/S are mostly unchanging
    logic [ROTATION_ADDR_BITS-1:0] theta;
    logic signed [15:0] rot_C, rot_S;

    // game controller: btn[1] steps theta +1, btn[2] steps -1. press = 1
    // step, hold = auto-repeat. view_changed restarts render_fsm; 
    // yaw_bram's 2 cycle latency is fine since CLEAR has to go through 57600
    // cycles before any RENDER pixel reaches pc_renderer
    game_controller #(
        .CLK_PERIOD_NS(10),
        .THETA_BITS(ROTATION_ADDR_BITS)
    ) game_ctrl (
        .clk(clk_100_passthrough),
        .rst(sys_rst | game_rst),
        .btn_inc(btn[1]),
        .btn_dec(btn[2]),
        .theta(theta),
        .view_changed(view_changed)
    );

    xilinx_single_port_ram_read_first #(
        .RAM_WIDTH(32),
        .RAM_DEPTH(1 << ROTATION_ADDR_BITS),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(`FPATH(rotation_bram.mem))
    ) yaw_bram (
        .clka(clk_100_passthrough),
        .addra(theta),
        .dina('0),
        .wea(1'b0),
        .ena(1'b1),
        .rsta(1'b0),
        .regcea(1'b1),
        .douta({rot_C, rot_S})
    );
    
    logic render_we;
    logic [8:0] u;
    logic [7:0] v;
    logic [7:0] lum;

    pc_renderer #(
        .Z_BITS(Z_BITS),
        .Z_MIN(Z_MIN),
        .LUM_SHIFT(8)
    ) renderer (
        .clk(clk_100_passthrough),
        .rst(sys_rst),
        .C(rot_C),
        .S(rot_S),
        .x(z_x),
        .y(z_y),
        .z(z),
        .valid_in(z_valid),
        .u(u),
        .v(v),
        .lum(lum),
        .we(render_we)
    );

    logic [7:0] hdmi_lum;
    logic [WORD_ADDR_WIDTH-1:0] fb_write_addr;
    logic [7:0] fb_din;
    logic fb_wea;

    always_comb begin
        if (clear_we_d) begin
            // clear takes priority and always writes black to frame buffer
            fb_write_addr = code_addr_d;
            fb_din = 8'd0; // black
            fb_wea = 1'b1;
        end else begin
            fb_write_addr = v*320 + u;
            fb_din = lum;
            fb_wea = render_we;
        end
    end

    // frame buffer desychronizes the processes of WRITE from READ
    // we just spend >80 cycles computing the luminosity of each pixel, and at
    // the end of it all it's written here to the frame buffer
    // this frame buffer just holds pixels as long as we don't change view or
    // receive new data, so it can be continuously read from as far as the HDMI
    // is concerned. so no additional pipelining to sync with heatmap / test
    // outputs is needed! (there's just some latency in our system from receive
    // -> display on screen, but is <1us).
    xilinx_true_dual_port_read_first_2_clock_ram #(
        .RAM_WIDTH(8),
        .RAM_DEPTH(WORD_DEPTH),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE")
    ) frame_buffer (
        // Port A: write from pc_renderer
        .clka(clk_100_passthrough),
        .addra(fb_write_addr),
        .dina(fb_din),
        .wea(fb_wea),
        .ena(1'b1),
        .rsta(1'b0),
        .regcea(1'b1),
        .douta(), // nothing b/c port a is write

        // Port B: read to HDMI at pixel_clk
        .clkb(clk_pixel),
        .addrb(heatmap_word_addr), // already computed from h_count and v_count
        .dinb('0), // nothing b/c port b is read
        .web(1'b0),
        .enb(1'b1),
        .rstb(sys_rst),
        .regceb(1'b1),
        .doutb(hdmi_lum)
    );

    // ------------ END RENDERING --------------

    // Output MUX for what we'll see
    always_comb begin
        if (~sw[2])begin 
            red = tp_r_d;
            green = tp_g_d;
            blue = tp_b_d;
        end else if (sw[3]) begin
            red = hdmi_lum;
            green = hdmi_lum;
            blue = hdmi_lum;
        end else begin
            red = hm_r;
            green = hm_g;
            blue = hm_b;
        end 
    end
 
    logic [9:0] tmds_10b [0:2]; //output of each TMDS encoder!
    logic tmds_signal [2:0]; //output of each TMDS serializer!
 
    //three tmds_encoders (blue, green, red)
    //note green should have no control signal like red
    //the blue channel DOES carry the two sync signals (fully its responsibility):
    //  * control[0] = horizontal sync signal
    //  * control[1] = vertical sync signal
 
    tmds_encoder tmds_red(
        .clk(clk_pixel),
        .rst(sys_rst),
        .video_data(red),
        .control(2'b0),
        .video_enable(active_draw_d),
        .tmds(tmds_10b[2]));

    tmds_encoder tmds_green(
        .clk(clk_pixel),
        .rst(sys_rst),
        .video_data(green),
        .control(2'b0),
        .video_enable(active_draw_d),
        .tmds(tmds_10b[1]));

    tmds_encoder tmds_blue(
        .clk(clk_pixel),
        .rst(sys_rst),
        .video_data(blue),
        .control({v_sync_d, h_sync_d}),
        .video_enable(active_draw_d),
        .tmds(tmds_10b[0]));
 
    //three tmds_serializers (blue, green, red):
    tmds_serializer red_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst),
        .tmds_in(tmds_10b[2]),
        .tmds_out(tmds_signal[2]));
 
    tmds_serializer green_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst),
        .tmds_in(tmds_10b[1]),
        .tmds_out(tmds_signal[1]));
    
    tmds_serializer blue_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst),
        .tmds_in(tmds_10b[0]),
        .tmds_out(tmds_signal[0]));

    //output buffers generating differential signals:
    //three for the r,g,b signals and one that is at the pixel clock rate
    //the HDMI receivers use recover logic coupled with the control signals asserted
    //during blanking and sync periods to synchronize their faster bit clocks off
    //of the slower pixel clock (so they can recover a clock of about 742.5 MHz from
    //the slower 74.25 MHz clock)
    OBUFDS OBUFDS_blue (.I(tmds_signal[0]), .O(hdmi_tx_p[0]), .OB(hdmi_tx_n[0]));
    OBUFDS OBUFDS_green(.I(tmds_signal[1]), .O(hdmi_tx_p[1]), .OB(hdmi_tx_n[1]));
    OBUFDS OBUFDS_red  (.I(tmds_signal[2]), .O(hdmi_tx_p[2]), .OB(hdmi_tx_n[2]));
    OBUFDS OBUFDS_clock(.I(clk_pixel), .O(hdmi_clk_p), .OB(hdmi_clk_n));
 
endmodule // top_level
`default_nettype wire