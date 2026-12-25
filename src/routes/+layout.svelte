<script>
	import '../app.css';
	import favicon from '#lib/assets/favicon.svg';
	import { bereiche } from '#lib/bereiche.js';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';

	/** @type {{ children: import('svelte').Snippet }} */
	let { children } = $props();
</script>

<svelte:head>
	<link rel="icon" href={favicon} />
	<title>Hobby-Webseite</title>
</svelte:head>

<header>
	<a class="logo" href={resolve('/')}>Hobby-Webseite</a>
	<nav>
		{#each bereiche as b (b.route)}
			<a href={resolve(b.route)} aria-current={page.route.id === b.route ? 'page' : undefined}>
				{b.titel}
			</a>
		{/each}
	</nav>
</header>

<main>
	{@render children()}
</main>

<footer>Private Seite · nur für eingeladene Gäste</footer>
