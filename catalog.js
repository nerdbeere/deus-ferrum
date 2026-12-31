// The pages of commanders and units. Everything can be read without this.

// Films play while they are visible, and show which ability is used.
const film = document.querySelector("#film");
if (film) {
	const buttons = [...document.querySelectorAll(".keys button")];
	const start = (button) => Number(button.dataset.start);
	film.addEventListener("timeupdate", () => {
		const current = buttons.findLast((button) => start(button) <= film.currentTime + 0.05);
		for (const button of buttons) button.classList.toggle("current", button === current);
	});
	for (const button of buttons) {
		button.addEventListener("click", () => {
			const jump = () => { film.currentTime = start(button); };
			if (film.readyState > 0) jump();
			else film.addEventListener("loadedmetadata", jump, { once: true });
			film.play();
		});
	}
	if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
		new IntersectionObserver(([entry]) => {
			if (entry.isIntersecting) film.play().catch(() => {});
			else film.pause();
		}, { threshold: 0.5 }).observe(film);
	}
}

const level = document.querySelector("#level");
if (level) {
	const levels = JSON.parse(level.dataset.levels);
	level.addEventListener("input", () => {
		const factors = levels[level.value - 1];
		document.querySelector("#level-shown").textContent = level.value;
		for (const value of document.querySelectorAll("[data-grows]")) {
			const now = value.dataset.base * factors[value.dataset.grows];
			value.textContent = Math.round(now).toLocaleString(document.documentElement.lang);
			// The bar compares with the others at the same level, so it stays.
		}
	});
}

const table = document.querySelector("#units");
if (table) {
	const body = table.tBodies[0];
	const rows = [...body.rows];
	const chips = [...document.querySelectorAll(".chips button")];
	const search = document.querySelector("#search");

	const show = () => {
		const group = chips.find((chip) => chip.ariaPressed === "true").dataset.group;
		const words = search.value.trim().toLowerCase();
		for (const row of rows) {
			row.hidden = Boolean(group && row.dataset.group !== group) || !row.cells[0].dataset.value.toLowerCase().includes(words);
		}
		document.querySelector("#nothing").hidden = rows.some((row) => !row.hidden);
	};
	search.addEventListener("input", show);
	for (const chip of chips) {
		chip.addEventListener("click", () => {
			for (const other of chips) other.ariaPressed = String(other === chip);
			show();
		});
	}

	for (const head of table.tHead.rows[0].cells) {
		const button = head.firstElementChild;
		const isNumber = button.dataset.kind === "number";
		button.addEventListener("click", () => {
			// Numbers start with the largest one, names with A.
			const first = isNumber ? "descending" : "ascending";
			const second = isNumber ? "ascending" : "descending";
			const order = head.ariaSort === first ? second : first;
			for (const other of table.tHead.rows[0].cells) other.ariaSort = "none";
			head.ariaSort = order;
			const value = (row) => row.cells[head.cellIndex].dataset.value;
			const sign = order === "ascending" ? 1 : -1;
			rows.sort((a, b) => {
				if (!isNumber) return sign * value(a).localeCompare(value(b));
				// Those without a value come last either way.
				const [x, y] = [Number(value(a)), Number(value(b))];
				return (x < 0) - (y < 0) || sign * (x - y);
			});
			body.append(...rows);
		});
	}
}
