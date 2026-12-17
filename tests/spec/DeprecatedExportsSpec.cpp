/**
 * @brief The umbrella exports deprecated by #171 still give the results of the originals.
 *
 * The unqualified calls after `using namespace mddlog::adapter` are the control: they were legal
 * before the deprecation and must not become ambiguous.
 */
import std;
import speclab;
import mddlog;
import mddlog.adapter.auditledger;
import mddlog.adapter.auditlayout;
import mddlog.sinks.console;

#if defined(__GNUC__)
    #pragma GCC diagnostic ignored "-Wdeprecated-declarations"
#elif defined(_MSC_VER)
    #pragma warning(disable : 4996)
#endif

namespace {

const speclab::Register deprecatedExportsStillWork{
    "Deprecated umbrella exports still answer like the originals",
    "api",
    [] {
        return speclab::Test("deprecated-exports")
            .Then("qualified and unqualified calls agree",
                  [] {
                      speclab::core::Checks                 checks;
                      constexpr std::array<std::uint8_t, 3> bytes{1, 2, 3};
                      checks.expect(mddlog::crc32c(bytes) == mddlog::adapter::crc32c(bytes), "crc32c");
                      // Taking the address needs the target type, as the migration guide says.
                      std::uint32_t (*checksum)(std::span<const std::uint8_t>, std::uint32_t) noexcept = &mddlog::crc32c;
                      checks.expect(checksum(bytes, 0) == mddlog::adapter::crc32c(bytes), "typed function pointer");
                      checks.expect(mddlog::getResetColorCode() == mddlog::sinks::getResetColorCode(), "reset colour");
                      checks.expect(mddlog::getColorCode(mddlog::LogLevel::Error) == mddlog::sinks::getColorCode(mddlog::LogLevel::Error), "level colour");
                      checks.expect(mddlog::scanSegment(bytes).status == mddlog::SegmentStatus::NoValidPreamble, "segment scan");
                      {
                          using namespace mddlog;
                          using namespace mddlog::adapter;
                          const auto kind = ledgerKindOf("not-a-ledger-action");
                          checks.expect(!kind.has_value(), "unqualified call");
                          const SegmentScan scan = scanSegment(bytes);
                          checks.expect(scan.records.empty(), "unqualified alias");
                      }
                      checks.raise();
                  })
            .Execute();
    }};

}  // namespace
