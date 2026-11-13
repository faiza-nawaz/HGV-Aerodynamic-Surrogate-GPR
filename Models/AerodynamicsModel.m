classdef AerodynamicsModel

    methods(Static)

        function aero = calculate( ...
                Mach, alpha, beta, dynamicPressure, config)

            % Generic aerodynamic model - development stage.
            % Angles are in radians; dynamicPressure is in Pa.
            %
            % IMPORTANT:
            % All coefficients below are temporary illustrative
            % values. They are NOT validated HGV aerodynamic data.

            validateattributes(Mach, {'numeric'}, ...
                {'real','finite','scalar','nonnegative'});

            validateattributes(alpha, {'numeric'}, ...
                {'real','finite','scalar'});

            validateattributes(beta, {'numeric'}, ...
                {'real','finite','scalar'});

            validateattributes(dynamicPressure, {'numeric'}, ...
                {'real','finite','scalar','nonnegative'});

            % Temporary longitudinal coefficients
            CL = config.CL0 + config.CLalpha * alpha;
            CD = config.CD0 + config.CDalpha * alpha^2;

            % Temporary lateral-directional coefficients
            CY = -0.5 * beta;

            % Temporary moment coefficients
            Cl = -0.1 * beta;
            Cm = -0.5 * alpha;
            Cn =  0.1 * beta;

            % Aerodynamic forces (N)
            Lift = dynamicPressure * config.S * CL;
            Drag = dynamicPressure * config.S * CD;
            SideForce = dynamicPressure * config.S * CY;

            % Reference dimensions (m)
            b = config.b;
            c = config.c;

            % Aerodynamic moments (N*m)
            RollMoment  = dynamicPressure * config.S * b * Cl;
            PitchMoment = dynamicPressure * config.S * c * Cm;
            YawMoment   = dynamicPressure * config.S * b * Cn;

            % Output structure
            aero.Mach = Mach;
            aero.alpha = alpha;
            aero.beta = beta;
            aero.dynamicPressure = dynamicPressure;

            aero.CL = CL;
            aero.CD = CD;
            aero.CY = CY;

            aero.Cl = Cl;
            aero.Cm = Cm;
            aero.Cn = Cn;

            aero.Lift = Lift;
            aero.Drag = Drag;
            aero.SideForce = SideForce;

            aero.RollMoment = RollMoment;
            aero.PitchMoment = PitchMoment;
            aero.YawMoment = YawMoment;
        end
    end
end