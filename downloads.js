// Points the buttons at the files of the latest release. Without this, they lead to its
// page on GitHub.
(async () => {
	const system = /Windows/.test(navigator.userAgent) ? "windows" : /Mac/.test(navigator.userAgent) && !/iPhone|iPad/.test(navigator.userAgent) ? "macos" : "";
	document.querySelector(`.download[data-platform="${system}"]`)?.classList.add("yours");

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
	const date = new Date(release.published_at).toLocaleDateString("en", { day: "numeric", month: "long", year: "numeric" });
	document.querySelector(".version").textContent = `Version ${version}, ${date}. Free playtest, updates itself.`;

	const number = (text) => text.split(".").reduce((sum, part) => sum * 1000 + Number(part), 0);
	for (const part of document.querySelectorAll("[data-since]")) {
		if (number(part.dataset.since) > number(version)) {
			part.insertAdjacentHTML("beforeend", '<span class="soon">In the next version</span>');
		}
	}
})();
