module tm_choice (
        input wire [7:0] d, //data byte in
        output logic [8:0] q_m //transition minimized output
    );
 
    logic [3:0] sum;
    
    logic option;


  

    always_comb begin
        sum = 4'b0000;
        for (int i = 0; i < 8; i = i + 1) begin
            sum = sum + d[i];
        end
        q_m[0] = d[0];
        if (sum > 4 || (sum == 4 && d[0] == 0)) begin
            option = 1'b0; // option 2
        end else begin
            option = 1'b1; // option 1
        end

        for (int i = 1; i < 8; i = i + 1) begin
            if (!option) begin
                q_m[i] = ~(d[i] ^ q_m[i - 1]);
                //option 2
            end else begin 
                q_m[i] = d[i] ^ q_m[i - 1];
                //option 1
            end
        end

        q_m[8] = option;
    end

endmodule