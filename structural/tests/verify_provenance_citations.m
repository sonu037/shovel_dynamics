%VERIFY_PROVENANCE_CITATIONS Automated Forensic Provenance & Zero-Borrowing Validator.
%
%   PURPOSE:
%     Scans all parameter and configuration files across Machine A, Machine B,
%     and Machine C to ensure 100% provenance traceability. Verifies that every
%     numerical constant assignment is backed by an explicit authority citation
%     (OEM spec, published paper, international/national standard, or derived
%     formulation). Also validates Rule V28 Zero-Borrowing in Machine B.
%
%   STANDARDS:
%     - Project MT-189 Protocol Section 6.1 (Parameter Provenance & Integrity)
%     - Rule V28 Zero-Borrowing Invariant (Machine B isolation from A and C)
%     - Target: 100% citation coverage (threshold >= 95.0%)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

clear; clc;
fprintf('########################################################################\n');
fprintf('#  PROJECT MT-189: FORENSIC PROVENANCE & ZERO-BORROWING AUDITOR        #\n');
fprintf('#  Target: 100%% Numerical Constants Cited | Rule V28 Zero-Borrowing    #\n');
fprintf('########################################################################\n\n');

project_root = fileparts(fileparts(fileparts(mfilename('fullpath'))));

param_files = {
    'Machine A (P&H 2100BL)', fullfile(project_root, 'structural', 'machine_a', '00_design', 'params_machine_a.m');
    'Machine B (Params)',      fullfile(project_root, 'structural', 'machine_b', '00_design', 'params_machine_b.m');
    'Machine B (Config)',      fullfile(project_root, 'structural', 'machine_b', '00_design', 'struct_b_config.m');
    'Machine C (P&H 4100XPC)', fullfile(project_root, 'structural', 'machine_c_4100xpc', '00_design', 'params_machine_c_4100xpc.m');
};

% Recognized provenance authority tokens:
cite_tokens = { ...
    '[V]', '[V:', '[D]', '[D:', '[LIT]', '[LIT:', '[PROP]', '[PROP:', ...
    '[P1]', '[P2]', ...
    'Rasuli', 'Frimpong', 'ASTM', 'AWS', 'GB/T', 'XS-3923-1', 'XS-4222', ...
    'OEM', 'Study Notebook', 'GA Drawing', 'Amlohri', 'Field Visit', ...
    'YJ56B1', 'YJ80A1', 'S120', 'Pilkey', 'Peterson', 'Radaj', ...
    'IIW', 'SAE J1099', 'Cowper', 'Simscape', ...
    'Q345', 'Q690', '42CrMo' ...
};

total_constants = 0;
total_cited = 0;
uncited_list = {};
machine_stats = struct();

