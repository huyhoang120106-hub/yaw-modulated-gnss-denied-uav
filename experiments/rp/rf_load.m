function d = rf_load(f)
%RF_LOAD The streams RF_CONVERT.PY wrote, as doubles; index vectors as rows.
d = load(f);
for q = {'kg', 'kb', 'km', 't_last', 'cut'}
    d.(q{1}) = double(d.(q{1})(:).');
end
d.n = double(d.n);
end
