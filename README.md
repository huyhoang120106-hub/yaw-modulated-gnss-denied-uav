# yaw-modulated-gnss-denied-uav

Khung ERR (Excite – Retrodict – Return) cho quadrotor mất GNSS và camera trong
gió giật: quay yaw qua lại để tách bias gia tốc kế, truy ngược sửa đoạn đã trôi,
rồi đưa UAV về quỹ đạo với cận sai số thật. Kế hoạch đầy đủ: [PLAN.md](PLAN.md).
Quy tắc code: [CLAUDE.md](CLAUDE.md). Baseline tham số: Chen & Bai, IEEE TAES
62 (2026) 528–537.

Chạy từ thư mục gốc (MATLAB R2022b + Symbolic Math Toolbox):

```
matlab -batch "addpath('checks'); check_phase0"
matlab -batch "addpath('checks'); check_phase1"
matlab -batch "addpath('checks'); check_phase2"
matlab -batch "addpath('checks'); add_project_paths; assertSuccess(runtests('tests'))"
```
