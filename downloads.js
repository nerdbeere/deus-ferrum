// Points the buttons at the files of the latest release. Without this, they lead to its
// page on GitHub.
(async () => {
	const system = /Windows/.test(navigator.userAgent) ? "windows" : /Mac/.test(navigator.userAgent) && !/iPhone|iPad/.test(navigator.userAgent) ? "macos" : "";
	for (const button of document.querySelectorAll(`.download[data-platform="${system}"]`)) button.classList.add("yours");

	const answer = await fetch("https://api.github.com/repos/nerdbeere/deus-ferrum/releases/latest");
	if (!answer.ok) return;
	const release = await answer.json();
	const version = release.tag_name.replace("v", "");
	for (const button of document.querySelectorAll(".download")) {
		const file = release.assets.find(({ name }) => name.endsWith(`${button.dataset.platform}.zip`));
		if (!file) continue;
		button.href = file.browser_download_url;
		button.title = `${file.name}, ${Math.round(file.size / 1e6)} MB`;
	}
	const date = new Date(release.published_at).toLocaleDateString(document.documentElement.lang, { day: "numeric", month: "long", year: "numeric" });
	const line = document.querySelector(".version");
	line.textContent = line.dataset.known.replace("{version}", version).replace("{date}", date);

	const number = (text) => text.split(".").reduce((sum, part) => sum * 1000 + Number(part), 0);
	for (const part of document.querySelectorAll("[data-since]")) {
		if (number(part.dataset.since) > number(version)) {
			part.insertAdjacentHTML("beforeend", `<span class="soon">${document.body.dataset.soon}</span>`);
		}
	}
})();
