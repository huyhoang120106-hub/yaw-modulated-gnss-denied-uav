% TEST_AKF_MEMORY Stage RN revision 7 (analysis/staged/env/RN_criteria.md): AKF_MEMORY scales the IAE / VB-AKF
% competitors' memory. m = 1 leaves the published settings; m = 2 doubles the IAE window (epochs and seconds) and the
% VB effective memory 1/(1 - rho); m = 0.5 halves them; the other settings stay.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
a = akf_params();
assert(isequal(akf_memory(a, 1), a), 'test_akf_memory: m = 1 must return the published settings');
for m = [0.5 2]
    b = akf_memory(a, m);
    assert(b.iae_N == round(a.iae_N*m) && abs(b.iae_T - a.iae_T*m) < 1e-12, 'test_akf_memory: IAE window x %g', m);
    assert(abs((1/(1 - b.vb_rho))/(1/(1 - a.vb_rho)) - m) < 1e-9, 'test_akf_memory: VB memory x %g', m);
    assert(b.vb_rho > 0 && b.vb_rho < 1, 'test_akf_memory: rho out of (0, 1)');
    f = setdiff(fieldnames(a), {'iae_N', 'iae_T', 'vb_rho'});
    for i = 1:numel(f)
        assert(isequal(a.(f{i}), b.(f{i})), 'test_akf_memory: %s changed', f{i});
    end
end
disp('test_akf_memory: pass');
