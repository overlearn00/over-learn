// swift-tools-version: 6.0
import PackageDescription

/**
 Le paquet local de l'application iOS (ADR 0045).

 Pourquoi un paquet et pas un seul projet Xcode : l'ICU, la typographie
 française et les formats se testent par `swift test` en quelques secondes,
 sans simulateur. C'est la partie la plus testable du portage ; elle ne doit pas
 être la plus lente à vérifier.

 `macOS` figure dans les plateformes pour cette seule raison : `swift test`
 compile et joue la suite nativement sur le Mac. L'application, elle, ne cible
 qu'iOS et iPadOS 17 (ADR 0046).

 `Tokens/Tokens.swift` est un LIEN SYMBOLIQUE vers
 `packages/design-tokens/generated/Tokens.swift` : un seul fichier, donc aucune
 copie à garder à jour, et la barrière de dérive de la CI le couvre déjà
 (ADR 0045). Même chose pour les polices et leurs licences, qui pointent vers
 `apps/web/app/fonts/` — les fichiers que le web sert déjà.
 */
let package = Package(
    name: "OverlearnKit",
    defaultLocalization: "fr",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OverlearnKit", targets: ["OverlearnKit"])
    ],
    dependencies: [
        // Épinglée au patch près : c'est la dépendance qui porte
        // l'authentification, et sa montée de version est une PR à part,
        // relue (ADR 0048).
        .package(url: "https://github.com/supabase/supabase-swift.git", exact: "2.55.8")
    ],
    targets: [
        .target(
            name: "OverlearnKit",
            dependencies: [
                // Trois modules, et trois seulement. Ni Realtime (aucun écran
                // de la partie famille n'a besoin d'un flux poussé) ni
                // Functions (aucune Edge Function appelée par la famille
                // aujourd'hui) : ADR 0048.
                .product(name: "Auth", package: "supabase-swift"),
                .product(name: "PostgREST", package: "supabase-swift"),
                .product(name: "Storage", package: "supabase-swift"),
            ],
            resources: [
                .copy("Resources/fallback.fr.json"),
                .copy("Resources/Fonts"),
                .copy("Resources/Licences"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "OverlearnKitTests",
            dependencies: [
                "OverlearnKit",
                .product(name: "Auth", package: "supabase-swift"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
