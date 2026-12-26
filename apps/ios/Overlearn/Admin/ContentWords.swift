import OverlearnKit

/// Où l'on va depuis une liste de contenus.
enum ContentRoute: Hashable {
    case create(ContentEntity)
    case edit(ContentEntity, id: String)
    case history(ContentEntity, id: String)
}

/// Où l'on va dans l'administration.
enum AdminRoute: Hashable {
    case content(ContentRoute)
    /// `nil` : une ligne à créer.
    case reference(ReferenceList, id: String?)
    case interfaceText(String, EditLanguage)
    case media(id: String)
    /// `nil` : une formule, ou une version, à créer.
    case plan(id: String?)
    case legal(id: String?)
    case testFamily
    case testChild(id: String)
}

/// Ce qui change d'un contenu à l'autre dans des écrans par ailleurs identiques.
struct ContentWords {
    let entry: AdminEntry
    let titleKey: String
    let newKey: String
    let emptyKey: String
    let createKey: String
    let editKey: String
    let exportKey: String

    init(_ entity: ContentEntity) {
        switch entity {
        case .text:
            entry = .texts
            titleKey = "admin.texts.title"
            newKey = "admin.texts.new"
            emptyKey = "admin.texts.empty"
            createKey = "admin.text.new.title"
            editKey = "admin.text.edit.title"
            exportKey = "admin.export.text"
        case .lesson:
            entry = .lessons
            titleKey = "admin.lessons.title"
            newKey = "admin.lessons.new"
            emptyKey = "admin.lessons.empty"
            createKey = "admin.lesson.new.title"
            editKey = "admin.lesson.edit.title"
            exportKey = "admin.export.lesson"
        default:
            entry = .exercises
            titleKey = "admin.exercises.title"
            newKey = "admin.exercises.new"
            emptyKey = "admin.exercises.empty"
            createKey = "admin.exercise.new.title"
            editKey = "admin.exercise.edit.title"
            exportKey = "admin.export.exercise"
        }
    }
}

extension ContentReferences {
    func subjectOptions(_ locale: OverlearnLocale) -> [(value: String, label: String)] {
        subjects.map { ($0.code, $0.name(locale)) }
    }

    /// Un niveau fermé reste proposé, et le dit.
    func levelOptions(_ translator: Translator) -> [(value: String, label: String)] {
        levels.map { level in
            let name = level.name(translator.locale)
            return (
                level.code,
                level.isActive
                    ? name : translator("admin.level.closedOption", ["label": .text(name)])
            )
        }
    }
}
