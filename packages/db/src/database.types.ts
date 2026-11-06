/* eslint-disable @typescript-eslint/no-explicit-any */
// GÉNÉRÉ par `pnpm db:types` (supabase gen types typescript --local).
// Ce contenu permissif est un provisoire : il permet au typecheck de passer
// avant le premier démarrage de la base. Dès que la base locale tourne, la
// commande le remplace par les vrais types du schéma.
export type Json = string | number | boolean | null | { [key: string]: Json } | Json[];

export type Database = {
  public: {
    Tables: Record<
      string,
      {
        Row: Record<string, any>;
        Insert: Record<string, any>;
        Update: Record<string, any>;
        Relationships: [];
      }
    >;
    Views: Record<string, never>;
    Functions: Record<string, { Args: Record<string, any>; Returns: any }>;
    Enums: Record<string, never>;
    CompositeTypes: Record<string, never>;
  };
};
