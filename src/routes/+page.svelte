<script>
	import { bereiche } from '#lib/bereiche.js';
	import { auth } from '#lib/auth.svelte.js';
	import { resolve } from '$app/paths';
	import Countdown from '#lib/Countdown.svelte';

	let sichtbar = $derived(bereiche.filter((b) => auth.sections.includes(b.route.slice(1))));
</script>

<h1>Willkommen</h1>

{#if !auth.ready}
	<p>Einen Moment …</p>
{:else if !auth.session}
	<p>Diese Seite ist privat. Bitte <a href={resolve('/login')}>melde dich an</a>.</p>
{:else if !auth.isMember && !auth.isAdmin}
	<p>Dein Konto ist noch keiner Gruppe zugeordnet. Bitte wende dich an Sebastian.</p>
{:else}
	<!-- Nur für Gruppen, die Reisen sehen dürfen (Freunde sehen keine Reisepläne) -->
	{#if auth.sections.includes('reisen')}<Countdown />{/if}
	<p>Schön, dass du da bist. Wähle einen Bereich:</p>
	<div class="kacheln">
		{#each sichtbar as b (b.route)}
			<a class="kachel" href={resolve(b.route)}>
				<strong>{b.titel}</strong>
				<span>{b.text}</span>
			</a>
		{/each}
	</div>
{/if}