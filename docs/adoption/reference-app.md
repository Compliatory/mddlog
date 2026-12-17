# Fiche d'adoption — pompe de référence simulée (#122)

Statut : **intégration exercée, aucune acceptation enregistrée**. Cette fiche renseigne le
[protocole](protocol.md). Elle ne vaut ni certification, ni qualification d'un dispositif ou d'un
support, ni validation de production.

## 1. Identification

| Élément | Valeur |
| --- | --- |
| Dépôt et révision du consommateur | [Compliatory/mddlog-reference-app](https://github.com/Compliatory/mddlog-reference-app), [PR 2](https://github.com/Compliatory/mddlog-reference-app/pull/2), tête `5ca633efcd154ad5c6db94e8e7d16dc5f2ef48a4` (non fusionnée) ; commit de fusion construit par la CI : `1c1d1152c74ac6ad9627ceeae16981346794f92d` |
| Propriétaire du consommateur | Camille Martin, désigné par Ambroise Leclerc le 3 décembre 2026 ; **son acceptation personnelle n'est pas consignée** |
| Version et commit de mddlog figés | 0.3.0, `e7425329c2433aaa1bfbd28a368fe0018fbf49ca` (non publié), consommé depuis les sources |
| Matériel, OS, noyau | machine virtuelle GitHub x86_64, Ubuntu 24.04.5, noyau 7.0.0-1020-azure ; aucun matériel de dispositif |
| Compilateur, bibliothèque standard, CMake | Clang et libc++ 21.1.8 d'apt.llvm.org (commit `2078da43e25a`), CMake 4.3.1 |
| Support persistant et système de fichiers | ext4 du disque virtuel du runner ; **non qualifié** |
| Témoin (hôte, UID, garde) | service d'exemple `mddlog_witness`, même machine, UID 2001 distinct de l'écrivain (2002), de la rétention (2003) et du lecteur (2004) |
| Lecteur et emplacement de la position retenue | `mddlog-audit` sous l'UID 2004, sur une copie hors ligne du journal ; position dans un répertoire propre au lecteur |
| Parcours métier audité | programmer, démarrer et arrêter une perfusion simulée |

[Environnement](evidence/2026-12-03/environment.txt) et
[relevé de construction](evidence/2026-12-03/mddlog-build-info-Release.json).

## 2. Décisions de l'hôte

| Sujet | Décision et motif |
| --- | --- |
| Phases | `Requested` avant l'action, puis `Executed` ou `Failed` selon ce qui s'est passé. `Confirmed` inutilisé : aucune confirmation distincte dans ce parcours |
| Vocabulaire | catégorie `Operator` seule (`Lifecycle` inutilisé) ; actions `pump.program`, `pump.start`, `pump.stop` ; acteur simulé `operator-1` ; cible `pump/motor` |
| Heure | horloge système ; `doubtful` après un écart de plus de 2 s avec le temps monotone ou un recul, jusqu'à remise à l'heure. L'heure indisponible n'est pas exercée |
| Identités | flux `pump/boot-N` et `ledger/boot-N` ; `N` est fourni par le banc d'essai, l'application ne le persiste pas. Aucune corrélation |
| Références d'exigence et de risque | aucune : le parcours simulé n'en fournit pas |
| Refus d'admission | une action nouvelle est refusée si sa demande n'est pas admise ; l'arrêt n'est jamais bloqué |
| Perte | un résultat non admis est compté ; aucune action nouvelle avant acquittement. Au redémarrage, acquittement exigé sauf preuve d'un arrêt complet |
| Capacité pleine | sans rotation, les enregistrements restent en attente et les actions finissent par être refusées ; avec rotation déclarée, les préfixes ancrés sont récupérés |
| Témoin indisponible | la pompe continue ; les positions non ancrées restent visibles dans l'état de santé |
| Vérification incomplète | aucune décision automatisée : le code de sortie de `mddlog-audit` est rendu à l'opérateur |
| Confidentialité | données simulées, aucune donnée personnelle ; GAP-017 n'est pas traité |

## 3. Avant et après instrumentation

Base : branche `baseline` du consommateur (`6b7fcf6743004a9ce82c87441b9655d0bff101c6`).
[Relevé](evidence/2026-12-03/readability.md). Seuls les deux seuils déjà écrits dans le protocole
précèdent la mesure ; **aucun seuil n'a été fixé pour les autres lignes**.

| Mesure | Avant | Après | Seuil accepté |
| --- | --- | --- | --- |
| Emplacements de configuration de l'audit | 0 | stockage et service : `Pumpd.cpp` ; vocabulaire et politique : `Trail.cppm` | « un seul, au point de composition » : **à juger**, le vocabulaire est dans un second fichier |
| Objets à gérer par le code métier | moteur | moteur et piste | non fixé |
| Répétitions du contexte | 0 | 0 dans les fonctions métier | non fixé |
| Lignes ajoutées dans `program`, `start`, `stop` | 7, 6, 6 | 10, 10, 9 (+10 au total), plus l'auxiliaire privé `mayAct` | non fixé |
| Appels `sync`, `tick`, ancrage ou rétention dans le métier | 0 | 0 | zéro : tenu |

## 4. Scénarios

[Run 47091658746](https://github.com/Compliatory/mddlog-reference-app/actions/runs/47091658746),
[observations](evidence/2026-12-03/scenarios.json). Les commandes sont celles du
`.github/workflows/ci.yml` du consommateur : configuration, construction (édition de liens
comprise, non séparée), test métier et scénarios sont des étapes distinctes, toutes réussies.

| Scénario | Observé |
| --- | --- |
| Action demandée puis exécutée ; demandée puis échouée | les huit événements attendus, flux `Anchored`, inspection sortie 0 |
| Refus d'admission et saturation | anneau de 8 plein : arrêt exécuté, démarrage refusé, un résultat non admis compté ; reprise après vidage **et** acquittement. Seul le refus `RingFull` est exercé |
| Heure douteuse | saut simulé de 30 s : événements suivants `doubtful`, temps monotone présent |
| Arrêt, redémarrage, processus tué | après `SIGKILL`, action refusée avant acquittement ; l'enregistrement antérieur est conservé ; inspection sortie 4 |
| Lecteur redémarré, puis journal seul restauré | sortie 3 ; les flux ancrés puis disparus sont `Incomplete`, pas `RolledBack` |
| Journal **et** témoin restaurés | sans position retenue : sortie 0, retour arrière **non détecté** ; avec elle : sortie 3, `RolledBack` |
| Perte d'alimentation physique | **non exercée** |
| Capacité pleine | volume de 8 segments plein après 126 programmations ; arrêt rapporté non fermé avec 8 enregistrements en attente, aucune perte déclarée |
| Rotation et rétention | 600 programmations, 18 segments récupérés, aucune perte, inspection sortie 0 |
| Témoin indisponible puis de retour | actions poursuivies, 4 positions non ancrées, puis 0 au retour |
| Inspection, export et rejeu | export `evidence` puis `verify` : flux `Anchored` |

La durabilité `QualifiedFsync` est déclarée par le banc pour exercer l'ancrage alors qu'**aucune**
pile de stockage n'est qualifiée : les positions « durables » de ces essais ne prouvent rien sur
une coupure.

## 5. Revue des preuves ADR-004

**Non réalisée** : ni date ni relecteur désignés.

## 6. Retour d'expérience

| Difficulté | Suite |
| --- | --- |
| Les flux doivent être inscrits au témoin avant le service ; une identité par démarrage impose de les prévoir (ici quatre) | à décider avant le gel #121 |
| Le témoin n'est fourni qu'en exemple : le consommateur doit activer `MDDLOG_BUILD_EXAMPLES` | à décider avant le gel #121 |
| Un journal seul restauré donne `Incomplete` et non `RolledBack` : un intégrateur doit traiter les deux | à documenter |
| mddlog ne conserve pas l'état de perte entre deux démarrages ; la pompe a dû l'écrire (défaut relevé en relecture) | à documenter dans le guide d'intégration |
| Sur l'image `ubuntu-26.04`, les en-têtes libc++ 21.1.8 arrivent avec le runtime 22.1.2. La CI de référence de mddlog, sur `ubuntu-latest`, a ce mélange | **ouvert** : le consommateur est épinglé à 24.04 ; la CI de mddlog n'est pas corrigée ici |

Les quatre premiers points sont repris par [#177](https://github.com/Compliatory/mddlog/issues/177),
avec les décisions proposées suivantes, à accepter par le mainteneur avant le gel :

| Point | Décision ou documentation | Reste à faire dans l'application de référence |
| --- | --- | --- |
| Inscription des flux | contrat inchangé ; [procédure de fenêtre d'identités](../independent-witness.md#inscrire-les-flux-avant-le-service) | appliquer la procédure |
| Témoin en exemple | [composant `witness`](../independent-witness.md#distribution-du-service-177) | remplacer `MDDLOG_BUILD_EXAMPLES` par `MDDLOG_BUILD_WITNESS` |
| `Incomplete` face à `RolledBack` | [documenté](../independent-witness.md#incomplete-et-rolledback-après-une-restauration) | traiter les deux |
| État de perte | [documenté, avec exemple](../independent-witness.md#état-de-perte-entre-deux-démarrages) | rapprocher de la règle existante |

Le mélange d'en-têtes et de runtime libc++ n'a pas d'issue propre ici.

## 7. Enregistrement de décision

Aucune décision d'acceptation du profil, des preuves ADR-004 ou du dossier n'est enregistrée.
