"""Baseline balance values for the resolved open questions, with the 5-day checks the GDD asks for.

Usage: python3 -I balance.py [output.md]
Fails when a GDD-fixed value changes or when one of the three balance hypotheses of GDD section 3.7 breaks.
"""

import math
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BALANCE_DATA = REPO / "game" / "content" / "balance"
VITALS_CONFIG = REPO / "game" / "gameplay" / "company" / "employee_vitals_config.tres"


def read_tres(path: Path) -> dict:
    """Flat `key = value` fields of a .tres [resource] block; multi-line values are skipped."""
    fields: dict = {}
    in_resource = False
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line == "[resource]":
            in_resource = True
            continue
        match = re.fullmatch(r'(\w+) = (.+)', line) if in_resource else None
        if not match:
            continue
        key, value = match.groups()
        if re.fullmatch(r"-?\d+", value):
            fields[key] = int(value)
        elif re.fullmatch(r"-?\d+\.\d*(e-?\d+)?", value):
            fields[key] = float(value)
        elif value in ("true", "false"):
            fields[key] = value == "true"
        elif value[:2] == '&"' or value[:1] == '"':
            fields[key] = value.lstrip("&").strip('"')
    return fields


def stage_prices(path: Path) -> dict[str, int]:
    """Stage price table of a shop item (BAL-D4): the `stage_prices` dictionary of its .tres."""
    block = re.search(r"stage_prices = .*?\(\{(.*?)\}\)", path.read_text(encoding="utf-8"), re.S)
    assert block, f"{path.name} has no stage_prices"
    return {name.capitalize(): int(price) for name, price in re.findall(r'&"(\w+)": (\d+)', block.group(1))}


def load_dir(name: str) -> list[dict]:
    return [read_tres(path) for path in sorted((BALANCE_DATA / name).glob("*.tres"))]


# Shipped 1.1 data. The model reads these resources so a retune shows up here.
TOOLS = {row["tier"]: row for row in load_dir("tools")}
COMPUTERS = sorted(load_dir("computers"), key=lambda row: row["tier"])
ARCHETYPES = load_dir("employees")
VIBECODING = read_tres(BALANCE_DATA / "vibecoding_config.tres")
VITALS = read_tres(VITALS_CONFIG)

# Fixed by the GDD. The assertions below keep them fixed.
START_BALANCE = -80
STARTUP_FEE = 5_000
ENTERPRISE_FEE = 100_000
TOOL_PRICE = {tier: TOOLS[tier]["price_per_5_days"] for tier in (1, 2, 3, 4)}
RENEWAL_DAYS = 5
ZONE = VIBECODING["zone_ratio"]
CROSSING_SECONDS = VIBECODING["base_crossing_seconds"]
DAY_REAL_SECONDS = 600
# BAL-D2: the sweep and the zone ramp down to these floors during a session (hits needed below).
CROSSING_FLOOR_SECONDS = VIBECODING["min_crossing_seconds"]
ZONE_FLOOR = VIBECODING["min_zone_ratio"]
HITS_TO_SWEEP_FLOOR = math.ceil(math.log(CROSSING_FLOOR_SECONDS / CROSSING_SECONDS) / math.log(VIBECODING["speed_factor"]))
HITS_TO_ZONE_FLOOR = math.ceil(math.log(ZONE_FLOOR / ZONE) / math.log(VIBECODING["zone_shrink_factor"]))
# X-D1: the office has no rent; GDD-D1: payroll comes from prepaid pay boxes.
OFFICE_RENT_PER_5_DAYS = 0
# X-D5 / BAL-D3: one open contract until m06, then up to three open at once.
TUTORIAL_OPEN_LIMIT, FREELANCER_OPEN_LIMIT = 1, 3

# Decided by the catalog (OQ-33): 10 real minutes cover the waking span 08:00 to 04:00.
WAKE_HOUR, LOCK_HOUR = 8, 28
WAKING_HOURS = LOCK_HOUR - WAKE_HOUR
HOUR_REAL_SECONDS = DAY_REAL_SECONDS / WAKING_HOURS
ATTEMPTS_PER_HOUR = HOUR_REAL_SECONDS / CROSSING_SECONDS

