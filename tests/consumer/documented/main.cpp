/** @brief Program built by every documented path (#176): one admitted diagnostic. */
import std;
import mddlog;

int main() {
    mddlog::SimpleLogger logger("application", false);
    return logger.tryLog(mddlog::LogLevel::Info, "Ready") == mddlog::DiagnosticStatus::Success ? 0 : 1;
}
