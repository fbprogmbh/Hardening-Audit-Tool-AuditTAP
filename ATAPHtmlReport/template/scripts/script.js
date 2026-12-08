const scrollContainer = document.querySelector(".content");
const sections = document.querySelectorAll("h1[id]");
const navLinks = document.querySelectorAll(".sidebar a");

navLinks.forEach((anchor) => {
  anchor.addEventListener("click", function (e) {
    const targetId = this.getAttribute("href");

    if (targetId === "#" || !targetId.startsWith("#")) return;

    e.preventDefault();
    const targetElement = document.querySelector(targetId);

    if (!targetElement) return;

    scrollToSection(targetElement);
    // The click decides the highlight, the scrollspy only reports on scroll.
    navLinks.forEach((link) => link.classList.toggle("active", link === anchor));
    placeSidebarMarker();
  });
});

// Sidebar jumps use a fixed duration instead of the browser's smooth scroll,
// which gets slower the further away the target is and queues up when clicked
// repeatedly. Only one animation can run, so a second click takes over.
const SCROLL_DURATION = 450;
let scrollRaf = 0;

function stopAutoScroll() {
  if (!scrollRaf) return;
  cancelAnimationFrame(scrollRaf);
  scrollRaf = 0;
}

function scrollToSection(element) {
  const maxScroll = scrollContainer.scrollHeight - scrollContainer.clientHeight;
  const target = Math.max(0, Math.min(element.offsetTop, maxScroll));
  scrollToOffset(target);
}

function scrollToOffset(target) {
  const start = scrollContainer.scrollTop;
  const distance = target - start;

  stopAutoScroll();
  if (!distance) return;

  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    scrollContainer.scrollTop = target;
    return;
  }

  const startedAt = performance.now();

  // ease-in-out, so it starts and stops without a jolt.
  const ease = (t) =>
    t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

  const step = (now) => {
    const progress = Math.min(1, (now - startedAt) / SCROLL_DURATION);
    scrollContainer.scrollTop = start + distance * ease(progress);

    if (progress < 1) {
      scrollRaf = requestAnimationFrame(step);
    } else {
      scrollRaf = 0;
    }
  };

  scrollRaf = requestAnimationFrame(step);
}

// Any input from the user wins over the animation.
["wheel", "touchstart", "keydown"].forEach((type) =>
  window.addEventListener(type, stopAutoScroll, { passive: true }),
);

// Floating back-to-top button, shown once the report is scrolled down.
const backToTop = document.querySelector(".back-to-top");

if (backToTop) {
  const updateBackToTop = () => {
    backToTop.classList.toggle("is-visible", scrollContainer.scrollTop > 400);
  };

  scrollContainer.addEventListener("scroll", updateBackToTop, { passive: true });
  backToTop.addEventListener("click", () => scrollToOffset(0));
  updateBackToTop();
}

function highlightActiveSection(animate = true) {
  // The click handler owns the highlight while it scrolls.
  if (scrollRaf) return;

  // Default to the first section so the indicator has a home even at
  // scrollTop 0, before any section has crossed the -100px threshold below.
  let current = sections[0] ? sections[0].getAttribute("id") : "";

  sections.forEach((section) => {
    if (scrollContainer.scrollTop >= section.offsetTop - 100) {
      current = section.getAttribute("id");
    }
  });

  // The last section often can't reach its own offset, so the bottom of the
  // page always counts as the last section.
  if (
    sections.length &&
    scrollContainer.scrollTop + scrollContainer.clientHeight >=
      scrollContainer.scrollHeight - 2
  ) {
    current = sections[sections.length - 1].getAttribute("id");
  }

  navLinks.forEach((link) => {
    link.classList.remove("active");
    if (link.getAttribute("href") === `#${current}`) {
      link.classList.add("active");
    }
  });

  placeSidebarMarker(animate);
}

// The active-section bar is one element that slides between the sidebar
// items, so it has to be positioned by hand.
const sidebar = document.querySelector(".sidebar");
const sidebarMarker = sidebar ? document.createElement("span") : null;
let markerTarget = null;

