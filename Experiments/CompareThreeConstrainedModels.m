
%% CompareThreeConstrainedModels.m
% Physics-Constrained Aerodynamic Surrogate Modeling
%
% Compares:
% 1. PhysicsInformedAerodynamicGPR
% 2. PhysicsConstrainedAerodynamicGPR
% 3. FlexiblePhysicsConstrainedGPR
%
% Vehicles:
% CAV-L and CAV-H
%
% Evaluation:
% - Stratified 70/30 train/test split
% - Held-out RMSE
% - Physical constraint violations
% - Raw vs projected flexible predictions
% - Four-panel aerodynamic surface figures
%
% This is a diagnostic experiment, not independent validation.

clear;
clc;
close all;

%% 1. Project directories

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

rng(42);

vehicles = {'CAV-L','CAV-H'};

dataFiles = { ...
    'CAVL_Observations.csv', ...
    'CAVH_Observations.csv'};

modelNames = { ...
    'Unconstrained', ...
    'MachOnlyConstrained', ...
    'FlexibleConstrained'};

results = cell(0,7);
projectionResults = cell(0,7);

%% 2. Vehicle loop

for v = 1:numel(vehicles)

    vehicle = vehicles{v};

    fprintf('\n====================================\n');
    fprintf('%s: THREE-MODEL COMPARISON\n',vehicle);
    fprintf('====================================\n');

    %% 3. Load observations

    dataFile = fullfile(dataFolder,dataFiles{v});

    T = readtable(dataFile);

    M = T.Mach(:);
    alpha = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    %% 4. Stratified train/test split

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
            nTrain = max(1,min(n-1,floor(0.70*n)));
        end

        trainIdx(idx(1:nTrain)) = true;

        if nTrain < n
            testIdx(idx(nTrain+1:end)) = true;
        end

    end

    fprintf('Training observations: %d\n',sum(trainIdx));
    fprintf('Testing observations : %d\n',sum(testIdx));

    Mtrain = M(trainIdx);
    Atrain = alpha(trainIdx);
    CLtrain = CL(trainIdx);
    CDtrain = CD(trainIdx);

    Mtest = M(testIdx);
    Atest = alpha(testIdx);
    CLtest = CL(testIdx);
    CDtest = CD(testIdx);

    %% 5. Train all three models

    fprintf('\nTraining models...\n');

    model1 = PhysicsInformedAerodynamicGPR(vehicle);

    model1.train( ...
        Mtrain,Atrain,CLtrain,CDtrain);

    model2 = PhysicsConstrainedAerodynamicGPR(vehicle);

    model2.train( ...
        Mtrain,Atrain,CLtrain,CDtrain);

    model3 = FlexiblePhysicsConstrainedGPR(vehicle);

    model3.train( ...
        Mtrain,Atrain,CLtrain,CDtrain);

    models = {model1,model2,model3};

    fprintf('All models trained successfully.\n');

    %% 6. Held-out RMSE
    %
    % Flexible-model predictions are evaluated
    % individually to obtain unprojected values.
    %
    % This avoids query-grid-dependent projection
    % affecting the reported held-out RMSE.

    fprintf('\nHeld-out RMSE:\n');

    fprintf('%-23s %-12s %-12s\n', ...
        'Model','CL RMSE','CD RMSE');

    for k = 1:3

        if k < 3

            [CLhat,CDhat] = ...
                models{k}.predict(Mtest,Atest);

        else

            [CL0test,CD0test] = ...
                model3.analyticalModel(Mtest,Atest);

            [rCLtest,~] = predict( ...
                model3.gpCL,[Mtest,Atest]);

            [zCDtest,~] = predict( ...
                model3.gpCD,[Mtest,Atest]);

            CLhat = CL0test+rCLtest;

            CDhat = CD0test.*exp(zCDtest);

        end

        CLhat = CLhat(:);
        CDhat = CDhat(:);

        rmseCL = sqrt(mean( ...
            (CLhat-CLtest).^2));

        rmseCD = sqrt(mean( ...
            (CDhat-CDtest).^2));

        fprintf('%-23s %-12.6f %-12.6f\n', ...
            modelNames{k},rmseCL,rmseCD);

        results(end+1,:) = { ...
            vehicle,modelNames{k}, ...
            rmseCL,rmseCD, ...
            NaN,NaN,NaN};

    end

    %% 7. Create aerodynamic evaluation grid

    machGrid = linspace(min(M),max(M),100);

    alphaGrid = linspace( ...
        min(alpha),max(alpha),100);

    [MG,AG] = meshgrid(machGrid,alphaGrid);

    CLsurfaces = cell(1,3);
    CDsurfaces = cell(1,3);

    %% 8. Physical constraint validation

    fprintf('\nPhysical constraint violations:\n');

    fprintf('%-23s %-12s %-12s %-12s\n', ...
        'Model','CD <= 0','CL slope','CD slope');

    tol = 1e-8;

    for k = 1:3

        [CLgrid,CDgrid] = ...
            models{k}.predict(MG,AG);

        % Ensure matrix dimensions match the grid
        CLgrid = reshape(CLgrid,size(MG));
        CDgrid = reshape(CDgrid,size(MG));

        CLsurfaces{k} = CLgrid;
        CDsurfaces{k} = CDgrid;

        negativeDrag = sum( ...
            CDgrid(:) <= 0);

        liftViolations = sum( ...
            diff(CLgrid,1,1) < -tol,'all');

        dragViolations = sum( ...
            diff(CDgrid,1,1) < -tol,'all');

        fprintf('%-23s %-12d %-12d %-12d\n', ...
            modelNames{k}, ...
            negativeDrag, ...
            liftViolations, ...
            dragViolations);

        row = size(results,1)-3+k;

        results{row,5} = negativeDrag;
        results{row,6} = liftViolations;
        results{row,7} = dragViolations;

    end

    %% 9. Flexible model: raw predictions
    %
    % Directly reconstruct the predictions
    % before monotonic projection.

    [CL0,CD0] = model3.analyticalModel( ...
        MG(:),AG(:));

    [rCL,~] = predict( ...
        model3.gpCL,[MG(:),AG(:)]);

    [zCD,~] = predict( ...
        model3.gpCD,[MG(:),AG(:)]);

    CLraw = reshape( ...
        CL0+rCL,size(MG));

    CDraw = reshape( ...
        CD0.*exp(zCD),size(MG));

    %% 10. Flexible model: projected predictions

    CLprojected = CLsurfaces{3};
    CDprojected = CDsurfaces{3};

    projectionCL = max(abs( ...
        CLprojected(:)-CLraw(:)));

    projectionCD = max(abs( ...
        CDprojected(:)-CDraw(:)));

    rawCLViolations = sum( ...
        diff(CLraw,1,1) < -tol,'all');

    rawCDViolations = sum( ...
        diff(CDraw,1,1) < -tol,'all');

    projectedCLViolations = sum( ...
        diff(CLprojected,1,1) < -tol,'all');

    projectedCDViolations = sum( ...
        diff(CDprojected,1,1) < -tol,'all');

    fprintf('\nFlexible-model projection effects:\n');

    fprintf('Maximum CL adjustment: %.8f\n', ...
        projectionCL);

    fprintf('Maximum CD adjustment: %.8f\n', ...
        projectionCD);

    fprintf('Raw CL monotonicity violations: %d\n', ...
        rawCLViolations);

    fprintf('Raw CD monotonicity violations: %d\n', ...
        rawCDViolations);

    fprintf('Projected CL violations: %d\n', ...
        projectedCLViolations);

    fprintf('Projected CD violations: %d\n', ...
        projectedCDViolations);

    projectionResults(end+1,:) = { ...
        vehicle, ...
        projectionCL, ...
        projectionCD, ...
        rawCLViolations, ...
        rawCDViolations, ...
        projectedCLViolations, ...
        projectedCDViolations};

    %% 11. Four-panel aerodynamic surfaces

    fig = figure( ...
        'Color','w', ...
        'Position',[100 100 1200 850]);

    tiledlayout(2,2, ...
        'TileSpacing','compact', ...
        'Padding','compact');

    % Unconstrained lift
    nexttile;

    surf(MG,AG,CLsurfaces{1}, ...
        'EdgeColor','none');

    title('Unconstrained GPR - Lift');
    xlabel('Mach');
    ylabel('Angle of Attack (deg)');
    zlabel('C_L');
    colorbar;
    view(40,25);
    grid on;

    % Flexible constrained lift
    nexttile;

    surf(MG,AG,CLsurfaces{3}, ...
        'EdgeColor','none');

    title('Flexible Constrained GPR - Lift');
    xlabel('Mach');
    ylabel('Angle of Attack (deg)');
    zlabel('C_L');
    colorbar;
    view(40,25);
    grid on;

    % Unconstrained drag
    nexttile;

    surf(MG,AG,CDsurfaces{1}, ...
        'EdgeColor','none');

    title('Unconstrained GPR - Drag');
    xlabel('Mach');
    ylabel('Angle of Attack (deg)');
    zlabel('C_D');
    colorbar;
    view(40,25);
    grid on;

    % Flexible constrained drag
    nexttile;

    surf(MG,AG,CDsurfaces{3}, ...
        'EdgeColor','none');

    title('Flexible Constrained GPR - Drag');
    xlabel('Mach');
    ylabel('Angle of Attack (deg)');
    zlabel('C_D');
    colorbar;
    view(40,25);
    grid on;

    sgtitle(sprintf( ...
        '%s: Aerodynamic Surrogate Comparison', ...
        vehicle));

    %% 12. Save figure
    %
    % saveas is used here instead of exportgraphics.

    vehicleTag = strrep(vehicle,'-','');

    figureFile = fullfile(figuresFolder, ...
        ['ThreeModel_' vehicleTag '.png']);

    drawnow;

    saveas(fig,figureFile);

    fprintf('\nFigure saved:\n%s\n',figureFile);

