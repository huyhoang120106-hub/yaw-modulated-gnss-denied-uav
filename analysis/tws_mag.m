function B = tws_mag(t, name)
%TWS_MAG Unit Earth magnetic field (NED) of a TWS_PARAMS sensor set.
%   B = TWS_MAG(t, name), name 'hanoi' or '60':
%   B = [cos I cos D; cos I sin D; sin I], I = dip (down positive), D = declination.
switch name
    case 'hanoi'
        m = t.mag_hanoi;
    case '60'
        m = t.mag_60;
    otherwise
        error('tws_mag:name', 'Unknown magnetic field ''%s''.', name);
end
B = [cos(m.dip)*cos(m.dec); cos(m.dip)*sin(m.dec); sin(m.dip)];
end
