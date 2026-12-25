<script>
  import { onMount } from 'svelte';
  import { supabase } from '#lib/supabase.js';

  let session = $state(null);
  let todos = $state([]);
  let email = $state('');
  let passwort = $state('');
  let titel = $state('');
  let meldung = $state('');

  // Liste laden: wie bei der Testseite ohne Filter auf user_id
  async function laden() {
    const { data, error } = await supabase
      .from('todos')
      .select('id, title, done, created_at')
      .order('created_at');
    if (error) { meldung = 'Laden fehlgeschlagen: ' + error.message; return; }
    todos = data; // Zuweisen genügt, Svelte aktualisiert die Anzeige
  }

  // Läuft nur im Browser, nicht beim Vorab-Rendern
  onMount(() => {
    supabase.auth.getSession().then(({ data }) => {
      session = data.session;
      if (session) laden();
    });
    const { data } = supabase.auth.onAuthStateChange((_event, neu) => {
      session = neu;
      todos = [];
      if (neu) setTimeout(laden, 0);
    });
    return () => data.subscription.unsubscribe();
  });

  async function anmelden(e) {
    e.preventDefault();
    const { error } = await supabase.auth.signInWithPassword({ email, password: passwort });
    meldung = error ? 'Anmeldung fehlgeschlagen: ' + error.message : '';
  }

  async function hinzufuegen(e) {
    e.preventDefault();
    const { error } = await supabase.from('todos').insert({ title: titel });
    if (error) { meldung = 'Speichern fehlgeschlagen: ' + error.message; return; }
    titel = '';
    laden();
  }

  async function abhaken(todo) {
    const { error } = await supabase.from('todos').update({ done: !todo.done }).eq('id', todo.id);
    if (error) meldung = 'Ändern fehlgeschlagen: ' + error.message;
    laden();
  }

  async function loeschen(todo) {
    const { error } = await supabase.from('todos').delete().eq('id', todo.id);
    if (error) meldung = 'Löschen fehlgeschlagen: ' + error.message;
    laden();
  }
</script>

<h1>Mini-Aufgabenliste (Svelte)</h1>
<p>{meldung}</p>

{#if session}
  <p>
    Angemeldet als <b>{session.user.email}</b>
    <button onclick={() => supabase.auth.signOut()}>Abmelden</button>
  </p>
  <form onsubmit={hinzufuegen}>
    <input bind:value={titel} placeholder="Neue Aufgabe" maxlength="200" required>
    <button>Hinzufügen</button>
  </form>
  <ul>
    {#each todos as todo (todo.id)}
      <li>
        <input type="checkbox" checked={todo.done} onchange={() => abhaken(todo)}>
        {todo.title}
        <button onclick={() => loeschen(todo)}>Löschen</button>
      </li>
    {/each}
  </ul>
{:else}
  <form onsubmit={anmelden}>
    <input type="email" bind:value={email} placeholder="E-Mail" required>
    <input type="password" bind:value={passwort} placeholder="Passwort" required>
    <button>Anmelden</button>
  </form>
{/if}