
%% CompareFourAerodynamicModels.m
% Four-model aerodynamic coefficient comparison
%
% Models:
% 1. Duan analytical equations
% 2. Conventional GPR
% 3. Adapted Ma et al. (2025) DFS
% 4. Proposed physics-informed residual GPR
%
% Datasets:
% CAV-L and CAV-H
%
% Evaluation:
% 30 repeated random 70/30 holdout splits.
%
% IMPORTANT:
% Duan analytical equations were developed using
% the source observations. They are not an
% independent out-of-sample benchmark.
%
% The proposed residual GPR also uses these
% analytical equations as its prior.

clear;
clc;
close all;

%% 1. Project paths

scriptPath = mfilename('fullpath');
experimentFolder = fileparts(scriptPath);
projectRoot = fileparts(experimentFolder);

addpath(fullfile(projectRoot, 'Models'));

dataFolder = fullfile(projectRoot, 'Data');
resultsFolder = fullfile(projectRoot, 'Results');
figuresFolder = fullfile(projectRoot, 'Figures');

if ~exist(resultsFolder, 'dir')
    mkdir(resultsFolder);
end

if ~exist(figuresFolder, 'dir')
    mkdir(figuresFolder);
end

%% 2. Experimental settings

nRepeats = 30;
trainFraction = 0.70;
baseSeed = 42;

datasets = {
    'CAV-L', 'CAVL_Observations.csv';
    'CAV-H', 'CAVH_Observations.csv'
};

methodNames = {
    'Duan Analytical';
    'Conventional GPR';
    'Ma2025 DFS';
    'Proposed Residual GPR'
};

records = cell(0, 8);

fprintf('============================================\n');
fprintf(' Four-Model Aerodynamic Comparison\n');
fprintf('============================================\n');

%% 3. Evaluate each vehicle

for d = 1:size(datasets, 1)

    vehicleName = datasets{d, 1};
    fileName = datasets{d, 2};

    fprintf('\nVehicle: %s\n', vehicleName);

    T = readtable(fullfile(dataFolder, fileName));

    Mach = T.Mach(:);
    alphaDeg = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    n = numel(Mach);
    nTrain = floor(trainFraction * n);

    fprintf('Observations: %d\n', n);
    fprintf('Training: %d, Testing: %d\n', ...
        nTrain, n - nTrain);

    for rep = 1:nRepeats

        rng(baseSeed + rep - 1);

        indices = randperm(n);

        trainIdx = indices(1:nTrain);
        testIdx = indices(nTrain+1:end);

        Mtrain = Mach(trainIdx);
        Atrain = alphaDeg(trainIdx);

        CLtrain = CL(trainIdx);
        CDtrain = CD(trainIdx);

        Mtest = Mach(testIdx);
        Atest = alphaDeg(testIdx);

        CLtest = CL(testIdx);
        CDtest = CD(testIdx);

        %% Model 1: Duan analytical

        analytical = PhysicsInformedAerodynamicGPR( ...
            vehicleName);

        [CL1, CD1] = analytical.analyticalModel( ...
            Mtest, Atest);

        %% Model 2: Conventional GPR

        gpr = AerodynamicGPRBaseline();

        gpr.train( ...
            Mtrain, Atrain, CLtrain, CDtrain);

        [CL2, CD2] = gpr.predict( ...
            Mtest, Atest);

        %% Model 3: Adapted Ma2025 DFS

        dfs = Ma2025DFSSurrogate();

        dfs.train( ...
            Mtrain, Atrain, CLtrain, CDtrain);

        [CL3, CD3] = dfs.predict( ...
            Mtest, Atest);

        %% Model 4: Proposed residual GPR

        proposed = PhysicsInformedAerodynamicGPR( ...
            vehicleName);

        proposed.train( ...
            Mtrain, Atrain, CLtrain, CDtrain);

        [CL4, CD4] = proposed.predict( ...
            Mtest, Atest);

        %% Collect predictions

        predictionsCL = {
            CL1, CL2, CL3, CL4
        };

        predictionsCD = {
            CD1, CD2, CD3, CD4
        };

        %% Compute metrics

        for m = 1:numel(methodNames)

            predCL = predictionsCL{m}(:);
            predCD = predictionsCD{m}(:);

            assert(numel(predCL) == numel(CLtest));
            assert(numel(predCD) == numel(CDtest));

            assert(all(isfinite(predCL)));
            assert(all(isfinite(predCD)));

            errCL = CLtest - predCL;
            errCD = CDtest - predCD;

            rmseCL = sqrt(mean(errCL.^2));
            maeCL = mean(abs(errCL));

            rmseCD = sqrt(mean(errCD.^2));
            maeCD = mean(abs(errCD));

            records(end+1, :) = {
                vehicleName, rep, methodNames{m}, ...
                'CL', rmseCL, maeCL, ...
                numel(trainIdx), numel(testIdx)
            };

            records(end+1, :) = {
                vehicleName, rep, methodNames{m}, ...
                'CD', rmseCD, maeCD, ...
                numel(trainIdx), numel(testIdx)
            };

        end

        if mod(rep, 5) == 0
            fprintf('Completed %d/%d repeats\n', ...
                rep, nRepeats);
        end

    end

