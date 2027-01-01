# Sauvegarder la base, sur le Mac

Le projet Supabase est sur le **plan gratuit**, et la documentation de Supabase
est sans ambiguïté (lue le 2026-12-22) :

> « We automatically back up all Pro, Team, and Enterprise Plan projects on a
> daily basis. »
> — <https://supabase.com/docs/guides/platform/backups>

> « Database backups are not available for download for Free Plan projects. »
> — <https://supabase.com/docs/guides/platform/going-into-prod>

La même page de sauvegardes ajoute, pour les projets gratuits :

> « We recommend that free tier plan projects regularly export their data using
> the Supabase CLI `db dump` command […] and maintain off-site backups. »

Il n'existe donc **aucune sauvegarde du côté de Supabase**. Celle décrite ici
est la seule, et elle vit sur le Mac d'Ibrahima — décision du 2026-12-22,
[ADR 0091](adr/0091-une-seule-base-assumee.md).

## Ce que cette sauvegarde ne protège pas

À lire avant de s'en remettre à elle. Ces trois limites ne sont pas des
imperfections à corriger plus tard : ce sont les conséquences du plan gratuit et
d'une copie unique sur une seule machine.

1. **Jusqu'à 24 heures de données perdues.** Une copie par nuit, et pas de
   restauration à l'instant près — le « point-in-time recovery » est une option
   payante (« Pro, Team and Enterprise Plan projects can enable PITR as an
   add-on »). Une base perdue à 23 h, ce sont les réponses, les séries et les
   profils enfants créés depuis la nuit précédente.
2. **Ce n'est pas une sauvegarde hors site.** Elle est sur le même Mac que tout
   le reste. Un vol, un incendie, un disque mort emportent la base et sa copie
   dans le même geste. Supabase recommande explicitement « off-site backups » ;
   ce n'en est pas une.
3. **Les fichiers du stockage n'en sont pas.** L'export porte les _lignes_ de
   `storage.objects`, pas les octets des fichiers. Les illustrations téléversées
   depuis l'administration ne sont pas dedans.

## Ce que contient le fichier produit

C'est le fichier le plus sensible que ce projet produise. Nommément :

| Table                | Ce qu'elle porte                                                |
| -------------------- | --------------------------------------------------------------- |
| `auth.users`         | adresses électroniques des parents, empreintes de mots de passe |
| `public.children`    | **prénoms des enfants** et niveau scolaire                      |
| `public.parents`     | les comptes, leur langue, leur date de création                 |
| `public.consents`    | qui a accepté quelles CGU, et quand                             |
| le reste de `public` | tout le travail des enfants : tentatives, séries, badges        |

Conséquence, et elle est tenue par deux barrières dans le script lui-même :
ce fichier ne va **jamais** dans le dépôt — `overlearn00/over-learn` est
**public** — ni dans iCloud, Dropbox, Google Drive ou OneDrive.

## Le script

[`scripts/sauvegarde-base.sh`](../scripts/sauvegarde-base.sh). Il est versionné,
relisible, et **ce n'est pas un agent qui l'installe** : ni `launchd`, ni cron,
ni clé dans le Trousseau. Tout ce qui suit est à jouer par Ibrahima.

```bash
bash scripts/sauvegarde-base.sh
```

Ce qu'il fait, dans l'ordre :

1. vérifie ses outils (`jq`, `security`, `pg_dump` ≥ 17, `pg_restore`) ;
2. lit la **référence du projet** dans `.github/cibles.json`, et s'arrête si les
   cibles n'y visent plus la même base ;
3. vérifie la **destination** — hors de tout dépôt Git, hors de tout dossier
   synchronisé — _avant_ de la créer ;
4. lit le **mot de passe dans le Trousseau**, et s'arrête s'il n'y est pas ;
5. écrit l'export (`pg_dump`, format `custom`, schémas `public`, `auth`,
   `storage`, `supabase_migrations`) ;
6. **le contrôle** : taille plancher, `pg_restore --list` qui ouvre vraiment
   l'archive, et présence de `auth.users`, `public.parents`, `public.children`
   et `public.school_levels` dans la table des matières ;
7. **et seulement après**, applique la règle de conservation.

### Pourquoi `pg_dump` et non `supabase db dump`

Deux raisons, toutes deux vérifiées plutôt que supposées.

**Docker.** `supabase db dump` exige le démon Docker : vérifié le 2026-12-22
avec le démon arrêté, la CLI 3.0.0 répond
`DockerRunError: failed to connect to the docker API`. Le `CLAUDE.md` de ce
projet dit que Docker ne sert qu'à WebODM, jamais au démarrage, jamais laissé
ouvert. Une sauvegarde nocturne qui réveille Docker Desktop chaque nuit est
exactement ce que cette règle interdit. `pg_dump` fait le même travail sans
démon — c'est d'ailleurs lui que `supabase db dump` appelle.

