
%% ValidateAerodynamicGPRBaseline.m
%
% Validation of Gaussian Process Regression baseline
% using CAV-L and CAV-H aerodynamic observations.
%
% Training and testing observations are kept separate.

clear;
clc;
close all;

fprintf('===== Aerodynamic GPR Baseline Validation =====\n');

%% Locate project folders

validationFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(validationFolder);

addpath(genpath(projectRoot));

dataFolder = fullfile(projectRoot, 'Data');

%% Define aerodynamic datasets

datasets = {
    'CAV-L', fullfile(dataFolder, 'CAVL_Observations.csv');
    'CAV-H', fullfile(dataFolder, 'CAVH_Observations.csv')
};

%% Set random seed for reproducibility

rng(42, 'twister');

%% Process each vehicle independently

for k = 1:size(datasets, 1)

    vehicleName = datasets{k, 1};
    filePath = datasets{k, 2};

    fprintf('\n--- %s ---\n', vehicleName);

    %% Check dataset availability

    assert(isfile(filePath), ...
        'Dataset not found: %s', filePath);

    %% Load aerodynamic observations

    T = readtable(filePath);

    fprintf('Dataset columns:\n');
    disp(T.Properties.VariableNames');

    %% Check required columns

    requiredColumns = {'Mach', 'AlphaDeg', 'CL', 'CD'};

    assert(all(ismember(requiredColumns, ...
        T.Properties.VariableNames)), ...
        'CSV column names do not match expected names.');

    %% Extract aerodynamic data

    Mach = T.Mach;
    alphaDeg = T.AlphaDeg;
    CL = T.CL;
    CD = T.CD;

    % Ensure column vectors
    Mach = Mach(:);
    alphaDeg = alphaDeg(:);
    CL = CL(:);
    CD = CD(:);

    %% Validate dataset

    n = numel(Mach);

    assert(n >= 10, ...
        'At least ten observations are required.');

    assert(all(isfinite([Mach, alphaDeg, CL, CD]), 'all'), ...
        'Dataset contains invalid numerical values.');

    %% Reproducible 70/30 training/test split

    indices = randperm(n);

    nTrain = floor(0.70 * n);

    trainIdx = indices(1:nTrain);
    testIdx = indices(nTrain+1:end);

    fprintf('Total observations: %d\n', n);
    fprintf('Training observations: %d\n', numel(trainIdx));
    fprintf('Testing observations: %d\n', numel(testIdx));

    %% Initialize and train GPR model

    model = AerodynamicGPRBaseline();

    model = model.train( ...
        Mach(trainIdx), ...
        alphaDeg(trainIdx), ...
        CL(trainIdx), ...
        CD(trainIdx));

    fprintf('GPR training completed successfully.\n');

    %% Predict on unseen test observations

    [CLpred, CDpred, sigmaCL, sigmaCD] = ...
        model.predict( ...
        Mach(testIdx), alphaDeg(testIdx));

    %% Calculate prediction errors

    errorCL = CLpred - CL(testIdx);
    errorCD = CDpred - CD(testIdx);

    %% Root Mean Square Error

    rmseCL = sqrt(mean(errorCL.^2));
    rmseCD = sqrt(mean(errorCD.^2));

    %% Mean Absolute Error

    maeCL = mean(abs(errorCL));
    maeCD = mean(abs(errorCD));

    %% Nominal 95 percent prediction interval coverage

    coverageCL = mean( ...
        abs(errorCL) <= 1.96 * sigmaCL);

    coverageCD = mean( ...
        abs(errorCD) <= 1.96 * sigmaCD);

    %% Display lift coefficient results

    fprintf('\nLift coefficient (CL):\n');

    fprintf('RMSE: %.6f\n', rmseCL);
    fprintf('MAE: %.6f\n', maeCL);

    fprintf('95%% interval coverage: %.2f%%\n', ...
        100 * coverageCL);

    %% Display drag coefficient results

    fprintf('\nDrag coefficient (CD):\n');

    fprintf('RMSE: %.6f\n', rmseCD);
    fprintf('MAE: %.6f\n', maeCD);

    fprintf('95%% interval coverage: %.2f%%\n', ...
        100 * coverageCD);

    %% Numerical validation

    assert(all(isfinite(CLpred)));
    assert(all(isfinite(CDpred)));

    assert(all(isfinite(sigmaCL)));
    assert(all(isfinite(sigmaCD)));

    assert(all(sigmaCL >= 0));
    assert(all(sigmaCD >= 0));

    fprintf('\n%s GPR numerical validation PASSED.\n', ...
        vehicleName);

end

fprintf('\n========================================\n');
fprintf('All GPR baseline checks completed.\n');
fprintf('========================================\n');
