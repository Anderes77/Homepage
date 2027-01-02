<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { fotoLinks } from '#lib/fotos.js';
	import { STATUS, WERKZEUG, zeitraum } from '#lib/projekte.js';
	import Galerie from '#lib/Galerie.svelte';
	import QrCode from '#lib/QrCode.svelte';

	/** @typedef {{ tool: string, status: string, version: string | null, started_on: string | null, finished_on: string | null, link_url: string | null, repo_url: string | null, download_url: string | null }} Details */
	/** @typedef {{ id: string, title: string, body: string, entry_date: string | null, cover_path: string | null, status: string, project_details: Details | null, entry_photos: { path: string, caption: string, sort: number }[] }} Projekt */

	/** @type {Projekt[]} */
	let projekte = $state([]);
	/** @type {Record<string, string>} */
	let links = $state({});
	let geladen = $state(false);
	let fehler = $state('');
	let filter = $state('alle');
	let offen = $state(/** @type {Projekt | null} */ (null));
	let galerieOffen = $state(false);
	let startBild = $state(0);


	// Klappbare Zeilen: gruppiert nach Stand oder Werkzeug, zugeklappte Zeilen merkt sich der Browser.
	// localStorage kann fehlen oder gesperrt sein (z. B. im privaten Modus), deshalb immer mit try/catch.
	const SPEICHER = 'projekte-ansicht';
	/** @type {'status' | 'tool'} */
	let gruppe = $state('status');
	/** @type {Record<string, boolean>} */
	let zu = $state({});
	try {
		const gemerkt = JSON.parse(localStorage.getItem(SPEICHER) ?? '{}');
		if (gemerkt.gruppe === 'tool') gruppe = 'tool';
		if (gemerkt.zu && typeof gemerkt.zu === 'object') zu = gemerkt.zu;
	} catch {
		// kein Speicher: einfach alles offen
	}
	function merken() {
		try {
			localStorage.setItem(SPEICHER, JSON.stringify({ gruppe, zu }));
		} catch {
			// nicht schlimm, dann gilt es nur bis zum Neuladen
		}
	}
	function gruppieren(/** @type {'status' | 'tool'} */ g) {
		gruppe = g;
		filter = 'alle'; // die Filter wechseln mit, also wieder bei „Alle“ anfangen
		merken();
	}

	// Filter passend zur Gruppierung: nach Stand die Stände, nach Werkzeug die Werkzeuge
	let auswahl = $derived(gruppe === 'status' ? STATUS : WERKZEUG);
	let sichtbar = $derived(
		filter === 'alle' ? projekte : projekte.filter((p) => p.project_details?.[gruppe] === filter)
	);
	function klappen(/** @type {string} */ schluessel) {
		zu[schluessel] = !zu[schluessel];
		merken();
	}

	// Zeilen in fester Reihenfolge (wie in projekte.js), leere Zeilen fallen weg
	let zeilen = $derived(
		Object.entries(auswahl)
			.map(([wert, name]) => ({
				schluessel: `${gruppe}:${wert}`,
				wert,
				name,
				projekte: sichtbar.filter((p) => p.project_details?.[gruppe] === wert)
			}))
			.filter((z) => z.projekte.length > 0)
	);
	// Projekte ohne Angaben (sollte nicht vorkommen) in eine eigene Zeile
	let ohneAngaben = $derived(sichtbar.filter((p) => !p.project_details));

	let d = $derived(offen?.project_details ?? null);
	let bilder = $derived(offen ? bilderVon(offen) : []);

	/** Titelbild und weitere Fotos eines Projekts für die Galerie */
	function bilderVon(/** @type {Projekt} */ p) {
		const alle = [
			...(p.cover_path ? [{ path: p.cover_path, caption: '' }] : []),
			...[...p.entry_photos].sort((a, b) => a.sort - b.sort)
		];
		return alle.filter((b) => links[b.path]).map((b) => ({ url: links[b.path], caption: b.caption }));
	}

	$effect(() => {
		if (!auth.session) return;
		laden();
	});

	async function laden() {
		// project_details und entry_photos hängen am Eintrag und kommen in einer Abfrage mit
		const { data, error } = await supabase
			.from('entries')
			.select('id, title, body, entry_date, cover_path, status, project_details(*), entry_photos(path, caption, sort)')
			.eq('section_id', 'projekte')
			.order('entry_date', { ascending: false, nullsFirst: false });
		fehler = error ? 'Projekte konnten nicht geladen werden: ' + error.message : '';
		// project_details ist ein einzelnes Objekt (eine Zeile je Eintrag), die Typen von supabase-js kennen das nicht
		projekte = /** @type {Projekt[]} */ (/** @type {unknown} */ (data ?? []));
		const pfade = projekte.flatMap((p) => [
			...(p.cover_path ? [p.cover_path] : []),
			...p.entry_photos.map((f) => f.path)
		]);
		links = await fotoLinks(pfade);
		geladen = true;
	}

	function oeffnen(/** @type {Projekt} */ p) {
		offen = p;
		scrollTo({ top: 0 });
	}

	function zeigen(/** @type {number} */ i) {
		startBild = i;
		galerieOffen = true;
	}