**Le schéma `auth`.** `supabase db dump --dry-run` montre son propre script :
il passe `--exclude-schema "…|auth|…"`. Un export sans `auth` n'est **pas une
sauvegarde** : les comptes parents n'y sont pas, et comme `public.parents.id`
référence `auth.users (id)`, la restauration échouerait sur la clé étrangère. Le
script prend donc `auth` — et c'est précisément pour cela que le fichier produit
demande les précautions du paragraphe précédent.

### La règle de conservation

**Sept quotidiennes, quatre hebdomadaires, le reste effacé.** Ce n'est pas du
ménage de disque, c'est une règle de conservation : garder sans limite des
exports qui portent des prénoms d'enfants est en soi un manquement. Plus une
copie vit longtemps, plus elle survit à l'effacement qu'un parent a le droit de
demander, et plus elle a de chances de finir ailleurs.

- une semaine de quotidiennes : le temps de s'apercevoir d'un dégât ;
- un mois d'hebdomadaires : le temps d'un dégât qu'on n'a pas vu tout de suite ;
- rien au-delà, et pas d'archive « au cas où ».

L'hebdomadaire est un **lien dur** vers la quotidienne du jour : même contenu,
aucun octet de plus sur le disque, et l'effacement de la quotidienne ne la
touche pas. Elle est promue le premier jour d'une semaine ISO qui n'a pas encore
la sienne — une machine éteinte le lundi ne fait donc pas sauter un mois.

**Rien n'est jamais effacé avant que l'export du jour ne soit contrôlé.** C'est
le mode de panne le plus cruel d'une sauvegarde : l'export est vide, la rotation
tourne quand même, et au bout de sept nuits la dernière copie valable a disparu,
en vert, sans une ligne d'erreur. `scripts/sauvegarde-base.test.sh` le fait
refuser en CI — export de zéro octet, archive illisible, archive amputée,
`pg_dump` en échec — et vérifie à chaque fois qu'aucune ancienne copie n'a
bougé.

## Étape 1 — Le mot de passe dans le Trousseau

À faire **une fois**, par Ibrahima, dans son terminal. Aucun agent ne connaît ce
mot de passe et aucun ne doit le connaître.

```bash
security add-generic-password -s over-learn-db -a postgres -T /usr/bin/security -U -w
```

- `-w` **placé en dernier et sans valeur** demande le mot de passe par une
  invite : il ne passe donc ni par la ligne de commande, ni par l'historique du
  shell. L'ordre compte — `security` ne pose la question que si `-w` termine la
  commande. Avec une valeur (`-w motdepasse`), le mot de passe partirait dans
  l'historique du shell, ce qui est exactement ce qu'on évite ici.
- `-U` met à jour l'entrée si elle existe déjà (après une rotation du mot de
  passe de la base, par exemple).
- `-T /usr/bin/security` **autorise l'outil `security` à lire cette entrée sans
  demander confirmation**. C'est ce qui permet à la sauvegarde de tourner la
  nuit, sans personne devant l'écran. Ce que cela ouvre, dit franchement : tout
  processus lancé sous le compte d'Ibrahima peut lire cette entrée en appelant
  `/usr/bin/security`, sans invite. Sans ce `-T`, macOS demanderait une
  autorisation à chaque exécution et l'agent `launchd` resterait bloqué.

