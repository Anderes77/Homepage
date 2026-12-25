import { c as escape_html, o as attr } from "../../chunks/server.js";
import "../../chunks/index-server.js";
import { createClient } from "@supabase/supabase-js";
import "../../chunks/config.js";
createClient("https://mghpeuccxnrqwophqali.supabase.co", "sb_publishable_aeO70BaqNNtWvepJy3UnMw_VcWizwBd");
// src/routes/+page.svelte
function _page($$renderer, $$props) {
	$$renderer.component(($$renderer) => {
		let email = "";
		let passwort = "";
		$$renderer.push(`<h1>Mini-Aufgabenliste (Svelte)</h1> <p>${escape_html("")}</p> `);
		$$renderer.push(`<!--[-1--><form><input type="email"${attr("value", email)} placeholder="E-Mail" required=""/> <input type="password"${attr("value", passwort)} placeholder="Passwort" required=""/> <button>Anmelden</button></form>`);
		$$renderer.push(`<!--]-->`);
	});
}
export { _page as default };

//# sourceMappingURL=_page.svelte.js.map