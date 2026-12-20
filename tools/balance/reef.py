"""M12 input evidence. Wings are independent dives, the city and the king
are two consecutive legs on one recorded dive in the campaign model."""
import json
import re

NAMES = ["盐藻牧场","熔瓷窑港","千门沉城","负城巨螯"]
CHOICES = [["软藻","刺种"],["釉镜","鸣腔"],["救潮灵","取王印"],["蜕壳放生","破核取材"]]
DEPTHS = [112,125,139,153]
STRATEGIES = {"normal":[0,0,0,0], "kitchen":[1,-1,0,1], "active":[-1,1,1,0], "relic":[1,1,1,1]}
YIELDS = [
    [{"crystal":2,"chip":1,"eel":3},{"crystal":2,"chip":1,"spice":4}],
    [{"crystal":2,"chip":1,"cap":3},{"crystal":2,"chip":1,"meat":3}],
    [{"pearls":2,"yeast":2},{"relic":2,"crystal":2}],
    [{"cinder":2,"yeast":3},{"carapace":1,"chip":2}]]
LEG = r"^Reef leg (\d+) · day (\d+) · approach ([\d.]+) · active ([\d.]+) · hp (\d+) · air ([\d.]+)$"
AWARD = r"^Reef (\d+) · (.*?) · day (\d+) · choice ([01]) · (\{.*\})$"
GEAR = r"^Reef kit · day (\d+) · fit (\[.*\]) · paid (\{.*\})$"


def verify(name,log,times,route):
    stages = [t for t in times if int(t[0])>=21]
    legs = re.findall(LEG,log,re.M)
    rewards = re.findall(AWARD,log,re.M)
    bench = re.findall(GEAR,log,re.M)
    if name not in STRATEGIES:
        assert not any((legs,stages,bench,rewards))
        return times
    for join in re.finditer(r"^REEF RESUME (\d+) · day (\d+) · (\w+)$",log,re.M):
        previous = log[:join.start()]
        assert f"REEF CHECKPOINT {join[1]} · {join[3]}" in previous
        assert f"REEF MORNING {join[1]} · day {join[2]} ·" in previous
    picks = STRATEGIES[name]
    plan = [i for i,pick in enumerate(picks) if pick>=0]
    assert [int(t[0]) for t in legs]==plan
    assert [int(t[0])-1 for t in rewards]==plan
    assert [int(t[0])-21 for t in stages]==plan[:-1]
    assert [r["goal"]-221 for r in route["rows"] if r["goal"]>=221]==plan[:-1]
    assert len(bench)==1
    day,gear,bill = bench[0]
    assert json.loads(gear)==picks[:2] and int(day)==int(stages[-1][1])
    cost = {k:n for i,(k,n) in enumerate([("crystal",2),("chip",1)]) if picks[i]>=0}
    assert json.loads(bill.replace('&"','"'))==cost
    route["reefKit"] = dict(day=int(day),pair=picks[:2],cost=cost)
    for leg,receipt in zip(legs,rewards):
        index,day,approach,active,hp,air = leg
        i=int(index)
        row=route["rows"][int(day)-1]
        assert row["goal"]==221+min(i,2) and row["port"]==8
        assert receipt[1]==NAMES[i] and day==receipt[2] and int(receipt[3])==picks[i]
        assert json.loads(receipt[4].replace('&"','"'))==YIELDS[i][picks[i]]
        assert min(float(approach),float(active),int(hp),float(air))>0
        row.setdefault("reef",[]).append(dict(index=i,site=NAMES[i],depth=DEPTHS[i],choice=picks[i],
                          approach=float(approach),active=float(active),hp=int(hp),air=float(air)))
    for n,day,approach,active in stages:
        i=int(n)-21
        row=route["rows"][int(day)-1]
        assert [r["index"] for r in row["reef"]]==([2,3] if i==2 else [i])
        assert row["goal"]==221+i and row["hp"]==row["reef"][-1]["hp"]
        for k,total in [("approach",approach),("active",active)]:
            assert abs(sum(leg[k] for leg in row["reef"])-float(total))<.003
        assert abs(float(approach)+float(active)-row["dive"])<.052
        row.update(site=" + ".join(leg["site"] for leg in row["reef"]),approach=float(approach),
                   active=float(active),choice=" · ".join(CHOICES[leg["index"]][leg["choice"]] for leg in row["reef"]))
    return [t for t in times if int(t[0])<21]


def samples(data,evidence):
    assert [p["seed"] for p in evidence["planets"]]==[p["seed"] for p in data["maps"]]
    assert len(evidence["planets"])==35
    for world in evidence["planets"]:
        assert len(world["forms"])==4 and set(world["forms"])<={0,1}
        assert world["king"]-world["city"]==14 and world["king"]+7<=world["bed"]
    # The ordinary pilot visited both workshops. Keep city -> guardian
    # within one dive; a guardian fixture's entire descent is never added.
    story = [x for row in data["routes"]["normal"]["rows"] for x in row.get("reef",())]
    assert [x["index"] for x in story]==list(range(4))
    evidence["trials"] = []
    for i,other in enumerate(evidence["alt"]):
        assert other["seed"]==51 and other["active"]>0
        if i==3:
            other["approach"]=story[i]["approach"]
        assert other["approach"]>0
        evidence["trials"].append([dict(seed=42,approach=story[i]["approach"],active=story[i]["active"]),other])
    assert len(evidence.pop("alt"))==4
    assert len(evidence["mobile"])==9 and len(evidence["fixed"])==27
    for x in evidence["fixed"]:
        assert x["primary"]>0 and x["shots"]==4 and 0<=x["extra"]<=48
    for x in evidence["mobile"]:
        assert x["kills"]==5 and x["hp_removed"]==270 and x["frames"]>0
    data["harbor"]=dict(names=NAMES,choices=CHOICES,**evidence)
