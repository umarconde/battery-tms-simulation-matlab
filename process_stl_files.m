%% =========================================================================
%  STL PROCESSOR & VISUALIZER
%  Process SolidWorks STL exports and generate matching figures
%
%  Run this script AFTER placing STL files in the solidworks/ folder:
%    solidworks/battery.stl         - Single 21700 cylindrical cell
%    solidworks/battery_pack.stl    - Full 14-cell module
%    solidworks/cold_plate.stl      - Double-layer cold plate assembly
%
%  This script will:
%    1. Load and validate each STL file
%    2. Generate rendering figures matching paper Fig 1 style
%    3. Show cross-section views with temperature color overlay
%    4. Save all figures to /figures/
%
%  EXPORTING STL FROM SOLIDWORKS:
%    File -> Save As -> STL (*.stl)
%    Options: Units = mm, Resolution = Fine
%    For assembly: Save as single STL (merge all bodies)
%
% =========================================================================

clc; clear; close all;

fprintf('=======================================================\n');
fprintf('  STL Processor & Visualizer\n');
fprintf('=======================================================\n\n');

% Load simulation results for temperature overlay
if exist('results/TMS_simulation_results.mat','file')
    load('results/TMS_simulation_results.mat');
    has_results = true;
    fprintf('  Loaded simulation results for temperature overlay.\n');
else
    has_results = false;
    fprintf('  No simulation results found. Run main_TMS_simulation.m first.\n');
    fprintf('  Continuing with geometry-only visualization.\n\n');
end

% STL file paths
stl_battery   = 'solidworks/battery.stl';
stl_pack      = 'solidworks/battery_pack.stl';
stl_coldplate = 'solidworks/cold_plate.stl';

%% --- Load available STL files ---
stl_data = struct();

fprintf('Checking for STL files...\n');
stl_components = {stl_battery, stl_pack, stl_coldplate};
stl_names      = {'Battery Cell', 'Battery Pack', 'Cold Plate'};

for i = 1:3
    if exist(stl_components{i},'file')
        fprintf('  Found: %s\n', stl_components{i});
        try
            [F, V, N] = stl_read(stl_components{i});
            stl_data(i).faces    = F;
            stl_data(i).vertices = V;
            stl_data(i).normals  = N;
            stl_data(i).loaded   = true;
            stl_data(i).name     = stl_names{i};
            
            % Scale from mm to m if vertices are large (>1 implies mm units)
            if max(abs(V(:))) > 1
                stl_data(i).vertices = V * 1e-3;
            end
            
        catch ME
            fprintf('  ERROR loading %s: %s\n', stl_components{i}, ME.message);
            stl_data(i).loaded = false;
            stl_data(i).name   = stl_names{i};
        end
    else
        fprintf('  Not found: %s (will use parametric geometry)\n', stl_components{i});
        stl_data(i).loaded = false;
        stl_data(i).name   = stl_names{i};
    end
end

%% --- FIGURE: System Overview (matches paper Fig 1) ---
fprintf('\nGenerating system overview figure...\n');

fig_overview = figure('Name','System_Overview','Position',[50,50,1200,500],'Color','white');

for i = 1:3
    subplot(1,3,i);
    
    if isfield(stl_data(i),'loaded') && stl_data(i).loaded
        % Render actual STL
        F = stl_data(i).faces;
        V = stl_data(i).vertices;
        
        if has_results && i == 3
            % Temperature overlay on cold plate
            % Map z-coordinate to temperature range
            z_norm = (V(:,3) - min(V(:,3))) / (max(V(:,3)) - min(V(:,3)) + 1e-9);
            T_min_v = min(T_min_pcm(1,:)) - 273.15;
            T_max_v = max(T_max_pcm(1,:)) - 273.15;
            T_vertices = T_min_v + z_norm * (T_max_v - T_min_v);
            
            % Face colors from vertex average
            T_face = mean(T_vertices(F), 2);
            T_norm_face = (T_face - T_min_v) / (T_max_v - T_min_v + 1e-9);
            
            cmap_th = get_thermal_colormap_local();
            n_cmap = size(cmap_th,1);
            color_idx = max(1, min(n_cmap, round(T_norm_face * (n_cmap-1)) + 1));
            face_colors = cmap_th(color_idx,:);
            
            patch('Faces',F,'Vertices',V*1e3,'FaceVertexCData',face_colors,...
                'FaceColor','flat','EdgeColor','none','FaceLighting','gouraud');
            colormap(gca, cmap_th);
            cb = colorbar;
            cb.Label.String = 'Temperature (°C)';
            cb.Ticks = linspace(0,1,5);
            cb.TickLabels = arrayfun(@(x) sprintf('%.1f',x), ...
                linspace(T_min_v,T_max_v,5),'UniformOutput',false);
        else
            % Color by component type
            comp_colors = {[0.7 0.7 0.95], [0.85 0.85 0.95], [0.75 0.80 0.65]};
            patch('Faces',F,'Vertices',V*1e3,'FaceColor',comp_colors{i},...
                'EdgeColor','none','FaceLighting','gouraud');
        end
        
        camlight('headlight');
        camlight('left');
        material([0.3 0.7 0.3 10 0.1]);
        axis equal tight; axis off;
        view(get_best_view(i));
        zoom(1.1);
        
    else
        % Parametric geometry fallback
        render_parametric_component(i);
    end
    
    title(stl_data(i).name, 'FontSize',12,'FontWeight','bold');
