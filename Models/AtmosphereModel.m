classdef AtmosphereModel
    % U.S. Standard Atmosphere 1976, geopotential altitude convention.
    %
    % INPUT:
    %   altitude - geopotential altitude (m), scalar or array
    %   Valid range: 0 to 84852 m
    %
    % OUTPUT:
    %   temperature       (K)
    %   pressure          (Pa)
    %   density           (kg/m^3)
    %   speedOfSound      (m/s)
    %   dynamicViscosity  (Pa*s)
    %   layerIndex        (1 to 7)
    %
    % Reference: U.S. Standard Atmosphere, 1976.
    %
    % This model does not include winds, plasma, or high-temperature
    % chemical nonequilibrium effects.

    methods(Static)

        function atmosphere = calculate(altitude)

            %% 1. Validate geopotential altitude

            validateattributes(altitude, {'numeric'}, ...
                {'real','finite','nonempty','>=',0,'<=',84852}, ...
                'AtmosphereModel.calculate','altitude');

            inputSize = size(altitude);
            H = double(altitude(:));

            %% 2. Constants

            g0 = 9.80665;          % m/s^2
            R = 287.05287;         % J/(kg*K), dry air
            gamma = 1.4;

            %% 3. Atmospheric layer definitions
            % Columns: [base geopotential altitude (m),
            %           base temperature (K),
            %           temperature lapse rate (K/m)]

            layers = [
                    0, 288.15, -0.0065;
                11000, 216.65,  0.0000;
                20000, 216.65,  0.0010;
                32000, 228.65,  0.0028;
                47000, 270.65,  0.0000;
                51000, 270.65, -0.0028;
                71000, 214.65, -0.0020;
                84852, 186.946, 0.0000
            ];

            Hb = layers(:,1);
            Tb = layers(:,2);
            L = layers(:,3);

            numberOfLayers = length(Hb) - 1;

            %% 4. Pressure at each layer base

            Pb = zeros(size(Hb));
            Pb(1) = 101325;       % Pa at sea level

            for i = 1:numberOfLayers

                deltaH = Hb(i+1) - Hb(i);

                if L(i) == 0
                    Pb(i+1) = Pb(i) * exp( ...
                        -g0 * deltaH / (R * Tb(i)));
                else
                    Tnext = Tb(i) + L(i) * deltaH;

                    Pb(i+1) = Pb(i) * ...
                        (Tnext / Tb(i))^(-g0 / (R * L(i)));
                end
            end

            %% 5. Calculate atmospheric properties

            n = numel(H);

            T = zeros(n,1);
            P = zeros(n,1);
            rho = zeros(n,1);
            a = zeros(n,1);
            mu = zeros(n,1);
            layerIndex = zeros(n,1);

            % Sutherland's law constants for air
            Tref = 273.15;        % K
            muRef = 1.716e-5;     % Pa*s
            S = 110.4;             % K

            for j = 1:n

                % Select the layer for this geopotential altitude.
                idx = find(H(j) >= Hb(1:end-1), 1, 'last');
                idx = min(idx, numberOfLayers);

                layerIndex(j) = idx;
                deltaH = H(j) - Hb(idx);

                % Temperature
                T(j) = Tb(idx) + L(idx) * deltaH;

                % Pressure
                if L(idx) == 0
                    P(j) = Pb(idx) * exp( ...
                        -g0 * deltaH / (R * Tb(idx)));
                else
                    P(j) = Pb(idx) * ...
                        (T(j) / Tb(idx))^ ...
                        (-g0 / (R * L(idx)));
                end

                % Density
                rho(j) = P(j) / (R * T(j));

                % Speed of sound
                a(j) = sqrt(gamma * R * T(j));

                % Dynamic viscosity: Sutherland's law
                mu(j) = muRef * (T(j) / Tref)^1.5 * ...
                    (Tref + S) / (T(j) + S);
            end

            %% 6. Return outputs in the input shape

            atmosphere.geopotentialAltitude = reshape(H, inputSize);
            atmosphere.temperature = reshape(T, inputSize);
            atmosphere.pressure = reshape(P, inputSize);
            atmosphere.density = reshape(rho, inputSize);
            atmosphere.speedOfSound = reshape(a, inputSize);
            atmosphere.dynamicViscosity = reshape(mu, inputSize);
            atmosphere.layerIndex = reshape(layerIndex, inputSize);

        end
    end
end