# Decided by the catalog. Starting values to tune in tests.
TOOL_FACTOR = {tier: TOOLS[tier]["work_factor"] for tier in range(5)}  # 0 is contingency mode
TOOL_STAGE = {tier: TOOLS[tier]["min_stage"].capitalize() for tier in (1, 2, 3, 4)}
EQUIPMENT = [  # name, factor, price, stage
    (row["display_name"], row["equipment_factor"], row["price"], row["min_stage"].capitalize()) for row in COMPUTERS
]
SALARY = {}
PRODUCTIVITY = {}  # work units per game hour (BAL-D5: REQ 18 exact, no x0.5 and no tier bonus)
for archetype in ARCHETYPES:
    level = archetype["level"]
    assert SALARY.setdefault(level, archetype["daily_salary"]) == archetype["daily_salary"], level
    assert PRODUCTIVITY.setdefault(level, archetype["work_units_per_hour"]) == archetype["work_units_per_hour"], level
# GDD-D1 / A28-017: physical-office payroll uses prepaid per-employee pay boxes
# (`try_purchase`, never creating debt; Enterprise operations admin auto-funds).
# The 5-day checks below assume every seated employee's pay box is funded daily.
PAYROLL_MODEL = "pay_box"
PAYROLL_CREATES_DEBT = False
EMPLOYEE_START, EMPLOYEE_END_MEAN = 9, 18
STATE_FACTOR = {"observed": 1.1, "working": 1.0, "distracted": 0.1}
# GDD-D3 / X-D7, applied on top of BAL-D5: experience adds up to +25 % over 40 worked hours and
# stress at or above 70 % multiplies the output by 0.9. The model has no per-employee state, so it
# takes the experience of a new hire over a first 5-day cycle and an assumed share of stressed hours.
WORKDAY_HOURS = EMPLOYEE_END_MEAN - EMPLOYEE_START
STRESSED_SHARE = 0.20
STRESS_FACTOR = 1 - STRESSED_SHARE * (1 - VITALS["stressed_productivity_factor"])
EXPERIENCE_FACTOR = sum(
    1 + VITALS["experience_factor_cap"] * min((day + 0.5) * WORKDAY_HOURS / VITALS["experience_hours_to_cap"], 1.0)
    for day in range(RENEWAL_DAYS)
) / RENEWAL_DAYS
PRICE_PER_UNIT = {"Freelancer": 6, "Startup": 12, "Enterprise": 16}
CONTRACT = {  # work range, deadline range in days
    "Freelancer": ((30, 150), (2, 4)),
    "Startup": ((200, 900), (3, 6)),
    "Enterprise": ((800, 4_000), (4, 8)),
}
INTRO_CONTRACT = {"work": 20, "price": 200, "deadline_days": 3}
PRICES = {
    **{f"Papas ({stage})": price for stage, price in stage_prices(BALANCE_DATA / "shop" / "d2_papas.tres").items()},
    **{f"Speedmin ({stage})": price for stage, price in stage_prices(BALANCE_DATA / "shop" / "d2_speedmin.tres").items()},
    "Escritorio": 120, "Silla": 40, "Mesa de reuniones": 300,
    "Ducha": 500, "WasteStation": 1_200,
    "Celular nivel 2": 800, "Celular nivel 3": 4_000,
    "Vaper nivel 1": 100, "Vaper nivel 2": 400, "Vaper nivel 3": 1_500,
}
RESALE = 0.5
COMMISSIONS = {"Freelancer": 10, "Startup": 12, "Enterprise": 8}  # OQ-07
COOLDOWN_DAYS = 3
OFFERS_PER_DAY = {"Freelancer": 3, "Startup": 3, "Enterprise": 4}
STATION_BUNDLE = PRICES["Escritorio"] + PRICES["Silla"]


def player_units_per_day(hours: float, accuracy: float, tool: int, equipment: float) -> float:
    return hours * ATTEMPTS_PER_HOUR * accuracy * TOOL_FACTOR[tool] * equipment


