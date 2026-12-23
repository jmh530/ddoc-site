const $ = selector => document.querySelector(selector);
const menu = $(".menu");
const sidebar = $("#ddoc-site-sidebar");
const dialog = $("body > dialog");
const input = $("dialog input");
const results = $("#ddoc-site-results");
const compact = matchMedia("(max-width:960px)");

const currentPage = sidebar.querySelector("a[aria-current]");
function revealPage() {
    if (!currentPage || !sidebar.clientHeight) return;
    const bottom = currentPage.offsetTop + currentPage.offsetHeight;
    if (bottom > sidebar.clientHeight) sidebar.scrollTop = bottom - sidebar.clientHeight + 12;
}
revealPage();
window.addEventListener("resize", revealPage);

function navigation(open) {
    sidebar.classList.toggle("open", open);
    menu.setAttribute("aria-expanded", String(open));
    if (open) currentPage?.focus();
}
menu.onclick = () => navigation(!sidebar.classList.contains("open"));
compact.addEventListener("change", () => navigation(false));
document.addEventListener("focusin", event => {
    if (!sidebar.contains(event.target) && !menu.contains(event.target)) navigation(false);
    if (event.target.matches(":focus-visible")) revealTableFocus(event.target);
});
document.addEventListener("click", event => {
    if ((!menu.contains(event.target) && !sidebar.contains(event.target)) ||
        event.target.closest("nav a")) navigation(false);
});

// Native focus scrolling can leave a link or its outline partially clipped.
// Move only the table so the sticky navigation keeps its vertical clearance.
function revealTableFocus(target) {
    const box = target.closest(".scroll");
    if (!box || box === target || box.scrollWidth <= box.clientWidth) return;
    const rect = target.getBoundingClientRect();
    if (rect.width > box.clientWidth) return;
    const left = box.getBoundingClientRect().left + box.clientLeft;
    const right = left + box.clientWidth;
    const gap = Math.min(5, (box.clientWidth - rect.width) / 2); // Outline and offset.
    if (rect.left < left + gap) box.scrollLeft += rect.left - left - gap;
    else if (rect.right > right - gap) box.scrollLeft += rect.right - right + gap;
}

function search() {
    const query = input.value.trim().toLowerCase();
    const matches = [];
    for (const [label, href, section, alias] of entries) {
        if ((section + "." + label).toLowerCase().includes(query))
            matches.push([label, href, section]);
        else if (alias && (section + "." + alias).toLowerCase().includes(query))
            matches.push([alias, href, section]);
    }
    if (query) {
        const rank = ([label]) => label.toLowerCase() === query ? 0 :
            label.toLowerCase().startsWith(query) ? 1 : 2;
        matches.sort((a, b) => rank(a) - rank(b));
    }
    results.replaceChildren();
    for (const [label, href, section] of matches) {
        const a = document.createElement("a");
        a.href = href;
        a.textContent = label;
        const hint = document.createElement("small");
        hint.textContent = section;
        a.append(hint);
        a.onclick = () => dialog.close();
        results.append(a);
    }
    if (!matches.length) results.textContent = "No matching guides or API symbols.";
    dialog.scrollTop = 0;
}
$(".search").onclick = () => {
    navigation(false);
    input.value = "";
    search();
    dialog.showModal();
    input.focus();
};
input.oninput = search;
$(".close").onclick = () => dialog.close();
dialog.onclick = event => { if (event.target === dialog) dialog.close(); };
document.addEventListener("keydown", event => {
    if (event.key === "Escape" && sidebar.classList.contains("open")) {
        navigation(false);
        menu.focus();
    }
    if ($(".jump[open]")) return;
    if (!dialog.open) {
        if (event.key === "/" || (event.key === "k" && (event.ctrlKey || event.metaKey))) {
            event.preventDefault();
            $(".search").click();
        }
        return;
    }
    if (event.key === "Enter" && event.target === input) results.firstElementChild?.click();
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
        event.preventDefault();
        const next = event.key === "ArrowDown" ? event.target.nextElementSibling :
                                                 event.target.previousElementSibling;
        (event.target === input ? results.firstElementChild : next || input)?.focus();
    }
});

for (const button of document.querySelectorAll(".copy")) {
    button.onclick = async () => {
        const pre = button.parentElement.nextElementSibling;
        try {
            await navigator.clipboard.writeText(pre.textContent);
            button.lastChild.textContent = " Copied";
        } catch {
            const range = document.createRange();
            range.selectNodeContents(pre);
            window.getSelection().removeAllRanges();
            window.getSelection().addRange(range);
            button.lastChild.textContent = " Selected";
        }
        setTimeout(() => button.lastChild.textContent = " Copy", 1800);
    };
}

// A single outline link can represent several Ddoc declaration anchors.
function sectionTargets(links, targets) {
    const sections = [];
    for (const target of targets) {
        const link = links.get(target.id) || links.get(target.id.replace(/\.\d+$/, ""));
        if (link) sections.push({target, link});
    }
    return sections;
}

