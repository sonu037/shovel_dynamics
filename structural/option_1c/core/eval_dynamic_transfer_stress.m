function res = eval_dynamic_transfer_stress(tensor_data, F_dyn, Kt_factors)
%EVAL_DYNAMIC_TRANSFER_STRESS Ultra-Fast Real-Time Multi-Axial Stress Evaluator.

    F_vec = F_dyn(:);
    if length(F_vec) < 10
        F_vec = [F_vec; zeros(10 - length(F_vec), 1)];
    else
        F_vec = F_vec(1:10);
    end

    N_stations = tensor_data.N_stations;

    % BLAS Level-2 Matrix-Vector Contraction
    s_xx_vec = tensor_data.M_xx * F_vec;
    s_xy_vec = tensor_data.M_xy * F_vec;
    s_xz_vec = tensor_data.M_xz * F_vec;
    s_yy_vec = tensor_data.M_yy * F_vec;

    % Vectorized 3D Von Mises Equivalent Stress:
    s_vM_vec = sqrt( s_xx_vec.^2 - s_xx_vec .* s_yy_vec + s_yy_vec.^2 + 3.0 * (s_xy_vec.^2 + s_xz_vec.^2) );

    % Apply Kt factors
    if nargin < 3 || isempty(Kt_factors)
        s_hotspot_vec = s_vM_vec .* tensor_data.Kt_mask_vec;
        Kt_mask = tensor_data.Kt_mask;
    else
        Kt_mask = Kt_factors.Kt_nom * ones(N_stations, 4);
        Kt_mask(1:5, :) = Kt_factors.Kt_trunnion;
        i_mid = round(N_stations / 2);
        Kt_mask(max(1, i_mid-2):min(N_stations, i_mid+2), :) = Kt_factors.Kt_saddle;
        s_hotspot_vec = s_vM_vec .* Kt_mask(:);
    end

    % Reshape back to [N_stations x 4]
    sigma_xx      = reshape(s_xx_vec, N_stations, 4);
    tau_xy        = reshape(s_xy_vec, N_stations, 4);
    tau_xz        = reshape(s_xz_vec, N_stations, 4);
    sigma_yy      = reshape(s_yy_vec, N_stations, 4);
    sigma_vM      = reshape(s_vM_vec, N_stations, 4);
    sigma_hotspot = reshape(s_hotspot_vec, N_stations, 4);

    % Find peak stresses
    peak_vM = max(s_vM_vec);
    peak_hotspot = max(s_hotspot_vec);
    [~, max_idx] = max(s_vM_vec);
    peak_station = mod(max_idx - 1, N_stations) + 1;
    peak_quad = floor((max_idx - 1) / N_stations) + 1;

    % Package output struct
    res.sigma_xx      = sigma_xx;
    res.tau_xy        = tau_xy;
    res.tau_xz        = tau_xz;
    res.sigma_yy      = sigma_yy;
    res.sigma_vM      = sigma_vM;
    res.sigma_hotspot = sigma_hotspot;
    res.peak_vM       = peak_vM;
    res.peak_hotspot  = peak_hotspot;
    res.peak_station  = peak_station;
    res.peak_quad     = peak_quad;
    res.Kt_mask       = Kt_mask;
end
