<script>
	import '../app.css';
	import { onMount } from 'svelte';
	import favicon from '#lib/assets/favicon.svg';
	import { bereiche } from '#lib/bereiche.js';
	import { auth, startAuth } from '#lib/auth.svelte.js';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';

	/** @type {{ children: import('svelte').Snippet }} */
	let { children } = $props();

	onMount(startAuth);

	// Nur Bereiche zeigen, die die Datenbank für diese Person freigibt
	let sichtbar = $derived(bereiche.filter((b) => auth.sections.includes(b.route.slice(1))));
</script>

<svelte:head>
	<link rel="icon" href={favicon} />
	<title>Hobby-Webseite</title>
</svelte:head>

<header>
	<a class="logo" href={resolve('/')}>Hobby-Webseite</a>
	<nav>
		{#each sichtbar as b (b.route)}
			<a href={resolve(b.route)} aria-current={page.route.id === b.route ? 'page' : undefined}>
				{b.titel}
			</a>
		{/each}
		{#if auth.session}
			{#if auth.isAdmin && auth.aal === 'aal2'}<a href={resolve('/admin')}>Admin</a>{/if}
			<a href={resolve('/konto')}>Konto</a>
		{:else if auth.ready}
			<a href={resolve('/login')}>Anmelden</a>
		{/if}
	</nav>
</header>

<main>
	{@render children()}
</main>

<footer>
	Private Seite · nur für eingeladene Gäste ·
	<a href={resolve('/datenschutz')}>Datenschutz</a>
</footer>