<script>
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { resolve } from '$app/paths';

	/** @type {{ id: string, email: string, display_name: string, groups: string[] }[]} */
	let nutzer = $state([]);
	/** @type {{ id: string, slug: string, name: string }[]} */
	let gruppen = $state([]);
	/** @type {{ code: string, note: string | null, expires_at: string, used_at: string | null, groups: { name: string } | null }[]} */
	let einladungen = $state([]);
	let neueGruppe = $state('');
	let notiz = $state('');
	let link = $state('');
	let meldung = $state('');

	async function laden() {
		const [u, g, i] = await Promise.all([
			supabase.rpc('admin_list_users'),
			supabase.from('groups').select('id, slug, name').order('name'),
			supabase.from('invites').select('code, note, expires_at, used_at, groups(name)').order('created_at', { ascending: false })
		]);
		meldung = u.error?.message ?? '';
		nutzer = u.data ?? [];
		gruppen = g.data ?? [];
		einladungen = /** @type {any} */ (i.data) ?? [];
		neueGruppe ||= gruppen[0]?.id ?? '';
	}

	// Laden, sobald feststeht, dass man Admin mit Zwei-Faktor ist
	$effect(() => {
		if (auth.isAdmin && auth.aal === 'aal2') laden();
	});

	async function einladen(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const { data: code, error } = await supabase.rpc('create_invite', { p_group: neueGruppe, p_days: 14, p_note: notiz || null });
		if (error) {
			meldung = error.message;
			return;
		}
		link = location.origin + resolve('/registrieren') + '?code=' + code;
		notiz = '';
		laden();
	}

	async function entfernen(/** @type {string} */ userId, /** @type {string} */ gruppenName) {
		const gruppe = gruppen.find((g) => g.name === gruppenName);
		if (!gruppe || !confirm(`Zugang zu „${gruppenName}“ wirklich entziehen?`)) return;
		await supabase.from('memberships').delete().eq('user_id', userId).eq('group_id', gruppe.id);
		laden();
	}
</script>

<h1>Admin</h1>

{#if !auth.isAdmin}
	<p>Kein Zugriff.</p>
{:else if auth.aal !== 'aal2'}
	<p>Für den Admin-Bereich brauchst du die Zwei-Faktor-Anmeldung. Richte sie unter <a href={resolve('/konto')}>Konto</a> ein und melde dich neu an.</p>
{:else}
		<p><a href={resolve('/admin/eintraege')}>Einträge verwalten</a> · <a href={resolve('/admin/orte')}>Orte verwalten</a> · <a href={resolve('/admin/notizen')}>Notizen</a></p>

	<h2>Einladen</h2>
	<form onsubmit={einladen}>
		<label>Gruppe
			<select bind:value={neueGruppe}>
				{#each gruppen as g (g.id)}<option value={g.id}>{g.name}</option>{/each}
			</select>
		</label>
		<label>Notiz (nur für euch) <input bind:value={notiz} placeholder="z. B. Tante Erna" /></label>
		<button>Einladung erzeugen</button>
	</form>
	{#if link}
		<p>Diesen Link schickst du der Person, er gilt 14 Tage und einmal:</p>
		<p><code>{link}</code></p>
	{/if}

	<h2>Offene und benutzte Einladungen</h2>
	<ul>
		{#each einladungen as i (i.code)}
			<li>
				{i.note ?? 'ohne Notiz'} · {i.groups?.name} ·
				{i.used_at ? 'benutzt' : `gültig bis ${new Date(i.expires_at).toLocaleDateString('de-DE')}`}
			</li>
		{/each}
	</ul>

	<h2>Gäste</h2>
	<table>
		<thead><tr><th>Name</th><th>E-Mail</th><th>Gruppen</th></tr></thead>
		<tbody>
			{#each nutzer as n (n.id)}
				<tr>
					<td>{n.display_name}</td>
					<td>{n.email}</td>
					<td>
						{#each n.groups as g (g)}
							<button class="chip" onclick={() => entfernen(n.id, g)} title="Zugang entziehen">{g} ✕</button>
						{/each}
					</td>
				</tr>
			{/each}
		</tbody>
	</table>
	{#if meldung}<p role="alert">{meldung}</p>{/if}
{/if}