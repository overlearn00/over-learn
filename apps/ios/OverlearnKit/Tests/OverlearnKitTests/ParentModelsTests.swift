import Foundation
import PostgREST
import Testing

@testable import OverlearnKit

/**
 LES MODÈLES SE TESTENT CONTRE LA FORME RÉELLE DES RÉPONSES.

 Pas une forme inventée pour la commodité du test : les corps JSON de ce fichier
 sont recopiés des `jsonb_build_object` des migrations
 (`20261111140500_account_state_timezone.sql`,
 `20261129100000_child_reads_and_guarded_deletions.sql`,
 `20261106150400_parent_pin_reset.sql`, `20261111140300_one_child_limit.sql`).
 Un modèle qui décoderait une forme imaginaire passerait ces tests et
 échouerait chez un parent.

 Et c'est le DÉCODEUR DE `supabase-swift` qui est employé, celui que la
 passerelle utilise vraiment — notamment pour les dates, qui arrivent en
 ISO 8601 avec fuseau et parfois fractions de seconde.
 */
@Suite("Modèles de l'espace parent")
struct ParentModelsTests {
    private var decoder: JSONDecoder { PostgrestClient.Configuration.jsonDecoder }

    @Test("last_placement() rend null pour un enfant sans test, et ce n'est pas une panne")
    func lastPlacement() throws {
        // Le type exact de l'appel (`PostgrestResponse<PlacementRow?>`). S'il ne lisait
        // pas `null`, toute la page de progression tomberait avec lui.
        #expect(try decoder.decode(PlacementRow?.self, from: Data("null".utf8)) == nil)

        let json = #"{"result": {}, "ended_at": "2027-01-15T08:00:00+00:00"}"#
        let row = try decoder.decode(PlacementRow?.self, from: Data(json.utf8))
        #expect(row?.endedAt == Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test("account_state() se décode tel que la base le rend")
    func accountState() throws {
        let json = """
            {
              "aal": "aal1",
              "locale": "fr",
              "max_children": 2,
              "needs_pin": false,
              "staff_role": null,
              "timezone": "Europe/Paris",
              "can_add_child": true,
              "display_name": "Camille",
              "needs_consent": false,
              "terms_version": "cgu-2026-01",
              "children_count": 1,
              "has_mfa_factor": false,
              "privacy_version": "confidentialite-2026-01",
              "is_test_account": false,
              "staff_needs_mfa": false
            }
            """
        let state = try decoder.decode(AccountState.self, from: Data(json.utf8))
        #expect(state.displayName == "Camille")
        #expect(state.childrenCount == 1)
        #expect(state.maxChildren == 2)
        #expect(state.canAddChild)
        #expect(state.accountLocale == .fr)
        // Les clés inconnues du modèle (aal, has_mfa_factor) sont ignorées : un
        // champ ajouté en base ne doit pas casser l'application installée.
    }

    @Test("un compte d'équipe sans second facteur se voit dans l'état")
    func staffNeedsMfa() throws {
        let json = """
            {"locale":"en","max_children":2,"needs_pin":false,"staff_role":"admin",
             "can_add_child":true,"display_name":null,"needs_consent":false,
             "terms_version":"cgu-2026-01","children_count":0,
             "privacy_version":"c-1","is_test_account":false,"staff_needs_mfa":true}
            """
        let state = try decoder.decode(AccountState.self, from: Data(json.utf8))
        #expect(state.staffNeedsMfa)
        #expect(state.accountLocale == .en)
    }

    @Test("children_for_device() rend le niveau en JSONB par langue")
    func childrenForDevice() throws {
        let json = """
            [{"id":"c-1","level_code":"cm1","first_name":"Lina",
              "level_label":{"en":"Year 5","fr":"CM1"},
              "reading_preferences":{"theme":"dark"}}]
            """
        let children = try decoder.decode([ChildProfile].self, from: Data(json.utf8))
        #expect(children.count == 1)
        #expect(children[0].firstName == "Lina")
        // L'étiquette est rendue TELLE QUELLE par la base, et c'est le client
        // qui choisit sa traduction : la langue d'affichage n'est pas celle du
        // compte.
        #expect(children[0].levelName(.fr) == "CM1")
        #expect(children[0].levelName(.en) == "Year 5")
    }

    @Test("une langue absente retombe sur le français, jamais sur le code brut")
    func levelFallsBackToFrench() {
        let child = ChildProfile(
            id: "c-1", firstName: "Noé", levelCode: "6e", levelLabel: ["fr": "Sixième"])
        #expect(child.levelName(.en) == "Sixième")
    }

    @Test("sans étiquette du tout, le code sert de dernier recours")
    func levelFallsBackToCode() {
        let child = ChildProfile(id: "c-1", firstName: "Noé", levelCode: "6e", levelLabel: nil)
        #expect(child.levelName(.fr) == "6e")
        // Le code brut est laid, mais il nomme quelque chose. Une chaîne vide
        // laisserait une ligne sans niveau, et personne ne saurait pourquoi.
    }

    @Test("child_for_device() rend null pour un profil d'une autre famille")
    func foreignChildIsNull() throws {
        let child = try decoder.decode(ChildProfile?.self, from: Data("null".utf8))
        #expect(child == nil)
        // C'est la barrière de l'ADR 0055 : le filtre parent_id est dans la
        // fonction, et l'application n'a pas à le recopier.
    }

    // ------------------------------------------------------------------ l'avatar
    //
    // LES CORPS QUI SUIVENT SONT RECOPIÉS DE
    // `20261209190000_children_for_device_avatar.sql`, et non de la phrase du
    // brief qui les décrit. La distinction a coûté un lot sur ce dépôt : des
    // tests qui encodaient la forme SUPPOSÉE passaient au vert, et seule la
    // recette a vu que SQL rendait autre chose. Ce que la migration écrit, donc,
    // littéralement :
    //
    //   'avatar',        nullif(c.avatar, '{}'::jsonb)        -- {catégorie: clé de pièce}
    //   'avatar_shapes', jsonb_object_agg(ai.key, ai.shape_key) -- {clé de pièce: clé de forme}
    //
    // Deux dictionnaires de chaînes, aux clés DIFFÉRENTES : les catégories d'un
    // côté (`skin`, `hair`…), les clés de pièces de l'autre (`teint-4`…). Un
    // modèle qui les confondrait décoderait sans broncher et dessinerait un
    // avatar vide.

    @Test("children_for_device() rend le couple avatar / avatar_shapes")
    func avatarCouple() throws {
        let json = """
            [{"id":"c-1","avatar":{"skin":"teint-4","hair":"cheveux-longs-brun",
                                   "outfit":"tenue-boheme"},
              "level_code":"cm1","first_name":"Lina",
              "level_label":{"fr":"CM1"},
              "avatar_shapes":{"teint-4":"skin-4","cheveux-longs-brun":"hair-long-t2",
                               "tenue-boheme":"outfit-boheme"},
              "reading_preferences":{}}]
            """
        let children = try decoder.decode([ChildProfile].self, from: Data(json.utf8))
        let lina = try #require(children.first)

        // LE CHOIX est indexé par CATÉGORIE.
        #expect(lina.avatar?.skin == "teint-4")
        #expect(lina.avatar?.hair == "cheveux-longs-brun")
        #expect(lina.avatar?.outfit == "tenue-boheme")
        // Les deux catégories qu'elle ne porte pas sont absentes du JSON, donc
        // `nil` — et non une chaîne vide, qui se chercherait dans la table.
        #expect(lina.avatar?.accessory == nil)
        #expect(lina.avatar?.background == nil)

        // LA TABLE DES FORMES est indexée par CLÉ DE PIÈCE, et c'est ce que le
        // dessinateur enchaîne : catégorie -> clé de pièce -> clé de forme.
        #expect(lina.avatarShapes?["teint-4"] == "skin-4")
        #expect(lina.avatarShapes?.count == 3)

        // LE CHAÎNAGE COMPLET, celui qu'`AvatarPortrait.forme(_:)` fait : la
        // clé de forme obtenue doit se lire par le vocabulaire du paquet. C'est
        // le seul endroit où les trois couches se touchent, et c'est là que le
        // lot cassé s'était cassé.
        let formeDeLaCoiffure = lina.avatarShapes?[lina.avatar?.hair ?? ""]
        #expect(AvatarShape.hair(formeDeLaCoiffure) == AvatarHair(form: .long, shade: 2))
        let formeDuTeint = lina.avatarShapes?[lina.avatar?.skin ?? ""]
        #expect(AvatarShape.skinShade(formeDuTeint) == 4)
    }

    @Test("un enfant sans avatar rend null sur les deux champs")
    func avatarAbsent() throws {
        // `nullif(c.avatar, '{}')` : la colonne est `not null` et vaut `{}` au
        // départ, donc la base rend `null` — jamais `{}`. C'est l'état du
        // premier lancement de tout le monde, et ce n'est pas une erreur.
        let json = """
            [{"id":"c-2","avatar":null,"level_code":"6e","first_name":"Noé",
              "level_label":{"fr":"Sixième"},"avatar_shapes":null,
              "reading_preferences":{}}]
            """
        let children = try decoder.decode([ChildProfile].self, from: Data(json.utf8))
        let noe = try #require(children.first)
        #expect(noe.avatar == nil)
        #expect(noe.avatarShapes == nil)
        // Le reste de la carte doit rester entier : un avatar absent n'enlève
        // pas le prénom ni le niveau.
        #expect(noe.firstName == "Noé")
        #expect(noe.levelName(.fr) == "Sixième")
    }

    @Test("un avatar dont aucune pièce n'est plus publiée garde son choix")
    func avatarSansFormePubliee() throws {
        // LE CAS QU'AÏDA PEUT CRÉER À TOUT MOMENT, et que
        // `20261108090400_avatar_charte_v2.sql` a créé pour de vrai : une pièce
        // repassée en brouillon après qu'un enfant l'a choisie. L'agrégat
        // `jsonb_object_agg` ne trouve rien et rend `null` ; `avatar`, lui,
        // garde la clé — l'effacer serait décider à la place de l'enfant.
        let json = """
            {"id":"c-3","avatar":{"skin":"teint-retire"},"level_code":"ce2",
             "first_name":"Jade","level_label":{"fr":"CE2"},"avatar_shapes":null,
             "reading_preferences":{}}
            """
        let jade = try #require(
            try decoder.decode(ChildProfile?.self, from: Data(json.utf8)))
        #expect(jade.avatar?.skin == "teint-retire")
        #expect(jade.avatarShapes == nil)
        // La carte dessine donc un PORTRAIT, pas un rond : l'enfant a bien
        // composé quelque chose. Le portrait retombe sur ses défauts, parce que
        // la pièce retirée ne se résout plus.
        #expect(jade.avatarShapes?["teint-retire"] == nil)
        #expect(AvatarShape.skinShade(jade.avatarShapes?["teint-retire"]) == nil)
    }

