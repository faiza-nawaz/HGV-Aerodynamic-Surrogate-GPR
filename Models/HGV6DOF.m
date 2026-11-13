classdef HGV6DOF < handle
    % HGV6DOF
    % Hypersonic vehicle trajectory and rotational dynamics model.
    %
    % STATE VECTOR (12x1):
    % x = [r; longitude; latitude; V; gamma; heading;
    %      p; q; bodyYawRate; roll; pitch; yaw]
    %
    % r           : Earth-centred radial distance (m)
    % longitude   : Longitude (rad)
    % latitude    : Latitude (rad)
    % V           : Speed relative to the rotating-Earth frame (m/s)
    % gamma       : Flight-path angle (rad), positive upward
    % heading     : Heading from local north (rad)
    % p, q, bodyYawRate : Body angular rates (rad/s)
    % roll, pitch, yaw  : Euler attitude angles (rad)
    %
    % CONTROLS:
    % controls.alpha : Angle of attack (rad)
    % controls.beta  : Sideslip angle (rad)
    % controls.sigma : Bank angle (rad)
    %
    % This is a development model. The trajectory equations use a
    % spherical rotating-Earth formulation. Translational trajectory
    % and body rotational states are not yet fully coupled through
    % attitude, sideslip, and aerodynamic force transformations.
    %
    % Aerodynamic coefficients are illustrative until calibrated
    % against suitable hypersonic aerodynamic data.

    properties
        % Simulation configuration
        Config

        % Vehicle mass and inertia
        mass = 1000                 % kg
        inertia = diag([1000, 5000, 5000]) % kg*m^2

        % Reference geometry
        Sref = 10                   % m^2
        bref = 5                    % m
        cref = 2                    % m

        % Earth model
        Re = 6378137                 % m, spherical Earth radius
        mu = 3.986004418e14          % m^3/s^2
        omega_e = 7.292115e-5        % rad/s

        % Radius used for geometric-to-geopotential altitude conversion
        ReAtmosphere = 6356766       % m
    end

    methods
        function obj = HGV6DOF(config)
            % Constructor.
            %
            % Usage:
            %   config = SimulationConfig();
            %   vehicle = HGV6DOF(config);

            if nargin < 1 || isempty(config)
                config = SimulationConfig();
            end

            obj.Config = config;

            % Use the existing project configuration.
            obj.mass = config.mass;
            obj.Sref = config.S;
            obj.bref = config.b;
            obj.cref = config.c;
        end

        function x0 = buildInitialState(obj, h0, longitude0, ...
                latitude0, V0, gamma0, heading0, ...
                p0, q0, r0, roll0, pitch0, yaw0)
            % BUILDINITIALSTATE Construct the 12-state initial vector.
            %
            % All angles are in radians.
            % h0 is geometric altitude in metres.

            validateattributes(h0, {'numeric'}, ...
                {'real','finite','scalar','nonnegative'});

            validateattributes(V0, {'numeric'}, ...
                {'real','finite','scalar','positive'});

            if h0 > 84852
                error('HGV6DOF:InitialAltitudeOutOfRange', ...
                    'Initial altitude exceeds the current atmosphere model range.');
            end

            radius = obj.Re + h0;

            x0 = [ ...
                radius;
                longitude0;
                latitude0;
                V0;
                gamma0;
                heading0;
                p0;
                q0;
                r0;
                roll0;
                pitch0;
                yaw0];

            validateattributes(x0, {'numeric'}, ...
                {'real','finite','vector','numel',12});
        end

        function h = getAltitude(obj, x)
            % GETALTITUDE Geometric altitude in metres.
            %
            % Accepts one state vector or a matrix of states with
            % states stored in columns.

            validateattributes(x, {'numeric'}, ...
                {'real','finite','2d'});

            if size(x,1) ~= 12
                error('HGV6DOF:InvalidStateSize', ...
                    'The state input must have 12 rows.');
            end

            h = x(1,:) - obj.Re;
        end

        function dxdt = EOM(obj, t, x, controls)
            % EOM Compute the state derivative.
            % Compatible with ode45.
            %
            % controls is supplied by an external guidance/control law.
            % The time argument is retained for ODE solver compatibility.

            %#ok<INUSD>

            validateattributes(x, {'numeric'}, ...
                {'real','finite','vector','numel',12});

            x = x(:);

            % Provide defaults for control inputs not supplied.
            if nargin < 4 || isempty(controls)
                controls = struct();
            end

            controls = obj.completeControls(controls);

            % ---------------------------------------------------------
            % 1. Unpack the state
            % ---------------------------------------------------------
            radius   = x(1);
            latitude = x(3);
            V        = x(4);
            gamma    = x(5);
            heading  = x(6);

            p = x(7);
            q = x(8);
            rBody = x(9);

            roll  = x(10);
            pitch = x(11);

            % ---------------------------------------------------------
            % 2. Check the state and coordinate singularities
            % ---------------------------------------------------------
            if radius <= 0
                error('HGV6DOF:InvalidRadius', ...
                    'Earth-centred radius must be positive.');
            end

            if V <= 1
                error('HGV6DOF:SpeedTooLow', ...
                    'Speed must exceed 1 m/s for these equations.');
            end

            if abs(cos(gamma)) < 1e-5
                error('HGV6DOF:FlightPathSingularity', ...
                    'Heading equations are singular near vertical flight.');
            end

            if abs(cos(latitude)) < 1e-5
                error('HGV6DOF:LatitudeSingularity', ...
                    'Longitude equations are singular near the poles.');
            end

            if abs(cos(pitch)) < 1e-5
                error('HGV6DOF:EulerSingularity', ...
                    'Euler attitude equations are singular near pitch +/-90 deg.');
            end

            % ---------------------------------------------------------
            % 3. Geometric and geopotential altitude
            % ---------------------------------------------------------
            h = radius - obj.Re;

            if h < 0
                error('HGV6DOF:BelowEarthSurface', ...
                    'The vehicle has reached an altitude below zero.');
            end

            if h > 84852
                error('HGV6DOF:AtmosphereAltitudeOutOfRange', ...
                    ['Altitude exceeds the current atmosphere model ', ...
                     'limit of 84852 m geometric altitude.']);
            end

            H = obj.ReAtmosphere * h / (obj.ReAtmosphere + h);

            % ---------------------------------------------------------
            % 4. Atmospheric properties
            % ---------------------------------------------------------
            atm = AtmosphereModel.calculate(H);

            rho = atm.density;
            aSound = atm.speedOfSound;

            if ~isscalar(rho) || ~isfinite(rho) || rho <= 0
                error('HGV6DOF:InvalidDensity', ...
                    'Atmospheric density must be finite and positive.');
            end

            if ~isscalar(aSound) || ~isfinite(aSound) || aSound <= 0
                error('HGV6DOF:InvalidSpeedOfSound', ...
                    'Speed of sound must be finite and positive.');
            end

            Mach = V / aSound;
            qbar = 0.5 * rho * V^2;

            % ---------------------------------------------------------
            % 5. Aerodynamic forces and moments
            % ---------------------------------------------------------
            aero = AerodynamicsModel.calculate( ...
                Mach, controls.alpha, controls.beta, ...
                qbar, obj.Config);

            % The current aerodynamic model returns lift, drag, side
            % force and moments. The trajectory model below uses lift,
            % drag and bank angle in a point-mass formulation.
            %
            % Side force is not included in the trajectory equations
            % in this version. Its consistent inclusion requires a
            % specified sideslip/force-axis convention.

            Lift = aero.Lift;
            Drag = aero.Drag;

            momentsBody = [ ...
                aero.RollMoment;
                aero.PitchMoment;
                aero.YawMoment];

            % ---------------------------------------------------------
            % 6. Spherical-Earth trajectory equations
            % ---------------------------------------------------------
            % These equations assume V is measured relative to the
            % rotating Earth and use the selected flight-path and
            % heading angle conventions.

            g = obj.mu / radius^2;
            we = obj.omega_e;

            dr = V * sin(gamma);

            dLongitude = ...
                V * cos(gamma) * sin(heading) ...
                / (radius * cos(latitude));

            dLatitude = ...
                V * cos(gamma) * cos(heading) / radius;

            dV = ...
                -Drag / obj.mass ...
                - g * sin(gamma) ...
                + we^2 * radius * cos(latitude) * ...
                (sin(gamma)*cos(latitude) ...
                - cos(gamma)*sin(latitude)*cos(heading));

            dGamma = ...
                Lift*cos(controls.sigma)/(obj.mass*V) ...
                - (g/V - V/radius)*cos(gamma) ...
                + 2*we*cos(latitude)*sin(heading) ...
                + (we^2*radius*cos(latitude)/V) * ...
                (cos(gamma)*cos(latitude) ...
                + sin(gamma)*sin(latitude)*cos(heading));

            dHeading = ...
                Lift*sin(controls.sigma) ...
                /(obj.mass*V*cos(gamma)) ...
                + (V*cos(gamma)*sin(heading)*tan(latitude))/radius ...
                + 2*we*sin(latitude) ...
                - 2*we*cos(latitude)*cos(heading)*tan(gamma) ...
                + (we^2*radius*sin(latitude)*cos(latitude)*sin(heading)) ...
                /(V*cos(gamma));

            % ---------------------------------------------------------
            % 7. Rigid-body rotational equations
            % ---------------------------------------------------------
            I = obj.inertia;
            omegaBody = [p; q; rBody];

            if ~isequal(size(I), [3,3]) || ...
                    any(~isfinite(I(:))) || ...
                    norm(I-I.', 'fro') > 1e-10 || ...
                    any(eig(I) <= 0)

                error('HGV6DOF:InvalidInertia', ...
                    'Inertia must be symmetric and positive definite.');
            end

            % Euler rigid-body equation:
            % I*omega_dot = M - omega x (I*omega)
            angularAcceleration = I \ ...
                (momentsBody - cross(omegaBody, I*omegaBody));

            % ---------------------------------------------------------
            % 8. Euler attitude kinematics (3-2-1 sequence)
            % ---------------------------------------------------------
            dRoll = p ...
                + (q*sin(roll) + rBody*cos(roll))*tan(pitch);

            dPitch = q*cos(roll) - rBody*sin(roll);

            dYaw = ...
                (q*sin(roll) + rBody*cos(roll))/cos(pitch);

            % ---------------------------------------------------------
            % 9. Assemble the 12-state derivative
            % ---------------------------------------------------------
            dxdt = [ ...
                dr;
                dLongitude;
                dLatitude;
                dV;
                dGamma;
                dHeading;
                angularAcceleration;
                dRoll;
                dPitch;
                dYaw];
        end

        function sol = simulate(obj, tspan, x0, controlFunc, odeOpts)
            % SIMULATE Integrate the model with ode45.
            %
            % controlFunc must be a function handle:
            % controls = controlFunc(t,x)
            %
            % Guidance and control logic remain outside this class.

            if nargin < 4 || isempty(controlFunc)
                controlFunc = @(t,x) struct( ...
                    'alpha', 0, 'beta', 0, 'sigma', 0);
            end

            if ~isa(controlFunc, 'function_handle')
                error('HGV6DOF:InvalidControlFunction', ...
                    'controlFunc must be a function handle.');
            end

            if nargin < 5 || isempty(odeOpts)
                odeOpts = odeset( ...
                    'RelTol', 1e-7, ...
                    'AbsTol', 1e-8);
            end

            validateattributes(x0, {'numeric'}, ...
                {'real','finite','vector','numel',12});

            if numel(tspan) < 2 || any(~isfinite(tspan)) || ...
                    any(diff(tspan) <= 0)
                error('HGV6DOF:InvalidTimeSpan', ...
                    'tspan must be a strictly increasing time vector.');
            end

            x0 = x0(:);

            odefun = @(t,x) obj.EOM( ...
                t, x, controlFunc(t,x));

            sol = ode45(odefun, tspan, x0, odeOpts);
        end
    end

    methods (Access = private)
        function controls = completeControls(~, controls)
            % Add zero defaults for missing control fields.

            if ~isstruct(controls) || ~isscalar(controls)
                error('HGV6DOF:InvalidControls', ...
                    'Controls must be a scalar structure.');
            end

            requiredFields = {'alpha','beta','sigma'};

            for k = 1:numel(requiredFields)
                field = requiredFields{k};

                if ~isfield(controls, field) || isempty(controls.(field))
                    controls.(field) = 0;
                end

                validateattributes(controls.(field), {'numeric'}, ...
                    {'real','finite','scalar'});
            end
        end
    end
end