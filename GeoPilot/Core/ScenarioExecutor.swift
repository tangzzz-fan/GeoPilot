import Foundation

@MainActor
final class ScenarioExecutor {
    private let driver: any ScenarioDriving
    private let now: () -> Date

    init(
        driver: any ScenarioDriving,
        now: @escaping () -> Date = { Date() }
    ) {
        self.driver = driver
        self.now = now
    }

    func run(_ scenario: LocationScenario) async -> ScenarioRunReport {
        let startedAt = now()
        var results = scenario.steps.enumerated().map { index, step in
            ScenarioStepResult(index: index, step: step)
        }
        var overallStatus: ScenarioRunStatus = .completed
        var message: String?
        var needsCleanup = false

        if Task.isCancelled {
            overallStatus = .cancelled
            needsCleanup = true
        } else {
            do {
                try await driver.prepareForScenario()
            } catch {
                if Self.isCancellation(error) {
                    overallStatus = .cancelled
                    needsCleanup = true
                } else {
                    overallStatus = .failed
                    message = error.localizedDescription
                }
            }
        }

        if overallStatus == .completed {
            for index in results.indices {
                if Task.isCancelled {
                    overallStatus = .cancelled
                    needsCleanup = true
                    break
                }

                results[index].startedAt = now()
                do {
                    try await execute(results[index].step)
                    results[index].finishedAt = now()
                    results[index].status = .completed
                } catch {
                    results[index].finishedAt = now()
                    if Self.isCancellation(error) || Task.isCancelled {
                        results[index].status = .cancelled
                        overallStatus = .cancelled
                        needsCleanup = true
                    } else {
                        results[index].status = .failed
                        results[index].message = error.localizedDescription
                        overallStatus = .failed
                        message = error.localizedDescription
                    }
                    break
                }
            }

            if overallStatus == .completed, Task.isCancelled {
                overallStatus = .cancelled
                needsCleanup = true
            }
        }

        if needsCleanup {
            do {
                try await driver.stopSimulation()
            } catch {
                message = error.localizedDescription
            }
        }

        let finishedAt = now()
        let coordinate = driver.activeSimulatedCoordinate
        return ScenarioRunReport(
            scenarioName: scenario.name,
            startedAt: startedAt,
            finishedAt: finishedAt,
            status: overallStatus,
            message: message,
            steps: results,
            finalSimulationActive: driver.isSimulationActive,
            finalLatitude: coordinate?.latitude,
            finalLongitude: coordinate?.longitude
        )
    }

    private func execute(_ step: ScenarioStep) async throws {
        switch step {
        case .setLocation(let name, let latitude, let longitude):
            try await driver.setFixedLocation(name: name, latitude: latitude, longitude: longitude)
        case .wait(let seconds):
            try await driver.wait(seconds: seconds)
        case .route(let name, let mode, let speedMPS, let points):
            try await driver.playRoute(
                name: name,
                mode: mode,
                speedMPS: speedMPS,
                points: points
            )
        case .stopSimulation:
            try await driver.stopSimulation()
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError
    }
}
