function overall_status = run_option_1b_e2e_suite()
%RUN_OPTION_1B_E2E_SUITE Master Autonomous E2E Test Runner for Option 1B CMS.
%
%   PURPOSE:
%     Executes all 5 standalone verification test suites for Option 1B Component Mode
%     Synthesis (Craig-Bampton Substructuring) under Project MT-189:
%       1. test_option_1b_fea_100elem      (Tier 1 & Tier 2: 100-elem 3D FEA)
%       2. test_option_1b_cb_reduction     (Tier 1 & Tier 2: Craig-Bampton CMS)
%       3. test_option_1b_static_parity    (Tier 3: Static parity vs 100-elem & 1A)
%       4. test_option_1b_stress_recovery  (Tier 3 & Tier 4: S_CB & Transient shocks)
%       5. test_option_1b_multi_machine    (Tier 3 & Tier 4: Machine C, A, B modularity)
%
%   OUTPUTS:
%     overall_status - Struct with pass/fail counts, suite breakdown, execution time,
%                      and verification of all acceptance criteria.
%     Writes:
%       - structural/option_1b/tests/test_summary.json
%       - structural/option_1b/tests/TEST_REPORT.md
%
%   USAGE:
%     matlab -batch "run_option_1b_e2e_suite;"
%
%   AUTHOR: test_writer_e2e (Project MT-189 / IIT Kharagpur)
%   DATE:   November 2026

    t_suite_start = tic;
    clc;
    fprintf('========================================================================\n');
    fprintf('  PROJECT MT-189: OPTION 1B COMPONENT MODE SYNTHESIS (CRAIG-BAMPTON)    \n');
    fprintf('  MASTER AUTONOMOUS END-TO-END VERIFICATION TEST HARNESS                \n');
    fprintf('========================================================================\n\n');

    test_dir = fileparts(mfilename('fullpath'));
    opt1b_dir = fileparts(test_dir);
    addpath(test_dir);
    if exist(fullfile(opt1b_dir, 'core'), 'dir'); addpath(fullfile(opt1b_dir, 'core')); end
    if exist(fullfile(opt1b_dir, 'mesh'), 'dir'); addpath(fullfile(opt1b_dir, 'mesh')); end
    if exist(fullfile(opt1b_dir, 'craig_bampton'), 'dir'); addpath(fullfile(opt1b_dir, 'craig_bampton')); end
    if exist(fullfile(opt1b_dir, 'simulation'), 'dir'); addpath(fullfile(opt1b_dir, 'simulation')); end
    if exist(fullfile(opt1b_dir, 'machine_c_4100xpc'), 'dir'); addpath(fullfile(opt1b_dir, 'machine_c_4100xpc')); end
    if exist(fullfile(opt1b_dir, 'machine_a_2100bl'), 'dir');  addpath(fullfile(opt1b_dir, 'machine_a_2100bl'));  end
    if exist(fullfile(opt1b_dir, 'machine_b_wk20'), 'dir');    addpath(fullfile(opt1b_dir, 'machine_b_wk20'));    end

    suites = {
        'test_option_1b_fea_100elem', ...
        'test_option_1b_cb_reduction', ...
        'test_option_1b_static_parity', ...
        'test_option_1b_stress_recovery', ...
        'test_option_1b_multi_machine' ...
    };

    suite_results = cell(length(suites), 1);
    total_tests_all = 0;
    passed_tests_all = 0;
    all_passed_flag = true;

    for i = 1:length(suites)
        suite_name = suites{i};
        fprintf('>>> EXECUTING SUITE %d/%d: %s <<<\n', i, length(suites), suite_name);
        try
            suite_func = str2func(suite_name);
            res = suite_func();
            suite_results{i} = res;
            total_tests_all = total_tests_all + res.total_tests;
            passed_tests_all = passed_tests_all + res.passed_tests;
            if ~res.all_passed
                all_passed_flag = false;
            end
        catch ME
            res.suite_name = suite_name;
            res.total_tests = 1;
            res.passed_tests = 0;
            res.failures = {sprintf('SUITE RUNTIME ERROR: %s', ME.message)};
            res.all_passed = false;
            suite_results{i} = res;
            total_tests_all = total_tests_all + 1;
            all_passed_flag = false;
            fprintf('  [CRITICAL ERROR] Suite execution aborted: %s\n\n', ME.message);
        end
    end

    elapsed_s = toc(t_suite_start);

    %% Acceptance Criteria Formal Cross-Check
    ac1_ortho_decouple = false;
    ac2_static_parity  = false;
    ac3_realtime_shock = false;
    ac4_multimachine   = false;

    if suite_results{2}.all_passed; ac1_ortho_decouple = true; end
    if suite_results{3}.all_passed; ac2_static_parity  = true; end
    if suite_results{4}.all_passed; ac3_realtime_shock = true; end
    if suite_results{5}.all_passed; ac4_multimachine   = true; end

    %% Console Final Report
    fprintf('\n========================================================================\n');
    fprintf('  MASTER E2E VERIFICATION SUITE SUMMARY                                  \n');
    fprintf('========================================================================\n');
    fprintf('  Total Test Suites:       %d\n', length(suites));
    fprintf('  Total Tests Executed:    %d\n', total_tests_all);
    fprintf('  Total Tests Passed:      %d\n', passed_tests_all);
    fprintf('  Total Tests Failed:      %d\n', total_tests_all - passed_tests_all);
    fprintf('  Total Suite Time:        %.2f seconds\n\n', elapsed_s);

    fprintf('--- SUITE-BY-SUITE BREAKDOWN ---\n');
    for i = 1:length(suites)
        res = suite_results{i};
        status_str = 'PASS';
        if ~res.all_passed; status_str = 'FAIL'; end
        fprintf('  [%s] %-32s (%2d / %2d passed)\n', status_str, res.suite_name, res.passed_tests, res.total_tests);
    end

    fprintf('\n--- ACCEPTANCE CRITERIA STATUS (ORIGINAL_REQUEST.md & PROJECT.md) ---\n');
    fprintf('  [%s] AC1: Mass-Orthonormality (<1e-6) & Stiffness Block Decoupling (<1e-6)\n', pass_str(ac1_ortho_decouple));
    fprintf('  [%s] AC2: Static Deflection Parity (<0.1%%) & Parity with Option 1A Baselines\n', pass_str(ac2_static_parity));
    fprintf('  [%s] AC3: Real-Time Stress Recovery (<0.1 ms/step) & Transient Shock Bounce\n', pass_str(ac3_realtime_shock));
    fprintf('  [%s] AC4: Multi-Machine Parameterization & Zero-Borrowing Modularity\n', pass_str(ac4_multimachine));
    fprintf('========================================================================\n');

    if all_passed_flag
        fprintf('  OVERALL VERDICT: ALL %d VERIFICATION TESTS PASSED (100%% SUCCESS)\n', total_tests_all);
    else
        fprintf('  OVERALL VERDICT: VERIFICATION SUITE FAILED (%d failures)\n', total_tests_all - passed_tests_all);
    end
    fprintf('========================================================================\n\n');

    %% Generate Machine-Readable JSON Report
    json_path = fullfile(test_dir, 'test_summary.json');
    fid = fopen(json_path, 'w');
    if fid ~= -1
        fprintf(fid, '{\n');
        fprintf(fid, '  "project": "MT-189",\n');
        fprintf(fid, '  "subsystem": "structural_option_1b",\n');
        fprintf(fid, '  "timestamp": "%s",\n', datestr(now, 'yyyy-mm-ddTHH:MM:SSZ'));
        fprintf(fid, '  "total_suites": %d,\n', length(suites));
        fprintf(fid, '  "total_tests": %d,\n', total_tests_all);
        fprintf(fid, '  "passed_tests": %d,\n', passed_tests_all);
        fprintf(fid, '  "failed_tests": %d,\n', total_tests_all - passed_tests_all);
        fprintf(fid, '  "all_passed": %s,\n', bool_str(all_passed_flag));
        fprintf(fid, '  "elapsed_seconds": %.3f,\n', elapsed_s);
        fprintf(fid, '  "acceptance_criteria": {\n');
        fprintf(fid, '    "ac1_modal_orthogonality": %s,\n', bool_str(ac1_ortho_decouple));
        fprintf(fid, '    "ac2_static_parity": %s,\n', bool_str(ac2_static_parity));
        fprintf(fid, '    "ac3_realtime_shock": %s,\n', bool_str(ac3_realtime_shock));
        fprintf(fid, '    "ac4_multi_machine": %s\n', bool_str(ac4_multimachine));
        fprintf(fid, '  },\n');
        fprintf(fid, '  "suites": [\n');
        for i = 1:length(suites)
            res = suite_results{i};
            fprintf(fid, '    {\n');
            fprintf(fid, '      "suite_name": "%s",\n', res.suite_name);
            fprintf(fid, '      "total_tests": %d,\n', res.total_tests);
            fprintf(fid, '      "passed_tests": %d,\n', res.passed_tests);
            fprintf(fid, '      "all_passed": %s\n', bool_str(res.all_passed));
            if i < length(suites)
                fprintf(fid, '    },\n');
            else
                fprintf(fid, '    }\n');
            end
        end
        fprintf(fid, '  ]\n');
        fprintf(fid, '}\n');
        fclose(fid);
        fprintf('Generated machine-readable report: %s\n', json_path);
    end

    %% Generate Human-Readable Markdown Report
    md_path = fullfile(test_dir, 'TEST_REPORT.md');
    fid_md = fopen(md_path, 'w');
    if fid_md ~= -1
        fprintf(fid_md, '# Option 1B Component Mode Synthesis: Master Test Report\n\n');
        fprintf(fid_md, '**Date**: %s  \n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
        fprintf(fid_md, '**Project**: MT-189 (IIT Kharagpur / CMPDI Coal India Ltd)  \n');
        fprintf(fid_md, '**Target Substructure**: Electric Mining Shovel Boom (Option 1B CMS)  \n');
        fprintf(fid_md, '**Overall Verdict**: **%s** (%d / %d tests passed)  \n\n', ...
            iif(all_passed_flag, 'PASSED', 'FAILED'), passed_tests_all, total_tests_all);
        fprintf(fid_md, '## Test Suite Summary\n\n');
        fprintf(fid_md, '| Suite Name | Description | Tests | Passed | Status |\n');
        fprintf(fid_md, '|---|---|:---:|:---:|:---:|\n');
        fprintf(fid_md, '| `test_option_1b_fea_100elem` | 100-elem 3D Timoshenko FEA, locking avoidance, rigid modes | %d | %d | %s |\n', ...
            suite_results{1}.total_tests, suite_results{1}.passed_tests, pass_badge(suite_results{1}.all_passed));
        fprintf(fid_md, '| `test_option_1b_cb_reduction` | Craig-Bampton CMS, mass-orthonormality, stiffness decoupling | %d | %d | %s |\n', ...
            suite_results{2}.total_tests, suite_results{2}.passed_tests, pass_badge(suite_results{2}.all_passed));
        fprintf(fid_md, '| `test_option_1b_static_parity` | Static deflection parity (<0.1%%) vs full FEA & Option 1A baselines | %d | %d | %s |\n', ...
            suite_results{3}.total_tests, suite_results{3}.passed_tests, pass_badge(suite_results{3}.all_passed));
        fprintf(fid_md, '| `test_option_1b_stress_recovery` | Modal stress matrix S_CB (600x%d), <0.1 ms timing, transient shocks | %d | %d | %s |\n', ...
            suite_results{4}.n_red, suite_results{4}.total_tests, suite_results{4}.passed_tests, pass_badge(suite_results{4}.all_passed));
        fprintf(fid_md, '| `test_option_1b_multi_machine` | Parameterization & modularity across Machines C, A, B | %d | %d | %s |\n\n', ...
            suite_results{5}.total_tests, suite_results{5}.passed_tests, pass_badge(suite_results{5}.all_passed));
        fprintf(fid_md, '## Acceptance Criteria Verification Matrix\n\n');
        fprintf(fid_md, '| Acceptance Criterion | Threshold / Spec | Result | Status |\n');
        fprintf(fid_md, '|---|---|---|:---:|\n');
        fprintf(fid_md, '| AC1. Mass-Orthonormality | $\\Vert\\Phi_n^T M_{ii} \\Phi_n - I\\Vert < 10^{-6}$ | Measured: %.2e | %s |\n', ...
            suite_results{2}.ortho_error, pass_badge(ac1_ortho_decouple));
        fprintf(fid_md, '| AC1. Stiffness Decoupling | $\\Vert K_{red, bn}\\Vert < 10^{-6}$ (rel norm) | Measured: %.2e | %s |\n', ...
            suite_results{2}.decouple_norm, pass_badge(ac1_ortho_decouple));
        fprintf(fid_md, '| AC1. Coupled Eigenvalue Retention | Rel error < 0.1%% vs full 100-elem FEA (Modes 1-6, k=%d) | Measured max: %.4f%% | %s |\n', ...
            suite_results{2}.k_modes, suite_results{2}.max_coupled_eig_err_pct, pass_badge(ac1_ortho_decouple));
        fprintf(fid_md, '| AC2. Static Parity (100-elem) | Guyan static deflection matches full FEA < 0.1%% | Measured max rel err: %.2e | %s |\n', ...
            suite_results{3}.max_rel_err_static, pass_badge(ac2_static_parity));
        fprintf(fid_md, '| AC2. Parity with Option 1A | Rigid-link sag vs Option 1A (-6.85 / -11.52 / -16.46 mm) | Measured: DW %.2f mm, ST-01 %.2f mm, ST-02 %.2f mm (Elastic: %.2f / %.2f / %.2f mm) | %s |\n', ...
            suite_results{3}.sag_dw_rigid_mm, suite_results{3}.sag_st01_rigid_mm, suite_results{3}.sag_st02_rigid_mm, ...
            suite_results{3}.sag_dw_elastic_mm, suite_results{3}.sag_st01_elastic_mm, suite_results{3}.sag_st02_elastic_mm, ...
            pass_badge(ac2_static_parity));
        fprintf(fid_md, '| AC3. Modal Stress Recovery | Matrix $S_{CB} \\in \\mathbb{R}^{600 \\times %d}$ for all 100 elements | Confirmed (600x%d) | %s |\n', ...
            suite_results{4}.n_red, suite_results{4}.n_red, pass_badge(ac3_realtime_shock));
        fprintf(fid_md, '| AC3. Online Real-Time Speed | State recovery execution < 0.10 ms/step | Measured: %.4f ms/step | %s |\n', ...
            suite_results{4}.recovery_time_ms, pass_badge(ac3_realtime_shock));
        fprintf(fid_md, '| AC3. Transient Shock Simulation | Dipper trip (1.023 MN payload -> 1.432 MN dynamic shock) & stall release (2.60 MN snap-back) | Trip bounce %.2f mm, Stall bounce %.2f mm | %s |\n', ...
            suite_results{4}.trip_bounce_mm, suite_results{4}.stall_bounce_mm, pass_badge(ac3_realtime_shock));
        fprintf(fid_md, '| AC4. Multi-Machine Modularity | Machine C (4100XPC), Machine A (2100BL), Machine B (WK-20, 20.500 m) | Verified | %s |\n', ...
            pass_badge(ac4_multimachine));
        fclose(fid_md);
        fprintf('Generated human-readable report: %s\n', md_path);
    end

    overall_status.all_passed = all_passed_flag;
    overall_status.total_tests = total_tests_all;
    overall_status.passed_tests = passed_tests_all;
    overall_status.elapsed_seconds = elapsed_s;
    overall_status.suite_results = suite_results;

    if ~all_passed_flag
        error('Option 1B verification suite failed with %d failures!', total_tests_all - passed_tests_all);
    end
end

function s = pass_str(val)
    if val; s = 'PASS'; else; s = 'FAIL'; end
end

function s = pass_badge(val)
    if val; s = '**PASS**'; else; s = '**FAIL**'; end
end

function s = bool_str(val)
    if val; s = 'true'; else; s = 'false'; end
end

function s = iif(cond, a, b)
    if cond; s = a; else; s = b; end
end
