function Rw = dryden3_frame(mean_wind)
%DRYDEN3_FRAME Mean-wind frame of the Dryden gust: columns along, across, down (NED).
%   Rw = DRYDEN3_FRAME(mean_wind): u along the horizontal mean-wind direction, v
%   horizontal to its right, w down; North / East / Down if the mean wind is zero.
chi = atan2(mean_wind(2), mean_wind(1));
Rw = [cos(chi), -sin(chi), 0; sin(chi), cos(chi), 0; 0, 0, 1];
end
