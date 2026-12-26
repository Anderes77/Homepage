<script>
	import { supabase } from '#lib/supabase.js';
	import { loadRoles } from '#lib/auth.svelte.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';

	let email = $state('');
	let passwort = $state('');
	let code = $state('');
	let brauchtCode = $state(false);
	let meldung = $state('');

	async function anmelden(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		meldung = '';
		const { error } = await supabase.auth.signInWithPassword({ email, password: passwort });
		if (error) {
			meldung = 'Anmeldung fehlgeschlagen. Stimmen E-Mail und Passwort?';
			return;
		}
		// Hat das Konto eine Authenticator-App? Dann zusätzlich den Code abfragen
		const { data } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
		if (data?.nextLevel === 'aal2' && data.currentLevel !== 'aal2') {
			brauchtCode = true;
			return;
		}
		await fertig();
	}

	async function codePruefen(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const { data: faktoren } = await supabase.auth.mfa.listFactors();
		const totp = faktoren?.totp[0];
		if (!totp) return;
		const { error } = await supabase.auth.mfa.challengeAndVerify({ factorId: totp.id, code });
		if (error) {
			meldung = 'Der Code stimmt nicht. Bitte den aktuellen Code aus der App eingeben.';
			return;
		}
		await fertig();
	}

	async function fertig() {
		await loadRoles();
		goto(resolve('/'));
	}
</script>

<h1>Anmelden</h1>

{#if !brauchtCode}
	<form onsubmit={anmelden}>
		<label>E-Mail <input type="email" bind:value={email} autocomplete="email" required /></label>
		<label>Passwort <input type="password" bind:value={passwort} autocomplete="current-password" required /></label>
		<button>Anmelden</button>
	</form>
	<p><a href={resolve('/passwort')}>Passwort vergessen?</a></p>
{:else}
	<form onsubmit={codePruefen}>
		<label>Code aus der Authenticator-App
			<input bind:value={code} inputmode="numeric" autocomplete="one-time-code" maxlength="6" required />
		</label>
		<button>Bestätigen</button>
	</form>
{/if}

{#if meldung}<p role="alert">{meldung}</p>{/if}