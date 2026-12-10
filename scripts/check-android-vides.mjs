#!/usr/bin/env node
/**
 * BARRIÈRE « UN VIDE SE NOMME, ET IL N'EST PAS UNE ERREUR » — côté Android.
 *
 * Un écran sans contenu ne doit jamais être une page blanche : il dit pourquoi
 * il est vide et ce qui va se passer. Le lot A11 a posé ces phrases ; cette
 * barrière garde les quatre propriétés qu'un lot suivant casserait sans le
 * voir, et qu'aucune épreuve JVM ne peut tenir parce qu'elles portent sur les
 * COMPOSITIONS et non sur du Kotlin pur.
 *
 * 1. **L'INVENTAIRE NE MENT PAS.** `VideNomme` (dans `:core`) déclare, pour
 *    chaque vide, le fichier qui le porte. La barrière vérifie que ce fichier
 *    mentionne bien `VideNomme.<NOM>`. Supprimer un vide, le déplacer, ou le
 *    déclarer sans le poser fait échouer la CI — sans cela, l'inventaire
 *    deviendrait une liste de souhaits, ce que les commentaires du dépôt
 *    étaient déjà avant lui.
 *
 * 2. **UNE PHRASE, UN SEUL ENDROIT.** Les clés de vide n'ont le droit
 *    d'apparaître QUE dans `VidesNommes.kt`. Un `texte("courses.empty")`
 *    recopié dans un écran passerait tous les contrôles du dépôt et vivrait
 *    sa vie : deux clés pour la même phrase finissent par diverger, et c'est
 *    l'avertissement du brief A11. Ici, la seconde copie est refusée.
 *
 * 3. **UN VIDE N'EST PAS UNE ERREUR.** `Encart` porte `feedbackErrorFg`, la
 *    couleur de l'échec. `EtatVide` ne doit donc ni l'appeler, ni toucher aux
 *    couleurs de retour : un vide habillé en erreur transforme une attente en
 *    panne. C'est la moitié de la distinction que `VidesNommesTest` ne peut
 *    pas tenir — elle lit des clés, pas des couleurs.
 *
 * 4. **UN CHARGEMENT N'EST PAS UN VIDE.** `etatDuContenu(lu = …)` ne doit
 *    jamais recevoir `true` en dur : « lu » est une réponse arrivée, pas une
 *    hypothèse. C'est exactement le défaut que le lot a corrigé sur la galerie
 *    de badges, et la façon la plus simple de le remettre.
 *
 * CE QU'ELLE NE VOIT PAS, ET IL FAUT LE DIRE : le RENDU. Qu'une phrase soit
 * lisible, assez contrastée en clair comme en sombre, et qu'elle ne ressemble
 * pas à l'écran d'erreur à l'œil, cela demande un appareil et un regard. La
 * liste de ce qu'il faut regarder, écran par écran, est dans la PR du lot.
 *
 * Usage : node scripts/check-android-vides.mjs
 */
import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { join, relative } from 'node:path';

const RACINE = process.cwd();
const INVENTAIRE = 'apps/android/core/src/main/kotlin/fr/overlearn/core/vides/VidesNommes.kt';
const SOURCES_APP = 'apps/android/app/src/main/kotlin';
const COMPOSANT = 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/composants/EtatVide.kt';

const fautes = [];

function fichiersKotlin(dossier) {
  return readdirSync(dossier).flatMap((entree) => {
    const chemin = join(dossier, entree);
    if (statSync(chemin).isDirectory()) return fichiersKotlin(chemin);
    return chemin.endsWith('.kt') ? [chemin] : [];
  });
}

function ligneDe(source, index) {
  return source.slice(0, index).split('\n').length;
}

/**
 * LE CODE SANS SES COMMENTAIRES, LES NUMÉROS DE LIGNE INTACTS.
 *
 * Cette barrière refuse des mots : `Encart(`, `feedbackErrorFg`, une clé de
 * vide. Or ces mots sont EXPLIQUÉS dans les commentaires du dépôt — le
 * commentaire d'`EtatVide` dit justement qu'il n'emploie pas `feedbackErrorFg`,
 * et il se faisait refuser pour l'avoir écrit. Une barrière qui interdit de
 * nommer ce qu'elle interdit pousse à écrire du code sans explication.
 *
 * Les commentaires sont donc blanchis, caractère par caractère sauf les sauts
 * de ligne, pour que les numéros signalés restent ceux du fichier.
 */
function sansCommentaires(source) {
  let resultat = '';
  let i = 0;
  while (i < source.length) {
    const deux = source.slice(i, i + 2);
    if (deux === '//') {
      while (i < source.length && source[i] !== '\n') {
        resultat += ' ';
        i += 1;
      }
    } else if (deux === '/*') {
      while (i < source.length && source.slice(i, i + 2) !== '*/') {
        resultat += source[i] === '\n' ? '\n' : ' ';
        i += 1;
      }
      resultat += '  ';
      i += 2;
    } else {
      resultat += source[i];
      i += 1;
    }
  }
  return resultat;
}

// ---------------------------------------------------------------------------
// L'INVENTAIRE, LU DANS LE KOTLIN PLUTÔT QUE RECOPIÉ ICI.
//
// Une liste écrite dans ce script serait une TROISIÈME copie, à côté de
// l'énumération et des écrans : elle se tairait le jour où quelqu'un ajoute un
// vide sans la mettre à jour. Elle est donc lue à la source.
// ---------------------------------------------------------------------------
const cheminInventaire = join(RACINE, INVENTAIRE);
if (!existsSync(cheminInventaire)) {
  console.error(`Vides nommés : ${INVENTAIRE} est introuvable — barrière à relire.`);
  process.exit(1);
}
const inventaire = readFileSync(cheminInventaire, 'utf8');

