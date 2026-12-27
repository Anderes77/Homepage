<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { fotoLinks } from '#lib/fotos.js';
	import Globus from '#lib/Globus.svelte';
	import Galerie from '#lib/Galerie.svelte';

	/** @typedef {{ id: string, name: string, country: string, lat: number, lng: number, visited_from: string | null, visited_to: string | null, report: string, place_photos: { path: string, caption: string, sort: number }[] }} Ort */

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
			.select('id, name, country, lat, lng, visited_from, visited_to, report, place_photos(path, caption, sort)')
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

	const datum = (/** @type {string | null} */ d) => (d ? new Date(d).toLocaleDateString('de-DE') : '');
</script>

<h1>Reisen</h1>

{#if !auth.session}
	<p>Bitte anmelden.</p>
{:else if !geladen}
	<p>Lädt …</p>
{:else}
	<div class="reisen">
		<Globus {orte} onwahl={waehlen} />
		<aside>
			{#if gewaehlt}
				<h2>{gewaehlt.name}, {gewaehlt.country}</h2>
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
</style>