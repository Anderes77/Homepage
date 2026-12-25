import { variables } from "../../../../src/env.js";
import { validate, handle_issues } from '@sveltejs/kit/internal/env';

const issues = {};

export { variables }

export const dynamic_private_env = {};

export const explicit_public_env = {};

export const rendered_env = {};

explicit_public_env.SUPABASE_URL = "https://mghpeuccxnrqwophqali.supabase.co";

explicit_public_env.SUPABASE_PUBLISHABLE_KEY = "sb_publishable_aeO70BaqNNtWvepJy3UnMw_VcWizwBd";

handle_issues(issues);

export function set_env(env) {
	const issues = {};
	
	handle_issues(issues);
}

set_env({SUPABASE_URL:"https://mghpeuccxnrqwophqali.supabase.co",SUPABASE_PUBLISHABLE_KEY:"sb_publishable_aeO70BaqNNtWvepJy3UnMw_VcWizwBd"});