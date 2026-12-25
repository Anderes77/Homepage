<script>
	import { bereiche } from '#lib/bereiche.js';
	import { resolve } from '$app/paths';
</script>

<h1>Willkommen</h1>
<p>Schön, dass du da bist. Wähle einen Bereich:</p>

<div class="kacheln">
	{#each bereiche as b (b.route)}
		<a class="kachel" href={resolve(b.route)}>
			<strong>{b.titel}</strong>
			<span>{b.text}</span>
		</a>
	{/each}
</div>