Le mot de passe de la base se trouve dans le tableau de bord Supabase →
Settings → Database. S'il a été perdu, il s'y **réinitialise** (ce qui invalide
l'ancien partout, y compris dans le secret `SUPABASE_DB_PASSWORD` de GitHub).

Vérifier que la lecture marche, sans afficher le mot de passe :

```bash
security find-generic-password -s over-learn-db -a postgres -w >/dev/null && echo "le Trousseau répond"
```

## Étape 2 — Un premier export à la main

Avant d'automatiser quoi que ce soit, le lancer une fois et regarder la sortie.

```bash
bash scripts/sauvegarde-base.sh
```

Ce qu'on voit quand cela a marché : les trois lignes `export contrôlé`,
`promue hebdomadaire de la semaine …`, `Sauvegarde terminée`, et un fichier
d'une taille plausible dans `~/Sauvegardes/over-learn/quotidiennes/`.

**Si la connexion échoue** (`could not connect`, `no route to host`) : la
connexion **directe** d'un projet Supabase est en **IPv6 seulement**. Sur un
réseau sans IPv6, il faut passer par le « session pooler », dont l'hôte se lit
dans le tableau de bord → Connect → Session pooler :

```bash
OL_PG_HOTE=<hôte du pooler> OL_PG_UTILISATEUR=postgres.rpqlcqtzoeqyaajoxlrz bash scripts/sauvegarde-base.sh
```

(Au 2026-12-22, `db.rpqlcqtzoeqyaajoxlrz.supabase.co` répond bien en IPv6 depuis
le Mac, et l'IPv6 sort de ce réseau : la connexion directe devrait suffire.)

## Étape 3 — L'agent `launchd`, posé par Ibrahima

Le fichier, à écrire dans
`~/Library/LaunchAgents/fr.overlearn.sauvegarde.plist` — en remplaçant les deux
chemins par les vrais :

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
  <dict>
    <key>Label</key>
    <string>fr.overlearn.sauvegarde</string>

    <key>ProgramArguments</key>
    <array>
      <string>/bin/bash</string>
      <string>/Users/ibrahimasorydiallo/Desktop/Over'Learn/scripts/sauvegarde-base.sh</string>
    </array>

    <!-- 3 h 30, une fois par nuit. -->
    <key>StartCalendarInterval</key>
    <dict>
      <key>Hour</key>
      <integer>3</integer>
      <key>Minute</key>
      <integer>30</integer>
    </dict>

    <!-- launchd ne lit pas le .zshrc : pg_dump doit être nommé ici. -->
    <key>EnvironmentVariables</key>
    <dict>
      <key>PATH</key>
      <string>/opt/homebrew/opt/postgresql@17/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    </dict>

    <key>StandardOutPath</key>
    <string>/Users/ibrahimasorydiallo/Sauvegardes/over-learn/journal.log</string>
    <key>StandardErrorPath</key>
    <string>/Users/ibrahimasorydiallo/Sauvegardes/over-learn/journal.log</string>

    <!-- PAS de RunAtLoad : le chargement ne doit pas déclencher un export. -->
    <key>RunAtLoad</key>
    <false/>
  </dict>
</plist>
```

**Il n'y a pas de `KeepAlive`, et c'est délibéré.** Un agent `launchd` avec
`KeepAlive` qui plante en boucle écrit un rapport de plantage à chaque
tentative et occupe la machine toute la nuit — le `CLAUDE.md` le rappelle parce
que c'est déjà arrivé ici. Une sauvegarde qui échoue doit échouer une fois, pas
réessayer indéfiniment.

Charger, puis vérifier :

```bash
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/fr.overlearn.sauvegarde.plist
```

```bash
launchctl print gui/$(id -u)/fr.overlearn.sauvegarde | head -20
```

Le déclencher une fois sans attendre la nuit, pour voir le journal se remplir :

```bash
launchctl kickstart -p gui/$(id -u)/fr.overlearn.sauvegarde
```

Pour l'arrêter :

```bash
launchctl bootout gui/$(id -u)/fr.overlearn.sauvegarde
```

### Vérifier de temps en temps, parce qu'un agent silencieux ment bien

Une sauvegarde qu'on ne regarde jamais n'est pas une sauvegarde. Deux gestes, à
faire une fois par mois :

```bash
ls -lh ~/Sauvegardes/over-learn/quotidiennes ~/Sauvegardes/over-learn/hebdomadaires
```

```bash
tail -30 ~/Sauvegardes/over-learn/journal.log
```

Sept quotidiennes, jusqu'à quatre hebdomadaires, des tailles du même ordre d'une
nuit à l'autre, et un journal qui finit par `Sauvegarde terminée`.

## Restaurer

Cette procédure **n'a jamais été jouée** — la jouer demanderait un second projet
Supabase, et il n'y en a pas. Elle est écrite pour exister le jour où elle
servira, pas pour être tenue pour acquise.

1. Créer un projet Supabase neuf, en `eu-west-3`, et noter son mot de passe.
2. Rejouer les migrations du dépôt (`supabase db push` depuis `main`), pour que
   le schéma vienne du dépôt et non de l'archive.
3. Restaurer **les données seules**, archive en main :

   ```bash
   PGPASSWORD=<le mot de passe du nouveau projet> pg_restore \
     --host=db.<nouvelle-ref>.supabase.co --port=5432 --username=postgres \
     --dbname=postgres --data-only --disable-triggers --no-owner --no-privileges \
     ~/Sauvegardes/over-learn/quotidiennes/<le fichier>.dump
   ```

4. Vérifier qu'un parent se connecte, et qu'il retrouve ses profils enfants.
5. Changer la cible dans `.github/cibles.json`, les secrets GitHub, et les
   variables des trois clients (voir [environnements.md](environnements.md)).

Ce qui ne reviendra pas : les fichiers du stockage, et tout ce qui a été écrit
depuis la dernière nuit.

## Voir aussi

- [ADR 0091](adr/0091-une-seule-base-assumee.md) — une seule base, assumée, et
  ce qui en découle.
- [environnements.md](environnements.md) — où tourne quoi, et quelles variables.
- [mise-en-production.md](mise-en-production.md) — la procédure d'ouverture aux
  familles.
