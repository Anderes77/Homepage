<script>
	import { bereiche } from '#lib/bereiche.js';
	import { auth } from '#lib/auth.svelte.js';
	import { resolve } from '$app/paths';
	import Countdown from '#lib/Countdown.svelte';

	let sichtbar = $derived(bereiche.filter((b) => auth.sections.includes(b.route.slice(1))));
</script>

<!-- Persönliche Begrüßung mit dem Anzeigenamen aus profiles, sonst neutral -->
<h1>{auth.displayName ? `Hallo, ${auth.displayName}!` : 'Willkommen'}</h1>

{#if !auth.ready}
	<p>Einen Moment …</p>
{:else if !auth.session}
	<p>Diese Seite ist privat. Bitte <a href={resolve('/login')}>melde dich an</a>.</p>
{:else if !auth.isMember && !auth.isAdmin}
	<p>Dein Konto ist noch keiner Gruppe zugeordnet. Bitte wende dich an Sebastian.</p>
{:else}
	<!-- Info zur Webseite. Achtung: Dieser Text steht im öffentlichen Repository, also nichts Persönliches. -->
	<section class="info">
		<p>
			Schön, dass du da bist! Das ist meine private Hobby-Webseite. Hier zeige ich, woran ich
			gerade baue, was ich in meiner Freizeit mache und wohin wir gereist sind.
		</p>
		<p>Welche Bereiche du siehst, hängt von deiner Gruppe ab.</p>
	</section>

	<!-- Nur für Gruppen, die Reisen sehen dürfen (Freunde sehen keine Reisepläne) -->
	{#if auth.sections.includes('reisen')}<Countdown />{/if}
	<p>Wähle einen Bereich:</p>
	<div class="kacheln">
		{#each sichtbar as b (b.route)}
			<a class="kachel" href={resolve(b.route)}>
				<strong>{b.titel}</strong>
				<span>{b.text}</span>
			</a>
		{/each}
	</div>
{/if}

<style>
	.info {
		background: var(--karte);
		border: 1px solid var(--rand);
		border-radius: 12px;
		padding: 0.25rem 1rem;
		margin-bottom: 1rem;
	}
</style>