function placeSidebarMarker(animate = true) {
  if (!sidebarMarker) return;

  const active = sidebar.querySelector("a.active");
  if (!active) return;
  // Scrolling only matters when the active item actually changed.
  if (animate && active === markerTarget) return;

  markerTarget = active;
  if (!animate) sidebarMarker.style.transition = "none";

  const sidebarBox = sidebar.getBoundingClientRect();
  const linkBox = active.getBoundingClientRect();
  const barHeight = sidebarMarker.offsetHeight || 32;

  sidebarMarker.style.transform = `translateY(${
    active.offsetTop + (active.offsetHeight - barHeight) / 2
  }px)`;
  sidebarMarker.style.right = `${sidebarBox.right - linkBox.right + 8}px`;
  sidebarMarker.style.opacity = "1";

  if (!animate) {
    // Commit the start position before the transition comes back.
    sidebarMarker.getBoundingClientRect();
    sidebarMarker.style.transition = "";
  }
}

if (sidebar && sidebarMarker) {
  sidebarMarker.className = "sidebar-marker";
  sidebarMarker.setAttribute("aria-hidden", "true");
  sidebar.appendChild(sidebarMarker);
  sidebar.classList.add("has-marker");
  window.addEventListener("resize", () => placeSidebarMarker(false));
}

scrollContainer.addEventListener("scroll", () => highlightActiveSection());
highlightActiveSection(false);

// Manual theme switch. The initial theme is applied by the inline script in
// <head>, so this only has to flip and persist it.
const themeToggle = document.querySelector(".theme-toggle");

if (themeToggle) {
  const themeRoot = document.documentElement;
  const themeLabel = () =>
    themeRoot.getAttribute("data-theme") === "dark"
      ? "Switch to light mode"
      : "Switch to dark mode";

  themeToggle.setAttribute("aria-label", themeLabel());
  themeToggle.addEventListener("click", () => {
    const next =
      themeRoot.getAttribute("data-theme") === "dark" ? "light" : "dark";
    themeRoot.setAttribute("data-theme", next);
    try {
      localStorage.setItem("atap-theme", next);
    } catch (e) {}
    themeToggle.setAttribute("aria-label", themeLabel());
  });
}

// Search icon used in front of every table filter input.
const SEARCH_ICON = `<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24">
    <path d="M0 0h24v24H0z" fill="none" />
    <path fill="currentColor" fill-rule="evenodd" d="M11 2a9 9 0 1 0 5.618 16.032l3.675 3.675a1 1 0 0 0 1.414-1.414l-3.675-3.675A9 9 0 0 0 11 2m-6 9a6 6 0 1 1 12 0a6 6 0 0 1-12 0" clip-rule="evenodd" />
</svg>`;

// Eye icons for the per-benchmark toggle (Tabler outline, 24x24).
const EYE_ICON = `<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M10 12a2 2 0 1 0 4 0a2 2 0 0 0-4 0" /><path d="M21 12c-2.4 4-5.4 6-9 6s-6.6-2-9-6c2.4-4 5.4-6 9-6s6.6 2 9 6" /></svg>`;
const EYE_OFF_ICON = `<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M10.585 10.587a2 2 0 0 0 2.829 2.828" /><path d="M16.681 16.673a8.7 8.7 0 0 1-4.681 1.327c-3.6 0-6.6-2-9-6q.3-.5.645-.973m2.5-2.928a8.8 8.8 0 0 1 5.855-2.099c3.6 0 6.6 2 9 6a17 17 0 0 1-1.272 1.82" /><path d="M3 3l18 18" /></svg>`;

const PIN_ICON = `<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m15 4.5l-4 4L7 10l-1.5 1.5l7 7L14 17l1.5-4l4-4M9 15l-4.5 4.5M14.5 4L20 9.5"/></svg>`;
const PIN_FILLED_ICON = `<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24"><path fill="currentColor" d="m15.113 3.21l.094.083l5.5 5.5a1 1 0 0 1-1.175 1.59l-3.172 3.171l-1.424 3.797a1 1 0 0 1-.158.277l-.07.08l-1.5 1.5a1 1 0 0 1-1.32.082l-.095-.083L9 16.415l-3.793 3.792a1 1 0 0 1-1.497-1.32l.083-.094L7.585 15l-2.792-2.793a1 1 0 0 1-.083-1.32l.083-.094l1.5-1.5a1 1 0 0 1 .258-.187l.098-.042l3.796-1.425l3.171-3.17a1 1 0 0 1 1.497-1.26z"/></svg>`;