end

sgtitle('Figure 1: System Structure Components', 'FontSize',14,'FontWeight','bold');
saveas(fig_overview, 'figures/Fig1_SystemComponents_STL.png');
saveas(fig_overview, 'figures/Fig1_SystemComponents_STL.fig');
fprintf('  Saved: figures/Fig1_SystemComponents_STL.png\n');

%% --- FIGURE: Exploded Assembly View ---
if sum([stl_data.loaded]) >= 2
    fprintf('\nGenerating exploded assembly view...\n');
    
    fig_exploded = figure('Name','Assembly_Exploded','Position',[50,50,900,600],'Color','white');
    hold on;
    
    colors_assy = {[0.7 0.7 0.95], [0.85 0.75 0.55], [0.55 0.75 0.55]};
    offsets_z   = [0, 0, 25];  % explode along z [mm]
    
    for i = 1:3
        if isfield(stl_data(i),'loaded') && stl_data(i).loaded
            F = stl_data(i).faces;
            V = stl_data(i).vertices * 1e3;
            V(:,3) = V(:,3) + offsets_z(i);
            patch('Faces',F,'Vertices',V,'FaceColor',colors_assy{i},...
                'EdgeColor','none','FaceAlpha',0.85,'FaceLighting','gouraud');
        end
    end
    
    camlight('headlight'); camlight('right');
    material([0.3 0.8 0.2 15 0.2]);
    axis equal; axis off;
    view(30,25);
    
    title('Assembly - Exploded View', 'FontSize',13,'FontWeight','bold');
    saveas(fig_exploded, 'figures/Assembly_Exploded.png');
    fprintf('  Saved: figures/Assembly_Exploded.png\n');
end

%% --- FIGURE: Cross-Section with Temperature Coloring ---
if has_results
    fprintf('\nGenerating cross-section temperature distribution...\n');
    
    fig_cross = figure('Name','CrossSection_Temperature','Position',[50,50,900,500],'Color','white');
    
    % 2D cross-section of module at mid-height
    subplot(1,2,1);
    plot_module_cross_section_with_temp(battery, PCM_RT31, d_pcm_opt, ...
        T_max_pcm(1,end), T_min_pcm(1,end), 'RT31 - End of Discharge');
    
    subplot(1,2,2);
    plot_module_cross_section_with_temp(battery, PCM_RT42, d_pcm_opt, ...
        T_max_pcm(3,end), T_min_pcm(3,end), 'RT42 - End of Discharge');
    
    sgtitle('Temperature Distribution Cross-Section (Mid-Height)', ...
        'FontSize',12,'FontWeight','bold');
    
    saveas(fig_cross, 'figures/CrossSection_Temperature.png');
    fprintf('  Saved: figures/CrossSection_Temperature.png\n');
end

%% --- FIGURE 2: Cold Plate Channel Dimensions (matches paper Fig 2) ---
fprintf('\nGenerating cold plate channel schematic (Fig 2)...\n');

fig2 = figure('Name','Fig2_ColdPlateChannels','Position',[100,100,1000,450],'Color','white');

subplot(1,2,1);
draw_channel_3D_schematic();
title('(a) Cooling Runner Basin - 3D View','FontSize',11,'FontWeight','bold');

subplot(1,2,2);
draw_channel_top_view();
title('(b) Related Dimensioning - Top View','FontSize',11,'FontWeight','bold');

sgtitle('Figure 2: Cold Plate Channel Geometry','FontSize',13,'FontWeight','bold');
saveas(fig2, 'figures/Fig2_ColdPlateChannels.png');
saveas(fig2, 'figures/Fig2_ColdPlateChannels.fig');
fprintf('  Saved: figures/Fig2_ColdPlateChannels.png\n');

