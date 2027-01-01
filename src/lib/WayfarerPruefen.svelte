<script>
	// Änderungen aus der App Wayfarer, die nicht automatisch übernommen wurden,
	// weil der Ort hier von Hand geändert oder schon veröffentlicht ist.
	import { supabase } from '#lib/supabase.js';
	import { onMount } from 'svelte';

	/** @type {{ onfertig?: () => void }} */
	let { onfertig } = $props();

	/** @typedef {Record<string, any>} Werte */
	/** @type {{ place_id: string, applied: Werte, review: Werte, places: Werte }[]} */
	let offen = $state([]);
	let meldung = $state('');

	/** @type {Record<string, string>} */
	const FELDER = {
		name: 'Name', country: 'Land', lat: 'Breitengrad', lng: 'Längengrad',
		visited_from: 'Von', visited_to: 'Bis', trip: 'Reise', report: 'Bericht'
	};

	onMount(laden);

	async function laden() {
		const { data, error } = await supabase
			.from('wayfarer_places')
			.select('place_id, applied, review, places(name, country, lat, lng, visited_from, visited_to, trip, report)')
			.not('review', 'is', null);
		if (error) meldung = error.message;
		offen = /** @type {any} */ (data ?? []);
	}

	async function entscheiden(/** @type {(typeof offen)[number]} */ o, /** @type {boolean} */ uebernehmen) {
		if (uebernehmen) {
			// Nur bekannte Felder, der Status bleibt unverändert
			const felder = Object.fromEntries(Object.entries(o.review).filter(([f]) => f in FELDER));
			const { error } = await supabase.from('places').update(felder).eq('id', o.place_id);
			if (error) {
				meldung = error.message;
				return;
			}
		}
		// Merken, dass dieser Stand aus Wayfarer erledigt ist
		const { error } = await supabase
			.from('wayfarer_places')
			.update({ applied: { ...o.applied, ...o.review }, review: null })
			.eq('place_id', o.place_id);
		meldung = error ? error.message : uebernehmen ? `„${o.places.name}“ aktualisiert.` : `„${o.places.name}“ bleibt, wie er ist.`;
		await laden();
		onfertig?.();
	}
</script>

{#if offen.length}
	<section class="pruefen">
		<h2>Änderungen aus Wayfarer prüfen</h2>
		{#each offen as o (o.place_id)}
			<article>
				<h3>{o.places.name}</h3>
				{#if o.review.removed}
					<p>In Wayfarer gibt es zu diesem Ort keinen gesendeten Eintrag mehr. Brauchst du ihn hier auch nicht, lösche ihn unten in der Liste.</p>
					<button class="chip" onclick={() => entscheiden(o, false)}>Ort behalten</button>
				{:else}
					<dl>
						{#each Object.entries(o.review) as [feld, neu] (feld)}
							<dt>{FELDER[feld] ?? feld}</dt>
							<dd><span class="alt">Hier: {o.places[feld] ?? '–'}</span><span class="neu">Wayfarer: {neu ?? '–'}</span></dd>
						{/each}
					</dl>
					<button class="chip" onclick={() => entscheiden(o, true)}>Aus Wayfarer übernehmen</button>
					<button class="chip" onclick={() => entscheiden(o, false)}>So lassen</button>
				{/if}
			</article>
		{/each}
	</section>
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}

<style>
	.pruefen { border-left: 5px solid var(--akzent); padding-left: 1rem; }
	dt { font-weight: 700; }
	dd { margin: 0 0 0.6rem; display: grid; grid-template-columns: 1fr 1fr; gap: 1rem; white-space: pre-line; }
	.alt { opacity: 0.75; }
	@media (max-width: 700px) { dd { grid-template-columns: 1fr; } }
</style>