const BENCHMARK_KEYS = ["passed", "failed", "warning", "unknown"];

// Benchmarks switched off with the eye toggle. They stay visible on the
// dashboard but are excluded from the cumulative summary and the table.
const disabledBenchmarks = new Set();

// Solo view: one benchmark pinned, the others switched off.
let pinnedBenchmark = null;
let disabledBeforePin = null;

// The hardening table's container, resolved once at startup.
let hardeningTableContainer = null;

// Position of a column by its header text, or -1.
function getHeaderIndex(table, name) {
  const head = table.tHead && table.tHead.rows[0];
  if (!head) return -1;
  return Array.from(head.cells).findIndex(
    (cell) => cell.textContent.trim().toLowerCase() === name,
  );
}

function createHeaderList(table) {
  const head = table.tHead && table.tHead.rows[0];
  if (!head) return [];
  return Array.from(head.cells).map((cell) =>
    cell.textContent.trim().toLowerCase(),
  );
}

// Field aliases accepted in the filter box, mapped to the table header they
// apply to. Anything that is not one of these is treated as free text.
const FILTER_FIELDS = {
  id: "id",
  benchmark: "benchmark",
  bm: "benchmark",
  category: "category",
  cat: "category",
  task: "task",
  message: "message",
  msg: "message",
  status: "status",
  severity: "severity",
};

// Human words for the status badges, so status:passed matches the Passed
// badge. "unknown" covers both the Not Determined and Error states.
const STATUS_WORDS = {
  passed: ["passed"],
  pass: ["passed"],
  true: ["passed"],
  failed: ["failed"],
  fail: ["failed"],
  false: ["failed"],
  warning: ["warning"],
  warn: ["warning"],
  unknown: ["n/a", "unknown", "error"],
  none: ["n/a", "unknown"],
  error: ["error"],
  "n/a": ["n/a", "unknown", "error"],
  "not determined": ["n/a", "unknown", "error"],
};

// Canonical query token for each legend label. The label for the fourth
// bucket contains a space, which would break out of a `status:` term.
const STATUS_TOKENS = {
  passed: "passed",
  failed: "failed",
  warning: "warning",
  "n/a": "unknown",
  "not determined": "unknown",
  unknown: "unknown",
  error: "error",
};

// Shortest real value in a column, so the hint only suggests terms that exist.
function sampleColumnValue(table, index) {
  let shortest = "";
  const rows = table.tBodies[0] ? table.tBodies[0].rows : [];
  for (const row of rows) {
    const cell = row.cells[index];
    const text = cell ? cell.textContent.trim() : "";
    if (!text || text.length > 28) continue;
    if (!shortest || text.length < shortest.length) shortest = text;
  }
  return shortest;
}

// Hint text for a table's search box, built from the columns that table has.
function buildFilterPlaceholder(table) {
  const headers = createHeaderList(table);
  const examples = [];

  const benchmark = headers.includes("benchmark")
    ? sampleColumnValue(table, headers.indexOf("benchmark"))
    : "";
  if (benchmark) examples.push(`benchmark:"${benchmark}"`);

  const category = headers.includes("category")
    ? sampleColumnValue(table, headers.indexOf("category"))
    : "";
  if (category) examples.push(`category:"${category}"`);

  if (headers.includes("severity")) examples.push("severity:critical");
  if (headers.includes("status")) examples.push("status:passed");
  if (headers.includes("task")) examples.push("-task:legacy");

  const hint = examples.slice(0, 2).join(", ");
  return hint ? `Search... (try ${hint})` : "Search...";
}

