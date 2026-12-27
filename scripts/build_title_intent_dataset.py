#!/usr/bin/env python3
"""Build a small bootstrap dataset for the CoreML title-intent classifier.

The titles are real Bilibili titles from the eight local snapshots. Labels are
weak/bootstrap labels from transparent keyword patterns. They are useful for a
course MVP classifier and are NOT human ground truth, so any reported accuracy
is accuracy against these bootstrap labels, not human agreement.

Output: repo/data/title_intent_training.json
"""

from __future__ import annotations

import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SEED = ROOT / "app" / "TopicRadar" / "Resources" / "seed_bundle.json"
OUT = ROOT / "data" / "title_intent_training.json"

RULES = {
    "教程攻略": ["教程", "攻略", "教学", "指南", "手把手", "教你", "入门", "方法", "技巧", "零基础", "学会", "怎么", "如何"],
    "测评避坑": ["实测", "测评", "评测", "开箱", "体验", "避坑", "踩雷", "值得买", "值不值", "上手"],
    "清单盘点": ["盘点", "合集", "清单", "推荐", "排行榜", "TOP", "Top", "top", "榜单", "年度"],
    "对比反差": ["对比", "VS", "vs", "还是", "反差", "竟然", "居然", "没想到", "反而"],
    "情绪故事": ["终于", "崩溃", "治愈", "泪目", "回忆", "经历", "故事", "告别", "陪伴", "人生", "青春", "成长"],
    "新闻吃瓜": ["官宣", "爆料", "消息", "回应", "宣布", "发布会", "热搜", "突发", "疑似", "承认", "否认", "新闻", "通报", "被曝", "涉嫌", "正式上线", "定档", "预告", "快讯"],
}


def main() -> None:
    data = json.loads(SEED.read_text(encoding="utf-8"))
    titles = []
    seen = set()
    for snapshot in data["snapshots"]:
        for item in snapshot["items"]:
            title = item["title"].strip()
            if title not in seen and 6 <= len(title) <= 100:
                seen.add(title)
                titles.append(title)

    pools: dict[str, list[tuple[int, str]]] = defaultdict(list)
    for title in titles:
        scores = {label: sum(title.count(word) for word in words) for label, words in RULES.items()}
        best = max(scores.values())
        if best <= 0:
            continue
        # Stable priority order for ties (dict insertion order).
        label = next(label for label, value in scores.items() if value == best)
        pools[label].append((best, title))

    rows = []
    for label in RULES:
        candidates = sorted(pools[label], key=lambda pair: (-pair[0], pair[1]))
        chosen = candidates[:40]
        for _, title in chosen:
            rows.append({"text": title, "label": label})
        print(f"{label}: {len(chosen)} (available {len(pools[label])})")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)} with {len(rows)} rows")
    from collections import Counter
    print("class balance:", Counter(row["label"] for row in rows))


if __name__ == "__main__":
    main()
