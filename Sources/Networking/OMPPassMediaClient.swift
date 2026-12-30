import Foundation

/// One row of Stencil Cloud's media listing.
struct OMPPassMediaModel: Equatable, Sendable {
    let id: String
    let name: String
    let kind: OMPPassMediaKind
    /// fal's category, such as `image-to-video`.
    let category: String
}

/// A media model with its input form.
struct OMPPassMediaModelDetail: Equatable, Sendable {
    let id: String
    let name: String
    let category: String
    let schema: OMPPassMediaSchema
}

/// A file going into a media job.
enum OMPPassMediaSource: Equatable, Sendable {
    case file(URL)
    case data(Data, fileExtension: String)
    /// Already on the web, so Cloud fetches it itself.
    case remote(URL)
}

/// A generation job as Cloud reports it.
struct OMPPassMediaJob: Equatable, Sendable {
    enum Status: String, Sendable {
        case queued, running, succeeded, failed, cancelled

        var isFinal: Bool { self != .queued && self != .running }
    }

    struct Output: Equatable, Sendable {
        let url: URL
        let mimeType: String?
        let fileName: String?
        /// Where the file sits in the model's result, such as `images[0]` or `vocals`.
        let field: String?
    }

    let id: String
    let status: Status
    let outputs: [Output]
    /// The model's whole answer. A transcription's text is only here.
    let result: JSONValue?
    let errorMessage: String?
}

/// A request Stencil Cloud refused, or a job Jin lost track of.
struct OMPPassMediaError: LocalizedError, Equatable {
    var message: String
    var status: Int?
    /// Cloud's error type. Absent when the answer wasn't Cloud's own, such as a proxy's error page.
    var code: String?
    /// The billed job the error is about, when there is one.
    var jobID: String?

    var errorDescription: String? { message }
}