end

%% 4. Save detailed results

resultsTable = cell2table(records, ...
    'VariableNames', {
        'Vehicle', 'Repeat', 'Method', ...
        'Coefficient', 'RMSE', 'MAE', ...
        'NTrain', 'NTest'
    });

writetable(resultsTable, ...
    fullfile(resultsFolder, ...
    'FourModel_Comparison_Detailed.csv'));

%% 5. Summarize results

summaryRecords = cell(0, 6);

for d = 1:size(datasets, 1)

    vehicleName = datasets{d, 1};

    for c = 1:2

        if c == 1
            coefficient = 'CL';
        else
            coefficient = 'CD';
        end

        for m = 1:numel(methodNames)

            idx = strcmp(resultsTable.Vehicle, vehicleName) & ...
                  strcmp(resultsTable.Coefficient, coefficient) & ...
                  strcmp(resultsTable.Method, methodNames{m});

            rmseValues = resultsTable.RMSE(idx);
            maeValues = resultsTable.MAE(idx);

            summaryRecords(end+1, :) = {
                vehicleName, coefficient, methodNames{m}, ...
                mean(rmseValues), std(rmseValues), ...
                mean(maeValues)
            };

        end

    end

end

summaryTable = cell2table(summaryRecords, ...
    'VariableNames', {
        'Vehicle', 'Coefficient', 'Method', ...
        'MeanRMSE', 'StdRMSE', 'MeanMAE'
    });

writetable(summaryTable, ...
    fullfile(resultsFolder, ...
    'FourModel_Comparison_Summary.csv'));

%% 6. Display summary

fprintf('\n============================================\n');
fprintf(' Four-Model Comparison Summary\n');
fprintf('============================================\n\n');

disp(summaryTable);

%% 7. Generate comparison figures

for d = 1:size(datasets, 1)

    vehicleName = datasets{d, 1};

    for c = 1:2

        if c == 1
            coefficient = 'CL';
        else
            coefficient = 'CD';
        end

        meanRMSE = zeros(numel(methodNames), 1);
        stdRMSE = zeros(numel(methodNames), 1);

        for m = 1:numel(methodNames)

            idx = strcmp(summaryTable.Vehicle, vehicleName) & ...
                  strcmp(summaryTable.Coefficient, coefficient) & ...
                  strcmp(summaryTable.Method, methodNames{m});

            meanRMSE(m) = summaryTable.MeanRMSE(idx);
            stdRMSE(m) = summaryTable.StdRMSE(idx);

        end

        fig = figure('Color', 'w', ...
            'Position', [100 100 900 500], ...
            'Visible', 'off');

        b = bar(meanRMSE);
        b.FaceColor = [0.25 0.45 0.70];

        hold on;

        errorbar(1:numel(methodNames), ...
            meanRMSE, stdRMSE, ...
            'k.', 'LineWidth', 1.5);

        hold off;

        xticks(1:numel(methodNames));
        xticklabels(methodNames);
        xtickangle(20);

        ylabel('Mean RMSE');

        title(sprintf('%s - %s Prediction Comparison', ...
            vehicleName, coefficient));

        grid on;

        safeVehicle = strrep(vehicleName, '-', '');

        figureName = sprintf( ...
            'FourModel_%s_%s_RMSE.png', ...
            safeVehicle, coefficient);

        exportgraphics(fig, ...
            fullfile(figuresFolder, figureName), ...
            'Resolution', 300);

        close(fig);

    end

end

fprintf('\nDetailed results saved to Results folder.\n');
fprintf('Summary results saved to Results folder.\n');
fprintf('Four comparison figures saved to Figures folder.\n');

fprintf('\nAll four-model comparison experiments completed.\n');
