<script>
	import { onMount } from 'svelte';

	// Abreisedatum hier eintragen (JJJJ-MM-TT). Nach dem Tag verschwindet der Kasten von selbst.
	const ABREISE = '2027-05-13';
	const ZIEL = 'Japan';

	/** @type {number | null} */
	let tage = $state(null);

	// Erst im Browser rechnen, damit immer das heutige Datum zählt
	onMount(() => {
		const heute = new Date();
		heute.setHours(0, 0, 0, 0);
		tage = Math.round((new Date(ABREISE + 'T00:00:00').getTime() - heute.getTime()) / 86400000);
	});
</script>

{#if tage !== null && tage > 0}
	<p class="countdown">Noch <strong>{tage}</strong> {tage === 1 ? 'Tag' : 'Tage'} bis {ZIEL}!</p>
{:else if tage === 0}
	<p class="countdown">Heute geht es los nach {ZIEL}!</p>
{/if}

<style>
	.countdown {
		padding: 0.6rem 0.9rem;
		border-left: 5px solid var(--akzent);
		border-radius: 0 8px 8px 0;
		background: color-mix(in srgb, var(--akzent) 18%, var(--karte));
		font-size: 1.1rem;
	}
</style>
