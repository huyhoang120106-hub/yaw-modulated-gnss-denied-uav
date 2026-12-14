# How comparable papers compare against competitors (2026-12-01)

User question: "m tra xem cách các bài báo nó so sánh như nào". Read: arXiv abstract pages verbatim; the method /
ablation sections from the arXiv HTML, partly verbatim, partly through a model summary of the same page (marked).

| paper | competitors | given the authors' parts? | same data / structure | ablation of own parts |
|---|---|---|---|---|
| O'Connell et al., Neural-Fly, Science Robotics 7(66) eabm6597 (2022), arXiv 2205.06908; method names also from the data repo README | nonlinear baseline, INDI, L1 adaptive (re-implemented from their papers) | **no**: baselines have no learned model | "the same control structure"; differ only in how the unmodeled force is estimated | yes: NF-Constant (no learning), NF-Transfer (other drone), adversarial term on / off |
| Liu et al., TLIO, IEEE RA-L 2020, doi 10.1109/LRA.2020.3007421, arXiv 2007.01867 (summary) | 3d-ronin (extended to 3D) | no | "we trained the network on our dataset to get a fair comparison" | yes: learned vs fixed covariance, loss, input, window, augmentation |
| Brossard et al., AI-IMU dead-reckoning, arXiv 1904.06064 (venue not stated on the page; summary) | IMLS, ORB-SLAM2 ("without modifying any parameter"), IMU integration | no | same KITTI sequences | yes: without alignment, without covariance adaptation |

**Practice:**
- competitors run as published (their design, code or defaults), never given the proposer's components;
- the same data / test conditions / common structure for all;
- trainable competitors trained on the same data;
- the proposer's own parts shown by ablation.

**For this project:**
- matches the 2026-12-01 decision: our system against the competitors as published, ablation on our side;
- to add, as TLIO did: if our AI block is trained on our data, any competitor with a data-tuned part (e.g. noise memory) is tuned on the same training data, or the paper states they are at their published defaults.
