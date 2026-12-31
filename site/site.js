// The menu and the moving pictures of all pages. Everything can be read without this.
const isCalm = matchMedia("(prefers-reduced-motion: reduce)").matches;

// ------------------------------------------------------------------------- menu
{
	const root = document.documentElement;
	const top = document.querySelector(".top");
	const burger = top.querySelector(".burger");
	const language = top.querySelector(".language");
	const folds = [...top.querySelectorAll(".unfold")];

	const open = (isOpen) => {
		root.classList.toggle("menu-open", isOpen);
		burger.ariaExpanded = String(isOpen);
		if (isOpen) language.open = false;
	};
	const fold = (except) => {
		for (const button of folds) if (button !== except) button.ariaExpanded = "false";
	};
	burger.addEventListener("click", () => open(!root.classList.contains("menu-open")));
	for (const button of folds) {
		button.addEventListener("click", () => {
			fold(button);
			button.ariaExpanded = String(button.ariaExpanded !== "true");
		});
	}
	top.querySelector("#menu").addEventListener("click", ({ target }) => { if (target.closest("a")) open(false); });
	document.addEventListener("click", ({ target }) => {
		if (!target.closest(".folds")) fold();
		if (!target.closest(".language")) language.open = false;
	});
	document.addEventListener("keydown", ({ key }) => {
		if (key !== "Escape") return;
		if (language.open) {
			language.open = false;
			language.querySelector("summary").focus();
		}
		folds.find((button) => button.ariaExpanded === "true")?.focus();
		fold();
		if (root.classList.contains("menu-open")) {
			open(false);
			burger.focus();
		}
	});
	const settle = () => top.classList.toggle("solid", scrollY > 40);
	addEventListener("scroll", settle, { passive: true });
	settle();
}

// ----------------------------------------------------------------------- scenes
{
	const visible = new Set();
	const scenes = [...document.querySelectorAll(".scene")];
	const pointer = { x: 0, y: 0, toX: 0, toY: 0 };
	let isWaiting = false;

	// How far the page has moved over a scene, for the layers in style.css.
	const place = (scene) => {
		const box = scene.getBoundingClientRect();
		if ("pinned" in scene.dataset) {
			const way = Math.max(1, box.height - innerHeight);
			scene.style.setProperty("--p", Math.min(1, Math.max(0, -box.top / way)).toFixed(4));
		} else {
			const shift = scene.classList.contains("hero") ? -box.top / box.height : (innerHeight - box.top) / (innerHeight + box.height) - 0.5;
			scene.style.setProperty("--s", Math.min(1, Math.max(-0.5, shift)).toFixed(4));
		}
		scene.style.setProperty("--mx", pointer.x.toFixed(3));
		scene.style.setProperty("--my", pointer.y.toFixed(3));
	};
	const draw = () => {
		isWaiting = false;
		pointer.x += (pointer.toX - pointer.x) * 0.07;
		pointer.y += (pointer.toY - pointer.y) * 0.07;
		for (const scene of visible) place(scene);
		if (Math.abs(pointer.toX - pointer.x) + Math.abs(pointer.toY - pointer.y) > 0.004) wake();
	};
	const wake = () => {
		if (isWaiting || visible.size === 0) return;
		isWaiting = true;
		requestAnimationFrame(draw);
	};

	// Sparks that rise, only while they can be seen.
	const spark = (canvas) => {
		const pen = canvas.getContext("2d");
		const isCold = Boolean(canvas.closest(".ash"));
		const colors = isCold ? ["#8b93a8", "#5d6478", "#ff7a2a"] : ["#ff6a1a", "#ff9a3c", "#ffc46b"];
		let sparks = [], last = 0, isOn = false;
		const start = (one, isFirst) => Object.assign(one, {
			x: Math.random() * canvas.width,
			y: isFirst ? Math.random() * canvas.height : canvas.height + 10,
			size: 1 + Math.random() ** 3 * 5,
			speed: (isCold ? -1 : 1) * (16 + Math.random() * 60),
			phase: Math.random() * 6.3,
			color: colors[Math.random() < 0.08 ? 2 : Math.floor(Math.random() * 2)],
		});
		new ResizeObserver(() => {
			canvas.width = canvas.clientWidth;
			canvas.height = canvas.clientHeight;
			sparks = Array.from({ length: Math.min(90, canvas.width / 14) }, () => start({}, true));
		}).observe(canvas);
		const step = (now) => {
			if (!isOn) return;
			const time = Math.min(0.05, (now - last) / 1000);
			last = now;
			pen.clearRect(0, 0, canvas.width, canvas.height);
			for (const one of sparks) {
				one.y -= one.speed * time;
				one.x += Math.sin(now / 900 + one.phase) * 14 * time + pointer.x * one.size * 6 * time;
				if (one.y < -10) start(one);
				// Ash falls.
				else if (one.y > canvas.height + 12) { start(one); one.y = -8; }
				pen.globalAlpha = 0.35 + 0.6 * Math.abs(Math.sin(now / 500 + one.phase));
				pen.fillStyle = one.color;
				pen.save();
				pen.translate(one.x, one.y);
				pen.rotate(one.phase + now / 1400);
				pen.fillRect(-one.size / 2, -one.size, one.size, one.size * 1.7);
				pen.restore();
			}
			requestAnimationFrame(step);
		};
		return (isSeen) => {
			if (isSeen === isOn) return;
			isOn = isSeen;
			last = performance.now();
			if (isOn) requestAnimationFrame(step);
		};
	};

	if (!isCalm) {
		const sparks = new Map(scenes.map((scene) => [scene, scene.querySelector(".embers")]).filter(([, canvas]) => canvas).map(([scene, canvas]) => [scene, spark(canvas)]));
		const watch = new IntersectionObserver((entries) => {
			for (const { target, isIntersecting } of entries) {
				if (isIntersecting) visible.add(target);
				else visible.delete(target);
				sparks.get(target)?.(isIntersecting);
			}
			wake();
		});
		for (const scene of scenes) watch.observe(scene);
		addEventListener("scroll", wake, { passive: true });
		addEventListener("resize", wake);
		if (matchMedia("(hover: hover)").matches) {
			addEventListener("pointermove", ({ clientX, clientY }) => {
				pointer.toX = clientX / innerWidth * 2 - 1;
				pointer.toY = clientY / innerHeight * 2 - 1;
				wake();
			}, { passive: true });
		}
	}
}

