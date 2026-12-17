# Dossier de préparation du gel 1.0 (#178)

**Aucun gel n'est prononcé.** Ce document rassemble les preuves disponibles et les décisions qui
restent à prendre par le mainteneur. Les niveaux de l'inventaire restent `stable-candidate`,
ADR-006, ADR-007, la [politique de support](support-policy.md) et la
[politique de sécurité](../SECURITY.md) restent des propositions, et GAP-014 reste ouvert.

## Critères du jalon C de #121

| Critère | Preuve à relever sur la révision candidate | Ce qui manque |
| --- | --- | --- |
| Surface revue et contrats de chaque API | [tri](api/surface-triage.md), [référence](api/reference.md), `check-compatibility.py` | retours de #122 ; décisions sur le tri et les réserves |
| Exemples et parcours sur la matrice | [tableau](examples-and-paths.md), contrôles CI | acceptation des combinaisons et des exclusions |
| Archives des versions promises lisibles | `tests/archives/`, tests `archives.*` | décision sur la durée de lecture (ADR-007) |
| Consommateurs de la candidate, migration, dépréciations | `PreviousRelease*Consumer`, [migration](migration/v0.2-to-1.0.md), [tri](api/surface-triage.md) | liste finale après #122 |
| Contrôles gouvernés et séparation des cibles | tests `governed`, `InstallTreeCoreConsumer` | relevé sur la révision candidate |
| Support, anomalies, signalement de sécurité | politiques proposées, [anomalies connues](known-anomalies.md) | acceptation ; essai du canal privé (GAP-004) |
| Règle de version du paquet 1.x | `package.versionCompatibility` | rien avant le changement de version |

## Décisions à prendre

- [ ] Retours de #122 intégrés ; surface, formats et matrice revus une dernière fois.
- [ ] ADR-006 : accepter ou amender.
- [ ] ADR-007 : accepter ou amender.
- [ ] Politique de support, dont « seule la dernière release est corrigée ».
- [ ] Politique de sécurité : responsable, délais éventuels, canal essayé.
- [ ] Noms à réduire ([tri](api/surface-triage.md)) et réserves de la [référence](api/reference.md).
- [ ] Distribution du témoin et inscription des flux (#177).
- [ ] Disposition de GAP-005 et GAP-014, avec leurs preuves.

## Après acceptation

Dans un même lot : passer `stable-candidate` à l'état figé dans
[l'inventaire](api/public-surface.json) et son contrôle, mettre à jour registre, SAD, SDD, SOUP et
risques, finaliser le guide de migration, puis cocher les cases de #121 d'après les preuves. La
publication relève de #112.

## Décision

Non enregistrée. À remplir par le décideur seulement :

| Champ | Valeur |
| --- | --- |
| Auteur | |
| Date | |
| Révision | |
| Portée | |
| Réserves | |
