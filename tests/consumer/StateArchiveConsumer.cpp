/** @brief Reads the durable state written by a published release and refuses damaged copies of it (#174).
 * Usage: state_archive ARCHIVE_DIRECTORY. The witness and checkpoint stores are Linux only. */
#include <cstdlib>

import std;
import mddlog.core.auditevent;
import mddlog.adapter.auditevidence;
import mddlog.adapter.auditlogverifier;
#ifdef MDDLOG_STATE_FILE_ADAPTERS
import mddlog.adapter.fileanchorauthority;
import mddlog.adapter.fileretainedposition;
#endif

#include "StateDump.hpp"

namespace {

using namespace mddlog::adapter;
using Bytes = std::vector<std::uint8_t>;

int failures = 0;  // NOLINT(cppcoreguidelines-avoid-non-const-global-variables): the program's verdict

void check(bool condition, std::string_view what) {
    if (!condition) {
        std::println(std::cerr, "FAILED: {}", what);
        ++failures;
    }
}

[[nodiscard]] Bytes slurp(const std::filesystem::path& path) {
    std::ifstream file(path, std::ios::binary);
    if (!file)
        throw std::runtime_error("cannot read " + path.string());
    Bytes out;
    for (char byte = 0; file.get(byte);)
        out.push_back(static_cast<std::uint8_t>(byte));
    return out;
}

/** @brief The text of one "[name...]" section of expected.txt. */
[[nodiscard]] std::string section(const std::filesystem::path& file, std::string_view name) {
    std::ifstream input(file);
    std::string   out;
    bool          inside = false;
    for (std::string line; std::getline(input, line);) {
        if (line.starts_with('['))
            inside = line.starts_with(std::format("[{}", name));
        else if (inside)
            out += line + '\n';
    }
    return out;
}

/** @brief The first value written after `key` in expected.txt: each release names its own identities. */
[[nodiscard]] std::string recorded(const std::filesystem::path& file, std::string_view key) {
    std::ifstream input(file);
    for (std::string line; std::getline(input, line);)
        if (const auto at = line.find(key); at != std::string::npos) {
            const auto from = at + key.size();
            return line.substr(from, line.find_first_of(" ]", from) - from);
        }
    throw std::runtime_error(std::format("{} is missing from {}", key, file.string()));
}

/** @brief Replace a little-endian version field and reseal the trailing SHA-256, as a newer writer would. */
[[nodiscard]] Bytes withVersion(Bytes bytes, std::size_t offset, std::uint8_t version) {
    bytes.at(offset) = version;
    bytes.resize(bytes.size() - sha256DigestSize);
    const auto digest = sha256(bytes);
    bytes.insert(bytes.end(), digest.begin(), digest.end());
    return bytes;
}

/** @brief A version no writer has reached: formats advance by one, so archives of later releases stay below it. */
constexpr std::uint8_t unknownVersion = 255;

/** @brief Truncations and a single altered byte, none resealed. */
[[nodiscard]] std::vector<Bytes> damaged(const Bytes& original) {
    auto shortened = original;
    shortened.pop_back();
    auto halved = original;
    halved.resize(original.size() / 2);
    auto altered                  = original;
    altered[original.size() / 2] ^= 1U;
    return {shortened, halved, altered, {}};
}

void evidencePackage(const std::filesystem::path& archive) {
    const auto original = slurp(archive / "evidence.bin");
    check(state_dump::evidence(decodeAuditEvidence(original)) == section(archive / "expected.txt", "evidence"), "evidence package reading");
    const auto refused = [](const Bytes& bytes, std::string_view reason) {
        try {
            (void)decodeAuditEvidence(bytes);
        } catch (const std::invalid_argument& error) {
            return std::string_view{error.what()}.contains(reason);
        }
        return false;
    };
    constexpr std::size_t position = 8;
    check(refused(withVersion(original, position, unknownVersion), "unsupported evidence version"), "unknown evidence version refused");
    for (const auto& bytes : damaged(original))
        check(refused(bytes, ""), "damaged evidence package refused");
}

#ifdef MDDLOG_STATE_FILE_ADAPTERS
/** @brief A private copy: the stores refuse files that others may read, and never see the original. */
void install(const std::filesystem::path& directory, std::string_view name, const Bytes& bytes) {
    std::filesystem::create_directories(directory);
    std::filesystem::permissions(directory, std::filesystem::perms::owner_all);
    const auto path = directory / name;
    {
        std::ofstream file(path, std::ios::binary | std::ios::trunc);
        for (const auto byte : bytes)
            file.put(static_cast<char>(byte));
    }
    std::filesystem::permissions(path, std::filesystem::perms::owner_read | std::filesystem::perms::owner_write);
}

void witnessState(const std::filesystem::path& archive, const std::filesystem::path& work) {
    const auto original  = slurp(archive / "witness.bin");
    const auto directory = work / "witness";
    const auto identity  = recorded(archive / "expected.txt", "provider=");
    const auto open      = [&] {
        return FileAnchorAuthority::open({.directory = directory, .providerId = identity});
    };
    install(directory, "witness.bin", original);
    {
        auto authority = open();
        check(authority.has_value(), "witness state opens");
        if (authority)
            check(state_dump::listing(std::get<ProviderListing>((*authority)->streams())) == section(archive / "expected.txt", "witness"),
                  "witness state reading");
    }
    check(slurp(directory / "witness.bin") == original, "reading leaves the witness state unchanged");
    // The version follows the length-prefixed "mddlog-witness" tag.
    constexpr std::size_t position = 22;
    auto                  bad      = damaged(original);
    bad.push_back(withVersion(original, position, unknownVersion));
    for (const auto& bytes : bad) {
        install(directory, "witness.bin", bytes);
        const auto authority = open();
        check(!authority && authority.error().issue == WitnessStoreIssue::Invalid, "damaged or unknown witness state refused");
        check(slurp(directory / "witness.bin") == bytes, "a refusal leaves the witness state unchanged");
    }
}

void checkpoint(const std::filesystem::path& archive, const std::filesystem::path& work) {
    const auto original  = slurp(archive / "retained.bin");
    const auto directory = work / "reader";
    install(directory, "retained.bin", original);
    FileRetainedPosition store{directory, recorded(archive / "expected.txt", "provider=")};
    const auto           loaded = store.load();
    check(loaded && std::to_string(loaded->generation) == recorded(archive / "expected.txt", "[retained generation=")
              && state_dump::retained(loaded->position) == section(archive / "expected.txt", "retained"),
          "retained position reading");
    constexpr std::size_t position = 8;
    install(directory, "retained.bin", withVersion(original, position, unknownVersion));
    const auto unknown = store.load();
    check(!unknown && unknown.error().issue == RetainedFileIssue::UnsupportedVersion, "unknown checkpoint version refused");
    for (const auto& bytes : damaged(original)) {
        install(directory, "retained.bin", bytes);
        const auto refused = store.load();
        check(!refused && refused.error().issue == RetainedFileIssue::Invalid, "damaged checkpoint refused");
        check(slurp(directory / "retained.bin") == bytes, "a refusal leaves the checkpoint unchanged");
    }
}
#endif

}  // namespace

// NOLINTNEXTLINE(bugprone-exception-escape): an unreadable archive terminates the test as a failure.
int main(int argc, char** argv) {
    if (argc != 2)
        return 2;
    const std::filesystem::path archive(argv[1]);  // NOLINT(cppcoreguidelines-pro-bounds-pointer-arithmetic): argc is checked above
    evidencePackage(archive);
#ifdef MDDLOG_STATE_FILE_ADAPTERS
    std::string pattern = (std::filesystem::temp_directory_path() / "mddlog-state-XXXXXX").string();
    if (::mkdtemp(pattern.data()) == nullptr)
        return 1;
    witnessState(archive, pattern);
    checkpoint(archive, pattern);
    std::filesystem::remove_all(pattern);
#endif
    return failures == 0 ? 0 : 1;
}