// ------------------------------------------------------------------------ films
{
	// Backgrounds play only while they can be seen.
	const watch = new IntersectionObserver((entries) => {
		for (const { target, isIntersecting } of entries) {
			if (isIntersecting) target.play().catch(() => { /* Not allowed: then the picture stays. */ });
			else target.pause();
		}
	});
	if (!isCalm) for (const loop of document.querySelectorAll(".loop")) watch.observe(loop);

	const play = document.querySelector(".play");
	play?.addEventListener("click", (event) => {
		event.preventDefault();
		const screen = document.querySelector(".screen");
		const film = screen.querySelector("video");
		film.src = play.href;
		screen.showModal();
		film.play().catch(() => { /* The player has a button of its own. */ });
		screen.addEventListener("close", () => film.pause(), { once: true });
		screen.addEventListener("click", ({ target }) => { if (target === screen) screen.close(); });
	});
}

// ------------------------------------------------- one commander at a time (home page)
{
	const picker = document.querySelector(".picker");
	const tabs = picker ? [...picker.children] : [];
	const select = (tab) => {
		for (const other of tabs) {
			const isChosen = other === tab;
			other.ariaSelected = String(isChosen);
			other.tabIndex = isChosen ? 0 : -1;
			document.getElementById(other.dataset.stage).hidden = !isChosen;
		}
		// The whole section takes the color of the commander.
		picker.parentElement.style.setProperty("--own", tab.style.getPropertyValue("--own"));
	};
	if (picker) picker.role = "tablist";
	for (const [place, tab] of tabs.entries()) {
		tab.role = "tab";
		tab.setAttribute("aria-controls", tab.dataset.stage);
		document.getElementById(tab.dataset.stage).role = "tabpanel";
		tab.addEventListener("click", (event) => {
			// With Ctrl or Cmd, the page of the commander still opens in a new tab.
			if (event.ctrlKey || event.metaKey || event.shiftKey) return;
			event.preventDefault();
			select(tab);
		});
		tab.addEventListener("keydown", ({ key }) => {
			const step = { ArrowRight: 1, ArrowLeft: -1 }[key];
			if (!step) return;
			const next = tabs[(place + step + tabs.length) % tabs.length];
			select(next);
			next.focus();
		});
	}
	if (tabs.length) select(tabs[0]);
}