/// Stencil Cloud's media API (`/v1/media/*`): fal's model listing, each model's input form, file uploads and
/// generation jobs, following `packages/coding-agent/src/stencil/media-client.ts` in can1357/oh-my-pi.
///
/// Jobs are billed, so a submission is only ever repeated under its first idempotency key, and only when Cloud's
/// answer to it was lost.
actor OMPPassMediaClient {
    struct Timing: Sendable {
        var firstPoll: Duration = .seconds(1)
        var longestPoll: Duration = .seconds(5)
        var retry: Duration = .seconds(1)
    }

    struct Listing: Sendable {
        var models: [OMPPassMediaModel] = []
        /// Why the listing ended early, if it did. The rows read before that are still good.
        var failure: (any Error)?
    }

    private static let pageSize = 200
    private static let submitAttempts = 4
    private static let downloadAttempts = 3
    /// Polls in a row that may fail before the job is given up on.
    private static let pollFailureLimit = 10
    private static let requestTimeout: TimeInterval = 30
    /// Cloud prices a job before it answers the submission.
    private static let submitTimeout: TimeInterval = 120
    private static let maximumUploadBytes = 512 * 1024 * 1024
    private static let detailCache = OMPPassMediaDetailCache()

    private let v1BaseURL: String
    private let apiKey: String
    private let networkManager: NetworkManager
    private let timing: Timing

    init(
        baseURL: String?,
        apiKey: String,
        networkManager: NetworkManager = NetworkManager(),
        timing: Timing = Timing()
    ) {
        self.v1BaseURL = OMPPassAdapter.v1BaseURL(from: baseURL)
        self.apiKey = apiKey
        self.networkManager = networkManager
        self.timing = timing
    }

    // MARK: - Models

    func listModels(_ kind: OMPPassMediaKind) async -> Listing {
        var listing = Listing()
        var cursor: String?
        var seenCursors = Set<String>()
        repeat {
            var query = [
                URLQueryItem(name: "kind", value: kind.rawValue),
                URLQueryItem(name: "limit", value: String(Self.pageSize)),
            ]
            if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
            do {
                let page = try await send(path: "models", query: query)
                listing.models += (page.objectValue?["data"]?.arrayValue ?? []).compactMap { Self.model(from: $0, kind: kind) }
                cursor = page.objectValue?["next_cursor"]?.stringValue?.trimmedNonEmpty
            } catch {
                listing.failure = error
                return listing
            }
            // A cursor that comes back would page forever.
            if let next = cursor, !seenCursors.insert(next).inserted { return listing }
        } while cursor != nil
        return listing
    }

    private static func model(from row: JSONValue, kind: OMPPassMediaKind) -> OMPPassMediaModel? {
        guard let object = row.objectValue,
              let id = object["id"]?.stringValue?.trimmedNonEmpty,
              object["kind"]?.stringValue == kind.rawValue else { return nil }
        return OMPPassMediaModel(
            id: id,
            name: object["name"]?.stringValue?.trimmedNonEmpty ?? id,
            kind: kind,
            category: object["category"]?.stringValue ?? ""
        )
    }

    func modelDetail(_ modelID: String) async throws -> OMPPassMediaModelDetail {
        let cacheKey = "\(v1BaseURL)|\(modelID)"
        if let cached = await Self.detailCache.detail(for: cacheKey) { return cached }

        let segments = modelID.split(separator: "/").map {
            $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? String($0)
        }
        let answer = try await send(path: "models/\(segments.joined(separator: "/"))")
        guard let object = answer.objectValue, let inputSchema = object["input_schema"], inputSchema.objectValue != nil else {
            throw OMPPassMediaError(message: "Stencil Cloud sent no input form for \(modelID).")
        }
        let category = object["category"]?.stringValue ?? ""
        let detail = OMPPassMediaModelDetail(
            id: modelID,
            name: object["name"]?.stringValue?.trimmedNonEmpty ?? modelID,
            category: category,
            schema: OMPPassMediaSchema(jsonSchema: inputSchema, category: category)
        )
        await Self.detailCache.store(detail, for: cacheKey)
        return detail
    }

    // MARK: - Uploads

    /// A link Cloud can read `source` from. Uploads go straight to the file host, which never sees the API key.
    func link(for source: OMPPassMediaSource) async throws -> String {
        let header: Data
        let size: Int
        let fileExtension: String
        switch source {
        case .remote(let url):
            return url.absoluteString
        case .data(let data, let dataExtension):
            header = data.prefix(OMPPassMediaFileType.sniffLength)
            size = data.count
            fileExtension = dataExtension
        case .file(let url):
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            header = try handle.read(upToCount: OMPPassMediaFileType.sniffLength) ?? Data()
            size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            fileExtension = url.pathExtension
        }
        guard let mimeType = OMPPassMediaFileType.uploadMIMEType(header: header, fileExtension: fileExtension) else {
            throw OMPPassMediaError(message: """
                Stencil Cloud doesn't take \(fileExtension.isEmpty ? "this type of" : ".\(fileExtension)") files. \
                Use PNG, JPEG, WebP or GIF images, MP4, MOV or WebM video, MP3, WAV, OGG, FLAC, M4A or AAC audio, \
                or GLB, OBJ, STL or PLY models.
                """)
        }
        guard size <= Self.maximumUploadBytes else {
            throw OMPPassMediaError(message: "This file is over Stencil Cloud's 512 MB upload limit.")
        }

        let ticket = try await send(
            method: "POST",
            path: "uploads",
            body: .object(["content_type": .string(mimeType), "size": .number(Double(size))])
        ).objectValue
        guard let uploadURL = ticket?["upload_url"]?.stringValue.flatMap(URL.init(string:)),
              let link = ticket?["url"]?.stringValue?.trimmedNonEmpty else {
            throw OMPPassMediaError(message: "Stencil Cloud didn't say where to upload the file.")
        }
        // The link is signed for exactly these headers.
        var headers = (ticket?["headers"]?.objectValue ?? [:]).compactMapValues(\.stringValue)
        if !headers.keys.contains(where: { $0.caseInsensitiveCompare("Content-Type") == .orderedSame }) {
            headers["Content-Type"] = mimeType
        }
        var request = NetworkRequestFactory.makeRequest(url: uploadURL, method: "PUT", headers: headers)
        switch source {
        case .file(let url):
            _ = try await networkManager.uploadFile(request, fileURL: url)
        case .data(let data, _):
            request.httpBody = data
            _ = try await networkManager.sendRequest(request)
        case .remote:
            break
        }
        return link
    }

    /// A filled-in form with its files uploaded and replaced by their links.
    func input(for request: OMPPassMediaInputBuilder.Request) async throws -> [String: JSONValue] {
        var input = request.values
        for file in request.files {
            let links = try await inOrder(file.sources) { try await self.link(for: $0) }
            input[file.field] = file.isList ? .array(links.map(JSONValue.string)) : links.first.map(JSONValue.string)
        }
        return input
    }

    // MARK: - Jobs

    /// Runs one job to its end and returns it once it has succeeded.
    ///
    /// Stopping the surrounding task also cancels the job on Cloud. That holds even when Stop lands before Cloud has
    /// answered the submission: the answer names a job that is already billed, so Jin waits for it.
    func run(
        model: String,
        input: [String: JSONValue],
        onStart: @Sendable (String) -> Void = { _ in }
    ) async throws -> OMPPassMediaJob {
        try Task.checkCancellation()
        // Unstructured, so cancelling the caller doesn't abandon the request.
        let submission = Task { try await submit(model: model, input: input) }
        let job = try await submission.value
        do {
            try Task.checkCancellation()
            onStart(job.id)
            return try await finished(job)
        } catch {
            guard Task.isCancelled else { throw error }
            await Task { await cancel(jobID: job.id) }.value
            throw CancellationError()
        }
    }

    func cancel(jobID: String) async {
        _ = try? await send(method: "POST", path: "jobs/\(jobID)/cancel")
    }

    private func submit(model: String, input: [String: JSONValue]) async throws -> OMPPassMediaJob {
        let idempotencyKey = UUID().uuidString
        let body = JSONValue.object(["model": .string(model), "input": .object(input)])
        var attempt = 1
        while true {
            do {
                let answer = try await send(
                    method: "POST",
                    path: "jobs",
                    body: body,
                    headers: ["Idempotency-Key": idempotencyKey],
                    timeout: Self.submitTimeout
                )
                return try Self.job(from: answer)
            } catch {
                let refusal = error as? OMPPassMediaError
                if refusal?.code == "job_running", let jobID = refusal?.jobID {
                    // Not a refusal: the job outlived the request that started it.
                    return OMPPassMediaJob(id: jobID, status: .running, outputs: [], result: nil, errorMessage: nil)
                }
                if refusal?.status == 422 {
                    // The form Jin filled in may be out of date.
                    await Self.detailCache.remove("\(v1BaseURL)|\(model)")
                }
                guard Self.leavesOutcomeUnknown(error) else { throw error }
                guard attempt < Self.submitAttempts else {
                    throw OMPPassMediaError(message: """
                        Stencil Cloud didn't confirm the job, which may still run and be billed. \(error.localizedDescription)
                        """)
                }
                try await Task.sleep(for: timing.retry * attempt)
                attempt += 1
            }
        }
    }

    /// Whether a failed submission may have started a job anyway.
    private static func leavesOutcomeUnknown(_ error: any Error) -> Bool {
        switch error {
        case let refusal as OMPPassMediaError:
            return refusal.code == "idempotency_conflict" || (refusal.code == nil && (refusal.status ?? 0) >= 500)
        case LLMError.networkError(let underlying):
            // Nothing was sent when no connection was made.
            let unsent: [URLError.Code] = [
                .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed,
            ]
            return !((underlying as? URLError).map { unsent.contains($0.code) } ?? false)
        case is DecodingError:
            return true
        default:
            return false
        }
    }

    private func job(id: String) async throws -> OMPPassMediaJob {
        try Self.job(from: try await send(path: "jobs/\(id)"))
    }

    private func finished(_ job: OMPPassMediaJob) async throws -> OMPPassMediaJob {
        var current = job
        var delay = timing.firstPoll
        var failures = 0
        while !current.status.isFinal {
            try await Task.sleep(for: delay)
            delay = min(delay * 1.5, timing.longestPoll)
            do {
                current = try await self.job(id: job.id)
                failures = 0
            } catch {
                try Task.checkCancellation()
                failures += 1
                let status = (error as? OMPPassMediaError)?.status ?? 0
                let isPermanent = (400..<500).contains(status) && status != 429
                if isPermanent || failures == Self.pollFailureLimit {
                    throw OMPPassMediaError(
                        message: "Jin lost track of job \(job.id), which may still run and be billed. \(error.localizedDescription)",
                        jobID: job.id
                    )
                }
            }
        }
        guard current.status == .succeeded else {
            let reason = current.errorMessage?.trimmedNonEmpty
                ?? (current.status == .cancelled ? "The job was cancelled." : "The model failed without saying why.")
            throw OMPPassMediaError(message: "\(reason) (job \(current.id))", jobID: current.id)
        }
        return current
    }

    private static func job(from answer: JSONValue) throws -> OMPPassMediaJob {
        guard let object = answer.objectValue,
              let id = object["id"]?.stringValue?.trimmedNonEmpty,
              let status = object["status"]?.stringValue.flatMap(OMPPassMediaJob.Status.init(rawValue:)) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Stencil Cloud sent a malformed job."))
        }
        let outputs = (object["outputs"]?.arrayValue ?? []).compactMap { row -> OMPPassMediaJob.Output? in
            guard let output = row.objectValue,
                  let url = output["url"]?.stringValue.flatMap(URL.init(string:)),
                  ["http", "https"].contains(url.scheme?.lowercased()) else { return nil }
            return OMPPassMediaJob.Output(
                url: url,
                mimeType: output["content_type"]?.stringValue?.trimmedNonEmpty,
                fileName: output["file_name"]?.stringValue?.trimmedNonEmpty,
                field: output["field"]?.stringValue?.trimmedNonEmpty
            )
        }
        return OMPPassMediaJob(
            id: id,
            status: status,
            outputs: outputs,
            result: object["result"],
            errorMessage: object["error"]?.objectValue?["message"]?.stringValue
        )
    }

    // MARK: - Downloads

    /// Saves one output to Jin's attachments.
    func download(_ output: OMPPassMediaJob.Output) async throws -> (fileURL: URL, mimeType: String) {
        let (temporaryURL, reported) = try await fetch(output)
        let fileExtension = OMPPassMediaFileType.outputExtension(
            fileName: output.fileName,
            mimeType: reported?.components(separatedBy: ";").first?.trimmed,
            url: output.url
        )
        try AppDataLocations.ensureDirectoriesExist()
        let destination = try AppDataLocations.attachmentsDirectoryURL()
            .appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
        try VideoAttachmentUtility.moveReplacingDestination(from: temporaryURL, to: destination)
        return (destination, OMPPassMediaFileType.outputMIMEType(reported: reported, fileExtension: fileExtension))
    }

    /// One output's bytes, leaving no file behind.
    func data(of output: OMPPassMediaJob.Output) async throws -> Data {
        let (temporaryURL, _) = try await fetch(output)
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        return try Data(contentsOf: temporaryURL)
    }

    /// Retries, since the job is already paid for. The link needs no login.
    private func fetch(_ output: OMPPassMediaJob.Output) async throws -> (temporaryURL: URL, reportedType: String?) {
        var attempt = 1
        while true {
            do {
                let request = NetworkRequestFactory.makeRequest(url: output.url)
                let (temporaryURL, response) = try await networkManager.downloadToFile(request)
                let size = (try? temporaryURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                guard size <= RemoteMediaURLPolicy.maximumAutomaticVideoFetchBytes else {
                    try? FileManager.default.removeItem(at: temporaryURL)
                    throw OMPPassMediaError(message: "The generated file is over Jin's 512 MB download limit. \(output.url.absoluteString)")
                }
                return (temporaryURL, output.mimeType ?? response.value(forHTTPHeaderField: "Content-Type"))
            } catch {
                try Task.checkCancellation()
                guard attempt < Self.downloadAttempts, !(error is OMPPassMediaError) else { throw error }
                try await Task.sleep(for: timing.retry)
                attempt += 1
            }
        }
    }

    // MARK: - Requests

    private func send(
        method: String = "GET",
        path: String,
        query: [URLQueryItem] = [],
        body: JSONValue? = nil,
        headers: [String: String] = [:],
        timeout: TimeInterval = OMPPassMediaClient.requestTimeout
    ) async throws -> JSONValue {
        var url = try validatedURL("\(v1BaseURL)/media/\(path)")
        if !query.isEmpty { url.append(queryItems: query) }
        var request = makeGETRequest(
            url: url,
            apiKey: apiKey,
            additionalHeaders: OMPPassAdapter.outboundHeaders().merging(headers) { $1 },
            timeoutSeconds: timeout
        )
        request.httpMethod = method
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await networkManager.sendRawRequest(request)
        guard (200..<300).contains(response.statusCode) else {
            throw Self.refusal(status: response.statusCode, data: data)
        }
        return try JSONDecoder().decode(JSONValue.self, from: data)
    }

    /// Cloud's own message, plus what to do about it.
    static func refusal(status: Int, data: Data) -> any Error {
        let detail = (try? JSONDecoder().decode(JSONValue.self, from: data))?.objectValue?["error"]?.objectValue
        let code = detail?["type"]?.stringValue?.trimmedNonEmpty
        let message = detail?["message"]?.stringValue?.trimmedNonEmpty ?? "Stencil Cloud answered HTTP \(status)."
        if status == 401 { return LLMError.authenticationFailed(message: message) }

        let hint: String?
        if code == "plan_limit" {
            // Media has a 30-day budget of its own; every other window is shared with chat.
            let limit = detail?["window"]?.stringValue == "30d" ? "The omp pass media budget" : "This omp pass limit"
            hint = detail?["resetsAt"]?.stringValue.flatMap(date(from:)).map {
                "\(limit) resets \($0.formatted(date: .abbreviated, time: .shortened))."
            } ?? "\(limit) is used up for now."
        } else {
            hint = code.flatMap { refusalHints[$0] }
        }
        return OMPPassMediaError(
            message: [message, hint].compactMap { $0 }.joined(separator: " "),
            status: status,
            code: code,
            jobID: detail?["jobId"]?.stringValue?.trimmedNonEmpty
        )
    }

    private static let refusalHints = [
        "plan_required": "This needs an omp pass.",
        "plan_past_due": "Update your billing on stencil.so.",
        "insufficient_credits": "Add credits on stencil.so or use an omp pass.",
        "request_too_large": "Ask for something shorter or smaller, or use a cheaper model.",
        "too_many_jobs": "Wait for a running job to finish.",
        "upstream_busy": "Try again later.",
        "upstream_unavailable": "Try again later.",
        "product_unavailable": "Media generation is switched off on Stencil Cloud.",
        "billing_outcome_unknown": "The job may still run and be billed, so don't send it again.",
    ]

    private static func date(from text: String) -> Date? {
        (try? Date(text, strategy: .iso8601)) ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }
}