// Splits a query into { key, value, negated } terms. Supports
//   status:passed          field match
//   benchmark:"CIS Bench"  quoted field match
//   -status:passed         negation
//   plain words            free text
function parseFilterQuery(query) {
  const terms = [];
  let i = 0;

  while (i < query.length) {
    while (i < query.length && /\s/.test(query[i])) i++;
    if (i >= query.length) break;

    let negated = false;
    if (query[i] === "-") {
      negated = true;
      i++;
    }

    let key = null;
    const keyMatch = /^([a-zA-Z_]+):/.exec(query.slice(i));
    if (keyMatch) {
      key = keyMatch[1].toLowerCase();
      i += keyMatch[0].length;
    }

    let value = "";
    if (query[i] === '"') {
      i++;
      while (i < query.length && query[i] !== '"') value += query[i++];
      i++; // closing quote (or end of input)
    } else {
      while (i < query.length && !/\s/.test(query[i])) value += query[i++];
    }

    if (key && !FILTER_FIELDS[key]) {
      value = `${key}:${value}`;
      key = null;
    }
    if (value !== "") terms.push({ key, value: value.toLowerCase(), negated });
  }

  return terms;
}

// Returns a predicate that answers whether a row matches a single term.
function createRowMatcher(table) {
  const headers = createHeaderList(table);

  return (row, term) => {
    const freeText = row.textContent.toLowerCase();

    if (!term.key) return freeText.includes(term.value);

    const column = headers.indexOf(FILTER_FIELDS[term.key]);
    if (column === -1) return freeText.includes(term.value);

    const cell = row.cells[column].textContent.trim().toLowerCase();

    if (FILTER_FIELDS[term.key] === "status") {
      return (STATUS_WORDS[term.value] || [term.value]).includes(cell);
    }

    return cell.includes(term.value);
  };
}

// Applies the current query of a table's filter box to that table, and hides
// rows belonging to benchmarks that were switched off.
function applyTableFilter(tableContainer, table) {
  const terms = parseFilterQuery(tableContainer.filterInput.value);
  const matches = createRowMatcher(table);
  const benchmarkColumn = getHeaderIndex(table, "benchmark");
  let visible = 0;

  table.querySelectorAll("tbody tr").forEach((row) => {
    const hit = terms.every((term) => {
      const matched = matches(row, term);
      return term.negated ? !matched : matched;
    });

    let hiddenByBenchmark = false;
    if (benchmarkColumn !== -1 && disabledBenchmarks.size > 0) {
      hiddenByBenchmark = disabledBenchmarks.has(
        row.cells[benchmarkColumn].textContent.trim(),
      );
    }

    const shown = hit && !hiddenByBenchmark;
    row.style.display = shown ? "" : "none";
    if (shown) visible += 1;
  });

  refreshStripes(table);
  updateFilterCount(tableContainer, table, visible);
}

// Zebra striping has to follow the visible rows, not the DOM position, or
// filtering leaves gaps and doubled-up stripes.
function refreshStripes(table) {
  let visible = 0;

  table.querySelectorAll("tbody tr").forEach((row) => {
    if (row.style.display === "none") return;
    visible += 1;
    row.classList.toggle("row-alt", visible % 2 === 0);
  });
}

function updateFilterCount(tableContainer, table, visible) {
  const counter = tableContainer.filterCount;
  if (!counter) return;

  const total = table.querySelectorAll("tbody tr").length;
  const format = (value) => value.toLocaleString();

  counter.textContent =
    visible === total
      ? `${format(total)} rows`
      : `${format(visible)} of ${format(total)} rows`;
}

// Re-runs the hardening filter after a benchmark was toggled.
function refreshHardeningTable() {
  if (!hardeningTableContainer) return;
  const table = hardeningTableContainer.querySelector(".details-table");
  if (table) applyTableFilter(hardeningTableContainer, table);
}

// Every table on the Details/Hardening pages gets its own filter, sort and
// collapse behaviour - each is wired up independently, so having more than
// one table on a page (or reusing this on a future page) just works.
// A single benchmark has nothing to cumulate.
function hideRedundantCumulative() {
  const cards = document.querySelectorAll(".sub-benchmarks-grid .benchmark-group");
  const overall = document.querySelector(".benchmark-group.overall");
  if (overall && cards.length <= 1) overall.remove();
}

