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
});
document.addEventListener("click", event => {
    if ((!menu.contains(event.target) && !sidebar.contains(event.target)) ||
        event.target.closest("nav a")) navigation(false);
});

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

const outline = $(".layout > .ddoc-site-outline > details");
if (outline) {
    const sections = Array.from(outline.querySelectorAll("a"), link =>
        [link, document.getElementById(decodeURIComponent(link.hash.slice(1)))]);
    function highlight() {
        let active;
        for (const [link, target] of sections) {
            if (target && target.getBoundingClientRect().top <= 115) active = link;
        }
        for (const [link] of sections) link.classList.toggle("current", link === active);
    }
    const compact = matchMedia("(max-width:1150px)");
    const toggleOutline = () => { outline.open = !compact.matches; };
    compact.addEventListener("change", toggleOutline);
    outline.addEventListener("click", event => {
        if (compact.matches && event.target.closest("a")) outline.open = false;
    });
    toggleOutline();
    highlight();
    window.addEventListener("scroll", highlight, {passive: true});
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