    @Test("une table des formes vide se lit comme une table absente")
    func avatarAvecTableVide() throws {
        // La base ne rend pas `{}` aujourd'hui — l'agrégat rend `null`. Mais
        // `{}` reste décodable, et un client qui planterait dessus dépendrait
        // d'un détail d'implémentation de `jsonb_object_agg`.
        let json = """
            {"id":"c-4","avatar":{"hair":"cheveux-tresses"},"level_code":"cp",
             "first_name":"Sam","level_label":{"fr":"CP"},"avatar_shapes":{},
             "reading_preferences":{}}
            """
        let sam = try #require(
            try decoder.decode(ChildProfile?.self, from: Data(json.utf8)))
        #expect(sam.avatarShapes == [:])
        #expect(sam.avatarShapes?.isEmpty == true)
        #expect(sam.avatar?.hair == "cheveux-tresses")
        #expect(sam.avatarShapes?["cheveux-tresses"] == nil)
    }

    @Test("une pièce inconnue laisse un trou, elle ne casse pas la carte")
    func pieceInconnueNeCassePas() throws {
        // DEUX INCONNUES DIFFÉRENTES, et les deux doivent se taire :
        //   1. une clé de pièce que la table ne porte pas (pièce dépubliée) ;
        //   2. une clé de forme que l'application ne sait pas dessiner (Aïda a
        //      publié une pièce dont la géométrie n'existe pas encore en natif
        //      — ce qui est possible, `shape_key` étant une donnée de la base).
        let json = """
            {"id":"c-5","avatar":{"skin":"teint-4","hair":"coiffure-inedite",
                                  "accessory":"acc-inventee"},
             "level_code":"5e","first_name":"Awa","level_label":{"fr":"Cinquième"},
             "avatar_shapes":{"teint-4":"skin-4","acc-inventee":"acc-sombrero"},
             "reading_preferences":{}}
            """
        let awa = try #require(
            try decoder.decode(ChildProfile?.self, from: Data(json.utf8)))

        // 1. La coiffure n'est pas dans la table : rien à dessiner.
        #expect(awa.avatarShapes?["coiffure-inedite"] == nil)
        #expect(AvatarShape.hair(awa.avatarShapes?["coiffure-inedite"]) == nil)

        // 2. L'accessoire EST dans la table, mais sa forme est hors vocabulaire :
        //    rien à dessiner non plus, et surtout pas une erreur.
        #expect(awa.avatarShapes?["acc-inventee"] == "acc-sombrero")
        #expect(AvatarShape.accessory("acc-sombrero") == nil)

        // 3. Ce qui est connu se dessine quand même. C'est tout l'intérêt :
        //    une pièce mal saisie coûte une pièce, pas l'écran.
        #expect(AvatarShape.skinShade(awa.avatarShapes?["teint-4"]) == 4)
    }

    @Test("une base d'avant le lot J se décode sans les deux champs")
    func avatarChampsAbsents() throws {
        // CE CAS ARRIVE POUR DE VRAI, et dans ce sens-là : l'application part
        // sur l'App Store avant que la migration ne soit appliquée en
        // production, ou un appareil garde en cache une réponse d'avant. Les
        // deux clés manquent alors complètement — ce n'est pas `null`, c'est
        // l'absence. Un modèle qui lèverait ici viderait l'espace parent.
        let json = """
            [{"id":"c-1","level_code":"cm1","first_name":"Lina",
              "level_label":{"fr":"CM1"},"reading_preferences":{}}]
            """
        let children = try decoder.decode([ChildProfile].self, from: Data(json.utf8))
        #expect(children.count == 1)
        #expect(children[0].avatar == nil)
        #expect(children[0].avatarShapes == nil)
    }

    @Test("parent_pin_state() décode le verrou et l'âge de la connexion")
    func pinState() throws {
        let json = """
            {"has_pin":true,"failed_count":3,
             "locked_until":"2026-12-03T18:30:00+00:00","login_age_seconds":42}
            """
        let state = try decoder.decode(PinState.self, from: Data(json.utf8))
        #expect(state.hasPin)
        #expect(state.failedCount == 3)
        #expect(state.lockedUntil != nil)
        #expect(state.loginIsFresh)
    }

    @Test("une connexion ancienne n'est pas fraîche, et une connexion inconnue non plus")
    func freshness() {
        #expect(PinState(loginAgeSeconds: 299).loginIsFresh)
        #expect(!PinState(loginAgeSeconds: 301).loginIsFresh)
        // `null` veut dire « la base ne sait pas » : dans le doute, on refuse.
        // C'est la règle de l'ADR 0011, et elle ferme la porte au lieu de
        // l'ouvrir.
        #expect(!PinState(loginAgeSeconds: nil).loginIsFresh)
    }

    @Test("access_state() décode le statut et les dates, sans aucun prix")
    func accessState() throws {
        let json = """
            {"status":"trialing","has_access":true,"cancel_at":null,
             "child_count":0,"max_children":2,"trial_ends_at":"2026-12-10T08:00:00+00:00",
             "current_period_end":null,"expiry_behavior":"read_only",
             "price_lookup_key":null}
            """
        let access = try decoder.decode(AccessState.self, from: Data(json.utf8))
        #expect(access.hasAccess)
        #expect(access.statusKey == "billing.status.trialing")
        #expect(access.trialEndsAt != nil)
        #expect(access.maxChildren == 2)
        // `price_lookup_key` existe dans la réponse et N'EST PAS décodé : ce qui
        // n'est pas lu ne peut pas être affiché par distraction, et l'achat est
        // la phase I8.
    }

    @Test("un statut sans ligne d'abonnement s'appelle « none »")
    func noSubscription() throws {
        let json = """
            {"status":"none","has_access":true,"max_children":2}
            """
        let access = try decoder.decode(AccessState.self, from: Data(json.utf8))
        #expect(access.statusKey == "billing.status.none")
    }
}

