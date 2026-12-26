<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { fotoLinks } from '#lib/fotos.js';

	/** @type {{ id: string, titel: string }} */
	let { id, titel } = $props();

	/** @type {{ id: string, title: string, body: string, entry_date: string | null, cover_path: string | null, status: string }[]} */
	let eintraege = $state([]);
	/** @type {Record<string, string>} */
	let links = $state({});
	let geladen = $state(false);
	let fehler = $state('');

	$effect(() => {
		if (!auth.session) return;
		laden();
	});

	async function laden() {
		const { data, error } = await supabase
			.from('entries')
			.select('id, title, body, entry_date, cover_path, status')
			.eq('section_id', id)
			.order('entry_date', { ascending: false, nullsFirst: false });
		fehler = error ? 'Einträge konnten nicht geladen werden: ' + error.message : '';
		eintraege = data ?? [];
		links = await fotoLinks(eintraege.flatMap((e) => (e.cover_path ? [e.cover_path] : [])));
		geladen = true;
	}
</script>

<h1>{titel}</h1>

{#if !auth.session}
	<p>Bitte anmelden.</p>
{:else if !geladen}
	<p>Lädt …</p>
{:else if fehler}
	<p role="alert">{fehler}</p>
{:else if eintraege.length === 0}
	<p>Hier gibt es noch nichts zu sehen.</p>
{:else}
	{#each eintraege as e (e.id)}
		<article class="eintrag">
			{#if e.cover_path && links[e.cover_path]}
				<img src={links[e.cover_path]} alt="" loading="lazy" />
			{/if}
			<h2>{e.title} {#if e.status === 'draft'}<small>(Entwurf)</small>{/if}</h2>
			{#if e.entry_date}<p class="datum">{new Date(e.entry_date).toLocaleDateString('de-DE')}</p>{/if}
			<!-- {e.body} fügt Text ein, nie HTML: <script> wird nur angezeigt, nicht ausgeführt -->
			<p class="text">{e.body}</p>
		</article>
	{/each}
{/if}

<style>
	.eintrag { background: var(--karte); border: 1px solid var(--rand); border-radius: 12px; padding: 1rem; margin-bottom: 1rem; }
	.eintrag img { width: 100%; max-height: 420px; object-fit: cover; border-radius: 8px; }
	.text { white-space: pre-line; }
	.datum { color: light-dark(#666, #999); margin-top: -0.5rem; }
</style>