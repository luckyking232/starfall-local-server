"use strict";

const repository = "https://github.com/luckyking232/starfall-standalone";
const areas = {
  install: "独立安装与资源",
  profile: "账号与存档",
  client: "主页与公共导航",
  members: "成员与详情",
  combat: "战斗与关卡",
  growth: "招募与养成",
  other: "其他系统",
  build: "构建与协作",
};
const groups = {
  runtime: ["install", "profile", "client", "members"],
  build: ["build"],
  game: ["combat", "growth", "other"],
};
const implementationLabels = { available: "已可用", implemented: "已实现", planned: "待开发" };
const evidenceKinds = { source: "源码 CI", host: "宿主验证", build: "APK 构建", device: "设备操作" };
const evidenceResults = { verified: "已通过", withdrawn: "已撤回", pending: "待验证" };
const checkLabels = { verified: "范围已验", pending: "待验证", not_applicable: "不适用" };

const byId = id => document.getElementById(id);

function element(tag, content, className) {
  const node = document.createElement(tag);
  if (content !== undefined) node.textContent = content;
  if (className) node.className = className;
  return node;
}

function publicLink(label, url) {
  try {
    const target = new URL(url);
    if (target.protocol === "https:" && !target.username && !target.password) {
      const link = element("a", label);
      link.href = target.href;
      return link;
    }
  } catch {
    // Keep the rest of the evidence usable when a link cannot be parsed.
  }
  return element("span", label);
}

function evidenceCard(record) {
  const card = element("article", undefined, "evidence-card");
  card.id = `record-${record.id}`;
  const meta = element("div", undefined, "meta");
  const date = element("time", record.date);
  date.dateTime = record.date;
  const result = `${evidenceKinds[record.kind]} · ${evidenceResults[record.result]}`;
  meta.append(element("span", result, `status ${record.result}`), date);
  card.append(meta, element("h3", record.title), element("p", record.summary));
  if (record.details.length) {
    const notes = element("ul", undefined, "evidence-notes");
    for (const detail of record.details) notes.append(element("li", detail));
    card.append(notes);
  }
  if (record.links.length) {
    const links = element("div", undefined, "evidence-links");
    for (const link of record.links) links.append(publicLink(link.label, link.url));
    card.append(links);
  }
  return card;
}

function checkItem(label, check, evidence) {
  const item = element("div");
  const heading = element("dt", label);
  heading.append(element("span", checkLabels[check.outcome], `status ${check.outcome}`));
  const detail = element("dd");
  detail.append(element("p", check.summary));
  if (check.records.length) {
    const list = element("ul");
    for (const id of check.records) {
      const link = element("a", evidence.get(id).title);
      link.href = `#record-${id}`;
      const bullet = element("li");
      bullet.append(link);
      list.append(bullet);
    }
    detail.append(list);
  }
  item.append(heading, detail);
  return item;
}

function featureCard(feature, evidence) {
  const card = element("article", undefined, "feature");
  const header = element("div", undefined, "feature-header");
  header.append(element("span", `${feature.id} · ${areas[feature.area]}`, "feature-id"));
  header.append(element("span", implementationLabels[feature.implementation], `status ${feature.implementation}`));
  const details = element("details");
  const summary = element("summary", "查看范围与证据");
  summary.setAttribute("aria-label", `查看${feature.title}的范围与证据`);
  const checks = element("dl", undefined, "check-list");
  checks.append(checkItem("宿主", feature.host, evidence), checkItem("设备", feature.device, evidence));
  details.append(summary, element("p", feature.boundary), checks);
  card.append(header, element("h3", feature.title), element("p", feature.summary), details);
  return card;
}

function setupLedger(features, evidence) {
  const stats = byId("stats");
  for (const [status, label] of Object.entries(implementationLabels)) {
    const count = features.filter(feature => feature.implementation === status).length;
    const item = element("div");
    item.append(element("dt", label), element("dd", String(count)));
    stats.append(item);
  }

  const search = byId("search");
  const filters = [...document.querySelectorAll("[data-group]")];
  const searchable = value => value.normalize("NFKC").toLowerCase();
  let group = "all";

  function renderLedger() {
    for (const filter of filters) filter.setAttribute("aria-pressed", String(filter.dataset.group === group));
    const query = searchable(search.value.trim());
    const matches = features.filter(feature => {
      const searchableFields = [feature.id, feature.title, feature.summary, areas[feature.area], ...feature.keywords];
      return (group === "all" || groups[group].includes(feature.area))
        && searchable(searchableFields.join(" ")).includes(query);
    });
    byId("feature-list").replaceChildren(...matches.map(feature => featureCard(feature, evidence)));
    const count = `显示 ${matches.length} 项，共 ${features.length} 项`;
    byId("result-count").textContent = count;
    byId("empty").hidden = matches.length > 0;
  }

  for (const filter of filters) {
    filter.addEventListener("click", () => {
      group = filter.dataset.group;
      renderLedger();
    });
  }
  search.addEventListener("input", renderLedger);
  byId("clear").addEventListener("click", () => {
    group = "all";
    search.value = "";
    renderLedger();
    search.focus();
  });
  renderLedger();
  byId("ledger-controls").hidden = false;
  stats.hidden = false;
}

async function loadProgress() {
  const summary = byId("milestone-summary");
  summary.textContent = "正在载入当前验收范围…";
  try {
    const response = await fetch("progress.json");
    if (!response.ok) throw new Error(`Progress HTTP ${response.status}`);
    const data = await response.json();
    if (data.schema_version !== 1) throw new Error("Unsupported progress schema");
    const evidence = new Map(data.evidence.map(record => [record.id, record]));
    const cards = data.evidence.map(evidenceCard);
    setupLedger(data.features, evidence);
    byId("milestone-boundary").textContent = data.milestone.boundary;
    byId("resource-version").textContent = data.milestone.resource_version;
    byId("package-name").textContent = data.milestone.package_name;
    const date = byId("as-of");
    date.dateTime = date.textContent = data.as_of;
    byId("evidence-list").replaceChildren(...cards);
    byId("evidence-fallback").hidden = true;
    byId("milestone-facts").hidden = false;
    summary.textContent = data.milestone.summary;
  } catch {
    summary.textContent = "进度数据载入失败。请刷新重试，或查看下方的设备验收文档。";
    byId("result-count").textContent = "开发台账暂时无法载入。";
  }
}

async function loadDeployment() {
  // Metadata is generated by the publishing workflow. Local previews omit it.
  if (location.hostname !== "luckyking232.github.io") return;
  try {
    const response = await fetch("deployment.json");
    if (!response.ok) return;
    const { source_sha: sha, run_url: runUrl } = await response.json();
    if (!/^[0-9a-f]{40}$/.test(sha)
        || !String(runUrl).startsWith(`${repository}/actions/runs/`)
        || !/^[1-9][0-9]*$/.test(runUrl.slice(`${repository}/actions/runs/`.length))) return;
    const version = byId("deployment");
    const commit = publicLink("页面源码提交", `${repository}/commit/${sha}`);
    const info = element("p");
    info.append(commit, element("code", sha));
    version.append(info, publicLink("页面部署记录", runUrl));
    version.hidden = false;
  } catch {
    // Deployment metadata is optional for reading progress.
  }
}

loadProgress();
loadDeployment();
