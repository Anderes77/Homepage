import { defineEnvVars } from "@sveltejs/kit/env";
import { handle_issues } from "@sveltejs/kit/internal/env";
// src/env.js
var variables = defineEnvVars({
	SUPABASE_URL: {
		public: true,
		static: true
	},
	SUPABASE_PUBLISHABLE_KEY: {
		public: true,
		static: true
	}
});
// .svelte-kit/generated/build/env/config.js
var issues = {};
var dynamic_private_env = {};
var explicit_public_env = {};
var rendered_env = {};
explicit_public_env.SUPABASE_URL = "https://mghpeuccxnrqwophqali.supabase.co";
explicit_public_env.SUPABASE_PUBLISHABLE_KEY = "sb_publishable_aeO70BaqNNtWvepJy3UnMw_VcWizwBd";
handle_issues(issues);
function set_env(env) {
	handle_issues({});
}
export { variables as a, set_env as i, explicit_public_env as n, rendered_env as r, dynamic_private_env as t };

//# sourceMappingURL=config.js.map