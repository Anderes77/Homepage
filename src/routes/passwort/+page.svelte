<script>
	import { onMount } from 'svelte';
	import { supabase } from '#lib/supabase.js';
	import { resolve } from '$app/paths';

	let email = $state('');
	let neu = $state('');
	let modus = $state('anfordern'); // 'anfordern' | 'neu' | 'fertig'
	let meldung = $state('');

	onMount(() => {
		// Kommt man über den Link aus der E-Mail, meldet Supabase PASSWORD_RECOVERY
		const { data } = supabase.auth.onAuthStateChange((event) => {
			if (event === 'PASSWORD_RECOVERY') modus = 'neu';
		});
		return () => data.subscription.unsubscribe();
	});

	async function anfordern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		await supabase.auth.resetPasswordForEmail(email, {
			redirectTo: location.origin + resolve('/passwort')
		});
		// Immer dieselbe Antwort, damit niemand testen kann, welche Adressen es gibt
		meldung = 'Wenn es ein Konto mit dieser Adresse gibt, ist jetzt eine E-Mail unterwegs.';
	}

	async function speichern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const { error } = await supabase.auth.updateUser({ password: neu });
		if (error) {
			meldung = error.message;
			return;
		}
		modus = 'fertig';
	}
</script>

<h1>Passwort</h1>

{#if modus === 'anfordern'}
	<form onsubmit={anfordern}>
		<label>E-Mail <input type="email" bind:value={email} required /></label>
		<button>Link zum Zurücksetzen schicken</button>
	</form>
{:else if modus === 'neu'}
	<form onsubmit={speichern}>
		<label>Neues Passwort <input type="password" bind:value={neu} minlength="10" autocomplete="new-password" required /></label>
		<button>Speichern</button>
	</form>
{:else}
	<p>Dein Passwort ist geändert. <a href={resolve('/')}>Zur Startseite</a></p>
{/if}
{#if meldung}<p role="status">{meldung}</p>{/if}