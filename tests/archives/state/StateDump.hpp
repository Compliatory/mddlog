/** @brief What a reader understands of the archived state, as text (#174). Include after the imports.
 * The producing release writes this text; a later release must decode the same bytes into the same text. */
#pragma once

namespace state_dump {

using namespace mddlog::adapter;

inline std::string hex(std::span<const std::uint8_t> bytes) {
    std::string out;
    for (const auto byte : bytes)
        out += std::format("{:02x}", byte);
    return out;
}

inline std::string time(const mddlog::core::RawTime& value) {
    const bool available = value.availability() != mddlog::core::TimeAvailability::Unavailable;
    return std::format("{}:{}", static_cast<int>(value.availability()), available ? value.value().time_since_epoch().count() : 0);
}

inline std::string anchor(const Anchor& value) {
    return std::format("{} format={} canonical={} position={} digest={} provider={} counter={} accepted={}",
                       value.streamId,
                       value.anchorFormat,
                       value.canonicalVersion,
                       value.position,
                       hex(value.digest),
                       value.providerId,
                       value.counter,
                       time(value.acceptedTime));
}

inline std::string listing(const ProviderListing& value) {
    std::string out = std::format("provider={} head={}\n", value.providerId, value.head);
    for (const auto& entry : value.entries) {
        if (const auto* retired = std::get_if<Retirement>(&entry))
            out += std::format("retired {} retirement={} at={}\n", anchor(retired->finalAnchor), retired->counter, time(retired->retiredTime));
        else
            out += std::format("active {}\n", anchor(std::get<Anchor>(entry)));
    }
    return out;
}

inline std::string retained(const RetainedPosition& value) {
    std::string out;
    for (const auto& [provider, head] : value.allHeads())
        out += std::format("head {}={}\n", provider, head);
    for (const auto& [id, held] : value.allAnchors())
        out += std::format("anchor {} position={} counter={} retired={} digest={}\n", id, held.position, held.counter, held.retired, hex(held.digest));
    return out;
}

/** @brief The evidence package's fields and the verdicts a verifier reaches from them alone. */
inline std::string evidence(const AuditEvidence& value) {
    std::string out = std::format("source={} provenance={}\n", value.source, value.providerProvenance);
    if (value.provider)
        out += listing(*value.provider);
    out += retained(value.retained);
    for (const auto& segment : value.segments)
        out += std::format("segment {} size={} sha256={}\n", segment.reference, segment.bytes.size(), hex(sha256(segment.bytes)));
    EvidenceMedium   medium(value);
    EvidenceProvider provider(value.provider);
    auto             position = value.retained;
    LogVerifier      verifier(medium, provider, position, value.verification);
    const auto       report = verifier.verify();
    const auto       line   = [&](const StreamReport& stream) {
        out += std::format("verdict {} {} cause={} first={} last={} anchored={}\n",
                           stream.streamId,
                           static_cast<int>(stream.verdict),
                           static_cast<int>(stream.cause),
                           stream.firstRetained,
                           stream.lastPresent,
                           stream.anchoredThrough.value_or(0));
    };
    for (const auto& stream : report.streams)
        line(stream.report);
    for (const auto& stream : report.unlisted)
        line(stream);
    out += std::format("resource={} unreadable={}\n", std::to_underlying(report.resourceIssue), report.mediumUnreadable);
    return out;
}

}  // namespace state_dump
