`timescale 1ns/1ps

module nand2_delay(output y, input a, input b);
    nand #(2) g1(y, a, b);
endmodule

module nand3_delay(output y, input a, input b, input c);
    nand #(2) g1(y, a, b, c);
endmodule

module not_delay(output y, input a);
    not #(1) g1(y, a);
endmodule

module and2_delay(output y, input a, input b);
    wire n1;
    nand #(2) g1(n1, a, b);
    not #(1) g2(y, n1);
endmodule

module or2_delay(output y, input a, input b);
    wire n1, n2;
    not #(1) g1(n1, a);
    not #(1) g2(n2, b);
    nand #(2) g3(y, n1, n2);
endmodule

module xor2_delay(output y, input a, input b);
    wire n1, n2, n3;
    nand #(2) g1(n1, a, b);
    nand #(2) g2(n2, a, n1);
    nand #(2) g3(n3, b, n1);
    nand #(2) g4(y, n2, n3);
endmodule

module d_ff_nand(
    output q,
    output qn,
    input d,
    input clk,
    input reset
);
    wire clk_n;
    wire d_n;
    wire master_q, master_qn;
    wire slave_d, slave_dn;
    wire reset_n;
    
    not_delay inv_clk(clk_n, clk);
    not_delay inv_d(d_n, d);
    not_delay inv_reset(reset_n, reset);
    
    wire m1, m2;
    nand3_delay n1(m1, d, clk_n, reset_n);
    nand3_delay n2(m2, d_n, clk_n, reset_n);
    nand2_delay n3(master_q, m1, master_qn);
    nand3_delay n4(master_qn, m2, master_q, reset_n);
    
    wire s1, s2;
    nand3_delay n5(s1, master_q, clk, reset_n);
    nand3_delay n6(s2, master_qn, clk, reset_n);
    nand2_delay n7(slave_d, s1, slave_dn);
    nand3_delay n8(slave_dn, s2, slave_d, reset_n);
    
    assign q = slave_d;
    assign qn = slave_dn;
endmodule

module jk_ff(
    output q,
    output qn,
    input j,
    input k,
    input clk,
    input reset
);
    wire d_input;
    wire q_internal, qn_internal;
    wire j_and_qn, notk_and_q;
    wire k_n;
    
    not_delay inv_k(k_n, k);
    and2_delay a1(j_and_qn, j, qn_internal);
    and2_delay a2(notk_and_q, k_n, q_internal);
    or2_delay o1(d_input, j_and_qn, notk_and_q);
    
    d_ff_nand dff(
        .q(q_internal),
        .qn(qn_internal),
        .d(d_input),
        .clk(clk),
        .reset(reset)
    );
    assign q = q_internal;
    assign qn = qn_internal;
endmodule

module twos_complement_serial(
    input wire x,
    input wire r,
    input wire clk,
    output wire y
);
    wire state_q, state_qn;
    wire j_input, k_input;
    
    assign j_input = x;
    assign k_input = 1'b0;
    jk_ff state_ff(
        .q(state_q),
        .qn(state_qn),
        .j(j_input),
        .k(k_input),
        .clk(clk),
        .reset(r)
    );
    xor2_delay output_xor(y, state_q, x);
    
endmodule

module tb_clock_speed_test;
    reg x, r, clk;
    wire y;
    reg [7:0] test_input;
    reg [7:0] expected_output;
    reg [7:0] actual_output;
    integer i;
    real clock_period;
    integer errors;
    
    twos_complement_serial dut(
        .x(x),
        .r(r),
        .clk(clk),
        .y(y)
    );
    initial begin
        clk = 0;
        forever #(clock_period/2) clk = ~clk;
    end
    
    task test_at_frequency(input real freq_mhz);
        begin
            clock_period = 1000.0 / freq_mhz;
            errors = 0;
            $display("\n========================================");
            $display("Testing at %.2f MHz (period = %.2f ns)", freq_mhz, clock_period);
            $display("========================================");
            
            #(clock_period * 10);
            
            test_input = 8'b11001011;
            expected_output = 8'b00110101;
            
            for (i = 0; i < 8; i = i + 1) begin
                @(negedge clk);
                if (i == 0) r = 1;
                else r = 0;
                x = test_input[i];
                
                @(posedge clk);
                #(clock_period - 1);
                actual_output[i] = y;
                
                if (actual_output[i] !== expected_output[i]) begin
                    errors = errors + 1;
                    $display("Bit %0d: expected %b, got %b - ERROR", i, expected_output[i], actual_output[i]);
                end else begin
                    $display("Bit %0d: expected %b, got %b - OK", i, expected_output[i], actual_output[i]);
                end
            end
            
            #(clock_period * 2);
            if (errors == 0) begin
                $display(">>> PASS: All bits correct at %.2f MHz <<<", freq_mhz);
            end else begin
                $display(">>> FAIL: %0d errors at %.2f MHz <<<", errors, freq_mhz);
            end
        end
    endtask
    
    initial begin
        $dumpfile("clock_speed_test.vcd");
        $dumpvars(0, tb_clock_speed_test);
        
        x = 0; r = 0;
        clock_period = 50.0;
        
        #100;
        
        test_at_frequency(5.0);
        test_at_frequency(10.0);
        test_at_frequency(15.0);
        test_at_frequency(20.0);
        test_at_frequency(25.0);
        test_at_frequency(30.0);
        test_at_frequency(35.0);
        test_at_frequency(40.0);
        test_at_frequency(45.0);
        test_at_frequency(50.0);
        test_at_frequency(60.0);
        test_at_frequency(70.0);
        test_at_frequency(80.0);
        test_at_frequency(90.0);
        test_at_frequency(100.0);
        
        $display("\n========================================");
        $display("Clock Speed Testing Complete");
        $display("========================================");
        
        $finish;
    end
endmodule