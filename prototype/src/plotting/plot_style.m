function st = plot_style()
%PLOT_STYLE Shared colours and line styles; series i always gets the same look.
%   Colours are a colour-blind-checked categorical order (blue, orange, aqua,
%   yellow). Each series also gets its own line style so identity never
%   depends on colour alone.
st.colors = [ 42 120 214;
             235 104  52;
              27 175 122;
             237 161   0]/255;
st.lines = {'-', '--', '-.', ':'};
st.ref = [0.55 0.55 0.55];
st.shade = [0.92 0.92 0.92];
st.grid = [0.85 0.85 0.85];
st.font = 10;
st.lw = 1.5;
end
