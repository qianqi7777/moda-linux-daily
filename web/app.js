"use strict";
const $ = (id) => document.getElementById(id);
const node = (tag, txt, cls) => {
  const n = document.createElement(tag);
  if (txt != null) n.textContent = txt;
  if (cls) n.className = cls;
  return n;
};
const titles = {
  "text-generation": "文本生成",
  "image-to-text": "图像转文字",
  "text-to-image-synthesis": "文生图",
  "text-to-image": "文生图",
  "image-text-to-text": "图文理解",
  "text-to-video": "文生视频",
  "auto-speech-recognition": "语音识别",
  punctuation: "标点恢复",
  "text-to-speech": "语音合成",
  "voice-activity-detection": "语音端点检测",
  "image-to-video": "图生视频",
  "image-editing": "图像编辑",
  "ocr-detection": "文字检测",
  "sentence-embedding": "句向量",
  "feature-extraction": "特征提取",
};
const label = (x) => (Object.hasOwn(titles, x) ? titles[x] : x);
const fmt = (x) => (x == null ? "—" : x.toLocaleString("zh-CN"));
const path = (day) => day.replaceAll("-", "/") + "/";
let data,
  tab = "downloads",
  page = 0,
  request = 0;
function detail(m) {
  $("name").textContent = m.id;
  $("meta").textContent =
    (m.tasks.map(label).join("、") || "未标记任务") +
    " · 近七日入样 " +
    m.days +
    " 天 · 可评分 " +
    m.scoredDays +
    " 天 · 平均热度 " +
    fmt(m.weekly) +
    " · 喜欢数变化 " +
    fmt(m.likeDelta) +
    " · 下载排名上升 " +
    fmt(m.up);
  $("trend").replaceChildren();
  for (let i = 6; i >= 0; i--) {
    const date = new Date(data.date);
    date.setUTCDate(date.getUTCDate() - i);
    const d = date.toISOString().slice(0, 10);
    const t = m.trend.find((v) => v.date === d);
    const rank = i === 0 ? m.ranks.downloads : t?.rank;
    $("trend").append(
      node(
        "span",
        d.slice(5) + "\n" + (rank ? "#" + rank : i && !t ? "缺测" : "榜外"),
      ),
    );
  }
  $("origin").href =
    "https://modelscope.cn/models/" +
    m.id.split("/").map(encodeURIComponent).join("/");
  $("detail").showModal();
}
function render() {
  const derived = ["heat", "delta", "weekly"].includes(tab);
  const score = (m) => (derived ? m[tab] : m.ranks[tab]);
  const sign = derived ? -1 : 1;
  $("scoreTitle").textContent = tab === "weekly" ? "七日均分" : "热度分";
  const query = $("q").value.trim().toLowerCase();
  const rows = data.models
    .filter((m) => score(m) != null)
    .sort((a, b) => sign * (score(a) - score(b)))
    .map((m, i) => ({ m, rank: sign === 1 ? score(m) : i + 1 }))
    .filter(({ m }) =>
      [m.name, m.id, ...m.tasks, ...m.tasks.map(label)]
        .join(" ")
        .toLowerCase()
        .includes(query),
    );
  $("rows").replaceChildren();
  for (const { m, rank } of rows.slice(page * 10, page * 10 + 10)) {
    const tr = node("tr"),
      title = node("td"),
      btn = node("button", m.id.split("/").slice(1).join("/"), "model");
    btn.title = m.id;
    btn.onclick = () => detail(m);
    title.append(btn, node("small", m.id.split("/")[0]));
    tr.append(
      node("td", rank),
      title,
      node("td", fmt(m.downloads)),
      node("td", fmt(m.likes)),
      node("td", (m.delta > 0 ? "+" : "") + fmt(m.delta)),
      node("td", fmt(tab === "weekly" ? m.weekly : m.heat)),
    );
    $("rows").append(tr);
  }
  $("empty").textContent = rows.length
    ? ""
    : query
      ? "没有匹配的模型"
      : "暂无相邻两天可比较的样本";
  $("prev").disabled = page === 0;
  $("next").disabled = (page + 1) * 10 >= rows.length;
  $("count").textContent =
    page + 1 + " / " + Math.max(1, Math.ceil(rows.length / 10));
  $("hint").textContent = "共 " + rows.length + " 条 · 点击模型名查看七日排名";
  for (const el of $("tabs").children) {
    el.classList.toggle("on", el.dataset.key === tab);
    el.setAttribute("aria-pressed", el.dataset.key === tab);
  }
}
async function read(url) {
  const res = await fetch(url, { cache: "no-store" });
  if (!res.ok) throw new Error("读取失败");
  return res.json();
}
async function load() {
  const id = ++request,
    day = $("dates").value;
  try {
    const report = await read(path(day) + "report.json");
    if (id !== request) return;
    data = report;
    $("time").textContent =
      data.date + " · " + data.collected.slice(11, 16) + " 采集";
    $("download").href = path(day) + "models-" + day + ".txt";
    $("source").textContent = data.source;
    $("summary").textContent = data.summary;
    $("keywords").replaceChildren(
      ...data.keywords.map((v) => node("span", label(v))),
    );
    $("models").textContent = data.models.length;
    $("tasks").textContent = data.tasks.length;
    $("days").textContent = data.coverage + " / 7";
    $("bars").replaceChildren();
    for (const t of data.tasks.slice(0, 5)) {
      const bar = node("div", null, "bar"),
        track = node("div"),
        fill = node("em");
      bar.append(node("b", t.count), node("span", label(t.name)), track);
      fill.style.width = (100 * t.count) / data.tasks[0].count + "%";
      track.append(fill);
      $("bars").append(bar);
    }
    page = 0;
    render();
  } catch {
    if (id === request) $("time").textContent = "数据读取失败，请刷新重试";
  }
}
async function init() {
  const dates = await read("dates.json");
  for (const day of dates) {
    $("dates").add(new Option(day, day));
    const line = node("div"),
      url = path(day) + "models-" + day + ".txt";
    line.append(node("span", day));
    for (const [name, link] of [
      ["归档", url],
      ["校验值", url + ".sha256"],
      ["日报 JSON", path(day) + "report.json"],
    ]) {
      const a = node("a", name);
      a.href = link;
      a.download = "";
      line.append(a);
    }
    $("files").append(line);
  }
  for (const [key, name] of Object.entries({
    downloads: "下载榜",
    likes: "喜欢榜",
    updated: "最近更新",
    delta: "下载增量",
    heat: "综合热度",
    weekly: "七日均分",
  })) {
    const btn = node("button", name);
    btn.dataset.key = key;
    btn.onclick = () => {
      if (data) {
        tab = key;
        page = 0;
        render();
      }
    };
    $("tabs").append(btn);
  }
  $("dates").onchange = load;
  $("q").oninput = () => {
    page = 0;
    if (data) render();
  };
  $("next").onclick = () => {
    page++;
    render();
  };
  $("prev").onclick = () => {
    page--;
    render();
  };
  await load();
}
init().catch(() => {
  $("time").textContent = "无法读取归档索引，请刷新重试";
});
