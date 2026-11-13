
%% ValidateMa2025DFSSurrogate.m
% Validation of the adapted Ma et al. (2025)
% Double-Stage Fusion Surrogate (DFS).
%
% Evaluates CL and CD prediction on CAV-L and CAV-H
% using a reproducible 70/30 train/test split.
%
% Reference:
% Ma et al., Aerospace Science and Technology, 2025
% DOI: 10.1016/j.ast.2025.110382

clear;
clc;
close all;

fprintf('========================================\n');
fprintf(' Ma et al. (2025) DFS Validation\n');
fprintf('========================================\n\n');

%% 1. Project paths

scriptPath = mfilename('fullpath');
validationFolder = fileparts(scriptPath);
projectRoot = fileparts(validationFolder);

addpath(fullfile(projectRoot, 'Models'));

dataFolder = fullfile(projectRoot, 'Data');

%% 2. Dataset configurations

datasets = {
    'CAV-L', 'CAVL_Observations.csv';
    'CAV-H', 'CAVH_Observations.csv'
};

results = [];

%% 3. Evaluate each vehicle separately

for k = 1:size(datasets, 1)

    vehicleName = datasets{k, 1};
    filename = datasets{k, 2};

    fprintf('\n----------------------------------------\n');
    fprintf('Vehicle: %s\n', vehicleName);
    fprintf('----------------------------------------\n');

    dataPath = fullfile(dataFolder, filename);

    assert(isfile(dataPath), ...
        'Dataset not found: %s', dataPath);

    T = readtable(dataPath);

    requiredColumns = {'Mach','AlphaDeg','CL','CD'};

    assert(all(ismember(requiredColumns, ...
        T.Properties.VariableNames)), ...
        'Dataset columns are incorrect.');

    Mach = T.Mach;
    alphaDeg = T.AlphaDeg;
    CL = T.CL;
    CD = T.CD;

    n = numel(Mach);

    %% Reproducible 70/30 split

    rng(42);

    indices = randperm(n);

    nTrain = round(0.70 * n);

    trainIdx = indices(1:nTrain);
    testIdx = indices(nTrain+1:end);

    fprintf('Total observations: %d\n', n);
    fprintf('Training samples:   %d\n', numel(trainIdx));
    fprintf('Testing samples:    %d\n\n', numel(testIdx));

    %% Train adapted DFS

    model = Ma2025DFSSurrogate();

    model.train( ...
        Mach(trainIdx), ...
        alphaDeg(trainIdx), ...
        CL(trainIdx), ...
        CD(trainIdx));

    %% Predict unseen test observations

    [CLpred, CDpred] = model.predict( ...
        Mach(testIdx), alphaDeg(testIdx));

    CLtrue = CL(testIdx);
    CDtrue = CD(testIdx);

    %% Calculate errors

    CLerror = CLtrue - CLpred;
    CDerror = CDtrue - CDpred;

    CL_RMSE = sqrt(mean(CLerror.^2));
    CD_RMSE = sqrt(mean(CDerror.^2));

    CL_MAE = mean(abs(CLerror));
    CD_MAE = mean(abs(CDerror));

    %% Display results

    fprintf('--- Lift Coefficient (CL) ---\n');
    fprintf('RMSE: %.6f\n', CL_RMSE);
    fprintf('MAE : %.6f\n\n', CL_MAE);

    fprintf('--- Drag Coefficient (CD) ---\n');
    fprintf('RMSE: %.6f\n', CD_RMSE);
    fprintf('MAE : %.6f\n\n', CD_MAE);

    %% Basic numerical validation

    assert(all(isfinite(CLpred)), ...
        'Non-finite CL predictions.');

    assert(all(isfinite(CDpred)), ...
        'Non-finite CD predictions.');

    assert(CL_RMSE >= 0 && CD_RMSE >= 0, ...
        'Invalid RMSE values.');

    fprintf('DFS numerical validation PASSED.\n');

    %% Store results

    results = [results; ...
        {vehicleName, 'CL', CL_RMSE, CL_MAE}; ...
        {vehicleName, 'CD', CD_RMSE, CD_MAE}];

end

%% 4. Summary table

summaryTable = cell2table(results, ...
    'VariableNames', ...
    {'Vehicle','Coefficient','RMSE','MAE'});

fprintf('\n========================================\n');
fprintf(' DFS Validation Summary\n');
fprintf('========================================\n');

disp(summaryTable);

fprintf('\nAll DFS validation checks completed.\n');
