<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { verkleinern } from '#lib/bild.js';
	import { onMount } from 'svelte';
	import OrtWahl from '#lib/OrtWahl.svelte';

	/** @type {{ id: string, name: string, status: string, kind: string }[]} */
	let orte = $state([]);
	let ort = $state({ kind: 'visited', name: '', country: 'Japan', lat: 35.0, lng: 135.0, visited_from: '', visited_to: '', report: '', status: 'draft' });
	let gewaehlt = $state('');
	/** @type {FileList | undefined} */
	let dateien = $state();
	let meldung = $state('');

	// Adresssuche über Nominatim (OpenStreetMap). Nur auf Klick, keine Autovervollständigung (Nutzungsregeln).
	let suche = $state('');
	/** @type {{ display_name: string, lat: string, lon: string, address?: { country?: string } }[]} */
	let treffer = $state([]);
	let gefunden = $state('');
	let vomGlobus = $state(false);

	async function suchen() {
		if (suche.trim().length < 3) return;
		const url = new URL('https://nominatim.openstreetmap.org/search');
		url.search = new URLSearchParams({ q: suche, format: 'jsonv2', addressdetails: '1', limit: '5', 'accept-language': 'de' }).toString();
		meldung = 'Suche …';
		try {
			const antwort = await fetch(url);
			treffer = antwort.ok ? await antwort.json() : [];
			meldung = treffer.length ? '' : 'Nichts gefunden. Anders schreiben, zum Beispiel mit Stadt und Land.';
		} catch {
			meldung = 'Suche gerade nicht erreichbar.';
		}
	}

	function uebernehmen(/** @type {(typeof treffer)[number]} */ t) {
		ort.lat = Number(Number(t.lat).toFixed(5));
		ort.lng = Number(Number(t.lon).toFixed(5));
		if (t.address?.country) ort.country = t.address.country;
		if (!ort.name) ort.name = t.display_name.split(',')[0];
		gefunden = t.display_name;
		treffer = [];
	}

	// Vom Globus (Rechtsklick „Neuen Ort hier anlegen“): Koordinaten aus der Adresse übernehmen,
	// Name und Land einmal über Nominatim (reverse) vorschlagen. Die Werte lassen sich danach ändern.
	onMount(async () => {
		const p = new URLSearchParams(location.search);
		const lat = Number(p.get('lat'));
		const lng = Number(p.get('lng'));
		if (!p.has('lat') || !p.has('lng') || !Number.isFinite(lat) || !Number.isFinite(lng)) return;
		ort.lat = lat;
		ort.lng = lng;
		vomGlobus = true;
		try {
			const url = new URL('https://nominatim.openstreetmap.org/reverse');
			url.search = new URLSearchParams({ lat: String(lat), lon: String(lng), format: 'jsonv2', zoom: '10', 'accept-language': 'de' }).toString();
			const antwort = await fetch(url);
			if (!antwort.ok) return;
			const t = await antwort.json();
			if (t.address?.country) ort.country = t.address.country;
			if (!ort.name) ort.name = t.name || t.address?.city || t.address?.town || t.address?.village || '';
			gefunden = t.display_name ?? '';
			suche = gefunden;
		} catch {
			// ohne Vorschlag weiter, Koordinaten sind schon eingetragen
		}
	});

	$effect(() => {
		if (auth.isAdmin && auth.aal === 'aal2') laden();
	});

	async function laden() {
		const { data } = await supabase.from('places').select('id, name, status, kind').order('name');
		orte = data ?? [];
	}

	async function anlegen(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const { error } = await supabase.from('places').insert({
			...ort,
			visited_from: ort.visited_from || null,
			visited_to: ort.visited_to || null
		});
		meldung = error ? error.message : 'Ort angelegt.';
		laden();
	}

	async function veroeffentlichen(/** @type {string} */ id, /** @type {string} */ status) {
		await supabase.from('places').update({ status }).eq('id', id);
		laden();
	}

	async function loeschen(/** @type {{ id: string, name: string }} */ o) {
		if (!confirm(`„${o.name}“ mit allen Fotos endgültig löschen?`)) return;
		// Zuerst die Dateien im Bucket, sonst bleiben sie verwaist liegen
		const { data: fotos } = await supabase.from('place_photos').select('path').eq('place_id', o.id);
		if (fotos?.length) {
			const weg = await supabase.storage.from('fotos').remove(fotos.map((f) => f.path));
			if (weg.error) {
				meldung = weg.error.message;
				return;
			}
		}
		// place_photos verschwinden automatisch mit (on delete cascade)
		const { error } = await supabase.from('places').delete().eq('id', o.id);
		meldung = error ? error.message : `„${o.name}“ gelöscht.`;
		if (gewaehlt === o.id) gewaehlt = '';
		laden();
	}

	async function hochladen(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		if (!gewaehlt || !dateien?.length) return;
		let nr = 0;
		for (const datei of dateien) {
			nr++;
			meldung = `Foto ${nr} von ${dateien.length} …`;
			const blob = await verkleinern(datei);
			const pfad = `reisen/${gewaehlt}/${crypto.randomUUID()}.jpg`;
			const hoch = await supabase.storage.from('fotos').upload(pfad, blob, { contentType: 'image/jpeg' });
			if (hoch.error) {
				meldung = hoch.error.message;
				return;
			}
			await supabase.from('place_photos').insert({ place_id: gewaehlt, path: pfad, sort: nr });
		}
		meldung = 'Fotos hochgeladen.';
		dateien = undefined;
	}
