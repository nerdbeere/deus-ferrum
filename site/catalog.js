// The pages of commanders and the unit database. Everything can be read without this.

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

const tiles = document.querySelector("#tiles");
if (tiles) {
	const MOST = 4;
	const find = (selector) => document.querySelector(selector);
	const [table, search, sort, tray, dialog] = ["#table", "#search", "#sort", "#tray", "#comparison"].map(find);
	const body = table.querySelector("tbody");
	const heads = [...table.querySelectorAll("thead th")];
	const keyOf = (head) => head.firstElementChild.dataset.sort;
	// Every unit is there twice: as a tile and as a row, which has the numbers.
	const units = [...body.rows].map((row, place) => ({
		id: row.dataset.id,
		name: row.dataset.name,
		group: row.dataset.group,
		row,
		tile: tiles.children[place],
		cells: Object.fromEntries([...row.querySelectorAll("td")].map((cell) => [cell.dataset.key, cell])),
	}));
	const value = (unit, key) => Number(unit.cells[key].dataset.value);
	const pressed = (buttons, chosen) => { for (const button of buttons) button.ariaPressed = String(button === chosen); };
	const groups = [...find("#groups").children];
	const views = [...find("#views").children];

	// The address keeps what is shown, so that it can be shared.
	const address = new URLSearchParams(location.search);
	const state = {
		group: address.get("group") ?? "",
		q: address.get("q") ?? "",
		sort: address.get("sort") ?? "",
		view: address.get("view") ?? "tiles",
		compare: (address.get("compare") ?? "").split(",").filter((id) => units.some((unit) => unit.id === id)).slice(0, MOST),
	};
	if (!groups.some((chip) => chip.dataset.group === state.group)) state.group = "";
	if (![...sort.options].some((option) => option.value === state.sort.replace("-", ""))) state.sort = "";

	let shownOrder = "";
	const show = () => {
		// "-" turns the usual order around: numbers from the largest, names from A.
		const isTurned = state.sort.startsWith("-");
		const key = state.sort.replace("-", "");
		const isNumber = key && key !== "name";
		const sign = isTurned ? -1 : 1;
		const order = key ? units.toSorted((a, b) => {
			if (!isNumber) return sign * a.name.localeCompare(b.name);
			// Those without a value come last either way.
			const [x, y] = [value(a, key), value(b, key)];
			return (x < 0) - (y < 0) || sign * (y - x);
		}) : units;
		const words = state.q.trim().toLowerCase();
		let count = 0;
		for (const unit of order) {
			const isShown = (!state.group || unit.group === state.group) && unit.name.toLowerCase().includes(words);
			unit.row.hidden = unit.tile.hidden = !isShown;
			count += isShown;
			unit.tile.querySelector("input").checked = state.compare.includes(unit.id);
		}
		if (state.sort !== shownOrder) {
			shownOrder = state.sort;
			tiles.append(...order.map((unit) => unit.tile));
			body.append(...order.map((unit) => unit.row));
		}
		find("#nothing").hidden = count > 0;
		pressed(groups, groups.find((chip) => chip.dataset.group === state.group));
		pressed(views, views.find((chip) => chip.dataset.view === state.view) ?? views[0]);
		tiles.classList.toggle("away", state.view === "table");
		table.classList.toggle("shown", state.view === "table");
		sort.value = key;
		if (search.value !== state.q) search.value = state.q;
		for (const head of heads) {
			head.ariaSort = keyOf(head) !== key ? "none" : isNumber !== isTurned ? "descending" : "ascending";
		}

		tray.hidden = state.compare.length === 0;
		find("#compare").disabled = state.compare.length < 2;
		tray.firstElementChild.replaceChildren(...state.compare.map((id) => {
			const unit = units.find((one) => one.id === id);
			const button = document.createElement("button");
			button.type = "button";
			button.append(unit.tile.querySelector("img").cloneNode(), unit.name);
			button.addEventListener("click", () => change({ compare: state.compare.filter((one) => one !== id) }));
			return button;
		}));

		const next = new URLSearchParams();
		for (const [name, now] of Object.entries(state)) {
			if (String(now) && !(name === "view" && now !== "table")) next.set(name, String(now));
		}
		history.replaceState(null, "", `${location.pathname}${next.size ? `?${next}`.replaceAll("%2C", ",") : ""}${location.hash}`);
	};
	const change = (what) => { Object.assign(state, what); show(); };

	search.addEventListener("input", () => change({ q: search.value }));
	sort.addEventListener("change", () => change({ sort: sort.value }));
	for (const chip of groups) chip.addEventListener("click", () => change({ group: chip.dataset.group }));
	for (const chip of views) chip.addEventListener("click", () => change({ view: chip.dataset.view }));
	for (const head of heads) {
		head.firstElementChild.addEventListener("click", () => {
			const key = keyOf(head);
			change({ sort: state.sort === key ? `-${key}` : key });
		});
	}
	for (const { id, tile } of units) {
		tile.querySelector("input").addEventListener("change", ({ target }) => {
			const others = state.compare.filter((one) => one !== id);
			// The first one makes room for a fifth.
			change({ compare: target.checked ? [...others, id].slice(-MOST) : others });
		});
	}

	find("#compare").addEventListener("click", () => {
		const chosen = state.compare.map((id) => units.find((unit) => unit.id === id));
		const make = (tag, ...content) => {
			const node = document.createElement(tag);
			node.append(...content);
			return node;
		};
		const names = make("tr", make("th"), ...chosen.map((unit) => make("th", unit.tile.querySelector("img").cloneNode(), unit.name)));
		const lines = heads.slice(1).map((head) => {
			const key = keyOf(head);
			const values = chosen.map((unit) => value(unit, key));
			const most = Math.max(...values);
			return make("tr", make("th", head.textContent), ...chosen.map((unit, place) => {
				const bar = make("i");
				bar.style.width = `${Math.max(0, values[place]) / Math.max(most, 1e-9) * 100}%`;
				const cell = make("td", unit.cells[key].textContent, bar);
				// More metal is not better.
				cell.classList.toggle("best", key !== "metal" && most > 0 && values[place] === most);
				return cell;
			}));
		});
		dialog.querySelector(".scroll").replaceChildren(make("table", make("thead", names), make("tbody", ...lines)));
		dialog.showModal();
	});
	dialog.addEventListener("click", ({ target }) => { if (target === dialog) dialog.close(); });
	show();
}
