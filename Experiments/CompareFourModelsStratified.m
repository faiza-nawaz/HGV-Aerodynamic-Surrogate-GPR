
%% CompareFourModelsStratified.m
% Stratified comparison of four aerodynamic models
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
% 30 repeated stratified 70/30 holdout experiments.
%
% Stratification:
% Based on angle-of-attack groups.
%
% All four methods use identical train/test indices
% within each repetition.
%
% IMPORTANT:
% Duan analytical equations were originally fitted
% using the source observations. Therefore, the
% analytical baseline and proposed residual GPR
% are not independent of the held-out observations.

clear;
clc;
close all;

%% =====================================================
% 1. PROJECT PATHS
% ======================================================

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

%% =====================================================
% 2. EXPERIMENT SETTINGS
% ======================================================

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
fprintf(' Stratified Four-Model Comparison\n');
fprintf('============================================\n');

%% =====================================================
% 3. EVALUATE EACH VEHICLE
% ======================================================

for d = 1:size(datasets, 1)

    vehicleName = datasets{d, 1};
    fileName = datasets{d, 2};

    %% Load dataset

    dataPath = fullfile(dataFolder, fileName);

    assert(isfile(dataPath), ...
        'Dataset not found: %s', dataPath);

    T = readtable(dataPath);

    requiredColumns = {'Mach','AlphaDeg','CL','CD'};

    assert(all(ismember(requiredColumns, ...
        T.Properties.VariableNames)), ...
        'Required dataset columns are missing.');

    Mach = T.Mach(:);
    alphaDeg = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    n = numel(Mach);

    assert(all(isfinite([Mach; alphaDeg; CL; CD])), ...
        'Dataset contains non-finite values.');

    alphaGroups = unique(alphaDeg);

    fprintf('\n--------------------------------------------\n');
    fprintf('Vehicle: %s\n', vehicleName);
    fprintf('--------------------------------------------\n');

    fprintf('Observations: %d\n', n);
    fprintf('Angle-of-attack groups: %d\n', ...
        numel(alphaGroups));

    %% Repeat experiments

    for rep = 1:nRepeats

        rng(baseSeed + rep - 1);

        trainIdx = [];
        testIdx = [];

        %% =============================================
        % 3.1 STRATIFIED TRAIN/TEST SPLITTING
        % ==============================================

        for a = 1:numel(alphaGroups)

            groupIdx = find( ...
                alphaDeg == alphaGroups(a));

            % Randomly shuffle observations
            % within this angle-of-attack group

            groupIdx = groupIdx( ...
                randperm(numel(groupIdx)));

            nGroup = numel(groupIdx);

            if nGroup < 2
                error(['Each angle-of-attack group ' ...
                    'must contain at least two samples.']);
            end

            % Calculate training samples for group
            nGroupTrain = round( ...
                trainFraction * nGroup);

            % Ensure at least one sample in
            % both training and testing sets
            nGroupTrain = max(1, ...
                min(nGroupTrain, nGroup - 1));

            % Append training indices
            trainIdx = [trainIdx; ...
                groupIdx(1:nGroupTrain)];

            % Append testing indices
            testIdx = [testIdx; ...
                groupIdx(nGroupTrain+1:end)];

        end  % End angle-of-attack loop

        %% =============================================
        % 3.2 VALIDATE STRATIFIED SPLIT
        % ==============================================

        % Training and testing sets must not overlap
        assert(isempty(intersect(trainIdx, testIdx)), ...
            'Training and testing indices overlap.');

        % All observations must be assigned
        assert(numel(trainIdx) + numel(testIdx) == n, ...
            'Some observations were not assigned.');

        % No duplicate or missing observations
        allIdx = [trainIdx; testIdx];

        assert(numel(unique(allIdx)) == n, ...
            'Duplicate or missing observations.');

        % Every angle-of-attack group must
        % appear in the training set
        assert(isequal( ...
            unique(alphaDeg(trainIdx)), alphaGroups), ...
            'Training set is missing an alpha group.');

        % Every angle-of-attack group must
        % appear in the testing set
        assert(isequal( ...
            unique(alphaDeg(testIdx)), alphaGroups), ...
            'Testing set is missing an alpha group.');

        if rep == 1

            fprintf('\nStratified split verified.\n');

            fprintf('Training samples: %d\n', ...
                numel(trainIdx));

            fprintf('Testing samples: %d\n', ...
                numel(testIdx));

            fprintf('\nSamples per alpha group:\n');

            for a = 1:numel(alphaGroups)

                alphaValue = alphaGroups(a);

                nTrainGroup = sum( ...
                    alphaDeg(trainIdx) == alphaValue);

                nTestGroup = sum( ...
                    alphaDeg(testIdx) == alphaValue);

                fprintf(['Alpha = %.2f deg: ' ...
                    'Train = %d, Test = %d\n'], ...
                    alphaValue, ...
                    nTrainGroup, nTestGroup);

            end

        end

        %% =============================================
        % 3.3 EXTRACT TRAINING AND TESTING DATA
        % ==============================================

        Mtrain = Mach(trainIdx);
        Atrain = alphaDeg(trainIdx);

        CLtrain = CL(trainIdx);
        CDtrain = CD(trainIdx);

        Mtest = Mach(testIdx);
        Atest = alphaDeg(testIdx);

        CLtest = CL(testIdx);
        CDtest = CD(testIdx);

        %% =============================================
        % 3.4 MODEL 1: DUAN ANALYTICAL
        % ==============================================

        analytical = PhysicsInformedAerodynamicGPR( ...
            vehicleName);

        [CL1, CD1] = analytical.analyticalModel( ...
            Mtest, Atest);

        %% =============================================
        % 3.5 MODEL 2: CONVENTIONAL GPR
        % ==============================================

        gpr = AerodynamicGPRBaseline();

        gpr.train( ...
            Mtrain, Atrain, ...
            CLtrain, CDtrain);

        [CL2, CD2] = gpr.predict( ...
            Mtest, Atest);

        %% =============================================
        % 3.6 MODEL 3: ADAPTED MA2025 DFS
        % ==============================================

        dfs = Ma2025DFSSurrogate();

        dfs.train( ...
            Mtrain, Atrain, ...
            CLtrain, CDtrain);

        [CL3, CD3] = dfs.predict( ...
            Mtest, Atest);

        %% =============================================
        % 3.7 MODEL 4: PROPOSED RESIDUAL GPR
        % ==============================================

        proposed = PhysicsInformedAerodynamicGPR( ...
            vehicleName);

        proposed.train( ...
            Mtrain, Atrain, ...
            CLtrain, CDtrain);

        [CL4, CD4] = proposed.predict( ...
            Mtest, Atest);

        %% =============================================
        % 3.8 COLLECT PREDICTIONS
        % ==============================================

        predictionsCL = {
            CL1, CL2, CL3, CL4
        };

        predictionsCD = {
            CD1, CD2, CD3, CD4
        };

        %% =============================================
        % 3.9 CALCULATE RMSE AND MAE
        % ==============================================

        for m = 1:numel(methodNames)

            predCL = predictionsCL{m}(:);
            predCD = predictionsCD{m}(:);

            assert(numel(predCL) == numel(CLtest), ...
                'CL prediction size mismatch.');

            assert(numel(predCD) == numel(CDtest), ...
                'CD prediction size mismatch.');

            assert(all(isfinite(predCL)), ...
                'Non-finite CL predictions.');

            assert(all(isfinite(predCD)), ...
                'Non-finite CD predictions.');

            % Prediction errors
            errCL = CLtest - predCL;
            errCD = CDtest - predCD;

            % RMSE
            rmseCL = sqrt(mean(errCL.^2));
            rmseCD = sqrt(mean(errCD.^2));

            % MAE
            maeCL = mean(abs(errCL));
            maeCD = mean(abs(errCD));

            % Store lift results
            records(end+1, :) = {
                vehicleName, ...
                rep, ...
                methodNames{m}, ...
                'CL', ...
                rmseCL, ...
                maeCL, ...
                numel(trainIdx), ...
                numel(testIdx)
            };

            % Store drag results
            records(end+1, :) = {
                vehicleName, ...
                rep, ...
                methodNames{m}, ...
                'CD', ...
                rmseCD, ...
                maeCD, ...
                numel(trainIdx), ...
                numel(testIdx)
            };

        end

        %% Progress report

        if mod(rep, 5) == 0

            fprintf('Completed %d/%d repeats\n', ...
                rep, nRepeats);

        end

    end  % End repetitions

