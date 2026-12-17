# Anomalies et limites connues

Liste publiée avec chaque release ([procédure](release-process.md)). Elle reprend les suivis ouverts
et les limites constatées à la révision ; une absence ici ne prouve pas l'absence de défaut.
L'intégrateur évalue l'effet de chaque ligne sur son dispositif.

| Réf. | Limite | Effet et conduite | Suivi |
| --- | --- | --- | --- |
| KA-01 | Canal privé de sécurité non essayé, aucun délai de réponse | Ne pas compter sur un délai | GAP-004, #122 |
| KA-02 | Classement SOUP, notices et anomalies des dépendances non examinés sur un profil | À faire par le fabricant | GAP-005 |
| KA-03 | Aucune durabilité ni indépendance d'ancrage qualifiée sur un matériel | Qualifier support, coupures et témoin | GAP-007, GAP-008, #122 |
| KA-04 | Aucune preuve d'auteur : rien n'est signé | La détection d'altération dépend d'un ancrage indépendant | GAP-016, #123 |
| KA-05 | Un refus de compilateur ou de CMake hors matrice peut survenir à chaque nouvelle image de CI ou mise à jour d'outil | Qualifier avant d'élargir ([matrice](compatibility-matrix.md)) | #175 |
| KA-06 | Debug sous Windows non exercé | Ne pas le considérer qualifié | #175 |
| KA-07 | `TransportConsumer::addRing` ne signale aucun refus | Ne pas enregistrer deux fois un anneau | [référence](api/reference.md) |
| KA-08 | Le contrôle de topologie de branche détecte une mauvaise cible, pas un contournement délibéré | Revue de tout changement de `.github/` vers `master` | #170 |