document.addEventListener("DOMContentLoaded", () => {
  hideRedundantCumulative();
  document.querySelectorAll(".table-container").forEach(setUpFilter);
  document.querySelectorAll(".details-table").forEach(setUpSort);
  document.querySelectorAll(".collapsible-tile").forEach(setUpCollapse);
  setUpLegendFilters();
  setUpBenchmarkToggles();
});

function setUpFilter(tableContainer) {
  const table = tableContainer.querySelector(".details-table");
  const wrapper = document.createElement("div");
  wrapper.className = "filter-wrapper";
  wrapper.innerHTML = SEARCH_ICON;

  const filter = document.createElement("input");
  filter.type = "search";
  filter.placeholder = buildFilterPlaceholder(table);
  filter.className = "table-filter";
  filter.setAttribute("aria-label", "Filter table rows");
  wrapper.appendChild(filter);

  tableContainer.insertAdjacentElement("beforebegin", wrapper);

  const counter = document.createElement("p");
  counter.className = "filter-count";
  tableContainer.insertAdjacentElement("afterend", counter);

  // Remembered so the dashboard legends can drive this specific table.
  tableContainer.filterInput = filter;
  tableContainer.filterCount = counter;

  filter.addEventListener("input", () => applyTableFilter(tableContainer, table));

  applyTableFilter(tableContainer, table);
}

// Clicking a count in the dashboard legends filters the hardening table, e.g.
// "CIS Benchmarks / Passed" -> benchmark:"CIS Benchmarks" status:passed.
function setUpLegendFilters() {
  // The section heading and the tile are siblings, so find the hardening table
  // by its Benchmark column rather than by nesting under #hardening.
  const table = Array.from(document.querySelectorAll(".details-table")).find(
    (candidate) => {
      const head = candidate.tHead && candidate.tHead.rows[0];
      if (!head) return false;
      return Array.from(head.cells).some(
        (cell) => cell.textContent.trim().toLowerCase() === "benchmark",
      );
    },
  );

  const tableContainer = table && table.closest(".table-container");
  if (!tableContainer || !tableContainer.filterInput) return;
  hardeningTableContainer = tableContainer;

  document.querySelectorAll(".legend-item").forEach((item) => {
    const label = item.querySelector(".legend-label");
    const count = item.querySelector(".legend-count");
    if (!label || !count) return;

    const status = label.textContent.trim().toLowerCase();
    const token = STATUS_TOKENS[status];
    if (!token) return;

    const group = item.closest(".benchmark-group");
    const heading = group && group.querySelector("h3");
    const benchmark = heading ? heading.textContent.trim() : "";

    item.setAttribute("role", "button");
    item.setAttribute(
      "aria-label",
      `Filter ${benchmark || "all"} for ${status}`,
    );
    item.tabIndex = 0;

    const apply = () => {
      // Filtering for a benchmark that is currently hidden would show nothing,
      // so switch it back on first.
      if (group && group.classList.contains("is-disabled")) {
        setBenchmarkEnabled(group, benchmark, true);
      }

      const parts = [];
      if (benchmark && !/^cumulative results$/i.test(benchmark)) {
        parts.push(`benchmark:"${benchmark}"`);
      }
      parts.push(`status:${token}`);

      tableContainer.filterInput.value = parts.join(" ");
      tableContainer.filterInput.dispatchEvent(
        new Event("input", { bubbles: true }),
      );

      const section = document.getElementById("hardening");
      if (section) {
        section.scrollIntoView({ behavior: "smooth" });
      } else {
        table.scrollIntoView({ behavior: "smooth" });
      }
    };

    item.addEventListener("click", apply);
    item.addEventListener("keydown", (event) => {
      if (event.key === "Enter" || event.key === " ") {
        event.preventDefault();
        apply();
      }
    });
  });

  // Clicking a benchmark name filters the hardening table down to it.
  document.querySelectorAll(".benchmark-group h3").forEach((heading) => {
    const group = heading.closest(".benchmark-group");
    const benchmark = heading.textContent.trim();
    const isOverall = /^cumulative results$/i.test(benchmark);

    heading.setAttribute("role", "button");
    heading.tabIndex = 0;
    heading.setAttribute(
      "aria-label",
      isOverall ? "Show all rows" : `Filter table for ${benchmark}`,
    );

    const apply = () => {
      if (group && group.classList.contains("is-disabled")) {
        setBenchmarkEnabled(group, benchmark, true);
      }

      tableContainer.filterInput.value = isOverall
        ? ""
        : `benchmark:"${benchmark}"`;
      tableContainer.filterInput.dispatchEvent(
        new Event("input", { bubbles: true }),
      );

      const section = document.getElementById("hardening");
      if (section) {
        section.scrollIntoView({ behavior: "smooth" });
      } else {
        table.scrollIntoView({ behavior: "smooth" });
      }
    };

    heading.addEventListener("click", apply);
    heading.addEventListener("keydown", (event) => {
      if (event.key === "Enter" || event.key === " ") {
        event.preventDefault();
        apply();
      }
    });
  });
}

