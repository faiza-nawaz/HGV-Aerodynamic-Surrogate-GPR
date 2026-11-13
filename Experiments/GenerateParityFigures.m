
%% GenerateParityFigures.m
% Figure 2: Predicted versus observed aerodynamic coefficients
%
% Vehicles:
%   CAV-L and CAV-H
%
% Models:
%   Duan analytical model
%   Conventional GPR
%   Proposed residual GPR
%
% Figure:
%   (a) Lift coefficient parity
%   (b) Drag coefficient parity
%
% Evaluation:
%   Reproducible stratified holdout by angle of attack
%   70% training, approximately 30% testing
%
% IMPORTANT SCIENTIFIC LIMITATION:
% The Duan analytical equations were fitted using the
% underlying source observations. Their predictions and
% the residual-GPR predictions therefore cannot be
% considered independent out-of-sample validation.
%
% This figure is a preliminary within-source comparison.

clear;
clc;
close all;

%% =====================================================
% 1. PROJECT PATHS
% ======================================================

scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

addpath(fullfile(projectRoot, 'Models'));

dataFolder = fullfile(projectRoot, 'Data');
figuresFolder = fullfile(projectRoot, 'Figures');

if ~exist(figuresFolder, 'dir')
    mkdir(figuresFolder);
end

%% =====================================================
% 2. CONFIGURATION
% ======================================================

vehicleNames = {'CAV-L', 'CAV-H'};

dataFiles = { ...
    'CAVL_Observations.csv', ...
    'CAVH_Observations.csv'};

modelNames = { ...
    'Duan analytical', ...
    'Conventional GPR', ...
    'Proposed residual GPR'};

trainFraction = 0.70;
baseSeed = 42;

% Data accumulated across the two vehicle configurations
observedCL = [];
observedCD = [];

predictedCL = cell(1,3);
predictedCD = cell(1,3);

vehicleID = [];

for k = 1:3
    predictedCL{k} = [];
    predictedCD{k} = [];
end

%% =====================================================
% 3. PROCESS EACH VEHICLE CONFIGURATION
% ======================================================

for v = 1:numel(vehicleNames)

    vehicleName = vehicleNames{v};

    fprintf('\n====================================\n');
    fprintf('Vehicle: %s\n',vehicleName);
    fprintf('====================================\n');

    dataPath = fullfile(dataFolder,dataFiles{v});

    assert(isfile(dataPath), ...
        'Dataset not found: %s',dataPath);

    T = readtable(dataPath);

    requiredColumns = {'Mach','AlphaDeg','CL','CD'};

    assert(all(ismember(requiredColumns, ...
        T.Properties.VariableNames)), ...
        'Required dataset columns are missing.');

    Mach = T.Mach(:);
    Alpha = T.AlphaDeg(:);
    CL = T.CL(:);
    CD = T.CD(:);

    N = numel(Mach);

    assert(all(isfinite([Mach;Alpha;CL;CD])), ...
        'Non-finite dataset values detected.');

    %% Stratified train/test split

    rng(baseSeed + v - 1);

    trainIdx = [];
    testIdx = [];

    alphaLevels = unique(Alpha);

    for a = 1:numel(alphaLevels)

        idx = find(Alpha == alphaLevels(a));

        idx = idx(randperm(numel(idx)));

        nGroup = numel(idx);

        assert(nGroup >= 2, ...
            'Each alpha group needs at least two samples.');

        nTrain = round(trainFraction*nGroup);

        nTrain = max(1,min(nTrain,nGroup-1));

        trainIdx = [trainIdx;idx(1:nTrain)];
        testIdx = [testIdx;idx(nTrain+1:end)];

    end

    assert(isempty(intersect(trainIdx,testIdx)), ...
        'Train/test overlap detected.');

    assert(numel(unique([trainIdx;testIdx])) == N, ...
        'Train/test partition is incomplete.');

    fprintf('Total samples: %d\n',N);
    fprintf('Training: %d\n',numel(trainIdx));
    fprintf('Testing: %d\n',numel(testIdx));

    %% Train conventional GPR

    baseline = AerodynamicGPRBaseline();

    baseline.train( ...
        Mach(trainIdx), ...
        Alpha(trainIdx), ...
        CL(trainIdx), ...
        CD(trainIdx));

    %% Train proposed residual GPR

    proposed = PhysicsInformedAerodynamicGPR(vehicleName);

    proposed.train( ...
        Mach(trainIdx), ...
        Alpha(trainIdx), ...
        CL(trainIdx), ...
        CD(trainIdx));

    %% Predict on held-out samples

    Mt = Mach(testIdx);
    At = Alpha(testIdx);

    CLt = CL(testIdx);
    CDt = CD(testIdx);

    % Duan analytical
    [CL_Duan,CD_Duan] = ...
        proposed.analyticalModel(Mt,At);

    % Conventional GPR
    [CL_GPR,CD_GPR] = ...
        baseline.predict(Mt,At);

    % Proposed residual GPR
    [CL_PI,CD_PI] = ...
        proposed.predict(Mt,At);

    %% Store observations and predictions

    observedCL = [observedCL;CLt];
    observedCD = [observedCD;CDt];

    predictedCL{1} = [predictedCL{1};CL_Duan(:)];
    predictedCL{2} = [predictedCL{2};CL_GPR(:)];
    predictedCL{3} = [predictedCL{3};CL_PI(:)];

    predictedCD{1} = [predictedCD{1};CD_Duan(:)];
    predictedCD{2} = [predictedCD{2};CD_GPR(:)];
    predictedCD{3} = [predictedCD{3};CD_PI(:)];

    vehicleID = [vehicleID; ...
        v*ones(numel(testIdx),1)];

