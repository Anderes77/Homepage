<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { bereiche } from '#lib/bereiche.js';
	import { verkleinern } from '#lib/bild.js';
	import { fotoLinks } from '#lib/fotos.js';
	import { STATUS, WERKZEUG } from '#lib/projekte.js';

	/** @typedef {{ id: string, section_id: string, title: string, body: string, entry_date: string | null, cover_path: string | null, status: string }} Eintrag */
	/** @typedef {{ tool: string, status: string, version: string | null, started_on: string | null, finished_on: string | null, link_url: string | null, repo_url: string | null, download_url: string | null }} Details */
	/** @typedef {{ id: string, path: string, caption: string, sort: number }} Foto */

	/** @type {Eintrag[]} */
	let liste = $state([]);
	/** @type {Eintrag | null} */
	let aktuell = $state(null);
	/** @type {Details} */
	let details = $state(leereDetails());
	/** @type {Foto[]} */
	let fotos = $state([]);
	/** @type {Record<string, string>} */
	let links = $state({});
	/** @type {FileList | undefined} */
	let dateien = $state();
	/** @type {FileList | undefined} */
	let weitere = $state();
	let meldung = $state('');

	const leer = () => ({ id: '', section_id: 'projekte', title: '', body: '', entry_date: null, cover_path: null, status: 'draft' });

	/** @returns {Details} */
	function leereDetails() {
		return { tool: 'app_inventor', status: 'in_arbeit', version: null, started_on: null, finished_on: null, link_url: null, repo_url: null, download_url: null };
	}

	$effect(() => {
		if (auth.isAdmin && auth.aal === 'aal2') laden();
	});

	async function laden() {
		const { data } = await supabase.from('entries').select('*').order('created_at', { ascending: false });
		liste = data ?? [];
	}

	function neu() {
		aktuell = leer();
		details = leereDetails();
		fotos = [];
		links = {};
	}

	/** Eintrag zum Bearbeiten öffnen, dazu Projekt-Angaben und weitere Fotos laden */
	async function bearbeiten(/** @type {Eintrag} */ e) {
		aktuell = { ...e };
		details = leereDetails();
		const [{ data: d }, { data: f }] = await Promise.all([
			supabase.from('project_details').select('tool, status, version, started_on, finished_on, link_url, repo_url, download_url').eq('entry_id', e.id).maybeSingle(),
			supabase.from('entry_photos').select('id, path, caption, sort').eq('entry_id', e.id).order('sort')
		]);
		if (d) details = d;
		fotos = f ?? [];
		links = await fotoLinks(fotos.map((x) => x.path));
	}

	/** Leere Eingaben als null speichern (die Datenbank erwartet null statt „“) */
	const oderNull = (/** @type {string | null} */ w) => (w && w.trim() ? w.trim() : null);

	async function speichern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		if (!aktuell) return;
		meldung = 'Speichert …';
		const { id, ...felder } = aktuell;
		// Neuer Eintrag: erst anlegen, damit es eine id für den Foto-Pfad gibt
		const antwort = id
			? await supabase.from('entries').update(felder).eq('id', id).select().single()
			: await supabase.from('entries').insert(felder).select().single();
		if (antwort.error) {
			meldung = antwort.error.message;
			return;
		}
		/** @type {Eintrag} */
		let eintrag = antwort.data;

		// Projekt-Angaben nur im Bereich Projekte
		if (eintrag.section_id === 'projekte') {
			const { error } = await supabase.from('project_details').upsert({
				entry_id: eintrag.id,
				tool: details.tool,
				status: details.status,
				version: oderNull(details.version),
				started_on: oderNull(details.started_on),
				finished_on: oderNull(details.finished_on),
				link_url: oderNull(details.link_url),
				repo_url: oderNull(details.repo_url),
				download_url: oderNull(details.download_url)
			});
			if (error) {
				meldung = 'Projekt-Angaben: ' + error.message;
				return;
			}
		}

		const datei = dateien?.[0];
		if (datei) {
			const blob = await verkleinern(datei);
			const pfad = `${eintrag.section_id}/${eintrag.id}/titel.jpg`;
			const hoch = await supabase.storage.from('fotos').upload(pfad, blob, { contentType: 'image/jpeg', upsert: true });
			if (hoch.error) {
				meldung = 'Foto-Upload fehlgeschlagen: ' + hoch.error.message;
				return;
			}
			await supabase.from('entries').update({ cover_path: pfad }).eq('id', eintrag.id);
		}

		// Weitere Fotos (z. B. Screenshots) hinten anhängen
		let nr = fotos.reduce((max, f) => Math.max(max, f.sort), 0);
		for (const f of weitere ?? []) {
			meldung = `Lädt ${f.name} hoch …`;
			const blob = await verkleinern(f);
			const pfad = `${eintrag.section_id}/${eintrag.id}/${crypto.randomUUID()}.jpg`;
			const hoch = await supabase.storage.from('fotos').upload(pfad, blob, { contentType: 'image/jpeg' });
			if (hoch.error) {
				meldung = 'Foto-Upload fehlgeschlagen: ' + hoch.error.message;
				return;
			}
			const { error } = await supabase.from('entry_photos').insert({ entry_id: eintrag.id, path: pfad, sort: ++nr });
			if (error) {
				meldung = 'Foto speichern fehlgeschlagen: ' + error.message;
				return;
			}
		}

		meldung = 'Gespeichert.';
		aktuell = null;
		dateien = undefined;
		weitere = undefined;
		laden();
	}

	async function beschriftung(/** @type {Foto} */ f) {
		const { error } = await supabase.from('entry_photos').update({ caption: f.caption }).eq('id', f.id);
		meldung = error ? 'Beschriftung nicht gespeichert: ' + error.message : 'Beschriftung gespeichert.';
	}

	async function fotoEntfernen(/** @type {Foto} */ f) {
		if (!confirm('Dieses Foto entfernen?')) return;
		await supabase.storage.from('fotos').remove([f.path]);
		await supabase.from('entry_photos').delete().eq('id', f.id);
		fotos = fotos.filter((x) => x.id !== f.id);
	}

	async function loeschen(/** @type {Eintrag} */ e) {
		if (!confirm(`„${e.title}“ wirklich löschen?`)) return;
		// Alle Dateien im Ordner des Eintrags entfernen (Titelbild und weitere Fotos).
		// Die Zeilen in entry_photos und project_details verschwinden mit dem Eintrag (on delete cascade).
		const ordner = `${e.section_id}/${e.id}`;
		const { data: imOrdner } = await supabase.storage.from('fotos').list(ordner, { limit: 1000 });
		const pfade = (imOrdner ?? []).map((d) => `${ordner}/${d.name}`);
		if (pfade.length) await supabase.storage.from('fotos').remove(pfade);
		await supabase.from('entries').delete().eq('id', e.id);
		laden();
	}