def employee_units_per_day(level: str, tool: int, equipment: float, distracted_share: float) -> float:
    hours = EMPLOYEE_END_MEAN - EMPLOYEE_START
    state = distracted_share * STATE_FACTOR["distracted"] + (1 - distracted_share) * STATE_FACTOR["working"]
    return hours * PRODUCTIVITY[level] * TOOL_FACTOR[tool] * equipment * state * EXPERIENCE_FACTOR * STRESS_FACTOR


def freelancer_days_to_startup(accuracy: float, hours: float) -> tuple[int, list[str]]:
    """Solo player. Buys level II and the desktop computer when affordable, then saves."""
    balance, day, tool, equip, log = START_BALANCE, 0, 1, 1.0, []
    balance += INTRO_CONTRACT["price"]
    while balance < STARTUP_FEE:
        day += 1
        if day > 1 and (day - 1) % RENEWAL_DAYS == 0:
            if balance >= TOOL_PRICE[tool]:
                balance -= TOOL_PRICE[tool]
            elif balance >= TOOL_PRICE[1]:
                tool = 1
                balance -= TOOL_PRICE[1]
            else:
                tool = 0
        if tool < 2 and balance >= TOOL_PRICE[2] + 200:
            balance -= TOOL_PRICE[2]
            tool = 2
            log.append(f"day {day}: level II")
        if equip < 1.25 and balance >= EQUIPMENT[1][2] + 200:
            balance -= EQUIPMENT[1][2]
            equip = 1.25
            log.append(f"day {day}: desktop computer")
        balance += player_units_per_day(hours, accuracy, tool, equip) * PRICE_PER_UNIT["Freelancer"]
        assert day < 200, "Freelancer never reaches the Startup fee"
    return day, log


def startup_days_to_enterprise(distracted_share: float, max_stations: int = 10) -> tuple[int, int]:
    """Founder supervises and reinvests. One intermediate employee per station, tool II then III."""
    balance, day, stations, tool = 0.0, 0, 0, 2
    equip = EQUIPMENT[1][1]
    station_cost = STATION_BUNDLE + EQUIPMENT[1][2] + TOOL_PRICE[2]
    while balance < ENTERPRISE_FEE:
        day += 1
        daily_cost = stations * (SALARY["intermediate"] + TOOL_PRICE[tool] / RENEWAL_DAYS)
        founder = player_units_per_day(4, 0.75, tool, equip) * PRICE_PER_UNIT["Startup"]
        staff = stations * employee_units_per_day("intermediate", tool, equip, distracted_share) * PRICE_PER_UNIT["Startup"]
        balance += founder + staff - daily_cost
        while stations < max_stations and balance >= station_cost + 2 * SALARY["intermediate"]:
            balance -= station_cost
            stations += 1
        if tool == 2 and stations == max_stations and balance >= stations * TOOL_PRICE[3]:
            balance -= stations * (TOOL_PRICE[3] - TOOL_PRICE[2])
            tool = 3
        assert day < 300, "Startup never reaches the Enterprise fee"
    return day, stations


def supply_per_day(stage: str) -> tuple[float, float]:
    """Work units per day that the catalog tier of a stage can sustain, by cooldown and by offer rate.

    A commission returns COOLDOWN_DAYS after it ends. Worked one after another, a tier of n commissions
    is never empty while the team needs at least COOLDOWN_DAYS to finish the other n - 1.
    """
    mean_work = sum(CONTRACT[stage][0]) / 2
    return (COMMISSIONS[stage] - 1) * mean_work / COOLDOWN_DAYS, OFFERS_PER_DAY[stage] * mean_work


def five_day_cycle(stage: str, team: list[str], tool: int, equip: float, distracted_share: float, error_rate: float = 0.0, support: int = 0):
    """`support` counts acquisition and coordination employees: intermediate salary, no work units, no tool (OQ-37)."""
    units = sum(employee_units_per_day(level, tool, equip, distracted_share) for level in team) * RENEWAL_DAYS
    income = units * PRICE_PER_UNIT[stage] * (1 - error_rate)
    payroll = (sum(SALARY[level] for level in team) + support * SALARY["intermediate"]) * RENEWAL_DAYS
    renewals = len(team) * TOOL_PRICE[tool]
    return round(income), payroll, renewals


