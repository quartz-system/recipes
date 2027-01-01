"""Summarize QUARTZ_FRAME_STATS logs after the first 60 presents."""
import statistics
import sys

times, calls, inputs = [], [], []
for line in sys.stdin:
    fields = line.split()
    if len(fields) == 4 and fields[0] == "QFRAME":
        frame, us, packets = map(int, fields[1:])
        if frame > 60:
            times.append(us / 1000)
            calls.append(packets)
    if times and len(fields) == 2 and fields[0] == "QINPUT":
        inputs.append(int(fields[1]) / 1000)

if len(times) < 2:
    sys.exit("Need at least 62 frames")
p95 = statistics.quantiles(times, n=100, method="inclusive")[94]
print(f"{len(times)} frames, {1000/statistics.mean(times):.1f} FPS, "
      f"{statistics.median(times):.1f} ms median, {p95:.1f} ms p95, "
      f"{statistics.median(calls):.0f} median GL packets/frame")
if inputs:
    print(f"{len(inputs)} samples, median event delivery to next present "
          f"{statistics.median(inputs):.1f} ms")
