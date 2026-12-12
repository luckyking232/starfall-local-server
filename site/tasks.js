(() => {
  "use strict";

  const controls = document.getElementById("task-controls");
  const phaseFilter = document.getElementById("task-phase");
  const search = document.getElementById("task-search");
  const count = document.getElementById("task-count");
  const empty = document.getElementById("task-empty");
  const normalize = value => value.normalize("NFKC").trim().toLowerCase();
  const phases = Array.from(document.querySelectorAll("[data-task-phase]"), element => ({
    element,
    cards: Array.from(element.querySelectorAll(".task-card"), card => ({
      element: card,
      id: card.id.slice("task-".length).toLowerCase(),
      text: normalize(card.textContent),
    })),
  }));
  const total = phases.reduce((sum, phase) => sum + phase.cards.length, 0);

  function render() {
    const query = normalize(search.value);
    const byId = /^t[0-9]{2}$/.test(query);
    let visible = 0;
    for (const phase of phases) {
      const inPhase = phaseFilter.value === "all" || phaseFilter.value === phase.element.dataset.taskPhase;
      let phaseMatches = 0;
      for (const card of phase.cards) {
        const matches = byId ? card.id === query : card.text.includes(query);
        card.element.hidden = !(inPhase && matches);
        if (!card.element.hidden) phaseMatches += 1;
      }
      phase.element.hidden = phaseMatches === 0;
      visible += phaseMatches;
    }
    count.textContent = `显示 ${visible} / ${total} 项任务`;
    empty.hidden = visible !== 0;
  }

  function resetFilters() {
    phaseFilter.value = "all";
    search.value = "";
    render();
  }

  function revealTask(hash) {
    if (!/^#task-T[0-9]{2}$/.test(hash)) return null;
    const card = document.getElementById(hash.slice(1));
    if (!card) return null;
    if (card.hidden) resetFilters();
    card.querySelector("details").open = true;
    return card;
  }

  function revealCurrentTask() {
    const card = revealTask(location.hash);
    if (card) card.scrollIntoView();
  }

  phaseFilter.addEventListener("change", render);
  search.addEventListener("input", render);
  document.getElementById("task-clear").addEventListener("click", () => {
    resetFilters();
    search.focus();
  });
  document.addEventListener("click", event => {
    if (event.defaultPrevented || event.button !== 0 || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) {
      return;
    }
    // Reveal the target before native navigation, including clicks on the current hash.
    const link = event.target.closest('a[href^="#task-T"]');
    if (link) revealTask(link.getAttribute("href"));
  });
  window.addEventListener("hashchange", revealCurrentTask);
  controls.hidden = false;
  render();
  revealCurrentTask();
})();