// One eye button per benchmark card (top right). Clicking it excludes that
// benchmark from the cumulative summary and from the hardening table.
function setUpBenchmarkToggles() {
  document
    .querySelectorAll(".sub-benchmarks-grid .benchmark-group")
    .forEach((card) => {
      const heading = card.querySelector("h3");
      if (!heading) return;

      const benchmark = heading.textContent.trim();
      const button = document.createElement("button");
      button.type = "button";
      button.className = "benchmark-toggle";
      button.innerHTML = EYE_ICON;
      button.setAttribute("aria-pressed", "false");
      button.setAttribute(
        "aria-label",
        `Hide ${benchmark} from results`,
      );
      button.title = `Hide ${benchmark} from results`;

      const pin = document.createElement("button");
      pin.type = "button";
      pin.className = "benchmark-pin";
      pin.innerHTML = PIN_ICON;
      pin.setAttribute("aria-pressed", "false");
      pin.setAttribute("aria-label", `Show only ${benchmark}`);
      pin.title = `Show only ${benchmark}`;
      card.appendChild(pin);
      pin.addEventListener("click", () => togglePin(benchmark));

      card.appendChild(button);

      button.addEventListener("click", () => {
        setBenchmarkEnabled(
          card,
          benchmark,
          card.classList.contains("is-disabled"),
        );
      });
    });
}

function setBenchmarkEnabled(card, benchmark, enabled) {
  if (enabled && pinnedBenchmark && benchmark !== pinnedBenchmark) {
    pinnedBenchmark = null;
    disabledBeforePin = null;
    updatePinButtons();
  }

  if (!enabled && benchmark === pinnedBenchmark) {
    pinnedBenchmark = null;
    disabledBeforePin = null;
    updatePinButtons();
  }

  card.classList.toggle("is-disabled", !enabled);

  if (enabled) {
    disabledBenchmarks.delete(benchmark);
  } else {
    disabledBenchmarks.add(benchmark);
  }

  const button = card.querySelector(".benchmark-toggle");
  if (button) {
    button.innerHTML = enabled ? EYE_ICON : EYE_OFF_ICON;
    button.setAttribute("aria-pressed", String(!enabled));
    const label = `${enabled ? "Hide" : "Show"} ${benchmark} in results`;
    button.setAttribute("aria-label", label);
    button.title = label;
  }

  updateCumulative();
  refreshHardeningTable();
}

function cardName(card) {
  const heading = card.querySelector("h3");
  return heading ? heading.textContent.trim() : "";
}

// Pinning shows one benchmark on its own; clicking the pin again restores the
// enabled set from before the pin.
function togglePin(benchmark) {
  const cards = document.querySelectorAll(
    ".sub-benchmarks-grid .benchmark-group",
  );

  if (pinnedBenchmark === benchmark) {
    const restore = disabledBeforePin;
    pinnedBenchmark = null;
    disabledBeforePin = null;
    if (restore) {
      cards.forEach((card) => {
        const name = cardName(card);
        setBenchmarkEnabled(card, name, !restore.has(name));
      });
    }
    updatePinButtons();
    return;
  }

  if (!disabledBeforePin) disabledBeforePin = new Set(disabledBenchmarks);
  cards.forEach((card) => {
    const name = cardName(card);
    setBenchmarkEnabled(card, name, name === benchmark);
  });
  pinnedBenchmark = benchmark;
  updatePinButtons();
}

