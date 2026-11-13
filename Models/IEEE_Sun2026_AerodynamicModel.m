
classdef IEEE_Sun2026_AerodynamicModel
    % Aerodynamic force and moment relationships based on
    % Sun et al. (2026), IEEE Sensors Journal.
    %
    % This class implements the aerodynamic relationships,
    % not the trained PINN or fitted coefficient database.

    methods (Static)

        function [L, D, MA] = computeForces( ...
                rho, V, Sref, chord, CL, CD, Cm, ...
                alpha, Xcg)

            % Dynamic pressure
            qbar = 0.5 * rho .* V.^2;

            % Aerodynamic lift and drag
            L = qbar .* Sref .* CL;
            D = qbar .* Sref .* CD;

            % Normal aerodynamic force
            Z = -D .* sin(alpha) - L .* cos(alpha);

            % Aerodynamic pitching moment
            MA = qbar .* Sref .* chord .* Cm ...
                - Xcg .* Z;
        end

        function [CL, CD, Cm] = combineCoefficients( ...
                CL_alpha, CD_alpha, Cm_alpha, ...
                CL_elevon, CD_elevon, Cm_elevon, ...
                Cm_q, qPitch, chord, V)

            % Normalized pitch rate
            qPitchBar = qPitch .* chord ./ (2 .* V);

            % Symmetric elevon contributions
            CL = CL_alpha + 2 .* CL_elevon;
            CD = CD_alpha + 2 .* CD_elevon;

            Cm = Cm_alpha + 2 .* Cm_elevon ...
                + Cm_q .* qPitchBar;
        end
    end
end
