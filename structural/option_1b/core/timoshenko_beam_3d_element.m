function [ke, me] = timoshenko_beam_3d_element(varargin)
%TIMOSHENKO_BEAM_3D_ELEMENT 12x12 Stiffness and Consistent Mass Matrices for 3D Timoshenko Beam.
%
%   PURPOSE:
%     Computes the 12x12 local element stiffness matrix [ke] and 12x12 consistent
%     mass matrix [me] with rotary inertia for a 3D Timoshenko beam element.
%     Utilizes exact coupled Timoshenko shape functions derived from the homogeneous
%     differential equations of beam equilibrium (Cowper 1966; Przemieniecki 1968),
%     guaranteeing ZERO shear locking even for deep beam regimes (Phi >> 1).
%
%   SUPPORTED SIGNATURES:
%     1. [ke, me] = timoshenko_beam_3d_element(E, G, A, Iy, Iz, J, Asy, Asz, rho, Le)
%     2. [ke, me] = timoshenko_beam_3d_element(L, A, Izz, Iyy, J, E, G, rho, kappa_y, kappa_z)
%     3. [ke, me] = timoshenko_beam_3d_element(elem_params_struct)
%
%   DOFs ORDER (Local Node 1 then Node 2):
%     [u_x1, u_y1, u_z1, th_x1, th_y1, th_z1, u_x2, u_y2, u_z2, th_x2, th_y2, th_z2]'
%
%   PROVENANCE & LITERATURE REFERENCES:
%     [1] Cowper, G. R. (1966), "The Shear Coefficient in Timoshenko's Beam Theory",
%         ASME J. Appl. Mech., 33(2): 335-340.
%     [2] Przemieniecki, J. S. (1968), "Theory of Matrix Structural Analysis",
%         McGraw-Hill, New York, Chapter 5 (Eqs 5.48-5.54).
%     [3] Davis, R., Henshell, R. D., and Warburton, G. B. (1972), "A Timoshenko
%         beam element", J. Sound and Vibration, 22(4): 475-487.
%     [4] ASTM A572 Grade 50 Standard Specification for High-Strength Low-Alloy Steel.
%     [5] Joy Global / P&H Mining Equipment: XS-3923-1 & XS-4222.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Argument Parsing & Normalization
    if nargin == 1 && isstruct(varargin{1})
        p = varargin{1};
        L   = p.L;
        A   = p.A;
        Izz = p.Izz;
        Iyy = p.Iyy;
        J   = p.J;
        E   = p.E;
        G   = p.G;
        rho = p.rho;
        if isfield(p, 'kappa_y'), kappa_y = p.kappa_y; else, kappa_y = p.Asy / p.A; end
        if isfield(p, 'kappa_z'), kappa_z = p.kappa_z; else, kappa_z = p.Asz / p.A; end
    elseif nargin == 10
        if varargin{1} > 1e6
            % Signature: (E, G, A, Iy, Iz, J, Asy, Asz, rho, Le)
            E   = varargin{1};
            G   = varargin{2};
            A   = varargin{3};
            Iyy = varargin{4};
            Izz = varargin{5};
            J   = varargin{6};
            Asy = varargin{7};
            Asz = varargin{8};
            rho = varargin{9};
            L   = varargin{10};
            kappa_y = Asy / A;
            kappa_z = Asz / A;
        else
            % Signature: (L, A, Izz, Iyy, J, E, G, rho, kappa_y, kappa_z)
            L       = varargin{1};
            A       = varargin{2};
            Izz     = varargin{3};
            Iyy     = varargin{4};
            J       = varargin{5};
            E       = varargin{6};
            G       = varargin{7};
            rho     = varargin{8};
            kappa_y = varargin{9};
            kappa_z = varargin{10};
            if kappa_y > 1.0, kappa_y = kappa_y / A; end
            if kappa_z > 1.0, kappa_z = kappa_z / A; end
        end
    else
        error('timoshenko_beam_3d_element:InvalidInput', 'Expected 10 arguments or a parameter struct.');
    end

    % Input validation
    assert(L > 0, 'Element length L must be positive.');
    assert(A > 0, 'Cross-sectional area A must be positive.');
    assert(E > 0 && G > 0, 'Elastic moduli E and G must be positive.');
    assert(Izz > 0 && Iyy > 0, 'Area moments of inertia must be positive.');

    %% 2. Initialize Matrices
    ke = zeros(12, 12);
    me = zeros(12, 12);

    %% 3. Axial Terms (DOFs 1, 7: u_x1, u_x2)
    k_ax = (E * A) / L;
    ke(1, 1) =  k_ax; ke(1, 7) = -k_ax;
    ke(7, 1) = -k_ax; ke(7, 7) =  k_ax;

    m_ax = (rho * A * L) / 6.0;
    me(1, 1) = 2.0 * m_ax; me(1, 7) = m_ax;
    me(7, 1) = m_ax;       me(7, 7) = 2.0 * m_ax;

    %% 4. Torsional Terms (DOFs 4, 10: th_x1, th_x2)
    k_tor = (G * J) / L;
    ke(4, 4) =  k_tor; ke(4, 10) = -k_tor;
    ke(10, 4) = -k_tor; ke(10, 10) =  k_tor;

    Ip = Izz + Iyy; % Polar second moment of area
    m_tor = (rho * Ip * L) / 6.0;
    me(4, 4) = 2.0 * m_tor; me(4, 10) = m_tor;
    me(10, 4) = m_tor;       me(10, 10) = 2.0 * m_tor;

    %% 5. In-Plane Bending (x-y Plane, DOFs 2, 6, 8, 12: u_y1, th_z1, u_y2, th_z2)
    % Dimensionless Timoshenko shear deformation parameter Phi_y:
    phi_y = (12.0 * E * Izz) / (kappa_y * G * A * L^2);
    den_y = 1.0 + phi_y;

    % Exact stiffness coefficients (zero shear locking):
    k_y1 = (12.0 * E * Izz) / (L^3 * den_y);
    k_y2 = (6.0 * E * Izz) / (L^2 * den_y);
    k_y3 = ((4.0 + phi_y) * E * Izz) / (L * den_y);
    k_y4 = ((2.0 - phi_y) * E * Izz) / (L * den_y);

    ke(2, 2)  =  k_y1; ke(2, 6)  =  k_y2; ke(2, 8)  = -k_y1; ke(2, 12) =  k_y2;
    ke(6, 2)  =  k_y2; ke(6, 6)  =  k_y3; ke(6, 8)  = -k_y2; ke(6, 12) =  k_y4;
    ke(8, 2)  = -k_y1; ke(8, 6)  = -k_y2; ke(8, 8)  =  k_y1; ke(8, 12) = -k_y2;
    ke(12, 2) =  k_y2; ke(12, 6) =  k_y4; ke(12, 8) = -k_y2; ke(12, 12) =  k_y3;

    % Consistent Mass Matrix (Translational + Rotary Inertia per Davis et al. 1972):
    c_yt = (rho * A * L) / (den_y^2);
    m11_y = 13.0/35.0 + 7.0/10.0*phi_y + 1.0/3.0*phi_y^2;
    m12_y = (11.0/210.0 + 11.0/120.0*phi_y + 1.0/24.0*phi_y^2) * L;
    m13_y = 9.0/70.0 + 3.0/10.0*phi_y + 1.0/6.0*phi_y^2;
    m14_y = (13.0/420.0 + 3.0/40.0*phi_y + 1.0/24.0*phi_y^2) * L;
    m22_y = (1.0/105.0 + 1.0/60.0*phi_y + 1.0/120.0*phi_y^2) * L^2;
    m24_y = (1.0/140.0 + 1.0/60.0*phi_y + 1.0/120.0*phi_y^2) * L^2;

    c_yr = (rho * Izz) / (L * den_y^2);
    r11_y = 6.0/5.0;
    r12_y = (1.0/10.0 - 1.0/2.0*phi_y) * L;
    r22_y = (2.0/15.0 + 1.0/6.0*phi_y + 1.0/3.0*phi_y^2) * L^2;
    r24_y = (-1.0/30.0 - 1.0/6.0*phi_y + 1.0/6.0*phi_y^2) * L^2;

    me(2, 2)  = c_yt * m11_y + c_yr * r11_y;
    me(2, 6)  = c_yt * m12_y + c_yr * r12_y;
    me(2, 8)  = c_yt * m13_y - c_yr * r11_y;
    me(2, 12) = -c_yt * m14_y + c_yr * r12_y;

    me(6, 2)  = me(2, 6);
    me(6, 6)  = c_yt * m22_y + c_yr * r22_y;
    me(6, 8)  = c_yt * m14_y - c_yr * r12_y;
    me(6, 12) = -c_yt * m24_y + c_yr * r24_y;

    me(8, 2)  = me(2, 8);
    me(8, 6)  = me(6, 8);
    me(8, 8)  = c_yt * m11_y + c_yr * r11_y;
    me(8, 12) = -c_yt * m12_y - c_yr * r12_y;

    me(12, 2) = me(2, 12);
    me(12, 6) = me(6, 12);
    me(12, 8) = me(8, 12);
    me(12, 12) = c_yt * m22_y + c_yr * r22_y;

    %% 6. Out-of-Plane Bending (x-z Plane, DOFs 3, 5, 9, 11: u_z1, th_y1, u_z2, th_y2)
    % Dimensionless Timoshenko shear deformation parameter Phi_z:
    phi_z = (12.0 * E * Iyy) / (kappa_z * G * A * L^2);
    den_z = 1.0 + phi_z;

    k_z1 = (12.0 * E * Iyy) / (L^3 * den_z);
    k_z2 = (6.0 * E * Iyy) / (L^2 * den_z);
    k_z3 = ((4.0 + phi_z) * E * Iyy) / (L * den_z);
    k_z4 = ((2.0 - phi_z) * E * Iyy) / (L * den_z);

    ke(3, 3)  =  k_z1; ke(3, 5)  = -k_z2; ke(3, 9)  = -k_z1; ke(3, 11) = -k_z2;
    ke(5, 3)  = -k_z2; ke(5, 5)  =  k_z3; ke(5, 9)  =  k_z2; ke(5, 11) =  k_z4;
    ke(9, 3)  = -k_z1; ke(9, 5)  =  k_z2; ke(9, 9)  =  k_z1; ke(9, 11) =  k_z2;
    ke(11, 3) = -k_z2; ke(11, 5) =  k_z4; ke(11, 9) =  k_z2; ke(11, 11) =  k_z3;

    % Consistent Mass Matrix:
    c_zt = (rho * A * L) / (den_z^2);
    m11_z = 13.0/35.0 + 7.0/10.0*phi_z + 1.0/3.0*phi_z^2;
    m12_z = (11.0/210.0 + 11.0/120.0*phi_z + 1.0/24.0*phi_z^2) * L;
    m13_z = 9.0/70.0 + 3.0/10.0*phi_z + 1.0/6.0*phi_z^2;
    m14_z = (13.0/420.0 + 3.0/40.0*phi_z + 1.0/24.0*phi_z^2) * L;
    m22_z = (1.0/105.0 + 1.0/60.0*phi_z + 1.0/120.0*phi_z^2) * L^2;
    m24_z = (1.0/140.0 + 1.0/60.0*phi_z + 1.0/120.0*phi_z^2) * L^2;

    c_zr = (rho * Iyy) / (L * den_z^2);
    r11_z = 6.0/5.0;
    r12_z = (1.0/10.0 - 1.0/2.0*phi_z) * L;
    r22_z = (2.0/15.0 + 1.0/6.0*phi_z + 1.0/3.0*phi_z^2) * L^2;
    r24_z = (-1.0/30.0 - 1.0/6.0*phi_z + 1.0/6.0*phi_z^2) * L^2;

    me(3, 3)  = c_zt * m11_z + c_zr * r11_z;
    me(3, 5)  = -c_zt * m12_z - c_zr * r12_z;
    me(3, 9)  = c_zt * m13_z - c_zr * r11_z;
    me(3, 11) = c_zt * m14_z - c_zr * r12_z;

    me(5, 3)  = me(3, 5);
    me(5, 5)  = c_zt * m22_z + c_zr * r22_z;
    me(5, 9)  = -c_zt * m14_z + c_zr * r12_z;
    me(5, 11) = c_zt * m24_z - c_zr * r24_z;

    me(9, 3)  = me(3, 9);
    me(9, 5)  = me(5, 9);
    me(9, 9)  = c_zt * m11_z + c_zr * r11_z;
    me(9, 11) = c_zt * m12_z + c_zr * r12_z;

    me(11, 3) = me(3, 11);
    me(11, 5) = me(5, 11);
    me(11, 9) = me(9, 11);
    me(11, 11) = c_zt * m22_z + c_zr * r22_z;

    % Enforce exact symmetry
    ke = 0.5 * (ke + ke');
    me = 0.5 * (me + me');
end
