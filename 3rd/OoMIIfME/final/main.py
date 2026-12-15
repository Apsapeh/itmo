import csv
from datetime import datetime, timedelta

FEATURE_START_MARKER = "Feature usage info:"
STATUS_MARKER = "License Manager status on "
DEAD_AFTER = timedelta(hours=24)

# parse current time from the status 
def parse_now(log):
    line = log.split(STATUS_MARKER)[1].splitlines()[0]
    _, date, time = line.split()
    return datetime.strptime(f"{date} {time}", "%m/%d/%Y %H:%M")

def parse_start(date, time, now):
    start = datetime.strptime(f"{date}/{now.year} {time}", "%m/%d/%Y %H:%M")
    return start

def parse_log(log):
    now = parse_now(log)
    usages_raw_txt = log[log.find(FEATURE_START_MARKER):].removeprefix(FEATURE_START_MARKER).strip()

    rows = []
    for usage in usages_raw_txt.split("\n\n\n"):
        usage_blocks = usage.strip().split("\n\n")

        header_words = usage_blocks[0].split()
        name   = header_words[2].rstrip(":")
        total  = int(header_words[5])
        in_use = int(header_words[10])

        lines = usage_blocks[2].strip().splitlines() if len(usage_blocks) > 2 else []
        for line in lines:
            words = line.split()
            start = parse_start(words[8], words[9], now)
            duration = now - start
            rows.append({
                "feature": name,
                "total": total,
                "in_use": in_use,
                "available": total - in_use,
                "user": words[0],
                "host": words[1],
                "start": " ".join(words[7:]),
                "duration_h": round(duration.total_seconds() / 3600, 2),
                "dead": duration > DEAD_AFTER,
            })
    return rows

def main():
    with open("./lmstat_output.txt", "r") as fd:
        rows = parse_log(fd.read())

    with open("usage.csv", "w") as fd:
        writer = csv.DictWriter(fd, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)

    features = {r["feature"]: r for r in rows}
    for name, r in features.items():
        print(f"{(name+":"):<15} total={r['total']:<4}  in_use={r['in_use']:<4}  available={r['available']:<4}")

    dead = [r for r in rows if r["dead"]]
    print(f"\nDead sessions: {len(dead)}")
    for r in dead:
        print(f"  {r['user']:<10} {r['feature']:<15} {r['start']}  ({r['duration_h']} h)")

if __name__ == "__main__":
    main()
