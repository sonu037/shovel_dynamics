function [tensor_data, P] = build_machine_a_transfer_tensor(N_stations, q_state)
%BUILD_MACHINE_A_TRANSFER_TENSOR Builds Option 1C Transfer Tensor for Machine A (P&H 2100BL).
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 1 || isempty(N_stations)
        N_stations = 100;
    end

    if nargin < 2 || isempty(q_state)
        q_state.theta_3 = deg2rad(-15.0);
        q_state.d_4     = 5.50;
        q_state.theta_1 = 0.0;
    end

    P = params_option_1c_machine_a();
    x_stations = linspace(0.0, P.L_boom, N_stations);
    props = calc_vlasov_warping_properties(P, x_stations);
    tensor_data = build_3d_stress_transfer_tensor(P, q_state, x_stations, props);
end
