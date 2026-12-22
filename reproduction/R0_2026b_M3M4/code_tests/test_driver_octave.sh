#!/usr/bin/env bash
# Tests run_R0_M3M4.m in GNU Octave on a throw-away repository with stub scripts.
# It does NOT run any project experiment: the three functions are replaced by stubs that only
# write files with the right names. What Octave lacks (Java MD5, Simulink, exportgraphics,
# the R2026b version string) is stubbed. Usage:  bash code_tests/test_driver_octave.sh
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; export TMPDIR="$T/tmp"; mkdir -p "$TMPDIR"; R="$T/repo"; S="$T/stubs"; mkdir -p "$R" "$S"
g() { git -C "$R" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
git init -q "$R"
mkdir -p "$R"/M1/scripts "$R"/M2/model "$R"/M3/{scripts,experiments/ind1_p08b,06_RESULTS_MAT,model} "$R"/M4/{scripts,experiments/ind1_p08b_noise}
echo x > "$R/M1/scripts/shovel_params.m"; echo model > "$R/M2/model/M2_TorqueDriven.slx"
echo spec > "$R/M3/experiments/ind1_p08b/SPEC.md"; echo spec > "$R/M4/experiments/ind1_p08b_noise/SPEC.md"
for f in M3/experiments/M3_discrete_30Hz_verification.mat M3/06_RESULTS_MAT/M3_discrete_30Hz_verification.mat M3/model/M3_DiscreteObserver_30Hz.slx; do echo archived > "$R/$f"; done
root='root = fileparts(fileparts(fileparts(mfilename("fullpath"))));'
cat > "$R/M3/scripts/build_M3_DiscreteObserver_30Hz.m" <<M
function R = build_M3_DiscreteObserver_30Hz()
$root R = 1;
F = {"M3/experiments/M3_discrete_30Hz_verification.mat","M3/06_RESULTS_MAT/M3_discrete_30Hz_verification.mat","M3/model/M3_DiscreteObserver_30Hz.slx"};
for i = 1:3, f = fopen(fullfile(root, F{i}), "w"); fprintf(f, "new"); fclose(f); end
disp("suite stub");
end
M
stub() { cat > "$R/$1/scripts/$2.m" <<M
function R = $2()
$root R = 1; s = datestr(now, "yyyymmdd_HHMMSS"); d = fullfile(root, "$3");
[~, st] = system(sprintf('git -C "%s" status --porcelain', root));
if ~isempty(strtrim(st)), error("IND1:dirty", "dirty: %s", st); end
$5
diary(fullfile(d, ["$4_log_" s ".txt"])); disp("stub inside own log"); diary off
for x = {".mat", ".png"}, f = fopen(fullfile(d, ["$4_" s x{1}]), "w"); fprintf(f, "new"); fclose(f); end
end
M
}
stub M3 run_MS03_IND1_on_P08B M3/experiments/ind1_p08b MS03_IND1 ""
stub M4 run_MS04_IND1_noise_on_P08B M4/experiments/ind1_p08b_noise MS04_IND1 "${FAILSTUB:-}"
echo 'function O = m3_observer_30Hz(), O = 1; end' > "$R/M3/scripts/m3_observer_30Hz.m"
g add -A; g commit -m c1; C1=$(git -C "$R" rev-parse HEAD)
D="$R/reproduction/R0_2026b_M3M4"; mkdir -p "$D"
python3 -I - "$HERE/experiments.json" "$D/experiments.json" "$R" "$C1" <<'P'
import sys, json, hashlib, pathlib
src, dst, repo, c = sys.argv[1:]
J = json.load(open(src))
for e in J["experiments"]:
    e["run_commit"] = e["results_commit"] = c
    e["inputs"] = [i for i in e["inputs"] if pathlib.Path(repo, i["path"]).exists() and not i["path"].endswith(".mat")]
    for i in e["inputs"]:
        i["md5"] = hashlib.md5(pathlib.Path(repo, i["path"]).read_bytes()).hexdigest()
json.dump(J, open(dst, "w"))
P
printf '# stub\n**LOCKED**\n' > "$D/SPEC.md"
python3 -I - "$HERE/run_R0_M3M4.m" "$D/run_R0_M3M4.m" <<'P'
import sys, re
s = open(sys.argv[1]).read()
a = s.index("md = java.security"); b = s.index("end\n", a)
s = s[:a] + "h = hash('md5', char(b(:)'));\n" + s[b:]                    # Octave: no Java
s = re.sub(r"g0\.(release|products|licence|java|noShadow)( *)= .*?;", r"g0.\1\2= true;", s)
s = s.replace("rehash path;", "rehash;").replace("close all force;", "close all;")
open(sys.argv[2], "w").write(s)
P
for n in bdIsLoaded load_system close_system save_system add_block; do echo "function r = $n(varargin), r = false; end" > "$S/$n.m"; done
echo 'function r = set_param(varargin), r = 0; end' > "$S/set_param.m"
echo 'function r = get_param(varargin), r = struct("assignin", @(a, b) []); end' > "$S/get_param.m"
printf 'function exportgraphics(f, n, varargin), x = zeros(700, 1200); fid = fopen(n, "w"); fwrite(fid, x); fclose(fid); end\n' > "$S/exportgraphics.m"
echo 'function m = imfinfo(f), m = struct("Width", 1875, "Height", 1094); end' > "$S/imfinfo.m"
for n in figure subplot plot hold xline grid title legend semilogy set sgtitle; do echo "function r = $n(varargin), r = 1; end" > "$S/$n.m"; done
echo 'function r = gca(), r = 1; end' > "$S/gca.m"
echo 'function close(varargin), end' > "$S/close.m"
g add -A; g commit -m c2
if [ -n "${BADMD5:-}" ]; then sed -i 's/"md5": "[0-9a-f]\{4\}/"md5": "0000/' "$D/experiments.json"; g commit -am bad; fi
cd "$D" && octave-cli --no-gui --quiet --eval "addpath('$S'); try, run_R0_M3M4('$1'${2:+, '$2'}); catch e, disp(['ERROR ' e.identifier ' ' e.message]); end" 2>&1 | grep -v "^warning\|^    run_R0_M3M4"
echo "--- files under out/ or the smoke folder"
if [ "$1" = run ]; then O="$D/out"; else O=$(ls -dt "$TMPDIR"/R0_M3M4_smoke_* | head -1); fi
(cd "$O" && find . -type f | sort; echo "--- MANIFEST.csv"; cat MANIFEST.csv)
echo "--- clone clean apart from out/: $(git -C "$R" status --porcelain --untracked-files=all | grep -v '/out/' | wc -l) change(s); worktrees left: $(git -C "$R" worktree list | tail -n +2 | wc -l)"