end

%% =====================================================
% 4. COMPUTE PARITY METRICS
% ======================================================

rmseCL = zeros(1,3);
rmseCD = zeros(1,3);

r2CL = zeros(1,3);
r2CD = zeros(1,3);

for k = 1:3

    errCL = observedCL-predictedCL{k};
    errCD = observedCD-predictedCD{k};

    rmseCL(k) = sqrt(mean(errCL.^2));
    rmseCD(k) = sqrt(mean(errCD.^2));

    ssResCL = sum(errCL.^2);
    ssResCD = sum(errCD.^2);

    ssTotCL = sum((observedCL-mean(observedCL)).^2);
    ssTotCD = sum((observedCD-mean(observedCD)).^2);

    r2CL(k) = 1-ssResCL/ssTotCL;
    r2CD(k) = 1-ssResCD/ssTotCD;

end

fprintf('\n====================================\n');
fprintf('Combined Parity Metrics\n');
fprintf('====================================\n');

for k = 1:3

    fprintf('\n%s\n',modelNames{k});

    fprintf('Lift: RMSE=%.6f, R2=%.4f\n', ...
        rmseCL(k),r2CL(k));

    fprintf('Drag: RMSE=%.6f, R2=%.4f\n', ...
        rmseCD(k),r2CD(k));

end

%% =====================================================
% 5. PUBLICATION FIGURE FORMATTING
% ======================================================

fontName = 'Times New Roman';

modelColors = [ ...
    0.43 0.43 0.43; ...
    0.88 0.38 0.12; ...
    0.05 0.30 0.63];

vehicleMarkers = {'o','s'};

fig = figure( ...
    'Color','w', ...
    'Units','inches', ...
    'Position',[1 1 7.4 3.8]);

