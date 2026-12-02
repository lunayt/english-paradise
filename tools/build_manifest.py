# -*- coding: utf-8 -*-
"""生成 assets/data/content_manifest.json（开发辅助脚本，不参与 App 打包）。

- 从 B 站 view 接口补齐封面 / 时长 / 分P数；
- 人工策划标题、学习阶段、年级、标签、亲子任务；
- 输出固定 UTF-8 的清单文件。

阶段说明：
- stages: ["enlightenment"] 启蒙阶段（0–3 岁）
- stages: ["kindergarten"]  幼儿园阶段（3–6 岁）
- grades: [1..5]            小学 1–5 年级（旧字段，继续兼容）

用法：python tools/build_manifest.py
"""
import json
import time
import urllib.request

UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/124.0 Safari/537.36")
HEADERS = {"User-Agent": UA, "Referer": "https://www.bilibili.com/"}

ENLIGHTENMENT = "enlightenment"
KINDERGARTEN = "kindergarten"

# (id, title, category, grades, url, tags, 额外字段)
CURATED = [
    # ---------------- 儿歌 ----------------
    ("song_sss", "Super Simple Songs｜经典英文儿歌（142 集）", "song", [1, 2],
     "https://www.bilibili.com/video/BV1Q5iwB7Evd",
     ["儿歌", "磨耳朵", "韵律"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("song_abc", "26 个字母歌｜A–Z 双语完整版", "song", [1, 2],
     "https://www.bilibili.com/video/BV1hqZxBKED4",
     ["字母歌", "自然拼读", "双语"],
     {"stages": [KINDERGARTEN]}),
    ("song_cocomelon", "CoComelon｜英文儿歌动画合集", "song", [1, 2],
     "https://www.bilibili.com/video/BV1AgouY7EFE",
     ["儿歌", "动画", "启蒙"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("song_hello", "Hello Hello｜幼儿英语问候儿歌", "song", [1],
     "https://www.bilibili.com/video/BV1PKdFByE2P",
     ["问候语", "跟唱", "儿歌"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("song_phonics", "Phonics Song｜自然拼读字母歌", "song", [1, 2, 3],
     "https://www.bilibili.com/video/BV1sQ4y1X73F",
     ["自然拼读", "字母音", "儿歌"],
     {"stages": [KINDERGARTEN]}),
    ("song_mothergoose", "鹅妈妈童谣 Mother Goose｜英文经典童谣", "song", [],
     "https://www.bilibili.com/video/BV1tP411M7ie",
     ["童谣", "磨耳朵", "经典"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("song_lullaby", "英文哄睡儿歌｜ABC 字母歌 + 摇篮曲（1 小时）", "song", [],
     "https://www.bilibili.com/video/BV1EMUNBAEb9",
     ["睡前", "哄睡", "磨耳朵"],
     {"stages": [ENLIGHTENMENT]}),
    ("song_shapes", "形状与颜色英文儿歌合集｜Nursery Rhymes", "song", [],
     "https://www.bilibili.com/video/BV1RN7Y6fEAZ",
     ["形状", "颜色", "儿歌"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),

    # ---------------- 动画 ----------------
    ("anim_penelope", "蓝色小考拉 Penelope｜英语启蒙动画（54 集）", "animation", [1, 2, 3],
     "https://b23.tv/TNBe0K7",
     ["英语启蒙", "日常动作", "中英字幕"],
     {"episodes": 54, "meta_bvid": "BV18S421A7Hx", "stages": [KINDERGARTEN]}),
    ("anim_peppa", "小猪佩奇 Peppa Pig S1E01｜Muddy Puddles 泥坑", "animation", [1, 2, 3],
     "https://www.bilibili.com/video/BV1yW411b7jB",
     ["动画", "英文字幕", "家庭生活"],
     {"stages": [KINDERGARTEN]}),
    ("anim_alphablocks", "Alphablocks 字母积木｜自然拼读动画", "animation", [2, 3, 4],
     "https://www.bilibili.com/video/BV1Av2oBUEGA",
     ["自然拼读", "字母音", "动画"],
     {"stages": [KINDERGARTEN]}),
    ("anim_bigmuzzy", "Big Muzzy｜BBC 经典英语启蒙动画（48 集）", "animation", [3, 4, 5],
     "https://www.bilibili.com/video/BV1ah411o7GN",
     ["经典动画", "句型", "慢速英语"], {"episodes": 48}),
    ("anim_caillou", "卡由 Caillou｜英语动画 1–5 季", "animation", [2, 3, 4],
     "https://www.bilibili.com/video/BV1jHq6YrEYY",
     ["动画", "英文字幕", "日常生活"],
     {"stages": [KINDERGARTEN]}),
    ("anim_didisday", "Didi's Day｜Didi 狗的一天（31 集）", "animation", [],
     "https://www.bilibili.com/video/BV1Vv41187JN",
     ["低幼启蒙", "日常表达", "中英字幕"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("anim_yakkadee", "Yakka Dee 雅克迪｜BBC 低幼开口动画", "animation", [],
     "https://www.bilibili.com/video/BV1rS411A7eW",
     ["BBC", "词汇启蒙", "开口说"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("anim_maisy", "小鼠波波 Maisy｜英文原版低幼动画", "animation", [],
     "https://www.bilibili.com/video/BV1dG411u7SF",
     ["Maisy", "低幼动画", "日常生活"],
     {"stages": [KINDERGARTEN]}),

    # ---------------- 绘本 ----------------
    ("book_caterpillar", "The Very Hungry Caterpillar｜好饿的毛毛虫", "picturebook", [1, 2],
     "https://www.bilibili.com/video/BV1tb4y1d7ge",
     ["绘本", "星期与数字", "Eric Carle"],
     {"stages": [KINDERGARTEN]}),
    ("book_brownbear", "Brown Bear, Brown Bear, What Do You See?", "picturebook", [1, 2],
     "https://www.bilibili.com/video/BV1Aq4y1j7Kj",
     ["绘本", "动物", "颜色"],
     {"stages": [KINDERGARTEN]}),
    ("book_liaocai", "廖彩杏英文绘本｜歌唱版（25 集）", "picturebook", [1, 2, 3],
     "https://www.bilibili.com/video/BV1mb4y1i7kp",
     ["绘本", "歌谣", "磨耳朵"],
     {"episodes": 25, "stages": [ENLIGHTENMENT, KINDERGARTEN]}),
    ("book_oxfordtree", "牛津树 Stage 1｜中英双语精读", "picturebook", [2, 3],
     "https://www.bilibili.com/video/BV1qW4y1M7tw",
     ["分级阅读", "牛津树", "亲子共读"],
     {"stages": [KINDERGARTEN]}),
    ("book_deerzoo", "Dear Zoo｜英文绘本朗读", "picturebook", [1, 2],
     "https://www.bilibili.com/video/BV19v411j7dV",
     ["绘本", "动物", "翻翻书"],
     {"stages": [KINDERGARTEN]}),
    ("book_raz", "RAZ AA 级｜真人唱读（50 集）", "picturebook", [1, 2],
     "https://www.bilibili.com/video/BV1XM411n7kU",
     ["分级阅读", "RAZ", "唱读"],
     {"episodes": 50, "stages": [KINDERGARTEN]}),
    ("book_42", "英文原版绘本朗读｜42 本精选", "picturebook", [3, 4, 5],
     "https://www.bilibili.com/video/BV1YA411n7Pz",
     ["绘本合集", "原版朗读", "睡前故事"], {"episodes": 42}),
    ("book_heinemann", "海尼曼 GK｜英语分级阅读开口神器", "picturebook", [1],
     "https://www.bilibili.com/video/BV1J2P5ekExp",
     ["分级阅读", "海尼曼", "GK"],
     {"stages": [KINDERGARTEN]}),
    ("book_pearson", "培生儿童英语分级阅读｜1–6 级", "picturebook", [1],
     "https://www.bilibili.com/video/BV1qA411i7yT",
     ["分级阅读", "培生", "亲子共读"],
     {"stages": [KINDERGARTEN]}),

    # ---------------- 教材 ----------------
    ("tb_pep1", "人教版新起点 一年级上册｜课文动画", "textbook", [1],
     "https://www.bilibili.com/video/BV1Fm4y1F7m6",
     ["课内同步", "人教新起点", "一年级"], {}),
    ("tb_waiyan2", "外研版（一起）二年级上册｜单词与课文动画", "textbook", [2],
     "https://www.bilibili.com/video/BV1Vs4y1h7XH",
     ["课内同步", "外研版", "二年级"], {}),
    ("tb_pep3", "人教版 PEP 三年级上册｜同步课文动画跟读", "textbook", [3],
     "https://www.bilibili.com/video/BV1bASRYPELz",
     ["课内同步", "PEP", "三年级"], {}),
    ("tb_pep4", "人教版 PEP 四年级上册｜同步精讲", "textbook", [4],
     "https://www.bilibili.com/video/BV1eJ41197Um",
     ["课内同步", "PEP", "四年级"], {}),
    ("tb_pep5", "人教版 PEP 五年级上册｜课文同步", "textbook", [5],
     "https://www.bilibili.com/video/BV1TZ4y14712",
     ["课内同步", "PEP", "五年级"], {}),
    ("tb_phonics4", "Oxford Phonics World 4｜牛津自然拼读", "textbook", [2, 3],
     "https://www.bilibili.com/video/BV1tDkoYWEkQ",
     ["自然拼读", "牛津", "拼读规则"], {}),
    ("tb_phonics1", "Oxford Phonics World｜牛津自然拼读全集", "textbook", [1, 2],
     "https://www.bilibili.com/video/BV1jQYSzqEbz",
     ["自然拼读", "牛津", "字母音"],
     {"stages": [KINDERGARTEN]}),
    ("tb_nce1", "新概念英语第一册｜听力跟读课", "textbook", [4, 5],
     "https://www.bilibili.com/video/BV1u51iYuEYE",
     ["经典教材", "听力跟读", "语法"], {}),

    # ---------------- 亲子互动 ----------------
    ("pc_qinghua", "清华幼儿英语语感启蒙｜1–4 年级磨耳朵", "parentchild", [1, 2, 3, 4],
     "https://www.bilibili.com/video/BV1UXq5YWEoT",
     ["亲子共学", "磨耳朵", "语感启蒙"],
     {"stages": [KINDERGARTEN],
      "task": "和孩子一起看 1 集，跟读 3 句日常问候并录音",
      "sentences": ["Good morning!", "How are you?", "I'm fine, thank you."]}),
    ("pc_jojo", "Super JoJo 英文儿歌｜亲子跟唱", "parentchild", [1, 2],
     "https://www.bilibili.com/video/BV14H4y1g7fg",
     ["亲子共学", "儿歌", "跟唱"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN],
      "task": "跟着儿歌一起唱，录下宝贝最喜欢的一句",
      "sentences": ["Hello, hello, how are you?", "I am fine, thank you.", "Let's sing together!"]}),
    ("pc_animal", "动物王国大冒险｜英文字幕动画", "parentchild", [2, 3],
     "https://www.bilibili.com/video/BV1TM4y1Y7J9",
     ["亲子共学", "动物单词", "英文字幕"],
     {"stages": [KINDERGARTEN],
      "task": "找出 3 个动物单词，跟读并录音",
      "sentences": ["Look at the panda!", "The monkey is funny.", "I like elephants."]}),
    ("pc_follow", "亲子跟读练习｜今天的 3 句口语", "parentchild", [1, 2, 3, 4, 5],
     "https://www.bilibili.com/video/BV1UdYYeJEE6",
     ["亲子共学", "口语跟读", "每日一句"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN],
      "task": "长按麦克风，跟读今天的 3 句话",
      "sentences": ["What's your name?", "My name is Amy.", "Nice to meet you!"]}),
    ("pc_tpr", "TPR 指令儿歌｜带娃做全身操", "parentchild", [],
     "https://www.bilibili.com/video/BV1nu411S7yc",
     ["TPR", "亲子互动", "动作儿歌"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN],
      "task": "跟着儿歌做动作，边做边说出 3 个指令",
      "sentences": ["Clap your hands.", "Stand up!", "Touch your nose."]}),
    ("pc_morning", "幼儿英语启蒙绘本｜早上好（一句英文一句中文）", "parentchild", [],
     "https://www.bilibili.com/video/BV1SoFzz2EQU",
     ["亲子共读", "日常表达", "双语"],
     {"stages": [ENLIGHTENMENT, KINDERGARTEN],
      "task": "看 1 集，和孩子跟读 3 句早上用语",
      "sentences": ["Good morning!", "I like apples.", "Let's go!"]}),
]

CATEGORIES = [
    {"key": "song", "name": "儿歌", "icon": "music_note"},
    {"key": "animation", "name": "动画", "icon": "movie"},
    {"key": "picturebook", "name": "绘本", "icon": "menu_book"},
    {"key": "textbook", "name": "教材", "icon": "school"},
    {"key": "parentchild", "name": "亲子互动", "icon": "family_restroom"},
]


def fetch_meta(bvid):
    url = f"https://api.bilibili.com/x/web-interface/view?bvid={bvid}"
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    return data.get("data") or {}


def bvid_of(url):
    if "/video/" in url:
        return url.split("/video/")[1].split("/")[0].split("?")[0]
    return None


def main():
    items, seen = [], set()
    for item_id, title, category, grades, url, tags, extra in CURATED:
        bvid = extra.get("meta_bvid") or bvid_of(url)
        meta = {}
        if bvid:
            for attempt in range(3):
                try:
                    meta = fetch_meta(bvid)
                    break
                except Exception as exc:  # noqa: BLE001
                    print(f"[warn] {bvid} 第 {attempt + 1} 次失败: {exc}")
                    time.sleep(1)
        cover = (meta.get("pic") or "").replace("http://", "https://")
        duration = int(meta.get("duration") or 0)
        episodes = extra.get("episodes") or int(meta.get("videos") or 1)
        item = {
            "id": item_id,
            "title": title,
            "category": category,
            "grades": grades,
            "url": url,
            "cover": cover,
            "duration": duration,
            "episodes": episodes,
            "tags": tags,
        }
        if extra.get("stages"):
            item["stages"] = extra["stages"]
        if "task" in extra:
            item["task"] = extra["task"]
        if "sentences" in extra:
            item["sentences"] = extra["sentences"]
        if title in seen:
            continue
        seen.add(title)
        items.append(item)

    manifest = {
        "version": "1.1",
        "updated_at": "2026-11-30",
        "categories": CATEGORIES,
        "items": items,
    }
    with open("assets/data/content_manifest.json", "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, ensure_ascii=False, indent=2)
    print(f"wrote {len(items)} items")


if __name__ == "__main__":
    main()
