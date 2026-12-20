"""Verify M11 ecology receipts against the field, service and equipment logs."""
import re

NAMES = ["菇伞苗圃", "飞鳍洄湾", "浮鲸葬谷", "冠羽猎场"]
DISH = ["灯伞冷萃", "飞鳍手卷", "鲸霜冻", "冠羽火盏"]
EXTRA = [18, 28, 40, 52]
PORT = [0, 3, 7, 12]
DEPTH = [16, 38, 79, 104]
PICKS = {"normal": {1:0, 2:0, 3:0, 4:0}, "kitchen": {1:1, 2:1, 3:1, 4:1},
         "active": {3:1, 4:0}, "relic": {1:0, 2:1}}


def reconcile(name, log, times, route):
    rows = route["rows"]
    receipts = re.findall(r"^Wild (\d+) · (.+?) · day (\d+) · choice ([01]) ·", log, re.M)
    dishes = re.findall(r"^Tasting (\d+) · (.+?) · day (\d+) · extra (\d+)$", log, re.M)
    fields = [t for t in times if int(t[0]) >= 11]
    expected = PICKS.get(name, {})
    assert [int(t[0])-10 for t in fields] == list(expected)
    assert [(int(m[0]),int(m[3])) for m in receipts] == list(expected.items())
    assert [r["goal"]-210 for r in rows if 211<=r["goal"]<=214] == list(expected)
    delivered = []
    for (_, day, approach, active), (n, title, landed, choice) in zip(fields, receipts):
        i, day = int(n)-1, int(day)
        row = rows[day-1]
        assert int(landed)==day and row["goal"]==211+i and title==NAMES[i]
        assert row["port"] == PORT[i] and min(float(approach), float(active), row["hp"])>0
        assert abs(float(approach)+float(active)-row["dive"])<.052
        row.update(site=title, approach=float(approach), active=float(active), choice=int(choice))
        if row["choice"]:
            delivered.append((n, DISH[i], landed, str(EXTRA[i])))
            row["taste"] = EXTRA[i]
    assert dishes == delivered
    purchases = re.findall(r"^Gear (jet|mask) · rank (\d+) · day (\d+) · cost .* · balance (\d+)$", log, re.M)
    route["gear"] = [dict(id=k, rank=int(r), day=int(d), balance=int(b)) for k,r,d,b in purchases]
    for part in ("jet","mask"):
        ranks = [g["rank"] for g in route["gear"] if g["id"]==part]
        assert ranks == list(range(1,len(ranks)+1))
        if name in PICKS:
            assert ranks == [1,2,3], (name, part, ranks)
    return [t for t in times if int(t[0])<11]


def attach_samples(data, samples):
    """Use one replay per variant, irrespective of which branches a route skips."""
    assert [v["seed"] for v in samples["planets"]] == [m["seed"] for m in data["maps"]]
    for v in samples["planets"]:
        assert len(v["forms"])==4 and all(0<=j<3 for j in v["forms"])
    samples["names"] = NAMES
    trials = []
    for i, title in enumerate(NAMES):
        row = next(r for r in data["routes"]["normal"]["rows"] if r.get("site")==title)
        forms = [dict(seed=42, approach=row["approach"], active=row["active"]), *samples["trials"][i]]
        assert len(forms)==3 and forms[1]["seed"]==51
        for observed in forms:
            observed.update(depth=DEPTH[i])
            assert min(observed.values())>0
        trials.append(forms)
    samples["trials"] = trials
    data["ecology"] = samples