@Suite("Statut du code parental")
struct PinOutcomeTests {
    @Test("les trois statuts de verify_parent_pin")
    func verifyStatuses() {
        #expect(PinOutcome(status: "ok") == .ok)
        #expect(PinOutcome(status: "wrong") == .wrong)
        #expect(PinOutcome(status: "locked") == .locked)
    }

    @Test("les orthographes des autres fonctions tombent sur le même refus")
    func otherSpellings() {
        // `set_parent_pin` rend `wrong_current_pin`, `delete_child` et
        // `delete_account` rendent `wrong_pin`. Trois mots pour une seule
        // situation : le code est faux.
        #expect(PinOutcome(status: "wrong_current_pin") == .wrong)
        #expect(PinOutcome(status: "wrong_pin") == .wrong)
    }

    @Test("UN STATUT INCONNU EST UN REFUS, jamais un succès")
    func unknownStatusIsRefusal() {
        #expect(PinOutcome(status: "quelque_chose_de_neuf") == .wrong)
        #expect(PinOutcome(status: nil) == .wrong)
        #expect(PinOutcome(status: "") == .wrong)
        // C'est LA faute à ne pas commettre. Si la base gagnait un statut
        // demain et que l'application le prenait pour « ok », elle ouvrirait
        // l'espace parent sur un mauvais code.
    }

    @Test("le verrou réemploie la phrase d'OL001, et le code faux celle de la porte")
    func messageKeys() {
        #expect(PinOutcome.ok.errorKey == nil)
        #expect(PinOutcome.wrong.errorKey == "pin.gate.wrong")
        // Même phrase que le refus levé quand le verrou était DÉJÀ actif : c'est
        // la même situation, vue une tentative plus tôt.
        #expect(PinOutcome.locked.errorKey == "error.OL001")
    }
}
