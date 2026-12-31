// Builds the website's page. Unit names, prices and descriptions are read from the game itself
// (scripts/defs.gd), so after balancing the game just run: node site/build.js
const fs = require("fs"), path = require("path");
const NAME = "Plastic Trenches";
const BASE = "https://plastic-trenches.onrender.com";
const GAME = "https://trench-line.onrender.com";
const out = path.join(__dirname, "public");
const defs = fs.readFileSync(path.join(__dirname, "../scripts/defs.gd"), "utf8");
const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;");

function table(name) {
	const body = defs.split(`const ${name} := {`)[1].split("\n}")[0];
	return [...body.matchAll(/^\t"(\w+)": \{(.*)\},$/gm)].map(([, id, t]) => {
		const o = { id };
		for (const m of t.matchAll(/(\w+) = (?:"((?:[^"\\]|\\.)*)"|([\d.]+|true))/g)) o[m[1]] = m[2] !== undefined ? m[2] : m[3] === "true" ? true : Number(m[3]);
		return o;
	});
}
const units = table("UNITS"), works = table("WORKS");
if (units.length < 10 || works.length < 4 || units.some((u) => !u.name || !u.cost || !u.blurb)) throw new Error("Couldn't read the units from defs.gd");
const by = Object.fromEntries(units.map((u) => [u.id, u]));
const size = (f) => { // width and height of a WebP picture, so the page doesn't jump while loading
	const b = fs.readFileSync(path.join(out, f)), k = b.toString("latin1", 12, 16);
	return k === "VP8X" ? [1 + b.readUIntLE(24, 3), 1 + b.readUIntLE(27, 3)] : k === "VP8L" ? [1 + (b.readUInt32LE(21) & 0x3fff), 1 + ((b.readUInt32LE(21) >> 14) & 0x3fff)] : [b.readUInt16LE(26) & 0x3fff, b.readUInt16LE(28) & 0x3fff];
};
const img = (f, alt, extra = 'loading="lazy"') => { const [w, h] = size(`img/${f}.webp`); return `<img src="img/${f}.webp" width="${w}" height="${h}" alt="${esc(alt)}" ${extra}>`; };

const steps = [
	["brief", "Read the ground", "Every round deals a new table of hills, mountains, ponds, woods and old trenches. Both armies get the same random budget, from $550 to $1,100.", "The round 1 card showing the budget each army gets"],
	["shop", "Hire your army", "Buy soldiers, horses and tanks. Point at any of them to read what they do. Keep some money back, because digging and big guns come out of the same purse. In a hurry? Press Recruit for me.", "The shop, with prices for each unit"],
	["build", "Dig in", "Place your pieces on your side of the table. Then drag to dig trenches and tunnels, lay barbed wire and stack sandbags. Hide mines and spike pits where you think the enemy will walk.", "Digging trenches and placing a mortar"],
	["orders", "Give orders", "Tell each group to hold, attack, flank left, flank right or sneak. Attackers go over the top on the first or second whistle, and you choose when each one blows. If you have big guns, pick a spot for them to pound.", "Drawing an attack route for five riflemen"],
	["report", "Wait for the night report", "Before the battle, your sneaking scouts and snipers creep across in the dark. The ones who make it mark what they saw on your table, so you can change your orders and your barrage. Nobody can be moved now.", "The night report, with enemy pieces the scouts saw shown in white"],
	["battle", "Press Fight", "Now it plays out for up to three minutes without you. Pause it, slow it to a quarter speed or run it eight times faster. Click a soldier to follow them, or let the camera find the worst of the fighting.", "The two armies fighting across the table"],
];
const card = (u, i) => `<li class="unit">
<div class="plate">${img("u-" + u.id, `${u.name} miniature`)}</div>
<h4>${esc(u.name)} <span class="price">$${u.cost}</span></h4>
<p class="role">${esc(u.role)}</p>
<p>${esc(u.blurb)}</p>
<p class="stats">Health ${u.hp}${u.rng > 2 ? `. Reach ${u.minr ? u.minr + " to " : ""}${u.rng} paces` : ""}.</p>
</li>`;
const groups = [["Infantry", "The bulk of your army."], ["Specialists", "One job each, done very well."], ["Heavy", "Expensive, and worth protecting."], ["Guns", "Bought while you dig in, not in the shop."]];
const thumb = { trench: null, tunnel: "u-hatch", wire: "u-wire", sandbag: "u-sandbag", mine: "u-mine", pit: "u-leaves" };
const K = 16, X = (p) => p * K; // the diagram is to scale: 16 units to a pace
const mortar = by.mortar, scout = by.scout, guard = by.guard, sniper = by.sniper;
const fig = (id, x, y, h) => { const [w, hh] = size(`img/u-${id}.webp`), W = h * w / hh; return `<image href="img/u-${id}.webp" x="${(x - W / 2).toFixed(1)}" y="${(y - h + 8).toFixed(1)}" width="${W.toFixed(1)}" height="${h}"/>`; };
const has = (f) => fs.existsSync(path.join(out, f));
const TITLE = `${NAME}: free WW1 toy soldier strategy game in your browser`;
const DESC = "Buy a plastic army, dig trenches, send out scouts and watch the battle play out on a living room table. Free to play in your browser, alone or with a friend.";

