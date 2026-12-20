import { createClient } from "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm";
import { SUPABASE_URL, SUPABASE_KEY } from "./config.js";

const supabase = createClient(SUPABASE_URL, SUPABASE_KEY);
window.supabase = supabase; // für die Angriffstests in Etappe 4 über die Konsole

const $ = (id) => document.getElementById(id);
const meldung = (text) => { $("meldung").textContent = text; };

// Anmelden
$("login").addEventListener("submit", async (e) => {
  e.preventDefault();
  const { error } = await supabase.auth.signInWithPassword({
    email: $("email").value,
    password: $("passwort").value,
  });
  meldung(error ? "Anmeldung fehlgeschlagen: " + error.message : "");
});

// Liste laden: bewusst OHNE Filter auf user_id, das erledigt RLS
async function laden() {
  const { data, error } = await supabase
    .from("todos")
    .select("id, title, done, created_at")
    .order("created_at");
  if (error) return meldung("Laden fehlgeschlagen: " + error.message);

  $("liste").innerHTML = "";
  for (const todo of data) {
    const li = document.createElement("li");
    const box = document.createElement("input");
    box.type = "checkbox";
    box.checked = todo.done;
    box.addEventListener("change", () => abhaken(todo.id, box.checked));
    const text = document.createElement("span");
    text.textContent = " " + todo.title + " "; // kein HTML wird ausgeführt
    const weg = document.createElement("button");
    weg.textContent = "Löschen";
    weg.addEventListener("click", () => loeschen(todo.id));
    li.append(box, text, weg);
    $("liste").append(li);
  }
}

// Hinzufügen: nur title, die user_id setzt die Datenbank
$("neu").addEventListener("submit", async (e) => {
  e.preventDefault();
  const { error } = await supabase.from("todos").insert({ title: $("titel").value });
  if (error) return meldung("Speichern fehlgeschlagen: " + error.message);
  $("titel").value = "";
  laden();
});

async function abhaken(id, done) {
  const { error } = await supabase.from("todos").update({ done }).eq("id", id);
  if (error) meldung("Ändern fehlgeschlagen: " + error.message);
  laden();
}

async function loeschen(id) {
  const { error } = await supabase.from("todos").delete().eq("id", id);
  if (error) meldung("Löschen fehlgeschlagen: " + error.message);
  laden();
}

// Abmelden
$("logout").addEventListener("click", async () => {
  await supabase.auth.signOut();
});

// Reagiert auf An- und Abmelden
supabase.auth.onAuthStateChange((_event, session) => {
  const angemeldet = !!session;
  $("login").hidden = angemeldet;
  $("bereich").hidden = !angemeldet;
  $("liste").innerHTML = "";
  if (angemeldet) {
    $("wer").textContent = session.user.email;
    setTimeout(laden, 0); // keine Supabase-Aufrufe direkt im Callback
  }
});