import Foundation
import CryptoKit

public final class NetworkService: NSObject, URLSessionDelegate {
    public static let shared = NetworkService()

    public private(set) var lastDownloadedHash: String? = nil

    public static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
    
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 90
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 UniSchedule/1.0",
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7"
        ]
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()
    
    private let linkRegex = try? NSRegularExpression(
        pattern: "href=[\"']([^\"']+\\.xlsx)[\"']",
        options: .caseInsensitive
    )
    
    // MARK: - Certificate Handling for rsatu.ru
    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if let host = challenge.protectionSpace.host.lowercased() as String?,
           host.contains("rsatu.ru"),
           let serverTrust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }
    
    // MARK: - Discover Direct Download URL
    public func discoverFileURL(pageURL: String, hint: String) async -> URL? {
        guard let url = URL(string: pageURL) else { return nil }
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) else {
                return nil
            }
            
            let matches = linkRegex?.matches(in: html, range: NSRange(html.startIndex..., in: html)) ?? []
            for match in matches {
                guard let range = Range(match.range(at: 1), in: html) else { continue }
                let href = String(html[range])
                if href.lowercased().contains(hint.lowercased()) {
                    return resolveURL(pageURL: pageURL, link: href)
                }
            }
            
            // If hint didn't match, return first .xlsx if any
            if let firstMatch = matches.first, let range = Range(firstMatch.range(at: 1), in: html) {
                let href = String(html[range])
                return resolveURL(pageURL: pageURL, link: href)
            }
        } catch {
            print("Error discovering file URL: \(error.localizedDescription)")
        }
        return nil
    }
    
    private func resolveURL(pageURL: String, link: String) -> URL? {
        if link.starts(with: "http://") || link.starts(with: "https://") {
            return URL(string: link)
        }
        if let base = URL(string: pageURL), let resolved = URL(string: link, relativeTo: base) {
            return resolved.absoluteURL
        }
        return URL(string: "https://www.rsatu.ru" + (link.starts(with: "/") ? link : "/" + link))
    }
    
    // MARK: - Download File
    @discardableResult
    public func downloadFile(from remoteURL: URL, to destinationURL: URL) async throws -> String? {
        var request = URLRequest(url: remoteURL)
        request.httpMethod = "GET"
        
        let (tempURL, response) = try await session.download(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw NSError(domain: "NetworkService", code: -1, userInfo: [NSLocalizedDescriptionKey: "HTTP статус ошибки при загрузке"])
        }
        
        let data = try Data(contentsOf: tempURL)
        let hash = Self.sha256Hex(of: data)
        self.lastDownloadedHash = hash
        
        let fileManager = FileManager.default
        let dir = destinationURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: dir.path) {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.moveItem(at: tempURL, to: destinationURL)
        return hash
    }
    
    // MARK: - Fetch Main Schedule
    @discardableResult
    public func fetchScheduleFile(cacheURL: URL) async throws -> String? {
        let remoteURL = await discoverFileURL(pageURL: Constants.schedulePageURL, hint: Constants.scheduleFilenameHint)
            ?? URL(string: Constants.scheduleFallbackURL)!
        
        return try await downloadFile(from: remoteURL, to: cacheURL)
    }
    
    // MARK: - Fetch Transfers
    public func fetchTransfersFile(cacheURL: URL) async throws {
        let remoteURL = await discoverFileURL(pageURL: Constants.transfersPageURL, hint: Constants.transfersFilenameHint)
            ?? URL(string: Constants.transfersFallbackURL)!
        
        try await downloadFile(from: remoteURL, to: cacheURL)
    }

    // MARK: - Session Exams Discovery & Fetch
    public func extractExamURLs(from html: String) -> (fulltime: URL?, parttime: URL?) {
        let matches = linkRegex?.matches(in: html, range: NSRange(html.startIndex..., in: html)) ?? []
        var fulltime: URL? = nil
        var parttime: URL? = nil
        var firstNonFzo: URL? = nil

        for match in matches {
            guard let range = Range(match.range(at: 1), in: html) else { continue }
            let href = String(html[range])
            guard let resolved = resolveURL(pageURL: Constants.sessionPageURL, link: href) else { continue }
            let lower = href.lowercased()

            if lower.contains("fzo") || lower.contains("zaoch") {
                if parttime == nil {
                    parttime = resolved
                }
            } else {
                if firstNonFzo == nil {
                    firstNonFzo = resolved
                }
                if fulltime == nil && (lower.contains("sess") || lower.contains("ekzam") || lower.contains("exam")) {
                    fulltime = resolved
                }
            }
        }

        return (fulltime ?? firstNonFzo, parttime)
    }

    public func discoverExamURLs() async -> (fulltime: URL?, parttime: URL?) {
        guard let url = URL(string: Constants.sessionPageURL) else { return (nil, nil) }
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) else {
                return (nil, nil)
            }
            return extractExamURLs(from: html)
        } catch {
            print("Error discovering exam URLs: \(error.localizedDescription)")
            return (nil, nil)
        }
    }

    public func fetchExamsFiles(
        fulltimeCacheURL: URL,
        parttimeCacheURL: URL
    ) async -> (fulltime: URL?, parttime: URL?) {
        let discovered = await discoverExamURLs()
        let fulltimeURL = discovered.fulltime ?? URL(string: Constants.examsFulltimeFallbackURL)!
        let parttimeURL = discovered.parttime ?? URL(string: Constants.examsParttimeFallbackURL)!

        var downloadedFulltime: URL? = nil
        do {
            try await downloadFile(from: fulltimeURL, to: fulltimeCacheURL)
            downloadedFulltime = fulltimeCacheURL
        } catch {
            print("Fulltime exams fetch failed: \(error.localizedDescription)")
        }

        var downloadedParttime: URL? = nil
        do {
            try await downloadFile(from: parttimeURL, to: parttimeCacheURL)
            downloadedParttime = parttimeCacheURL
        } catch {
            print("Parttime exams fetch failed: \(error.localizedDescription)")
        }

        return (downloadedFulltime, downloadedParttime)
    }
}
