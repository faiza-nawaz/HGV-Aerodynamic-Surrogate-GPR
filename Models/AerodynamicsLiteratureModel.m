classdef AerodynamicsLiteratureModel
    % Longitudinal, zero-control-deflection reference model.
    % Source: Keshmiri, Colgren & Mirmirani, AIAA 2005-6257,
    % Section IV, hypersonic CL_a and CD_a polynomials (pp. 6-7).
    % alpha input in RADIANS; published polynomial alpha in DEGREES.
    % This is a source-specific generic aircraft, NOT a calibrated compact HGV.
    % No lateral-directional coefficients or moments are provided here.
    methods (Static)
        function aero = calculate(Mach, alpha, dynamicPressure, referenceArea)
            validateattributes(Mach, {'numeric'}, {'real','finite','scalar','positive'});
            validateattributes(alpha, {'numeric'}, {'real','finite','scalar'});
            validateattributes(dynamicPressure, {'numeric'}, {'real','finite','scalar','nonnegative'});
            validateattributes(referenceArea, {'numeric'}, {'real','finite','scalar','positive'});
            if Mach < 5 || Mach > 20
                error('Literature model restricted to Mach 5-20 for initial study.');
            end
            a = rad2deg(alpha);

            tol = 1e-10;

            if a < -4 - tol || a > 12 + tol
                error('Angle of attack must be between -4 and 12 degrees.');
            end

            % Correct insignificant floating-point boundary errors
            a = min(max(a, -4), 12);
            M = Mach;
            CL = -8.19e-2 + M*4.70e-2 + a*1.86e-2 ...
                - a*M*4.73e-4 - M^2*9.19e-3 - a^2*1.52e-4 ...
                + (a*M)^2*5.99e-7 + M^3*7.74e-4 + a^3*4.08e-6 ...
                - M^4*2.93e-5 - a^4*3.91e-7 + M^5*4.12e-7 ...
                + a^5*1.30e-8;
            CD = 8.717e-2 - M*3.307e-2 + a*3.179e-3 ...
                - a*M*1.250e-4 + M^2*5.036e-3 - a^2*1.100e-3 ...
                + (a*M)^2*1.405e-7 - M^3*3.658e-4 + a^3*3.175e-4 ...
                + M^4*1.274e-5 - a^4*2.985e-5 - M^5*1.705e-7 ...
                + a^5*9.766e-7;
            if CD <= 0
                error('Nonpositive drag coefficient: verify model applicability.');
            end
            aero = struct('Mach',M,'alpha',alpha,'alphaDegrees',a, ...
                'CL',CL,'CD',CD,'Lift',dynamicPressure*referenceArea*CL, ...
                'Drag',dynamicPressure*referenceArea*CD,'LoverD',CL/CD, ...
                'referenceArea',referenceArea, ...
                'source','Keshmiri et al., AIAA 2005-6257, Sec. IV, hypersonic basic vehicle');
        end
    end
end
