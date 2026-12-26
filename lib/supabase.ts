import { createClient } from '@supabase/supabase-js';
export const supabase = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL || 'https://vezmcwgcdffytudocwwq.supabase.co', process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY || 'sb_publishable_uwXBZO_J6v3iUa6QIAg6IQ_GqeHB3Oz', { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } });
