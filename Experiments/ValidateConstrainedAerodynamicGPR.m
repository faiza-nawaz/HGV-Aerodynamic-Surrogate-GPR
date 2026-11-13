
%% ValidateConstrainedAerodynamicGPR.m
% Compare unconstrained residual GPR and physics-constrained GPR.
%
% Evaluates:
%   1. Held-out CL and CD prediction accuracy
%   2. Drag positivity
%   3. Lift monotonicity with alpha
%   4. Drag monotonicity with alpha
%   5. Aerodynamic response surfaces
%
% Note: Analytical priors were fitted using the underlying
% source observations. This experiment is diagnostic,
% not an independent generalization benchmark.

clear;
clc;
close all;

%% Project paths
scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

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

%% Experiment settings
rng(42);

vehicleTypes = {'CAV-L','CAV-H'};
dataFiles = {'CAVL_Observations.csv', ...
             'CAVH_Observations.csv'};

trainFraction = 0.70;

% Numerical tolerance for derivative checks
tolerance = 1e-8;

summary = {};

%% Process both vehicles
for v = 1:2

    vehicle = vehicleTypes{v};

    fprintf('\n====================================\n');
    fprintf('%s: Constrained GPR Validation\n',vehicle);
    fprintf('====================================\n');

    %% Load observations
    T = readtable(fullfile(dataFolder,dataFiles{v}));

    M = T.Mach(:);
    alpha = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    N = numel(M);

    %% Stratified train/test split by angle of attack
    trainIdx = false(N,1);

    alphaLevels = unique(alpha);

    for a = 1:numel(alphaLevels)

        indices = find(alpha == alphaLevels(a));
        indices = indices(randperm(numel(indices)));

        nTrain = floor(trainFraction*numel(indices));

        % Preserve at least one test point in each
        % angle-of-attack group with >= 2 observations.
        if numel(indices) >= 2
            nTrain = max(1,min(nTrain,numel(indices)-1));
        else
            nTrain = 1;
        end

        trainIdx(indices(1:nTrain)) = true;

    end

    testIdx = ~trainIdx;

    if ~any(testIdx)
        error('No test observations available.');
    end

    fprintf('Training observations: %d\n',sum(trainIdx));
    fprintf('Testing observations : %d\n',sum(testIdx));

    %% Train unconstrained residual GPR
    unconstrained = PhysicsInformedAerodynamicGPR(vehicle);

    unconstrained.train( ...
        M(trainIdx),alpha(trainIdx), ...
        CL(trainIdx),CD(trainIdx));

    %% Train constrained residual GPR
    constrained = PhysicsConstrainedAerodynamicGPR(vehicle);

    constrained.train( ...
        M(trainIdx),alpha(trainIdx), ...
        CL(trainIdx),CD(trainIdx));

    %% Held-out predictions
    [CLu,CDu] = unconstrained.predict( ...
        M(testIdx),alpha(testIdx));

    [CLc,CDc] = constrained.predict( ...
        M(testIdx),alpha(testIdx));

    %% Held-out RMSE
    rmseCLu = sqrt(mean((CL(testIdx)-CLu).^2));
    rmseCDu = sqrt(mean((CD(testIdx)-CDu).^2));

    rmseCLc = sqrt(mean((CL(testIdx)-CLc).^2));
    rmseCDc = sqrt(mean((CD(testIdx)-CDc).^2));

    fprintf('\nHeld-out RMSE:\n');
    fprintf('Unconstrained CL: %.6f\n',rmseCLu);
    fprintf('Constrained   CL: %.6f\n',rmseCLc);
    fprintf('Unconstrained CD: %.6f\n',rmseCDu);
    fprintf('Constrained   CD: %.6f\n',rmseCDc);

    %% Evaluate dense aerodynamic grid
    machGrid = linspace(min(M),max(M),100);
    alphaGrid = linspace(min(alpha),max(alpha),100);

    [MG,AG] = meshgrid(machGrid,alphaGrid);

    [CLug,CDug] = unconstrained.predict(MG(:),AG(:));
    [CLcg,CDcg] = constrained.predict(MG(:),AG(:));

    CLug = reshape(CLug,size(MG));
    CDug = reshape(CDug,size(MG));

    CLcg = reshape(CLcg,size(MG));
    CDcg = reshape(CDcg,size(MG));

    %% Numerical derivative checks
    % Rows vary alpha, columns vary Mach.
    dAlpha = alphaGrid(2)-alphaGrid(1);

    dCLu = diff(CLug,1,1)/dAlpha;
    dCDu = diff(CDug,1,1)/dAlpha;

    dCLc = diff(CLcg,1,1)/dAlpha;
    dCDc = diff(CDcg,1,1)/dAlpha;

    %% Count violations
    violationCLu = sum(dCLu(:)<-tolerance);
    violationCDu = sum(dCDu(:)<-tolerance);

    violationCLc = sum(dCLc(:)<-tolerance);
    violationCDc = sum(dCDc(:)<-tolerance);

    negativeCDu = sum(CDug(:)<=0);
    negativeCDc = sum(CDcg(:)<=0);

    fprintf('\nPhysical constraint violations:\n');

    fprintf('                    Unconstrained  Constrained\n');

    fprintf('Negative drag       %8d       %8d\n', ...
        negativeCDu,negativeCDc);

    fprintf('Lift monotonicity    %8d       %8d\n', ...
        violationCLu,violationCLc);

    fprintf('Drag monotonicity    %8d       %8d\n', ...
        violationCDu,violationCDc);

    %% Store summary
    summary(end+1,:) = { ...
        vehicle,'Unconstrained', ...
        rmseCLu,rmseCDu, ...
        negativeCDu,violationCLu,violationCDu};

    summary(end+1,:) = { ...
        vehicle,'Constrained', ...
        rmseCLc,rmseCDc, ...
        negativeCDc,violationCLc,violationCDc};

    %% Visualization
    fig = figure( ...
        'Color','w', ...
        'Position',[100 100 1200 780]);

    tiledlayout(2,2, ...
        'TileSpacing','compact', ...
        'Padding','compact');

    % Unconstrained lift
    nexttile;
    surf(MG,AG,CLug,'EdgeColor','none');
    hold on;
    scatter3(M,alpha,CL,30,'k','filled');
    title('Unconstrained C_L');
    xlabel('Mach');
    ylabel('Angle of attack (deg)');
    zlabel('C_L');
    view(40,25);
    grid on;

    % Constrained lift
    nexttile;
    surf(MG,AG,CLcg,'EdgeColor','none');
    hold on;
    scatter3(M,alpha,CL,30,'k','filled');
    title('Constrained C_L');
    xlabel('Mach');
    ylabel('Angle of attack (deg)');
    zlabel('C_L');
    view(40,25);
    grid on;

    % Unconstrained drag
    nexttile;
    surf(MG,AG,CDug,'EdgeColor','none');
    hold on;
    scatter3(M,alpha,CD,30,'k','filled');
    title('Unconstrained C_D');
    xlabel('Mach');
    ylabel('Angle of attack (deg)');
    zlabel('C_D');
    view(40,25);
    grid on;

    % Constrained drag
    nexttile;
    surf(MG,AG,CDcg,'EdgeColor','none');
    hold on;
    scatter3(M,alpha,CD,30,'k','filled');
    title('Constrained C_D');
    xlabel('Mach');
    ylabel('Angle of attack (deg)');
    zlabel('C_D');
    view(40,25);
    grid on;

    sgtitle([vehicle, ...
        ': Physics-Constrained Aerodynamic Surrogate']);

    exportgraphics(fig, ...
        fullfile(figuresFolder, ...
        ['ConstrainedGPR_',strrep(vehicle,'-',''),'.png']), ...
        'Resolution',600);

end

%% Save summary
summaryTable = cell2table(summary, ...
    'VariableNames',{ ...
    'Vehicle','Model','RMSE_CL','RMSE_CD', ...
    'NegativeDrag','LiftViolations','DragViolations'});

writetable(summaryTable, ...
    fullfile(resultsFolder, ...
    'ConstrainedGPR_Validation.csv'));

fprintf('\n====================================\n');
fprintf('Validation completed successfully.\n');
fprintf('====================================\n');

disp(summaryTable);
