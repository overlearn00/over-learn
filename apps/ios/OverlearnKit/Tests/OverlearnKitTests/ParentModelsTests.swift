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
