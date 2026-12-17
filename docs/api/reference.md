# Référence des contrats d'API (#172)

Pour chaque module et type promis (`stable-candidate` et `extension`,
[ADR-007](../adr/ADR-007-compatibility-and-distribution.md)) : ce qu'il répond quand il refuse, qui
peut l'appeler, à qui appartient quoi et s'il alloue. Les détails restent dans les documents liés ;
les commentaires des interfaces font foi en cas d'écart. `check-compatibility.py` refuse un module
promis sans section, et un type ou un nom promis sans ligne.

## Commencer

Trois cas usuels suffisent pour un premier usage. Leurs extraits viennent du programme compilé
[`ReferenceExamples.cpp`](../../tests/consumer/package/ReferenceExamples.cpp).

### Un diagnostic texte

`Log` (`import mddlog.log;`) écrit sur la console sans rien câbler. Il alloue et fait des
entrées-sorties : ce n'est pas un chemin borné.

<!-- snippet: tests/consumer/package/ReferenceExamples.cpp#diagnostic -->
```cpp
[[nodiscard]] bool usualDiagnostic() {
    mddlog::Log::initialize("pump", /*enableColors=*/false, /*asyncLogging=*/false);
    mddlog::Log::info("System ready", "pump");
    const bool flushed = mddlog::Log::flushChecked().status == mddlog::DiagnosticStatus::Success;
    mddlog::Log::shutdown();
    return flushed;
}
```

### Un diagnostic sans allocation

L'hôte possède l'anneau ; un seul producteur écrit, un seul consommateur relit. Un anneau plein
refuse le nouvel enregistrement, il n'écrase rien.

<!-- snippet: tests/consumer/package/ReferenceExamples.cpp#governed -->
```cpp
[[nodiscard]] bool usualGoverned() {
    mddlog::RingLog<8> ring;  // owned by the host, outlives the binding
    const auto         context = mddlog::DiagnosticContext::create({.component = "pump", .operationId = "prime"});
    if (!context)
        return false;
    mddlog::GovernedBinding binding(ring, *context);  // the ring's only producer
    if (binding.info(mddlog::RawTime::unavailable(), "Priming").admission() != mddlog::Admission::Written)
        return false;
    const auto view = ring.drain();  // the ring's only consumer
    return view.size() == 1 && ring.acknowledge(view, view.size());
}
```

### Un événement d'audit conservé

