"""Render the numbered stages of the task ledger using its limited Markdown format."""

from dataclasses import dataclass
from html import escape
import re


PHASE_NUMBERS = tuple(str(number) for number in range(7))
TASK_IDS = {f"T{number:02d}" for number in range(45)}
TASK_REFERENCE = re.compile(r"(?<![A-Za-z0-9])T[0-9]{2}(?![A-Za-z0-9])")
TASK_SOURCE = "development-tasks.md"
TASK_DOCUMENT_LINKS = (
    (TASK_SOURCE, "任务清单与协作顺序"),
    ("system-acceptance.md", "验收流程与联动用例"),
    ("system-evidence.md", "现状、原版依据与待定规则"),
)


@dataclass(frozen=True)
class Task:
    identity: str
    title: str
    dependency: str
    subitems: tuple[str, ...]


@dataclass(frozen=True)
class Phase:
    number: str
    title: str
    intro: str
    tasks: tuple[Task, ...]


def _parse_task(heading, body):
    match = re.fullmatch(r"(T[0-9]{2}) (\S.*)", heading.strip())
    if not match or match[1] not in TASK_IDS:
        raise ValueError(f"invalid task heading: {heading}")
    identity, title = match.groups()
    lines = [line.strip() for line in body.splitlines() if line.strip()]
    if not lines or not lines[0].startswith("依赖：") or not lines[0][len("依赖："):].strip():
        raise ValueError(f"{identity} requires a dependency paragraph")
    dependency = lines[0]
    unknown = set(TASK_REFERENCE.findall(dependency)) - TASK_IDS
    if unknown:
        raise ValueError(f"{identity} has an unknown task reference: {', '.join(sorted(unknown))}")
    prefix = "- [ ] "
    if len(lines) == 1 or any(not line.startswith(prefix) for line in lines[1:]):
        raise ValueError(f"{identity} requires nonempty checklist subitems")
    subitems = tuple(line[len(prefix):].strip() for line in lines[1:])
    return Task(identity, title, dependency, subitems)


def _parse_phases(markdown):
    headings = re.split(r"^## (.*)$", markdown, flags=re.M)
    phases = []
    seen = set()
    for title, content in zip(["", *headings[1::2]], headings[::2]):
        phase = re.fullmatch(r"([0-9]+)，\s*\S.*", title.strip())
        parts = re.split(r"^### (.*)$", content, flags=re.M)
        if not phase:
            if any(re.match(r"T[0-9]", heading.strip()) for heading in parts[1::2]):
                raise ValueError("task phases must contain all task headings")
            continue
        tasks = []
        for heading, body in zip(parts[1::2], parts[2::2]):
            task = _parse_task(heading, body)
            if task.identity in seen:
                raise ValueError(f"duplicate task: {task.identity}")
            seen.add(task.identity)
            tasks.append(task)
        if not tasks:
            raise ValueError(f"task phases must be nonempty: {title}")
        phases.append(Phase(phase[1], title.strip(), parts[0].strip(), tuple(tasks)))

    if tuple(phase.number for phase in phases) != PHASE_NUMBERS:
        raise ValueError("task phases must be numbered 0 through 6 in order")
    if seen != TASK_IDS:
        raise ValueError(f"missing tasks: {', '.join(sorted(TASK_IDS - seen))}")
    return phases


def _task_link(identity):
    return f'<a href="#task-{identity}">{identity}</a>'


def _inline_code(text):
    parts = re.split(r"`([^`]+)`", text)
    return "".join(f"<code>{escape(part)}</code>" if index % 2 else escape(part)
                   for index, part in enumerate(parts))


def _render_task(task):
    identity = task.identity
    dependency = TASK_REFERENCE.sub(lambda match: _task_link(match[0]), escape(task.dependency))
    subitems = "\n".join(f"            <li>{_inline_code(item)}</li>" for item in task.subitems)
    return f"""      <article class="feature task-card" id="task-{identity}" tabindex="-1">
        <h4><span class="feature-id">{_task_link(identity)}</span> {escape(task.title)}</h4>
        <p>{dependency}</p>
        <details>
          <summary>查看子项（{len(task.subitems)}）</summary>
          <ul class="task-subitems">
{subitems}
          </ul>
        </details>
      </article>"""


