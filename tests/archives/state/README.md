# Archives originales des états durables (#174)

Octets écrits par une release publiée et relus par la révision courante. `expected.txt` est la
lecture qu'en faisait la release elle-même : la relecture (`archives.durableState`) doit produire le
même texte, octets et verdicts compris. Un encodeur et un décodeur modifiés ensemble font donc
échouer le test.

## Portée de la promesse de lecture, par format

Les 10 formats de [l'inventaire](../../../docs/api/public-surface.json). « Toujours » désigne la
durée de la section 3 d'ADR-007 : même majeure, puis la première release de la suivante.

| Format | Nature | Écrit par les releases | Archive originale | Lecture promise | Version inconnue |
| --- | --- | --- | --- | --- | --- |
| canonical-event | durable | v1 : v0.2.0, v0.3.0 ; v2 : v0.4.0 | [audit-export](../audit-export/README.md) | toujours, v1 et v2 | verdict « Cannot verify » |
| segment-layout | durable | v1 : v0.2.0 à v0.4.0 | audit-export | toujours | verdict « Cannot verify » |
| anchor-claim | durable (dans le témoin et les preuves) | v1 : v0.2.0 à v0.4.0 | audit-export et `witness.bin` | toujours | verdict « Cannot verify » |
| witness-protocol, état `witness.bin` | durable | v2 : v0.4.0 | `v0.4.0/witness.bin` | toujours | ouverture refusée (`Invalid`), fichier inchangé |
| witness-protocol, échanges | transitoire | — | aucune | aucune : client et service de la même version | requête refusée |
| retained-position | durable | v1 : v0.4.0 | `v0.4.0/retained.bin` | toujours | `UnsupportedVersion` |
| evidence-package | durable | v2 : v0.4.0 | `v0.4.0/evidence.bin` | toujours | exception « unsupported evidence version », code 2 de la CLI |
| projection-json | sortie | v2 : v0.4.0 | aucune | aucune : mddlog ne la relit pas | — |
| cli-configuration | entrée écrite par l'utilisateur | aucune | aucune | v1, couverte par les tests de la CLI | code 2 |
| build-info | manifeste | v1 : v0.4.0 | aucune | aucune : mddlog ne le relit pas | — |
| source-manifest | manifeste | v1 : v0.4.0 | aucune | aucune : mddlog ne le relit pas | — |

**Témoin et preuves en version 1.** Aucune release publiée n'a écrit un état de témoin v1 ni un
paquet de preuve v1 : ces modules apparaissent en v0.4.0, qui écrit la version 2. La lecture de la
version 1, testée avec des octets construits par le code courant, est une tolérance envers des
révisions non publiées, hors promesse.

## Produire les archives d'une release

`witness.bin` et `retained.bin` exigent Linux. Depuis l'archive `git archive` du tag, hors de cet
arbre, avec la toolchain Linux Clang 21 : copiez `GenerateStateV04.cpp` (adapté au besoin) et
`StateDump.hpp`, ajoutez à la fin du `CMakeLists.txt` archivé un exécutable `generate_state` lié à
`mddlog::mddlog`, construisez avec examples et tests désactivés, puis exécutez
`generate_state NOUVEAU_REPERTOIRE`. Copiez les quatre fichiers dans `vX.Y.Z/` et écrivez
`manifest.json` (révision, toolchain, SHA-256). Les heures d'acceptation viennent de l'horloge du
témoin : deux exécutions ne donnent pas les mêmes octets, et les empreintes identifient cette
archive-ci. **Ne régénérez jamais une archive avec une bibliothèque plus récente.**

L'archive v0.4.0 a été produite par une exécution GitHub Actions temporaire sur `ubuntu-24.04`, à la
révision du tag, avec le générateur versionné ici.
