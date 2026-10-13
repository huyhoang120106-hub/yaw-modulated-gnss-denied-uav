function vr = p2d_drag_inverse(f, dm, n_iter)
%P2D_DRAG_INVERSE Body-frame air-relative velocity that produces the drag force f.
%   vr = P2D_DRAG_INVERSE(f, dm, n_iter) solves P2D_DRAG(vr, dm) = f by Newton
%   iterations from the isotropic quadratic solution. Used to start the wind
%   estimate from the first accelerometer sample.
s = sqrt(f(1)^2 + f(2)^2);
if s == 0
    vr = zeros(2, 1);
    return;
end
d2 = trace(dm.D2)/2;
d1 = trace(dm.D1)/2;
if d2 > 0
    speed = (-d1 + sqrt(d1^2 + 4*d2*s))/(2*d2);
else
    speed = s/d1;
end
vr = -f/s*speed;
for i = 1:n_iter
    [fi, A] = p2d_drag(vr, dm);
    vr = vr - A\(fi - f);
end
end
