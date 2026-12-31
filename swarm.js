// The demo on the page about the technology: thousands of units, one field of directions.
// A small copy of the idea in `rust/sim`, not the code of the game.
{
	const demo = document.querySelector(".demo");
	const canvas = demo.querySelector("canvas");
	const pen = canvas.getContext("2d");
	const output = demo.querySelector("output");
	const showField = demo.querySelector("#show-field");
	const count = demo.querySelector("#count");
	const tools = [...demo.querySelectorAll("[data-tool]")];

	const CELL = 16;
	const [WIDTH, HEIGHT] = [canvas.width, canvas.height];
	const [COLUMNS, ROWS] = [WIDTH / CELL, HEIGHT / CELL];
	const CELLS = COLUMNS * ROWS;
	const MOST = 5000;
	const GAP = 5.4;
	const SPEED = 2.3;
	const FAR = 1e9;
	const AROUND = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, Math.SQRT2], [-1, 1, Math.SQRT2], [1, -1, Math.SQRT2], [-1, -1, Math.SQRT2]];

	const wall = new Uint8Array(CELLS);
	const way = new Float32Array(CELLS);
	const toX = new Float32Array(CELLS);
	const toY = new Float32Array(CELLS);
	const x = new Float32Array(MOST);
	const y = new Float32Array(MOST);
	const vx = new Float32Array(MOST);
	const vy = new Float32Array(MOST);
	const goal = { x: 1080, y: 320 };
	let amount = Number(count.value);
	let tool = "send";
	let pathTime = 0;
	let stepTime = 0;

	const cellAt = (px, py) => {
		const column = Math.min(COLUMNS - 1, Math.max(0, Math.floor(px / CELL)));
		const row = Math.min(ROWS - 1, Math.max(0, Math.floor(py / CELL)));
		return row * COLUMNS + column;
	};
	const isWall = (px, py) => px < 0 || py < 0 || px >= WIDTH || py >= HEIGHT || wall[cellAt(px, py)] === 1;

	// -------------------------------------------------------------------- field

	// The way from every cell to the goal, from the goal outwards. Cells wait in buckets,
	// sorted by their way.
	const solve = () => {
		const start = performance.now();
		way.fill(FAR);
		const first = cellAt(goal.x, goal.y);
		way[first] = 0;
		const buckets = [[first]];
		for (let k = 0; k < buckets.length; k++) {
			for (const cell of buckets[k] ?? []) {
				if (Math.floor(way[cell]) !== k) continue;
				const column = cell % COLUMNS;
				const row = (cell - column) / COLUMNS;
				for (const [dx, dy, length] of AROUND) {
					const [c, r] = [column + dx, row + dy];
					if (c < 0 || r < 0 || c >= COLUMNS || r >= ROWS) continue;
					const next = r * COLUMNS + c;
					// Nobody cuts a corner.
					if (wall[next] || wall[row * COLUMNS + c] || wall[r * COLUMNS + column]) continue;
					const total = way[cell] + length;
					if (total >= way[next]) continue;
					way[next] = total;
					(buckets[Math.floor(total)] ??= []).push(next);
				}
			}
		}
		for (let cell = 0; cell < CELLS; cell++) {
			const column = cell % COLUMNS;
			const row = (cell - column) / COLUMNS;
			let [best, bx, by] = [way[cell], 0, 0];
			for (const [dx, dy, length] of AROUND) {
				const [c, r] = [column + dx, row + dy];
				if (c < 0 || r < 0 || c >= COLUMNS || r >= ROWS) continue;
				if (dx && dy && (wall[row * COLUMNS + c] || wall[r * COLUMNS + column])) continue;
				const next = way[r * COLUMNS + c];
				if (next < best) [best, bx, by] = [next, dx / length, dy / length];
			}
			toX[cell] = bx;
			toY[cell] = by;
		}
		pathTime = performance.now() - start;
	};

	// ----------------------------------------------------------------- movement

	const heads = new Int32Array(Math.ceil(WIDTH / GAP) * Math.ceil(HEIGHT / GAP));
	const nexts = new Int32Array(MOST);
	const wide = Math.ceil(WIDTH / GAP);
	const high = Math.ceil(HEIGHT / GAP);

	const step = () => {
		const start = performance.now();
		// Around the goal, everybody finds a place instead of the exact point.
		const crowd = Math.sqrt(amount * GAP * GAP / Math.PI) * 1.05;
		heads.fill(-1);
		for (let i = 0; i < amount; i++) {
			const slot = Math.min(high - 1, Math.floor(y[i] / GAP)) * wide + Math.min(wide - 1, Math.floor(x[i] / GAP));
			nexts[i] = heads[slot];
			heads[slot] = i;
		}
		for (let i = 0; i < amount; i++) {
			const cell = cellAt(x[i], y[i]);
			const [gx, gy] = [goal.x - x[i], goal.y - y[i]];
			const away = Math.hypot(gx, gy);
			// Close to the goal and with a clear way, straight to it.
			const isNear = way[cell] * CELL < crowd * 1.15 && way[cell] < FAR;
			const pull = isNear ? Math.min(1, away / crowd) ** 1.5 * SPEED * 0.8 : SPEED;
			const wantX = isNear ? gx / (away || 1) * pull : toX[cell] * pull;
			const wantY = isNear ? gy / (away || 1) * pull : toY[cell] * pull;
			vx[i] += (wantX - vx[i]) * 0.14;
			vy[i] += (wantY - vy[i]) * 0.14;

			let [px, py] = [0, 0];
			const column = Math.floor(x[i] / GAP);
			const row = Math.floor(y[i] / GAP);
			for (let r = Math.max(0, row - 1); r <= Math.min(high - 1, row + 1); r++) {
				for (let c = Math.max(0, column - 1); c <= Math.min(wide - 1, column + 1); c++) {
					for (let j = heads[r * wide + c]; j >= 0; j = nexts[j]) {
						if (j === i) continue;
						const [dx, dy] = [x[i] - x[j], y[i] - y[j]];
						const square = dx * dx + dy * dy;
						if (square >= GAP * GAP) continue;
						const apart = Math.sqrt(square) || 0.01;
						const push = (GAP - apart) / apart * 0.42;
						px += dx * push + (square === 0 ? (i - j) % 2 * 0.1 : 0);
						py += dy * push;
					}
				}
			}
			const force = Math.hypot(px, py);
			const limit = force > 3.2 ? 3.2 / force : 1;
			const nx = x[i] + vx[i] + px * limit;
			const ny = y[i] + vy[i] + py * limit;
			// Whoever stands in a new wall may walk out of it.
			const isStuck = wall[cell] === 1;
			if (isStuck || !isWall(nx, y[i])) x[i] = Math.min(WIDTH - 1, Math.max(1, nx));
			else vx[i] = 0;
			if (isStuck || !isWall(x[i], ny)) y[i] = Math.min(HEIGHT - 1, Math.max(1, ny));
			else vy[i] = 0;
		}
		stepTime += (performance.now() - start - stepTime) * 0.1;
	};

	// ------------------------------------------------------------------ picture

	const land = document.createElement("canvas");
	land.width = WIDTH;
	land.height = HEIGHT;
	const paintLand = () => {
		const brush = land.getContext("2d");
		brush.fillStyle = "#17131a";
		brush.fillRect(0, 0, WIDTH, HEIGHT);
		for (let cell = 0; cell < CELLS; cell++) {
			if (!wall[cell]) continue;
			const left = cell % COLUMNS * CELL;
			const top = Math.floor(cell / COLUMNS) * CELL;
			// Blades of slag glass: the same place always gets the same blade.
			const chance = Math.sin(cell * 127.1) * 0.5 + 0.5;
			const tip = left + CELL * (0.25 + chance * 0.5);
			const peak = top - 5 - chance * 11;
			brush.fillStyle = "#3b3742";
			brush.beginPath();
			brush.moveTo(left - 1, top + CELL);
			brush.lineTo(tip, peak);
			brush.lineTo(tip, top + CELL + 1);
			brush.fill();
			brush.fillStyle = "#25222b";
			brush.beginPath();
			brush.moveTo(tip, peak);
			brush.lineTo(left + CELL + 1, top + CELL);
			brush.lineTo(tip, top + CELL + 1);
			brush.fill();
		}
		if (!showField.checked) return;
		brush.strokeStyle = "#a9792f";
		brush.globalAlpha = 0.65;
		brush.beginPath();
		for (let cell = 0; cell < CELLS; cell++) {
			if (wall[cell] || way[cell] === FAR || way[cell] === 0) continue;
			const cx = (cell % COLUMNS + 0.5) * CELL;
			const cy = (Math.floor(cell / COLUMNS) + 0.5) * CELL;
			brush.moveTo(cx - toX[cell] * 5, cy - toY[cell] * 5);
			brush.lineTo(cx + toX[cell] * 5, cy + toY[cell] * 5);
			brush.rect(cx + toX[cell] * 5 - 1, cy + toY[cell] * 5 - 1, 2, 2);
		}
		brush.stroke();
		brush.globalAlpha = 1;
	};
	const paint = () => {
		pen.drawImage(land, 0, 0);
		pen.strokeStyle = "#ff6a1a";
		pen.lineWidth = 2;
		pen.beginPath();
		pen.arc(goal.x, goal.y, 16, -0.2, 5);
		pen.stroke();
		// Those who march glow, those who have arrived cool down.
		for (const isHot of [false, true]) {
			pen.fillStyle = isHot ? "#ff8a3a" : "#b9ab95";
			for (let i = 0; i < amount; i++) {
				if (vx[i] * vx[i] + vy[i] * vy[i] > 0.9 === isHot) pen.fillRect(x[i] - 1.6, y[i] - 1.6, 3.2, 3.2);
			}
		}
	};
	const number = (value) => value.toLocaleString(document.documentElement.lang, { minimumFractionDigits: 1, maximumFractionDigits: 1 });
	const report = () => {
		output.textContent = [
			demo.dataset.units.replace("{number}", amount.toLocaleString(document.documentElement.lang)),
			demo.dataset.paths.replace("{time}", number(pathTime)),
			demo.dataset.steps.replace("{time}", number(stepTime)),
		].join(" · ");
	};

	// ----------------------------------------------------------------- controls

	let isOn = false;
	let frames = 0;
	let lastStep = 0;
	let isTouched = false;
	const places = [[1080, 320], [200, 520], [640, 110], [1100, 520], [180, 130]];

	const change = () => { solve(); paintLand(); };
	const send = (px, py) => {
		if (isWall(px, py)) return;
		goal.x = px;
		goal.y = py;
		change();
	};
	const loop = (now) => {
		if (!isOn) return;
		requestAnimationFrame(loop);
		// The same pace on every screen.
		if (now - lastStep < 15) return;
		lastStep = now;
		frames += 1;
		if (!isTouched && !isCalm && frames % 640 === 0) send(...places[frames / 640 % places.length]);
		step();
		paint();
		if (frames % 20 === 0) report();
	};

	const at = (event) => {
		const box = canvas.getBoundingClientRect();
		return [(event.clientX - box.left) / box.width * WIDTH, (event.clientY - box.top) / box.height * HEIGHT];
	};
	let previous = null;
	const brush = (event) => {
		const [px, py] = at(event);
		const [fromX, fromY] = previous ?? [px, py];
		const steps = Math.ceil(Math.hypot(px - fromX, py - fromY) / 8) || 1;
		for (let k = 0; k <= steps; k++) {
			for (const [dx, dy] of [[0, 0], [CELL, 0], [0, CELL], [CELL, CELL]]) {
				const [bx, by] = [fromX + (px - fromX) * k / steps + dx - 8, fromY + (py - fromY) * k / steps + dy - 8];
				if (Math.hypot(bx - goal.x, by - goal.y) > 40) wall[cellAt(bx, by)] = tool === "build" ? 1 : 0;
			}
		}
		previous = [px, py];
		change();
	};
	canvas.addEventListener("pointerdown", (event) => {
		isTouched = true;
		if (tool === "send") return;
		canvas.setPointerCapture(event.pointerId);
		brush(event);
	});
	canvas.addEventListener("pointermove", (event) => { if (previous) brush(event); });
	for (const name of ["pointerup", "pointercancel"]) canvas.addEventListener(name, () => { previous = null; });
	// Not on "pointerdown": that also starts to scroll on a phone.
	canvas.addEventListener("click", (event) => { if (tool === "send") send(...at(event)); });
	for (const button of tools) {
		button.addEventListener("click", () => {
			tool = button.dataset.tool;
			canvas.classList.toggle("draws", tool !== "send");
			for (const other of tools) other.ariaPressed = String(other === button);
		});
	}
	showField.addEventListener("change", paintLand);
	count.addEventListener("input", () => { amount = Number(count.value); });

	// Two ridges, each with two ways through.
	for (let row = 0; row < ROWS; row++) {
		for (const [column, gaps] of [[28, [9, 29]], [52, [5, 22]]]) {
			if (gaps.some((gap) => row >= gap && row < gap + 6)) continue;
			const bend = Math.round(Math.sin(row / 5) * 2);
			for (let k = 0; k < 3; k++) wall[row * COLUMNS + column + bend + k] = 1;
		}
	}
	for (let i = 0; i < MOST; i++) {
		x[i] = 20 + Math.random() * 360;
		y[i] = 20 + Math.random() * (HEIGHT - 40);
	}
	if (matchMedia("(max-width: 700px)").matches) {
		amount = 2000;
		count.value = "2000";
	}
	change();
	paint();
	report();
	new IntersectionObserver(([entry]) => {
		if (entry.isIntersecting === isOn) return;
		isOn = entry.isIntersecting;
		if (isOn) requestAnimationFrame(loop);
	}).observe(canvas);
}