</script>

<h1>Orte verwalten</h1>

{#if !auth.isAdmin || auth.aal !== 'aal2'}
	<p>Nur für Admins mit Zwei-Faktor-Anmeldung.</p>
{:else}
	<h2>Neuer Ort</h2>
	<form onsubmit={anlegen}>
		{#if vomGlobus}
			<p class="globus-hinweis">Vom Globus übernommen: Eine Adresssuche ist nicht nötig. Name und Land sind vorgeschlagen, bei Bedarf ändern und unten auf „Anlegen“ klicken.</p>
		{/if}
		<label>Art
			<select bind:value={ort.kind}>
				<option value="visited">Besucht</option>
				<option value="wish">Wunschziel</option>
			</select>
		</label>
		<label>Name <input bind:value={ort.name} required /></label>
		<label>Land <input bind:value={ort.country} required /></label>
		<label>Adresse oder Ort suchen (optional)
			<span class="suche">
				<input bind:value={suche} placeholder="z. B. Fushimi Inari, Kyoto"
					onkeydown={(e) => { if (e.key === 'Enter') { e.preventDefault(); suchen(); } }} />
				<button type="button" onclick={suchen}>Suchen</button>
			</span>
		</label>
		{#if treffer.length}
			<ul class="treffer">
				{#each treffer as t (t.lat + t.lon)}
					<li><button type="button" class="chip" onclick={() => uebernehmen(t)}>Übernehmen</button> {t.display_name}</li>
				{/each}
			</ul>
		{/if}
		{#if gefunden}<p class="gefunden">Gewählt: {gefunden}</p>{/if}
		<small>Suche: © <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>-Mitwirkende</small>
		<OrtWahl bind:lat={ort.lat} bind:lng={ort.lng} />
		<details>
			<summary>Koordinaten von Hand anpassen</summary>
			<label>Breitengrad <input type="number" step="any" bind:value={ort.lat} required /></label>
			<label>Längengrad <input type="number" step="any" bind:value={ort.lng} required /></label>
		</details>
		<label>Von <input type="date" bind:value={ort.visited_from} /></label>
		<label>Bis <input type="date" bind:value={ort.visited_to} /></label>
		<label>Bericht <textarea bind:value={ort.report} rows="6"></textarea></label>
		<button>Anlegen (als Entwurf)</button>
	</form>

	<h2>Fotos hinzufügen</h2>
	<form onsubmit={hochladen}>
		<label>Ort
			<select bind:value={gewaehlt} required>
				<option value="" disabled>bitte wählen</option>
				{#each orte as o (o.id)}<option value={o.id}>{o.name}</option>{/each}
			</select>
		</label>
		<label>Fotos <input type="file" accept="image/*" multiple bind:files={dateien} /></label>
		<button>Hochladen</button>
	</form>

	<h2>Orte</h2>
	<ul>
		{#each orte as o (o.id)}
			<li>
				{o.name}{o.kind === 'wish' ? ' (Wunschziel)' : ''} · {o.status === 'published' ? 'veröffentlicht' : 'Entwurf'}
				<button class="chip" onclick={() => veroeffentlichen(o.id, o.status === 'published' ? 'draft' : 'published')}>
					{o.status === 'published' ? 'Zurückziehen' : 'Veröffentlichen'}
				</button>
				<button class="chip gefahr" onclick={() => loeschen(o)}>Löschen</button>
			</li>
		{/each}
	</ul>
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}

<style>
	.suche { display: flex; gap: 0.5rem; }
	.suche input { flex: 1; }
	.treffer { list-style: none; padding: 0; margin: 0; display: grid; gap: 0.25rem; }
	.gefunden { margin: 0; }
	/* Gut sichtbar: Fläche in der Akzentfarbe getönt, kräftiger Streifen links */
	.globus-hinweis {
		margin: 0;
		padding: 0.6rem 0.9rem;
		border-left: 5px solid var(--akzent);
		border-radius: 0 8px 8px 0;
		background: color-mix(in srgb, var(--akzent) 18%, var(--karte));
		font-weight: 600;
	}
</style>