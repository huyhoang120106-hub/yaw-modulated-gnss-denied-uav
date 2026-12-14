% E3V3_DRIVE Script helper of TEST_E3G_V3 (script tests have no local functions): drives E3G_POST (or the reference copy) through nsmp E2 samples at
%   about 1 Hz and one law update, on the planted data of the test's preamble. Reads (all set by the caller): fpost (handle), gd (settings g),
%   emd (the model the samples are made with), emu (the model at the law update), variant (0: filter wind states zero, 1: planted non-zero
%   wbar / wg / nwz), do_remake (true: E.e2_remake set, as after a calibration), Q (4 x nsmp quaternions), Rs (3 x 3 x nsmp), Ug (3 x nsmp),
%   Fm (2 x nsmp, block-mean accelerometer x, y), ba_hat, ix, sh, ge, dt, nsmp, k_now. Writes E and emo (the model after the update).
%   Each sample is a block whose sums are preset (E.as, E.nb, E.kf, E.Rf, E.un) and closed by one call at the block-end step, so the
%   branch under test is E3G_POST's own. No truth: the planted wind enters only through Fm and Ug, as the sensors would give it.
E = e3g_post_init(gd, emd);
x0 = zeros(40, 1);
x0(ix.kd + sh) = 1;
x0(ix.ba + sh) = [ba_hat; 0];   % the bias estimate: x, y planted, z 0
for i = 1:nsmp
    xi = x0;
    xi(ix.nq) = Q(:, i);
    xi(ix.nv) = Ug(:, i);
    if variant == 1
        xi(ix.nwz) = 2.5;                       % planted: the filter's vertical wind state (unobservable) and its other wind slots
        xi(ix.wbar + sh) = [1; -1];
        xi(ix.wg + sh) = [0.5; 0.3; -0.4];
    end
    k_fix = ge*round((100 + i)/(ge*dt));        % a fix step, about 1 s apart
    k_end = k_fix + ge/2 - 1;                   % the block-end step: mod(k_end - ge/2 + 1, ge) == 0
    E.as = (ge - 1)*Fm(:, i);
    E.nb = ge - 1;
    E.kf = k_fix;
    E.Rf = Rs(:, :, i);
    E.un = Ug(:, i);
    E.e2_tl = -Inf;
    [E, ~] = fpost(E, xi, [Fm(:, i); -9.8], NaN(3, 1), k_end, Inf, ge, dt, emd);
end
if do_remake
    E.e2_remake = true;
    E.cal_new = false;
end
[E, emo] = fpost(E, xi, zeros(3, 1), NaN(3, 1), k_now, Inf, ge, dt, emu);
