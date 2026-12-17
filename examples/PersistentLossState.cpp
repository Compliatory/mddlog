/**
 * @brief The host keeps the audit loss state across starts; mddlog does not (#122, #177).
 *
 * usage: persistent_loss_state STATE_FILE [--acknowledge] [--interrupt | --overflow]
 *
 * A session writes "open" before admitting anything and "clean" only after an orderly stop that
 * handed off and confirmed every admitted event. Any other state found at start requires an explicit
 * acknowledgement. `save` uses the standard streams for portability: a device replaces it with its
 * platform's durable write (write, synchronize the file, rename, synchronize the directory).
 */
import std;
import mddlog.adapter.auditservice;
import mddlog.core.auditbinding;

namespace {

// [example:loss-state]
enum class PreviousSession : std::uint8_t { None, Clean, Unfinished };

PreviousSession load(const std::filesystem::path& file) {
    std::error_code error;
    const bool      present = std::filesystem::exists(file, error);
    if (!present && !error)
        return PreviousSession::None;
    // Only an absent file is a first start. The whole file must be the "clean" line written by save():
    // anything else, a partial or failed read included, is unfinished.
    constexpr std::string_view            expected = "clean\n";
    std::ifstream                         input(file);
    std::array<char, expected.size() + 1> content{};
    input.read(content.data(), content.size());
    const auto length = static_cast<std::size_t>(input.gcount());
    const bool whole  = input.eof() && !input.bad();
    return whole && std::string_view{content.data(), length} == expected ? PreviousSession::Clean : PreviousSession::Unfinished;
}

bool save(const std::filesystem::path& file, std::string_view state) {
    std::ofstream output(file, std::ios::trunc);
    output << state << '\n';
    output.close();
    return !output.fail();
}

bool finishedWithoutLoss(const mddlog::adapter::AuditServiceStop& stopped, std::uint64_t refusedByHost) {
    return stopped.closed && refusedByHost == 0 && stopped.health.delivery.reportedLosses == 0 && stopped.health.delivery.pendingInRings == 0
           && stopped.health.unconfirmed == 0;
}
// [/example:loss-state]

}  // namespace

// NOLINTNEXTLINE(bugprone-exception-escape): unexpected allocation failure terminates this demonstration.
int main(int argc, const char* argv[]) {
    using namespace mddlog::adapter;
    using namespace std::chrono_literals;
    const std::span arguments{argv, static_cast<std::size_t>(argc)};
    if (arguments.size() < 2)
        return 2;
    const std::filesystem::path state{arguments[1]};
    const auto                  given = [&](std::string_view option) {
        return std::ranges::any_of(arguments.subspan(2), [&](const char* argument) {
            return std::string_view{argument} == option;
        });
    };
    if (load(state) == PreviousSession::Unfinished && !given("--acknowledge")) {
        std::println("previous audit session did not finish cleanly: acknowledge before acting");
        return 3;
    }
    if (!save(state, "open"))
        return 1;

    InMemoryStorageMedium      medium{16};
    mddlog::core::AuditRing<2> ring{"pump/demo-boot"};
    StorageConfig              storage;
    storage.segmentSize        = 8192;
    storage.segmentCount       = 16;
    storage.maxProducerStreams = 1;
    storage.sync               = {.recordBound = 2, .ageBound = 10ms};
    auto service               = AuditService::create(medium, {.storage = storage});
    if (!service || (*service)->addRing(ring) != AuditServiceRegistration::Registered)
        return 1;
    const auto description = mddlog::core::AuditDescription::create({.action = "pump.start"});
    const auto context     = mddlog::core::AuditContext::create({.target = "pump/motor"});
    if (!description || !context)
        return 1;
    mddlog::core::AuditBinding audit{ring, *description, *context};

    std::uint64_t refused = 0;
    // --overflow fills the two-event ring without polling, so that one admission is refused.
    for (int index = 0; index < (given("--overflow") ? 3 : 1); ++index)
        if (!audit.record(mddlog::core::AuditPhase::Requested, mddlog::core::RawTime::unavailable()).wasAdmitted())
            ++refused;
    if (given("--interrupt"))
        return 0;  // stands for a killed process: the state stays "open"

    const auto stopped = (*service)->stop(AuditStopOptions{.maxDrainPasses = 4, .timeBudget = 100ms});
    const bool clean   = finishedWithoutLoss(stopped, refused);
    if (!save(state, clean ? "clean" : "lost"))
        return 1;
    return clean ? 0 : 4;
}