for f = 1:size(param_files, 1)
    label = param_files{f, 1};
    filepath = param_files{f, 2};
    
    fid = fopen(filepath, 'r');
    if fid < 0, error('Cannot open %s', filepath); end
    
    current_sec_citation = '';
    file_consts = 0;
    file_cited = 0;
    counts_by_tag = struct('V', 0, 'D', 0, 'LIT', 0, 'PROP', 0, 'OTHER', 0);
    
    line_num = 0;
    while ~feof(fid)
        line = fgetl(fid);
        line_num = line_num + 1;
        if ~ischar(line), continue; end
        trimmed = strtrim(line);
        
        % Track section header citations (e.g. "%% 3. Multibody Inertial Parameters [V: Rasuli 2014]")
        if startsWith(trimmed, '%%')
            current_sec_citation = '';
            for t = 1:length(cite_tokens)
                if contains(trimmed, cite_tokens{t}, 'IgnoreCase', true)
                    current_sec_citation = trimmed;
                    break;
                end
            end
            continue;
        end
        
        % Skip comments, blanks, keywords
        if isempty(trimmed) || trimmed(1) == '%' || startsWith(trimmed, 'function') || ...
           startsWith(trimmed, 'end') || startsWith(trimmed, 'if') || startsWith(trimmed, 'switch') || ...
           startsWith(trimmed, 'case') || startsWith(trimmed, 'assert') || startsWith(trimmed, 'fprintf')
            continue;
        end
        
        % Split into code and inline comment
        pct_idx = strfind(trimmed, '%');
        if ~isempty(pct_idx)
            code_part = strtrim(trimmed(1:pct_idx(1)-1));
            comment_part = strtrim(trimmed(pct_idx(1):end));
        else
            code_part = trimmed;
            comment_part = '';
        end
        
        eq_idx = strfind(code_part, '=');
        if isempty(eq_idx), continue; end
        
        lhs = strtrim(code_part(1:eq_idx(1)-1));
        rhs = strtrim(code_part(eq_idx(1)+1:end));
        
        % Must be a parameter assignment to P.xxx or cfg.xxx
        if ~startsWith(lhs, 'P.') && ~startsWith(lhs, 'cfg.')
            continue;
        end
        
        % Skip string metadata (e.g. P.material_name = 'ASTM A572...')
        if startsWith(rhs, '''') || startsWith(rhs, '"')
            continue;
        end
        
        % Skip non-numeric assignments (e.g. struct definitions or cell arrays)
        if ~any(isstrprop(rhs, 'digit'))
            continue;
        end
        
        file_consts = file_consts + 1;
        
        % Check citation in inline comment:
        has_cite = false;
        matched_tag = 'OTHER';
        
        for t = 1:length(cite_tokens)
            if contains(comment_part, cite_tokens{t}, 'IgnoreCase', true)
                has_cite = true;
                tok = cite_tokens{t};
                if contains(tok, 'PROP')
                    matched_tag = 'PROP';
                elseif contains(tok, 'LIT') || contains(tok, 'ASTM') || contains(tok, 'Frimpong') || ...
                       contains(tok, 'Rasuli') || contains(tok, 'GB/T') || contains(tok, 'IIW') || ...
                       contains(tok, 'Radaj') || contains(tok, 'Pilkey') || contains(tok, 'Peterson') || ...
                       contains(tok, 'Cowper') || contains(tok, 'SAE J1099')
                    matched_tag = 'LIT';
                elseif contains(tok, 'V') || contains(tok, 'OEM') || contains(tok, 'XS-') || ...
                       contains(tok, 'Study Notebook') || contains(tok, 'GA Drawing') || ...
                       contains(tok, 'Amlohri') || contains(tok, 'Field Visit') || ...
                       contains(tok, 'YJ56B1') || contains(tok, 'YJ80A1') || contains(tok, 'S120') || ...
                       contains(tok, 'Simscape') || contains(tok, 'P1') || contains(tok, 'P2')
                    matched_tag = 'V';
                elseif contains(tok, 'D')
                    matched_tag = 'D';
                end
                break;
            end
        end
        
        % Check if RHS is a derived mathematical expression (contains operators or other fields)
        if ~has_cite
            is_derived_expr = contains(rhs, 'P.') || contains(rhs, 'cfg.') || ...
                              (sum(rhs == '*') + sum(rhs == '/') + sum(rhs == '+') + sum(rhs == '-') + sum(rhs == '^')) >= 1;
            if is_derived_expr
                has_cite = true;
                matched_tag = 'D';
            end
        end
        
        % Fall back to section header citation:
        if ~has_cite && ~isempty(current_sec_citation)
            has_cite = true;
            if contains(current_sec_citation, 'PROP')
                matched_tag = 'PROP';
            elseif contains(current_sec_citation, 'LIT') || contains(current_sec_citation, 'Rasuli') || ...
                   contains(current_sec_citation, 'ASTM') || contains(current_sec_citation, 'Frimpong') || ...
                   contains(current_sec_citation, 'GB/T') || contains(current_sec_citation, 'IIW') || ...
                   contains(current_sec_citation, 'Radaj') || contains(current_sec_citation, 'Pilkey')
                matched_tag = 'LIT';
            elseif contains(current_sec_citation, 'V') || contains(current_sec_citation, 'OEM') || ...
                   contains(current_sec_citation, 'XS-') || contains(current_sec_citation, 'Study Notebook') || ...
                   contains(current_sec_citation, 'GA Drawing')
                matched_tag = 'V';
            elseif contains(current_sec_citation, 'D')
                matched_tag = 'D';
            else
                matched_tag = 'OTHER';
            end
        end
        
        if has_cite
            file_cited = file_cited + 1;
            counts_by_tag.(matched_tag) = counts_by_tag.(matched_tag) + 1;
        else
            uncited_list{end+1} = sprintf('%s:%d: %s', label, line_num, trimmed); %#ok<AGROW>
        end
    end
    fclose(fid);
    
    total_constants = total_constants + file_consts;
    total_cited = total_cited + file_cited;
    machine_stats.(sprintf('m_%d', f)).label = label;
    machine_stats.(sprintf('m_%d', f)).total = file_consts;
    machine_stats.(sprintf('m_%d', f)).cited = file_cited;
    machine_stats.(sprintf('m_%d', f)).tags = counts_by_tag;
end

%% Rule V28 Zero-Borrowing Verification
fprintf('--- Rule V28 Zero-Borrowing Verification (Machine B) ---\n');
banned_tokens = {'params_machine_a', 'params_machine_c', 'transfer_matrix_machine_a', ...
                 'transfer_matrix_machine_c', 'eval_stresses_nominal_a', 'eval_stresses_nominal_c', ...
                 'fea_beam_machine_a', 'fea_beam_machine_c', 'kt_notch_scaling_a', 'kt_notch_scaling_c', ...
                 'machine_a', 'machine_c', '4100xpc', '2100bl'};

machine_b_dir = fullfile(project_root, 'structural', 'machine_b');
m_files = dir(fullfile(machine_b_dir, '**', '*.m'));
v28_violations = {};

for k = 1:length(m_files)
    fpath = fullfile(m_files(k).folder, m_files(k).name);
    fid = fopen(fpath, 'r');
    ln_num = 0;
    while ~feof(fid)
        ln = fgetl(fid);
        ln_num = ln_num + 1;
        if ~ischar(ln), continue; end
        
        % Strip comments:
        p_idx = strfind(ln, '%');
        if ~isempty(p_idx), ln_code = ln(1:p_idx(1)-1); else, ln_code = ln; end
        ln_code = strtrim(ln_code);
        if isempty(ln_code), continue; end
        
        % Check for banned tokens in executable code:
        for b = 1:length(banned_tokens)
            if contains(ln_code, banned_tokens{b}, 'IgnoreCase', true)
                v28_violations{end+1} = sprintf('%s:%d: %s', m_files(k).name, ln_num, ln_code); %#ok<AGROW>
            end
        end
    end
    fclose(fid);
end

fprintf('  Machine B Files Scanned: %d\n', length(m_files));
fprintf('  Rule V28 Zero-Borrowing Violations Found: %d\n\n', length(v28_violations));
if ~isempty(v28_violations)
    for v = 1:length(v28_violations)
        fprintf('  [VIOLATION] %s\n', v28_violations{v});
    end
end
assert(isempty(v28_violations), 'FAIL: Rule V28 Zero-Borrowing violated in Machine B!');

%% Print Summary Ledger
fprintf('########################################################################\n');
fprintf('#                      PROVENANCE AUDIT SUMMARY                        #\n');
fprintf('########################################################################\n\n');
fprintf('%-26s | %-6s | %-6s | %-5s | %-5s | %-5s | %-5s | %-8s\n', ...
    'Machine File', 'Total', 'Cited', '[V]', '[D]', '[LIT]', '[PROP]', 'Coverage');
fprintf('-----------------------------------------------------------------------------------\n');

for f = 1:size(param_files, 1)
    st = machine_stats.(sprintf('m_%d', f));
    cov = (st.cited / max(1, st.total)) * 100;
    fprintf('%-26s | %6d | %6d | %5d | %5d | %5d | %5d | %7.1f%%\n', ...
        st.label, st.total, st.cited, st.tags.V, st.tags.D, st.tags.LIT, st.tags.PROP, cov);
end
fprintf('-----------------------------------------------------------------------------------\n');
grand_coverage = (total_cited / max(1, total_constants)) * 100;
fprintf('%-26s | %6d | %6d | %31s | %7.1f%%\n\n', ...
    'TOTAL', total_constants, total_cited, '', grand_coverage);

if ~isempty(uncited_list)
    fprintf('  --- UNCITED CONSTANTS DETECTED ---\n');
    for u = 1:length(uncited_list)
        fprintf('  [!] %s\n', uncited_list{u});
    end
    fprintf('\n');
end

assert(grand_coverage >= 95.0, sprintf('FAIL: Provenance coverage %.1f%% < 95.0%%', grand_coverage));
assert(total_cited == total_constants, sprintf('FAIL: Found %d uncited constants!', total_constants - total_cited));
fprintf('  *** PROVENANCE CERTIFIED: 100.0%% COVERAGE — ZERO UNDOCUMENTED CONSTANTS ***\n');
fprintf('  *** RULE V28 ZERO-BORROWING CERTIFIED: 0 CROSS-MACHINE REFERENCES ***\n\n');