</script>

<h1>Projekte</h1>

{#if !auth.session}
	<p>Bitte anmelden.</p>
{:else if !geladen}
	<p>Lädt …</p>
{:else if fehler}
	<p role="alert">{fehler}</p>
{:else if offen}
	<p><button type="button" onclick={() => (offen = null)}>← Alle Projekte</button></p>
	<article class="detail">
		<h2>{offen.title} {#if offen.status === 'draft'}<small>(Entwurf)</small>{/if}</h2>
		{#if d}
			<p class="angaben">
				<span class="abzeichen {d.status}">{STATUS[d.status]}</span>
				{WERKZEUG[d.tool]}
				{#if d.version} · Version {d.version}{/if}
				{#if zeitraum(d.started_on, d.finished_on)} · {zeitraum(d.started_on, d.finished_on)}{/if}
			</p>
		{/if}

		{#if bilder.length}
			<div class="bilder">
				{#each bilder as b, i (b.url)}
					<button type="button" class="bild" onclick={() => zeigen(i)} aria-label="Bild {i + 1} groß anzeigen">
						<img src={b.url} alt={b.caption} loading="lazy" />
					</button>
				{/each}
			</div>
		{/if}

		<!-- {offen.body} fügt Text ein, nie HTML -->
		<p class="text">{offen.body}</p>

		{#if d && (d.link_url || d.repo_url)}
			<p class="links">
				{#if d.link_url}<a href={d.link_url} target="_blank" rel="noopener noreferrer">Ansehen ↗</a>{/if}
				{#if d.repo_url}<a href={d.repo_url} target="_blank" rel="noopener noreferrer">Quellcode ↗</a>{/if}
			</p>
		{/if}

		{#if d?.download_url}
			<div class="download">
				<QrCode text={d.download_url} />
				<p>Mit dem Handy scannen oder <a href={d.download_url} target="_blank" rel="noopener noreferrer">hier herunterladen</a>.</p>
			</div>
		{/if}
	</article>
{:else if projekte.length === 0}
	<p>Hier gibt es noch nichts zu sehen.</p>
{:else}
	<div class="filter" role="group" aria-label="Filtern nach {gruppe === 'status' ? 'Stand' : 'Werkzeug'}">
		<button type="button" class="chip" aria-pressed={filter === 'alle'} onclick={() => (filter = 'alle')}>Alle</button>
		{#each Object.entries(auswahl) as [wert, name] (wert)}
			<button type="button" class="chip" aria-pressed={filter === wert} onclick={() => (filter = wert)}>{name}</button>
		{/each}
	</div>

	<div class="filter" role="group" aria-label="Gruppieren nach">
		Gruppieren nach
		<button type="button" class="chip" aria-pressed={gruppe === 'status'} onclick={() => gruppieren('status')}>Stand</button>
		<button type="button" class="chip" aria-pressed={gruppe === 'tool'} onclick={() => gruppieren('tool')}>Werkzeug</button>
	</div>

	{#if sichtbar.length === 0}
		<p>Keine Projekte mit dieser Auswahl.</p>
	{/if}
	{#each [...zeilen, ...(ohneAngaben.length ? [{ schluessel: 'ohne', wert: '', name: 'Ohne Angaben', projekte: ohneAngaben }] : [])] as z (z.schluessel)}
		<section class="zeile">
			<h2>
				<button type="button" class="kopf" aria-expanded={!zu[z.schluessel]} onclick={() => klappen(z.schluessel)}>
					<span class={['pfeil', { zu: zu[z.schluessel] }]} aria-hidden="true">▾</span>
					{#if gruppe === 'status' && z.wert}
						<span class="abzeichen {z.wert}">{z.name}</span>
					{:else}
						{z.name}
					{/if}
					<span class="anzahl">{z.projekte.length} {z.projekte.length === 1 ? 'Projekt' : 'Projekte'}</span>
				</button>
			</h2>
			{#if !zu[z.schluessel]}
				<div class="reihe">
					{#each z.projekte as p (p.id)}
						<button type="button" class="karte" onclick={() => oeffnen(p)}>
				{#if p.cover_path && links[p.cover_path]}
					<img src={links[p.cover_path]} alt="" loading="lazy" />
				{:else}
					<div class="ohne-bild" aria-hidden="true"></div>
				{/if}
				<strong>{p.title} {#if p.status === 'draft'}<small>(Entwurf)</small>{/if}</strong>
				{#if p.project_details}
					<!-- Nur die Angabe zeigen, nach der gerade nicht gruppiert wird -->
					<span class="angaben">
						{#if gruppe !== 'status'}<span class="abzeichen {p.project_details.status}">{STATUS[p.project_details.status]}</span>{/if}
						{#if gruppe !== 'tool'}{WERKZEUG[p.project_details.tool]}{/if}
						{#if p.project_details.version}<span class="version">Version {p.project_details.version}</span>{/if}
					</span>
				{/if}
			</button>
					{/each}
				</div>
			{/if}
		</section>
	{/each}
{/if}

{#if galerieOffen && bilder.length}
	<Galerie {bilder} start={startBild} onschliessen={() => (galerieOffen = false)} />
{/if}

<style>
	.filter { margin-bottom: 1rem; }
	.chip[aria-pressed='false'] { background: var(--karte); color: var(--fg); border: 1px solid var(--rand); }
	.zeile { border: 1px solid var(--rand); border-radius: 12px; margin-bottom: 1rem; background: var(--karte); }
	.zeile h2 { margin: 0; font-size: 1.1rem; }
	.kopf { display: flex; align-items: center; gap: 0.6rem; width: 100%; padding: 0.75rem 1rem; background: none; color: var(--fg); border: none; text-align: left; font: inherit; font-weight: 600; }
	.pfeil { display: inline-block; transition: transform 0.15s; }
	.pfeil.zu { transform: rotate(-90deg); }
	.anzahl { margin-left: auto; font-size: 0.85rem; font-weight: 400; color: light-dark(#666, #999); }
	/* Projekte nebeneinander, bei vielen seitlich wischen bzw. scrollen */
	.reihe { display: flex; gap: 1rem; overflow-x: auto; padding: 0 1rem 1rem; scroll-snap-type: x proximity; }
	.reihe .karte { flex: 0 0 240px; scroll-snap-align: start; }
	.karte { display: flex; flex-direction: column; gap: 0.4rem; text-align: left; width: auto; padding: 0.75rem; background: var(--karte); color: var(--fg); border: 1px solid var(--rand); border-radius: 12px; }
	.karte:hover { border-color: var(--akzent); }
	.karte img, .ohne-bild { width: 100%; aspect-ratio: 16 / 10; object-fit: cover; border-radius: 8px; }
	.ohne-bild { background: var(--rand); }
	.angaben { font-size: 0.9rem; display: flex; gap: 0.5rem; align-items: center; flex-wrap: wrap; }
	.version { color: light-dark(#555, #aaa); }
	.abzeichen { padding: 0.1rem 0.5rem; border-radius: 99px; font-size: 0.8rem; font-weight: 600; }
	.abzeichen.fertig { background: light-dark(#d9f2dc, #1e3d24); color: light-dark(#1b5e20, #a5d6a7); }
	.abzeichen.in_arbeit { background: light-dark(#fff1cc, #433511); color: light-dark(#7a5600, #ffd666); }
	.abzeichen.pausiert { background: light-dark(#e6e6e6, #33363d); color: light-dark(#444, #c8c8c8); }
	.abzeichen.idee { background: light-dark(#e3ecfb, #1c2b45); color: light-dark(#1f4f99, #9cc2ff); }
	.detail { background: var(--karte); border: 1px solid var(--rand); border-radius: 12px; padding: 1rem; }
	.bilder { display: flex; gap: 0.5rem; overflow-x: auto; padding-bottom: 0.5rem; }
	.bild { padding: 0; background: none; border: none; flex: 0 0 auto; }
	.bild img { height: 160px; border-radius: 8px; display: block; }
	.text { white-space: pre-line; }
	.links { display: flex; gap: 1rem; }
	.download { display: flex; gap: 1rem; align-items: center; flex-wrap: wrap; }
</style>
