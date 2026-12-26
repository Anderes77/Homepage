import { createClient } from '@supabase/supabase-js';
import { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } from '$app/env/public';

// Die eine Verbindung zu Supabase für die ganze Seite
export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);