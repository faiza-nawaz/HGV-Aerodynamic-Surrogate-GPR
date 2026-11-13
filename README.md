![Hypersonic Aerodynamic Surrogate Research](assets/HGV_Banner.png)

# Physics-Constrained Gaussian Process Regression for Hypersonic Vehicle Aerodynamics

**MATLAB Research Project | Hypersonic Aerodynamics | Gaussian Process Regression**

## Overview

This repository contains MATLAB implementations for developing and evaluating Gaussian Process Regression (GPR) surrogate models for hypersonic glide vehicle aerodynamic coefficients.

The research investigates physics-constrained surrogate modeling of aerodynamic lift and drag, combining analytical aerodynamic relationships with data-driven residual corrections.

The project considers CAV-L and CAV-H aerodynamic configurations and examines surrogate accuracy, physical consistency, and predictive uncertainty.

## Research Objectives

- Develop aerodynamic surrogate models for hypersonic glide vehicles.
- Incorporate analytical aerodynamic relationships into GPR-based modeling.
- Evaluate lift and drag coefficient predictions.
- Investigate physics-constrained prediction behavior.
- Assess predictive uncertainty and calibration.
- Support reproducible computational experiments in MATLAB.

## Repository Structure

| Directory | Description |
|---|---|
| `Models/` | Aerodynamic and GPR surrogate models |
| `Experiments/` | Numerical experiments and comparisons |
| `Validation/` | Model evaluation and validation scripts |
| `Configuration/` | Simulation and experiment settings |
| `Data/` | Supporting datasets |
| `Results/` | Experiment outputs |
| `Figures/` | Research visualizations |

## Methodology

The proposed approach combines analytical aerodynamic modeling with Gaussian Process Regression to learn residual corrections.

Physics-related constraints are incorporated to improve the consistency of predicted aerodynamic coefficients across selected operating conditions.

The framework also evaluates prediction uncertainty and compares alternative surrogate formulations.

## Software Requirements

- MATLAB
- Statistics and Machine Learning Toolbox

Additional toolbox dependencies may apply to individual scripts.

## Reproducibility

The repository includes MATLAB models, experiments, and validation scripts.

Detailed execution instructions, dataset provenance, and experiment configurations will be documented as the project is finalized.

## Research Status

**Active research development.**

Current results are based on the implemented models and internal computational evaluations. Independent physical validation and broader generalization assessments remain future research activities.

## License

No open-source license has been assigned. All rights reserved unless otherwise specified.
