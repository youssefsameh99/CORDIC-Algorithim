clc;
clear;

%% =========================================================
% Fixed-point parameters
%% =========================================================
WIDTH = 34;        % Q1.32
ITERATIONS = 32;
QANG = 27;         % angle Q5.27
QXY  = 32;         % x/y fractional bits

%% =========================================================
% Constants in Q5.27
%% =========================================================
PI      = int64(421657428);
PI_2    = int64(210828714);
TWO_PI  = int64(843314857);
THREE_PI_2 = PI + PI_2;

%% =========================================================
% atan table (Q5.27)
%% =========================================================
atan_table = int64([
    105414357
    62322513
    32941999
    16745891
    8409277
    4204726
    2102476
    1051237
    525618
    262809
    131404
    65702
    32851
    16425
    8213
    4107
    2054
    1027
    514
    257
    128
    64
    32
    16
    8
    4
    2
    1
    0
    0
    0
    0
]);

%% =========================================================
% CORDIC gain compensation (Q1.32) — EXACT RTL MATCH
%% =========================================================
x0 = int64(2611923442);
y0 = int64(0);

%% =========================================================
% Test angles: corner + overflow + boundary
%% =========================================================
base_angles = int64([
    0
    PI_2
    PI
    THREE_PI_2
    TWO_PI
    TWO_PI + 1
    TWO_PI + PI_2
    -1
    -PI_2
    -PI
    -PI - PI_2
    int64(2147483647)     % max Q5.27
    int64(-2147483648)    % min Q5.27
]);

%% =========================================================
% Random test angles
%% =========================================================
N = 20;
rand_angles = int64(randi([-double(TWO_PI), double(TWO_PI)-1], N, 1));

% Save random angles for Verilog TB (HEX, 32-bit)
rand_u32 = typecast(rand_angles, 'uint32');
writematrix(dec2hex(rand_u32, 8), 'rand_angles.txt');

%% =========================================================
% Combine all test angles
%% =========================================================
all_angles = [base_angles; rand_angles];

%% =========================================================
% Open golden results file
%% =========================================================
fid = fopen('golden_results.txt', 'w');

fprintf("---- MATLAB GOLDEN MODEL ----\n");

%% =========================================================
% Main golden-model loop
%% =========================================================
for a = all_angles.'

    % -----------------------------
    % Normalize to [0, 2π)
    % -----------------------------
    if a < 0
        angle_norm = a + TWO_PI;
    elseif a >= TWO_PI
        angle_norm = a - TWO_PI;
    else
        angle_norm = a;
    end

    % -----------------------------
    % Fold to [0, π/2]
    % -----------------------------
    if angle_norm <= PI_2
        quadrant = 0;
        z = angle_norm;
    elseif angle_norm <= PI
        quadrant = 1;
        z = PI - angle_norm;
    elseif angle_norm <= THREE_PI_2
        quadrant = 2;
        z = angle_norm - PI;
    else
        quadrant = 3;
        z = TWO_PI - angle_norm;
    end

    % -----------------------------
    % CORDIC iterations
    % -----------------------------
    x = x0;
    y = y0;

    for i = 0:ITERATIONS-1
        if z >= 0
            x_new = x - bitshift(y, -i);
            y_new = y + bitshift(x, -i);
            z = z - atan_table(i+1);
        else
            x_new = x + bitshift(y, -i);
            y_new = y - bitshift(x, -i);
            z = z + atan_table(i+1);
        end
        x = x_new;
        y = y_new;
    end

    % -----------------------------
    % Quadrant correction
    % -----------------------------
    switch quadrant
        case 0
            cos_v =  x;  sin_v =  y;
        case 1
            cos_v = -x;  sin_v =  y;
        case 2
            cos_v = -x;  sin_v = -y;
        case 3
            cos_v =  x;  sin_v = -y;
    end

    % -----------------------------
    % Print + write golden file
    % -----------------------------
    fprintf("angle=%12d  cos=%12d  sin=%12d\n", a, cos_v, sin_v);
    fprintf(fid, "%d %d %d\n", a, cos_v, sin_v);
end

fclose(fid);

fprintf("---- END MATLAB MODEL ----\n");