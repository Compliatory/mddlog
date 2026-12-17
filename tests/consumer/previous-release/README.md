# Consommateur figé de la dernière release (#173)

Copie du consommateur indépendant de la release nommée par [`manifest.json`](manifest.json), compilée
et exécutée contre la révision courante, paquet installé et sources
(`PreviousReleaseInstallConsumer`, `PreviousReleaseSourceConsumer`). Elle montre qu'un programme
écrit pour cette release compile encore. L'arborescence reproduit celle du dépôt.

- `added` : programmes écrits après la release contre son API, vérifiés en les compilant contre elle.
- `adjusted` : fichier de la release modifié seulement pour les construire.
- `breaks` : ruptures de source déclarées. Une entrée `{ "file", "reason", "migration" }` autorise
  la version modifiée du fichier figé. Avant 1.0, la rupture doit figurer au changelog et au guide
  de migration nommé ; à partir de 1.0, elle est refusée tant que la version majeure ne change pas.

Ne corrigez pas ces fichiers pour faire passer un changement : déclarez la rupture ou retirez-la.
`scripts/check-compatibility.py --git` compare chaque fichier au tag. La
[procédure de release](../../../docs/release-process.md) remplace cette copie après chaque release.

## Limite

La compatibilité démontrée est celle des usages compilés : appels, implémentations des interfaces
d'extension et types des opérations listées dans `SignaturePins.cpp`. Une opération absente de ces
programmes peut changer sans être détectée.
