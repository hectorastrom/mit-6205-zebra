`timescale 1ns / 1ps
`default_nettype none

module top_level
    (
        input wire          clk_100mhz,
        output logic [10:0] led,
        // camera bus
        input wire [7:0]    camera_d, // 8 parallel data wires
        output logic        cam_xclk, // XC driving camera
        input wire          cam_h_sync, // camera h_sync wire
        input wire          cam_v_sync, // camera v_sync wire
        input wire          cam_pclk, // camera pixel clock
        inout wire          i2c_scl, // i2c inout clock
        inout wire          i2c_sda, // i2c inout data
        input wire [5:0]    sw,
        input wire [3:0]    btn,
        output logic [2:0]  rgb0,
        // seven segment
        output logic [3:0]  ss0_an,//anode control for upper four digits of seven-seg display
        output logic [3:0]  ss1_an,//anode control for lower four digits of seven-seg display
        output logic [6:0]  ss0_c, //cathode controls for the segments of upper four digits
        output logic [6:0]  ss1_c, //cathod controls for the segments of lower four digits
        // hdmi port
        output logic [2:0]  hdmi_tx_p, //hdmi output signals (positives) (blue, green, red)
        output logic [2:0]  hdmi_tx_n, //hdmi output signals (negatives) (blue, green, red)
        output logic        hdmi_clk_p, hdmi_clk_n, //differential hdmi clock
        output logic spi_copi,
        output logic spi_dclk,
        output logic spi_cs,
        output logic uart_txd
    );
    // Filename defining the commands we send to the camera on startup
    localparam CAMERA_SETTINGS_FILE = "rom.mem";
    // IF your camera feed comes out upside-down, download the alternate
    // memory file from the checkoff site, and replace "rom.mem" here
    // with "rom_vflip.mem".



    // shut up those RGBs

    // Clock and Reset Signals
    logic          sys_rst_camera;
    logic          sys_rst_pixel;

    logic          clk_camera;
    logic          clk_pixel;
    logic          clk_5x;
    logic          clk_xc;

    logic clk_camera_locked;

    logic          clk_100_passthrough;

    logic [5:0] sw_c;
    logic [5:0] thresh;

    // clocking wizards to generate the clock speeds we need for our different domains
    // clk_camera: 200MHz, fast enough to comfortably sample the cameera's PCLK (50MHz)
    cw_hdmi_clk_wiz wizard_hdmi(
        .sysclk(clk_100_passthrough),
        .clk_pixel(clk_pixel),
        .clk_tmds(clk_5x),
        .locked(),
        .reset(0)
    );

    cw_fast_clk_wiz wizard_migcam(
        .clk_in1(clk_100mhz),
        .clk_camera(clk_camera),
        .locked(clk_camera_locked),
        .clk_xc(clk_xc),
        .clk_100(clk_100_passthrough),
        .clk_mig(),
        .reset(0)
    );

    // assign camera's xclk to pmod port: drive the operating clock of the camera!
    // this port also is specifically set to high drive by the XDC file.
    assign cam_xclk = clk_xc;
    //assign sys_rst_camera = btn[0]; //use for resetting camera side of logic
    //assign sys_rst_pixel = btn[0]; //use for resetting hdmi/draw side of logic


    // video signal generator signals
    logic           h_sync_hdmi;
    logic           v_sync_hdmi;
    logic [10:0]    h_count_hdmi;
    logic [9:0]     v_count_hdmi;
    logic           active_draw_hdmi;
    logic           new_frame_hdmi;
    logic [5:0]     frame_count_hdmi;

    // rgb output values

    // ** Handling input from the camera **

    // synchronizers to prevent metastability
    logic [7:0]     camera_d_buf [1:0];
    logic           cam_h_sync_buf [1:0];
    logic           cam_v_sync_buf [1:0];
    logic           cam_pclk_buf [1:0];

    logic           sys_rst_camera_buf [1:0];
    logic           sys_rst_pixel_buf [1:0];

    always_ff @(posedge clk_pixel )begin
        sys_rst_pixel_buf <= {btn[0], sys_rst_pixel_buf[1]};
    end
    assign sys_rst_pixel = sys_rst_pixel_buf[0];

    always_ff @(posedge clk_camera) begin
        camera_d_buf <= {camera_d, camera_d_buf[1]};
        cam_pclk_buf <= {cam_pclk, cam_pclk_buf[1]};
        cam_h_sync_buf <= {cam_h_sync, cam_h_sync_buf[1]};
        cam_v_sync_buf <= {cam_v_sync, cam_v_sync_buf[1]};
        sys_rst_camera_buf <= {btn[0], sys_rst_camera_buf[1]};
    end

    assign sys_rst_camera = sys_rst_camera_buf[0] || !clk_camera_locked;

    logic [10:0]    camera_h_count;
    logic [9:0]     camera_v_count;
    logic [15:0]    camera_pixel;
    logic           camera_valid;

    // your pixel_reconstruct module, from the exercise!
    // hook it up to buffered inputs.
    pixel_reconstruct m_pixel_reconstruct(
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .camera_pclk(cam_pclk_buf[0]),
        .camera_h_sync(cam_h_sync_buf[0]),
        .camera_v_sync(cam_v_sync_buf[0]),
        .camera_data(camera_d_buf[0]),
        .pixel_valid(camera_valid),
        .pixel_h_count(camera_h_count),
        .pixel_v_count(camera_v_count),
        .pixel_data(camera_pixel)
    );

   



    logic sending;
    logic [1:0] camera_button_sync;
    logic [7:0] gray, gray_n;
    logic [15:0] r_t, g_t, b_t, r_n, g_n, b_n;
    logic [10:0] h_pipe [1:0];
    logic [9:0] v_pipe [1:0];
    logic [1:0] valid_pipe;
    logic [8:0] ds_h;
    logic [7:0] ds_v;
    logic [7:0] ds_gray;
    logic ds_valid;

    logic vs_prev;
    logic frame_edge;
    logic scan_start;
    logic en, solid, white, done;
    logic [1:0] phase;
    logic [3:0] bit_idx;
    logic [15:0] rd_addr;
    logic [9:0] rd_data;
    logic [9:0] data_out;
    logic valid_out;
    logic [1:0] dump_sync;
    logic dump_prev, dump, dump_n, tx_busy, tx_go, rbusy;
    logic [9:0] word, word_n;
    logic [1:0] nb, nb_n;
    logic [7:0] tx_byte;

    always_ff @(posedge clk_camera) begin
        vs_prev <= cam_v_sync_buf[0];
    end

    assign frame_edge = cam_v_sync_buf[0] && !vs_prev;
    assign scan_start = camera_button_sync[0] && !sending;

    logic spi_busy;
    logic [15:0] cs_pipe;

    always_ff @(posedge clk_camera) begin
        cs_pipe <= {cs_pipe[14:0], spi_cs};
    end

    assign spi_busy = !(&cs_pipe);

    always_comb begin
        tx_go = (nb != 0) && !tx_busy;
        if (nb == 2) begin
            tx_byte = {6'b0, word[9:8]};
        end else begin
            tx_byte = word[7:0];
        end
        if (dump) begin
            rbusy = (nb != 0) || tx_busy;
        end else begin
            rbusy = spi_busy;
        end
        if (sys_rst_camera) begin
            dump_n = 0;
        end else if (dump_sync[0] && !dump_prev && !sending) begin
            dump_n = 1;
        end else if (done) begin
            dump_n = 0;
        end else begin
            dump_n = dump;
        end
        word_n = word;
        if (sys_rst_camera) begin
            nb_n = 0;
        end else if (valid_out && dump) begin
            word_n = data_out;
            nb_n = 2;
        end else if (tx_go) begin
            nb_n = nb - 1;
        end else begin
            nb_n = nb;
        end
    end

    spi_con #(.DATA_WIDTH(10), .DATA_CLK_PERIOD(40)) my_spi (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .data_in(data_out),
        .trigger(valid_out && !dump),
        .data_out(),
        .data_valid(),
        .copi(spi_copi),
        .cipo(1'b0),
        .dclk(spi_dclk),
        .cs(spi_cs)
    );

    always_comb begin


        r_n = 16'd77*{camera_pixel[15:11],3'b0};
        g_n = 16'd150*{camera_pixel[10:5],2'b0};
        b_n = 16'd29*{camera_pixel[4:0],3'b0};
        gray_n = (r_t + g_t + b_t) >> 8;
    end

    always_ff @(posedge clk_camera) begin
        camera_button_sync <= {btn[3], camera_button_sync[1]};
        h_pipe <= {camera_h_count, h_pipe[1]};
        v_pipe <= {camera_v_count, v_pipe[1]};
        valid_pipe <= {camera_valid, valid_pipe[1]};
        r_t <= r_n;
        g_t <= g_n;
        b_t <= b_n;
        gray <= gray_n;
        sw_c <= sw;
        thresh <= sw_c;
        dump_sync <= {btn[1], dump_sync[1]};
        dump_prev <= dump_sync[0];
        dump <= dump_n;
        word <= word_n;
        nb <= nb_n;
    end

    scan_fsm #(.N(5)) my_scan_fsm (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .start(scan_start),
        .frame_edge(frame_edge),
        .en(en),
        .phase(phase),
        .bit_idx(bit_idx),
        .solid(solid),
        .white(white),
        .done(done)
    );

    downsample my_downsample (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .valid_in(valid_pipe[0]),
        .h_in(h_pipe[0]),
        .v_in(v_pipe[0]),
        .gray_in(gray),
        .valid_out(ds_valid),
        .h_out(ds_h),
        .v_out(ds_v),
        .gray_out(ds_gray)
    );



    scan_decoder my_scan_decoder (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .valid_in(ds_valid),
        .h_in(ds_h),
        .v_in(ds_v),
        .gray_in(ds_gray),
        .en(en),
        .phase(phase),
        .bit_idx(bit_idx),
        .thresh(thresh),
        .rd_addr(rd_addr),
        .rd_data(rd_data)
    );


    
    scan_readout my_scan_readout (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .start(done || (dump_sync[0] && !dump_prev)),
        .busy(rbusy),
        .rd_data(rd_data),
        .rd_addr(rd_addr),
        .data_out(data_out),
        .valid_out(valid_out),
        .sending(sending)
    );

    uart_transmit #(.INPUT_CLOCK_FREQ(200_000_000), .BAUD_RATE(115200)) my_uart (
        .clk(clk_camera),
        .rst(sys_rst_camera),
        .din(tx_byte),
        .trigger(tx_go),
        .busy(tx_busy),
        .dout(uart_txd)
    );



    // HDMI video signal generator
    video_sig_gen vsg(
        .pixel_clk(clk_pixel),
        .rst(sys_rst_pixel),
        .h_count(h_count_hdmi),
        .v_count(v_count_hdmi),
        .v_sync(v_sync_hdmi),
        .h_sync(h_sync_hdmi),
        .new_frame(new_frame_hdmi),
        .active_draw(active_draw_hdmi),
        .frame_count(frame_count_hdmi)
    );



    // HDMI Output: just like before!

    logic [9:0] tmds_10b [0:2]; //output of each TMDS encoder!
    logic       tmds_signal [2:0]; //output of each TMDS serializer!

    //three tmds_encoders (blue, green, red)
    //note green should have no control signal like red
    //the blue channel DOES carry the two sync signals:
    //  * control[0] = horizontal sync signal
    //  * control[1] = vertical sync signal

    logic active_draw_pipe [0:0];
    logic h_sync_pipe;
    logic v_sync_pipe;


    always_ff @(posedge clk_pixel)begin
        active_draw_pipe[0] <= active_draw_hdmi;
        h_sync_pipe <= h_sync_hdmi;
        v_sync_pipe <= v_sync_hdmi;
    end

    logic solid_s [1:0];
    logic white_s [1:0];
    logic [3:0] bit_s [1:0];
    logic solid_p;
    logic white_p;
    logic [3:0] bit_p;

    always_ff @(posedge clk_pixel) begin
        solid_s <= {solid, solid_s[1]};
        white_s <= {white, white_s[1]};
        bit_s <= {bit_idx, bit_s[1]};
        if (new_frame_hdmi) begin
            solid_p <= solid_s[0];
            white_p <= white_s[0];
            bit_p <= bit_s[0];
        end
    end

    logic [5:0] sw_p;
    logic [5:0] sw_q;
    logic [3:0] t1; 
    logic [3:0] t0; 
    logic [3:0] p1;
    logic [3:0] p0;
    logic [7:0] an;
    logic [6:0] cat;

    always_ff @(posedge clk_pixel) begin
        sw_p <= sw;
        sw_q <= sw_p;
        t1 <= sw_q / 10;
        t0 <= sw_q % 10;
        p1 <= bit_p / 10;
        p0 <= bit_p % 10;
    end

    seven_segment_controller #(.COUNT_PERIOD(74250)) my_seg (
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .val({8'h00, p1, p0, 8'h00, t1, t0}),
        .cat(cat),
        .an(an)
    );

    assign ss0_an = an[7:4];
    assign ss1_an = an[3:0];
    assign ss0_c = cat;
    assign ss1_c = cat;

    logic [7:0] gen_red; 
    logic [7:0] gen_green;
    logic [7:0] gen_blue;

    graycode_generator my_generator (
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .h_count(h_count_hdmi),
        .graycode_index(bit_p),
        .black_white_bool(solid_p),
        .black_or_white(white_p),
        .valid_in(active_draw_hdmi),
        .valid_out(),
        .red(gen_red),
        .green(gen_green),
        .blue(gen_blue)
    );

    tmds_encoder tmds_red(
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .video_data(gen_red),
        .control(2'b0),
        .video_enable(active_draw_pipe[0]),
        .tmds(tmds_10b[2])
    );
    tmds_encoder tmds_green(
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .video_data(gen_green),
        .control(2'b0),
        .video_enable(active_draw_pipe[0]),
        .tmds(tmds_10b[1])
    );
    tmds_encoder tmds_blue(
        .clk(clk_pixel),
        .rst(sys_rst_pixel),
        .video_data(gen_blue),
        .control({v_sync_pipe, h_sync_pipe}),
        .video_enable(active_draw_pipe[0]),
        .tmds(tmds_10b[0])
    );


    //three tmds_serializers (blue, green, red):
    //MISSING: two more serializers for the green and blue tmds signals.
    tmds_serializer red_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[2]),
        .tmds_out(tmds_signal[2])
    );
    tmds_serializer green_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[1]),
        .tmds_out(tmds_signal[1])
    );
    tmds_serializer blue_ser(
        .clk_pixel(clk_pixel),
        .clk_5x(clk_5x),
        .rst(sys_rst_pixel),
        .tmds_in(tmds_10b[0]),
        .tmds_out(tmds_signal[0])
    );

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

    // Nothing To Touch Down Here:
    // register writes to the camera

    // The OV5640 has an I2C bus connected to the board, which is used
    // for setting all the hardware settings (gain, white balance,
    // compression, image quality, etc) needed to start the camera up.
    // We've taken care of setting these all these values for you:
    // "rom.mem" holds a sequence of bytes to be sent over I2C to get
    // the camera up and running, and we've written a design that sends
    // them just after a reset completes.

    // If the camera is not giving data, press your reset button.

    logic  cr_init_valid, cr_init_ready;

    logic request_config;
  
    localparam DELAY_CLOCK_CYCLES = 200_000_000 * 1;
    logic [$clog2(DELAY_CLOCK_CYCLES):0] count_delay;

    logic [1:0] camera_setup_btn_buf;
    
    always_ff @(posedge clk_camera) begin
        
        // synchronizer buffers for btn[2]
        camera_setup_btn_buf <= {btn[2], camera_setup_btn_buf[1]};

        // baby state machine; delay 1 second after button press, then inititate I2C command sequence
        if (sys_rst_camera) begin
            request_config <= 1'b0;
            cr_init_valid  <= 1'b0;
            count_delay <= 'b0;
        end else if (camera_setup_btn_buf[0]) begin // when btn[2] gets pressed
            request_config <= 1'b1;
            cr_init_valid  <= 1'b0;
            count_delay <= 'b0;
        end else if (request_config) begin
            if (count_delay >= DELAY_CLOCK_CYCLES) begin
                cr_init_valid  <= 1'b1;
                request_config <= 1'b0;
                count_delay <= 'b0;
            end else begin
                count_delay <= count_delay + 1;
            end
        end else if (cr_init_valid && cr_init_ready) begin
            cr_init_valid <= 1'b0;
            count_delay <= 'b0;
        end
    end

    logic [23:0] bram_dout;
    logic [7:0]  bram_addr;

    // ROM holding pre-built camera settings to send
    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(24),
        .RAM_DEPTH(256),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(CAMERA_SETTINGS_FILE)
    ) registers
    (
        .addra(bram_addr),     // Address bus, width determined from RAM_DEPTH
        .dina(24'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_camera),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst_camera), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(bram_dout)      // RAM output data, width determined from RAM_WIDTH
    );

    logic [23:0] registers_dout;
    logic [7:0]  registers_addr;
    assign registers_dout = bram_dout;
    assign bram_addr = registers_addr;

    logic       con_scl_i, con_scl_o, con_scl_t;
    logic       con_sda_i, con_sda_o, con_sda_t;

    // NOTE these also have pullup specified in the xdc file!
    // access our inouts properly as tri-state pins
    IOBUF IOBUF_scl (.I(con_scl_o), .IO(i2c_scl), .O(con_scl_i), .T(con_scl_t) );
    IOBUF IOBUF_sda (.I(con_sda_o), .IO(i2c_sda), .O(con_sda_i), .T(con_sda_t) );

    // provided module to send data BRAM -> I2C
    camera_registers crw
    (   .clk_in(clk_camera),
        .rst_in(sys_rst_camera),
        .init_valid(cr_init_valid),
        .init_ready(cr_init_ready),
        .scl_i(con_scl_i),
        .scl_o(con_scl_o),
        .scl_t(con_scl_t),
        .sda_i(con_sda_i),
        .sda_o(con_sda_o),
        .sda_t(con_sda_t),
        .bram_dout(registers_dout),
        .bram_addr(registers_addr)
    );
    // a handful of debug signals for writing to registers

    assign rgb0[0] = crw.bus_active;
    assign rgb0[2] = ~clk_camera_locked;
    assign rgb0[1] = sending;
  
    assign led[0] = cam_h_sync_buf[0];
    assign led[1] = cam_v_sync_buf[0];
    assign led[2] = cam_pclk_buf[0];
    assign led[3] = cr_init_valid;
    assign led[4] = cr_init_ready;
    assign led[5] = sending;
    assign led[6] = en;
    assign led[10:7] = bit_idx;
endmodule // top_level


`default_nettype wire

