export * from './clients';
// Types d'erreur ré-exportés : les applications traduisent des codes d'erreur
// sans avoir à dépendre de supabase-js directement.
export type { AuthError, EmailOtpType, Factor, PostgrestError } from '@supabase/supabase-js';
export type { Database, Json } from './database.types';