/// Runs `work` on all items at once and returns the results in the items' order.
func inOrder<Item: Sendable, Output: Sendable>(
    _ items: [Item],
    _ work: @escaping @Sendable (Item) async throws -> Output
) async throws -> [Output] {
    try await withThrowingTaskGroup(of: (Int, Output).self) { group in
        for (index, item) in items.enumerated() {
            group.addTask { (index, try await work(item)) }
        }
        var outputs = [Int: Output]()
        for try await (index, output) in group { outputs[index] = output }
        return items.indices.compactMap { outputs[$0] }
    }
}

/// Input forms already read, shared by every client since adapters live for one request.
private actor OMPPassMediaDetailCache {
    private static let lifetime: TimeInterval = 30 * 60
    private static let capacity = 64

    private var entries: [String: (detail: OMPPassMediaModelDetail, storedAt: Date)] = [:]

    func detail(for key: String) -> OMPPassMediaModelDetail? {
        guard let entry = entries[key], Date().timeIntervalSince(entry.storedAt) < Self.lifetime else { return nil }
        return entry.detail
    }

    func store(_ detail: OMPPassMediaModelDetail, for key: String) {
        if entries.count >= Self.capacity, let oldest = entries.min(by: { $0.value.storedAt < $1.value.storedAt })?.key {
            entries[oldest] = nil
        }
        entries[key] = (detail, Date())
    }

    func remove(_ key: String) {
        entries[key] = nil
    }
}
