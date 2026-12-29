#!/usr/bin/env python3
import http.client, json, socket, statistics, sys, threading, time

HOST = "speed.cloudflare.com"
SECS, WARM, STEP, CONNS = 7.0, 1.4, 0.2, 4
CAP = {"down": 200e6, "up": 80e6}
HEAD = {"User-Agent": "speedtest/1.0"}


def say(**k):
    print(json.dumps(k), flush=True)


def worker(kind, n, stop, bad):
    block = bytes(65536)
    while not stop.is_set():
        try:
            c = http.client.HTTPSConnection(HOST, timeout=5)
            if kind == "down":
                c.request("GET", "/__down?bytes=50000000", headers=HEAD)
                r = c.getresponse()
                if r.status != 200:
                    bad.append(r.status)
                    return
                while not stop.is_set():
                    d = r.read1(65536)
                    if not d:
                        break
                    n[0] += len(d)
            else:
                c.connect()
                c.sock.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 262144)
                size = 25_000_000
                c.putrequest("POST", "/__up")
                for k, v in {**HEAD, "Content-Type": "application/octet-stream", "Content-Length": str(size)}.items():
                    c.putheader(k, v)
                c.endheaders()
                left = size
                while left > 0 and not stop.is_set():
                    b = block[:left]
                    c.send(b)
                    left -= len(b)
                    n[0] += len(b)
                if left == 0:
                    r = c.getresponse()
                    r.read()
                    if r.status != 200:
                        bad.append(r.status)
                        return
            c.close()
        except OSError:
            if stop.is_set():
                return
            bad.append(0)
            return


def run(kind, used):
    stop, bad, counts = threading.Event(), [], [[0] for _ in range(CONNS)]
    for n in counts:
        threading.Thread(target=worker, args=(kind, n, stop, bad), daemon=True).start()
    t0 = time.monotonic()
    marks = [(t0, 0)]
    while True:
        time.sleep(STEP)
        now, total = time.monotonic(), sum(n[0] for n in counts)
        marks.append((now, total))
        t1, b1 = marks[max(0, len(marks) - 4)]
        say(p=kind, v=round((total - b1) * 8e-6 / (now - t1), 2), mb=round((used + total) / 1e6, 1))
        if len(bad) == CONNS and total < 1e6:
            say(err="busy" if any(bad) else "offline")
            sys.exit(1)
        if now - t0 >= SECS or total >= CAP[kind]:
            break
    stop.set()
    t1, b1 = next(((t, b) for t, b in marks if t - t0 >= WARM), marks[0])
    if marks[-1][0] - t1 < 0.5:
        t1, b1 = marks[0]
    say(done=kind, v=round((total - b1) * 8e-6 / (now - t1), 2))
    return total


try:
    ip = socket.getaddrinfo(HOST, 443, type=socket.SOCK_STREAM)[0]
    times = []
    for _ in range(7):
        s = socket.socket(ip[0], ip[1])
        s.settimeout(3)
        t = time.monotonic()
        s.connect(ip[4])
        times.append((time.monotonic() - t) * 1000)
        s.close()
    c = http.client.HTTPSConnection(HOST, timeout=5)
    c.request("GET", "/__down?bytes=0", headers=HEAD)
    r = c.getresponse()
    r.read()
    c.close()
    say(ping=round(statistics.median(times), 1), at=(r.getheader("cf-ray") or "").rpartition("-")[2])
except OSError:
    say(err="offline")
    sys.exit(1)
used = run("down", 0)
time.sleep(0.3)
run("up", used)
