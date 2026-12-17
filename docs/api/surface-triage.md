# Tri de la surface avant le gel (#171)

Proposition du 2026-12-17, établie sur v0.4.0 (`f327359`). Elle devient une décision quand le
mainteneur l’accepte (tableau en fin de document).

## Règle

Un nom reste promis quand une signature d’API promise l’exige ou quand l’intégrateur en a besoin
pour dimensionner son déploiement. Les autres assistants internes sont dépréciés : leur
reproduction hors de mddlog ne change pas le sens d’un journal, et les promettre figerait des
détails d’encodage au-delà de la version des formats.

## Usage connu

Recherche du 2026-12-17 dans [mddlog-reference-app](https://github.com/Compliatory/mddlog-reference-app)
(`b5797b1`) et [Clepsydre](https://github.com/camille-martin-paris/clepsydre) (branche par défaut) :
aucun des 18 noms n’y est appelé par `import mddlog;`. Clepsydre implémente `StorageMedium`, dont
`open` reçoit `SegmentOpening` ; son `crc32c` est le sien, pas celui de mddlog. Les usages hors de
ces deux dépôts sont inconnus.

## Les 18 noms

| Nom | Décision | Motif | Remplacement |
| --- | --- | --- | --- |
| `SegmentOpening` | conservé, `extension` | paramètre de `StorageMedium::open` | — |
| `TrailingRegion` | conservé, `stable-candidate` | membre de `StreamBoundaryReport`, rendu par le lecteur | — |
| `ledgerReserveSegments` | conservé, `extension` | dimensionnement de `segmentCount` avant ouverture | — |
| `encodeCanonical` | déprécié | encodeur du format, appelé par la chaîne | `AuditChain`, `PersistingAuditSink` |
| `encodeRecordFrame`, `encodeSegmentOpening`, `crc32c` | dépréciés | encodage du layout, appelé par le stockage | `PersistingAuditSink` sur un `StorageMedium` |
| `scanSegment`, `SegmentScan`, `ScannedRecord` | dépréciés | lecture brute, sans verdict de chaîne | `LogVerifier`, `readStoredStream`, projection et CLI |
| `digestFromHex` | déprécié | lecture interne des records de registre | rapports de `LogVerifier` |
| `buildLedgerEvent`, `isLedgerHeadAction`, `ledgerActionName`, `ledgerKindOf`, `LedgerRecordView` | dépréciés | construction et analyse internes du registre | `PersistingAuditSink`, `LogVerifier` |
| `getColorCode`, `getResetColorCode` | dépréciés | détail du `ConsoleSink` | `createConsoleSink(true, …)`, ou les codes ANSI du sink de l’hôte |

Les noms dépréciés restent exportés, avec `[[deprecated]]`, jusqu’à la 1.0, qui les retire
d’`import mddlog;` et les enregistre dans `removed[]`. Les symboles restent dans leurs modules
d’implémentation, sans promesse.

## Doublons relevés avec #113

| Doublon | Décision | Chemin conseillé pour du code nouveau |
| --- | --- | --- |
| `SimpleLogger::logMedical` et `Log::logMedical` | conservés : leurs champs utilisateur, session et dispositif n’ont pas d’équivalent dans les contextes | `DiagnosticContext` et `DiagnosticBinding` pour composant, opération et corrélation |
| Façade globale `Log` | conservée, commodité facultative (ADR-005) | liaisons injectées au point de composition |
| `logAudit(AuditInput)` et descriptions liées | conservés | `AuditContext`, `AuditDescription`, `AuditBinding` |

## Décision du mainteneur

| Auteur | Date | Révision | Portée et réserves |
| --- | --- | --- | --- |
| *(à renseigner)* | | | |

Les retours de #122 peuvent modifier une décision jusqu’au gel.
