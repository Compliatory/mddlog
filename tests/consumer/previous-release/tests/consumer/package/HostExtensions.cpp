/**
 * @brief A host implementation of every portable extension interface (#173).
 *
 * `final` classes with `override` on each member: a new pure virtual member, or a changed
 * signature, stops this translation unit from compiling.
 */
import std;
import mddlog;
import mddlog.adapter.auditservice;

namespace {

class HostMedium final : public mddlog::StorageMedium {
public:
    mddlog::OpenAnswer open(const mddlog::SegmentOpening& opening) override {
        ++opened;
        return inner.open(opening);
    }
    mddlog::AppendAnswer append(mddlog::adapter::SegmentRef segment, std::span<const std::uint8_t> bytes) override {
        return inner.append(segment, bytes);
    }
    mddlog::SyncAnswer sync(mddlog::adapter::SegmentRef segment, std::uint64_t offset) override {
        return inner.sync(segment, offset);
    }
    std::optional<std::vector<std::uint8_t>> read(mddlog::adapter::SegmentRef segment, std::uint64_t offset, std::uint64_t length) override {
        return inner.read(segment, offset, length);
    }
    std::optional<std::vector<mddlog::SegmentInfo>> segments() override {
        return inner.segments();
    }
    bool reclaim(mddlog::adapter::SegmentRef segment) override {
        return inner.reclaim(segment);
    }
    std::size_t opened = 0;

private:
    mddlog::InMemoryStorageMedium inner{16};
};

class HostProvider final : public mddlog::AnchorProvider {
public:
    mddlog::AdvanceAnswer advance(const mddlog::AnchorClaim& claim) override {
        ++advanced;
        return inner.advance(claim);
    }
    mddlog::RetireAnswer retire(std::string_view streamId, std::uint64_t position) override {
        return inner.retire(streamId, position);
    }
    mddlog::LatestAnswer latest(std::string_view streamId) override {
        return inner.latest(streamId);
    }
    mddlog::adapter::StreamsAnswer streams() override {
        return inner.streams();
    }
    std::size_t advanced = 0;

private:
    mddlog::InMemoryAnchorProvider inner{"host-provider"};
};

class HostSink final : public mddlog::Sink {
public:
    HostSink() : Sink(mddlog::LogLevel::Info) {}
    void write(const mddlog::LogRecord& /*record*/) override {
        ++written;
        updateStatistics(1, std::chrono::nanoseconds{1});
    }
    void flush() override {
        recordFlush();
    }
    bool shouldLog(mddlog::LogLevel level) const noexcept override {
        return Sink::shouldLog(level);
    }
    std::string_view getName() const noexcept override {
        return "host";
    }
    const mddlog::LogStatistics& getStatistics() const noexcept override {
        return Sink::getStatistics();
    }
    std::size_t written = 0;
};

class HostAuditSink final : public mddlog::AuditSink {
public:
    bool accept(const mddlog::AuditEvent& event) override {
        lastSequence = event.sequence();
        ++accepted;
        return true;
    }
    std::uint64_t lastSequence = 0;
    std::size_t   accepted     = 0;
};

int exerciseDiagnosticSink() {
    const auto           sink = std::make_shared<HostSink>();
    mddlog::SimpleLogger logger("host-extensions", false);
    logger.addSink(sink);
    logger.info("host sink reached");
    if (logger.flushChecked().status != mddlog::DiagnosticStatus::Success || sink->written != 1)
        return 1;
    return 0;
}

int exerciseAudit() {
    const auto description = mddlog::AuditDescription::create({.action = "host.extension"});
    const auto context     = mddlog::AuditContext::create({.target = "host"});
    if (!description || !context)
        return 2;

    mddlog::AuditRing<2>     volatileRing{"host:volatile"};
    mddlog::AuditBinding     observed{volatileRing, *description, *context};
    mddlog::AuditSinkAdapter adapter;
    const auto               hostSink = std::make_shared<HostAuditSink>();
    adapter.setSink(hostSink);
    if (adapter.addRing(volatileRing) != mddlog::AuditRingRegistration::Registered
        || !observed.record(mddlog::AuditPhase::Requested, mddlog::RawTime::unavailable()).wasAdmitted())
        return 3;
    (void)adapter.drainOnce(2, 2);
    if (hostSink->accepted != 1)
        return 4;

    HostMedium            medium;
    HostProvider          provider;
    mddlog::AuditRing<2>  ring{"host:durable"};
    mddlog::StorageConfig storage;
    storage.segmentSize        = 8192;
    storage.segmentCount       = 16;
    storage.maxProducerStreams = 1;
    storage.provider           = &provider;
    storage.sync               = {.recordBound = 1, .ageBound = std::chrono::milliseconds{1}};
    auto service               = mddlog::adapter::AuditService::create(medium, {.storage = storage, .anchorRecordBound = 1});
    if (!service || (*service)->addRing(ring) != mddlog::adapter::AuditServiceRegistration::Registered)
        return 5;
    mddlog::AuditBinding audit{ring, *description, *context};
    if (!audit.record(mddlog::AuditPhase::Executed, mddlog::RawTime::unavailable()).wasAdmitted())
        return 6;
    (void)(*service)->poll();
    const auto stopped = (*service)->stop(4);
    if (!stopped.closed || medium.opened == 0 || provider.advanced == 0)
        return 7;
    return 0;
}

}  // namespace

int main() {
    if (const int failure = exerciseDiagnosticSink(); failure != 0)
        return failure;
    return exerciseAudit();
}