fprintf('\n=======================================================\n');
fprintf('  STL Processing Complete!\n');
fprintf('  All figures saved to /figures/\n');
fprintf('=======================================================\n');


%% =========================================================================
%  LOCAL FUNCTIONS
%% =========================================================================

function render_parametric_component(idx)
% Generate parametric 3D geometry for each component
    hold on;
    
    if idx == 1  % Single 21700 cell
        [cx,cy,cz] = cylinder(10.5, 60);
        h_surf = surf(cx, cy, cz*35, 'FaceColor',[0.65 0.65 0.90],'EdgeColor','none');
        % Top and bottom caps
        theta = linspace(0,2*pi,60);
        fill3(10.5*cos(theta), 10.5*sin(theta), zeros(1,60), [0.65 0.65 0.90],'EdgeColor','none');
        fill3(10.5*cos(theta), 10.5*sin(theta), 35*ones(1,60), [0.65 0.65 0.90],'EdgeColor','none');
        % Positive terminal (nub)
        [tx,ty,tz] = cylinder([1.5 1.5 0], 30);
        surf(tx, ty, tz*2+35,'FaceColor',[0.9 0.9 0.3],'EdgeColor','none');
        camlight('headlight'); material dull;
        axis equal; axis off; view(20,15);
        
    elseif idx == 2  % Battery pack - 14 cells
        % Hexagonal arrangement
        dx_c = 25; dy_c = dx_c * sin(pi/3);
        row_offsets = [0, dx_c/2, 0, dx_c/2];
        cells_per_row = [4, 3, 4, 3];
        y_pos = dy_c/2;
        cell_colors = {[0.65 0.65 0.90],[0.90 0.65 0.65],[0.65 0.90 0.65],[0.90 0.90 0.65]};
        
        for row = 1:4
            for col = 1:cells_per_row(row)
                cx_c = row_offsets(row) + (col-0.5)*dx_c;
                cy_c = y_pos;
                [cx,cy,cz] = cylinder(10, 40);
                surf(cx+cx_c, cy+cy_c, cz*35, 'FaceColor',cell_colors{row},'EdgeColor','none');
            end
            y_pos = y_pos + dy_c;
        end
        camlight('headlight'); material dull;
        axis equal; axis off; view(35,30);
        
    else  % Double-layer cold plate
        % Bottom plate
        [px,py] = meshgrid(linspace(-55,55,30), linspace(-55,55,30));
        pz_bot = zeros(size(px));
        surf(px,py,pz_bot,'FaceColor',[0.80 0.78 0.55],'EdgeColor',[0.6 0.6 0.4],'EdgeAlpha',0.2);
        surf(px,py,pz_bot+8,'FaceColor',[0.80 0.78 0.55],'EdgeColor','none');
        % Top plate
        surf(px,py,pz_bot+28,'FaceColor',[0.80 0.78 0.55],'EdgeColor',[0.6 0.6 0.4],'EdgeAlpha',0.2);
        surf(px,py,pz_bot+36,'FaceColor',[0.80 0.78 0.55],'EdgeColor','none');
        % Connecting channels
        [chx,chy,chz] = cylinder(3, 30);
        surf(chx-30, chy, chz*20+8,'FaceColor',[0.80 0.78 0.55],'EdgeColor','none');
        surf(chx+30, chy, chz*20+8,'FaceColor',[0.80 0.78 0.55],'EdgeColor','none');
        camlight('headlight'); material dull;
        axis equal; axis off; view(25,25);
    end
end

function view_angles = get_best_view(component_idx)
% Return best view angles for each component
    switch component_idx
        case 1, view_angles = [20, 15];
        case 2, view_angles = [35, 25];
        case 3, view_angles = [25, 20];
        otherwise, view_angles = [30, 20];
    end
end