</script>

<h1>Einträge verwalten</h1>

{#if !auth.isAdmin || auth.aal !== 'aal2'}
	<p>Nur für Admins mit Zwei-Faktor-Anmeldung.</p>
{:else if aktuell}
	<form onsubmit={speichern}>
		<label>Bereich
			<select bind:value={aktuell.section_id} disabled={!!aktuell.id}>
				{#each bereiche as b (b.route)}<option value={b.route.slice(1)}>{b.titel}</option>{/each}
			</select>
		</label>
		<label>Titel <input bind:value={aktuell.title} maxlength="120" required /></label>
		<label>Datum <input type="date" bind:value={aktuell.entry_date} /></label>
		<label>Text <textarea bind:value={aktuell.body} rows="8"></textarea></label>
		<label>Titelbild <input type="file" accept="image/*" bind:files={dateien} /></label>

		{#if aktuell.section_id === 'projekte'}
			<fieldset>
				<legend>Projekt</legend>
				<label>Werkzeug
					<select bind:value={details.tool}>
						{#each Object.entries(WERKZEUG) as [wert, name] (wert)}<option value={wert}>{name}</option>{/each}
					</select>
				</label>
				<label>Stand
					<select bind:value={details.status}>
						{#each Object.entries(STATUS) as [wert, name] (wert)}<option value={wert}>{name}</option>{/each}
					</select>
				</label>
				<label>Version (z. B. 2.3) <input bind:value={details.version} maxlength="20" /></label>
				<label>Begonnen <input type="date" bind:value={details.started_on} /></label>
				<label>Fertig seit <input type="date" bind:value={details.finished_on} /></label>
				<label>Link zum Ansehen (https://…) <input type="url" bind:value={details.link_url} pattern="https://.*" /></label>
				<label>Link zum Quellcode (https://…) <input type="url" bind:value={details.repo_url} pattern="https://.*" /></label>
				<label>Download-Link für den QR-Code (https://…) <input type="url" bind:value={details.download_url} pattern="https://.*" /></label>
			</fieldset>
		{/if}

		<fieldset>
			<legend>Weitere Fotos (z. B. Screenshots)</legend>
			{#each fotos as f (f.id)}
				<div class="foto">
					{#if links[f.path]}<img src={links[f.path]} alt="" />{/if}
					<input bind:value={f.caption} maxlength="200" placeholder="Beschriftung" onchange={() => beschriftung(f)} />
					<button type="button" class="gefahr" onclick={() => fotoEntfernen(f)}>Entfernen</button>
				</div>
			{/each}
			<label>Fotos hinzufügen <input type="file" accept="image/*" multiple bind:files={weitere} /></label>
		</fieldset>

		<label>Status
			<select bind:value={aktuell.status}>
				<option value="draft">Entwurf (nur für Admins sichtbar)</option>
				<option value="published">Veröffentlicht</option>
			</select>
		</label>
		<button>Speichern</button>
		<button type="button" onclick={() => (aktuell = null)}>Abbrechen</button>
	</form>
{:else}
	<button onclick={neu}>Neuer Eintrag</button>
	<table>
		<thead><tr><th>Titel</th><th>Bereich</th><th>Status</th><th></th></tr></thead>
		<tbody>
			{#each liste as e (e.id)}
				<tr>
					<td>{e.title}</td>
					<td>{e.section_id}</td>
					<td>{e.status === 'published' ? 'veröffentlicht' : 'Entwurf'}</td>
					<td>
						<button onclick={() => bearbeiten(e)}>Bearbeiten</button>
						<button class="gefahr" onclick={() => loeschen(e)}>Löschen</button>
					</td>
				</tr>
			{/each}
		</tbody>
	</table>
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}

<style>
	fieldset { border: 1px solid var(--rand); border-radius: 8px; margin: 1rem 0; }
	.foto { display: flex; gap: 0.5rem; align-items: center; margin-bottom: 0.5rem; }
	.foto img { width: 80px; height: 60px; object-fit: cover; border-radius: 4px; }
	.foto input { flex: 1; }
</style>
