<script>
	import { supabase } from '#lib/supabase.js';
	import { auth, loadRoles } from '#lib/auth.svelte.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';

	let name = $state('');
	let meldung = $state('');
	/** @type {{ id: string, qr: string, secret: string } | null} */
	let neuerFaktor = $state(null);
	let code = $state('');

	// Anzeigenamen laden, sobald die Sitzung da ist
	$effect(() => {
		const id = auth.session?.user.id;
		if (!id) return;
		supabase.from('profiles').select('display_name').eq('id', id).maybeSingle()
			.then(({ data }) => { name = data?.display_name ?? ''; });
	});

	async function nameSpeichern(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		const id = auth.session?.user.id;
		if (!id) return;
		const neu = name.trim();
		// .select('id') liefert die geänderten Zeilen zurück. RLS meldet keinen Fehler,
		// wenn keine Zeile passt (zum Beispiel ohne Profil), dann ist die Liste einfach leer.
		const { data, error } = await supabase.from('profiles').update({ display_name: neu }).eq('id', id).select('id');
		const ok = !error && (data?.length ?? 0) > 0;
		meldung = ok ? 'Gespeichert.' : 'Speichern fehlgeschlagen.';
		if (ok) auth.displayName = neu; // Begrüßung auf der Startseite gleich mit ändern
	}

	async function abmelden() {
		await supabase.auth.signOut();
		goto(resolve('/'));
	}

	async function kontoLoeschen() {
		if (!confirm('Konto wirklich löschen? Das kann nicht rückgängig gemacht werden.')) return;
		const { error } = await supabase.rpc('delete_my_account');
		if (error) {
			meldung = 'Löschen fehlgeschlagen.';
			return;
		}
		await supabase.auth.signOut();
		goto(resolve('/'));
	}

	// Zwei-Faktor: Authenticator-App verbinden (für Admins)
	async function appVerbinden() {
		const { data, error } = await supabase.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'Authenticator' });
		if (error) {
			meldung = error.message;
			return;
		}
		neuerFaktor = { id: data.id, qr: data.totp.qr_code, secret: data.totp.secret };
	}

	async function appBestaetigen(/** @type {SubmitEvent} */ e) {
		e.preventDefault();
		if (!neuerFaktor) return;
		const { error } = await supabase.auth.mfa.challengeAndVerify({ factorId: neuerFaktor.id, code });
		if (error) {
			meldung = 'Der Code stimmt nicht.';
			return;
		}
		neuerFaktor = null;
		meldung = 'Authenticator-App ist verbunden.';
		await loadRoles();
	}
</script>

<h1>Konto</h1>

{#if !auth.session}
	<p><a href={resolve('/login')}>Bitte anmelden.</a></p>
{:else}
	<form onsubmit={nameSpeichern}>
		<label>Anzeigename <input bind:value={name} maxlength="40" required /></label>
		<button>Speichern</button>
	</form>

	<p><a href={resolve('/passwort')}>Passwort ändern</a></p>

	{#if auth.isAdmin}
		<h2>Zwei-Faktor-Anmeldung</h2>
		{#if auth.aal === 'aal2'}
			<p>Aktiv. Du bist mit Code aus der App angemeldet.</p>
		{:else if neuerFaktor}
			<p>Scanne den QR-Code mit deiner Authenticator-App und gib den angezeigten Code ein.</p>
			<img src={neuerFaktor.qr} alt="QR-Code für die Authenticator-App" width="200" height="200" />
			<p>Ohne Kamera: <code>{neuerFaktor.secret}</code></p>
			<form onsubmit={appBestaetigen}>
				<label>Code <input bind:value={code} inputmode="numeric" maxlength="6" required /></label>
				<button>Bestätigen</button>
			</form>
		{:else}
			<button onclick={appVerbinden}>Authenticator-App verbinden</button>
		{/if}
	{/if}

	<h2>Abmelden und Löschen</h2>
	<button onclick={abmelden}>Abmelden</button>
	<button class="gefahr" onclick={kontoLoeschen}>Konto löschen</button>

	{#if meldung}<p role="status">{meldung}</p>{/if}
{/if}