end  % End vehicle loop

%% =====================================================
% 4. SAVE DETAILED RESULTS
% ======================================================

resultsTable = cell2table(records, ...
    'VariableNames', {
        'Vehicle', ...
        'Repeat', ...
        'Method', ...
        'Coefficient', ...
        'RMSE', ...
        'MAE', ...
        'NTrain', ...
        'NTest'
    });

detailedFile = fullfile(resultsFolder, ...
    'FourModel_Stratified_Detailed.csv');

writetable(resultsTable, detailedFile);

%% =====================================================
% 5. CALCULATE SUMMARY STATISTICS
% ======================================================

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

            idx = strcmp( ...
                resultsTable.Vehicle, vehicleName) & ...
                strcmp( ...
                resultsTable.Coefficient, coefficient) & ...
                strcmp( ...
                resultsTable.Method, methodNames{m});

            rmseValues = resultsTable.RMSE(idx);
            maeValues = resultsTable.MAE(idx);

            assert(numel(rmseValues) == nRepeats, ...
                'Unexpected number of RMSE values.');

            summaryRecords(end+1, :) = {
                vehicleName, ...
                coefficient, ...
                methodNames{m}, ...
                mean(rmseValues), ...
                std(rmseValues), ...
                mean(maeValues)
            };

        end

    end