/**
 * Une entrée s'écrit `NOM(\n cleDuTitre = …, cleDuTexte = "…", … fichier = "…",\n ),`.
 * On lit le nom, les deux clés et le fichier. Le `titre` peut valoir `null`.
 */
const entrees = [];
const motif =
  /^ {4}([A-Z][A-Z_0-9]*)\(\s*\n\s*cleDuTitre = (null|"[^"]+"),\s*\n\s*cleDuTexte = "([^"]+)",\s*\n\s*famille = [^\n]+\n\s*fichier = "([^"]+)",/gm;
let trouve;
while ((trouve = motif.exec(inventaire)) !== null) {
  entrees.push({
    nom: trouve[1],
    cleDuTitre: trouve[2] === 'null' ? null : trouve[2].slice(1, -1),
    cleDuTexte: trouve[3],
    fichier: trouve[4],
  });
}

if (entrees.length === 0) {
  fautes.push(
    `${INVENTAIRE} : aucune entrée lue. Soit l'énumération est vide, soit sa forme` +
      " a changé et c'est le motif de ce script qu'il faut reprendre — ne pas le" +
      ' laisser muet, une barrière qui ne lit rien ne refuse rien.',
  );
}

// 1. CHAQUE VIDE DÉCLARÉ EST BIEN POSÉ DANS SON FICHIER.
for (const entree of entrees) {
  const chemin = join(RACINE, entree.fichier);
  if (!existsSync(chemin)) {
    fautes.push(`${INVENTAIRE} — ${entree.nom} déclare « ${entree.fichier} », qui n'existe pas.`);
    continue;
  }
  const source = sansCommentaires(readFileSync(chemin, 'utf8'));
  if (!source.includes(`VideNomme.${entree.nom}`)) {
    fautes.push(
      `${entree.fichier} — ne mentionne pas \`VideNomme.${entree.nom}\`, pourtant déclaré` +
        ` comme y vivant.\n      Un vide retiré de l'écran mais gardé dans l'inventaire` +
        ` laisse croire qu'il est dit. S'il a déménagé, corrigez \`fichier\` dans` +
        ` ${INVENTAIRE} ; s'il n'existe plus, retirez l'entrée.`,
    );
  }
}

// 2. AUCUNE CLÉ DE VIDE AILLEURS QUE DANS L'INVENTAIRE.
const clesDeVide = new Set();
for (const entree of entrees) {
  clesDeVide.add(entree.cleDuTexte);
  if (entree.cleDuTitre) clesDeVide.add(entree.cleDuTitre);
}
for (const chemin of fichiersKotlin(join(RACINE, SOURCES_APP))) {
  const source = sansCommentaires(readFileSync(chemin, 'utf8'));
  for (const cle of clesDeVide) {
    const index = source.indexOf(`"${cle}"`);
    if (index !== -1) {
      fautes.push(
        `${relative(RACINE, chemin)}:${ligneDe(source, index)} — la clé « ${cle} » est` +
          ` écrite ici alors qu'elle appartient à l'inventaire des vides.\n      Deux` +
          ` endroits pour la même phrase finissent par diverger : passez par` +
          ` \`EtatVide(vide = VideNomme.…)\`.`,
      );
    }
  }
}

// 3. LE VIDE N'EMPRUNTE AUCUNE COULEUR DE RETOUR.
const cheminComposant = join(RACINE, COMPOSANT);
if (!existsSync(cheminComposant)) {
  fautes.push(`${COMPOSANT} est introuvable : il n'y a plus de composant de vide.`);
} else {
  const composant = sansCommentaires(readFileSync(cheminComposant, 'utf8'));
  for (const interdit of ['Encart(', 'feedbackErrorFg', 'feedbackSuccessFg']) {
    const index = composant.indexOf(interdit);
    if (index !== -1) {
      fautes.push(
        `${COMPOSANT}:${ligneDe(composant, index)} — \`${interdit}\` dans le composant` +
          ` de vide.\n      Un vide habillé en erreur transforme une attente en panne :` +
          ` rien n'a échoué, il n'y a rien encore. Le vide emploie \`textSecondary\`.`,
      );
    }
  }
}

// 4. « LU » EST UNE RÉPONSE REÇUE, JAMAIS UNE HYPOTHÈSE.
for (const chemin of fichiersKotlin(join(RACINE, SOURCES_APP))) {
  const source = sansCommentaires(readFileSync(chemin, 'utf8'));
  const enDur = /etatDuContenu\(\s*lu = true/.exec(source);
  if (enDur) {
    fautes.push(
      `${relative(RACINE, chemin)}:${ligneDe(source, enDur.index)} — \`lu = true\` en dur.` +
        `\n      « Lu » veut dire que la lecture a répondu. En le supposant, l'écran` +
        ` annonce le vide pendant le chargement — le défaut que le lot A11 a corrigé` +
        ` sur la galerie de badges.`,
    );
  }
}

if (fautes.length > 0) {
  console.error(`Vides nommés — ${fautes.length} faute(s) :\n`);
  for (const faute of fautes) console.error(`  ${faute}`);
  console.error(
    '\nUn vide qui ne se nomme pas laisse croire à un chargement sans fin, et un vide\n' +
      'habillé en erreur laisse croire à une panne. Les deux cas existent, et ils se\n' +
      "distinguent à l'écran : voir `docs/brief-a11-android.md`.\n",
  );
  process.exit(1);
}

console.log(`Vides nommés : ${entrees.length} vides déclarés, tous posés et tous distincts.`);
