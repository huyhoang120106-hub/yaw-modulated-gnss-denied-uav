function ix = e3x_index()
%E3X_INDEX State layout of e3x (stage S5, item E): the E0-3D layout (E3_INDEX, 38 error states) plus
%   error state 39 = vertical mean wind wbar_z (nominal 40), a random walk with density em.q_wz. It is inert
%   (prior 0, q_wz = 0) by default. ix.rest = error states 10:38 that live in nominal 11:39.
ix = e3_index();
ix.wz = ix.n + 1;
ix.n = ix.wz;
ix.nwz = ix.nrest(end) + 1;
ix.rest = ix.ba(1):ix.Sg(end);
end