// Find the last heading above the reading position without measuring every
// declaration on scroll. Short final sections may never reach the toolbar.
function currentSection(sections, top, atEnd = false) {
    let lo = 0, hi = sections.length;
    while (lo < hi) {
        const mid = Math.floor((lo + hi) / 2);
        if (sections[mid].target.getBoundingClientRect().top <= top) lo = mid + 1;
        else hi = mid;
    }
    if (atEnd && sections.length) {
        // Prefer a deep link when several final headings share one scroll position.
        let first = lo;
        while (first && sections[first - 1].target.getBoundingClientRect().top >= top - 24)
            --first;
        for (let i = first; i < sections.length; ++i)
            if (sections[i].target.matches(":target")) return sections[i].link;
        lo = sections.length;
    }
    if (!lo) return;
    // Prefer a targeted name on a shared row, otherwise use its first name.
    let i = lo - 1;
    const y = sections[i].target.getBoundingClientRect().top;
    while (i && !sections[i].target.matches(":target") &&
           sections[i - 1].target.getBoundingClientRect().top === y) --i;
    return sections[i].link;
}

const outline = $("main details.ddoc-site-outline");
if (outline) {
    const mobileTrigger = $(".contents");
    const header = $("body > header");
    const bar = document.createElement("div");
    bar.className = "article-bar";
    bar.innerHTML = '<div class="location"><span></span><strong></strong>' +
        '<button aria-haspopup="dialog" aria-expanded="false">On this page ' +
        '<svg class="icon" aria-hidden="true" viewBox="0 0 24 24"><path d="m6 9 6 6 6-6"/></svg></button></div>';
    const trigger = bar.querySelector("button");
    const title = bar.querySelector("span");
    title.textContent = ($("main .module-name") || currentPage).textContent;
    title.title = title.textContent;
    const section = bar.querySelector("strong");
    $("main").prepend(bar);
    const jump = document.createElement("dialog");
    jump.className = "jump";
    jump.setAttribute("aria-label", "On this page");
    jump.innerHTML = '<div class="query">On this page<button class="close" aria-label="Close">×</button></div>';
    jump.append(outline.querySelector("div").cloneNode(true));
    bar.append(jump);
    const links = new Map(Array.from(jump.querySelectorAll("a"), link =>
        [decodeURIComponent(link.hash.slice(1)), link]));
    const targets = sectionTargets(links,
        document.querySelectorAll("main h2[id], main .ddoc_member_header > a[id]"));
    let visibleTargets;
    function refreshTargets() {
        // A closed author-supplied details element gives its headings zero
        // coordinates, breaking the document order used by the binary search.
        visibleTargets = targets.filter(({target}) => target.getClientRects().length);
        updateBar();
    }
    let active;
    function updateBar() {
        const bottom = header.getBoundingClientRect().bottom;
        const visible = outline.getBoundingClientRect().bottom <= bottom;
        mobileTrigger.hidden = !compact.matches || !visible;
        bar.hidden = !visible;
        if (!visible) {
            if (jump.open) jump.close();
            return;
        }
        const edge = compact.matches ? bottom : trigger.getBoundingClientRect().bottom;
        const root = document.documentElement;
        const atEnd = root.scrollHeight - root.clientHeight - root.scrollTop <= 1;
        const next = currentSection(visibleTargets, edge + 24, atEnd);
        if (active === next) return;
        active?.removeAttribute("aria-current");
        active = next;
        active?.setAttribute("aria-current", "location");
        section.textContent = active?.textContent || "";
        section.title = section.textContent;
    }
    trigger.onclick = mobileTrigger.onclick = () => {
        if (jump.open) return jump.close();
        navigation(false);
        updateBar();
        if (compact.matches) jump.showModal();
        else jump.show();
        trigger.setAttribute("aria-expanded", "true");
        const selected = active || jump.querySelector("a");
        selected.focus({preventScroll: true});
        jump.scrollTop = selected.offsetTop - (jump.clientHeight - selected.offsetHeight) / 2;
    };
    jump.onclose = () => trigger.setAttribute("aria-expanded", "false");
    jump.onclick = event => {
        if (event.target === jump || event.target.closest("a,button")) jump.close();
    };
    function dismiss(event) {
        if (jump.open && !compact.matches && !bar.contains(event.target)) jump.close();
    }
    document.addEventListener("click", dismiss);
    document.addEventListener("focusin", dismiss);
    document.addEventListener("keydown", event => {
        if (jump.open && event.key === "Escape" && !compact.matches) {
            jump.close();
            trigger.focus();
        }
    });
    compact.addEventListener("change", () => {
        if (jump.open) jump.close();
        updateBar();
    });
    refreshTargets();
    window.addEventListener("scroll", updateBar, {passive: true});
    window.addEventListener("resize", refreshTargets);
    $("main").addEventListener("toggle", event => {
        if (event.target.tagName === "DETAILS") refreshTargets();
    }, true);
    window.addEventListener("hashchange", updateBar);
}

function theme(dark) {
    document.documentElement.classList.toggle("dark", dark);
    $(".theme use").setAttribute("href", dark ? "#i-sun" : "#i-moon");
}
try { theme(localStorage.getItem("ddoc-site-theme") === "dark"); } catch { theme(false); }
$(".theme").onclick = () => {
    const dark = !document.documentElement.classList.contains("dark");
    theme(dark);
    try { localStorage.setItem("ddoc-site-theme", dark ? "dark" : "light"); } catch {}
};
