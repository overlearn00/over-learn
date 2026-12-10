#!/usr/bin/env node
/**
 * UN CLASSEUR D'ÉPREUVE, pour vérifier le format sans base et sans navigateur.
 *
 *   node scripts/preuve-xlsx.mjs [chemin.xlsx]
 *
 * Le fichier écrit porte exactement les cas qui cassaient en CSV :
 *
 *   - un texte accentué, qui devenait « Ã©lÃ¨ve » faute de marque d'ordre des
 *     octets ;
 *   - un identifiant long tout en chiffres, qu'Excel convertissait en
 *     « 1,23457E+15 » — et la fin du code était perdue, pas seulement cachée ;
 *   - un code à zéro de tête (`00123`), qui devenait `123` ;
 *   - une valeur qui commence par `-`, qu'Excel lisait comme une soustraction
 *     (en CSV, `lib/csv.ts` doit lui coller une apostrophe pour l'en empêcher ;
 *     ici, rien à coller) ;
 *   - un nombre, qui doit rester un nombre ;
 *   - une date, qui doit rester une date.
 *
 * Il se relit avec `scripts/lire-xlsx.py`, qui n'emprunte RIEN à ce dépôt :
 * `zipfile` et `ElementTree` de la bibliothèque standard de Python. Un classeur
 * que notre seul code sait relire ne prouverait rien.
 *
 * Par défaut le fichier est écrit dans le dossier temporaire du système : un
 * fichier d'épreuve n'a pas à traîner dans le dépôt.
 */
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { buildXlsx, dateCell, numberCell, textCell } from '../apps/web/lib/xlsx.ts';

const out = process.argv[2] ?? join(mkdtempSync(join(tmpdir(), 'preuve-xlsx-')), 'preuve.xlsx');

const bytes = buildXlsx({
  name: 'Exercices',
  rows: [
    [
      textCell('Code'),
      textCell('Consigne (français)'),
      textCell('Bonne réponse (numéro)'),
      textCell('Mise en ligne'),
      textCell('Remise'),
    ],
    [
      textCell('001234567890123456'),
      textCell("L'élève relève deux indices du printemps : « lavande » et abeilles."),
      numberCell(3),
      dateCell(new Date('2026-12-10T00:00:00Z')),
      textCell('-5'),
    ],
    [
      textCell('00123'),
      textCell('Où habite Sarah ? Près du marché, à côté de la boulangerie.'),
      numberCell(1),
      dateCell(new Date('2027-01-04T00:00:00Z')),
      textCell('=1+1'),
    ],
  ],
});

writeFileSync(out, bytes);
console.log(out);
