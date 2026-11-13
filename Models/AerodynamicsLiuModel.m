classdef AerodynamicsLiuModel
    % Exploratory transcription of Liu & Liang (2024), Eq. (6), p. 3447.
    % CAV fitting relationships attributed by Liu & Liang to their ref. [7].
    % Input alpha is radians; converted to degrees for the published fit.
    % WARNING: alpha units are inferred from the paper's 5-20 degree
    % sampling range, not explicitly stated alongside Eq. (6).
    % WARNING: CD constant +0.442 is printed in the paper but unverified
    % against the original source. Not validated for physical simulation.
    methods (Static)
        function aero = calculate(Mach, alpha, dynamicPressure, referenceArea)
            validateattributes(Mach,{'numeric'},{'real','finite','scalar','positive'});
            validateattributes(alpha,{'numeric'},{'real','finite','scalar'});
            validateattributes(dynamicPressure,{'numeric'},{'real','finite','scalar','nonnegative'});
            validateattributes(referenceArea,{'numeric'},{'real','finite','scalar','positive'});
            aDeg = rad2deg(alpha);
            CL = 0.0366*aDeg + 0.2664*exp(-0.20*Mach) - 0.1177;
            CD = 7.53e-4*aDeg^2 + 0.27*exp(-0.407*Mach) + 0.0442;
            aero = struct('Mach',Mach,'alpha',alpha,'alphaDegrees',aDeg,...
                'CL',CL,'CD',CD,'LoverD',CL/CD,...
                'Lift',dynamicPressure*referenceArea*CL,...
                'Drag',dynamicPressure*referenceArea*CD,...
                'source','Liu and Liang (2024), Eq. (6), CAV fit (provisional)');
        end
    end
end