const video = has("how-to-play.mp4") ? `
<section class="watch" id="video">
<h2>Learn it in ${fs.existsSync(path.join(__dirname, "video.json")) ? JSON.parse(fs.readFileSync(path.join(__dirname, "video.json"))).words : "a few minutes"}</h2>
<p class="lead">One round from start to finish, recorded in the real game. There's no voice, so read the captions.</p>
<video controls preload="none" playsinline poster="img/how-to-play.webp" width="1280" height="720"><source src="how-to-play.mp4" type="video/mp4">Your browser can't play this video. <a href="how-to-play.mp4">Download it</a> instead.</video>
</section>` : "";

const ld = [{ "@context": "https://schema.org", "@type": "VideoGame", name: NAME, url: BASE + "/", image: BASE + "/img/share.jpg", description: DESC, genre: ["Strategy", "Tactical wargame"], gamePlatform: "Web browser", applicationCategory: "Game", operatingSystem: "Any", playMode: ["SinglePlayer", "MultiPlayer"], numberOfPlayers: { "@type": "QuantitativeValue", minValue: 1, maxValue: 2 }, offers: { "@type": "Offer", price: "0", priceCurrency: "USD", availability: "https://schema.org/InStock" } }];
if (video) { const v = JSON.parse(fs.readFileSync(path.join(__dirname, "video.json"))); ld.push({ "@context": "https://schema.org", "@type": "VideoObject", name: `How to play ${NAME}`, description: `A full round of ${NAME} explained with captions: hiring, digging, orders, scouts and the battle.`, thumbnailUrl: BASE + "/img/how-to-play.webp", contentUrl: BASE + "/how-to-play.mp4", uploadDate: v.date, duration: v.duration }); }

// Google Search Console checks for this code from time to time, so it has to stay.
const GOOGLE = "";
const verify = GOOGLE ? `<meta name="google-site-verification" content="${GOOGLE}">\n` : "";