def _render_phase(phase):
    intro = "".join(f'\n    <p class="section-note task-phase-note">{_inline_code(paragraph)}</p>'
                    for paragraph in phase.intro.split("\n\n") if paragraph)
    cards = "\n".join(_render_task(task) for task in phase.tasks)
    return f"""  <section class="task-phase" data-task-phase="{phase.number}" aria-labelledby="phase-{phase.number}">
    <h3 id="phase-{phase.number}">{escape(phase.title)}</h3>{intro}
    <div class="feature-list">
{cards}
    </div>
  </section>"""


def render_task_page(markdown, *, repository, ref):
    phases = _parse_phases(markdown)
    options = "\n".join(f'            <option value="{phase.number}">{escape(phase.title)}</option>'
                        for phase in phases)
    sections = "\n".join(_render_phase(phase) for phase in phases)
    count = sum(len(phase.tasks) for phase in phases)
    docs = f"{repository}/blob/{ref}/docs"
    doc_links = "\n".join(f'          <li><a href="{docs}/{filename}">{label}</a></li>'
                          for filename, label in TASK_DOCUMENT_LINKS)
    return f"""<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="description" content="星落单机版开发任务，包含实施依赖与验收子项。">
  <title>星落单机版 · 开发任务</title>
  <link rel="icon" href="data:,">
  <link rel="stylesheet" href="style.css">
  <script src="tasks.js" defer></script>
</head>
<body>
  <a class="skip-link" href="#main">跳转到正文</a>
  <header class="site-header shell">
    <a class="brand" href="index.html"><span aria-hidden="true">✦</span> 星落单机版</a>
    <nav aria-label="站点导航">
      <a href="index.html">返回开发进度</a>
      <a href="{repository}">GitHub 仓库</a>
    </nav>
  </header>
  <main id="main" class="shell">
    <section class="hero" aria-labelledby="title">
      <div>
        <h1 id="title">开发任务</h1>
        <p class="intro">认领整项或子项时，在 GitHub Issue 或 PR 记录任务编号与具体范围。提交时附上依赖和验收记录。</p>
        <div class="hero-actions">
          <a class="button button-primary" href="{repository}/issues">查看 GitHub Issues</a>
          <a class="button" href="{repository}/pulls">查看 Pull Requests</a>
        </div>
      </div>
      <aside class="current task-documents" aria-labelledby="task-documents-title">
        <h2 id="task-documents-title">配套文档</h2>
        <p>本页列出后续开发任务，当前 APK 已验收的功能见开发进度。前置按已验收的最小子项交付，下游达到前置要求即可接入。详细顺序见任务清单。</p>
        <ul>
{doc_links}
        </ul>
      </aside>
    </section>
    <section class="section" aria-labelledby="task-list-title">
      <h2 id="task-list-title">任务列表</h2>
      <div class="toolbar task-toolbar" id="task-controls" hidden>
        <div class="search task-phase-control">
          <label for="task-phase">开发阶段</label>
          <select id="task-phase">
            <option value="all">全部阶段</option>
{options}
          </select>
        </div>
        <div class="search">
          <label for="task-search">搜索任务</label>
          <input type="search" id="task-search" placeholder="编号、名称或关键词" autocomplete="off">
        </div>
        <button class="button" type="button" id="task-clear">清空筛选</button>
      </div>
      <p id="task-count" class="section-note results" role="status" aria-atomic="true">显示 {count} / {count} 项任务</p>
      <p id="task-empty" class="empty" hidden>没有匹配的任务。请调整关键词或清空筛选。</p>
{sections}
    </section>
    <footer class="site-footer">
      <strong>星落单机版</strong>
      <a href="index.html">返回开发进度</a>
    </footer>
  </main>
</body>
</html>
"""