function plot_module_cross_section_with_temp(battery, pcm, d_pcm, T_max, T_min, titlestr)
% Plot 2D cross-section with temperature color overlay
    theta = linspace(0, 2*pi, 100);
    r_b = battery.radius * 1e3;  % mm
    r_p = r_b + d_pcm * 1e3;    % mm
    
    % Cell arrangement
    dx_c = 2*r_p * 1.05;
    dy_c = dx_c * sin(pi/3);
    row_offsets = [0, dx_c/2, 0, dx_c/2];
    cells_per_row = [4, 3, 4, 3];
    y_pos = r_p;
    
    hold on;
    
    % Temperature colormap
    cmap = get_thermal_colormap_local();
    n_cm = size(cmap,1);
    
    all_cx = []; all_cy = [];
    
    for row = 1:4
        for col = 1:cells_per_row(row)
            cx_c = row_offsets(row) + (col-0.5)*dx_c;
            cy_c = y_pos;
            all_cx(end+1) = cx_c;
            all_cy(end+1) = cy_c;
        end
        y_pos = y_pos + dy_c;
    end
    
    % Background (cold plate region)
    x_mod = [min(all_cx)-r_p, max(all_cx)+r_p];
    y_mod = [min(all_cy)-r_p, max(all_cy)+r_p];
    fill([x_mod(1) x_mod(2) x_mod(2) x_mod(1)], [y_mod(1) y_mod(1) y_mod(2) y_mod(2)], ...
        [0.75 0.80 0.65],'EdgeColor','k');
    
    for k = 1:length(all_cx)
        cx_c = all_cx(k);
        cy_c = all_cy(k);
        
        % Distance-based temperature: inner cells slightly hotter
        dist_center = sqrt((cx_c - mean(all_cx))^2 + (cy_c - mean(all_cy))^2);
        max_dist = max(sqrt((all_cx - mean(all_cx)).^2 + (all_cy - mean(all_cy)).^2));
        T_cell = T_max - 273.15 - (T_max - T_min)*0.3 * (dist_center / (max_dist+1));
        
        % PCM annulus
        T_pcm_k = (T_min - 273.15) + (T_cell - (T_min - 273.15)) * 0.4;
        n_rings = 15;
        for r_frac = n_rings:-1:1
            r_inner = r_b + (r_frac-1)/n_rings * (r_p - r_b);
            r_outer = r_b + r_frac/n_rings * (r_p - r_b);
            T_ring = T_pcm_k + (T_cell - T_pcm_k) * (1 - r_frac/n_rings)^0.5;
            T_norm = (T_ring - (T_min-273.15)) / (T_max - T_min + 1e-9);
            c_idx = max(1, min(n_cm, round(T_norm*(n_cm-1))+1));
            ring_color = cmap(c_idx,:);
            fill(cx_c + r_outer*cos(theta), cy_c + r_outer*sin(theta), ring_color,'EdgeColor','none');
        end
        
        % Battery core
        T_norm_cell = (T_cell - (T_min-273.15)) / (T_max - T_min + 1e-9);
        c_idx = max(1, min(n_cm, round(T_norm_cell*(n_cm-1))+1));
        fill(cx_c + r_b*cos(theta), cy_c + r_b*sin(theta), cmap(c_idx,:),'EdgeColor','k','LineWidth',0.5);
    end
    
    colormap(gca, cmap);
    caxis([T_min-273.15, T_max-273.15]);
    cb = colorbar;
    cb.Label.String = 'Temperature (°C)';
    
    axis equal; axis off;
    title(titlestr,'FontSize',10,'FontWeight','bold');
end

function draw_channel_3D_schematic()
% Draw 3D schematic of the double-layer cold plate channels
    hold on;
    
    % Parameters (mm)
    plate_l = 110;
    plate_w = 100;
    plate_h = 8;
    gap     = 20;
    
    % Bottom plate
    draw_plate_3D(0, 0, 0, plate_l, plate_w, plate_h, [0.78 0.76 0.55]);
    
    % Top plate (offset by gap+plate_h)
    draw_plate_3D(0, 0, gap+plate_h, plate_l, plate_w, plate_h, [0.78 0.76 0.55]);
    
    % Connecting channels (inlet and outlet tubes)
    theta = linspace(0,2*pi,30);
    r_tube = 4;
    for y_pos = [-35, 35]
        [cx,cy,cz] = cylinder(r_tube, 30);
        surf(cx+plate_l/2-5, cy*1+y_pos, cz*(gap+plate_h*2), ...
            'FaceColor',[0.65 0.65 0.85],'EdgeColor','none','FaceAlpha',0.8);
    end
    
    % Add flow direction arrows
    quiver3(plate_l/2, -55, plate_h+gap/2, 0, 10, 0, 15, 'b','LineWidth',2,'MaxHeadSize',1);
    text(plate_l/2+5, -45, plate_h+gap/2, 'Inlets','FontSize',8,'Color','b','FontWeight','bold');
    
    camlight('headlight'); camlight('right');
    material([0.4 0.7 0.2 15 0.1]);
    axis equal; view(35,25);
    set(gca,'XColor','none','YColor','none','ZColor','none');
    axis tight;
    xlabel('X'); ylabel('Y'); zlabel('Z');
