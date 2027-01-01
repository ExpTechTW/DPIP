#!/usr/bin/env python3
"""Writes a plausible year of history into local copies of the app's databases.

    tool/internal/seed_year_review.py --track T.db --dpip D.db [--year Y] [--seed N]

Called by tool/dev/seed_year_review.sh, which pulls the files off the device,
runs this, and puts them back. It exists because the year review reads three
histories that an emulator cannot produce on its own — there is no GPS to fill
`location_track.db`, and a reinstall empties `usage_count` and `weather_town_day` —
so without it the cards can only ever be seen in their empty states.

What it writes, from 1 January of the year to today (Taipei):

- `location_track.db` is REPLACED: a Taipei commuter's year — home in 大安,
  work in 信義, weekend day trips, and a handful of HSR trips down the island —
  encoded exactly as the native `LocationTrackStore` writes it.
- `usage_count` and `weather_town_day` in `dpip.db`: that year's rows are deleted
  and rewritten. Other years, and every other table, are left alone.

Deterministic for a given --seed, so a screenshot can be reproduced.
"""

from __future__ import annotations

import argparse
import datetime as dt
import math
import os
import random
import sqlite3
import sys

TAIPEI = dt.timezone(dt.timedelta(hours=8))

# ---------------------------------------------------------------------------
# location_track.db — must match LocationTrackStore.{kt,swift} and
# lib/core/geo/location_track.dart. A mismatch here does not fail: it decodes
# into positions displaced by however far the device "moved" since the anchor.
# ---------------------------------------------------------------------------

ANCHOR_EVERY = 64  # rows between absolute anchors (rowid % 64 == 0)
SCALE = 10_000  # degrees → stored integer, ~11 m

HOME = (25.0263, 121.5434)  # 大安
WORK = (25.0330, 121.5654)  # 信義
DAY_TRIPS = [
    (25.1700, 121.4400),  # 淡水
    (25.1090, 121.8440),  # 九份
    (24.7570, 121.7530),  # 宜蘭
    (24.8039, 120.9647),  # 新竹
    (25.0120, 121.4650),  # 板橋
    (25.1350, 121.5000),  # 北投
]
LONG_TRIPS = [
    (24.1477, 120.6736),  # 臺中
    (22.9908, 120.2133),  # 臺南
    (22.6273, 120.3014),  # 高雄
    (23.9871, 121.6015),  # 花蓮
    (21.9483, 120.7798),  # 墾丁
    (23.4801, 120.4491),  # 嘉義
]


def _taipei(day: dt.date, hour: float) -> int:
    """Unix seconds for [hour] (fractional) on Taipei calendar [day]."""
    base = dt.datetime(day.year, day.month, day.day, tzinfo=TAIPEI)
    return int((base + dt.timedelta(hours=hour)).timestamp())


def _jitter(rng: random.Random, point, metres: float = 30.0):
    d = metres / 111_000
    return (point[0] + rng.uniform(-d, d), point[1] + rng.uniform(-d, d))


def _stay(rng, out, point, start, end, every_s):
    """Fixes at [point] every ~[every_s] seconds over [start, end)."""
    t = start
    while t < end:
        out.append((t, *_jitter(rng, point)))
        t += int(every_s * rng.uniform(0.7, 1.3))


def _travel(rng, out, a, b, start, minutes, every_s=300):
    """Fixes along the straight line a → b, leaving at [start]."""
    steps = max(1, int(minutes * 60 / every_s))
    for i in range(steps + 1):
        f = i / steps
        p = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
        out.append((start + i * every_s, *_jitter(rng, p, 80)))


def _travel_minutes(a, b, kmh):
    lat = math.radians((a[0] + b[0]) / 2)
    km = math.hypot((b[0] - a[0]) * 111, (b[1] - a[1]) * 111 * math.cos(lat))
    return max(20, km / kmh * 60)