`record()` n'atteste qu'une copie en mémoire. La conservation vient du consommateur : ici
`AuditService` (`import mddlog.adapter.auditservice;`), sur un support de test. Voir
[le service d'audit](../audit-service.md).

<!-- snippet: tests/consumer/package/ReferenceExamples.cpp#audit -->
```cpp
[[nodiscard]] bool usualAudit() {
    mddlog::InMemoryStorageMedium       medium{16, true};  // test double: a device supplies its own medium
    mddlog::AuditRing<8>                ring("pump:boot-1");
    mddlog::adapter::AuditServiceConfig config;
    config.storage.segmentSize        = 2048;
    config.storage.segmentCount       = 16;
    config.storage.maxProducerStreams = 1;
    config.storage.sync.recordBound   = 1;
    auto service                      = mddlog::adapter::AuditService::create(medium, config);
    if (!service || (*service)->addRing(ring) != mddlog::adapter::AuditServiceRegistration::Registered)
        return false;
    const auto description = mddlog::AuditDescription::create({.category = mddlog::AuditCategory::Operator, .action = "pump.prime"});
    const auto context     = mddlog::AuditContext::create({.target = "pump-1"});
    if (!description || !context)
        return false;
    mddlog::AuditBinding audit(ring, *description, *context);
    if (!audit.record(mddlog::AuditPhase::Executed, mddlog::RawTime::unavailable()).wasAdmitted())
        return false;  // admitted to memory only
    (void)(*service)->poll();
    return (*service)->stop().closed;
}
```

## Règles communes

| Sujet | Règle |
| --- | --- |
| Résultats | Le cœur rend des valeurs (`WriteResult`, `AuditWriteResult`, `std::expected` pour les fabriques) et ne lève pas. Les adaptateurs rendent `std::expected` à la construction et des `enum` ou `std::variant` pour les réponses d'exploitation. |
| Allocation | `mddlog::core` n'alloue pas. Les adaptateurs peuvent allouer ; `std::bad_alloc` peut s'en propager sauf fonction `noexcept`. Aucun WCET n'est promis. |
| Valeurs | Les types valeur possèdent leurs octets ; une vue rendue par un accesseur vit tant que la valeur n'est ni détruite ni remplacée. |
| Emprunts | Un anneau, un support, un fournisseur ou un journal emprunté doit survivre à l'objet qui l'emprunte. |
| Admission, remise, durabilité | Trois faits distincts : un succès de l'un n'établit pas le suivant. |

## Cœur gouverné

### `mddlog.core.writeresult`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `Admission`, `RefusalReason`, `IdentifierField` | Énumérations ; `MalformedTime` est inatteignable avec `RawTime` | — | valeurs |
| `Refusal`, `TruncatedFields`, `WriteResult` | Premier motif de refus ; un refus n'a aucun champ tronqué | — | valeurs, aucune allocation |

### `mddlog.core.loglevel`

| Type ou fonction | Contrat |
| --- | --- |
| `LogLevel` | Sévérité du diagnostic ; l'audit n'en est pas une |
| `toString`, `fromString` | `fromString` rend `std::nullopt` pour une chaîne inconnue, « AUDIT » comprise ; `noexcept`, sans allocation |
| `isComplianceLevel` | Prédicat `constexpr` |

### `mddlog.core.record`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `TimeAvailability`, `RawTime` | L'hôte fournit l'heure ; rien ne lit d'horloge ni n'en juge la vraisemblance | — | valeur |
| `RecordInput` | Vues lues seulement pendant l'appel | thread émetteur | n'a rien à conserver |
| `GovernedRecord` | `assign` refuse un identifiant trop long sans modifier l'enregistrement ; le message est tronqué en frontière UTF-8 | non synchronisé | 384 octets au plus, sans allocation |

### `mddlog.core.ring`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `RingLog` | `tryWrite` refuse (`IdentifierTooLong`, puis `RingFull`) sans écraser ; `acknowledge` rend `false` pour une vue périmée ou étrangère | un producteur, un consommateur ; compteurs lisibles de partout | stockage en ligne ; les vues de `drain` meurent au premier acquittement ; ni copiable ni déplaçable |

### `mddlog.core.diagnosticcontext`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `DiagnosticContextOptions`, `OperationContextOptions` | Vues copiées par la fabrique | — | non conservées |
| `DiagnosticContext` | `create` et `withOperation` refusent un identifiant trop long au lieu de le raccourcir | lecture partageable | valeur possédée, sans allocation |

### `mddlog.core.governedbinding`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `GovernedBinding` | Chaque émission rend un `WriteResult` | le producteur unique de l'anneau ; copier la liaison n'ajoute pas de producteur | emprunte l'anneau (un temporaire est refusé à la compilation) ; la destruction n'émet rien |

### `mddlog.core.auditevent`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditCategory`, `AuditPhase`, `AuditField`, `AuditRefusalReason` | Énumérations | — | valeurs |
| `AuditRefusal`, `AuditWriteResult` | Admission en mémoire seulement ; `detailTruncated` signale un détail raccourci | — | valeurs |
| `AuditInput` | Faits fournis par l'appelant ; vues lues pendant l'appel | thread émetteur | non conservées |
| `AuditEvent` | `assign` et `validate` refusent un identifiant invalide ; l'unicité des flux revient à l'hôte | non synchronisé | valeur possédée, sans allocation |
| `isReservedAuditAction`, `auditReservedActionPrefix` | Les actions `mddlog.` sont réservées au registre | — | `constexpr` |

### `mddlog.core.auditring`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditRing` | `tryRecord` refuse (plein, identifiant, flux, action réservée, séquence épuisée) sans consommer de séquence ; `acknowledge` rend `false` pour une vue périmée | un producteur, un consommateur ; compteurs lisibles de partout | stockage en ligne ; ni copiable ni déplaçable ; identité invalide : toute émission est refusée |

### `mddlog.core.auditcontext`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditDescriptionOptions`, `AuditContextOptions` | Vues copiées par la fabrique | — | non conservées |
| `AuditDescription`, `AuditContext` | `create` rend `std::expected` avec le champ refusé | lecture partageable | valeurs possédées, sans allocation ni publication |

### `mddlog.core.auditbinding`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditEventOptions` | Faits propres à une émission | thread émetteur | vues lues pendant l'appel |
| `AuditBinding` | `record` exige phase et heure ; rend `AuditWriteResult` | le producteur unique de l'anneau | emprunte l'anneau ; construction et destruction n'émettent rien |

### `mddlog.core.inlinestring`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `InlineString` | `assignExact` refuse sans modifier ; `assignTruncating` coupe en frontière UTF-8 ; ne valide pas l'UTF-8 | non synchronisé | stockage en ligne, sans allocation |

## Façade globale

### `mddlog.log`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `Log` | Les méthodes historiques ne rendent rien : lire `health()` ou `flushChecked()` ; `logAudit` rend un `AuditWriteResult` | appels concurrents permis ; `shutdown` interdit depuis un callback | instance globale partagée, créée au premier usage ; `setAuditRing` emprunte l'anneau jusqu'à `clearAuditRing` ou `shutdown` ; alloue |

## Module parapluie

### `mddlog`

`import mddlog;` réexporte les types ci-dessous et ceux du cœur.

#### Diagnostic et sinks

| Noms | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `SimpleLogger` | `tryLog` rend un `DiagnosticStatus` ; file bornée, le plus récent est refusé | appels concurrents permis ; pas de destruction depuis un callback | la destruction vide la file et joint : les sinks doivent revenir ; alloue |
| `DiagnosticConfig`, `DiagnosticStatus`, `DiagnosticSinkResult`, `DiagnosticFlushResult`, `DiagnosticHealth` | Budgets et résultats observables ([budgets](../diagnostic-budgets.md)) | — | valeurs ; le résultat d'un flush partage la propriété des sinks |
| `LogRecord`, `LogStatistics` | Enregistrement alloué de l'adaptateur et compteurs d'un sink | statistiques lisibles en concurrence | valeur possédée ; statistiques liées au sink |
| `Sink`, `SinkPtr`, `WeakSinkPtr` | `write` et `flush` à implémenter ; une exception est comptée, pas propagée par le logger | l'implémentation doit supporter le thread de livraison | propriété partagée |
| `AuditSink`, `AuditSinkPtr` | `accept` rend `false` ou lève : l'événement reste dans l'anneau et sera rejoué | consommateur unique | doit copier ce qu'il conserve ; propriété partagée |
| `ConsoleSink`, `createConsoleSink` | N'échoue pas vers l'appelant ; les écritures perdues sont comptées | appels concurrents permis | alloue |
| `DiagnosticBinding` | Voir `mddlog.adapter.diagnosticbinding` | | |
| `RingSinkAdapter` | `addRing` lève `std::logic_error` pour un second consommateur ; `drainOnce` rend le nombre livré | consommateur unique | emprunte les anneaux ; alloue |
| `getVersion`, `isMedicalComplianceEnabled` | Constantes de construction | — | sans allocation |

#### Audit : remise et santé

| Noms | Contrat |
| --- | --- |
| `AuditSinkAdapter`, `AuditRingRegistration`, `AuditDrainResult`, `AuditDrainStatus`, `AuditHealthSnapshot` | Voir `mddlog.adapter.auditdrain` |
| `AuditChain`, `ChainedRecord`, `ChainRefusal`, `CanonicalRecord`, `Sha256Digest`, `canonicalContractVersion` | Chaîne d'un flux côté écrivain : `append` rend `std::expected` et n'avance qu'en cas de succès ; sans E/S ; un seul thread |
| `AuditChainVerifier`, `ChainFinding` | Contrôle d'enregistrements stockés dans l'ordre ; s'arrête au premier « Inconsistent » ; un seul thread |

#### Stockage

| Noms | Contrat |
| --- | --- |
| `StorageMedium`, `SegmentRef`, `SegmentOpening`, `SegmentInfo`, `OpenAnswer`, `OpenStatus`, `AppendAnswer`, `AppendStatus`, `SyncAnswer` | Interface à implémenter ([stockage](../file-storage.md)) : réponses explicites ; `Durable` seulement après persistance acquittée, sinon `Unsupported` ; appels du seul thread consommateur |
| `InMemoryStorageMedium` | Double de test, en mémoire du processus : jamais un support de déploiement |
| `ledgerReserveSegments`, `storageLayoutVersion`, `SegmentHeader`, `SegmentImage`, `SegmentStatus`, `TrailingRegion` | Calcul de la réserve du registre et vue d'un segment relu ; valeurs |
| `PersistingAuditSink`, `StorageConfig`, `SyncPolicy`, `LedgerConfig`, `RetentionPolicy`, `StorageConfigError` | Voir `mddlog.adapter.auditstore` |
| `StorageHealthSnapshot`, `StreamStorageHealth`, `StreamStorageState`, `StorageCounters`, `StorageIssue` | Santé par flux ; lisible de tout thread, sans instantané global cohérent |
| `RecoveryReport`, `RecoveryFinding`, `RecoveryFindingKind`, `RestartReport`, `checkMediumAtStart` | Constat borné du démarrage ; rien n'est réparé |
| `RetentionResult`, `RetentionOutcome` | Raison de chaque retrait ; seuls `Trimmed` et `Removed` ont retiré |
| `StoredStream`, `StoredRecord`, `RecoveredStream`, `readStoredStream` | Relecture bornée d'un flux, non vérifiée ; l'objet possède les octets que visent les enregistrements ; déplaçable, non copiable |

#### Ancres

| Noms | Contrat |
| --- | --- |
| `AnchorProvider` | Interface à implémenter : quatre opérations à réponse explicite ; l'éligibilité relève du déploiement ([témoin](../independent-witness.md)) |
| `AnchorClaim`, `makeAnchorClaim`, `AnchorStamp`, `Anchor`, `Retirement`, `AnchorAbsent`, `ProviderUnavailable`, `ProviderListing`, `StreamEntry` | Valeurs échangées ; une réponse perdue se réconcilie par `latest`/`streams` |
| `AdvanceAnswer`, `AdvanceRefusal`, `RetireAnswer`, `RetireRefusal`, `LatestAnswer`, `StreamsAnswer` | Toujours examiner l'alternative ; `ProviderUnavailable` n'est pas une acceptation |
| `InMemoryAnchorProvider` | Double de test : ne satisfait pas la garde indépendante |

#### Vérification

Voir [le stockage et la vérification](../audit-persistence-validation.md). Un vérificateur emprunte
ses sources, n'est pas partageable entre threads et alloue dans les limites déclarées.

| Noms | Contrat |
| --- | --- |
| `AnchorVerifier`, `VerifierConfig`, `StreamReport`, `StreamEvaluation`, `Verdict`, `VerdictCause`, `verdictName`, `AgeStatus` | Verdict par flux ; seul `Anchored` vaut « vérifié », avec sa plage |
| `RetainedPosition`, `RetainedAnchor`, `RetainedOutcome` | Mémoire du lecteur, à conserver par lui ; ne fait que croître |
| `LogVerifier`, `LogReport`, `StreamBoundaryReport`, `BoundaryNote`, `BoundaryKind`, `boundaryName`, `makeBoundaryNote` | Voir `mddlog.adapter.auditlogverifier` |
| `LogImage`, `LogAnalysis`, `LogStatistics`, `StreamImage`, `StreamStart`, `StreamDisposition` | Journal lu une fois et groupé par flux ; l'image possède les octets |
| `LedgerEntry`, `LedgerRecordKind`, `LedgerImage`, `LedgerChecker`, `LedgerCheck`, `LedgerFault`, `TrimRecord`, `CitedPosition`, `PendingRetirement` | Registre : un enregistrement malformé ne change aucun état |
| `ChainStateRecovery`, `recoverChainState`, `Continuity`, `IntegrityFault`, `IntegrityFaultKind` | Reprise de chaîne : constats, jamais de réparation |

## Extensions

### `mddlog.adapter.auditdrain`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditSinkAdapter` | `addRing` refuse une identité invalide ou déjà vue ; un rejet du sink laisse l'événement dans l'anneau | enregistrement, remplacement du sink et `drainOnce` au seul consommateur | emprunte les anneaux, partage le sink |
| `AuditRingRegistration`, `AuditDrainStatus`, `AuditDrainResult`, `AuditHealthSnapshot` | Résultats observables | — | valeurs |
| `AuditHealth` | Compte aussi les pertes signalées après remise (`reportLoss`) | appels concurrents permis | compteurs atomiques, `noexcept` |

### `mddlog.adapter.auditservice`

Voir [le service d'audit](../audit-service.md).

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `AuditService` | `create` rend `std::expected` ; `addRing` un `AuditServiceRegistration` ; `stop` un état, jamais une promesse de durabilité | `poll` et `stop` au seul consommateur ; enregistrements avant le premier `poll` ou toute observation concurrente | emprunte support, fournisseur et anneaux ; la destruction ne fait aucune E/S ; les appels externes sont synchrones |
| `AuditServiceConfig`, `AuditStopOptions`, `AuditCapacityPolicy` | Budgets par passe, explicites | — | horloge et callbacks hôte sur le consommateur, sans réentrance |
| `AuditServiceConfigError`, `AuditServiceError`, `AuditServiceRegistration`, `AuditServiceHealth`, `AuditStopStatus`, `AuditServiceStop` | Résultats observables | — | valeurs |

### `mddlog.adapter.auditstore`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `PersistingAuditSink` | `create` rend `std::expected` avec `StorageConfigError` ; `accept` atteste une remise, jamais la durabilité ; les pannes vont dans `health()` | écriture, flush, fermeture et rétention au seul consommateur ; `health`, `durablePosition`, `durableClaim` de tout thread | emprunte support et fournisseur ; la destruction n'est pas une fermeture ordonnée |
| `StorageConfig`, `SyncPolicy`, `LedgerConfig`, `RetentionPolicy` | Déclarations de l'intégrateur ; rien n'est retiré sans permission | — | callbacks hôte appelés sur le consommateur |
| `StorageConfigError`, `StorageIssue`, `StreamStorageState`, `StreamStorageHealth`, `StorageCounters`, `StorageHealthSnapshot`, `RetentionOutcome`, `RetentionResult`, `RecoveryFindingKind`, `RecoveryFinding`, `RecoveryReport`, `RestartReport`, `StoredStream` | Résultats observables | — | valeurs ; `StoredStream` possède ses octets |

### `mddlog.adapter.auditlogverifier`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `LogVerifier` | `verify` rend un `LogReport` ; un refus de ressources écarte les verdicts partiels et ne change pas la position retenue ([budgets](../audit-resource-budgets.md)) | un thread | emprunte support, fournisseur et position ; alloue dans les limites |
| `LogReport`, `StreamBoundaryReport`, `BoundaryNote`, `BoundaryKind`, `TrailingRegion` | Constats | — | valeurs |

### `mddlog.adapter.diagnosticbinding`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `DiagnosticBinding` | Aucun retour : suivre la santé de la destination ; `logLazy` n'appelle la fabrique qu'après le filtre | ceux que permet la destination | emprunte le logger, possède le contexte ; peut allouer et lever |

### `mddlog.adapter.textlogger`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `TextLogger` | Groupes désactivés au départ ; niveau invalide ignoré | appels concurrents permis ; un changement de plusieurs groupes n'est pas atomique | livraison synchrone, alloue ; poignées de `SinkRegistry` |

### `mddlog.adapter.sinkregistry`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `SinkRegistry` | `remove` d'une poignée périmée ou étrangère est sans effet ; une exception d'un callback est absorbée par `emit` | `add`, `remove`, `emit` concurrents ; `remove` attend les invocations en cours, sauf auto-retrait et retrait croisé | les captures sont détruites hors verrou ; alloue |

### `mddlog.adapter.transportconsumer`

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `TransportConsumer` | Un transport qui lève ou est signalé en échec est détaché ; `addRing` ne rend rien (voir réserves) | anneaux enregistrés avant consommation ; un consommateur ; transports et santé de tout thread | emprunte les anneaux ; alloue |
| `TransportHealth`, `TransportHealthSnapshot` | Compteurs sans passer par un sink | concurrents | valeurs |

### `mddlog.adapter.filestoragemedium`

Linux seulement ; voir [le stockage fichier](../file-storage.md).

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `FileStorageMedium` | `create` rend `std::expected` ; un échec d'écriture, de barrière ou de retrait arrête toute mutation ; `lastError` le conserve | un consommateur | répertoire privé verrouillé ; la destruction ne confirme rien |
| `FileStorageConfig`, `FileDurability`, `FileAccess`, `FileStorageIssue`, `FileStorageError` | `QualifiedFsync` est une déclaration de l'intégrateur | — | valeurs |
| `FileStorageCalls` | Couture des appels système, à surcharger pour les essais | thread du magasin qui l'emploie | doit survivre au magasin |

### `mddlog.adapter.fileretainedposition`

Linux seulement ; voir [la position retenue](../retained-position.md).

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `FileRetainedPosition` | `load`, `initialize`, `save` rendent `std::expected` ; un fichier absent ou abîmé n'est jamais une position vide ; après un échec d'écriture, recharger | appels concurrents sérialisés ; verrou consultatif entre processus | magasin du lecteur, hors de l'autorité du rédacteur |
| `RetainedSnapshot`, `RetainedFileIssue`, `RetainedFileError` | Génération pour refuser un lecteur périmé | — | valeurs |

### `mddlog.adapter.fileanchorauthority`

Linux seulement.

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `FileAnchorAuthority` | `initialize` explicite ; `open` refuse un état absent ou invalide ; après un échec d'écriture, tout répond indisponible jusqu'à réouverture | appels concurrents sérialisés | verrou exclusif sur la vie de l'objet ; écrit avant d'acquitter ; 4096 flux |
| `WitnessStoreConfig`, `WitnessStoreIssue`, `WitnessStoreError` | Résultats observables | — | valeurs |

### `mddlog.adapter.unixanchorprovider`

Linux seulement ; voir [le témoin indépendant](../independent-witness.md).

| Type | Résultats et refus | Threads | Durée de vie, allocation |
| --- | --- | --- | --- |
| `UnixAnchorProvider` | Toute absence de réponse vaut `ProviderUnavailable` ; une mutation a pu être enregistrée : réconcilier ; `lastError` distingue la cause | appels concurrents permis | une connexion et une échéance par appel |
| `UnixWitnessService` | `serveOnce` rend `true` après une connexion, `false` à l'échéance d'attente | un consommateur | emprunte l'autorité ; ne supprime aucun socket existant ; la persistance est synchrone |
| `UnixWitnessConfig`, `WitnessPermission`, `WitnessServiceConfig`, `WitnessIssue`, `WitnessError` | Droits exacts par UID et flux | — | valeurs |

## Revue des conventions

Revue du 2026-12-17, sur les noms promis.

| Constat | Proposition |
| --- | --- |
| Constructions en `create` (service, sink persistant, supports, témoin) et `open`/`initialize` pour les états qu'un administrateur enrôle | Conserver : la différence porte un sens |
| Erreurs nommées `…Error` avec un `issue`, sauf `StorageConfigError` qui est une énumération | Conserver ; à connaître |
| `addRing` rend un résultat sur `AuditSinkAdapter` et `AuditService`, rien sur `TransportConsumer`, et lève sur `RingSinkAdapter` | Réserve 1 |
| Accesseurs préfixés `get` sur `Sink` (`getName`, `getMinLevel`, `getStatistics`) et `getVersion`, sans préfixe ailleurs | Réserve 2 |
| `flush()` sans résultat à côté de `flushChecked()` | Conserver pour compatibilité ; préférer `flushChecked()` |

## Réserves à accepter avant le gel

1. `TransportConsumer::addRing` n'a aucun refus observable : un anneau enregistré deux fois a deux
   consommateurs logiques. Changer le type de retour est compatible avec les appels existants.
2. L'hétérogénéité des préfixes d'accesseurs est conservée ; la corriger casserait la source.
3. Aucun WCET, débit ou plafond d'allocation n'est promis pour les adaptateurs.

Aucune acceptation de ces réserves n'est encore enregistrée.
