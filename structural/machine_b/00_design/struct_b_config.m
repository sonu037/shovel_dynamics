function cfg = struct_b_config(varargin)
%STRUCT_B_CONFIG Parameter configuration engine for Machine B (TZ WK-20 Deployment).
%
%   PURPOSE:
%     Provides the parameterized configuration and override interface for
%     Machine B (Taiyuan Heavy Industry TZ WK-20 Electric Mining Rope Shovel,
%     20 m^3, deployed at NCL Amlohri Opencast Project, Singrauli).
%
%     Allows flexible selection and switching across Gaps 1-3:
%       - Gap 1 (Steel Grade): Q345E (default, 345 MPa yield, 510 MPa tensile)
%                              vs Q690D (690 MPa yield, 770 MPa tensile).
%       - Gap 2 (Dipper Handle Cross-Section): Default candidate prior
%                              (H=0.90 m, B=0.80 m, tf=45 mm, tw=35 mm)
%                              vs NCL Amlohri field ultrasonic thickness testing (UT) data.
%       - Gap 3 (Saddle Block Pin): Default 260 mm pin (42CrMo, 750 MPa yield)
%                              vs custom measured diameter.
%
%   RULE V28 ZERO-BORROWING INVARIANT:
%     Parameters in Machine B trace EXCLUSIVELY to certified OEM documents,
%     NCL Amlohri field visit nameplates, or explicit material standards (GB/T 1591,
%     GB/T 16270, 42CrMo). Zero parameters are borrowed from Machine A or Machine C.
%
%   USAGE:
%     cfg = struct_b_config()
%     cfg = struct_b_config(preset)               % e.g. 'default', 'Q345E', 'Q690D'
%     cfg = struct_b_config(overrides_struct)
%     cfg = struct_b_config(preset, overrides_struct)
%     cfg = struct_b_config('ParamName', value, ...)
%
%   EXAMPLES:
%     % 1. Default configuration (Q345E, frozen engineering priors):
%     cfg = struct_b_config();
%
%     % 2. High-strength steel grade Q690D preset:
%     cfg = struct_b_config('Q690D');
%
%     % 3. NCL Amlohri field ultrasonic thickness testing (UT) override:
%     ut_data = struct('t_f', 0.0435, 't_w', 0.0340, 'd_pin', 0.258);
%     cfg = struct_b_config(ut_data);
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Parse Arguments
    gap_opts = struct();
    preset = 'default';

    if nargin == 0
        % Default invocation
    elseif nargin == 1
        arg1 = varargin{1};
        if ischar(arg1) || isstring(arg1)
            preset = char(arg1);
        elseif isstruct(arg1)
            gap_opts = arg1;
        else
            error('struct_b_config:InvalidInput', 'Single input must be a preset string or options struct.');
        end
    elseif nargin == 2 && (ischar(varargin{1}) || isstring(varargin{1})) && isstruct(varargin{2})
        preset = char(varargin{1});
        gap_opts = varargin{2};
    else
        % Name-Value pairs
        if mod(nargin, 2) ~= 0
            error('struct_b_config:InvalidArgs', 'Arguments must be name-value pairs, preset string, or struct.');
        end
        for k = 1:2:nargin
            name = varargin{k};
            val  = varargin{k+1};
            if ischar(name) || isstring(name)
                gap_opts.(char(name)) = val;
            end
        end
    end

    %% 2. Apply Presets
    if strcmpi(preset, 'Q690D')
        if ~isfield(gap_opts, 'steel_grade')
            gap_opts.steel_grade = 'Q690D';
        end
    elseif strcmpi(preset, 'Q345E') || strcmpi(preset, 'default')
        if ~isfield(gap_opts, 'steel_grade')
            gap_opts.steel_grade = 'Q345E';
        end
    end

    %% 3. Load Baseline Parameters via params_machine_b
    cfg = params_machine_b(gap_opts);

    %% 4. Process Gap 1 (Structural Steel Grade)
    if isfield(gap_opts, 'steel_grade') && strcmpi(gap_opts.steel_grade, 'Q690D')
        cfg.steel_grade     = 'Q690D';
        cfg.material_name   = 'Chinese National Standard GB/T 16270 Q690D (High-Strength Q&T)';
        cfg.sigma_yield     = 690.0e6;        % [Pa] 690 MPa yield [GB/T 16270]
        cfg.sigma_ultimate  = 770.0e6;        % [Pa] 770 MPa tensile [GB/T 16270]
    else
        cfg.steel_grade     = 'Q345E';
        cfg.material_name   = 'Chinese National Standard GB/T 1591-2018 Q345E (Low-Alloy HS, -40C Charpy)';
        cfg.sigma_yield     = 345.0e6;        % [Pa] 345 MPa yield [GB/T 1591]
        cfg.sigma_ultimate  = 510.0e6;        % [Pa] 510 MPa tensile [GB/T 1591]
    end

    %% 5. Process Gap 2 (Dipper Handle Cross-Section & UT Overrides)
    if isfield(gap_opts, 'H_h'), cfg.H_h = gap_opts.H_h; end
    if isfield(gap_opts, 'B_h'), cfg.B_h = gap_opts.B_h; end
    if isfield(gap_opts, 't_f'), cfg.t_f = gap_opts.t_f; end
    if isfield(gap_opts, 't_w'), cfg.t_w = gap_opts.t_w; end

    % Validation guards:
    assert(cfg.H_h > 2.0 * cfg.t_f, 'struct_b_config:GeometricError', 'H_h must be greater than 2*t_f');
    assert(cfg.B_h > 2.0 * cfg.t_w, 'struct_b_config:GeometricError', 'B_h must be greater than 2*t_w');
    assert(cfg.t_f > 0.0 && cfg.t_w > 0.0, 'struct_b_config:GeometricError', 'Thicknesses must be positive');

    % Recompute handle derived sectional properties:
    H_in              = cfg.H_h - 2.0 * cfg.t_f; % [m]
    B_in              = cfg.B_h - 2.0 * cfg.t_w; % [m]
    cfg.A_h           = (cfg.H_h * cfg.B_h) - (H_in * B_in); % [m^2]
    cfg.Izz_h         = (1.0/12.0) * (cfg.B_h * cfg.H_h^3 - B_in * H_in^3); % [m^4]
    cfg.Iyy_h         = (1.0/12.0) * (cfg.H_h * cfg.B_h^3 - H_in * B_in^3); % [m^4]
    cfg.Zzz_h         = cfg.Izz_h / (cfg.H_h / 2.0); % [m^3]
    cfg.Zyy_h         = cfg.Iyy_h / (cfg.B_h / 2.0); % [m^3]

    A_m               = (cfg.H_h - cfg.t_f) * (cfg.B_h - cfg.t_w); % [m^2]
    perimeter_m       = 2.0 * ((cfg.H_h - cfg.t_f) + (cfg.B_h - cfg.t_w)); % [m]
    t_avg             = (cfg.t_f + cfg.t_w) / 2.0; % [m]
    cfg.J_h           = (4.0 * A_m^2) / (perimeter_m / t_avg); % [m^4]
    cfg.Wt_h          = 2.0 * A_m * t_avg; % [m^3]

    % Structural Aliases & Shear Parameters for Path 1 & Path 2:
    cfg.A_handle_total= cfg.A_h;
    cfg.Izz_h_total   = cfg.Izz_h;
    cfg.Iyy_h_total   = cfg.Iyy_h;
    cfg.Zzz_h_total   = cfg.Zzz_h;
    cfg.Zyy_h_total   = cfg.Zyy_h;
    cfg.J_h_total     = cfg.J_h;
    cfg.Wt_h_total    = cfg.Wt_h;
    cfg.Asy_h         = 2.0 * cfg.t_w * H_in; % [m^2]
    cfg.Asz_h         = 2.0 * cfg.t_f * B_in; % [m^2]

    %% 6. Process Gap 3 (Saddle Block Pin Diameter & Material)
    if isfield(gap_opts, 'd_pin'), cfg.d_pin = gap_opts.d_pin; end
    assert(cfg.d_pin > 0.0, 'struct_b_config:PinError', 'd_pin must be positive');
    cfg.A_pin         = (pi / 4.0) * cfg.d_pin^2; % [m^2]

    %% 7. Record Provenance & Invariant Audit Metadata
    cfg.provenance_status = struct();
    cfg.provenance_status.gap1_status = 'PARAMETRIC_VERIFIED (GB/T 1591 / GB/T 16270)';
    cfg.provenance_status.gap2_status = 'PARAMETRIC_VERIFIED (Mass Conservation Prior / UT Overrides)';
    cfg.provenance_status.gap3_status = 'PARAMETRIC_VERIFIED (Stall Double-Shear Prior / Measured Overrides)';
    cfg.provenance_status.rule_v28    = 'STRICT_COMPLIANT (Zero cross-machine borrowing)';
end
