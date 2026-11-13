classdef AerodynamicsDuanCAVLModel
    % CAV-L fitted aerodynamic coefficients from:
    % Duan et al. (2010), Aerodynamic Coefficients Models of
    % Hypersonic Vehicle Based on Aero Database, Eqs. (4)-(5).
    % Mach is dimensionless; alpha input is radians (converted to degrees).
    % This is a fitted 2-variable lift/drag model, not a 6-DOF moment model.
    methods (Static)
        function aero = calculate(Mach, alpha, dynamicPressure, referenceArea)
            validateattributes(Mach, {'numeric'}, {'real','finite','scalar','positive'});
            validateattributes(alpha, {'numeric'}, {'real','finite','scalar'});
            validateattributes(dynamicPressure, {'numeric'}, {'real','finite','scalar','nonnegative'});
            validateattributes(referenceArea, {'numeric'}, {'real','finite','scalar','positive'});
            alphaDeg = rad2deg(alpha);
            CL = 0.0366*alphaDeg + 0.2664*exp(-0.20*Mach) - 0.1177;
            CD = 7.53e-4*alphaDeg^2 + 0.27*exp(-0.407*Mach) + 0.0442;
            aero = struct('Mach',Mach,'alpha',alpha,'alphaDegrees',alphaDeg, ...
                'CL',CL,'CD',CD,'LoverD',CL/CD, ...
                'Lift',dynamicPressure*referenceArea*CL, ...
                'Drag',dynamicPressure*referenceArea*CD, ...
                'source','Duan et al. (2010), CAV-L, Eqs. (4)-(5)');
        end
    end
end
