#!/usr/bin/env python3
"""Print '<t0> <t1>': start of the earliest bag and end of the last lidar bag (the partial segment)."""
import sys, glob, rosbag
bags = sorted(glob.glob(sys.argv[1] + '/*.bag'))
t0 = min(rosbag.Bag(b).get_start_time() for b in bags)
lid = [b for b in bags if '_lidar_' in b]
t1 = max(rosbag.Bag(b).get_end_time() for b in lid) if lid else max(rosbag.Bag(b).get_end_time() for b in bags)
print('%.3f %.3f' % (t0, t1))