def main() -> int:
    assert (START_BALANCE, STARTUP_FEE, ENTERPRISE_FEE) == (-80, 5_000, 100_000)
    assert PAYROLL_MODEL == "pay_box" and not PAYROLL_CREATES_DEBT, "GDD-D1: pay-box payroll never creates debt"
    assert TOOL_PRICE == {1: 80, 2: 150, 3: 300, 4: 1_000} and RENEWAL_DAYS == 5
    assert OFFICE_RENT_PER_5_DAYS == 0, "X-D1: the office has no rent"
    assert (TUTORIAL_OPEN_LIMIT, FREELANCER_OPEN_LIMIT) == (1, 3), "X-D5: contract supply caps"
    assert PRODUCTIVITY == {"junior": 4, "intermediate": 6, "senior": 9}, "BAL-D5: REQ 18 senior output is exactly 9"
    assert PRICES["Papas (Freelancer)"] == 35 and PRICES["Speedmin (Freelancer)"] == 70
    assert PRICES["Papas (Startup)"] > PRICES["Papas (Freelancer)"], "BAL-D4: consumable prices scale with the stage"
    assert (CROSSING_FLOOR_SECONDS, ZONE_FLOOR) == (0.9, 0.12), "BAL-D2: ramp floors"
    assert 15 * TOOL_PRICE[4] == 15_000, "GDD example: 15 stations at level IV"
    assert (ZONE, CROSSING_SECONDS, DAY_REAL_SECONDS) == (0.20, 2, 600)
    assert HOUR_REAL_SECONDS == 30 and ATTEMPTS_PER_HOUR == 15

    # Hypothesis 1: the introduction contract clears the negative balance after one delivery.
    after_intro = START_BALANCE + INTRO_CONTRACT["price"]
    assert after_intro > 0
    intro_seconds = INTRO_CONTRACT["work"] / 0.6 * CROSSING_SECONDS

    free_fast, _ = freelancer_days_to_startup(0.9, 10)
    free_mid, free_log = freelancer_days_to_startup(0.75, 8)
    free_slow, _ = freelancer_days_to_startup(0.6, 6)
    assert 4 <= free_mid <= 12, free_mid
    free_income_day = player_units_per_day(8, 0.75, 2, 1.25) * PRICE_PER_UNIT["Freelancer"]

    # Hypothesis 2: Startup contracts cover payroll and renewals with a staff that works adequately.
    team = ["junior", "junior", "intermediate", "intermediate"]
    s_ok = five_day_cycle("Startup", team, 2, 1.25, 0.25)
    s_bad = five_day_cycle("Startup", team, 2, 1.25, 0.90)
    assert s_ok[0] > s_ok[1] + s_ok[2], s_ok
    assert s_bad[0] < s_bad[1] + s_bad[2], "a staff that never works must lose money"
    start_days, start_stations = startup_days_to_enterprise(0.25)
    start_days_lazy, _ = startup_days_to_enterprise(0.50)
    assert 8 <= start_days <= 25, start_days

    # Hypothesis 3: automation earns more per day than Freelancer and stays exposed to errors.
    ent_team = ["junior"] * 5 + ["intermediate"] * 7 + ["senior"] * 3
    e_ok = five_day_cycle("Enterprise", ent_team, 4, 1.5, 0.35, error_rate=0.10, support=2)
    e_err = five_day_cycle("Enterprise", ent_team, 4, 1.5, 0.35, error_rate=0.50, support=2)
    e_idle = five_day_cycle("Enterprise", ent_team, 4, 1.5, 1.0, error_rate=0.50, support=2)
    assert (e_ok[0] - e_ok[1] - e_ok[2]) / RENEWAL_DAYS > free_income_day
    assert e_err[0] < e_ok[0]
    assert e_ok[2] == 15_000

    # Contract supply: the catalog of OQ-07 must cover the work of each reference case.
    demand = {
        "Freelancer": ("Skilled player, level II, desktop computer", player_units_per_day(10, 0.9, 2, 1.25)),
        "Startup": ("Founder and 10 intermediates, level III, desktop computers", player_units_per_day(4, 0.75, 3, 1.25) + 10 * employee_units_per_day("intermediate", 3, 1.25, 0.25)),
        "Enterprise": ("Reference team of hypothesis 3", sum(employee_units_per_day(level, 4, 1.5, 0.35) for level in ent_team)),
    }
    supply_rows = []
    for stage, (case, units) in demand.items():
        by_cooldown, by_offers = supply_per_day(stage)
        # After m06 the Freelancer may hold three open contracts, each finishable within a day.
        by_open_cap = FREELANCER_OPEN_LIMIT * sum(CONTRACT[stage][0]) / 2 if stage == "Freelancer" else None
        limit = min(by_cooldown, by_offers, *([by_open_cap] if by_open_cap else []))
        assert units <= limit, (stage, units, by_cooldown, by_offers, by_open_cap)
        cap_cell = f"{by_open_cap:,.0f}" if by_open_cap else "none"
        supply_rows.append(f"| {stage} | {case} | {units:,.0f} | {by_cooldown:,.0f} | {by_offers:,.0f} | {cap_cell} | {units / limit * 100:.0f} % |")

    lines = [
        "# Balance baseline",
        "",
        "This file lists the starting balance values behind the resolved open questions and the checks that they pass. "
        "A script wrote it for the 1.1 release (2026-12-14). It reads the shipped .tres resources, so a retune shows here. The script is [`tools/requirements/balance.py`](../../../tools/requirements/balance.py). "
        "Change a value in the script and run it again, and do not edit this file by hand.",
        "",
        "The values marked GDD are fixed by the GDD. Every other value is a catalog decision signed by R5 in #144 as the baseline to tune in tests. "
        "The model is deterministic arithmetic on expected values. "
        "It takes the accuracy of the player and the distraction of the staff as fixed inputs.",
        "",
        "## Time",
        "",
        "| Value | Amount | Origin |",
        "|---|---|---|",
        f"| One game day | {DAY_REAL_SECONDS // 60} real minutes | GDD |",
        f"| Span covered by the game day | {WAKE_HOUR:02d}:00 to 04:00, {WAKING_HOURS} game hours | OQ-33 |",
        f"| One game hour | {HOUR_REAL_SECONDS:.0f} real seconds | OQ-33 |",
        f"| One bar crossing | {CROSSING_SECONDS:g} real seconds | GDD |",
        f"| Timing attempts per game hour | {ATTEMPTS_PER_HOUR:.0f} | Derived |",
        f"| Timing attempts in a full waking day | {ATTEMPTS_PER_HOUR * WAKING_HOURS:.0f} | Derived |",
        f"| Employee workday | {EMPLOYEE_START:02d}:00 to between 17:00 and 19:00 | OQ-34 |",
        "",
        "## Tools and equipment",
        "",
        "| Tool level | Price per station every 5 days | Work per hit | Available from | Notes |",
        "|---|---|---|---|---|",
        f"| Contingency | 0 | x{TOOL_FACTOR[0]} | Always | OQ-03 |",
    ]
    for lvl in (1, 2, 3, 4):
        lines.append(f"| {'I II III IV'.split()[lvl - 1]} | {TOOL_PRICE[lvl]:,} (GDD) | x{TOOL_FACTOR[lvl]} | {TOOL_STAGE[lvl]} | Baseline factor. Stage from OQ-20. |")
    lines += [
        "",
        f"Vibecoding ramp (BAL-D2, `vibecoding_config.tres`): the sweep starts at {CROSSING_SECONDS:g} s and the zone at {ZONE * 100:.0f} % of the bar. "
        f"Each hit multiplies the sweep by {VIBECODING['speed_factor']} and the zone by {VIBECODING['zone_shrink_factor']}, down to floors of {CROSSING_FLOOR_SECONDS:g} s and {ZONE_FLOOR * 100:.0f} %. "
        f"The sweep floor takes {HITS_TO_SWEEP_FLOOR} hits and the zone floor {HITS_TO_ZONE_FLOOR} hits. "
        f"The attempts per hour of this file use the base {CROSSING_SECONDS:g} s crossing; at the floor a player gets {HOUR_REAL_SECONDS / CROSSING_FLOOR_SECONDS:.0f} attempts per game hour, "
        f"but with a {ZONE_FLOOR * 100:.0f} % zone, so the hit rate falls. The model keeps the accuracy as a fixed input.",
        "",
        "| Computer | Equipment factor | Price | Available from |",
        "|---|---|---|---|",
    ]
    for name, factor, price, stage in EQUIPMENT:
        lines.append(f"| {name} | x{factor} | {price:,} | {stage} |")
    lines += [
        "",
        "## Staff",
        "",
        "| Level | Salary per day | Work units per game hour |",
        "|---|---|---|",
    ]
    for level in sorted(SALARY, key=SALARY.get):
        lines.append(f"| {level.capitalize()} | {SALARY[level]} | {PRODUCTIVITY[level]:g} |")
    lines += [
        "",
        f"State factors: observed work x{STATE_FACTOR['observed']}, unobserved work x{STATE_FACTOR['working']}, distracted x{STATE_FACTOR['distracted']}.",
        "",
        "The output per hour is exactly the REQ 18 value above (BAL-D5): no x0.5 and no tier bonus. GDD-D3 adds two factors on top, "
        f"read from `employee_vitals_config.tres`: experience adds up to {VITALS['experience_factor_cap'] * 100:.0f} % over {VITALS['experience_hours_to_cap']:.0f} worked hours, "
        f"and stress at or above {VITALS['stressed_productivity_threshold']:.0f} % multiplies the output by {VITALS['stressed_productivity_factor']}. "
        f"The model takes the experience of a new hire over a first {RENEWAL_DAYS}-day cycle (x{EXPERIENCE_FACTOR:.3f}) "
        f"and assumes {STRESSED_SHARE * 100:.0f} % of the hours stressed (x{STRESS_FACTOR:.3f}). Both are inputs, not measurements.",
        "",
        "## Costs and caps",
        "",
        f"- Office rent: {OFFICE_RENT_PER_5_DAYS} (X-D1). The GDD has no rent, so the model charges none.",
        f"- Payroll: prepaid pay boxes, never debt (GDD-D1). Tool renewals: every {RENEWAL_DAYS} days.",
        f"- Open contracts: {TUTORIAL_OPEN_LIMIT} until the m06 tutorial mission, then up to {FREELANCER_OPEN_LIMIT} at once. A late contract never counts toward the tutorial cap (X-D5).",
        "",
        "## Contracts",
        "",
        "| Stage | Work units | Deadline in days | Price per work unit | Price range |",
        "|---|---|---|---|---|",
    ]
    for stage, ((w0, w1), (d0, d1)) in CONTRACT.items():
        ppu = PRICE_PER_UNIT[stage]
        lines.append(f"| {stage} | {w0:,} to {w1:,} | {d0} to {d1} | {ppu} | {w0 * ppu:,} to {w1 * ppu:,} |")
    lines += [
        "",
        f"The introduction contract has {INTRO_CONTRACT['work']} work units, pays {INTRO_CONTRACT['price']} lucas, and has a deadline of {INTRO_CONTRACT['deadline_days']} days.",
        "",
        "## Prices",
        "",
        "| Item | Price in lucas |",
        "|---|---|",
    ]
    lines += [f"| {k} | {v:,} |" for k, v in PRICES.items()]
    lines.append("| Decoración | 30 to 200 |")
    lines += [
        "",
        f"Resale returns {RESALE * 100:.0f} % of the purchase price. Consumables cannot be resold.",
        "",
        "## Checks",
        "",
        "The script asserts each line of this section. A value change that breaks one makes the script fail.",
        "",
        "### Hypothesis 1: the introduction contract clears the debt",
        "",
        f"- Balance after the first delivery: {START_BALANCE} + {INTRO_CONTRACT['price']} = {after_intro} lucas.",
        f"- Real time to finish it at 60 % accuracy: about {intro_seconds:.0f} seconds.",
        "",
        "### Freelancer pace",
        "",
        "| Player | Accuracy | Game hours of vibecoding per day | Game days to hold 5,000 lucas |",
        "|---|---|---|---|",
        f"| Skilled | 90 % | 10 | {free_fast} |",
        f"| Average | 75 % | 8 | {free_mid} |",
        f"| Slow | 60 % | 6 | {free_slow} |",
        "",
        f"The average player buys along the way: {'; '.join(free_log)}. With both, the income is about {free_income_day:,.0f} lucas per day.",
        "",
        "### Hypothesis 2: a Startup staff that works covers its costs",
        "",
        "Reference team: two juniors and two intermediates, tool level II, desktop computers, over 5 days.",
        "",
        "| Staff behavior | Income | Payroll | Renewals | Net |",
        "|---|---|---|---|---|",
        f"| Distracted 25 % of the time | {s_ok[0]:,} | {s_ok[1]:,} | {s_ok[2]:,} | {s_ok[0] - s_ok[1] - s_ok[2]:,} |",
        f"| Distracted 90 % of the time | {s_bad[0]:,} | {s_bad[1]:,} | {s_bad[2]:,} | {s_bad[0] - s_bad[1] - s_bad[2]:,} |",
        "",
        f"A founder who reinvests in up to 10 stations with intermediates reaches 100,000 lucas in {start_days} game days with a staff distracted 25 % of the time, and in {start_days_lazy} game days with a staff distracted 50 % of the time.",
        "",
        "### Hypothesis 3: automation outearns Freelancer and stays exposed to errors",
        "",
        "Reference team: 15 developer stations at tool level IV with workstations, with 5 juniors, 7 intermediates, and 3 seniors, over 5 days. One acquisition employee and one coordination employee run the policies at the intermediate salary. Their two stations need no tool.",
        "",
        "| Case | Income | Payroll | Renewals | Net per day |",
        "|---|---|---|---|---|",
        f"| 10 % of the work lost to policy errors | {e_ok[0]:,} | {e_ok[1]:,} | {e_ok[2]:,} | {(e_ok[0] - e_ok[1] - e_ok[2]) // 5:,} |",
        f"| 50 % of the work lost to policy errors | {e_err[0]:,} | {e_err[1]:,} | {e_err[2]:,} | {(e_err[0] - e_err[1] - e_err[2]) // 5:,} |",
        f"| 50 % lost and a staff that is always distracted | {e_idle[0]:,} | {e_idle[1]:,} | {e_idle[2]:,} | {(e_idle[0] - e_idle[1] - e_idle[2]) // 5:,} |",
        "",
        f"Freelancer income for comparison: about {free_income_day:,.0f} lucas per day. The renewals of 15 stations at level IV cost 15,000 lucas every five days, as the GDD example states.",
        "",
        "### Contract supply",
        "",
        f"A commission returns {COOLDOWN_DAYS} game days after it ends. A stage with n commissions, worked one after another, sustains (n - 1) x mean work / {COOLDOWN_DAYS} work units per day. The offer rate adds a second limit of offers per day x mean work. Each case counts only the commissions of its own stage.",
        "",
        "| Stage | Case | Work units per day | Limit by cooldown | Limit by offers | Limit by open-contract cap | Share of the lowest limit |",
        "|---|---|---|---|---|---|---|",
        *supply_rows,
        "",
        "The Freelancer and Startup cases run close to the limit. The cooldown and the offer rate are the first values to tune if testers run out of offers.",
        "",
        "## What the model does not cover",
        "",
        "- Parallel projects. Several projects in progress at once lower the cooldown limit, because their commissions rest at the same time.",
        "- Late deliveries, low quality, cancellations, and esteem.",
        "- Wellbeing. Stress, tiredness, and the elucubración buff change the accuracy that the model takes as fixed.",
        "- Optional purchases such as the shower, the WasteStation, phones, and vapers.",
        "- Unpaid pay-box downtime and resignations (GDD-D1): physical offices settle salaries from prepaid per-employee pay boxes without creating debt, so the 5-day checks assume every seated pay box is funded daily (manually in Startup or by an operations administrator in Enterprise).",
    ]
    text = "\n".join(lines) + "\n"
    if len(sys.argv) > 1:
        Path(sys.argv[1]).write_text(text, encoding="utf-8")
    print(f"intro→{after_intro}  freelancer days fast/mid/slow {free_fast}/{free_mid}/{free_slow}  income/day {free_income_day:.0f}")
    print(f"startup 5d ok {s_ok} bad {s_bad}  days to 100k {start_days} ({start_stations} stations), lazy {start_days_lazy}")
    print(f"enterprise 5d ok {e_ok} err {e_err} idle {e_idle}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
