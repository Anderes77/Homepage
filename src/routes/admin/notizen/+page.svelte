<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { onMount } from 'svelte';
	import { ladeMarkdown } from '#lib/markdown.js';

	// Notizen nur für Admins mit Zwei-Faktor. Keine Passwörter oder Zugangsdaten speichern!
	/** @typedef {{ id: string, title: string, body: string, updated_at: string }} Notiz */

	/** @type {Notiz[]} */
	let notizen = $state([]);
	/** @type {{ id: string, title: string, body: string } | null} */
	let aktuell = $state(null);
	let meldung = $state('');
	/** @type {((text: string) => string) | null} */
	let md = $state(null);
	let vorschau = $state(false);

	// Markdown erst im Browser laden; bis dahin wird der Text einfach als Text gezeigt
	onMount(async () => {
		md = await ladeMarkdown();
	});

	$effect(() => {
		if (auth.isAdmin && auth.aal === 'aal2') laden();
	});

	async function laden() {
		const { data, error } = await supabase.from('admin_notes').select('id, title, body, updated_at').order('title');
		notizen = data ?? [];
		if (error) meldung = 'Notizen konnten nicht geladen werden: ' + error.message;
	}

	const neu = () => (aktuell = { id: '', title: '', body: '' });
	const bearbeiten = (/** @type {Notiz} */ n) => (aktuell = { id: n.id, title: n.title, body: n.body });

	async function speichern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		if (!aktuell) return;
		const daten = { title: aktuell.title.trim(), body: aktuell.body };
		const { error } = aktuell.id
			? await supabase.from('admin_notes').update(daten).eq('id', aktuell.id)
			: await supabase.from('admin_notes').insert(daten);
		meldung = error ? error.message : 'Gespeichert.';
		if (!error) aktuell = null;
		laden();
	}

	async function loeschen(/** @type {Notiz} */ n) {
		if (!confirm(`Notiz „${n.title}“ löschen?`)) return;
		const { error } = await supabase.from('admin_notes').delete().eq('id', n.id);
		meldung = error ? error.message : 'Gelöscht.';
		laden();
	}

	const datum = (/** @type {string} */ d) => new Date(d).toLocaleString('de-DE', { dateStyle: 'short', timeStyle: 'short' });
</script>

<h1>Notizen</h1>

{#if !auth.isAdmin || auth.aal !== 'aal2'}
	<p>Nur für Admins mit Zwei-Faktor-Anmeldung.</p>
{:else}
	<p class="hinweis">Nur ihr zwei Admins seht diese Notizen. Keine Passwörter oder Zugangsdaten eintragen, die gehören in den Passwortmanager.</p>

	{#if aktuell}
		<form onsubmit={speichern}>
			<label>Titel <input bind:value={aktuell.title} required maxlength="120" /></label>
			<label>Text (Markdown) <textarea bind:value={aktuell.body} rows="14" maxlength="20000"></textarea></label>
			<p class="info">Markdown: <code># Überschrift</code>, <code>**fett**</code>, <code>- Liste</code>, <code>[Text](https://…)</code>, Tabellen mit <code>| Spalte | Spalte |</code></p>
			<label class="haken"><input type="checkbox" bind:checked={vorschau} /> Vorschau anzeigen</label>
			{#if vorschau && md}
				<div class="md vorschau">{@html md(aktuell.body)}</div>
			{/if}
			<p>
				<button>Speichern</button>
				<button type="button" class="chip" onclick={() => (aktuell = null)}>Abbrechen</button>
			</p>
		</form>
	{:else}
		<p><button type="button" onclick={neu}>Neue Notiz</button></p>
	{/if}

	{#each notizen as n (n.id)}
		<article class="karte">
			<h2>{n.title}</h2>
			{#if md}
				<!-- bereinigt durch DOMPurify in markdown.js -->
				<div class="md">{@html md(n.body)}</div>
			{:else}
				<p class="text">{n.body}</p>
			{/if}
			<p class="info">
				zuletzt geändert {datum(n.updated_at)}
				<button type="button" class="chip" onclick={() => bearbeiten(n)}>Bearbeiten</button>
				<button type="button" class="chip gefahr" onclick={() => loeschen(n)}>Löschen</button>
			</p>
		</article>
	{:else}
		<p>Noch keine Notizen.</p>
	{/each}
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}

<style>
	.hinweis {
		padding: 0.6rem 0.9rem;
		border-left: 5px solid var(--akzent);
		border-radius: 0 8px 8px 0;
		background: color-mix(in srgb, var(--akzent) 18%, var(--karte));
	}
	.karte { border: 1px solid var(--rand); border-radius: 12px; padding: 0.75rem 1rem; margin-bottom: 0.75rem; background: var(--karte); }
	.karte h2 { margin: 0 0 0.25rem; font-size: 1.15rem; }
	.text { white-space: pre-line; overflow-wrap: anywhere; }
	.haken { display: flex; gap: 0.5rem; align-items: center; }
	.vorschau { border: 1px dashed var(--rand); border-radius: 8px; padding: 0.5rem 0.75rem; }
	.md :global(table) { border-collapse: collapse; width: 100%; margin: 0.5rem 0; font-size: 0.95rem; }
	.md :global(th), .md :global(td) { border: 1px solid var(--rand); padding: 0.3rem 0.5rem; text-align: left; vertical-align: top; }
	.md :global(th) { background: color-mix(in srgb, var(--akzent) 12%, var(--karte)); }
	.md :global(h1), .md :global(h2), .md :global(h3) { font-size: 1.05rem; margin: 0.75rem 0 0.25rem; }
	.md :global(code) { font-size: 0.9em; }
	.md { overflow-x: auto; overflow-wrap: anywhere; }
	.info { font-size: 0.85rem; display: flex; gap: 0.5rem; align-items: center; flex-wrap: wrap; }
</style>
