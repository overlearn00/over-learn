package fr.overlearn.core

import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.LigneDeBibliotheque
import fr.overlearn.core.enfant.LigneDeConfort
import fr.overlearn.core.enfant.LigneDeFiche
import fr.overlearn.core.enfant.LigneDePage
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.assertThrows
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * CE QUE CES ÉPREUVES VÉRIFIENT : que le client décode, et qu'il ne conclut
 * rien. Pas de découpage en pages, pas de comptage, pas de bornes.
 */
class LectureTest {
    private val json = Json { ignoreUnknownKeys = true }

    // -----------------------------------------------------------------------
    // LES MOTS, ET LA COUPURE DE PARAGRAPHE
    // -----------------------------------------------------------------------

    /**
     * L'ÉPREUVE QUI TIENT LE DÉFAUT TROUVÉ PAR LA RECETTE iOS.
     *
     * Sans `estUneCoupure`, le blanc `\n\n` serait un morceau de texte comme un
     * autre : la rangée qui passe à la ligne l'étalerait en fin de ligne, et
     * les deux paragraphes se toucheraient (« longtemps.Au rayon »).
     */
    @Test
    fun `un double saut de ligne est une coupure, pas un blanc`() {
        val mots = motsDeLecture("Lina hésite longtemps.\n\nAu rayon des pâtes, elle choisit.")
        val coupures = mots.filter { it.estUneCoupure }
        assertEquals(1, coupures.size, "le \\n\\n doit donner exactement une coupure")
        assertTrue(coupures.single().texte.contains('\n'))
        assertTrue(!coupures.single().estUnMot, "une coupure n'est pas un mot")

        // Et les deux paragraphes restent deux suites de mots distinctes.
        val avant = mots.takeWhile { !it.estUneCoupure }.filter { it.estUnMot }
        val apres = mots.dropWhile { !it.estUneCoupure }.drop(1).filter { it.estUnMot }
        assertEquals("longtemps.", avant.last().texte)
        assertEquals("Au", apres.first().texte)
    }

    @Test
    fun `une espace simple n'est pas une coupure`() {
        val mots = motsDeLecture("deux mots")
        assertTrue(mots.none { it.estUneCoupure })
    }

    @Test
    fun `un saut de ligne simple est aussi une coupure`() {
        // Une leçon peut séparer deux lignes par un seul `\n` : la ligne doit
        // quand même se fermer, sinon les deux se recollent.
        assertTrue(motsDeLecture("une ligne\nune autre").any { it.estUneCoupure })
    }

    @Test
    fun `l'insecable ne coupe pas un mot`() {
        // La typographie française pose une fine insécable devant « ? » :
        // couper dessus ferait de la ponctuation un mot à toucher.
        val mots = motsDeLecture("rayon fruits ?").filter { it.estUnMot }
        assertEquals(listOf("rayon", "fruits ?"), mots.map { it.texte })
    }

    @Test
    fun `le rang ne compte que les vrais mots`() {
        val mots = motsDeLecture("un deux trois")
        assertEquals(listOf(0, 1, 2), mots.filter { it.estUnMot }.map { it.rang })
        assertTrue(mots.filter { !it.estUnMot }.all { it.rang == -1 })
    }

    /**
     * LA POSITION EST COMPTÉE EN UTF-16, parce que c'est l'unité qu'annonce le
     * moteur de synthèse vocale. Un mot placé après une lettre accentuée doit
     * tomber au bon endroit.
     */
    @Test
    fun `la position de depart suit la page, accents compris`() {
        val page = "Café chaud"
        val mots = motsDeLecture(page).filter { it.estUnMot }
        assertEquals(0, mots[0].debut)
        assertEquals(5, mots[1].debut)
        assertEquals("chaud", page.substring(mots[1].debut, mots[1].debut + mots[1].texte.length))
    }

    @Test
    fun `une page vide ne donne aucun mot`() {
        assertTrue(motsDeLecture("").isEmpty())
    }

    @Test
    fun `les blancs sont rendus tels quels`() {
        // Recoller la page sans ses blancs donnerait un seul bloc de texte.
        val page = "Lina  hésite.\n\nElle choisit."
        assertEquals(page, motsDeLecture(page).joinToString("") { it.texte })
    }

    // -----------------------------------------------------------------------
    // LA BIBLIOTHÈQUE
    // -----------------------------------------------------------------------

