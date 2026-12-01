function [ke, me] = opt1b_ref_element(L, A, Izz, Iyy, J, E, G, rho, ky, kz)
%OPT1B_REF_ELEMENT Reference Oracle: 12x12 Timoshenko 3D Element Stiffness & Mass.
%   Uses exact coupled shape functions (Cowper 1966, Przemieniecki 1968)
%   to eliminate shear locking as Le -> 0 or Phi -> infinity.
%
%   DOFs per element: [u1, v1, w1, th_x1, th_y1, th_z1, u2, v2, w2, th_x2, th_y2, th_z2]
%   Reference: explorer_cb_theory / Project MT-189

    if nargin < 9 || isempty(ky); ky = 0.450; end
    if nargin < 10 || isempty(kz); kz = 0.350; end

    ke = zeros(12, 12);
    me = zeros(12, 12);

    % 1. Axial terms (DOFs 1, 7: u_x1, u_x2)
    k_ax = (E * A) / L;
    ke(1, 1) =  k_ax; ke(1, 7) = -k_ax;
    ke(7, 1) = -k_ax; ke(7, 7) =  k_ax;

    m_ax = (rho * A * L) / 6.0;
    me(1, 1) = 2.0 * m_ax; me(1, 7) = m_ax;
    me(7, 1) = m_ax;       me(7, 7) = 2.0 * m_ax;

    % 2. Torsion terms (DOFs 4, 10: th_x1, th_x2)
    k_tor = (G * J) / L;
    ke(4, 4) =  k_tor; ke(4, 10) = -k_tor;
    ke(10, 4) = -k_tor; ke(10, 10) =  k_tor;

    Ip = Izz + Iyy;
    m_tor = (rho * Ip * L) / 6.0;
    me(4, 4) = 2.0 * m_tor; me(4, 10) = m_tor;
    me(10, 4) = m_tor;       me(10, 10) = 2.0 * m_tor;

    % 3. In-plane bending (x-y plane, DOFs 2, 6, 8, 12: u_y1, th_z1, u_y2, th_z2)
    phi_y = (12.0 * E * Izz) / (ky * G * A * L^2);
    den_y = 1.0 + phi_y;

    k_y1 = (12.0 * E * Izz) / (L^3 * den_y);
    k_y2 = (6.0 * E * Izz) / (L^2 * den_y);
    k_y3 = ((4.0 + phi_y) * E * Izz) / (L * den_y);
    k_y4 = ((2.0 - phi_y) * E * Izz) / (L * den_y);

    ke(2, 2)  =  k_y1; ke(2, 6)  =  k_y2; ke(2, 8)  = -k_y1; ke(2, 12) =  k_y2;
    ke(6, 2)  =  k_y2; ke(6, 6)  =  k_y3; ke(6, 8)  = -k_y2; ke(6, 12) =  k_y4;
    ke(8, 2)  = -k_y1; ke(8, 6)  = -k_y2; ke(8, 8)  =  k_y1; ke(8, 12) = -k_y2;
    ke(12, 2) =  k_y2; ke(12, 6) =  k_y4; ke(12, 8) = -k_y2; ke(12, 12) =  k_y3;

    % In-plane consistent mass (translation + rotary inertia)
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

    % 4. Out-of-plane bending (x-z plane, DOFs 3, 5, 9, 11: u_z1, th_y1, u_z2, th_y2)
    phi_z = (12.0 * E * Iyy) / (kz * G * A * L^2);
    den_z = 1.0 + phi_z;

    k_z1 = (12.0 * E * Iyy) / (L^3 * den_z);
    k_z2 = (6.0 * E * Iyy) / (L^2 * den_z);
    k_z3 = ((4.0 + phi_z) * E * Iyy) / (L * den_z);
    k_z4 = ((2.0 - phi_z) * E * Iyy) / (L * den_z);

    ke(3, 3)  =  k_z1; ke(3, 5)  = -k_z2; ke(3, 9)  = -k_z1; ke(3, 11) = -k_z2;
    ke(5, 3)  = -k_z2; ke(5, 5)  =  k_z3; ke(5, 9)  =  k_z2; ke(5, 11) =  k_z4;
    ke(9, 3)  = -k_z1; ke(9, 5)  =  k_z2; ke(9, 9)  =  k_z1; ke(9, 11) =  k_z2;
    ke(11, 3) = -k_z2; ke(11, 5) =  k_z4; ke(11, 9) =  k_z2; ke(11, 11) =  k_z3;

    % Out-of-plane consistent mass (translation + rotary inertia)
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
