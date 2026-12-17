/** @brief Rebuild with mddlog v0.4.0 to regenerate the original durable state archive (#174).
 * Usage: generate_state OUTPUT_DIRECTORY. Acceptance times come from the authority's clock. */
#include <cstdlib>

import std;
import mddlog.core.auditevent;
import mddlog.adapter.auditstore;
import mddlog.adapter.auditevidence;
import mddlog.adapter.auditlogverifier;
import mddlog.adapter.fileanchorauthority;
import mddlog.adapter.fileretainedposition;

#include "StateDump.hpp"

int main(int argc, char** argv) {
    using namespace mddlog::adapter;
    if (argc != 2)
        return 2;
    const std::filesystem::path output(argv[1]);
    const auto                  witness = output / "work" / "witness";
    const auto                  reader  = output / "work" / "reader";
    for (const auto& path : {witness, reader}) {
        std::filesystem::create_directories(path);
        std::filesystem::permissions(path, std::filesystem::perms::owner_all);
    }
    if (!FileAnchorAuthority::initialize({.directory = witness, .providerId = "v04-witness"}))
        return 1;
    auto authority = FileAnchorAuthority::open({.directory = witness, .providerId = "v04-witness"});
    if (!authority)
        return 1;

    InMemoryStorageMedium medium{16, true};
    StorageConfig         config;
    config.segmentSize        = 2048;
    config.segmentCount       = 16;
    config.maxProducerStreams = 1;
    config.sync.recordBound   = 1;
    config.provider           = authority->get();
    config.ledger             = LedgerConfig{.streamId = "v04/ledger", .time = {}};
    const auto sink           = PersistingAuditSink::create(medium, config);
    if (!sink)
        return 1;
    for (std::uint64_t sequence = 1; sequence <= 3; ++sequence) {
        mddlog::core::AuditEvent event;
        if (!event
                 .assign({.time   = mddlog::core::RawTime::doubtful(std::chrono::sys_time<std::chrono::nanoseconds>{std::chrono::nanoseconds{1'000'000'000}}),
                          .action = "archive.v04",
                          .target = "external-consumer",
                          .detail = "original v0.4 state",
                          .monotonicTime = std::chrono::nanoseconds{static_cast<std::int64_t>(sequence)}},
                         "v04/producer",
                         sequence)
                 .wasAdmitted()
            || !(*sink)->accept(event))
            return 1;
    }
    (*sink)->close();

    const auto position = [](const ProviderListing& listing) {
        RetainedPosition out;
        out.raiseHead(listing.providerId, listing.head);
        for (const auto& entry : listing.entries) {
            const auto* retired = std::get_if<Retirement>(&entry);
            const auto& held    = retired != nullptr ? retired->finalAnchor : std::get<Anchor>(entry);
            out.raiseAnchor(held.streamId,
                            {.position = held.position,
                             .digest   = held.digest,
                             .counter  = retired != nullptr ? retired->counter : held.counter,
                             .retired  = retired != nullptr});
        }
        return out;
    };
    auto evidence               = captureAuditEvidence(medium, "archive.v0.4.0");
    evidence.provider           = std::get<ProviderListing>((*authority)->streams());
    evidence.providerProvenance = "archive-generator";
    evidence.retained           = position(*evidence.provider);

    // A retirement after the capture: the durable state and the checkpoint carry both entry kinds.
    if (!std::holds_alternative<AnchorStamp>((*authority)->advance(makeAnchorClaim("v04/retired", 7, chainInitialValue)))
        || !std::holds_alternative<AnchorStamp>((*authority)->retire("v04/retired", 7)))
        return 1;
    const auto           final = std::get<ProviderListing>((*authority)->streams());
    FileRetainedPosition checkpoint{reader, "v04-witness"};
    if (!checkpoint.initialize(position(final)) || !checkpoint.save(position(final), 1))
        return 1;

    const auto bytes = encodeAuditEvidence(evidence);
    {
        std::ofstream file(output / "evidence.bin", std::ios::binary);
        for (const auto byte : bytes)
            file.put(static_cast<char>(byte));
    }
    std::filesystem::copy_file(witness / "witness.bin", output / "witness.bin", std::filesystem::copy_options::overwrite_existing);
    std::filesystem::copy_file(reader / "retained.bin", output / "retained.bin", std::filesystem::copy_options::overwrite_existing);
    std::filesystem::remove_all(output / "work");

    std::ofstream(output / "expected.txt") << "[witness]\n"
                                           << state_dump::listing(final) << "[retained generation=2]\n"
                                           << state_dump::retained(position(final)) << "[evidence]\n"
                                           << state_dump::evidence(decodeAuditEvidence(bytes));
    return 0;
}
