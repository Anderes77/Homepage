<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { fotoLinks } from '#lib/fotos.js';
	import Globus from '#lib/Globus.svelte';
	import Galerie from '#lib/Galerie.svelte';
	import { VERKEHR } from '#lib/verkehr.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';

	/** @typedef {{ id: string, name: string, country: string, lat: number, lng: number, kind: string, trip: string | null, travel_mode: string | null, route: [number, number][] | null, route_key: string | null, visited_from: string | null, visited_to: string | null, report: string, place_photos: { path: string, caption: string, sort: number }[] }} Ort */

	/** @type {Ort[]} */
	let orte = $state([]);
	let geladen = $state(false);
	/** @type {Ort | null} */
	let gewaehlt = $state(null);
	/** @type {{ url: string, caption: string }[]} */
	let bilder = $state([]);
	let galerieOffen = $state(false);

	$effect(() => {
		if (!auth.session) return;
		supabase
			.from('places')
			.select('id, name, country, lat, lng, kind, trip, travel_mode, route, route_key, visited_from, visited_to, report, place_photos(path, caption, sort)')
			.order('visited_from')
			.then(({ data }) => {
				orte = /** @type {Ort[]} */ (data ?? []);
				geladen = true;
			});
	});

	async function waehlen(/** @type {{ id: string }} */ o) {
		const ort = orte.find((x) => x.id === o.id);
		if (!ort) return;
		gewaehlt = ort;
		const fotos = [...ort.place_photos].sort((a, b) => a.sort - b.sort);
		const links = await fotoLinks(fotos.map((f) => f.path));
		bilder = fotos.filter((f) => links[f.path]).map((f) => ({ url: links[f.path], caption: f.caption }));
	}

	// Admins mit Zwei-Faktor: Rechtsklick auf den Globus öffnet „Orte verwalten“ mit diesen Koordinaten
	const neuerOrt = (/** @type {number} */ lat, /** @type {number} */ lng) =>
		goto(`${resolve('/admin/orte')}?lat=${lat}&lng=${lng}`);

	// Für die Legende: nur Verkehrsmittel, die auf dem Globus wirklich vorkommen
	let benutzt = $derived([...new Set(orte.flatMap((o) => (o.travel_mode && VERKEHR[o.travel_mode] ? [o.travel_mode] : [])))]);

	const datum = (/** @type {string | null} */ d) => (d ? new Date(d).toLocaleDateString('de-DE') : '');
</script>

<h1>Reisen</h1>

{#if !auth.session}
	<p>Bitte anmelden.</p>
{:else if !geladen}
	<p>Lädt …</p>
{:else}
	<div class="reisen">
		<div>
			<Globus {orte} onwahl={waehlen} onneu={auth.isAdmin && auth.aal === 'aal2' ? neuerOrt : undefined} />
			{#if auth.isAdmin && auth.aal === 'aal2'}<p class="tipp">Admin: Rechtsklick auf den Globus legt dort einen neuen Ort an.</p>{/if}
			<p class="legende"><span class="punkt besucht"></span> besucht <span class="punkt wunsch"></span> Wunschziel </p>
			{#if benutzt.length}
				<p class="legende">
					{#each benutzt as m (m)}
						<span class="strich" style:border-top-color={VERKEHR[m].farbe} style:border-top-style={VERKEHR[m].strich ? 'dashed' : 'solid'}></span>
						{VERKEHR[m].symbol} {VERKEHR[m].name}
					{/each}
				</p>
				<!-- Pflichthinweis der Dienste, mit denen die Strecken berechnet werden -->
				<p class="quelle">
					Strecken berechnet mit OSRM und Overpass, Daten © OpenStreetMap-Mitwirkende ·
					<a href="https://www.openstreetmap.org/fixthemap" target="_blank" rel="noopener noreferrer">Karte verbessern</a>
				</p>
			{/if}
		</div>
		<aside>
			{#if gewaehlt}
				<h2>{gewaehlt.name}, {gewaehlt.country}</h2>
				{#if gewaehlt.kind === 'wish'}<p class="art">Wunschziel</p>{/if}
				{#if gewaehlt.trip}<p class="art">Reise: {gewaehlt.trip}</p>{/if}
				{#if gewaehlt.travel_mode && VERKEHR[gewaehlt.travel_mode]}
					<p>Anreise: {VERKEHR[gewaehlt.travel_mode].symbol} {VERKEHR[gewaehlt.travel_mode].name}</p>
				{/if}
				{#if gewaehlt.visited_from}<p>{datum(gewaehlt.visited_from)} – {datum(gewaehlt.visited_to)}</p>{/if}
				<p class="text">{gewaehlt.report}</p>
				{#if bilder.length}
					<button type="button" onclick={() => (galerieOffen = true)}>{bilder.length} Fotos ansehen</button>
				{/if}
			{:else}
				<p>Klicke auf einen Pin auf dem Globus.</p>
			{/if}
		</aside>
	</div>
{/if}

{#if galerieOffen}
	<Galerie {bilder} onschliessen={() => (galerieOffen = false)} />
{/if}

<style>
	.reisen { display: grid; grid-template-columns: 2fr 1fr; gap: 1rem; }
	@media (max-width: 800px) { .reisen { grid-template-columns: 1fr; } }
	.text { white-space: pre-line; }
	.art { font-weight: 700; color: var(--akzent); margin-top: -0.5rem; }
	.tipp { font-size: 0.9rem; margin: 0.5rem 0 0; }
	.legende { display: flex; align-items: center; gap: 0.4rem; font-size: 0.9rem; }
	.quelle { font-size: 0.8rem; color: light-dark(#666, #999); }
	.punkt { display: inline-block; width: 14px; height: 14px; border-radius: 50%; }
	.punkt.besucht { background: #d7263d; border: 2px solid #fff; box-shadow: 0 0 0 1px #999; }
	.strich { display: inline-block; width: 22px; border-top-width: 3px; margin-left: 0.8rem; }
	.legende { flex-wrap: wrap; }
	.punkt.wunsch { background: #fff; border: 2px dashed #d7263d; margin-left: 0.8rem; }
</style>
