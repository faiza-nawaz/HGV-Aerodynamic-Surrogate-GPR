
%% GenerateAerodynamicSurfaces.m
% Figure 4: Three-dimensional aerodynamic response surfaces
%
% Proposed residual GPR surrogate
% Vehicle: CAV-L
%
% Surface height:
%   Predicted aerodynamic coefficient
%
% Surface color:
%   Predictive standard deviation
%
% Black markers:
%   Available aerodynamic observations
%
% IMPORTANT:
% Surfaces between observed conditions represent
% interpolation or extrapolation by the surrogate.
% Uncertainty is nominal and not calibrated.

clear;
clc;
close all;

%% 1. Project paths

scriptFolder = fileparts(mfilename('fullpath'));
projectRoot = fileparts(scriptFolder);

addpath(fullfile(projectRoot,'Models'));

dataFile = fullfile(projectRoot, ...
    'Data','CAVL_Observations.csv');

figuresFolder = fullfile(projectRoot,'Figures');

if ~exist(figuresFolder,'dir')
    mkdir(figuresFolder);
end

%% 2. Load aerodynamic observations

T = readtable(dataFile);

Mach = T.Mach(:);
Alpha = T.AlphaDeg(:);

CL = T.CL(:);
CD = T.CD(:);

assert(all(isfinite([Mach;Alpha;CL;CD])), ...
    'Non-finite observations detected.');

%% 3. Train proposed aerodynamic surrogate
% Use all observations for the response-surface
% visualization, not for held-out evaluation.

model = PhysicsInformedAerodynamicGPR('CAV-L');

model.train(Mach,Alpha,CL,CD);

%% 4. Construct Mach-alpha grid

machVector = linspace(min(Mach),max(Mach),65);

alphaVector = linspace(min(Alpha),max(Alpha),55);

[Mgrid,Agrid] = meshgrid(machVector,alphaVector);

%% 5. Evaluate surrogate

[CLpred,CDpred,sigmaCL,sigmaCD] = ...
    model.predict(Mgrid(:),Agrid(:));

CLsurface = reshape(CLpred,size(Mgrid));
CDsurface = reshape(CDpred,size(Mgrid));

sigmaCLsurface = reshape(sigmaCL,size(Mgrid));
sigmaCDsurface = reshape(sigmaCD,size(Mgrid));

assert(all(isfinite([ ...
    CLsurface(:);CDsurface(:); ...
    sigmaCLsurface(:);sigmaCDsurface(:)])), ...
    'Non-finite surface predictions detected.');

%% 6. Figure configuration

fig = figure( ...
    'Color','w', ...
    'Units','inches', ...
    'Position',[1 1 10 4.5], ...
    'Renderer','opengl');

tl = tiledlayout(1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

%% 7. Lift response surface

ax1 = nexttile;
hold(ax1,'on');

surf(ax1,Mgrid,Agrid,CLsurface,sigmaCLsurface, ...
    'EdgeColor','none', ...
    'FaceAlpha',0.96);

% Observed aerodynamic data
scatter3(ax1,Mach,Alpha,CL, ...
    34,'k','filled', ...
    'MarkerEdgeColor','w', ...
    'LineWidth',0.5);

xlabel('Mach number');
ylabel('Angle of attack (deg)');
zlabel('Lift coefficient, C_L');

title('(a) Lift response surface', ...
    'FontWeight','normal');

colormap(ax1,parula);
cb1 = colorbar(ax1);
cb1.Label.String = 'Predictive \sigma_{C_L}';

shading(ax1,'interp');

view(ax1,[-38 25]);

grid(ax1,'on');
box(ax1,'on');

set(ax1, ...
    'FontName','Times New Roman', ...
    'FontSize',9, ...
    'LineWidth',0.8);

hold(ax1,'off');

%% 8. Drag response surface

ax2 = nexttile;
hold(ax2,'on');

surf(ax2,Mgrid,Agrid,CDsurface,sigmaCDsurface, ...
    'EdgeColor','none', ...
    'FaceAlpha',0.96);

scatter3(ax2,Mach,Alpha,CD, ...
    34,'k','filled', ...
    'MarkerEdgeColor','w', ...
    'LineWidth',0.5);

xlabel('Mach number');
ylabel('Angle of attack (deg)');
zlabel('Drag coefficient, C_D');

title('(b) Drag response surface', ...
    'FontWeight','normal');

colormap(ax2,parula);
cb2 = colorbar(ax2);
cb2.Label.String = 'Predictive \sigma_{C_D}';

shading(ax2,'interp');

view(ax2,[-38 25]);

grid(ax2,'on');
box(ax2,'on');

set(ax2, ...
    'FontName','Times New Roman', ...
    'FontSize',9, ...
    'LineWidth',0.8);

hold(ax2,'off');

%% 9. Export

pngFile = fullfile(figuresFolder, ...
    'Fig4_Aerodynamic_Response_Surfaces.png');

pdfFile = fullfile(figuresFolder, ...
    'Fig4_Aerodynamic_Response_Surfaces.pdf');

exportgraphics(fig,pngFile,'Resolution',600);
exportgraphics(fig,pdfFile,'ContentType','vector');

fprintf('\nFigure 4 generated successfully.\n');
fprintf('PNG: %s\n',pngFile);
fprintf('PDF: %s\n',pdfFile);
