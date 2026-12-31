(function () {
	const GAME = "https://trench-line.onrender.com";
	// The game's free server falls asleep when nobody plays. Knock as soon as someone visits, so it's usually up by the time they press Play.
	let awakeAt = 0, knocking = false, wanted = null;
	const fresh = () => Date.now() - awakeAt < 10 * 60000;
	function knock() {
		if (knocking || fresh()) return;
		knocking = true;
		const i = new Image();
		i.onload = () => { knocking = false; awakeAt = Date.now(); if (wanted) location.href = wanted; };
		i.onerror = () => { knocking = false; setTimeout(knock, 3000); };
		i.src = GAME + "/index.icon.png?knock=" + Date.now();
	}
	knock();
	const notes = [...document.querySelectorAll("[data-note]")], was = notes.map((n) => n.textContent);
	let giveUp;
	for (const a of document.querySelectorAll("[data-play]")) a.addEventListener("click", (e) => {
		if (e.ctrlKey || e.metaKey || e.shiftKey || fresh()) return;
		e.preventDefault();
		wanted = a.href;
		notes.forEach((n) => { n.textContent = "Setting up the table. This can take up to a minute."; });
		document.body.classList.add("waiting");
		knock();
		clearTimeout(giveUp);
		giveUp = setTimeout(() => { location.href = a.href; }, 75000);
	});
	addEventListener("pageshow", () => { wanted = null; clearTimeout(giveUp); document.body.classList.remove("waiting"); notes.forEach((n, i) => { n.textContent = was[i]; }); });

	// The film behind the title
	const film = document.getElementById("film"), hold = document.getElementById("hold");
	const calm = matchMedia("(prefers-reduced-motion: reduce)").matches || (navigator.connection && navigator.connection.saveData);
	const label = () => { hold.textContent = film.paused ? "Play video" : "Pause video"; };
	film.addEventListener("play", label); film.addEventListener("pause", label);
	let stopped = calm;
	hold.hidden = false; label();
	hold.addEventListener("click", () => { stopped = !film.paused; stopped ? film.pause() : film.play(); });
	new IntersectionObserver(([e]) => { if (!e.isIntersecting) film.pause(); else if (!stopped) film.play().catch(() => {}); }).observe(film);

	// The screen beside the steps shows the step being read
	const shots = document.querySelectorAll(".screen img"), steps = document.querySelectorAll("[data-step]");
	const seen = new IntersectionObserver((es) => { for (const e of es) if (e.isIntersecting) { shots.forEach((s, i) => s.classList.toggle("on", i === +e.target.dataset.step)); steps.forEach((s) => s.classList.toggle("on", s === e.target)); } }, { rootMargin: "-45% 0px -45% 0px" });
	steps.forEach((s) => seen.observe(s));
}());