end

summaryTable = cell2table(summaryRecords, ...
    'VariableNames', {
        'Vehicle', ...
        'Coefficient', ...
        'Method', ...
        'MeanRMSE', ...
        'StdRMSE', ...
        'MeanMAE'
    });

summaryFile = fullfile(resultsFolder, ...
    'FourModel_Stratified_Summary.csv');

writetable(summaryTable, summaryFile);

%% =====================================================
% 6. DISPLAY SUMMARY
% ======================================================

fprintf('\n============================================\n');
fprintf(' Stratified Comparison Summary\n');
fprintf('============================================\n\n');

disp(summaryTable);

%% =====================================================
% 7. GENERATE COMPARISON FIGURES
% ======================================================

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

            idx = strcmp( ...
                summaryTable.Vehicle, vehicleName) & ...
                strcmp( ...
                summaryTable.Coefficient, coefficient) & ...
                strcmp( ...
                summaryTable.Method, methodNames{m});

            meanRMSE(m) = summaryTable.MeanRMSE(idx);
            stdRMSE(m) = summaryTable.StdRMSE(idx);

        end

        %% Create figure

        fig = figure( ...
            'Color', 'w', ...
            'Position', [100 100 900 500], ...
            'Visible', 'off');

        bar(meanRMSE);

        hold on;

        errorbar( ...
            1:numel(methodNames), ...
            meanRMSE, ...
            stdRMSE, ...
            'k.', ...
            'LineWidth', 1.5);

        hold off;

        xticks(1:numel(methodNames));
        xticklabels(methodNames);
        xtickangle(20);

        ylabel('Mean RMSE');

        title(sprintf( ...
            '%s - %s Stratified Comparison', ...
            vehicleName, coefficient));

        grid on;

        %% Export figure

        safeVehicle = strrep(vehicleName, '-', '');

        figureName = sprintf( ...
            'Stratified_%s_%s_RMSE.png', ...
            safeVehicle, coefficient);

        exportgraphics( ...
            fig, ...
            fullfile(figuresFolder, figureName), ...
            'Resolution', 300);

        close(fig);

    end

end

%% =====================================================
% 8. COMPLETION MESSAGE
% ======================================================

fprintf('\n============================================\n');
fprintf(' Stratified Experiment Completed\n');
fprintf('============================================\n');

fprintf('Detailed results saved:\n%s\n', ...
    detailedFile);

fprintf('\nSummary results saved:\n%s\n', ...
    summaryFile);

fprintf('\nFour comparison figures saved in:\n%s\n', ...
    figuresFolder);

fprintf('\nAll validation checks PASSED.\n');
