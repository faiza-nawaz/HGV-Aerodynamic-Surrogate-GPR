
%% InspectDFSTrainingCoverage.m
% Inspect training-data coverage for the adapted
% Ma et al. (2025) DFS aerodynamic surrogate.
%
% Dataset: CAV-L
% Repetition: 29
% Random seed: 70
%
% Reproduces the ORIGINAL random 70/30 holdout split,
% not the newer stratified split.

clear;
clc;
close all;

%% 1. Project paths

scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

dataFolder = fullfile(projectRoot, 'Data');
figuresFolder = fullfile(projectRoot, 'Figures');

if ~exist(figuresFolder, 'dir')
    mkdir(figuresFolder);
end

%% 2. Load CAV-L dataset

dataPath = fullfile(dataFolder, ...
    'CAVL_Observations.csv');

T = readtable(dataPath);

Mach = T.Mach(:);
AlphaDeg = T.AlphaDeg(:);
CL = T.CL(:);
CD = T.CD(:);

n = numel(Mach);

%% 3. Reproduce random split: repetition 29

baseSeed = 42;
repetition = 29;

rng(baseSeed + repetition - 1);

% Original experiment used floor(70% of samples)
trainFraction = 0.70;

nTrain = floor(trainFraction * n);

randomIndices = randperm(n);

trainIdx = randomIndices(1:nTrain);
testIdx = randomIndices(nTrain+1:end);

%% 4. Extract training and testing observations

trainingTable = table( ...
    Mach(trainIdx), ...
    AlphaDeg(trainIdx), ...
    CL(trainIdx), ...
    CD(trainIdx), ...
    'VariableNames', ...
    {'Mach','AlphaDeg','CL','CD'});

testingTable = table( ...
    Mach(testIdx), ...
    AlphaDeg(testIdx), ...
    CL(testIdx), ...
    CD(testIdx), ...
    'VariableNames', ...
    {'Mach','AlphaDeg','CL','CD'});

% Sort by angle of attack, then Mach number
trainingTable = sortrows( ...
    trainingTable, {'AlphaDeg','Mach'});

testingTable = sortrows( ...
    testingTable, {'AlphaDeg','Mach'});

%% 5. Display training and testing observations

fprintf('========================================\n');
fprintf(' DFS Training Coverage: CAV-L Repeat 29\n');
fprintf('========================================\n');

fprintf('\nTraining observations:\n');
disp(trainingTable(:, {'Mach','AlphaDeg','CL'}));

fprintf('\nTesting observations:\n');
disp(testingTable(:, {'Mach','AlphaDeg','CL'}));

%% 6. Display angle-of-attack coverage

alphaGroups = unique(AlphaDeg);

fprintf('\n----------------------------------------\n');
fprintf(' Angle-of-Attack Coverage\n');
fprintf('----------------------------------------\n');

fprintf('\nAlpha (deg) | Training | Testing\n');

for a = 1:numel(alphaGroups)

    alphaValue = alphaGroups(a);

    nTraining = sum( ...
        AlphaDeg(trainIdx) == alphaValue);

    nTesting = sum( ...
        AlphaDeg(testIdx) == alphaValue);

    fprintf('%11.2f | %8d | %7d\n', ...
        alphaValue, nTraining, nTesting);

end

%% 7. Validate split

assert(isempty(intersect(trainIdx, testIdx)), ...
    'Training and testing observations overlap.');

assert(numel(trainIdx) + numel(testIdx) == n, ...
    'Some observations are missing.');

fprintf('\nTraining samples: %d\n', numel(trainIdx));
fprintf('Testing samples: %d\n', numel(testIdx));

%% 8. Plot training and testing coverage

fig = figure( ...
    'Color', 'w', ...
    'Position', [100 100 900 550]);

scatter( ...
    Mach(trainIdx), ...
    AlphaDeg(trainIdx), ...
    100, ...
    'b', ...
    'filled', ...
    'DisplayName', 'Training observations');

hold on;

scatter( ...
    Mach(testIdx), ...
    AlphaDeg(testIdx), ...
    110, ...
    'r', ...
    'o', ...
    'LineWidth', 2, ...
    'DisplayName', 'Testing observations');

xlabel('Mach Number');
ylabel('Angle of Attack (deg)');

title('CAV-L: DFS Training Coverage, Repeat 29');

legend('Location', 'best');

grid on;
box on;

yticks(alphaGroups);

hold off;

%% 9. Save figure

figurePath = fullfile(figuresFolder, ...
    'DFS_CAVL_Repeat29_TrainingCoverage.png');

exportgraphics(fig, figurePath, ...
    'Resolution', 300);

fprintf('\nCoverage figure saved to:\n%s\n', ...
    figurePath);

fprintf('\nTraining coverage inspection completed.\n');