tl = tiledlayout(1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

%% =====================================================
% 6. PANEL A: LIFT COEFFICIENT PARITY
% ======================================================

ax1 = nexttile;
hold(ax1,'on');

allCL = [observedCL; ...
    predictedCL{1}; ...
    predictedCL{2}; ...
    predictedCL{3}];

minCL = min(allCL);
maxCL = max(allCL);

paddingCL = 0.06*(maxCL-minCL);

limitsCL = [minCL-paddingCL,maxCL+paddingCL];

hIdeal = plot(limitsCL,limitsCL, ...
    'k--','LineWidth',1.3);

hModel = gobjects(3,1);
hVehicle = gobjects(2,1);

for k = 1:3

    for v = 1:2

        mask = vehicleID == v;

        h = scatter( ...
            observedCL(mask), ...
            predictedCL{k}(mask), ...
            35, ...
            'Marker',vehicleMarkers{v}, ...
            'MarkerEdgeColor',modelColors(k,:), ...
            'LineWidth',1.2);

        if v == 1
            hModel(k) = h;
        end

        if k == 1
            hVehicle(v) = h;
        end

    end

end

xlim(limitsCL);
ylim(limitsCL);

axis square;

xlabel('Observed lift coefficient, C_L');
ylabel('Predicted lift coefficient, C_L');

title('(a) Lift coefficient parity', ...
    'FontWeight','normal');

grid on;
box on;

set(ax1, ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'LineWidth',0.8, ...
    'Layer','top');

% Metrics annotation
liftText = sprintf([ ...
    'Model                 RMSE      R^2\n' ...
    'Duan                  %.4f    %.3f\n' ...
    'Conventional GPR      %.4f    %.3f\n' ...
    'Proposed GPR          %.4f    %.3f'], ...
    rmseCL(1),r2CL(1), ...
    rmseCL(2),r2CL(2), ...
    rmseCL(3),r2CL(3));

text(0.03,0.97,liftText, ...
    'Units','normalized', ...
    'VerticalAlignment','top', ...
    'FontName','Consolas', ...
    'FontSize',6.7, ...
    'BackgroundColor','w', ...
    'EdgeColor',[0.80 0.80 0.80], ...
    'Margin',4);

hold(ax1,'off');

%% =====================================================
% 7. PANEL B: DRAG COEFFICIENT PARITY
% ======================================================

ax2 = nexttile;
hold(ax2,'on');

allCD = [observedCD; ...
    predictedCD{1}; ...
    predictedCD{2}; ...
    predictedCD{3}];

minCD = min(allCD);
maxCD = max(allCD);

paddingCD = 0.06*(maxCD-minCD);

limitsCD = [minCD-paddingCD,maxCD+paddingCD];

plot(limitsCD,limitsCD, ...
    'k--','LineWidth',1.3);

for k = 1:3

    for v = 1:2

        mask = vehicleID == v;

        scatter( ...
            observedCD(mask), ...
            predictedCD{k}(mask), ...
            35, ...
            'Marker',vehicleMarkers{v}, ...
            'MarkerEdgeColor',modelColors(k,:), ...
            'LineWidth',1.2);

    end

end

xlim(limitsCD);
ylim(limitsCD);

axis square;

xlabel('Observed drag coefficient, C_D');
ylabel('Predicted drag coefficient, C_D');

title('(b) Drag coefficient parity', ...
    'FontWeight','normal');

grid on;
box on;

set(ax2, ...
    'FontName',fontName, ...
    'FontSize',9, ...
    'LineWidth',0.8, ...
    'Layer','top');

dragText = sprintf([ ...
    'Model                 RMSE      R^2\n' ...
    'Duan                  %.4f    %.3f\n' ...
    'Conventional GPR      %.4f    %.3f\n' ...
    'Proposed GPR          %.4f    %.3f'], ...
    rmseCD(1),r2CD(1), ...
    rmseCD(2),r2CD(2), ...
    rmseCD(3),r2CD(3));

text(0.03,0.97,dragText, ...
    'Units','normalized', ...
    'VerticalAlignment','top', ...
    'FontName','Consolas', ...
    'FontSize',6.7, ...
    'BackgroundColor','w', ...
    'EdgeColor',[0.80 0.80 0.80], ...
    'Margin',4);

hold(ax2,'off');

%% =====================================================
% 8. SHARED LEGEND
% ======================================================

% Legend distinguishes model by color and vehicle by shape.
% Use dummy handles for vehicle-marker explanations.

hold(ax1,'on');

hCAVL = scatter(ax1,nan,nan,35, ...
    'Marker','o', ...
    'MarkerEdgeColor','k', ...
    'LineWidth',1.2);

hCAVH = scatter(ax1,nan,nan,35, ...
    'Marker','s', ...
    'MarkerEdgeColor','k', ...
    'LineWidth',1.2);

hold(ax1,'off');

lgd = legend(ax1, ...
    [hIdeal;hModel;hCAVL;hCAVH], ...
    {'Ideal prediction', ...
     'Duan analytical', ...
     'Conventional GPR', ...
     'Proposed residual GPR', ...
     'CAV-L (circle)', ...
     'CAV-H (square)'}, ...
    'Orientation','horizontal', ...
    'NumColumns',3, ...
    'FontSize',7.5);

lgd.Layout.Tile = 'south';

%% =====================================================
% 9. EXPORT FIGURE
% ======================================================

pngFile = fullfile(figuresFolder, ...
    'Fig2_Aerodynamic_Parity.png');

pdfFile = fullfile(figuresFolder, ...
    'Fig2_Aerodynamic_Parity.pdf');

exportgraphics(fig,pngFile, ...
    'Resolution',600);

exportgraphics(fig,pdfFile, ...
    'ContentType','vector');

fprintf('\nFigure 2 generated successfully.\n');
fprintf('PNG: %s\n',pngFile);
fprintf('PDF: %s\n',pdfFile);