function updatePinButtons() {
  document
    .querySelectorAll(".sub-benchmarks-grid .benchmark-group")
    .forEach((card) => {
      const pin = card.querySelector(".benchmark-pin");
      if (!pin) return;
      const name = cardName(card);
      const active = pinnedBenchmark === name;
      pin.innerHTML = active ? PIN_FILLED_ICON : PIN_ICON;
      pin.setAttribute("aria-pressed", String(active));
      const label = active ? "Show every benchmark again" : `Show only ${name}`;
      pin.setAttribute("aria-label", label);
      pin.title = label;
    });
}

// Reads the four counts off a benchmark card's legend.
function readBenchmarkCounts(card) {
  const counts = { passed: 0, failed: 0, warning: 0, unknown: 0 };

  card.querySelectorAll(".legend-item").forEach((item) => {
    const color = item.querySelector(".legend-color");
    const count = item.querySelector(".legend-count");
    if (!color || !count) return;

    const key = BENCHMARK_KEYS.find((name) =>
      color.classList.contains(`bg-${name}`),
    );
    if (!key) return;

    counts[key] += parseInt(count.textContent, 10) || 0;
  });

  return counts;
}

// Recomputes the "Cumulative Results" bar and legend from the enabled
// benchmark cards.
function updateCumulative() {
  const overall = document.querySelector(".benchmark-group.overall");
  if (!overall) return;

  const totals = { passed: 0, failed: 0, warning: 0, unknown: 0 };
  document
    .querySelectorAll(".sub-benchmarks-grid .benchmark-group")
    .forEach((card) => {
      if (card.classList.contains("is-disabled")) return;
      const counts = readBenchmarkCounts(card);
      BENCHMARK_KEYS.forEach((key) => {
        totals[key] += counts[key];
      });
    });

  const total = BENCHMARK_KEYS.reduce((sum, key) => sum + totals[key], 0);

  BENCHMARK_KEYS.forEach((key) => {
    const percent = total ? (totals[key] / total) * 100 : 0;
    const segment = overall.querySelector(`.segment.bg-${key}`);
    if (segment) segment.style.width = `${percent}%`;
  });

  overall.querySelectorAll(".legend-item").forEach((item) => {
    const color = item.querySelector(".legend-color");
    const count = item.querySelector(".legend-count");
    const percent = item.querySelector(".legend-percent");
    if (!color || !count || !percent) return;

    const key = BENCHMARK_KEYS.find((name) =>
      color.classList.contains(`bg-${name}`),
    );
    if (!key) return;

    count.textContent = String(totals[key]);
    const rounded = Math.round((total ? (totals[key] / total) * 100 : 0) * 100) / 100;
    percent.textContent = `${rounded}%`;
  });
}

function setUpSort(table) {
  const tbody = table.querySelector("tbody");
  const originalRows = Array.from(tbody.querySelectorAll("tr"));

  table.querySelectorAll("th").forEach((header, index) => {
    header.addEventListener("click", () => {
      // Cycle: unsorted -> ascending -> descending -> back to unsorted.
      const current = header.dataset.sortDirection;
      const next =
        current === "asc" ? "desc" : current === "desc" ? "off" : "asc";

      table
        .querySelectorAll("th")
        .forEach((th) => delete th.dataset.sortDirection);

      if (next === "off") {
        tbody.append(...originalRows);
        refreshStripes(table);
        return;
      }

      header.dataset.sortDirection = next;

      const rows = Array.from(tbody.querySelectorAll("tr"));
      rows.sort((a, b) => {
        const aText = a.cells[index].textContent.trim();
        const bText = b.cells[index].textContent.trim();
        const result = aText.localeCompare(bText, undefined, {
          numeric: true,
          sensitivity: "base",
        });
        return next === "asc" ? result : -result;
      });

      tbody.append(...rows);
      refreshStripes(table);
    });
  });
}