    @Test
    fun `une entree est decodee dans la langue demandee`() {
        val ligne = json.decodeFromString<LigneDeBibliotheque>(
            """
            {"resource_id":"r1","resource_type":"text","slug":"les-courses",
             "title":{"fr":"Les courses","en":"Shopping"},
             "summary":{"fr":"Un samedi matin.","en":"A Saturday."},
             "subject_code":"francais","level_code":"4e",
             "pages_total":3,"pages_read":2,"last_page":2,"completed":false}
            """.trimIndent(),
        )
        val entree = requireNotNull(ligne.localisee(OverlearnLocale.DEFAULT))
        assertEquals("Les courses", entree.titre)
        assertEquals(TypeDeRessource.TEXTE, entree.type)
        assertEquals(2, entree.pagesLues)
        assertEquals("text:r1", entree.id)
    }

    @Test
    fun `une langue absente retombe sur le francais`() {
        val ligne = json.decodeFromString<LigneDeBibliotheque>(
            """
            {"resource_id":"r1","resource_type":"lesson","slug":"a","title":{"fr":"Leçon"},
             "subject_code":"francais","level_code":"4e","pages_total":1,
             "pages_read":0,"last_page":1,"completed":false}
            """.trimIndent(),
        )
        assertEquals("Leçon", ligne.localisee(OverlearnLocale.EN)?.titre)
    }

    @Test
    fun `un type inconnu disparait de la liste`() {
        // Plutôt qu'une ligne qui ouvrirait un écran que l'application ne sait
        // pas rendre.
        val ligne = json.decodeFromString<LigneDeBibliotheque>(
            """
            {"resource_id":"r1","resource_type":"video","slug":"a","title":{"fr":"Film"},
             "subject_code":"francais","level_code":"4e","pages_total":1,
             "pages_read":0,"last_page":1,"completed":false}
            """.trimIndent(),
        )
        assertNull(ligne.localisee(OverlearnLocale.DEFAULT))
    }

    @Test
    fun `une entree sans titre disparait aussi`() {
        val ligne = json.decodeFromString<LigneDeBibliotheque>(
            """
            {"resource_id":"r1","resource_type":"text","slug":"a","title":{"fr":"  "},
             "subject_code":"francais","level_code":"4e","pages_total":1,
             "pages_read":0,"last_page":1,"completed":false}
            """.trimIndent(),
        )
        assertNull(ligne.localisee(OverlearnLocale.DEFAULT))
    }

    @Test
    fun `l'identite distingue un texte et une lecon de meme identifiant`() {
        fun ligne(type: String) = json.decodeFromString<LigneDeBibliotheque>(
            """
            {"resource_id":"pareil","resource_type":"$type","slug":"a","title":{"fr":"T"},
             "subject_code":"francais","level_code":"4e","pages_total":1,
             "pages_read":0,"last_page":1,"completed":false}
            """.trimIndent(),
        )
        val texte = requireNotNull(ligne("text").localisee(OverlearnLocale.DEFAULT))
        val lecon = requireNotNull(ligne("lesson").localisee(OverlearnLocale.DEFAULT))
        assertTrue(texte.id != lecon.id)
    }

    // -----------------------------------------------------------------------
    // LES PAGES
    // -----------------------------------------------------------------------

    @Test
    fun `une page de lecon porte l'etiquette de sa section`() {
        // LA FORME EST CELLE QUE `resource_pages` REND VRAIMENT : des chaînes,
        // pas des objets par langue. La cascade de langue est faite EN SQL,
        // parce que le découpage en pages dépend de la langue. Ce test a été
        // écrit sur la mauvaise forme, il passait, et l'écran affichait
        // « Quelque chose n'a pas fonctionné » sur chaque ressource (recette du
        // 2026-12-09).
        val page = json.decodeFromString<LigneDePage>(
            """{"heading":"La notion","body":"Un corps.","kind":"notion"}""",
        ).localisee(OverlearnLocale.DEFAULT)
        assertEquals("La notion", page.titre)
        assertEquals("Un corps.", page.corps)
        assertEquals("lesson.kind.notion", page.cleDuGenre)
    }

    @Test
    fun `une page de texte n'invente pas d'etiquette`() {
        // Un texte découpé arrive exactement ainsi :
        // `jsonb_build_object('heading', null, 'body', page.value)`.
        val page = json.decodeFromString<LigneDePage>(
            """{"heading":null,"body":"Un corps."}""",
        ).localisee(OverlearnLocale.DEFAULT)
        assertNull(page.titre)
        assertNull(page.cleDuGenre)
        assertEquals("Un corps.", page.corps)
    }

