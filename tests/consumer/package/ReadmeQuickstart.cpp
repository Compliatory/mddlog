// First block of README.md, quoted verbatim (#176).
// NOLINTBEGIN(bugprone-exception-escape): a README quick start, not a shipped program.
// [example:quickstart]
import std;
import mddlog;

int main() {
    // Configuration au point de composition de l’application.
    mddlog::SimpleLogger destination("pump", false);
    destination.addSink(mddlog::createConsoleSink());
    const auto context = mddlog::DiagnosticContext::create({.component = "pump", .operationId = "prime", .correlationId = "call-7"});
    if (!context)
        return 1;  // Traiter le refus de construction avant de créer la liaison.
    mddlog::DiagnosticBinding logger(destination, *context);

    // Dans le code métier : le contexte n’est plus répété.
    logger.info("Pompe prête");
    logger.error("Occlusion détectée sur la voie A");
    logger.debugLazy([] {
        return std::format("state={}", 42);
    });
}
// [/example:quickstart]
// NOLINTEND(bugprone-exception-escape)
