
%% CompareGPRWithAnalyticalModels.m
% Comparison of conventional GPR with published
% CAV-L and CAV-H analytical aerodynamic models.
%
% Both methods are evaluated on identical test observations.
% Analytical equations are fixed and are not refitted.
%
% Angle of attack must be in degrees.

clear;
clc;
close all;

fprintf('===== GPR vs Analytical Aerodynamic Models =====\n');

%% Project paths

experimentFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(experimentFolder);

addpath(genpath(projectRoot));

dataFolder = fullfile(projectRoot, 'Data');
resultsFolder = fullfile(projectRoot, 'Results');
figuresFolder = fullfile(projectRoot, 'Figures');

if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end

if ~isfolder(figuresFolder)
    mkdir(figuresFolder);
end

%% Experiment configuration

numRepeats = 30;
trainFraction = 0.70;

rng(42, 'twister');

datasets = {
    'CAV-L', 'CAVL_Observations.csv';
    'CAV-H', 'CAVH_Observations.csv'
};

allResults = table();

%% Evaluate both vehicles separately

for k = 1:size(datasets, 1)

    vehicleName = datasets{k, 1};
    filePath = fullfile(dataFolder, datasets{k, 2});

    assert(isfile(filePath), ...
        'Dataset not found: %s', filePath);

    T = readtable(filePath);

    Mach = T.Mach(:);
    alphaDeg = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    n = numel(Mach);
    nTrain = floor(trainFraction * n);

    fprintf('\n--- %s ---\n', vehicleName);
    fprintf('Observations: %d\n', n);

    %% Published analytical predictions

    switch vehicleName

        case 'CAV-L'

            CLanalytical = ...
                0.0366 .* alphaDeg ...
                + 0.2664 .* exp(-0.20 .* Mach) ...
                - 0.1177;

            CDanalytical = ...
                0.000753 .* alphaDeg.^2 ...
                + 0.27 .* exp(-0.407 .* Mach) ...
                + 0.0442;

        case 'CAV-H'

            CLanalytical = ...
                0.0513 .* alphaDeg ...
                + 0.2945 .* exp(-0.1028 .* Mach) ...
                - 0.2317;

            CDanalytical = ...
                0.000724 .* alphaDeg.^2 ...
                + 0.406 .* exp(-0.323 .* Mach) ...
                + 0.024;

    end

    %% Store errors across repeated splits

    rmseGPR_CL = zeros(numRepeats, 1);
    rmseGPR_CD = zeros(numRepeats, 1);

    rmseANA_CL = zeros(numRepeats, 1);
    rmseANA_CD = zeros(numRepeats, 1);

    maeGPR_CL = zeros(numRepeats, 1);
    maeGPR_CD = zeros(numRepeats, 1);

    maeANA_CL = zeros(numRepeats, 1);
    maeANA_CD = zeros(numRepeats, 1);

    %% Repeated holdout evaluation

    for r = 1:numRepeats

        indices = randperm(n);

        trainIdx = indices(1:nTrain);
        testIdx = indices(nTrain+1:end);

        % Train GPR using training observations only
        model = AerodynamicGPRBaseline();

        model = model.train( ...
            Mach(trainIdx), alphaDeg(trainIdx), ...
            CL(trainIdx), CD(trainIdx));

        % GPR predictions on held-out observations
        [CLgpr, CDgpr] = model.predict( ...
            Mach(testIdx), alphaDeg(testIdx));

        % Analytical predictions on the same observations
        CLana = CLanalytical(testIdx);
        CDana = CDanalytical(testIdx);

        % Errors
        errGPR_CL = CLgpr - CL(testIdx);
        errGPR_CD = CDgpr - CD(testIdx);

        errANA_CL = CLana - CL(testIdx);
        errANA_CD = CDana - CD(testIdx);

        % RMSE
        rmseGPR_CL(r) = sqrt(mean(errGPR_CL.^2));
        rmseGPR_CD(r) = sqrt(mean(errGPR_CD.^2));

        rmseANA_CL(r) = sqrt(mean(errANA_CL.^2));
        rmseANA_CD(r) = sqrt(mean(errANA_CD.^2));

        % MAE
        maeGPR_CL(r) = mean(abs(errGPR_CL));
        maeGPR_CD(r) = mean(abs(errGPR_CD));

        maeANA_CL(r) = mean(abs(errANA_CL));
        maeANA_CD(r) = mean(abs(errANA_CD));

    end

    %% Display comparison

    fprintf('\nLift coefficient CL:\n');

    fprintf('GPR mean RMSE:        %.6f\n', ...
        mean(rmseGPR_CL));

    fprintf('Analytical mean RMSE: %.6f\n', ...
        mean(rmseANA_CL));

    fprintf('GPR mean MAE:         %.6f\n', ...
        mean(maeGPR_CL));

    fprintf('Analytical mean MAE:  %.6f\n', ...
        mean(maeANA_CL));

    fprintf('\nDrag coefficient CD:\n');

    fprintf('GPR mean RMSE:        %.6f\n', ...
        mean(rmseGPR_CD));

    fprintf('Analytical mean RMSE: %.6f\n', ...
        mean(rmseANA_CD));

    fprintf('GPR mean MAE:         %.6f\n', ...
        mean(maeGPR_CD));

    fprintf('Analytical mean MAE:  %.6f\n', ...
        mean(maeANA_CD));

    %% Save results for each split

    vehicleResults = table( ...
        repmat(string(vehicleName), numRepeats, 1), ...
        (1:numRepeats)', ...
        rmseGPR_CL, rmseANA_CL, ...
        rmseGPR_CD, rmseANA_CD, ...
        maeGPR_CL, maeANA_CL, ...
        maeGPR_CD, maeANA_CD, ...
        'VariableNames', { ...
        'Vehicle', 'Repeat', ...
        'GPR_RMSE_CL', 'Analytical_RMSE_CL', ...
        'GPR_RMSE_CD', 'Analytical_RMSE_CD', ...
        'GPR_MAE_CL', 'Analytical_MAE_CL', ...
        'GPR_MAE_CD', 'Analytical_MAE_CD'});

    allResults = [allResults; vehicleResults];

    %% Generate comparison figure

    figure('Name', [vehicleName ' Model Comparison']);

    meanRMSE = [
        mean(rmseGPR_CL), mean(rmseANA_CL);
        mean(rmseGPR_CD), mean(rmseANA_CD)
    ];

    bar(meanRMSE);

    set(gca, 'XTickLabel', {'CL', 'CD'});

    ylabel('Mean RMSE');
    title([vehicleName ' Aerodynamic Model Comparison']);

    legend('GPR', 'Analytical', ...
        'Location', 'best');

    grid on;

    figureFile = fullfile(figuresFolder, ...
        [strrep(vehicleName, '-', '') ...
        '_GPR_Analytical_Comparison.png']);

    saveas(gcf, figureFile);

    fprintf('\nComparison figure saved.\n');

end

%% Export comparison results

outputFile = fullfile(resultsFolder, ...
    'GPR_vs_Analytical_Comparison.csv');

writetable(allResults, outputFile);

fprintf('\nResults saved to:\n%s\n', outputFile);

fprintf('\nComparison experiment completed.\n');
