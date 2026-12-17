/** @brief A host override of the Linux system-call seam, built with the file_storage component (#173). */
#include <cstdlib>

import std;
import mddlog.adapter.filestoragemedium;

namespace {

using mddlog::adapter::FileStorageCalls;

class HostCalls final : public FileStorageCalls {
public:
    std::ptrdiff_t write(int descriptor, std::span<const std::uint8_t> bytes) override {
        ++writes;
        return FileStorageCalls::write(descriptor, bytes);
    }
    std::ptrdiff_t read(int descriptor, std::span<std::uint8_t> bytes, std::uint64_t offset) override {
        return FileStorageCalls::read(descriptor, bytes, offset);
    }
    int sync(int descriptor) override {
        return FileStorageCalls::sync(descriptor);
    }
    std::ptrdiff_t writeMetadata(int descriptor, std::span<const char> bytes) override {
        return FileStorageCalls::writeMetadata(descriptor, bytes);
    }
    std::ptrdiff_t readMetadata(int descriptor, std::span<char> bytes, std::uint64_t offset) override {
        return FileStorageCalls::readMetadata(descriptor, bytes, offset);
    }
    int syncMetadata(int descriptor) override {
        return FileStorageCalls::syncMetadata(descriptor);
    }
    int replaceMetadata(int directory, const char* temporary, const char* destination) override {
        return FileStorageCalls::replaceMetadata(directory, temporary, destination);
    }
    std::size_t writes = 0;
};

}  // namespace

int main() {
    using namespace mddlog::adapter;
    std::string pattern = (std::filesystem::temp_directory_path() / "mddlog-host-calls-XXXXXX").string();
    if (::mkdtemp(pattern.data()) == nullptr)
        return 1;
    const std::filesystem::path path(pattern);
    int                         result = 0;
    {
        HostCalls calls;
        auto      made = FileStorageMedium::create({.directory = path, .maxSegments = 1, .maxSegmentBytes = 128, .maxReadBytes = 128}, &calls);
        const std::array<std::uint8_t, 3> bytes{1, 2, 3};
        if (!made || (*made)->open({.bytes = bytes}).status != OpenStatus::Opened || calls.writes == 0)
            result = 2;
    }
    std::filesystem::remove_all(path);
    return result;
}