def track_fixes(rng: random.Random, first: dt.date, last: dt.date):
    """The year as (unix_seconds, lat, lng), oldest first."""
    fixes = []
    # Long trips: a few long weekends, each 2–3 nights somewhere else.
    days = (last - first).days + 1
    trips = {}
    for dest in rng.sample(LONG_TRIPS, k=min(len(LONG_TRIPS), max(1, days // 60))):
        start = first + dt.timedelta(days=rng.randrange(max(1, days - 4)))
        while start.weekday() != 4:  # leave on a Friday
            start += dt.timedelta(days=1)
        nights = rng.choice([2, 3])
        for n in range(nights + 1):
            trips[start + dt.timedelta(days=n)] = (dest, n, nights)

    day = first
    while day <= last:
        if rng.random() < 0.03:  # phone off / no background fixes that day
            day += dt.timedelta(days=1)
            continue
        if day in trips:
            dest, n, nights = trips[day]
            minutes = _travel_minutes(HOME, dest, 220)  # HSR, under the 300 km/h jump filter
            if n == 0:
                _stay(rng, fixes, HOME, _taipei(day, 0), _taipei(day, 17), 3600)
                _travel(rng, fixes, HOME, dest, _taipei(day, 17.5), minutes, 600)
                _stay(rng, fixes, dest, _taipei(day, 17.5) + int(minutes * 60) + 600,
                      _taipei(day, 24), 2400)
            elif n == nights:
                _stay(rng, fixes, dest, _taipei(day, 0), _taipei(day, 15), 2400)
                _travel(rng, fixes, dest, HOME, _taipei(day, 15.5), minutes, 600)
                _stay(rng, fixes, HOME, _taipei(day, 15.5) + int(minutes * 60) + 600,
                      _taipei(day, 24), 3600)
            else:
                around = _jitter(rng, dest, 3000)
                _stay(rng, fixes, dest, _taipei(day, 0), _taipei(day, 9), 3600)
                _travel(rng, fixes, dest, around, _taipei(day, 9.5), 40)
                _stay(rng, fixes, around, _taipei(day, 10.5), _taipei(day, 17), 1800)
                _travel(rng, fixes, around, dest, _taipei(day, 17.5), 40)
                _stay(rng, fixes, dest, _taipei(day, 18.5), _taipei(day, 24), 2400)
        elif day.weekday() < 5:
            _stay(rng, fixes, HOME, _taipei(day, 0), _taipei(day, 8.3), 3600)
            _travel(rng, fixes, HOME, WORK, _taipei(day, 8.4), 35)
            _stay(rng, fixes, WORK, _taipei(day, 9.1), _taipei(day, 18.2), 3600)
            _travel(rng, fixes, WORK, HOME, _taipei(day, 18.4), 40)
            _stay(rng, fixes, HOME, _taipei(day, 19.2), _taipei(day, 24), 5400)
        elif rng.random() < 0.4:
            dest = rng.choice(DAY_TRIPS)
            minutes = _travel_minutes(HOME, dest, 45)
            _stay(rng, fixes, HOME, _taipei(day, 0), _taipei(day, 10), 3600)
            _travel(rng, fixes, HOME, dest, _taipei(day, 10), minutes)
            arrive = _taipei(day, 10) + int(minutes * 60)
            _stay(rng, fixes, dest, arrive + 300, arrive + 4 * 3600, 1800)
            back = arrive + 4 * 3600 + 600
            _travel(rng, fixes, dest, HOME, back, minutes)
            _stay(rng, fixes, HOME, back + int(minutes * 60) + 300, _taipei(day, 24), 3600)
        else:
            _stay(rng, fixes, HOME, _taipei(day, 0), _taipei(day, 24), 5400)
        day += dt.timedelta(days=1)

    fixes.sort()
    return fixes


def write_track(path: str, fixes) -> None:
    for suffix in ("", "-wal", "-shm"):
        if os.path.exists(path + suffix):
            os.remove(path + suffix)
    db = sqlite3.connect(path)
    # Before the table exists, or auto_vacuum cannot be set at all — the
    # native store's eviction relies on incremental vacuum.
    db.execute("PRAGMA auto_vacuum=INCREMENTAL")
    db.execute(
        "CREATE TABLE IF NOT EXISTS fix ("
        "id INTEGER PRIMARY KEY, t INTEGER NOT NULL, "
        "lat INTEGER NOT NULL, lng INTEGER NOT NULL)"
    )
    rows = []
    rowid = ANCHOR_EVERY  # the first row is always an anchor
    prev = None
    for t, lat, lng in fixes:
        cur = (t, round(lat * SCALE), round(lng * SCALE))
        if rowid % ANCHOR_EVERY == 0 or prev is None:
            rows.append((rowid, *cur))
        else:
            rows.append((rowid, cur[0] - prev[0], cur[1] - prev[1], cur[2] - prev[2]))
        prev = cur
        rowid += 1
    db.executemany("INSERT INTO fix (id, t, lat, lng) VALUES (?, ?, ?, ?)", rows)
    db.commit()
    db.close()


# ---------------------------------------------------------------------------
# dpip.db — usage_count (UsageStore) and weather_town_day (WeatherDayStore). The
# DDL is the stores' own, so CREATE IF NOT EXISTS is a no-op on a real file.
# ---------------------------------------------------------------------------

USAGE_DDL = (
    "CREATE TABLE IF NOT EXISTS usage_count ("
    "day TEXT NOT NULL, bucket TEXT NOT NULL, "
    "count INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (day, bucket))"
)
WEATHER_DDL = (
    "CREATE TABLE IF NOT EXISTS weather_town_day ("
    "day TEXT NOT NULL, town TEXT NOT NULL, temp_max REAL, temp_min REAL, "
    "rain_max REAL, samples INTEGER NOT NULL DEFAULT 0, "
    "PRIMARY KEY (day, town))"
)

# Opens by hour of day: a morning check, lunch, and the evening peak.
HOUR_WEIGHTS = [1, 0, 0, 0, 0, 1, 2, 6, 8, 4, 3, 3, 7, 4, 3, 3, 3, 4, 5, 6, 8, 9, 7, 3]
SCREENS = {"home": 40, "map": 22, "events": 12, "earthquake": 10, "data": 8, "more": 6}

# Taipei monthly mean high / low, °C.
CLIMATE = [(19, 14), (20, 14), (22, 16), (26, 19), (29, 22), (32, 25),
           (34, 26), (34, 26), (31, 25), (27, 21), (24, 18), (21, 15)]
HOME_TOWN = "106"  # 臺北市大安區, the code TownDirectory uses


def _day_key(day: dt.date) -> str:
    return day.isoformat()


def write_dpip(path: str, rng: random.Random, first: dt.date, last: dt.date) -> None:
    if not os.path.exists(path):
        sys.exit(f"{path} does not exist — launch the app once so it creates it")
    db = sqlite3.connect(path)
    db.execute(USAGE_DDL)
    db.execute(WEATHER_DDL)
    lo, hi = _day_key(first), _day_key(dt.date(first.year + 1, 1, 1))
    db.execute("DELETE FROM usage_count WHERE day >= ? AND day < ?", (lo, hi))
    db.execute("DELETE FROM weather_town_day WHERE day >= ? AND day < ?", (lo, hi))

    usage = []
    weather = []
    screens, weights = zip(*SCREENS.items())
    day = first
    while day <= last:
        key = _day_key(day)
        if rng.random() < 0.92:
            opens = max(1, int(rng.gauss(6 if day.weekday() < 5 else 4, 2)))
            hours = {}
            for hour in rng.choices(range(24), weights=HOUR_WEIGHTS, k=opens):
                hours[hour] = hours.get(hour, 0) + 1
            usage.append((key, "open", opens))
            usage += [(key, f"hour:{h:02d}", n) for h, n in hours.items()]
            usage.append((key, "fg_seconds", sum(rng.randint(40, 420) for _ in range(opens))))
            visits = {}
            for s in rng.choices(screens, weights=weights, k=opens * 3):
                visits[s] = visits.get(s, 0) + 1
            usage += [(key, f"screen:{s}", n) for s, n in visits.items()]

        mean_hi, mean_lo = CLIMATE[day.month - 1]
        t_max = mean_hi + rng.gauss(0, 2)
        t_min = min(t_max - 3, mean_lo + rng.gauss(0, 2))
        rain = 0.0
        if rng.random() < (0.55 if day.month in (5, 6, 8, 9) else 0.35):
            rain = round(rng.expovariate(1 / 6), 1)
        weather.append((key, HOME_TOWN, round(t_max, 1), round(t_min, 1), rain,
                        rng.randint(2, 9)))
        day += dt.timedelta(days=1)

    # A few days worth seeing on the card: a heatwave, a cold surge, a typhoon.
    def bump(month, dayno, **values):
        target = _day_key(dt.date(first.year, month, dayno))
        for i, row in enumerate(weather):
            if row[0] == target:
                weather[i] = (row[0], row[1], values.get("hi", row[2]),
                              values.get("lo", row[3]), values.get("rain", row[4]), row[5])

    bump(1, 23, lo=8.6)
    bump(7, 18, hi=37.8)
    bump(9, 2, rain=86.5)

    db.executemany("INSERT INTO usage_count (day, bucket, count) VALUES (?, ?, ?)", usage)
    db.executemany(
        "INSERT INTO weather_town_day (day, town, temp_max, temp_min, rain_max, samples) "
        "VALUES (?, ?, ?, ?, ?, ?)",
        weather,
    )
    db.commit()
    # One self-contained file, so the wrapper can copy it without a -wal beside
    # it. The app's own connection puts it back into WAL when it opens.
    db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    db.execute("PRAGMA journal_mode=DELETE")
    db.close()
    print(f"  dpip.db: {len(usage)} usage rows, {len(weather)} weather days")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--track", required=True, help="location_track.db to replace")
    parser.add_argument("--dpip", required=True, help="dpip.db to add rows to")
    today = dt.datetime.now(TAIPEI).date()
    parser.add_argument("--year", type=int, default=today.year)
    parser.add_argument("--seed", type=int, default=2026)
    args = parser.parse_args()

    first = dt.date(args.year, 1, 1)
    last = min(today, dt.date(args.year, 12, 31))
    if last < first:
        sys.exit(f"{args.year} has not started yet")

    rng = random.Random(args.seed)
    fixes = track_fixes(rng, first, last)
    write_track(args.track, fixes)
    print(f"  location_track.db: {len(fixes)} fixes, {first} → {last}")
    write_dpip(args.dpip, rng, first, last)


if __name__ == "__main__":
    main()
