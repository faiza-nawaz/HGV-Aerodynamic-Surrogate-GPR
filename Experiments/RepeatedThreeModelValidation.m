
%% RepeatedThreeModelValidation.m
% Repeated stratified validation of three aerodynamic GPR models.
%
% 30 splits per vehicle, approximately 70/30 within alpha groups.
%
% IMPORTANT:
% Flexible model RMSE is evaluated BEFORE projection.
% Flexible model constraint checks are evaluated AFTER projection.
% These are different prediction procedures.
%
% The fixed analytical prior was derived from the underlying
% observations, so this is NOT independent external validation.

clear;
clc;
close all;

%% 1. Project paths

projectRoot = fileparts(fileparts(mfilename('fullpath')));

addpath(fullfile(projectRoot,'Models'));

dataFolder = fullfile(projectRoot,'Data');
resultsFolder = fullfile(projectRoot,'Results');
figuresFolder = fullfile(projectRoot,'Figures');

if ~exist(resultsFolder,'dir')
    mkdir(resultsFolder);
end

if ~exist(figuresFolder,'dir')
    mkdir(figuresFolder);
end

%% 2. Experiment settings

numSplits = 30;
trainFraction = 0.70;
baseSeed = 42;

vehicles = {'CAV-L','CAV-H'};

dataFiles = { ...
    'CAVL_Observations.csv', ...
    'CAVH_Observations.csv'};

modelNames = { ...
    'Unconstrained', ...
    'MachOnlyConstrained', ...
    'FlexibleConstrained'};

gridSize = 50;
tol = 1e-8;

detailedResults = cell(0,10);

%% 3. Run experiments

for v = 1:numel(vehicles)

    vehicle = vehicles{v};

    T = readtable(fullfile(dataFolder,dataFiles{v}));

    M = T.Mach(:);
    alpha = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    machGrid = linspace(min(M),max(M),gridSize);
    alphaGrid = linspace(min(alpha),max(alpha),gridSize);

    [MG,AG] = meshgrid(machGrid,alphaGrid);

    fprintf('\n====================================\n');
    fprintf('%s: REPEATED VALIDATION\n',vehicle);
    fprintf('====================================\n');

    for s = 1:numSplits

        rng(baseSeed+s-1);

        %% Stratified split

        trainIdx = false(size(M));
        testIdx = false(size(M));

        alphaGroups = unique(alpha);

        for a = 1:numel(alphaGroups)

            idx = find(alpha == alphaGroups(a));
            idx = idx(randperm(numel(idx)));

            n = numel(idx);

            if n == 1
                nTrain = 1;
            else
                nTrain = max(1,min(n-1, ...
                    floor(trainFraction*n)));
            end

            trainIdx(idx(1:nTrain)) = true;

            if nTrain < n
                testIdx(idx(nTrain+1:end)) = true;
            end

        end

        Mtrain = M(trainIdx);
        Atrain = alpha(trainIdx);
        CLtrain = CL(trainIdx);
        CDtrain = CD(trainIdx);

        Mtest = M(testIdx);
        Atest = alpha(testIdx);
        CLtest = CL(testIdx);
        CDtest = CD(testIdx);

        %% Train models

        model1 = PhysicsInformedAerodynamicGPR(vehicle);
        model1.train(Mtrain,Atrain,CLtrain,CDtrain);

        model2 = PhysicsConstrainedAerodynamicGPR(vehicle);
        model2.train(Mtrain,Atrain,CLtrain,CDtrain);

        model3 = FlexiblePhysicsConstrainedGPR(vehicle);
        model3.train(Mtrain,Atrain,CLtrain,CDtrain);

        models = {model1,model2,model3};

        %% Evaluate all models

        for k = 1:3

            model = models{k};

            % Held-out predictions
            if k < 3

                [CLhat,CDhat] = ...
                    model.predict(Mtest,Atest);

            else

                % Raw flexible GPR predictions:
                % no query-grid-dependent projection.

                [CL0,CD0] = ...
                    model3.analyticalModel(Mtest,Atest);

                [rCL,~] = predict( ...
                    model3.gpCL,[Mtest,Atest]);

                [zCD,~] = predict( ...
                    model3.gpCD,[Mtest,Atest]);

                CLhat = CL0+rCL;
                CDhat = CD0.*exp(zCD);

            end

            CLhat = CLhat(:);
            CDhat = CDhat(:);

            rmseCL = sqrt(mean( ...
                (CLhat-CLtest).^2));

            rmseCD = sqrt(mean( ...
                (CDhat-CDtest).^2));

            %% Grid constraint checks

            [CLgrid,CDgrid] = model.predict(MG,AG);

            CLgrid = reshape(CLgrid,size(MG));
            CDgrid = reshape(CDgrid,size(MG));

            negativeDrag = sum(CDgrid(:) <= 0);

            liftViolations = sum( ...
                diff(CLgrid,1,1) < -tol,'all');

            dragViolations = sum( ...
                diff(CDgrid,1,1) < -tol,'all');

            %% Record results

            detailedResults(end+1,:) = { ...
                vehicle, ...
                s, ...
                modelNames{k}, ...
                sum(trainIdx), ...
                sum(testIdx), ...
                rmseCL, ...
                rmseCD, ...
                negativeDrag, ...
                liftViolations, ...
                dragViolations};

        end

        fprintf('Split %2d/%d completed.\n',s,numSplits);

    end

end

%% 4. Detailed results table

detailTable = cell2table(detailedResults, ...
    'VariableNames',{ ...
    'Vehicle', ...
    'Split', ...
    'Model', ...
    'NTrain', ...
    'NTest', ...
    'RMSE_CL', ...
    'RMSE_CD', ...
    'NegativeDrag', ...
    'LiftViolations', ...
    'DragViolations'});

detailFile = fullfile(resultsFolder, ...
    'RepeatedThreeModel_Detailed.csv');

writetable(detailTable,detailFile);

%% 5. Summary statistics

summaryRows = cell(0,9);

for v = 1:numel(vehicles)

    for k = 1:numel(modelNames)

        idx = strcmp(detailTable.Vehicle,vehicles{v}) & ...
              strcmp(detailTable.Model,modelNames{k});

        subset = detailTable(idx,:);

        summaryRows(end+1,:) = { ...
            vehicles{v}, ...
            modelNames{k}, ...
            mean(subset.RMSE_CL), ...
            std(subset.RMSE_CL), ...
            mean(subset.RMSE_CD), ...
            std(subset.RMSE_CD), ...
            mean(subset.NegativeDrag), ...
            mean(subset.LiftViolations), ...
            mean(subset.DragViolations)};

    end

end

summaryTable = cell2table(summaryRows, ...
    'VariableNames',{ ...
    'Vehicle', ...
    'Model', ...
    'MeanRMSE_CL', ...
    'StdRMSE_CL', ...
    'MeanRMSE_CD', ...
    'StdRMSE_CD', ...
    'MeanNegativeDrag', ...
    'MeanLiftViolations', ...
    'MeanDragViolations'});

summaryFile = fullfile(resultsFolder, ...
    'RepeatedThreeModel_Summary.csv');

writetable(summaryTable,summaryFile);

%% 6. Display results

fprintf('\n====================================\n');
fprintf('REPEATED VALIDATION COMPLETED\n');
fprintf('====================================\n');

disp(summaryTable);

fprintf('\nDetailed results saved to:\n%s\n',detailFile);

fprintf('\nSummary results saved to:\n%s\n',summaryFile);