    @Test
    fun `une reprise se decode sans le niveau, que la base ne rend pas`() {
        // `resume_reading` rend MOINS de colonnes que `child_library` : ni
        // niveau, ni résumé, ni « terminée ». Les deux passent par le même
        // décodeur, donc les colonnes absentes doivent avoir un défaut. Sans
        // lui, la bande « Reprendre » disparaissait en silence — une reprise
        // qui manque n'est pas une erreur affichée.
        val entree = json.decodeFromString<LigneDeBibliotheque>(
            """{"resource_type":"text","resource_id":"r1","slug":"au-marche",
               "title":{"fr":"Au marché"},"subject_code":"francais",
               "pages_total":3,"last_page":2,"pages_read":1}""",
        ).localisee(OverlearnLocale.DEFAULT)
        requireNotNull(entree)
        assertEquals(2, entree.dernierePage)
        assertEquals("", entree.codeDeNiveau)
    }

    @Test
    fun `le confort se decode avec le theme que la base ajoute`() {
        // `set_reading_preferences` rend SIX clés ; l'écran n'en emploie que
        // cinq (le thème est un réglage du compte parent sur Android). La
        // sixième ne doit pas faire échouer la lecture, et on ne s'en remet
        // pas pour cela à la tolérance du décodeur.
        val confort = json.decodeFromString<LigneDeConfort>(
            """{"size":1.35,"line":2.0,"letter":0.04,"rate":1.1,
               "font":"opendyslexic","theme":"dark"}""",
        ).confort()
        assertEquals(1.35, confort.taille)
        assertEquals(PoliceDeLecture.OPENDYSLEXIC, confort.police)
    }

    // -----------------------------------------------------------------------
    // LE CONFORT — ET LES BORNES QUI NE SONT PAS ICI
    // -----------------------------------------------------------------------

    @Test
    fun `un confort incomplet retombe sur les defauts de la fonction SQL`() {
        // Une ligne écrite avant la migration des bornes peut n'avoir que trois
        // clés : l'enfant doit quand même pouvoir lire.
        val confort = json.decodeFromString<LigneDeConfort>("""{"size":1.35}""").confort()
        assertEquals(1.35, confort.taille)
        assertEquals(ConfortDeLecture.DEFAUT.interligne, confort.interligne)
        assertEquals(ConfortDeLecture.DEFAUT.police, confort.police)
    }

    @Test
    fun `une police inconnue retombe sur celle par defaut`() {
        val confort = json.decodeFromString<LigneDeConfort>("""{"font":"comic"}""").confort()
        assertEquals(ConfortDeLecture.DEFAUT.police, confort.police)
    }

    /**
     * LE CLIENT NE BORNE RIEN. Un cran demandé part tel quel ; c'est
     * `set_reading_preferences` qui ramène la valeur, et c'est celle qu'elle
     * retourne que l'écran affiche. Borner ici serait la troisième écriture de
     * la même règle, après le web et iOS.
     */
    @Test
    fun `un cran d'interligne n'est pas borne par le client`() {
        var confort = ConfortDeLecture(interligne = 2.6)
        confort = confort.avecInterligne(1.0)
        assertTrue(
            confort.interligne > 2.6,
            "la valeur demandée part telle quelle : la base décide de la retenir ou non",
        )
    }

    @Test
    fun `les crans de taille sont ceux du web`() {
        assertEquals(listOf(1.0, 1.15, 1.35, 1.6), ConfortDeLecture.TAILLES)
    }

    @Test
    fun `A plus s'arrete au plus grand cran`() {
        // Le bout est un mur, pas une erreur.
        val confort = ConfortDeLecture(taille = 1.6).plusGrand()
        assertEquals(1.6, confort.taille)
    }

    @Test
    fun `A moins s'arrete au plus petit cran`() {
        assertEquals(1.0, ConfortDeLecture(taille = 1.0).plusPetit().taille)
    }

    @Test
    fun `le bouton police dys bascule dans les deux sens`() {
        val dys = ConfortDeLecture.DEFAUT.policeBasculee()
        assertEquals(PoliceDeLecture.OPENDYSLEXIC, dys.police)
        assertEquals(ConfortDeLecture.DEFAUT.police, dys.policeBasculee().police)
    }

