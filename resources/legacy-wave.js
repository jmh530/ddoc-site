(() => {
    // A stack of phase-shifted harmonics, drawn at the display resolution.
    const canvas = document.querySelector("main .hero > canvas");
    function draw() {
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
    new ResizeObserver(draw).observe(canvas);
    new MutationObserver(draw).observe(document.documentElement, {attributeFilter: ["class"]});
})();
