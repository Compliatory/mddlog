# Exemples et parcours d'installation par combinaison (#176)

Les combinaisons sont celles de [la matrice](compatibility-matrix.md). Chaque jambe de CI configure
avec `MDDLOG_BUILD_EXAMPLES=ON` et `MDDLOG_BUILD_TESTS=ON`, construit, puis exécute CTest : les
trois étapes sont des étapes distinctes du job, et une configuration réussie ne vaut ni
construction ni exécution. Les jambes Debug et sanitizers construisent sans les exemples et ne sont
pas comptées ici.

| Combinaison | Job | Configurer | Construire | Exécuter |
| --- | --- | --- | --- | --- |
| Linux x86_64, GCC 16.1 | `linux-gcc16-build` | `ninja-gcc` | oui | tous les tests ci-dessous |
| Linux x86_64, Clang 20 / libstdc++ | `clang-build` (Clang 20) | `ninja-clang20-libstdcxx` | oui | tous les tests ci-dessous |
| Linux x86_64, Clang 21 / libc++ | `clang-build` (Clang 21) | `ninja-clang` | oui | tous les tests ci-dessous |
| macOS arm64, Clang 21 / libc++ | `macos-arm64-build` | `ninja-macos-clang` | oui | sauf les exemples Linux |
| Windows x64, MSVC | `windows-build` | `ninja-msvc` | oui | sauf les exemples Linux |

Le résultat d'une jambe est celui du contrôle CI du commit concerné ; ce tableau ne l'enregistre pas.

## Exemples

| Exemple | Test CTest | Vérifié | Plateformes |
| --- | --- | --- | --- |
| `basic_usage` | `examples.basicUsage` | code de retour et sortie | toutes |
| `simple_usage` | `examples.simpleUsage` | code de retour et sortie | toutes |
| `BoundedDiagnostic` | `examples.boundedDiagnostic` | code de retour et compteurs | toutes |
| `ContextualUsage` | `examples.contextualUsage` | code de retour | toutes |
| `ContextualInventory` | `examples.contextualInventory.*` | trois scénarios | toutes |
| `AuditApplication` | `audit.application` | code de retour | toutes |
| `PersistentLossState` | `examples.persistentLossState` | états entre démarrages | toutes |
| `FileAudit` | `examples.fileAudit.lifecycle` | cycle et relecture | Linux seulement |

## Parcours

| Parcours documenté | Tel qu'écrit, depuis un répertoire vierge | Consommateur étendu |
| --- | --- | --- |
| Paquet installé | `documentedPath.installed` | `InstallTreeConsumer`, `InstallTreeCoreConsumer` |
| Sous-répertoire | `documentedPath.subdirectory` (arbre extrait de l'archive) | `SourceSubdirectoryConsumer` (arbre de travail) |
| `FetchContent` | `documentedPath.fetchcontent` (archive locale) | aucun |
| Archive source | les deux parcours précédents | `SourceArchiveConsumer` |

Non exercé : le téléchargement depuis une URL distante avec `URL_HASH`, les composants optionnels
dans les parcours « tels qu'écrits » (couverts par les consommateurs étendus sous Linux) et les
extraits des traductions du README.

## Revue des exemples

- `basic_usage` ne mesure plus de débit : un exemple d'usage n'est pas un banc.
- `logMedical` reste employé : la surface retenue le conserve ([tri](api/surface-triage.md)).
- La configuration reste au point de composition ; les appels métier sont inchangés.
