
clear; clc;

fprintf('===== Sun 2026 Aerodynamic Validation =====\n');

% Illustrative inputs for checking the equations only
rho = 0.02;
V = 1700;
Sref = 334.73;
chord = 24.384;

CL = 0.4;
CD = 0.15;
Cm = 0.02;

alpha = deg2rad(5);
Xcg = 0;

[L, D, MA] = IEEE_Sun2026_AerodynamicModel.computeForces( ...
    rho, V, Sref, chord, CL, CD, Cm, alpha, Xcg);

qbar = 0.5 * rho * V^2;

assert(abs(L - qbar*Sref*CL) < 1e-6);
assert(abs(D - qbar*Sref*CD) < 1e-6);
assert(abs(MA - qbar*Sref*chord*Cm) < 1e-6);

fprintf('Dynamic pressure: %.3f Pa\n', qbar);
fprintf('Lift: %.3f N\n', L);
fprintf('Drag: %.3f N\n', D);
fprintf('Pitching moment: %.3f N.m\n', MA);

fprintf('All basic aerodynamic checks PASSED.\n');



%% Aerodynamic Coefficient Decomposition Validation

fprintf('\n--- Coefficient Decomposition Validation ---\n');

% Illustrative aerodynamic coefficient components
CL_alpha = 0.40;
CD_alpha = 0.15;
Cm_alpha = 0.02;

CL_elevon = 0.01;
CD_elevon = 0.005;
Cm_elevon = -0.003;

Cm_q = -0.5;

% Flight conditions
qPitch = 0.02;   % rad/s
V = 1700;        % m/s
chord = 24.384;  % m

[CL_total, CD_total, Cm_total] = ...
    IEEE_Sun2026_AerodynamicModel.combineCoefficients( ...
    CL_alpha, CD_alpha, Cm_alpha, ...
    CL_elevon, CD_elevon, Cm_elevon, ...
    Cm_q, qPitch, chord, V);

% Independently calculated expected values
qPitchBar = qPitch * chord / (2 * V);

CL_expected = 0.42;
CD_expected = 0.16;
Cm_expected = 0.014 + Cm_q * qPitchBar;

assert(abs(CL_total - CL_expected) < 1e-10);
assert(abs(CD_total - CD_expected) < 1e-10);
assert(abs(Cm_total - Cm_expected) < 1e-10);

fprintf('Total CL: %.6f\n', CL_total);
fprintf('Total CD: %.6f\n', CD_total);
fprintf('Total Cm: %.6f\n', Cm_total);

fprintf('Coefficient decomposition validation PASSED.\n');
