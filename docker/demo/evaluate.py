#!/usr/bin/env python3
"""Evaluate one LOCUS run: APE/RPE (evo) vs the released ground truth, per-scan timing
(lidar_callback_duration), odometry rate/delay (rostopic hz/delay logs, like scripts/profiler.py)
and CPU/memory (psutil CSV). usage: evaluate.py <run_dir> <gt_bag> <t0> <t1>"""
import sys, os, csv, json, numpy as np, rosbag
from evo.core import sync, metrics
from evo.core.trajectory import PoseTrajectory3D
from evo.core.metrics import PoseRelation, Unit

run, gt_bag, t0, t1 = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
R = {}

def traj_from_bag(path, topic=None):
    b = rosbag.Bag(path)
    if topic is None:
        info = b.get_type_and_topic_info().topics
        cands = [t for t, v in info.items() if v.msg_type in ('nav_msgs/Odometry', 'geometry_msgs/PoseStamped')]
        topic = sorted(cands, key=lambda t: -info[t].message_count)[0]
    ts, xyz, q = [], [], []
    for _, m, t in b.read_messages(topics=[topic]):
        p = m.pose.pose if hasattr(m.pose, 'pose') else m.pose
        st = m.header.stamp.to_sec()
        if not (t0 - 1 <= st <= t1 + 1): continue
        ts.append(st); xyz.append([p.position.x, p.position.y, p.position.z])
        q.append([p.orientation.w, p.orientation.x, p.orientation.y, p.orientation.z])
    return topic, PoseTrajectory3D(np.array(xyz), np.array(q), np.array(ts))

gt_topic, gt = traj_from_bag(gt_bag)
est_topic, est = traj_from_bag(os.path.join(run, 'odometry.bag'), '/husky4/locus/odometry')
R['gt_topic'] = gt_topic; R['est_topic'] = est_topic
R['est_poses'] = est.num_poses; R['gt_poses_in_segment'] = gt.num_poses
gt_s, est_s = sync.associate_trajectories(gt, est, max_diff=0.05)
R['matched_poses'] = gt_s.num_poses
R['segment_s'] = round(gt_s.timestamps[-1] - gt_s.timestamps[0], 1)
R['gt_distance_m'] = round(gt_s.path_length, 2)

def ape(g, e):
    m = metrics.APE(PoseRelation.translation_part); m.process_data((g, e))
    return m.get_all_statistics()
s = ape(gt_s, est_s)  # no alignment: both start at the fiducial pose
R['ape_trans_noalign'] = {k: round(v, 4) for k, v in s.items()}
R['ape_mean_pct_of_distance'] = round(100 * s['mean'] / max(R['gt_distance_m'], 1e-6), 3)
R['ape_max_pct_of_distance'] = round(100 * s['max'] / max(R['gt_distance_m'], 1e-6), 3)
import copy
e2 = copy.deepcopy(est_s); e2.align(gt_s, correct_scale=False)
R['ape_trans_se3_aligned'] = {k: round(v, 4) for k, v in ape(gt_s, e2).items()}
m = metrics.APE(PoseRelation.rotation_angle_deg); m.process_data((gt_s, est_s))
R['ape_rot_deg_noalign'] = {k: round(v, 3) for k, v in m.get_all_statistics().items()}
try:
    m = metrics.RPE(PoseRelation.translation_part, delta=10, delta_unit=Unit.meters, all_pairs=False)
    m.process_data((gt_s, est_s))
    st = m.get_all_statistics()
    R['rpe_trans_10m'] = {k: round(v, 4) for k, v in st.items()}
    R['drift_pct_10m'] = round(100 * st['mean'] / 10.0, 2)
except Exception as ex:
    R['rpe_trans_10m'] = 'n/a (%s)' % ex
# per-scan timing
d = [m.data for _, m, _ in rosbag.Bag(os.path.join(run, 'lidar_callback_duration.bag')).read_messages()]
if d:
    d = np.array(d) * 1000
    R['lidar_callback_ms'] = dict(n=len(d), mean=round(d.mean(), 2), median=round(float(np.median(d)), 2),
                                  p95=round(float(np.percentile(d, 95)), 2), max=round(d.max(), 2))
# rate / delay (same parsing as scripts/profiler.py)
def avg(fn, key):
    v = [float(l.split(': ')[1]) for l in open(os.path.join(run, fn)) if key in l] if os.path.exists(os.path.join(run, fn)) else []
    return (round(sum(v) / len(v), 3), round(max(v), 3)) if v else None
R['odom_rate_hz_avg'] = avg('rate.txt', 'average rate:')
R['odom_delay_s_avg_max'] = avg('delay.txt', 'average delay:')
# CPU / memory
rows = list(csv.DictReader(open(os.path.join(run, 'profile.csv'))))
rows = [r for r in rows if float(r['locus_rss_mb']) > 0]
if rows:
    c = np.array([float(r['locus_cpu']) for r in rows]); mm = np.array([float(r['locus_rss_mb']) for r in rows])
    pc = np.array([float(r['pipeline_cpu']) for r in rows]); pm = np.array([float(r['pipeline_rss_mb']) for r in rows])
    R['locus_node_cpu_pct'] = dict(mean=round(c.mean(), 1), max=round(c.max(), 1))
    R['locus_node_max_rss_gb'] = round(mm.max() / 1000, 3)
    R['pipeline_cpu_pct'] = dict(mean=round(pc.mean(), 1), max=round(pc.max(), 1))
    R['pipeline_max_rss_gb'] = round(pm.max() / 1000, 3)
    R['host_load1_mean'] = round(np.mean([float(r['load1']) for r in rows]), 2)
json.dump(R, open(os.path.join(run, 'report.json'), 'w'), indent=1)
print(json.dumps(R, indent=1))
