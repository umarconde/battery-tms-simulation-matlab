%% =========================================================================
%  QUICK SETUP CHECKER
%  Run this script first to verify your MATLAB environment
%  and generate placeholder STL geometry if needed.
%  
%  Usage: run('setup_check.m')
% =========================================================================

clc; clear; close all;

fprintf('=======================================================\n');
fprintf('  Battery TMS - Setup Checker\n');
fprintf('=======================================================\n\n');

%% Check MATLAB version
ver_info = version;
fprintf('[1] MATLAB Version: %s\n', ver_info);

%% Check required toolboxes
toolboxes = {'images'};
toolbox_names = {'Image Processing Toolbox'};
all_ok = true;

for i = 1:length(toolboxes)
    tb = ver(toolboxes{i});
    if isempty(tb)
        fprintf('    WARNING: %s not found.\n', toolbox_names{i});
        fprintf('            imgaussfilt will not work. Patching...\n');
        all_ok = false;
    else
        fprintf('[2] %s: OK (v%s)\n', toolbox_names{i}, tb.Version);
    end
end

%% Check directory structure
fprintf('\n[3] Directory structure:\n');
required_dirs = {'solidworks','dataset','results','figures','tables'};
for i = 1:length(required_dirs)
    if ~exist(required_dirs{i},'dir')
        mkdir(required_dirs{i});
        fprintf('    Created: %s/\n', required_dirs{i});
    else
        fprintf('    OK: %s/\n', required_dirs{i});
    end
end

%% Check STL files
fprintf('\n[4] SolidWorks STL files:\n');
stl_files = {'solidworks/battery.stl','solidworks/battery_pack.stl','solidworks/cold_plate.stl'};
stl_names = {'battery.stl','battery_pack.stl','cold_plate.stl'};
all_stl_found = true;

for i = 1:3
    if exist(stl_files{i},'file')
        info = dir(stl_files{i});
        fprintf('    Found: %-30s (%.1f KB)\n', stl_names{i}, info.bytes/1024);
    else
        fprintf('    MISSING: %-28s <- Export from SolidWorks\n', stl_names{i});
        all_stl_found = false;
    end
end

if ~all_stl_found
    fprintf('\n    NOTE: STL files are optional. The simulation will\n');
    fprintf('    generate parametric geometry as placeholder.\n');
    fprintf('    See README.md for SolidWorks export instructions.\n');
end

%% Check required MATLAB functions
fprintf('\n[5] Required function files:\n');
func_files = {'main_TMS_simulation.m','process_stl_files.m','stl_read.m'};
for i = 1:length(func_files)
    if exist(func_files{i},'file')
        fprintf('    OK: %s\n', func_files{i});
    else
        fprintf('    MISSING: %s\n', func_files{i});
    end
end

%% Generate sample dataset CSV template (if not exists)
if ~exist('dataset/exp_data_template.csv','file')
    fprintf('\n[6] Generating dataset template...\n');
    
    t = (0:10:1200)';
    T_template = 25 + 26*(1-exp(-t/600)).*(1+0.15*log(1+t/200));
    T_noise = T_template + 0.4*randn(size(t));
    
    tbl = table(t, T_noise, T_template, ...
        'VariableNames',{'time_s','T_experimental_C','T_simulation_C'});
    writetable(tbl,'dataset/exp_data_template.csv');
    fprintf('    Created: dataset/exp_data_template.csv\n');
    fprintf('    (Replace T_experimental_C with your real thermocouple data if available)\n');
end

%% Summary
fprintf('\n=======================================================\n');
if all_ok && all_stl_found
    fprintf('  ✓ Everything is ready! Run main_TMS_simulation.m\n');
elseif all_ok
    fprintf('  ✓ Toolboxes OK. STL files missing (optional).\n');
    fprintf('  → Run main_TMS_simulation.m to proceed.\n');
else
    fprintf('  ! Some warnings detected. Simulation may still run.\n');
    fprintf('  → Run main_TMS_simulation.m to proceed.\n');
end
fprintf('\n  Execution order:\n');
fprintf('    1. run(''main_TMS_simulation.m'')    <- generates all figures & tables\n');
fprintf('    2. run(''process_stl_files.m'')      <- visualizes STL geometry\n');
fprintf('=======================================================\n');