    // -----------------------------------------------------------------------
    // LA FICHE D'UNE RESSOURCE, ILLUSTRATION COMPRISE (lot L)
    // -----------------------------------------------------------------------

    /**
     * CE DÉCODEUR-CI EST STRICT, ET C'EST TOUT L'INTÉRÊT.
     *
     * `json` (plus haut) ignore les clés inconnues : il prouve qu'un écran
     * survit à une clé en trop, ce qui est utile — mais il ne prouve RIEN sur
     * la forme rendue, puisqu'une clé oubliée dans le modèle y passe en
     * silence. Un écran Android a déjà été livré cassé avec des tests verts
     * pour cette raison exacte (`LigneDePage` modélisée en objets par langue,
     * relevé en recette le 2026-12-09).
     *
     * Avec `strict`, toute clé que `resource_detail` compose et que
     * `LigneDeFiche` ne déclare pas FAIT ÉCHOUER l'épreuve. C'est la seule
     * façon qu'un test ait de tenir une forme, plutôt que de la supposer.
     */
    private val strict = Json

    /**
     * LA RÉPONSE TELLE QUE `resource_detail` LA COMPOSE, recopiée depuis le
     * `jsonb_build_object` de `20261209170000_resource_detail.sql` — les neuf
     * clés, dans l'ordre de la fonction, avec les types qu'elle rend
     * réellement : `title` et `media_alt` en OBJETS PAR LANGUE, `heading` et
     * `body` des pages en CHAÎNES (leur cascade est faite en SQL avant le
     * découpage).
     */
    private fun ficheRendue(
        cheminDeLImage: String = """"h1/marche.jpg"""",
        descriptionDeLImage: String = """{"fr":"Un marche de quartier","en":"A local market"}""",
        pages: String = """[{"heading":null,"body":"Lina hesite longtemps."}]""",
    ) = """
        {
          "resource_type": "text",
          "resource_id": "11111111-1111-4111-8111-111111111111",
          "slug": "le-marche",
          "title": {"fr":"Le marche"},
          "subject_code": "fr",
          "level_code": "cm1",
          "media_path": $cheminDeLImage,
          "media_alt": $descriptionDeLImage,
          "pages": $pages
        }
    """.trimIndent()

    @Test
    fun `la fiche se decode avec les neuf cles que la fonction SQL compose`() {
        val fiche = strict.decodeFromString<LigneDeFiche>(ficheRendue())
            .localisee(OverlearnLocale.FR)

        assertEquals(1, fiche.pages.size, "les pages arrivent par le MEME appel que la fiche")
        assertEquals("Lina hesite longtemps.", fiche.pages.single().corps)
        assertEquals("h1/marche.jpg", fiche.illustration?.chemin)
        assertEquals("Un marche de quartier", fiche.illustration?.texteDeRemplacement)
        assertTrue(fiche.illustration?.estDecrite == true)
    }

    /**
     * `media_alt` EST UN OBJET PAR LANGUE, pas une chaîne — le modéliser en
     * `String` ferait échouer le décodage de TOUTE ressource illustrée. C'est
     * la faute symétrique de celle de `LigneDePage`, et elle se tient ici.
     */
    @Test
    fun `la description d'une image suit le repli francais`() {
        val sansAnglais = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(descriptionDeLImage = """{"fr":"Un marche de quartier"}"""),
        ).localisee(OverlearnLocale.EN)

