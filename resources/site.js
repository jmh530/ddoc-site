const $ = selector => document.querySelector(selector);
const menu = $(".menu");
const sidebar = $("#ddoc-site-sidebar");
const dialog = $("body > dialog");
const input = $("dialog input");
const results = $("#ddoc-site-results");

function navigation(open) {
    sidebar.classList.toggle("open", open);
    menu.setAttribute("aria-expanded", String(open));
}
menu.onclick = () => navigation(!sidebar.classList.contains("open"));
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
    if (event.key === "Escape") navigation(false);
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

// A stack of phase-shifted harmonics, drawn at the display resolution.
const canvas = $(".hero canvas");
function draw() {
    if (!canvas) return;
    const dark = document.documentElement.classList.contains("dark");
    const ctx = canvas.getContext("2d");
    const w = canvas.width = canvas.clientWidth * devicePixelRatio;
    const h = canvas.height = canvas.clientHeight * devicePixelRatio;
    ctx.scale(w / 520, h / 340);
    for (let i = 0; i < 520; i += 16) {
        for (let j = 10; j < 340; j += 16) {
            const opacity = Math.max(0, 1 - ((i-260)/260)**2 - ((j-170)/170)**2);
            ctx.fillStyle = "rgba(123,123,190," + opacity * .45 + ")";
            ctx.fillRect(i,j,1.6,1.6);
        }
    }
    const grad = ctx.createLinearGradient(16,0,505,0);
    grad.addColorStop(0,"rgba(82,72,244,0)");
    grad.addColorStop(.19,dark ? "#9c87ff" : "#6841ef");
    grad.addColorStop(.48,dark ? "#827aff" : "#4935ed");
    grad.addColorStop(.75,"#128eef");
    grad.addColorStop(.89,"#10bdbd");
    grad.addColorStop(1,"rgba(16,189,189,0)");
    ctx.strokeStyle = grad;
    for (let j = 0; j <= 42; j++) {
        ctx.beginPath();
        const t = j / 42;
        for (let i = 0; i <= 520; i++) {
            const x = (i-260)/260;
            const phase = x*9.4 + t*3.3;
            const envelope = Math.exp(-3*x*x);
            const value = Math.sin(phase) + .36*Math.sin(phase*1.8 - t*2.6)
                          + .17*Math.cos(phase*3 + t*2);
            const y = 168 + (t-.5)*80 + envelope*83*value;
            ctx.lineTo(i,y);
        }
        ctx.globalAlpha = .35 + .55*t;
        ctx.lineWidth = 1.25;
        ctx.stroke();
    }
}
if (canvas) new ResizeObserver(draw).observe(canvas);
function theme(dark) {
    document.documentElement.classList.toggle("dark", dark);
    $(".theme use").setAttribute("href", dark ? "#i-sun" : "#i-moon");
    draw();
}
try { theme(localStorage.getItem("ddoc-site-theme") === "dark"); } catch { theme(false); }
$(".theme").onclick = () => {
    const dark = !document.documentElement.classList.contains("dark");
    theme(dark);
    try { localStorage.setItem("ddoc-site-theme", dark ? "dark" : "light"); } catch {}
};