function setUpCollapse(tile) {
  const button = tile.querySelector(".collapse-button");
  if (!button) return;

  const heading = tile.querySelector("h2");
  const title = heading ? heading.textContent.trim() : "section";

  button.addEventListener("click", () => {
    const collapsed = tile.classList.toggle("is-collapsed");
    button.setAttribute("aria-expanded", String(!collapsed));
    button.setAttribute(
      "aria-label",
      `${collapsed ? "Expand" : "Collapse"} ${title}`,
    );
  });
}

const exportWrapper = document.querySelector(".export-wrapper");
const exportMenu = exportWrapper && exportWrapper.querySelector(".export-menu");
const exportButton = exportWrapper && exportWrapper.querySelector(".copy-button");

// The menu is a native <details>, so only the closing needs scripting.
function closeExportMenu() {
  if (exportWrapper) exportWrapper.open = false;
}

// Builds a plain-text summary of the report for the clipboard: a date, a
// short explanation of what this is, then the visible report text - minus
// the sidebar and the "Our Products" tile, which don't make sense outside
// the page itself.
function buildClipboardText() {
  const title = document.title || "AuditTAP report";
  const date = new Date().toLocaleString();

  const content = document.querySelector(".content").cloneNode(true);
  content
    .querySelectorAll(".export-wrapper, .tile-full.hideprint")
    .forEach((el) => el.remove());

  const header =
    `${title}\n` +
    `Exported on ${date}\n` +
    `This is the AuditTAP export from ${title}.\n\n`;

  return header + content.textContent.replace(/\n{3,}/g, "\n\n").trim();
}

// navigator.clipboard rejects on file:// in some browsers, so fall back.
async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (e) {}

  const area = document.createElement("textarea");
  area.value = text;
  area.setAttribute("readonly", "");
  area.style.position = "fixed";
  area.style.top = "-1000px";
  document.body.appendChild(area);
  area.select();

  let copied = false;
  try {
    copied = document.execCommand("copy");
  } catch (e) {}

  area.remove();
  return copied;
}

// Clicking a hash pill copies the full hash.
document.addEventListener("click", (event) => {
  const pill = event.target.closest(".benchmark-hash");
  if (!pill) return;

  const value = pill.dataset.hash;
  if (!value) return;

  copyText(value).then((ok) => {
    if (!ok) return;
    // Lock the width so the pill doesn't jump when the text swaps.
    pill.style.width = `${pill.offsetWidth}px`;
    pill.classList.add("is-copied");
    setTimeout(() => {
      pill.classList.remove("is-copied");
      pill.style.width = "";
    }, 900);
  });
});

if (exportMenu) {
  exportMenu.addEventListener("click", async (event) => {
    const menuButton = event.target.closest("button");

    if (!menuButton) return;

    const action = menuButton.dataset.action;

    if (action === "print") {
      closeExportMenu();
      // Let the menu close before the preview freezes the page.
      requestAnimationFrame(() => window.print());
    }

    if (action === "html") {
      const html = document.documentElement.outerHTML;
      const blob = new Blob([html], { type: "text/html" });
      const url = URL.createObjectURL(blob);
      const downloadLink = document.createElement("a");

      downloadLink.href = url;
      downloadLink.download = "export.html";
      downloadLink.click();

      URL.revokeObjectURL(url);
    }

    if (action === "copy") {
      const copied = await copyText(buildClipboardText());

      menuButton.textContent = copied ? "Copied!" : "Copy failed";

      // Keep the menu open so the confirmation is visible; close it after.
      setTimeout(() => {
        menuButton.textContent = "Copy To Clipboard";
        closeExportMenu();
      }, 1200);
      return;
    }

    closeExportMenu();
  });
}

document.addEventListener("click", (event) => {
  if (exportWrapper && exportWrapper.open && !exportWrapper.contains(event.target)) {
    closeExportMenu();
  }
});

// Printing rasterises the whole page, so the effects the printer can't show
// anyway are switched off for the duration.
window.addEventListener("beforeprint", () => {
  stopAutoScroll();
  document.documentElement.classList.add("is-printing");
});

window.addEventListener("afterprint", () => {
  document.documentElement.classList.remove("is-printing");
});

document.addEventListener("keydown", (event) => {
  if (event.key === "Escape" && exportWrapper && exportWrapper.open) {
    closeExportMenu();
    exportButton.focus();
  }
});
