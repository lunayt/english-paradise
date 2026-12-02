# -*- coding: utf-8 -*-
"""从 B 站公开搜索接口抓取候选视频，生成内容清单草稿（开发辅助脚本，不参与 App 打包）。

用法：
    python fetch_bilibili_seed.py > seed.json

说明：
- 仅使用 B 站公开 web 接口，无需登录；
- 结果需要人工复核（版权 / 适用年级 / 是否允许外站嵌入）；
- App 运行时不会调用该脚本，内容清单是离线 JSON。
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request

UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/124.0 Safari/537.36")
HEADERS = {"User-Agent": UA, "Referer": "https://www.bilibili.com/"}

# keyword -> (category, grades, 期望条数)
QUERIES = [
    ("penelope 蓝色小考拉 英语", "animation", [1, 2, 3], 1),
    ("小猪佩奇 英语版 第一季", "animation", [1, 2, 3], 1),
    ("alphablocks 字母积木 英语", "animation", [2, 3, 4], 1),
    ("numberblocks 数字积木 英语", "animation", [2, 3, 4], 1),
    ("big muzzy 英语启蒙", "animation", [3, 4, 5], 1),
    ("super simple songs 英语儿歌", "song", [1, 2], 2),
    ("english songs for kids 英文儿歌", "song", [1, 2, 3], 1),
    ("we sing 英语儿歌", "song", [1, 2], 1),
    ("好饿的毛毛虫 英文绘本 朗读", "picturebook", [1, 2], 1),
    ("廖彩杏 英文绘本 音频", "picturebook", [1, 2, 3], 1),
    ("牛津树 英语 分级阅读 朗读", "picturebook", [2, 3, 4], 1),
    ("海尼曼 英语分级读物", "picturebook", [1, 2, 3], 1),
    ("人教版 pep 英语 三年级上册", "textbook", [3], 1),
    ("人教版 pep 英语 四年级上册", "textbook", [4], 1),
    ("人教版 pep 英语 五年级上册", "textbook", [5], 1),
    ("新版 人教版 英语 三年级上册 2024", "textbook", [3], 1),
    ("牛津自然拼读 oxford phonics world", "textbook", [1, 2, 3], 1),
    ("亲子英语 启蒙 跟读 日常口语", "parentchild", [1, 2, 3], 2),
    ("英语启蒙 磨耳朵 跟读", "parentchild", [2, 3, 4], 1),
]


def http_json(url):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as resp:
        raw = resp.read()
    return json.loads(raw.decode("utf-8"))


def search(keyword):
    q = urllib.parse.quote(keyword)
    url = ("https://api.bilibili.com/x/web-interface/wbi/search/type"
           f"?search_type=video&keyword={q}&order=click&page=1")
    data = http_json(url)
    return (data.get("data") or {}).get("result") or []


def video_detail(bvid):
    url = f"https://api.bilibili.com/x/web-interface/view?bvid={bvid}"
    data = http_json(url)
    return data.get("data") or {}


def clean_title(title):
    title = re.sub(r"<[^>]+>", "", title or "")
    return title.replace("&quot;", '"').strip()


def pick(items, need):
    picked, seen = [], set()
    for it in items:
        bvid = it.get("bvid")
        if not bvid or bvid in seen:
            continue
        # 过滤预告片 / 过短内容
        dur = it.get("duration") or "0:0"
        try:
            parts = [int(x) for x in str(dur).split(":")]
            sec = parts[-1] + (parts[-2] * 60 if len(parts) > 1 else 0)
        except ValueError:
            continue
        if sec < 60:
            continue
        seen.add(bvid)
        picked.append(bvid)
        if len(picked) >= need:
            break
    return picked


def main():
    out = []
    for keyword, category, grades, need in QUERIES:
        try:
            results = search(keyword)
        except Exception as exc:  # 网络异常时跳过，不阻断整体
            print(f"[warn] 搜索失败: {keyword}: {exc}", file=sys.stderr)
            continue
        for bvid in pick(results, need):
            try:
                d = video_detail(bvid)
            except Exception as exc:
                print(f"[warn] 详情失败: {bvid}: {exc}", file=sys.stderr)
                continue
            out.append({
                "id": f"{category}_{bvid[-6:].lower()}",
                "title": clean_title(d.get("title")),
                "category": category,
                "grades": grades,
                "url": f"https://www.bilibili.com/video/{bvid}",
                "cover": (d.get("pic") or "").replace("http://", "https://"),
                "duration": int(d.get("duration") or 0),
                "tags": [keyword],
                "_bvid": bvid,
                "_view": d.get("stat", {}).get("view"),
                "_episodes": d.get("videos"),
            })
            time.sleep(0.4)
    # 固定以 UTF-8 写入，避免 Windows 控制台默认 GBK 造成乱码
    with open("tools/seed_raw.json", "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=2)
    print(f"wrote {len(out)} items -> tools/seed_raw.json")


if __name__ == "__main__":
    main()
