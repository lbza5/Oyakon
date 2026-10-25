import Foundation

/// A source can return HTTP 200 with HTML/Cloudflare challenges instead of media.
/// Check the actual HLS manifest before presenting AVPlayer (avoids silent black screens).
/// This is not a bypass of DRM or account restrictions.
struct StreamProbe {
    struct Result {
        let stream: Stream
        let detail: String
    }

    enum Failure: LocalizedError {
        case noPlayableStream(String)
        var errorDescription: String? {
            if case .noPlayableStream(let reason) = self { return reason }
            return "No playable video stream was found."
        }
    }

    /// Try multiple qualities simultaneously so a broken host cannot block each
    /// subsequent candidate for 14 seconds. First verified media wins.
    static func firstPlayable(in candidates: [Stream]) async throws -> Result {
        let shortlist = Array(candidates.prefix(3))
        guard !shortlist.isEmpty else {
            throw Failure.noPlayableStream("No video links were returned.")
        }
        let (winner, diagnostics) = await withTaskGroup(
            of: (Int, Bool, String).self,
            returning: (Result?, [String]).self
        ) { group in
            for (index, stream) in shortlist.enumerated() {
                group.addTask {
                    do {
                        return (index, true, try await check(stream))
                    } catch {
                        return (index, false, error.localizedDescription)
                    }
                }
            }
            var errors: [String] = []
            for await (index, available, reason) in group {
                if available {
                    group.cancelAll()
                    return (Result(stream: shortlist[index], detail: reason), errors)
                }
                errors.append(reason)
            }
            return (nil, errors)
        }
        if let winner { return winner }
        throw Failure.noPlayableStream(
            "No readable playlist. " + diagnostics.prefix(2).joined(separator: " • ")
        )
    }

    static func check(_ stream: Stream) async throws -> String {
        guard let url = URL(string: stream.playableURL),
              url.scheme?.lowercased() == "https" else {
            throw Failure.noPlayableStream("Invalid secure video URL")
        }
        let path = url.path.lowercased()
        // AVPlayer has no public support for attaching arbitrary Referer headers.
        // Such links MUST use our signed HLS relay, not a raw URL that may show black.
        if let headers = stream.headers, !headers.isEmpty,
           stream.playback_url?.isEmpty != false {
            throw Failure.noPlayableStream("Source needs headers without an HLS relay")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 14
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.apple.mpegurl, application/x-mpegURL, video/mp4, */*",
                         forHTTPHeaderField: "Accept")
        if path.hasSuffix(".mp4") {
            request.httpMethod = "HEAD"
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let r = response as? HTTPURLResponse, (200...299).contains(r.statusCode) else {
                throw Failure.noPlayableStream("Media host rejected the video request")
            }
            let type = (r.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
            guard type.contains("video/") || type.contains("octet-stream") else {
                throw Failure.noPlayableStream("Media URL is not a video")
            }
            return "Video file verified"
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let r = response as? HTTPURLResponse, (200...299).contains(r.statusCode) else {
            throw Failure.noPlayableStream("Media host returned HTTP error")
        }
        guard data.count < 2_100_000 else {
            throw Failure.noPlayableStream("Video playlist is unexpectedly large")
        }
        // Permit UTF-8 BOM. A 200 HTML page here used to produce a black player.
        let playlist = data.prefix(256).drop(while: { $0 == 0xEF || $0 == 0xBB || $0 == 0xBF ||
            $0 == 0x20 || $0 == 0x0A || $0 == 0x0D })
        guard playlist.starts(with: Array("#EXTM3U".utf8)) else {
            throw Failure.noPlayableStream("Provider returned a page instead of HLS video")
        }
        return "HLS playlist verified"
    }
}
