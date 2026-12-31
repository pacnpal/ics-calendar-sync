import FeedState
import Foundation

// MARK: - ICS Fetcher

/// Fetches ICS content from remote URLs with support for authentication
actor ICSFetcher {
    private let logger: Logger
    private let session: URLSession

    /// Configuration for fetch operations
    struct FetchConfig: Sendable {
        var timeout: TimeInterval = 30
        var headers: [String: String] = [:]
        var verifySSL: Bool = true
        var maxRetries: Int = 3
        var retryDelay: TimeInterval = 2

        init() {}
    }

    init(session: URLSession? = nil, logger: Logger = .shared) {
        self.logger = logger
        if let session {
            self.session = session
            return
        }
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    // MARK: - Public API

    /// Fetch ICS content from URL
    func fetch(from url: URL, config: FetchConfig = FetchConfig()) async throws -> String {
        var lastError = ICSError.fetchFailed(networkCode: nil)
        var delay = config.retryDelay

        for attempt in 1...config.maxRetries {
            do {
                logger.debug("Fetching ICS (attempt \(attempt)/\(config.maxRetries))")
                let content = try await performFetch(url: url, config: config)
                return content
            } catch {
                // Foundation errors may include the original or redirected
                // subscription URL in their descriptions and userInfo.
                // Never publish or propagate the raw transport error.
                if let icsError = error as? ICSError {
                    lastError = icsError
                } else {
                    let nsError = error as NSError
                    let code = nsError.domain == NSURLErrorDomain ? nsError.code : nil
                    lastError = .fetchFailed(networkCode: code)
                }
                logger.warning("Fetch attempt \(attempt) failed: \(lastError.localizedDescription)")

                if attempt < config.maxRetries {
                    // Exponential backoff
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    delay *= 2
                }
            }
        }

        throw lastError
    }

    /// Validate that a URL returns valid ICS content
    func validate(url: URL, config: FetchConfig = FetchConfig()) async throws -> ValidationResult {
        let content = try await fetch(from: url, config: config)
        let parser = ICSParser()

        do {
            let events = try await parser.parse(content)
            return ValidationResult(
                isValid: true,
                eventCount: events.count,
                sampleEvents: Array(events.prefix(5)),
                dateRange: calculateDateRange(events)
            )
        } catch {
            return ValidationResult(
                isValid: false,
                eventCount: 0,
                sampleEvents: [],
                dateRange: nil,
                error: error
            )
        }
    }

    /// Result of ICS validation
    struct ValidationResult: Sendable {
        let isValid: Bool
        let eventCount: Int
        let sampleEvents: [ICSEvent]
        let dateRange: DateRange?
        var error: Error?

        struct DateRange: Sendable {
            let earliest: Date
            let latest: Date
        }
    }

    // MARK: - Private Methods

    private func performFetch(url: URL, config: FetchConfig) async throws -> String {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeout

        // Add custom headers
        for (key, value) in config.headers {
            // Expand environment variables in header values
            request.setValue(value.expandingEnvironmentVariables, forHTTPHeaderField: key)
        }

        // Add standard headers
        request.setValue("text/calendar, text/plain;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("ics-calendar-sync/2.1.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ICSError.nonHTTPResponse
        }

        switch httpResponse.statusCode {
        case 200...299:
            break // Success
        case 401, 403:
            throw ICSError.authenticationRequired
        case 404:
            throw ICSError.invalidResponse(404)
        case 429:
            // Rate limited - should trigger retry with backoff
            throw ICSError.invalidResponse(429, message: "Rate limited (429) - too many requests")
        case 503:
            // Service unavailable - should trigger retry
            throw ICSError.invalidResponse(503, message: "Service unavailable (503)")
        case 500...599:
            // Server error - should trigger retry
            throw ICSError.invalidResponse(httpResponse.statusCode, message: "Server error (\(httpResponse.statusCode))")
        default:
            throw ICSError.invalidResponse(httpResponse.statusCode)
        }

        // Check for empty response (critical safety check)
        guard !data.isEmpty else {
            throw ICSError.parseError("Server returned empty response")
        }

        // Try to decode as UTF-8, fall back to Latin-1
        if let content = String(data: data, encoding: .utf8) {
            // Component literals are case-insensitive. Preserve the original
            // response text (including case-sensitive event identifiers and text).
            guard content.range(of: "BEGIN:VCALENDAR", options: .caseInsensitive) != nil ||
                  content.range(of: "BEGIN:VEVENT", options: .caseInsensitive) != nil else {
                logger.warning("Response doesn't look like ICS content (no VCALENDAR/VEVENT header)")
                throw ICSError.parseError("Response is not valid ICS format")
            }
            return content
        } else if let content = String(data: data, encoding: .isoLatin1) {
            logger.warning("ICS content was not UTF-8, decoded as Latin-1")
            return content
        } else {
            throw ICSError.parseError("Unable to decode ICS content")
        }
    }

    private func calculateDateRange(_ events: [ICSEvent]) -> ValidationResult.DateRange? {
        guard !events.isEmpty else { return nil }

        let startDates = events.map { $0.startDate }
        let endDates = events.map { $0.endDate }

        guard let earliest = startDates.min(),
              let latest = endDates.max() else {
            return nil
        }

        return ValidationResult.DateRange(earliest: earliest, latest: latest)
    }
}

// MARK: - Authentication Helper

extension ICSFetcher {
    /// Create fetch config with Bearer token authentication
    static func configWithBearerToken(_ token: String, timeout: TimeInterval = 30) -> FetchConfig {
        var config = FetchConfig()
        config.timeout = timeout
        config.headers["Authorization"] = "Bearer \(token)"
        return config
    }

    /// Create fetch config with Basic authentication
    static func configWithBasicAuth(username: String, password: String, timeout: TimeInterval = 30) -> FetchConfig {
        var config = FetchConfig()
        config.timeout = timeout

        let credentials = "\(username):\(password)"
        if let data = credentials.data(using: .utf8) {
            let encoded = data.base64EncodedString()
            config.headers["Authorization"] = "Basic \(encoded)"
        }

        return config
    }

    /// Create fetch config from environment variables
    static func configFromEnvironment(timeout: TimeInterval = 30) -> FetchConfig {
        var config = FetchConfig()
        config.timeout = timeout

        // Check for bearer token
        if let token = ProcessInfo.processInfo.environment["ICS_AUTH_TOKEN"] {
            config.headers["Authorization"] = "Bearer \(token)"
        }

        // Check for basic auth
        if let username = ProcessInfo.processInfo.environment["ICS_USERNAME"],
           let password = ProcessInfo.processInfo.environment["ICS_PASSWORD"] {
            let credentials = "\(username):\(password)"
            if let data = credentials.data(using: .utf8) {
                config.headers["Authorization"] = "Basic \(data.base64EncodedString())"
            }
        }

        return config
    }
}
