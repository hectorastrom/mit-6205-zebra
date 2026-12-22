`default_nettype none

module tm_choice (
        input wire [7:0] d, //data byte in
        output logic [8:0] q_m //transition minimized output
    );
    
    logic [3:0] n_ones; // max value 8
    always_comb begin
        // compute n_ones
        n_ones = 0;
        for (int i = 0; i < 8; i ++) begin
            n_ones = n_ones + d[i];
        end

        // branching + q_m assignment
        if (n_ones > 4 || (n_ones == 4 && !d[0])) begin
            q_m[0] = d[0];
            for (int i = 1; i < 8; i++) begin
                    q_m[i] = q_m[i-1] ~^ d[i];
            end
            q_m[8] = 0; 
        end
        else begin
            q_m[0] = d[0];
            for (int i = 1; i < 8; i++) begin
                q_m[i] = q_m[i-1] ^ d[i];
            end
            q_m[8] = 1;
        end 
    end
endmodule

`default_nettype wire