end  % End of vehicle loop

%% 13. Save numerical comparison results

resultTable = cell2table(results, ...
    'VariableNames',{ ...
    'Vehicle', ...
    'Model', ...
    'RMSE_CL', ...
    'RMSE_CD', ...
    'NegativeDrag', ...
    'LiftViolations', ...
    'DragViolations'});

comparisonFile = fullfile(resultsFolder, ...
    'ThreeModel_Comparison.csv');

writetable(resultTable,comparisonFile);

%% 14. Save projection diagnostics

projectionTable = cell2table(projectionResults, ...
    'VariableNames',{ ...
    'Vehicle', ...
    'MaxCLAdjustment', ...
    'MaxCDAdjustment', ...
    'RawCLViolations', ...
    'RawCDViolations', ...
    'ProjectedCLViolations', ...
    'ProjectedCDViolations'});

projectionFile = fullfile(resultsFolder, ...
    'FlexibleProjection_Diagnostics.csv');

writetable(projectionTable,projectionFile);

%% 15. Display final summary

fprintf('\n====================================\n');
fprintf('THREE-MODEL COMPARISON COMPLETED\n');
fprintf('====================================\n');

disp(resultTable);

fprintf('\nProjection diagnostics:\n');

disp(projectionTable);

fprintf('\nResults saved to:\n%s\n',comparisonFile);

fprintf('\nProjection diagnostics saved to:\n%s\n', ...
    projectionFile);

fprintf('\nAll experiments completed.\n');

