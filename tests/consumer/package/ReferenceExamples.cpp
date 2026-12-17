/**
 * @brief Compiled usual cases quoted by docs/api/reference.md (#172).
 *
 * Each `// [example:NAME]` ... `// [/example:NAME]` region is quoted verbatim by the reference;
 * scripts/check-compatibility.py fails when the two drift apart.
 */
import std;
import mddlog;
import mddlog.log;
import mddlog.adapter.auditservice;
import mddlog.core.governedbinding;

namespace {

// [example:diagnostic]
[[nodiscard]] bool usualDiagnostic() {
    mddlog::Log::initialize("pump", /*enableColors=*/false, /*asyncLogging=*/false);
    mddlog::Log::info("System ready", "pump");
    const bool flushed = mddlog::Log::flushChecked().status == mddlog::DiagnosticStatus::Success;
    mddlog::Log::shutdown();
    return flushed;
}
// [/example:diagnostic]

// [example:governed]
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
// [/example:governed]

// [example:audit]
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
// [/example:audit]

}  // namespace

// NOLINTNEXTLINE(bugprone-exception-escape): an unexpected exception terminates the example as a failure.
int main() {
    if (!usualDiagnostic())
        return 1;
    if (!usualGoverned())
        return 2;
    if (!usualAudit())
        return 3;
    return 0;
}
