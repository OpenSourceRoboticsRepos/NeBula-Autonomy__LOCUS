#!/usr/bin/env python3
"""psutil sampler (the paper's profiling library): CPU% (100% = 1 core) and RSS of the LOCUS
processes (locus_node and the nodelet/merger processes of the launch) every second -> CSV."""
import os, sys, time, psutil
out = open(sys.argv[1], 'w'); out.write('t,locus_cpu,locus_rss_mb,pipeline_cpu,pipeline_rss_mb,load1\n')
KEYS = ('locus_node', 'nodelet', 'point_cloud_merger_node', 'sensors_health_monitor')
procs = {}
while True:
    for p in psutil.process_iter(['pid', 'cmdline']):
        cl = ' '.join(p.info['cmdline'] or [])
        if p.pid not in procs and any(k in cl for k in KEYS) and 'proc_profiler' not in cl:
            procs[p.pid] = p; p.cpu_percent(None)
    time.sleep(1.0)
    lc = lr = pc = pr = 0.0
    for pid, p in list(procs.items()):
        try:
            c = p.cpu_percent(None); r = p.memory_info().rss / 1e6
            cl = ' '.join(p.cmdline())
        except psutil.Error:
            del procs[pid]; continue
        pc += c; pr += r
        if 'locus_node' in cl: lc += c; lr += r
    out.write('%.1f,%.1f,%.1f,%.1f,%.1f,%.2f\n' % (time.time(), lc, lr, pc, pr, os.getloadavg()[0])); out.flush()
