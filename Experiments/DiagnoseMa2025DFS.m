
%% DiagnoseMa2025DFS.m
% Examine the stability of the adapted DFS model
% across the same 30 train/test splits.

clear;
clc;
close all;

%% Project paths
scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

addpath(fullfile(projectRoot, 'Models'));

resultsFolder = fullfile(projectRoot, 'Results');
figuresFolder = fullfile(projectRoot, 'Figures');

if ~exist(figuresFolder, 'dir')
    mkdir(figuresFolder);
end

%% Load previous experiment results
T = readtable(fullfile(resultsFolder, ...
    'FourModel_Comparison_Detailed.csv'));

dfsRows = strcmp(T.Method, 'Ma2025 DFS');
T = T(dfsRows, :);

vehicles = {'CAV-L', 'CAV-H'};
coefficients = {'CL', 'CD'};

fprintf('========================================\n');
fprintf(' Ma2025 DFS Stability Diagnostics\n');
fprintf('========================================\n');

%% Analyze all four prediction tasks
for v = 1:numel(vehicles)

    for c = 1:numel(coefficients)

        vehicle = vehicles{v};
        coefficient = coefficients{c};

        idx = strcmp(T.Vehicle, vehicle) & ...
              strcmp(T.Coefficient, coefficient);

        D = sortrows(T(idx, :), 'Repeat');

        rmse = D.RMSE;

        fprintf('\n%s - %s\n', vehicle, coefficient);
        fprintf('Mean RMSE   : %.6f\n', mean(rmse));
        fprintf('Median RMSE : %.6f\n', median(rmse));
        fprintf('Std RMSE    : %.6f\n', std(rmse));
        fprintf('Minimum RMSE: %.6f\n', min(rmse));
        fprintf('Maximum RMSE: %.6f\n', max(rmse));

        [sortedErrors, order] = sort(rmse, 'descend');

        fprintf('\nWorst 5 splits:\n');

        for k = 1:min(5, numel(order))
            fprintf('Repeat %2d : RMSE = %.6f\n', ...
                D.Repeat(order(k)), sortedErrors(k));
        end

        %% Plot RMSE across repetitions
        fig = figure('Color', 'w');

        plot(D.Repeat, rmse, '-o', ...
            'LineWidth', 1.5, ...
            'MarkerSize', 5);

        hold on;
        yline(median(rmse), '--', 'Median');
        hold off;

        xlabel('Repetition');
        ylabel('Test RMSE');

        title(sprintf('DFS Stability: %s - %s', ...
            vehicle, coefficient));

        grid on;

        filename = sprintf('DFS_Stability_%s_%s.png', ...
            strrep(vehicle, '-', ''), coefficient);

        exportgraphics(fig, ...
            fullfile(figuresFolder, filename), ...
            'Resolution', 300);

        close(fig);

    end

end

fprintf('\nDFS diagnostic analysis completed.\n');
