/**
 * @brief Compiled examples of README.md (#176). Each region is quoted verbatim by the README;
 * scripts/check-examples.py fails when the two drift apart.
 */
import std;
import mddlog.adapter.auditdrain;
import mddlog.adapter.auditlogverifier;
import mddlog.adapter.auditstore;
import mddlog.core.auditbinding;

using namespace mddlog::adapter;
using namespace mddlog::core;

namespace {

// [example:admit]
[[nodiscard]] int admitShutdown(AuditRing<64>& audit) {
    const auto description = AuditDescription::create({
        .category = AuditCategory::RiskControl,
        .action   = "EMERGENCY_SHUTDOWN",
        .riskRef  = "RISK_17",
    });
    const auto context     = AuditContext::create({
            .actor         = "operator_42",
            .target        = "pump_7",
            .correlationId = "device_789:boot_42:input:41",
    });
    if (!description || !context) {
        return 1;  // Traiter les identifiants refusés avant toute émission.
    }
    AuditBinding events(audit, *description, *context);

    const auto result = events.record(AuditPhase::Requested, RawTime::unavailable(), {.detail = "Shutdown requested", .sourceSequence = 41});
    if (!result.wasAdmitted()) {
        return 2;  // Appliquer la politique de refus de l’hôte ; consulter result.refusal().
    }
    return 0;
}
// [/example:admit]

// [example:persist]
[[nodiscard]] int persistAndVerify(AuditRing<64>& audit) {
    // Doubles de test : un dispositif implémente StorageMedium et AnchorProvider (hors du journal).
    InMemoryStorageMedium  medium{256};
    InMemoryAnchorProvider provider{"demonstration"};

    StorageConfig config;
    config.segmentSize        = 4096;
    config.segmentCount       = 256;
    config.maxProducerStreams = 4;
    config.ledger             = LedgerConfig{.streamId = "device_789:boot_42:ledger", .time = {}};
    config.provider           = &provider;

    auto sink = PersistingAuditSink::create(medium, std::move(config));
    if (!sink) {
        return 1;  // Configuration refusée : consulter sink.error().
    }

    AuditSinkAdapter adapter;
    if (adapter.addRing(audit) != AuditRingRegistration::Registered) {
        return 2;
    }
    adapter.setSink(*sink);
    (void)adapter.drainOnce();  // sur le thread consommateur
    (void)(*sink)->advanceAnchor("device_789:boot_42:operator");

    RetainedPosition retained;  // conservée par le lecteur, hors de l'appareil
    LogVerifier      verifier{medium, provider, retained};
    const LogReport  report = verifier.verify();
    return report.find("device_789:boot_42:operator") != nullptr ? 0 : 3;
}
// [/example:persist]

}  // namespace

// NOLINTNEXTLINE(bugprone-exception-escape): an unexpected exception terminates the example as a failure.
int main() {
    AuditRing<64> audit{"device_789:boot_42:operator"};
    if (const int admitted = admitShutdown(audit); admitted != 0)
        return admitted;
    const int persisted = persistAndVerify(audit);
    return persisted == 0 ? 0 : 10 + persisted;
}
