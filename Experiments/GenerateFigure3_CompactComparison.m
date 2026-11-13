
%% Figure 3: Compact Three-Model Comparison
clear; clc; close all;

root = fileparts(fileparts(mfilename('fullpath')));
resultsDir = fullfile(root,'Results');
figDir = fullfile(root,'Figures');

if ~exist(figDir,'dir')
    mkdir(figDir);
end

S = readtable(fullfile(resultsDir, ...
    'RepeatedThreeModel_Summary.csv'));

vehicles = {'CAV-L','CAV-H'};
models = {'Unconstrained', ...
    'MachOnlyConstrained', ...
    'FlexibleConstrained'};

labels = {'Unconstrained GPR', ...
    'Mach-only constrained', ...
    'Flexible constrained'};

colors = [0.12 0.43 0.85;
    0.95 0.48 0.15;
    0.12 0.68 0.42];

means = zeros(4,3);
stds = zeros(4,3);

for v = 1:2
    for m = 1:3

        idx = strcmp(S.Vehicle,vehicles{v}) & ...
            strcmp(S.Model,models{m});

        row = S(idx,:);

        iCL = 2*v-1;
        iCD = 2*v;

        means(iCL,m) = row.MeanRMSE_CL;
        means(iCD,m) = row.MeanRMSE_CD;

        stds(iCL,m) = row.StdRMSE_CL;
        stds(iCD,m) = row.StdRMSE_CD;
    end
end

fig = figure('Color','w', ...
    'Position',[100 100 1250 570]);

b = bar(means,'grouped');
hold on;

for m = 1:3
    b(m).FaceColor = colors(m,:);
    b(m).EdgeColor = 'none';

    x = b(m).XEndPoints;

    errorbar(x,means(:,m),stds(:,m), ...
        'k','LineStyle','none', ...
        'LineWidth',1.1, ...
        'CapSize',7);
end

set(gca,'XTick',1:4, ...
    'XTickLabel',{'CAV-L C_L', ...
    'CAV-L C_D', ...
    'CAV-H C_L', ...
    'CAV-H C_D'});

ylabel('Root Mean Square Error');

title('Repeated-Split Aerodynamic Prediction Accuracy', ...
    'FontWeight','bold');

legend(labels,'Location','northwest');

grid on;
box on;

set(gca,'FontSize',12, ...
    'LineWidth',1.1);

pngFile = fullfile(figDir, ...
    'Fig3_CompactModelComparison.png');

pdfFile = fullfile(figDir, ...
    'Fig3_CompactModelComparison.pdf');

exportgraphics(fig,pngFile,'Resolution',600);
exportgraphics(fig,pdfFile,'ContentType','vector');

fprintf('\nFigure 3 saved successfully.\n');
fprintf('%s\n%s\n',pngFile,pdfFile);