const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<script>
// The site used to live at another address.
if (location.hostname === "trench-line-game.onrender.com") location.replace("${BASE}" + location.pathname + location.search + location.hash);
// Old or shared invite links that land here go straight into the room.
(function () { var r = new URLSearchParams(location.search).get("room"); if (r && /^[A-Za-z]{4}$/.test(r)) location.replace("${GAME}/?room=" + r); }());
</script>
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${TITLE}</title>
<meta name="description" content="${DESC}">
${verify}<link rel="canonical" href="${BASE}/">
<meta name="theme-color" content="#14170f">
<link rel="icon" type="image/png" href="icon.png">
<meta property="og:type" content="website">
<meta property="og:site_name" content="${NAME}">
<meta property="og:title" content="${TITLE}">
<meta property="og:description" content="${DESC}">
<meta property="og:url" content="${BASE}/">
<meta property="og:image" content="${BASE}/img/share.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<link rel="preload" href="SairaStencilOne-Regular.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="style.css">
<script type="application/ld+json">${JSON.stringify(ld)}</script>
</head>
<body>
<header class="hero">
<video id="film" muted loop playsinline preload="metadata" poster="img/room.webp" aria-hidden="true" tabindex="-1"><source src="battle.mp4" type="video/mp4"></video>
<div class="bar"><button class="hold" id="hold" type="button" hidden>Pause video</button><nav aria-label="Main"><a href="#round">How to play</a><a href="#units">Units</a><a href="#friend">Play a friend</a></nav></div>
<div class="pitch">
<h1>${NAME}</h1>
<div class="say"><p>Two plastic armies, one table, three minutes to win it. A free WW1 strategy game you play in your browser.</p>
<div class="go"><a class="play" href="${GAME}/" data-play>Play now</a>${video ? '<a class="quiet" href="#video">Watch how to play</a>' : '<a class="quiet" href="#round">How to play</a>'}</div>
<p class="note" data-note aria-live="polite">No download and no account.</p>
<p class="note phone">You'll need a computer with a mouse to play.</p></div>
</div>
</header>
<main>
${video}
<section class="round" id="round">
<div class="intro"><h2>How a round goes</h2><p class="lead">You're the general, and this is your table. You make every decision before the first shot, then find out if you were right.</p></div>
<div class="walk">
<ol>${steps.map(([f, h, t, alt], i) => `
<li data-step="${i}"><h3>${h}</h3><p>${t}</p>${img("s-" + f, alt)}</li>`).join("")}
</ol>
<div class="screen" aria-hidden="true">${steps.map(([f], i) => img("s-" + f, "", `loading="lazy"${i ? "" : ' class="on"'}`)).join("")}</div>
</div>
</section>

<section class="blind" id="scouts">
<div class="intro"><h2>Your guns can't see</h2>
<p class="lead">Mortars, field guns and howitzers reach a long way, but after the barrage you aim, they only fire at enemies one of your scouts has in sight.</p></div>
<div class="scroller" tabindex="0" role="group" aria-label="Diagram, scrolls sideways on small screens"><svg viewBox="0 0 ${X(66)} ${X(29)}" role="img" aria-label="A scout stands ahead of a mortar and sees ${scout.sight} paces around it. The mortar hits an enemy inside that circle. An enemy guard further back has a circle of ${guard.guard} paces that kills any scout who enters.">
<circle cx="${X(29)}" cy="${X(13.5)}" r="${X(scout.sight)}" class="see"/>
<circle cx="${X(53)}" cy="${X(15)}" r="${X(guard.guard)}" class="stop"/>
<path d="M${X(8)} ${X(18)} Q ${X(21)} ${X(-6)} ${X(33.5)} ${X(17)}" class="shell"/>
<circle cx="${X(33.7)}" cy="${X(17.6)}" r="13" class="hit"/>
${fig("team-mortar", X(7), X(20), 118)}${fig("team-scout", X(27), X(15), 104)}${fig("team-mg", X(36), X(19), 100)}${fig("team-guard", X(53), X(16.6), 112)}
<g class="t"><text x="${X(7)}" y="${X(22.5)}">Your mortar</text><text x="${X(7)}" y="${X(24)}" class="s">fires ${mortar.minr} to ${mortar.rng} paces</text>
<text x="${X(29)}" y="${X(26.2)}">Scout sees ${scout.sight} paces</text><text x="${X(29)}" y="${X(27.7)}" class="s">anyone in this circle can be shelled</text>
<text x="${X(53)}" y="${X(23)}">Guard kills within ${guard.guard}</text><text x="${X(53)}" y="${X(24.5)}" class="s">scouts and snipers never survive it</text></g>
</svg></div>
<div class="trio">
<div><h3>Send a scout</h3><p>Order it to sneak and click where it should go. It reports what it finds the night before, then keeps spotting for your guns in the battle. A sniper can do this too, but only sees ${sniper.sight} paces.</p></div>
<div><h3>Post a guard</h3><p>It never moves and only you can see its circle. Stand it next to whatever the enemy most wants to look at: your guns, your officers or your command post.</p></div>
<div><h3>Go around</h3><p>Hold Shift and click to give a scout several stops, and take the long way round. If your scout is killed, the night report tells you a guard did it, so you know roughly where one is standing.</p></div>
</div>
</section>

