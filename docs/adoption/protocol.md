# Protocole d'adoption de référence — préparation du jalon A de #122

Statut : **gabarit à renseigner**. Aucun consommateur, propriétaire, matériel ni parcours n'est
désigné ici ; aucune case de [#122](https://github.com/Compliatory/mddlog/issues/122) n'est
réalisée par ce document. L'application reste dans son dépôt (#103).
Une première intégration est renseignée dans la [fiche de la pompe simulée](reference-app.md).

## 1. Identification

| Élément | Valeur |
| --- | --- |
| Dépôt et révision du consommateur | à désigner |
| Propriétaire du consommateur | à désigner |
| Version et commit de mddlog figés | à désigner |
| Matériel, OS, noyau | à désigner |
| Compilateur, bibliothèque standard, CMake | à désigner, selon la [matrice](../compatibility-matrix.md) |
| Support persistant et système de fichiers | à désigner |
| Témoin (hôte, UID, garde) | à désigner |
| Lecteur et emplacement de la position retenue | à désigner |
| Parcours métier audité | à désigner |

Le relevé `mddlog-build-info.json` du paquet utilisé accompagne cette fiche.

## 2. Décisions de l'hôte avant intégration

Pour chaque point, consigner la décision et son motif.

- États du parcours et correspondance avec les phases `Requested`, `Confirmed`, `Executed`, `Failed`.
- Vocabulaire des catégories, dont `Operator` et `Lifecycle` s'ils sont utilisés, des actions,
  acteurs et cibles.
- Source de l'heure civile, indisponibilité et temps douteux ; identités de producteur, de flux et
  de démarrage ; corrélation.
- Conduite sur refus d'admission (`AuditRefusalReason`), perte, capacité pleine, témoin
  indisponible et vérification incomplète. L'admission n'est ni une exécution ni une durabilité.
- Références d'exigence et de risque : seulement si le parcours les fournit réellement.
- Confidentialité des champs, des exports et des journaux conservés (GAP-017).

## 3. Base avant instrumentation et critères de lisibilité

Mesurer sur la révision **sans** mddlog audit, puis sur la révision instrumentée, après le même
formatage. Fixer les seuils avant de mesurer la seconde.

| Mesure | Avant | Après | Seuil accepté |
| --- | --- | --- | --- |
| Emplacements de configuration de l'audit | | | un seul, au point de composition |
| Objets à gérer par le code métier | | | |
| Répétitions du contexte (composant, source, corrélation) | | | |
| Lignes ajoutées dans les fonctions métier | | | |
| Appels `sync`, `tick`, ancrage ou rétention dans le métier | | | zéro |

[`scripts/measure-contextual-usage.py`](../../scripts/measure-contextual-usage.py) montre la
méthode employée pour les exemples du dépôt ; il ne mesure pas un consommateur externe.

## 4. Scénarios à exécuter chez le consommateur

Chaque ligne consigne séparément configuration, construction, édition de liens et exécution, avec
la commande, la révision, le résultat et les artefacts conservés.

| Scénario | Résultat attendu à fixer par l'hôte | Preuve |
| --- | --- | --- |
| Action demandée puis exécutée | | |
| Action demandée puis échouée | | |
| Refus d'admission et saturation de l'anneau | | |
| Arrêt et redémarrage du dispositif | | |
| Redémarrage du lecteur, puis rollback | | |
| Perte d'alimentation physique | | |
| Capacité pleine, rotation et rétention | | |
| Témoin indisponible puis de retour | | |
| Inspection et export par [`mddlog-audit`](../audit-tools.md) | | |

## 5. Revue des preuves ADR-004 et des amendements

L'acceptation de la conception ([ADR-004](../adr/ADR-004-audit-persistence-and-tamper-evidence.md))
n'accepte pas ses preuves. Revue à programmer, sur la révision candidate :

- [persistance de bout en bout](../audit-persistence-validation.md) ;
- [stockage fichiers](../file-storage-validation.md) et [campagne électrique](../orin-nano-campaign-review.md) ;
- [témoin](../independent-witness-validation.md) et [position retenue](../retained-position-validation.md) ;
- [pilotage](../audit-service-validation.md), [ressources](../audit-resource-validation.md),
  [diagnostic](../diagnostic-validation.md) et [outils](../audit-tools-validation.md) ;
- [robustesse conservée](../validation/audit-robustness/2026-10-08/README.md) et suivi
  [TSan/libc++](../validation/audit-robustness/tsan-libcxx/README.md).

Date de revue et relecteur : à désigner.

## 6. Retour d'expérience

Consigner les difficultés de lisibilité et de contrat, les correctifs demandés et leur issue. Ils
précèdent le gel final de [#121](https://github.com/Compliatory/mddlog/issues/121).

## 7. Enregistrement de décision

Une décision par dossier (profil, preuves ADR-004, dossier de développement). La clôture d'une
issue, une CI verte ou une fusion ne la remplacent pas.

| Champ | Valeur |
| --- | --- |
| Dossier | |
| Auteur de la décision | |
| Date | |
| Révision évaluée | |
| Portée | |
| Réserves et anomalies restantes évaluées | |
| Décision (acceptée, acceptée avec réserves, refusée) | |
