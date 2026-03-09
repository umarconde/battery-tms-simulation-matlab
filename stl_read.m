function [faces, vertices, normals] = stl_read(filename)
%STL_READ  Read an ASCII or binary STL file and return face/vertex data.
%
%   [FACES, VERTICES, NORMALS] = STL_READ(FILENAME)
%
%   FILENAME  - path to .stl file
%   FACES     - Mx3 matrix of triangle face indices
%   VERTICES  - Nx3 matrix of [x y z] vertex coordinates
%   NORMALS   - Mx3 matrix of face normal vectors
%
%   This function auto-detects ASCII vs binary STL format.
%   Place this file in the same directory as main_TMS_simulation.m
%   OR on the MATLAB path.
%
%   Usage in main script:
%     [F,V] = stl_read('solidworks/battery.stl');
%     trisurf(F, V(:,1), V(:,2), V(:,3));

if ~exist(filename,'file')
    error('stl_read:fileNotFound', 'STL file not found: %s', filename);
end

fid = fopen(filename,'r');
if fid == -1
    error('stl_read:cannotOpen','Cannot open file: %s', filename);
end

% Check if ASCII or Binary
header = fread(fid, 80, '*char')';
n_triangles_bin = fread(fid, 1, 'uint32');

% Determine if ASCII
fseek(fid, 0, 'bof');
first_line = fgetl(fid);
is_ascii = strncmpi(strtrim(first_line), 'solid', 5);

% Additional check: binary files often have non-printable chars in header
if is_ascii
    fseek(fid, 0, 'bof');
    content = fread(fid, Inf, '*char')';
    is_ascii = ~any(content < 9 | (content > 13 & content < 32));
end

fclose(fid);

if is_ascii
    [faces, vertices, normals] = read_ascii_stl(filename);
else
    [faces, vertices, normals] = read_binary_stl(filename);
end

% Center the model at origin
vertices(:,1) = vertices(:,1) - mean(vertices(:,1));
vertices(:,2) = vertices(:,2) - mean(vertices(:,2));
vertices(:,3) = vertices(:,3) - mean(vertices(:,3));

fprintf('  Loaded STL: %s | Triangles: %d | Vertices: %d\n', ...
    filename, size(faces,1), size(vertices,1));
end


function [faces, vertices, normals] = read_ascii_stl(filename)
% Read ASCII STL file
    fid = fopen(filename,'r');
    raw = textscan(fid,'%s','Delimiter','\n','WhiteSpace','');
    fclose(fid);
    lines = raw{1};
    
    faces_raw = [];
    vertices_raw = [];
    normals_raw  = [];
    
    i = 1;
    tri_count = 0;
    
    while i <= length(lines)
        line = strtrim(lines{i});
        
        if strncmpi(line, 'facet normal', 12)
            vals = sscanf(line(13:end), '%f %f %f');
            if length(vals) >= 3
                normals_raw(end+1,:) = vals(1:3)';
            else
                normals_raw(end+1,:) = [0 0 1];
            end
            tri_count = tri_count + 1;
            
            % Read "outer loop" and 3 vertices
            verts = zeros(3,3);
            v_idx = 0;
            j = i+1;
            while j <= length(lines) && v_idx < 3
                vline = strtrim(lines{j});
                if strncmpi(vline,'vertex',6)
                    v_idx = v_idx + 1;
                    vvals = sscanf(vline(7:end),'%f %f %f');
                    if length(vvals) >= 3
                        verts(v_idx,:) = vvals(1:3)';
                    end
                end
                j = j + 1;
            end
            i = j;
            
            % Add vertices and face
            n_v = size(vertices_raw,1);
            vertices_raw = [vertices_raw; verts];
            faces_raw(end+1,:) = [n_v+1, n_v+2, n_v+3];
        else
            i = i + 1;
        end
    end
    
    if isempty(faces_raw)
        error('stl_read:noData','No triangle data found in ASCII STL file.');
    end
    
    faces    = faces_raw;
    vertices = vertices_raw;
    normals  = normals_raw;
    
    % Merge duplicate vertices
    [vertices, ~, ic] = unique(vertices, 'rows', 'stable');
    faces = reshape(ic(faces), size(faces));
end


function [faces, vertices, normals] = read_binary_stl(filename)
% Read Binary STL file
    fid = fopen(filename,'r','ieee-le');
    
    fread(fid, 80, '*char');               % skip 80-byte header
    n_tri = fread(fid, 1, 'uint32');       % number of triangles
    
    normals  = zeros(n_tri, 3);
    vertices_all = zeros(n_tri*3, 3);
    faces    = zeros(n_tri, 3);
    
    for k = 1:n_tri
        normals(k,:) = fread(fid, 3, 'float32')';
        v1 = fread(fid, 3, 'float32')';
        v2 = fread(fid, 3, 'float32')';
        v3 = fread(fid, 3, 'float32')';
        fread(fid, 1, 'uint16');  % attribute byte count
        
        idx = (k-1)*3 + 1;
        vertices_all(idx,:)   = v1;
        vertices_all(idx+1,:) = v2;
        vertices_all(idx+2,:) = v3;
        faces(k,:) = [idx, idx+1, idx+2];
    end
    fclose(fid);
    
    vertices = vertices_all;
    
    % Merge duplicate vertices for cleaner mesh
    try
        [vertices, ~, ic] = unique(vertices_all, 'rows', 'stable');
        faces = reshape(ic(faces), size(faces));
    catch
        vertices = vertices_all;
    end
end