<section class="units" id="units">
<div class="intro"><h2>Pick your soldiers</h2><p class="lead">All ${units.length} pieces, with their prices. The table is 72 paces long.</p></div>
${groups.map(([g, t]) => `<div class="group"><h3>${g}</h3><p>${t}</p></div>
<ul class="grid">${units.filter((u) => u.group === g).map(card).join("\n")}</ul>`).join("\n")}
</section>

<section class="dig" id="dig">
<div class="intro"><h2>Shape the field</h2><p class="lead">Whatever you don't spend on troops pays for these.</p></div>
<ul class="works">${works.map((w) => `<li><div class="ico">${thumb[w.id] ? img(thumb[w.id], "") : '<svg viewBox="0 0 90 60" aria-hidden="true"><path d="M4 14h20l8 32h26l8-32h20" fill="none" stroke="currentColor" stroke-width="6" stroke-linejoin="round"/></svg>'}</div><div><h3>${esc(w.name)} <span class="price">$${w.cost}${esc(w.per || "")}</span></h3><p>${esc(w.blurb)}</p></div></li>`).join("")}</ul>
</section>

<section class="win" id="win">
<div>${img("u-hq", "A command post miniature with a flag")}</div>
<div><h2>How you win</h2>
<p class="lead">Each army has one command post. Destroy it, or crowd it with more soldiers than the enemy has there until it's captured, and the round is yours on the spot.</p>
<p>Wiping out the whole enemy army wins too. If three minutes pass first, points decide it. You score for what you destroyed, and for every soldier standing past the middle of the table. Play one round, best of three or best of five.</p></div>
</section>

<section class="friend" id="friend">
<div class="intro"><h2>Play a friend</h2></div>
<div class="ways">
<div><h3>Online</h3><ol><li>Open the game and press <b>Play online</b>, then <b>Create a room</b>.</li><li>Press <b>Copy invite link</b> and send it to your friend.</li><li>The match starts when they open it. You each plan in secret on your own screen, then watch the same battle.</li></ol></div>
<div><h3>On one computer</h3><p>Press <b>Two players</b>. One of you looks away while the other plans, and the game tells you when to swap seats.</p><h3>On your own</h3><p>Press <b>Play against the computer</b>. It gets the same budget you do.</p></div>
</div>
</section>

<section class="keys" id="controls">
<h2>Controls</h2>
<dl>
<div><dt>Scroll</dt><dd>Zoom</dd></div><div><dt>Right-drag or <kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd></dt><dd>Move around the table</dd></div>
<div><dt>Middle-drag or <kbd>Q</kbd><kbd>E</kbd></dt><dd>Turn the view</dd></div><div><dt><kbd>Space</kbd></dt><dd>Pause the battle</dd></div>
<div><dt><kbd>[</kbd><kbd>]</kbd></dt><dd>Slower, faster</dd></div><div><dt><kbd>M</kbd></dt><dd>Sound on or off</dd></div>
<div><dt><kbd>G</kbd></dt><dd>Faster, simpler graphics</dd></div><div><dt><kbd>Esc</kbd></dt><dd>Menu</dd></div>
</dl>
</section>

<section class="last">
<h2>The table is set</h2>
<a class="play" href="${GAME}/" data-play>Play now</a>
<p class="note" data-note aria-live="polite">Free, in your browser.</p>
<p class="note phone">You'll need a computer with a mouse to play.</p>
</section>
</main>
<footer><p>${NAME} is made with Godot. Fonts: Saira Stencil One and Barlow Semi Condensed, under the <a href="OFL-Saira.txt">SIL Open</a> <a href="OFL-Barlow.txt">Font License</a>.</p></footer>
<script src="site.js"></script>
</body>
</html>
`;
fs.writeFileSync(path.join(out, "index.html"), html);
fs.writeFileSync(path.join(out, "robots.txt"), `User-agent: *\nAllow: /\n\nSitemap: ${BASE}/sitemap.xml\n`);
fs.writeFileSync(path.join(out, "sitemap.xml"), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>${BASE}/</loc></url></urlset>\n`);
console.log(`Built the page: ${units.length} units, ${works.length} works${video ? ", with the video" : ""}`);
