<script>
	import { onMount } from 'svelte';
	import { supabase } from '#lib/supabase.js';
	import { resolve } from '$app/paths';

	let code = $state('');
	let name = $state('');
	let email = $state('');
	let passwort = $state('');
	let einverstanden = $state(false);
	let meldung = $state('');
	let fertig = $state(false);

	// Code aus dem Einladungslink übernehmen (…/registrieren?code=ABC123)
	onMount(() => {
		code = new URL(location.href).searchParams.get('code') ?? '';
	});

	async function registrieren(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		meldung = '';
		const { error } = await supabase.auth.signUp({
			email,
			password: passwort,
			options: {
				// Prüft der Auth-Hook in der Datenbank, nicht der Browser
				data: { invite_code: code.trim(), display_name: name.trim(), privacy_accepted: einverstanden },
				emailRedirectTo: location.origin + resolve('/login')
			}
		});
		if (error) {
			meldung = error.message;
			return;
		}
		fertig = true;
	}
</script>

<h1>Registrieren</h1>

{#if fertig}
	<p>Fast geschafft! Wir haben dir eine E-Mail geschickt. Klicke auf den Link darin, danach kannst du dich anmelden.</p>
{:else}
	<form onsubmit={registrieren}>
		<label>Einladungscode <input bind:value={code} required /></label>
		<label>Anzeigename (sehen andere Gäste) <input bind:value={name} maxlength="40" required /></label>
		<label>E-Mail <input type="email" bind:value={email} autocomplete="email" required /></label>
		<label>Passwort (mindestens 10 Zeichen)
			<input type="password" bind:value={passwort} minlength="10" autocomplete="new-password" required />
		</label>
		<label class="check">
			<input type="checkbox" bind:checked={einverstanden} required />
			Ich habe den <a href={resolve('/datenschutz')}>Datenschutzhinweis</a> gelesen und bin einverstanden.
		</label>
		<button>Konto anlegen</button>
	</form>
	{#if meldung}<p role="alert">{meldung}</p>{/if}
{/if}