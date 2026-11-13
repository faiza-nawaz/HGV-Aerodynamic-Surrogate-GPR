
%% InspectDFSWorstSplit.m
% Diagnose SVR and residual GPR contributions
% for a difficult DFS train/test split.

clear;
clc;
close all;

%% Project paths
scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

addpath(fullfile(projectRoot, 'Models'));

%% Select difficult case
vehicleName = 'CAV-L';
repeatNumber = 29;

dataPath = fullfile(projectRoot, ...
    'Data', 'CAVL_Observations.csv');

T = readtable(dataPath);

Mach = T.Mach(:);
alphaDeg = T.AlphaDeg(:);
CL = T.CL(:);
CD = T.CD(:);

%% Reproduce original split
n = numel(Mach);
nTrain = floor(0.70 * n);

rng(42 + repeatNumber - 1);

indices = randperm(n);

trainIdx = indices(1:nTrain);
testIdx = indices(nTrain+1:end);

Xtest = [Mach(testIdx), alphaDeg(testIdx)];

%% Train adapted DFS
dfs = Ma2025DFSSurrogate();

dfs.train( ...
    Mach(trainIdx), ...
    alphaDeg(trainIdx), ...
    CL(trainIdx), ...
    CD(trainIdx));

%% Stage 1: SVR prediction
CL_stage1 = predict(dfs.regressionCL, Xtest);
CD_stage1 = predict(dfs.regressionCD, Xtest);

%% Stage 2: GPR residual correction
CL_correction = predict(dfs.residualCL, Xtest);
CD_correction = predict(dfs.residualCD, Xtest);

%% Final DFS prediction
CL_final = CL_stage1 + CL_correction;
CD_final = CD_stage1 + CD_correction;

%% Display pointwise predictions
resultsTable = table( ...
    Mach(testIdx), ...
    alphaDeg(testIdx), ...
    CL(testIdx), ...
    CL_stage1, ...
    CL_correction, ...
    CL_final, ...
    CD(testIdx), ...
    CD_stage1, ...
    CD_correction, ...
    CD_final, ...
    'VariableNames', { ...
    'Mach', 'AlphaDeg', ...
    'CL_True', 'CL_SVR', ...
    'CL_Correction', 'CL_Final', ...
    'CD_True', 'CD_SVR', ...
    'CD_Correction', 'CD_Final'});

fprintf('========================================\n');
fprintf(' DFS Worst-Split Inspection\n');
fprintf('========================================\n');

fprintf('Vehicle: %s\n', vehicleName);
fprintf('Repeat : %d\n\n', repeatNumber);

disp(resultsTable);

%% Compare stage-specific RMSE
rmseCL_SVR = sqrt(mean( ...
    (CL(testIdx) - CL_stage1).^2));

rmseCL_DFS = sqrt(mean( ...
    (CL(testIdx) - CL_final).^2));

rmseCD_SVR = sqrt(mean( ...
    (CD(testIdx) - CD_stage1).^2));

rmseCD_DFS = sqrt(mean( ...
    (CD(testIdx) - CD_final).^2));

fprintf('\n--- Lift Prediction ---\n');
fprintf('SVR RMSE : %.6f\n', rmseCL_SVR);
fprintf('DFS RMSE : %.6f\n', rmseCL_DFS);

fprintf('\n--- Drag Prediction ---\n');
fprintf('SVR RMSE : %.6f\n', rmseCD_SVR);
fprintf('DFS RMSE : %.6f\n', rmseCD_DFS);

fprintf('\nDiagnostic completed.\n');
