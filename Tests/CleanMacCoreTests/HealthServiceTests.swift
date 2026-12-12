import Foundation
import Testing
@testable import CleanMacCore

@Suite("HealthService Tests")
struct HealthServiceTests {
    @Test("Configures Homebrew offline-friendly env and PATH without duplicates")
    func configuresProcessEnvironment() {
        let env = HealthService.makeProcessEnvironment(base: [
            "PATH": "/usr/bin:/opt/homebrew/bin:/bin"
        ])

        #expect(env["HOMEBREW_NO_AUTO_UPDATE"] == "1")
        #expect(env["HOMEBREW_API_AUTO_UPDATE_SECS"] == "604800")

        let pathComponents = (env["PATH"] ?? "").split(separator: ":").map(String.init)
        #expect(pathComponents.first == "/opt/homebrew/bin")
        #expect(pathComponents.contains("/usr/local/bin"))
        #expect(pathComponents.filter { $0 == "/opt/homebrew/bin" }.count == 1)
    }

    @Test("Preserves explicit user Homebrew environment overrides")
    func preservesExistingHomebrewOverrides() {
        let env = HealthService.makeProcessEnvironment(base: [
            "HOMEBREW_NO_AUTO_UPDATE": "0",
            "HOMEBREW_API_AUTO_UPDATE_SECS": "300"
        ])

        #expect(env["HOMEBREW_NO_AUTO_UPDATE"] == "0")
        #expect(env["HOMEBREW_API_AUTO_UPDATE_SECS"] == "300")
    }

    @Test("Appends helpful network guidance when Homebrew curl exits with code 6")
    func formatsBrewCurlDnsFailure() {
        let stderr = """
        Error: Failure while executing; `/usr/bin/env curl https://formulae.brew.sh/api/internal/packages.arm64_golden_gate.jws.json` exited with 6. Here's the output:
        000
        """

        let formatted = HealthService.formatCommandOutput(stdout: "", stderr: stderr, exitCode: 1)

        #expect(formatted.contains("exited with 6"))
        #expect(formatted.contains("Nota: No se pudo conectar con formulae.brew.sh"))
    }

    @Test("Returns completion summary when command produces no output")
    func formatsEmptyOutput() {
        let formatted = HealthService.formatCommandOutput(stdout: "  \n", stderr: "", exitCode: 0)
        #expect(formatted == "Completado (código 0).")
    }
}
