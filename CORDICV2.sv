module cordicv2 #(
    parameter WIDTH = 34,
    parameter ITERATIONS = 32
)(
    input  wire                    clk,
    input  wire                   rst,
    input  wire                    start,
    input  wire signed [31:0]       angle,    // Q5.27
    input  wire signed [WIDTH-1:0]  x_start,  // Q1.(WIDTH-2), pre-scaled by 1/K
    input  wire signed [WIDTH-1:0]  y_start,  // Q1.(WIDTH-2)
    output reg  signed [WIDTH-1:0]  cosine,
    output reg  signed [WIDTH-1:0]  sine,
    output reg                     done
);

    reg signed [WIDTH-1:0] x [0:ITERATIONS];
    reg signed [WIDTH-1:0] y [0:ITERATIONS];
    reg signed [31:0]      z [0:ITERATIONS];

    reg [$clog2(ITERATIONS):0] iter;
    reg busy;
    localparam signed [31:0] PI           = 32'sd421657428;
    localparam signed [31:0] PI_2         = 32'sd210828714;
    localparam signed [31:0] TWO_PI       = 32'sd843314857;
    localparam signed [31:0] THREE_PI_2   = PI + PI_2;


    localparam signed [31:0] atan_table [0:31] = '{
        32'sd105414357, // atan(2^-0)
        32'sd62322513,  // atan(2^-1)
        32'sd32941999,  // atan(2^-2)
        32'sd16745891,  // atan(2^-3)
        32'sd8409277,   // atan(2^-4)
        32'sd4204726,   // atan(2^-5)
        32'sd2102476,   // atan(2^-6)
        32'sd1051237,   // atan(2^-7)
        32'sd525618,    // atan(2^-8)
        32'sd262809,    // atan(2^-9)
        32'sd131404,    // atan(2^-10)
        32'sd65702,     // atan(2^-11)
        32'sd32851,     // atan(2^-12)
        32'sd16425,     // atan(2^-13)
        32'sd8213,      // atan(2^-14)
        32'sd4107,      // atan(2^-15)
        32'sd2054,      // atan(2^-16)
        32'sd1027,      // atan(2^-17)
        32'sd514,       // atan(2^-18)
        32'sd257,       // atan(2^-19)
        32'sd128,       // atan(2^-20)
        32'sd64,        // atan(2^-21)
        32'sd32,        // atan(2^-22)
        32'sd16,        // atan(2^-23)
        32'sd8,         // atan(2^-24)
        32'sd4,         // atan(2^-25)
        32'sd2,         // atan(2^-26)
        32'sd1,         // atan(2^-27)
        32'sd0,         // atan(2^-28)
        32'sd0,         // atan(2^-29)
        32'sd0,         // atan(2^-30)
        32'sd0          // atan(2^-31)
    };

    reg signed [31:0] angle_norm;
    reg signed [31:0] angle_fold;
    reg [1:0]         quadrant;
    //Quadrant select + folding to 0-2pi
    always @(*) begin
        if (angle < 0)
            angle_norm = angle + TWO_PI;
        else if (angle >= TWO_PI)
            angle_norm = angle - TWO_PI;
        else
            angle_norm = angle;

        if (angle_norm <= PI_2) begin
            quadrant    = 2'd0;
            angle_fold  = angle_norm;
        end
        else if (angle_norm <= PI) begin
            quadrant    = 2'd1;
            angle_fold  = PI - angle_norm;
        end
        else if (angle_norm <= THREE_PI_2) begin
            quadrant    = 2'd2;
            angle_fold  = angle_norm - PI;
        end
        else begin
            quadrant    = 2'd3;
            angle_fold  = TWO_PI - angle_norm;
        end
    end


    reg signed [31:0] angle_latched;
    reg [1:0]         quadrant_latched;

    //cordic main algorithim
    always @(posedge clk) begin
        if(rst) begin
            busy = 1'b0;
            done = 1'b0;
        end
        done <= 1'b0;

        if (start && !busy) begin
            angle_latched    <= angle_fold;
            quadrant_latched <= quadrant;

            x[0]   <= x_start;
            y[0]   <= y_start;
            z[0]   <= angle_fold;

            iter   <= 0;
            busy   <= 1'b1;
        end
        else if (busy && iter < ITERATIONS) begin
            if (z[iter] >= 0) begin
                x[iter+1] <= x[iter] - (y[iter] >>> iter);
                y[iter+1] <= y[iter] + (x[iter] >>> iter);
                z[iter+1] <= z[iter] - atan_table[iter];
            end
            else begin
                x[iter+1] <= x[iter] + (y[iter] >>> iter);
                y[iter+1] <= y[iter] - (x[iter] >>> iter);
                z[iter+1] <= z[iter] + atan_table[iter];
            end
            iter <= iter + 1;
        end
        else if (busy) begin
            case (quadrant_latched)
                2'd0: begin
                    cosine <=  x[ITERATIONS];
                    sine   <=  y[ITERATIONS];
                end
                2'd1: begin
                    cosine <= -x[ITERATIONS];
                    sine   <=  y[ITERATIONS];
                end
                2'd2: begin
                    cosine <= -x[ITERATIONS];
                    sine   <= -y[ITERATIONS];
                end
                2'd3: begin
                    cosine <=  x[ITERATIONS];
                    sine   <= -y[ITERATIONS];
                end
            endcase

            busy <= 1'b0;
            done <= 1'b1;
        end
    end

endmodule