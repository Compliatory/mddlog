# Politique de support et d'anomalies (proposée, #121)

Statut : proposition soumise à la revue du mainteneur, au même titre qu'
[ADR-007](adr/ADR-007-compatibility-and-distribution.md). Aucun engagement 1.0 n'est en vigueur
avant les retours et l'acceptation de #122.

## Versions maintenues

| Version | Corrections |
| --- | --- |
| Dernière release publiée | Anomalies et défauts de sécurité, dans une nouvelle release |
| Releases antérieures | Aucune : passer à la dernière release avec les [guides de migration](migration/) |
| `develop` | Travail en cours, non publié, sans support |

La compatibilité des sources, des formats et la durée de lecture des journaux relèvent d'ADR-007,
pas de cette table : la lecture des anciens formats reste promise indépendamment de la fin des
corrections d'une version. Le support contractuel éventuel relève d'un accord séparé
([licences](../LICENSING.md)).

## Combinaisons couvertes

Seules les combinaisons de la [matrice de compatibilité](compatibility-matrix.md) sont exercées.
Une anomalie hors matrice est recevable, sans promesse de correction.

## Anomalies

Une anomalie est suivie dans une issue GitHub selon les
[plans du dossier](../software_development_file/regulatory/Plans.md) : reproduction et profil,
versions touchées, effets, contrôle concerné, correction ou report justifié, vérification et
décision du mainteneur. Les défauts de sécurité suivent d'abord [SECURITY.md](../SECURITY.md).

Les notes de chaque release listent les anomalies ouvertes connues à sa publication. Les suivis
ouverts au moment de cette rédaction incluent
[#147](https://github.com/Compliatory/mddlog/issues/147) (signalement TSan avec libc++ 21).
L'intégrateur évalue leur effet sur son dispositif ; une absence dans la liste ne prouve pas
l'absence de défaut.
