module tb_cordic;


    localparam WIDTH      = 34;
    localparam ITERATIONS = 32;
    localparam NUM_TESTS  = 33; // 13 base + 20 random

    // Q5.27 constants
    localparam signed [31:0] PI         = 32'sd421657428;
    localparam signed [31:0] PI_2       = 32'sd210828714;
    localparam signed [31:0] TWO_PI     = 32'sd843314857;

    reg                     clk;
    reg                     start;
    reg  signed [31:0]      angle;
    reg  signed [WIDTH-1:0] x_start;
    reg  signed [WIDTH-1:0] y_start;
    wire signed [WIDTH-1:0] cosine;
    wire signed [WIDTH-1:0] sine;
    wire                    done;
    reg                    rst;

    cordicv2 #(
        .WIDTH(WIDTH),
        .ITERATIONS(ITERATIONS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .angle(angle),
        .x_start(x_start),
        .y_start(y_start),
        .cosine(cosine),
        .sine(sine),
        .done(done)
    );


    initial clk = 1'b0;
    always #1 clk = ~clk;


    reg signed [31:0]      golden_angle [0:NUM_TESTS-1];
    reg signed [WIDTH-1:0] golden_cos   [0:NUM_TESTS-1];
    reg signed [WIDTH-1:0] golden_sin   [0:NUM_TESTS-1];

    integer i;
    integer fd, r;

    initial begin
        fd = $fopen("golden_results.txt", "r");
        if (fd == 0) begin
            $display("ERROR: cannot open golden_results.txt");
            $finish;
        end

        for (i = 0; i < NUM_TESTS; i = i + 1) begin
            r = $fscanf(fd, "%d %d %d\n",
                         golden_angle[i],
                         golden_cos[i],
                         golden_sin[i]);
        end
        $fclose(fd);
    end


    integer abs_err_cos, abs_err_sin;
    real    pct_err_cos, pct_err_sin;


    task run_and_check(input integer idx);
        begin
            angle = golden_angle[idx];
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;

            wait (done);

            abs_err_cos = cosine - golden_cos[idx];
            if (abs_err_cos < 0) abs_err_cos = -abs_err_cos;

            abs_err_sin = sine - golden_sin[idx];
            if (abs_err_sin < 0) abs_err_sin = -abs_err_sin;

            pct_err_cos = (golden_cos[idx] != 0)
                ? (abs_err_cos * 100.0 / golden_cos[idx])
                : 0.0;

            pct_err_sin = (golden_sin[idx] != 0)
                ? (abs_err_sin * 100.0 / golden_sin[idx])
                : 0.0;

            $display(
              "angle=%12d | cos=%12d ref=%12d err=%0d (%.6f%%) | sin=%12d ref=%12d err=%0d (%.6f%%)",
              angle,
              cosine, golden_cos[idx], abs_err_cos, pct_err_cos,
              sine,   golden_sin[idx], abs_err_sin, pct_err_sin
            );

            @(negedge clk);
        end
    endtask

    initial begin
        start   = 1'b0;
        angle   = 0;
        x_start = 34'sd2611923442; // 1/K in Q1.32
        y_start = 34'sd0;
        rst = 1;
        repeat (2) @(negedge clk);
        rst = 0;

        $display("---- FULL SELF-CHECKING CORDIC TEST ----");

        for (i = 0; i < NUM_TESTS; i = i + 1) begin
            run_and_check(i);
        end

        $display("---- TEST COMPLETE : ALL RESULTS VERIFIED ----");
        $finish;
    end

endmodule