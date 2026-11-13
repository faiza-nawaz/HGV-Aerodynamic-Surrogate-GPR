
%% GenerateStatisticalFigure.m
% Figure 3: Statistical aerodynamic surrogate comparison
% Four methods, two vehicle configurations, CL and CD.
% Uses 30 repeated train/test evaluations.

clear;
clc;
close all;

%% 1. Project paths

scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

resultsFolder = fullfile(projectRoot,'Results');
figuresFolder = fullfile(projectRoot,'Figures');

if ~exist(figuresFolder,'dir')
    mkdir(figuresFolder);
end

% Prefer stratified results if they are available.
stratifiedFile = fullfile(resultsFolder, ...
    'FourModel_Stratified_Detailed.csv');

randomFile = fullfile(resultsFolder, ...
    'FourModel_Comparison_Detailed.csv');

if isfile(stratifiedFile)
    resultsFile = stratifiedFile;
    splitDescription = 'Stratified holdout';
elseif isfile(randomFile)
    resultsFile = randomFile;
    splitDescription = 'Random holdout';
else
    error(['No detailed comparison results found. ' ...
        'Run a four-model comparison experiment first.']);
end

T = readtable(resultsFile);

disp('Available columns:');
disp(T.Properties.VariableNames');

%% 2. Identify required columns

names = T.Properties.VariableNames;

vehicleCol = find(strcmpi(names,'Vehicle'),1);
methodCol = find(strcmpi(names,'Method'),1);
coeffCol = find(strcmpi(names,'Coefficient'),1);
rmseCol = find(strcmpi(names,'RMSE'),1);

if isempty(coeffCol)
    coeffCol = find(strcmpi(names,'Coeff'),1);
end

assert(~isempty(vehicleCol) && ...
       ~isempty(methodCol) && ...
       ~isempty(coeffCol) && ...
       ~isempty(rmseCol), ...
       'CSV must contain Vehicle, Method, Coefficient, RMSE.');

vehicle = string(T.(names{vehicleCol}));
method = string(T.(names{methodCol}));
coeff = string(T.(names{coeffCol}));
rmse = T.(names{rmseCol});

assert(isnumeric(rmse) && all(isfinite(rmse)), ...
    'RMSE must contain finite numeric values.');

%% 3. Configure method names

methods = [ ...
    "Duan Analytical", ...
    "Conventional GPR", ...
    "Ma2025 DFS", ...
    "Proposed Residual GPR"];

methodLabels = { ...
    'Duan analytical', ...
    'Conventional GPR', ...
    'Adapted Ma DFS', ...
    'Proposed residual GPR'};

colors = [ ...
    0.48 0.48 0.48; ...
    0.89 0.46 0.16; ...
    0.49 0.34 0.66; ...
    0.06 0.36 0.65];

% Match common spelling variations.
methodNorm = lower(regexprep(method,'[^a-zA-Z0-9]',''));

expectedNorm = lower(regexprep(methods, ...
    '[^a-zA-Z0-9]',''));

% Categories:
% 1 CAV-L CL
% 2 CAV-L CD
% 3 CAV-H CL
% 4 CAV-H CD

vehicles = ["CAV-L","CAV-L","CAV-H","CAV-H"];
coefficients = ["CL","CD","CL","CD"];

categoryLabels = { ...
    'CAV-L: C_L', ...
    'CAV-L: C_D', ...
    'CAV-H: C_L', ...
    'CAV-H: C_D'};

%% 4. Build grouped boxplot data

plotValues = [];
plotPositions = [];
plotMethodID = [];

offsets = [-0.27,-0.09,0.09,0.27];

for c = 1:4

    vehicleMask = strcmpi(vehicle,vehicles(c));
    coeffMask = strcmpi(coeff,coefficients(c));

    for m = 1:4

        selected = vehicleMask & coeffMask & ...
            (methodNorm == expectedNorm(m));

        values = rmse(selected);

        if isempty(values)
            error('Missing results for %s / %s', ...
                categoryLabels{c},methodLabels{m});
        end

        fprintf('%s | %s | N=%d\n', ...
            categoryLabels{c},methodLabels{m}, ...
            numel(values));

        plotValues = [plotValues;values(:)];

        plotPositions = [plotPositions; ...
            (c+offsets(m))*ones(numel(values),1)];

        plotMethodID = [plotMethodID; ...
            m*ones(numel(values),1)];

    end
end

%% 5. Create figure

fig = figure( ...
    'Color','w', ...
    'Units','inches', ...
    'Position',[1 1 7.4 4.0]);

ax = axes(fig);
hold(ax,'on');

positions = unique(plotPositions);

% One box per method within each category.
% Standard boxplots display median, IQR, whiskers,
% and observations outside the whiskers.

for c = 1:4

    for m = 1:4

        pos = c+offsets(m);

        idx = abs(plotPositions-pos) < 1e-9;

        boxchart(ax, ...
            plotPositions(idx), ...
            plotValues(idx), ...
            'BoxFaceColor',colors(m,:), ...
            'BoxEdgeColor',colors(m,:), ...
            'MarkerColor',colors(m,:), ...
            'BoxWidth',0.14, ...
            'MarkerStyle','o');

    end

end

%% 6. Formatting

set(ax, ...
    'FontName','Times New Roman', ...
    'FontSize',9, ...
    'LineWidth',0.8, ...
    'Layer','top');

ax.XTick = 1:4;
ax.XTickLabel = categoryLabels;

xlabel('Vehicle configuration and coefficient');
ylabel('Held-out RMSE');

title('Repeated-split aerodynamic prediction accuracy', ...
    'FontWeight','normal');

grid(ax,'on');
box(ax,'on');

xlim([0.55 4.45]);

% RMSE can differ substantially between methods.
% Log scaling can improve readability.
set(ax,'YScale','log');

%% 7. Legend

legendHandles = gobjects(4,1);

for m = 1:4
    legendHandles(m) = plot(ax,nan,nan,'s', ...
        'MarkerFaceColor',colors(m,:), ...
        'MarkerEdgeColor',colors(m,:), ...
        'MarkerSize',7, ...
        'LineStyle','none');
end

legend(ax,legendHandles,methodLabels, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',2, ...
    'FontSize',8);

%% 8. Export

pngFile = fullfile(figuresFolder, ...
    'Fig3_Statistical_RMSE_Comparison.png');

pdfFile = fullfile(figuresFolder, ...
    'Fig3_Statistical_RMSE_Comparison.pdf');

exportgraphics(fig,pngFile,'Resolution',600);
exportgraphics(fig,pdfFile,'ContentType','vector');

fprintf('\n%s\n',splitDescription);
fprintf('Figure 3 exported successfully.\n');
fprintf('PNG: %s\n',pngFile);
fprintf('PDF: %s\n',pdfFile);

