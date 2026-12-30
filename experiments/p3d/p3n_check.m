function [S, done] = p3n_check(S, C, k)
%P3N_CHECK Stop rules of the NM mission's blocks (S5_design.md Section 5; ticket T-M), after step k.
%   [S, done] = P3N_CHECK(S, C, k): MIS_CHECK of WPN_SIMULATE.m:2335-2399 for the two rules the NM mission uses.
%   S.mis.stop 'reenter': the vehicle was seen outside the zone and is back on its edge (true x(1) >= s_e): result
%   'entered'. 'trial': the return block, ends at the regain (turned and the true x(1) < s_e: 'regained') or at the
%   horizon step S.mis.k_hor ('censored'); the regain wins at the same step. The 2D violation rule (corridor W) and the
%   turn-back trigger are not ported: the final pass has no stop (RN revision 12; design Q10), so S.mis.stop is empty
%   there and nothing is checked. Reads the true position S.x(1) (mission side), never the flyer.
M = S.mis;
done = false;
inz = S.x(1) >= M.s_e;
switch M.stop
    case 'reenter'
        if ~inz
            M.out_seen = true;
        elseif M.out_seen
            M.result = 'entered';
            done = true;
        end
    case 'trial'
        if M.turned && ~inz
            M.result = 'regained';
            done = true;
        elseif k >= M.k_hor
            M.result = 'censored';
            done = true;
        end
end
S.mis = M;
end
