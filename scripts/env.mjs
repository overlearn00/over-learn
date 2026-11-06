// Lecteur .env minimal, sans dépendance : ces scripts tournent aussi en CI,
// où ajouter un paquet pour lire trois lignes n'aurait pas de sens.
import { existsSync, readFileSync } from 'node:fs';

// Next.js lit les variables depuis le dossier de l'app, pas depuis la racine du
// monorepo : le fichier de référence est donc apps/web/.env.local, et les
// scripts racine vont le chercher là plutôt que d'en imposer un second.
export function loadEnvFiles(files = ['apps/web/.env.local', '.env.local', '.env']) {
  for (const file of files) {
    if (!existsSync(file)) continue;
    for (const rawLine of readFileSync(file, 'utf8').split('\n')) {
      const line = rawLine.trim();
      if (!line || line.startsWith('#')) continue;
      const eq = line.indexOf('=');
      if (eq === -1) continue;
      const key = line.slice(0, eq).trim();
      let value = line.slice(eq + 1).trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }
      // Une valeur vide ne compte pas : sinon une ligne « CLE= » venant de
      // .env.example masquerait la vraie valeur écrite plus bas dans le fichier.
      if (value !== '' && !process.env[key]) process.env[key] = value;
    }
  }
}

export function requireEnv(name) {
  const value = process.env[name];
  if (!value) {
    console.error(
      `Variable d'environnement manquante : ${name}. Copier .env.example vers .env.local.`,
    );
    process.exit(1);
  }
  return value;
}
