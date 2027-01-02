<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { verkleinern } from '#lib/bild.js';
	import { onMount } from 'svelte';
	import OrtWahl from '#lib/OrtWahl.svelte';
	import { VERKEHR } from '#lib/verkehr.js';
	import WayfarerPruefen from '#lib/WayfarerPruefen.svelte';
	import { berechneStrecke, streckenListe, streckenSchluessel, warten } from '#lib/strecke.js';

	/** @type {{ id: string, name: string, status: string, kind: string, trip: string | null, travel_mode: string | null }[]} */
	let orte = $state([]);
	// Leeres Formular für einen neuen Ort
	const leer = () => ({ kind: 'visited', trip: '', travel_mode: '', name: '', country: 'Japan', lat: 35.0, lng: 135.0, visited_from: '', visited_to: '', report: '', status: 'draft' });
	let ort = $state(leer());
	// id des Orts, der gerade bearbeitet wird ('' = neuer Ort)
	let bearbeitet = $state('');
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
		const { data } = await supabase.from('places').select('id, name, status, kind, trip, travel_mode').order('name');
		orte = data ?? [];
		streckenAktualisieren();
	}

	// Echte Strecken: fehlende oder veraltete Strecken berechnen und beim Zielort speichern.
	// Läuft nach jedem Laden der Liste, rechnet aber nur, wo der Schlüssel nicht mehr passt.
	// alle = true rechnet jede Strecke neu (Knopf „Alle Strecken neu berechnen“).
	let rechnet = $state(false);
	async function streckenAktualisieren(alle = false) {
		if (rechnet) return;
		rechnet = true;
		const { data, error } = await supabase.from('places').select('id, name, lat, lng, kind, trip, visited_from, travel_mode, route_key');
		if (error || !data) {
			meldung = 'Strecken: ' + (error?.message ?? 'keine Daten');
			rechnet = false;
			return;
		}
		const offen = streckenListe(data).filter(
			(s) => s.modus !== 'unbekannt' && (alle || s.nach.route_key !== streckenSchluessel(s.von, s.nach, s.modus))
		);
		/** @type {string[]} */
		const hinweise = [];
		for (const [i, s] of offen.entries()) {
			meldung = `Berechne Strecke ${i + 1} von ${offen.length}: ${s.von.name} → ${s.nach.name} …`;
			const e = await berechneStrecke(s.von, s.nach, s.modus);
			if (e.hinweis) hinweise.push(`${s.von.name} → ${s.nach.name}: ${e.hinweis}`);
			// Nur endgültige Ergebnisse speichern; bei Netzwerkfehlern beim nächsten Mal neu versuchen
			if (e.endgueltig) {
				const schluessel = streckenSchluessel(s.von, s.nach, s.modus);
				const { error: fehler } = await supabase.from('places').update({ route: e.route, route_key: schluessel }).eq('id', s.nach.id);
				if (fehler) hinweise.push(`${s.nach.name}: ${fehler.message}`);
			}
			await warten(1100); // OSRM: höchstens eine Anfrage pro Sekunde
		}
		if (offen.length) meldung = hinweise.length ? 'Strecken aktualisiert. Hinweise: ' + hinweise.join(' · ') : 'Strecken aktualisiert.';
		rechnet = false;
	}

	// Vorhandene Reisen als Vorschläge für das Feld „Reise“
	let reisen = $derived([...new Set(orte.map((o) => o.trip).filter(Boolean))].sort());

	async function reiseSetzen(/** @type {string} */ id, /** @type {string} */ wert) {
		const { error } = await supabase.from('places').update({ trip: wert.trim() || null }).eq('id', id);
		meldung = error ? error.message : 'Reise gespeichert.';
		laden();
	}

	async function anreiseSetzen(/** @type {string} */ id, /** @type {string} */ wert) {
		const { error } = await supabase.from('places').update({ travel_mode: wert || null }).eq('id', id);
		meldung = error ? error.message : 'Anreise gespeichert.';
		laden();
	}

	async function speichern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const daten = {
			...ort,
			visited_from: ort.visited_from || null,
			visited_to: ort.visited_to || null,
			trip: ort.trip.trim() || null,
			travel_mode: ort.travel_mode || null
		};
		if (bearbeitet) {
			// Beim Bearbeiten den Status nicht anfassen (veröffentlichen geht über den Knopf in der Liste)
			const { status: _status, ...ohneStatus } = daten;
			const { error } = await supabase.from('places').update(ohneStatus).eq('id', bearbeitet);
			meldung = error ? error.message : `„${ort.name}“ gespeichert.`;
			if (!error) abbrechen();
		} else {
			const { error } = await supabase.from('places').insert(daten);
			meldung = error ? error.message : 'Ort angelegt.';
			if (!error) abbrechen();
		}
		laden();
	}

	// Vorhandenen Ort ins Formular laden
	async function bearbeiten(/** @type {{ id: string }} */ o) {
		const { data, error } = await supabase
			.from('places')
			.select('kind, trip, travel_mode, name, country, lat, lng, visited_from, visited_to, report, status')
			.eq('id', o.id)
			.single();
		if (error || !data) {
			meldung = error ? error.message : 'Ort nicht gefunden.';
			return;
		}
		ort = {
			...data,
			trip: data.trip ?? '',
			travel_mode: data.travel_mode ?? '',
			visited_from: data.visited_from ?? '',
			visited_to: data.visited_to ?? '',
			report: data.report ?? ''
		};
		bearbeitet = o.id;
		vomGlobus = false;
		gefunden = '';
		suche = '';
		document.getElementById('ort-formular')?.scrollIntoView({ behavior: 'smooth' });
	}

	function abbrechen() {
		ort = leer();
		bearbeitet = '';
		gefunden = '';
		suche = '';
	}

	async function veroeffentlichen(/** @type {string} */ id, /** @type {string} */ status) {
		await supabase.from('places').update({ status }).eq('id', id);
		laden();
	}

	async function artWechseln(/** @type {{ id: string, name: string, kind: string }} */ o) {
		const kind = o.kind === 'wish' ? 'visited' : 'wish';
		const { error } = await supabase.from('places').update({ kind }).eq('id', o.id);
		meldung = error
			? error.message
			: kind === 'visited'
				? `„${o.name}“ ist jetzt besucht.`
				: `„${o.name}“ ist jetzt ein Wunschziel.`;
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
	<WayfarerPruefen onfertig={laden} />
	<h2 id="ort-formular">{bearbeitet ? `Ort bearbeiten: ${ort.name}` : 'Neuer Ort'}</h2>
	<form onsubmit={speichern}>
		{#if vomGlobus}
			<p class="globus-hinweis">Vom Globus übernommen: Eine Adresssuche ist nicht nötig. Name und Land sind vorgeschlagen, bei Bedarf ändern und unten auf „Anlegen“ klicken.</p>
		{/if}
		<label>Art
			<select bind:value={ort.kind}>
				<option value="visited">Besucht</option>
				<option value="wish">Wunschziel</option>
			</select>
		</label>
		<label>Reise (für die Route, optional)
			<input list="reisen-liste" bind:value={ort.trip} maxlength="60" placeholder="z. B. Japan 2027" />
		</label>
		<label>Anreise: Wie bist du hierher gekommen? (optional)
			<select bind:value={ort.travel_mode}>
				<option value="">–</option>
				{#each Object.entries(VERKEHR) as [wert, v] (wert)}<option value={wert}>{v.symbol} {v.name}</option>{/each}
			</select>
		</label>
		<datalist id="reisen-liste">
			{#each reisen as r (r)}<option value={r}></option>{/each}
		</datalist>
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
		{#if bearbeitet}
			<p>
				<button>Änderungen speichern</button>
				<button type="button" class="chip" onclick={abbrechen}>Abbrechen</button>
			</p>
		{:else}
			<button>Anlegen (als Entwurf)</button>
		{/if}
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
	<p>
		<button class="chip" onclick={() => streckenAktualisieren(true)} disabled={rechnet}>Alle Strecken neu berechnen</button>
		<small>Strecken: OSRM und Overpass, Daten © OpenStreetMap-Mitwirkende</small>
	</p>
	<ul>
		{#each orte as o (o.id)}
			<li>
				{o.name}{o.kind === 'wish' ? ' (Wunschziel)' : ''} · {o.status === 'published' ? 'veröffentlicht' : 'Entwurf'}
				<input class="reise" list="reisen-liste" value={o.trip ?? ''} maxlength="60" placeholder="Reise"
					aria-label="Reise von {o.name}" onchange={(e) => reiseSetzen(o.id, e.currentTarget.value)} />
				<select class="anreise" value={o.travel_mode ?? ''} aria-label="Anreise nach {o.name}"
					onchange={(e) => anreiseSetzen(o.id, e.currentTarget.value)}>
					<option value="">Anreise –</option>
					{#each Object.entries(VERKEHR) as [wert, v] (wert)}<option value={wert}>{v.symbol} {v.name}</option>{/each}
				</select>
				<button class="chip" onclick={() => veroeffentlichen(o.id, o.status === 'published' ? 'draft' : 'published')}>
					{o.status === 'published' ? 'Zurückziehen' : 'Veröffentlichen'}
				</button>
				<button class="chip" onclick={() => bearbeiten(o)}>Bearbeiten</button>
				<button class="chip" onclick={() => artWechseln(o)}>{o.kind === 'wish' ? 'Als besucht markieren' : 'Zum Wunschziel machen'}</button>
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
	.reise { width: 10rem; display: inline-block; }
	.anreise { width: auto; display: inline-block; }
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
