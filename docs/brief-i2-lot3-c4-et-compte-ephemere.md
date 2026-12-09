# Brief I2 — lot 3 : l'anneau C4, le compte éphémère iOS, et la recette

> Reçu d'Ibrahima le 2026-12-08, **recopié mot pour mot**. Rien n'est reformulé :
> c'est le texte qui fait foi si une divergence apparaît plus tard.

```
Checked by Claude. Good progress on visual parity. Before #41 merges:
1. C4 must be fixed, not left: a subject never started shows a full indigo ring (Anglais, "Pas encore commencé" in parite-espace-parent-max-light.png). A parent reads 100%. Not started = empty track only, no filled arc; also check the 0% vs not-started distinction against the web component.
2. Build the ephemeral-account script for iOS Recette runs (same pattern as the fumee job: random password and PIN never displayed, account deleted at the end, even on failure). Ibrahima types nothing anymore.
3. Run the second I2 Recette journey on a SIGNED build ("Sign to Run Locally") with that ephemeral account, including delete_account and its cascade check. Report each step.
4. Put #41 back to draft until 1–3 are done, then mark ready, green CI, merge as overlearn00 (no migration in this PR: the two seeds are already on main).
Report in French, short.
```

## Ce que ce brief tranche, et qui attendait

- **Le chemin A est choisi** (`docs/ios/recette-compte-ephemere.md`) : « Ibrahima types
  nothing anymore ». L'application gagne donc un chemin de connexion automatique,
  **en `#if DEBUG` seulement**, avec ses trois clous : garde `#if DEBUG`, refus si
  l'hôte n'est pas celui de la Recette, barrière de CI si le code sort du `#if DEBUG`.
- **C4 n'est plus une question pour Aïda.** Le défaut n'est pas un manque de
  couleur : un sujet jamais commencé affiche un anneau **plein**. La correction
  est de ne rien remplir du tout, ce qui n'invente aucune couleur.
