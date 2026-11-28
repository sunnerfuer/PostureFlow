"""Read-only dashboard analytics from local session metadata (not ML results)."""
from __future__ import annotations

from contextlib import closing
from datetime import date, datetime, time, timedelta, timezone

from .database import get_connection


def duration_text(seconds: int) -> str:
    hours, remainder = divmod(max(0, int(seconds)), 3600)
    minutes, seconds = divmod(remainder, 60)
    return f"{hours:02d}:{minutes:02d}:{seconds:02d}"


def _local_datetime(stamp: str) -> datetime:
    value = datetime.fromisoformat(stamp.replace("Z", "+00:00"))
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.astimezone()


def _utc_midnight(day: date) -> str:
    # Convert each local calendar boundary separately (including DST changes).
    return datetime.combine(day, time.min).astimezone(timezone.utc).isoformat(timespec="seconds")


def _time_series(values: list[int], labels: list[str]) -> dict:
    peak = max(values, default=0)
    # Keep the axis in seconds, with readable tick labels for short and long sessions.
    steps = (1, 5, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 14400, 21600, 43200, 86400)
    step = next((s for s in steps if s * 4 >= peak), None)
    if step is None:
        step = ((peak + 14399) // 14400) * 3600
    def tick(value: int) -> str:
        if value == 0:
            return "0"
        if step >= 3600:
            return f"{value // 3600} ч"
        if step >= 60:
            return f"{value // 60} мин"
        return f"{value} с"
    return {
        "values": values,
        "labels": labels,
        "maximum": step * 4,
        "ticks": [tick(step * i) for i in range(5)],
        "hasTime": peak > 0,
    }



def _period(days: list[date], totals: dict[date, int]) -> dict:
    return _time_series([totals.get(day, 0) for day in days],
                        [day.strftime("%d.%m") for day in days])


def _statistics(today: date, daily: dict, hourly: dict, ready: bool) -> dict:
    """Period totals from the same snapshot as the dashboard.

    Each finalized session is assigned to its local start day/hour, including
    sessions crossing midnight; repeated DST hours share a bucket.
    """
    result = {"ready": ready}
    for key, length in (("day", 1), ("week", 7), ("month", 30)):
        days = [today - timedelta(days=i) for i in range(length - 1, -1, -1)]
        day_items = [daily.get(day, (0, 0, 0, 0)) for day in days]
        active, paused, count, pause_count = [sum(row[i] for row in day_items) for i in range(4)]
        if key == "day":
            buckets = [hourly.get(hour, (0, 0, 0, 0)) for hour in range(24)]
            labels = [f"{hour:02d}:00" for hour in range(24)]
        else:
            buckets = day_items
            labels = [day.strftime("%d.%m") for day in days]
        counts = [row[2] for row in buckets]
        peak = max(counts, default=0)
        step = max(1, (peak + 3) // 4)
        result[key] = {
            "dateLabel": today.strftime("%d.%m.%Y") if length == 1 else
                         days[0].strftime("%d.%m.%Y") + " — " + today.strftime("%d.%m.%Y"),
            "active": duration_text(active) if ready else "—",
            "paused": duration_text(paused) if ready else "—",
            "sessions": str(count) if ready else "—",
            "pauseCount": str(pause_count) if ready else "—",
            "daysUsed": str(sum(row[2] > 0 for row in day_items)) if ready else "—",
            "daysTotal": length,
            "timeSeries": _time_series([row[0] for row in buckets], labels),
            "countSeries": {"values": counts, "labels": labels, "maximum": step * 4},
        }
    return result

def empty_dashboard(today: date | None = None) -> dict:
    today = today or date.today()
    days = [today - timedelta(days=i) for i in range(29, -1, -1)]
    return {
        "ready": False,
        "todayActive": "—",
        "todaySessions": "—",
        "todayPauseCount": "—",
        "todayPaused": "—",
        "week": _period(days[-7:], {}),
        "month": _period(days, {}),
        "recent": [],
        "statistics": _statistics(today, {}, {}, False),
    }


def dashboard_summary(user_id: str | None, today: date | None = None) -> dict:
    """Aggregate finalized sessions by local START date; current session is separate.

    A session crossing midnight belongs entirely to its start day, consistently
    with History. 'Month' here means the last 30 local dates, including today.
    Pauses are excluded from active time; no posture quality is inferred.
    """
    today = today or date.today()
    days = [today - timedelta(days=i) for i in range(29, -1, -1)]
    owner = "s.user_id IS NULL" if user_id is None else "s.user_id = ?"
    params = () if user_id is None else (user_id,)
    where = f"{owner} AND s.status IN ('completed', 'interrupted') AND s.ended_at IS NOT NULL"
    with closing(get_connection()) as connection:
        connection.execute("BEGIN")
        rows = connection.execute(
            f"""SELECT s.started_at, s.duration_seconds, s.paused_seconds,
                       (SELECT COUNT(*) FROM session_pauses p WHERE p.session_id = s.id) AS pause_count
                FROM monitoring_sessions s WHERE {where}
                  AND datetime(s.started_at) >= datetime(?)
                  AND datetime(s.started_at) < datetime(?)""",
            params + (_utc_midnight(days[0]), _utc_midnight(today + timedelta(days=1))),
        ).fetchall()
        recent = connection.execute(
            f"""SELECT s.started_at, s.duration_seconds, s.paused_seconds, s.status
                FROM monitoring_sessions s WHERE {where}
                ORDER BY s.started_at DESC, s.id DESC LIMIT 3""", params,
        ).fetchall()

    def timing(row):
        total = max(0, int(row["duration_seconds"]))
        paused = min(total, max(0, int(row["paused_seconds"])))
        return total - paused, paused

    totals = {day: 0 for day in days}
    today_sessions = today_paused = today_pause_count = 0
    daily = {}
    hourly = {}
    for row in rows:
        stamp = _local_datetime(row["started_at"])
        day = stamp.date()
        if day not in totals:
            continue
        active, paused = timing(row)
        totals[day] += active
        values = (active, paused, 1, int(row["pause_count"]))
        daily[day] = tuple(a + b for a, b in zip(daily.get(day, (0, 0, 0, 0)), values))
        if day == today:
            hourly[stamp.hour] = tuple(a + b for a, b in zip(hourly.get(stamp.hour, (0, 0, 0, 0)), values))
            today_sessions += 1
            today_paused += paused
            today_pause_count += int(row["pause_count"])

    recent_items = []
    for row in recent:
        stamp = datetime.fromisoformat(row["started_at"].replace("Z", "+00:00"))
        if stamp.tzinfo is None:
            stamp = stamp.replace(tzinfo=timezone.utc)
        recent_items.append({
            "time": stamp.astimezone().strftime("%d.%m %H:%M"),
            "status": "Завершён" if row["status"] == "completed" else "Прерван",
            "duration": duration_text(timing(row)[0]),
        })
    return {
        "ready": True,
        "todayActive": duration_text(totals[today]),
        "todaySessions": str(today_sessions),
        "todayPauseCount": str(today_pause_count),
        "todayPaused": duration_text(today_paused),
        "week": _period(days[-7:], totals),
        "month": _period(days, totals),
        "recent": recent_items,
        "statistics": _statistics(today, daily, hourly, True),
    }
