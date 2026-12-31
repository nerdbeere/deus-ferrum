// English is at the top of the website, every other language in a folder of its own. Whoever
// comes from outside gets the language of the browser, or the one chosen in the menu before.
(() => {
	document.documentElement.classList.add("js");
	const languages = [...document.querySelectorAll("link[hreflang]")];
	let chosen = null;
	try { chosen = localStorage.getItem("language"); } catch { /* Forbidden: then there is none. */ }

	const isInside = document.referrer.startsWith(`${location.origin}/`);
	if (document.documentElement.lang === "en" && !isInside) {
		const wanted = [chosen, ...navigator.languages.map((language) => language.slice(0, 2))];
		const best = wanted.map((language) => languages.find((link) => link.hreflang === language)).find(Boolean);
		if (best && best.hreflang !== "en") {
			location.replace(new URL(best.href).pathname + location.search + location.hash);
		}
	}

	document.addEventListener("click", ({ target }) => {
		const link = target.closest("a[hreflang]");
		if (!link) return;
		// The same place on the page, and the same units in the database.
		link.search = location.search;
		link.hash = location.hash;
		try { localStorage.setItem("language", link.hreflang); } catch { /* It works without. */ }
	});
})();
