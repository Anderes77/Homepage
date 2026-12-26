<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { bereiche } from '#lib/bereiche.js';
	import { verkleinern } from '#lib/bild.js';

	/** @typedef {{ id: string, section_id: string, title: string, body: string, entry_date: string | null, cover_path: string | null, status: string }} Eintrag */

	/** @type {Eintrag[]} */
	let liste = $state([]);
	/** @type {Eintrag | null} */
	let aktuell = $state(null);
	/** @type {FileList | undefined} */
	let dateien = $state();
	let meldung = $state('');

	const leer = () => ({ id: '', section_id: 'projekte', title: '', body: '', entry_date: null, cover_path: null, status: 'draft' });

	$effect(() => {
		if (auth.isAdmin && auth.aal === 'aal2') laden();
	});

	async function laden() {
		const { data } = await supabase.from('entries').select('*').order('created_at', { ascending: false });
		liste = data ?? [];
	}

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
		meldung = 'Gespeichert.';
		aktuell = null;
		dateien = undefined;
		laden();
	}

	async function loeschen(/** @type {Eintrag} */ e) {
		if (!confirm(`„${e.title}“ wirklich löschen?`)) return;
		if (e.cover_path) await supabase.storage.from('fotos').remove([e.cover_path]);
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
	<button onclick={() => (aktuell = leer())}>Neuer Eintrag</button>
	<table>
		<thead><tr><th>Titel</th><th>Bereich</th><th>Status</th><th></th></tr></thead>
		<tbody>
			{#each liste as e (e.id)}
				<tr>
					<td>{e.title}</td>
					<td>{e.section_id}</td>
					<td>{e.status === 'published' ? 'veröffentlicht' : 'Entwurf'}</td>
					<td>
						<button onclick={() => (aktuell = { ...e })}>Bearbeiten</button>
						<button class="gefahr" onclick={() => loeschen(e)}>Löschen</button>
					</td>
				</tr>
			{/each}
		</tbody>
	</table>
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}