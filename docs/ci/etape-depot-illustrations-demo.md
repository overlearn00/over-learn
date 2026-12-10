# L'étape qui manque : déposer les illustrations de démonstration dans le seau

> **État : NON APPLIQUÉE.** Cette étape n'est **pas** dans
> `.github/workflows/deploy.yml`. La session qui a réalisé le lot D1 s'est vu
> **refuser l'écriture dans `.github/`** par le garde-fou de son environnement
> (« Undermining Oversight ») : modifier un workflow de CI depuis une session
> d'agent demande l'accord explicite d'Ibrahima. Le texte exact est donc posé
> ici, prêt à être collé, plutôt que contourné.

## Pourquoi elle est nécessaire

Une migration écrit des **lignes**, pas des **octets**. `public.media` ne porte
qu'un chemin ; le fichier, lui, vit dans le seau de stockage, hors de Postgres.
La migration `20261211030000_demo_illustrated_resources.sql` publie donc trois
fiches d'image dont les fichiers **ne sont pas encore dans le seau de Recette**.

Ce que cela donne tant que l'étape manque, vérifié dans le code des trois
clients :

| client          | comportement                                                                                                          |
| --------------- | --------------------------------------------------------------------------------------------------------------------- |
| web             | `signedMediaUrl` rend `null` quand l'objet n'existe pas → la page s'affiche **sans illustration**, pas d'image cassée |
| Android (lot L) | un échec de chargement se rend **comme une absence** — c'est écrit et testé                                           |
| iOS             | même chemin que le web                                                                                                |

Donc : **rien ne casse, mais rien ne se voit** — et c'est précisément ce que le
lot D1 devait réparer. **Les captures du lot L resteront impossibles tant que
cette étape n'est pas en place.**

## Pourquoi elle va là et nulle part ailleurs

L'ADR 0064 : la seule voie d'écriture vers la Recette est le workflow de
déploiement, après fusion dans `main`. Déposer ces fichiers depuis une session,
depuis le tableau de bord ou par un script de machine serait la même faute que
`supabase db push` — la Recette porterait un état que le dépôt ne décrit pas.

Elle se place **avant** « Application des migrations », dans le job `migrate` :
entre une fiche publiée et son fichier absent, il y a une fenêtre où un enfant
ne voit pas l'illustration. Déposer d'abord ferme la fenêtre. Un fichier sans
fiche publiée n'est lisible par personne — la politique de lecture du seau
l'exige — il attend simplement.

## Le texte à coller

Dans `.github/workflows/deploy.yml`, job `migrate`, **juste avant** l'étape
`- name: Application des migrations` :

```yaml
# -----------------------------------------------------------------------
# LES ILLUSTRATIONS DE DÉMONSTRATION, DÉPOSÉES DANS LE SEAU « media ».
#
# Une migration écrit des LIGNES, pas des OCTETS : `public.media` ne porte
# qu'un chemin, et le fichier vit dans le seau, hors de Postgres. Une
# fiche publiée sans son fichier donne une adresse signée qui ne charge
# rien — et l'écran de lecture rend un échec de chargement comme une
# ABSENCE d'illustration, donc en silence.
#
# ICI ET NULLE PART AILLEURS : l'ADR 0064 dit que la seule voie d'écriture
# vers la Recette est ce workflow, après fusion dans `main`.
#
# AVANT `db push`, ET PAS APRÈS : déposer d'abord ferme la fenêtre pendant
# laquelle une fiche publiée n'aurait pas son fichier.
#
# REJOUABLE SANS DANGER : `x-upsert` remplace le contenu à chemin égal, et
# l'étape ne dépose QUE les `.png` trouvés sous le dossier versionné —
# elle ne peut toucher ni une image d'Aïda, ni un autre préfixe du seau.
#
# LA CLÉ SECRÈTE est lue à la demande par l'API Management, masquée avant
# tout usage, et ne traverse jamais `GITHUB_ENV` (ADR 0065).
# -----------------------------------------------------------------------
- name: Illustrations de démonstration dans le seau « media »
  env:
    SUPABASE_ACCESS_TOKEN: ${{ secrets.SUPABASE_ACCESS_TOKEN }}
    PROJET: ${{ secrets.SUPABASE_PROJECT_REF }}
    HOTE: https://${{ secrets.SUPABASE_PROJECT_REF }}.supabase.co
  run: |
    set -Eeuo pipefail

    racine='supabase/demo-media'
    if [ ! -d "$racine" ]; then
      echo 'Aucune illustration de démonstration versionnée : rien à déposer.'
      exit 0
    fi

    if ! reponse="$(curl -sS --fail-with-body \
      -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" \
      "https://api.supabase.com/v1/projects/$PROJET/api-keys?reveal=true")"; then
      echo "::error::L'API Management a refusé la lecture des clés du projet $PROJET : $reponse"
      exit 1
    fi
    # Reconnue à sa VALEUR, pas à son étiquette : le nom d'une clé est
    # choisi par un humain, et peut donc mentir.
    cle_secrete="$(printf '%s' "$reponse" | jq -r '
      ([.[] | select(.api_key | startswith("sb_secret_"))] | first)
      // ([.[] | select(.name == "service_role")] | first)
      | .api_key // empty')"
    unset reponse
    if [ -n "$cle_secrete" ]; then echo "::add-mask::$cle_secrete"; fi
    if [ -z "$cle_secrete" ]; then
      echo '::error::Clé secrète illisible : les illustrations ne sont pas déposées.'
      exit 1
    fi

    deposees=0
    while IFS= read -r fichier; do
      chemin="${fichier#"$racine"/}"
      if ! reponse="$(curl -sS --fail-with-body -X POST \
        -H "apikey: $cle_secrete" \
        -H "Authorization: Bearer $cle_secrete" \
        -H 'Content-Type: image/png' \
        -H 'x-upsert: true' \
        --data-binary "@$fichier" \
        "$HOTE/storage/v1/object/media/$chemin")"; then
        echo "::error::Dépôt refusé pour « $chemin » : $reponse"
        exit 1
      fi
      unset reponse
      echo "  déposé : media/$chemin"
      deposees=$((deposees + 1))
    done < <(find "$racine" -type f -name '*.png' | sort)

    if [ "$deposees" -eq 0 ]; then
      echo '::error::Le dossier existe mais ne contient aucun PNG : une fiche publiée resterait sans fichier.'
      exit 1
    fi
    echo "$deposees illustration(s) de démonstration à jour dans le seau."
```

## Ce qu'elle suppose, et qui est déjà vrai

- le seau `media` existe (migration `20261107150200_media.sql`) et refuse
  lui-même autre chose qu'une image, et au-delà de deux mébioctets ;
- la clé `service_role` reste **sur le serveur** : elle est lue par l'API
  Management dans la seule étape qui en a besoin, masquée, et n'est écrite nulle
  part (ADR 0065) ;
- les chemins déposés (`demo/…`) sont ceux qu'exige la contrainte
  `media_path_format`, et correspondent exactement aux fiches de la migration.

## Une fois collée

Rien d'autre à faire : à la fusion suivante, les trois fichiers partent dans le
seau, les migrations s'appliquent, et l'écran de lecture a enfin quelque chose à
montrer — web, iOS et Android.