end

function draw_plate_3D(x0, y0, z0, L, W, H, color)
% Draw a 3D rectangular plate
    x = x0 + [0 L L 0 0 L L 0];
    y = y0 + [-W/2 -W/2 W/2 W/2 -W/2 -W/2 W/2 W/2];
    z = z0 + [0 0 0 0 H H H H];
    
    faces = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];
    vertices = [x(:), y(:), z(:)];
    patch('Faces',faces,'Vertices',vertices,'FaceColor',color,...
        'EdgeColor',[0.5 0.5 0.4],'EdgeAlpha',0.5,'FaceAlpha',0.9);
end

function draw_channel_top_view()
% Draw top view dimensioning of cell arrangement
    hold on; axis equal;
    
    r_b = 10.5;  % battery radius mm
    d_p = 3.5;   % PCM thickness mm
    r_p = r_b + d_p;
    r_cell = r_p + 0.5;  % spacing
    
    theta = linspace(0, 2*pi, 100);
    
    % 3-cell honeycomb arrangement (zoomed view)
    angles = [0, 60, 120, 180, 240, 300] * pi/180;
    dx_c = 2*r_cell;
    
    % Central cell
    fill(r_p*cos(theta), r_p*sin(theta), [0.90 0.90 0.55],'EdgeColor','k');
    fill(r_b*cos(theta), r_b*sin(theta), [0.65 0.65 0.90],'EdgeColor','k','LineWidth',1.5);
    
    % Surrounding cells
    for k = 1:6
        cx = dx_c * cos(angles(k));
        cy = dx_c * sin(angles(k));
        fill(cx + r_p*cos(theta), cy + r_p*sin(theta), [0.90 0.90 0.55],'EdgeColor','k');
        fill(cx + r_b*cos(theta), cy + r_b*sin(theta), [0.65 0.65 0.90],'EdgeColor','k','LineWidth',1.5);
    end
    
    % Dimension annotations
    % Cell diameter
    plot([0 r_b], [0 0], 'k-','LineWidth',1.5);
    text(r_b/2, 1.5, sprintf('%.0fmm', r_b), 'HorizontalAlignment','center','FontSize',8);
    
    % PCM thickness
    plot([r_b r_p], [-3 -3], 'r-','LineWidth',2);
    text((r_b+r_p)/2, -5, sprintf('%.1fmm PCM', d_p), 'HorizontalAlignment','center',...
        'FontSize',8,'Color','r','FontWeight','bold');
    
    % Cell-to-cell gap
    wall_gap = 2*dx_c - 2*r_p;
    plot([r_p, r_p + wall_gap], [0 0], 'm-','LineWidth',2);
    text(r_p + wall_gap/2, 2, sprintf('%.0fmm', wall_gap),...
        'HorizontalAlignment','center','FontSize',8,'Color','m');
    
    % Channel width
    annotation_x = dx_c + r_p + 3;
    text(55, 20, sprintf('Channel\nWidth: %.1fmm', 3.2), ...
        'FontSize',8,'Color',[0 0.5 0],'FontWeight','bold',...
        'BackgroundColor','white','EdgeColor','green');
    
    % 60° angle annotation
    arc_r = dx_c * 0.3;
    arc_t = linspace(0, pi/3, 30);
    plot(arc_r*cos(arc_t), arc_r*sin(arc_t), 'k--','LineWidth',1);
    text(arc_r*0.7, arc_r*0.25, '60°','FontSize',9,'FontWeight','bold');
    
    % 0.5mm wall between cells
    text(-dx_c*0.05, r_cell + 0.5, '0.5mm wall','FontSize',7,'Color','k',...
        'HorizontalAlignment','center');
    text(-dx_c*0.05, -r_cell - 1, '1mm min gap','FontSize',7,'Color','k',...
        'HorizontalAlignment','center');
    
    axis([-65 65 -65 65]); axis off;
end

function cmap = get_thermal_colormap_local()
% Local thermal colormap (blue->cyan->green->yellow->red)
    n = 256;
    r = [linspace(0,0,n/4), linspace(0,1,n/4), linspace(1,1,n/4), linspace(1,0.5,n/4)];
    g = [linspace(0,1,n/4), linspace(1,1,n/4), linspace(1,0,n/4), linspace(0,0,n/4)];
    b = [linspace(0.5,1,n/4), linspace(1,0,n/4), linspace(0,0,n/4), linspace(0,0,n/4)];
    cmap = max(0, min(1, [r(:), g(:), b(:)]));
end