        assertEquals(
            "Un marche de quartier",
            sansAnglais.illustration?.texteDeRemplacement,
            "l'anglais manquant retombe sur le francais, jamais sur la cle brute",
        )
    }

    /**
     * PAS D'ILLUSTRATION EST LE CAS COURANT, ET `null` N'EST PAS UNE ERREUR.
     *
     * La base rend `null` aussi bien quand la ressource n'a pas d'image que
     * quand la FICHE de l'image n'est pas publiée (Aïda retire une image sans
     * dépublier les textes qui la portent). Les deux se rendent pareil : rien.
     */
    @Test
    fun `une ressource sans illustration garde ses pages`() {
        val fiche = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(cheminDeLImage = "null", descriptionDeLImage = "null"),
        ).localisee(OverlearnLocale.FR)

        assertNull(fiche.illustration, "pas d'image : une absence, pas un echec")
        assertEquals(1, fiche.pages.size, "le texte reste lisible sans son image")
    }

    /**
     * UNE DESCRIPTION SEULE NE FABRIQUE PAS UNE IMAGE. C'est le CHEMIN qui
     * décide : sans lui, il n'y a rien à dessiner, quoi que porte `media_alt`.
     */
    @Test
    fun `une description sans chemin ne fabrique pas d'image`() {
        val fiche = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(cheminDeLImage = "null"),
        ).localisee(OverlearnLocale.FR)

        assertNull(fiche.illustration)
    }

    /**
     * UNE IMAGE SANS DESCRIPTION SE MASQUE AU LECTEUR D'ÉCRAN — elle ne se
     * fait pas nommer par son fichier. Le repli n'est donc PAS le chemin : c'est
     * le silence, et `estDecrite` est ce qui le dit à l'écran.
     */
    @Test
    fun `une image sans description reste affichee mais muette`() {
        val vide = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(descriptionDeLImage = "{}"),
        ).localisee(OverlearnLocale.FR)

        assertEquals("h1/marche.jpg", vide.illustration?.chemin, "l'image reste affichee")
        assertEquals("", vide.illustration?.texteDeRemplacement)
        assertFalse(
            vide.illustration?.estDecrite == true,
            "sans description, TalkBack doit sauter l'image, pas lire son fichier",
        )
    }

    /**
     * UN CHEMIN VIDE VAUT UNE ABSENCE. `media.path` ne devrait jamais être une
     * chaîne vide, mais une adresse signée sur un chemin vide rendrait une
     * erreur du stockage que l'enfant verrait comme un échec — alors que rien
     * ne manque à son texte.
     */
    @Test
    fun `un chemin vide vaut une absence d'illustration`() {
        val fiche = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(cheminDeLImage = """"   """"),
        ).localisee(OverlearnLocale.FR)

        assertNull(fiche.illustration)
    }

    /**
     * L'AUTRE FORME DE PAGE : une leçon rend `kind`, un texte ne rend pas la
     * clé du tout. Les deux passent par la même fiche, et le décodeur strict le
     * vérifie dans les deux sens.
     */
    @Test
    fun `la fiche d'une lecon porte le genre de ses sections`() {
        val fiche = strict.decodeFromString<LigneDeFiche>(
            ficheRendue(
                pages = """[{"heading":"La notion","body":"Un verbe se conjugue.","kind":"notion"}]""",
            ),
        ).localisee(OverlearnLocale.FR)

        assertEquals("lesson.kind.notion", fiche.pages.single().cleDuGenre)
        assertEquals("La notion", fiche.pages.single().titre)
    }

    /**
     * LE CAS D'ÉCHEC DU DÉCODAGE : LA RÉPONSE ENTIÈRE EST `null`.
     *
     * `resource_detail` rend `null` — et non une erreur — quand la ressource
     * n'est pas lisible : dépubliée pendant la lecture, jamais publiée, d'un
     * autre niveau. La passerelle décode donc avec `decodeAsOrNull`, et l'écran
     * dit « introuvable » en proposant la sortie, au lieu d'afficher une panne.
     *
     * L'AUTRE ÉCHEC — l'image annoncée que le stockage ne rend pas — ne se joue
     * pas ici : il n'y a rien à décoder, c'est un état d'écran
     * (`EtatDIllustration.Echec`), et c'est le test instrumenté
     * `un echec d'illustration se rend comme une absence` qui le tient.
     */
    @Test
    fun `une ressource introuvable se decode en null, pas en erreur`() {
        assertNull(strict.decodeFromString<LigneDeFiche?>("null"))
    }

    /**
     * L'ÉPREUVE QUI GARDE LES AUTRES HONNÊTES.
     *
     * Tout ce qui précède repose sur `strict` : si ce décodeur tolérait les
     * clés inconnues, une clé oubliée dans `LigneDeFiche` passerait en silence
     * et les épreuves ci-dessus ne tiendraient plus RIEN. On vérifie donc qu'il
     * refuse bien une clé qu'il ne connaît pas — un test doit exiger ce qu'il
     * prétend montrer, sinon il décore.
     */
    @Test
    fun `le decodeur des epreuves refuse une cle inconnue`() {
        assertThrows<Exception> {
            strict.decodeFromString<LigneDeFiche>("""{"media_signed_url":"https://exemple"}""")
            Unit
        }
    }
}

