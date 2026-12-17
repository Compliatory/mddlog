/**
 * @brief The exact types of the promised operations (#173).
 *
 * A consumer that only calls a function keeps compiling when a defaulted parameter is added or a
 * return type becomes convertible; a consumer that takes its address does not. These conversions
 * pin the types a released consumer may depend on. Aggregate option structures are pinned by the
 * designated initializers of the other consumer programs.
 */
import std;
import mddlog;
import mddlog.log;
import mddlog.adapter.auditservice;

namespace {

using mddlog::LogLevel;
using Flush   = mddlog::DiagnosticFlushResult;
using Status  = mddlog::DiagnosticStatus;
using Caller  = const std::source_location&;
using Text    = std::string_view;
using Logger  = mddlog::SimpleLogger;
using Service = mddlog::adapter::AuditService;
using Storage = mddlog::PersistingAuditSink;

}  // namespace

int main() {
    // clang-format off
    const auto pins = std::tuple{
        static_cast<void (Logger::*)(mddlog::SinkPtr)>(&Logger::addSink),
        static_cast<bool (Logger::*)(mddlog::SinkPtr)>(&Logger::tryAddSink),
        static_cast<void (Logger::*)(Text)>(&Logger::removeSink),
        static_cast<void (Logger::*)()>(&Logger::clearSinks),
        static_cast<void (Logger::*)(LogLevel, Text, Text, Caller)>(&Logger::log),
        static_cast<void (Logger::*)(LogLevel, const mddlog::DiagnosticContext&, Text, Caller)>(&Logger::log),
        static_cast<Status (Logger::*)(LogLevel, Text, Text, Caller)>(&Logger::tryLog),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::trace),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::debug),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::info),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::warn),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::error),
        static_cast<void (Logger::*)(Text, Text, Caller)>(&Logger::fatal),
        static_cast<void (Logger::*)(LogLevel, Text, Text, Text, Text, Text, Caller)>(&Logger::logMedical),
        static_cast<mddlog::AuditWriteResult (Logger::*)(const mddlog::AuditInput&)>(&Logger::logAudit),
        static_cast<void (Logger::*)()>(&Logger::clearAuditRing),
        static_cast<void (Logger::*)()>(&Logger::flush),
        static_cast<Flush (Logger::*)()>(&Logger::flushChecked),
        static_cast<Flush (Logger::*)(std::chrono::milliseconds)>(&Logger::flushFor),
        static_cast<Flush (Logger::*)()>(&Logger::shutdown),
        static_cast<Flush (Logger::*)(std::chrono::milliseconds)>(&Logger::shutdownFor),
        static_cast<void (Logger::*)(bool) noexcept>(&Logger::setEnabled),
        static_cast<void (Logger::*)(LogLevel) noexcept>(&Logger::setMinLevel),
        static_cast<LogLevel (Logger::*)() const noexcept>(&Logger::getMinLevel),

        static_cast<void (*)(Text, bool, bool)>(&mddlog::Log::initialize),
        static_cast<void (*)(Text, mddlog::DiagnosticConfig, bool, bool)>(&mddlog::Log::initializeWithConfig),
        static_cast<void (*)(LogLevel)>(&mddlog::Log::setMinLevel),
        static_cast<void (*)(Text, Text, Caller)>(&mddlog::Log::info),
        static_cast<mddlog::AuditWriteResult (*)(const mddlog::AuditInput&)>(&mddlog::Log::logAudit),
        static_cast<void (*)()>(&mddlog::Log::shutdown),
        static_cast<Flush (*)()>(&mddlog::Log::shutdownChecked),

        static_cast<std::expected<std::unique_ptr<Service>, mddlog::adapter::AuditServiceError> (*)(mddlog::StorageMedium&, mddlog::adapter::AuditServiceConfig)>(&Service::create),
        static_cast<mddlog::AuditDrainResult (Service::*)()>(&Service::poll),
        static_cast<mddlog::adapter::AuditServiceHealth (Service::*)() const>(&Service::health),
        static_cast<mddlog::adapter::AuditServiceStop (Service::*)(std::size_t)>(&Service::stop),
        static_cast<mddlog::adapter::AuditServiceStop (Service::*)(mddlog::adapter::AuditStopOptions)>(&Service::stop),
        static_cast<Storage& (Service::*)() noexcept>(&Service::storageSink),

        static_cast<std::expected<std::shared_ptr<Storage>, mddlog::StorageConfigError> (*)(mddlog::StorageMedium&, mddlog::StorageConfig)>(&Storage::create),
        static_cast<bool (Storage::*)(const mddlog::AuditEvent&)>(&Storage::accept),
        static_cast<void (Storage::*)()>(&Storage::tick),
        static_cast<std::size_t (Storage::*)()>(&Storage::relieve),
        static_cast<void (Storage::*)()>(&Storage::flush),
        static_cast<void (Storage::*)()>(&Storage::close),
        static_cast<bool (Storage::*)(Text)>(&Storage::closeStream),
        static_cast<bool (Storage::*)(Text)>(&Storage::advanceAnchor),
        static_cast<mddlog::RetentionResult (Storage::*)(Text)>(&Storage::trimPrefix),
        static_cast<mddlog::RetentionResult (Storage::*)(Text)>(&Storage::removeStream),
        static_cast<mddlog::StorageHealthSnapshot (Storage::*)() const>(&Storage::health),
        static_cast<std::uint64_t (Storage::*)(Text) const>(&Storage::durablePosition),
        static_cast<std::optional<mddlog::AnchorClaim> (Storage::*)(Text) const>(&Storage::durableClaim),

        static_cast<mddlog::LogReport (mddlog::LogVerifier::*)()>(&mddlog::LogVerifier::verify),
        static_cast<mddlog::SinkPtr (*)(bool, bool)>(&mddlog::createConsoleSink),
        static_cast<Text (*)(LogLevel) noexcept>(&mddlog::toString),
        static_cast<std::optional<LogLevel> (*)(Text) noexcept>(&mddlog::fromString),
        static_cast<bool (*)(LogLevel) noexcept>(&mddlog::isComplianceLevel),
        static_cast<Text (*)() noexcept>(&mddlog::getVersion),
    };
    // clang-format on
    return std::tuple_size_v<decltype(pins)> > 0 ? 0 : 1;
}
