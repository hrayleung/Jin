import XCTest
@testable import Jin

final class OMPPassMediaClientTests: XCTestCase {
    private let jobs = "POST /v1/media/jobs"
    private let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3])

    private func assertSignedIn(_ request: FakeStencilCloud.Request, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.headers["Authorization"], "Bearer sk-omp-test", file: file, line: line)
        XCTAssertTrue(request.headers["X-Stencil-Client"]?.hasPrefix("Jin/") == true, file: file, line: line)
    }

    private func assertAnonymous(_ request: FakeStencilCloud.Request, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(request.headers["Authorization"], file: file, line: line)
        XCTAssertNil(request.headers["X-Stencil-Client"], file: file, line: line)
        XCTAssertNil(request.headers["X-Session-ID"], file: file, line: line)
    }

    private func failure(_ work: () async throws -> some Any) async -> (any Error)? {
        do {
            _ = try await work()
            return nil
        } catch {
            return error
        }
    }

    // MARK: - Models

    func testListingReadsEveryPageOfOneKind() async throws {
        let cloud = FakeStencilCloud { request in
            guard request.query("cursor") == nil else {
                return .json(#"{"data": [{"id": "fal/b", "name": "", "kind": "image"}], "next_cursor": null}"#)
            }
            return .json(#"""
                {"data": [
                    {"id": "fal/a", "name": "Model A", "kind": "image", "category": "text-to-image", "description": "x"},
                    {"id": "fal/mesh", "name": "Mesh", "kind": "3d"}, {"name": "no id", "kind": "image"}
                ], "next_cursor": "page2"}
                """#)
        }
        let listing = await cloud.mediaClient().listModels(.image)
        XCTAssertNil(listing.failure)
        XCTAssertEqual(listing.models, [
            .init(id: "fal/a", name: "Model A", kind: .image, category: "text-to-image"),
            .init(id: "fal/b", name: "fal/b", kind: .image, category: ""),
        ])
        XCTAssertEqual(cloud.requests.map { $0.query("kind") }, ["image", "image"])
        XCTAssertEqual(cloud.requests.map { $0.query("cursor") }, [nil, "page2"])
        XCTAssertEqual(cloud.requests.first?.query("limit"), "200")
        cloud.requests.forEach { assertSignedIn($0) }
    }

    func testABrokenPageKeepsTheRowsBeforeItAndALoopEnds() async {
        let broken = FakeStencilCloud { request in
            request.query("cursor") == nil
                ? .json(#"{"data": [{"id": "fal/a", "kind": "video"}], "next_cursor": "p2"}"#)
                : .json("<html>bad gateway</html>", status: 502)
        }
        let partial = await broken.mediaClient().listModels(.video)
        XCTAssertEqual(partial.models.map(\.id), ["fal/a"])
        XCTAssertNotNil(partial.failure)

        let looping = FakeStencilCloud { _ in .json(#"{"data": [{"id": "fal/a", "kind": "video"}], "next_cursor": "p2"}"#) }
        let looped = await looping.mediaClient().listModels(.video)
        XCTAssertEqual(looped.models.count, 2)
    }

    func testAModelsFormIsReadOnceAndRemembered() async throws {
        let cloud = FakeStencilCloud { _ in
            .json(#"""
                {"id": "fal/flux/schnell", "name": "FLUX.1 [schnell]", "category": "text-to-image",
                 "input_schema": {"type": "object", "required": ["prompt"], "properties": {"prompt": {"type": "string"}}}}
                """#)
        }
        for _ in 1...2 {
            let detail = try await cloud.mediaClient().modelDetail("fal/flux/schnell")
            XCTAssertEqual(detail.name, "FLUX.1 [schnell]")
            XCTAssertEqual(detail.schema.promptFieldName, "prompt")
        }
        XCTAssertEqual(cloud.requests.map(\.route), ["GET /v1/media/models/fal/flux/schnell"])
    }

    // MARK: - Uploads

    func testUploadsGoToTheFileHostWithoutTheKey() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        try png.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let cloud = FakeStencilCloud { request in
            guard request.route == "POST /v1/media/uploads" else { return Answer(status: 200) }
            let files = "https://files.\(request.url.host!)"
            return .json(#"{"upload_url": "\#(files)/put?sig=1", "headers": {"x-amz-acl": "private"}, "url": "\#(files)/read?sig=2"}"#)
        }
        let client = cloud.mediaClient()
        for source in [OMPPassMediaSource.file(file), .data(png, fileExtension: "")] {
            let link = try await client.link(for: source)
            XCTAssertEqual(link, "\(cloud.fileHost)/read?sig=2")
        }

        let tickets = cloud.requests("POST /v1/media/uploads")
        XCTAssertEqual(tickets.count, 2)
        for ticket in tickets {
            assertSignedIn(ticket)
            // The bytes say PNG, whatever the file is called.
            XCTAssertEqual(ticket.json, ["content_type": .string("image/png"), "size": .number(Double(png.count))])
        }
        let puts = cloud.requests("PUT /put")
        XCTAssertEqual(puts.map(\.body), [png, png])
        for put in puts {
            assertAnonymous(put)
            XCTAssertEqual(put.headers["x-amz-acl"], "private")
            XCTAssertEqual(put.headers["Content-Type"], "image/png")
        }
    }

    func testFilesAlreadyOnTheWebAreNotUploaded() async throws {
        let cloud = FakeStencilCloud { _ in .json("{}", status: 500) }
        let link = try await cloud.mediaClient().link(for: .remote(URL(string: "https://example.com/cat.png")!))
        XCTAssertEqual(link, "https://example.com/cat.png")
        XCTAssertEqual(cloud.requests.count, 0)
    }

    func testFileTypesCloudRefusesNeverLeaveTheMac() async {
        let cloud = FakeStencilCloud { _ in .json("{}") }
        let error = await failure { try await cloud.mediaClient().link(for: .data(Data("solid".utf8), fileExtension: "fbx")) }
        XCTAssertTrue(error?.localizedDescription.contains(".fbx") == true)
        XCTAssertEqual(cloud.requests.count, 0)
    }

    // MARK: - Running a job

    func testAJobIsSubmittedOnceAndPolledToItsEnd() async throws {
        let polls = CallCounter()
        let cloud = FakeStencilCloud { request in
            switch request.route {
            case "POST /v1/media/jobs":
                return .json(#"{"id": "job_1", "model": "fal/x", "status": "queued", "queue_position": 3}"#, status: 202)
            case "GET /v1/media/jobs/job_1" where polls.next() == 1:
                return .json(#"{"id": "job_1", "model": "fal/x", "status": "running", "outputs": []}"#)
            default:
                return .json(#"""
                    {"id": "job_1", "model": "fal/x", "status": "succeeded", "result": {"text": "hi"}, "outputs": [
                        {"url": "https://files.test/a.mp4", "content_type": "video/mp4", "file_name": "a.mp4", "field": "video"},
                        {"url": "file:///etc/passwd"}, {"content_type": "image/png"}
                    ]}
                    """#)
            }
        }
        let started = CallCounter()
        let job = try await cloud.mediaClient().run(model: "fal/x", input: ["prompt": .string("waves"), "n": .number(2)]) { id in
            XCTAssertEqual(id, "job_1")
            _ = started.next()
        }
        XCTAssertEqual(started.next(), 2, "onStart runs once")
        XCTAssertEqual(job.outputs.map(\.field), ["video"], "Only web links are outputs")
        XCTAssertEqual(job.result, .object(["text": .string("hi")]))

        let submissions = cloud.requests(jobs)
        XCTAssertEqual(submissions.count, 1)
        XCTAssertEqual(
            submissions[0].json, ["model": .string("fal/x"), "input": .object(["prompt": .string("waves"), "n": .number(2)])]
        )
        XCTAssertNotNil(submissions[0].headers["Idempotency-Key"])
        XCTAssertTrue(String(decoding: submissions[0].body, as: UTF8.self).contains(#""n":2"#), "Whole numbers stay whole")
        assertSignedIn(submissions[0])
        XCTAssertEqual(cloud.requests("GET /v1/media/jobs/job_1").count, 2)
    }

    /// The answer was lost, not necessarily the job, so the retry has to be recognizable as the same request.
    func testALostAnswerIsRetriedUnderTheSameKey() async throws {
        let attempts = CallCounter()
        let cloud = FakeStencilCloud { _ in
            switch attempts.next() {
            case 1: throw URLError(.networkConnectionLost)
            case 2: return .json("<html>bad gateway</html>", status: 502)
            case 3: return .json(#"{"error": {"type": "idempotency_conflict", "message": "still working"}}"#, status: 409)
            default: return .json(#"{"id": "job_1", "status": "succeeded"}"#)
            }
        }
        _ = try await cloud.mediaClient().run(model: "fal/x", input: [:])
        let submissions = cloud.requests(jobs)
        XCTAssertEqual(submissions.count, 4)
        XCTAssertEqual(Set(submissions.map { $0.headers["Idempotency-Key"] }).count, 1)
    }

    /// Cloud can answer a slow submission with the job it started. Sending it again would bill it again.
    func testAJobThatOutlivedItsSubmissionIsFollowed() async throws {
        let cloud = FakeStencilCloud { request in
            request.method == "POST"
                ? .json(#"{"error": {"type": "job_running", "message": "Still running.", "jobId": "job_9"}}"#, status: 504)
                : .json(#"{"id": "job_9", "status": "succeeded"}"#)
        }
        let job = try await cloud.mediaClient().run(model: "fal/x", input: [:])
        XCTAssertEqual(job.id, "job_9")
        XCTAssertEqual(cloud.requests.map(\.route), [jobs, "GET /v1/media/jobs/job_9"])
    }

    func testAnUnconfirmedJobIsReportedAsPossiblyBilled() async {
        let cloud = FakeStencilCloud { _ in throw URLError(.timedOut) }
        let error = await failure { try await cloud.mediaClient().run(model: "fal/x", input: [:]) }
        XCTAssertTrue(error?.localizedDescription.contains("may still run and be billed") == true)
        XCTAssertEqual(cloud.requests(jobs).count, 4)
    }

    func testRefusalsAndOfflineRequestsAreNotRetried() async {
        let refusals: [(status: Int, code: String, hint: String)] = [
            (402, "plan_required", "This needs an omp pass."),
            (429, "too_many_jobs", "Wait for a running job to finish."),
            (503, "billing_outcome_unknown", "don't send it again"),
            (503, "product_unavailable", "switched off"),
            (422, "invalid_request", "No."),
        ]
        for refusal in refusals {
            let cloud = FakeStencilCloud { _ in
                .json(#"{"error": {"type": "\#(refusal.code)", "message": "No."}}"#, status: refusal.status)
            }
            let error = await failure { try await cloud.mediaClient().run(model: "fal/x", input: [:]) }
            XCTAssertEqual((error as? OMPPassMediaError)?.code, refusal.code)
            XCTAssertTrue(error?.localizedDescription.contains(refusal.hint) == true, refusal.code)
            XCTAssertEqual(cloud.requests.count, 1, refusal.code)
        }

        let offline = FakeStencilCloud { _ in throw URLError(.notConnectedToInternet) }
        let error = await failure { try await offline.mediaClient().run(model: "fal/x", input: [:]) }
        XCTAssertFalse(error?.localizedDescription.contains("billed") == true, "Nothing was sent")
        XCTAssertEqual(offline.requests.count, 1)
    }

    func testASpentBudgetSaysWhenItResets() async {
        func message(window: String) async -> String {
            let cloud = FakeStencilCloud { _ in
                .json(#"{"error": {"type": "plan_limit", "message": "Limit reached.", "window": "\#(window)", "resetsAt": "2027-01-05T15:00:00.000Z"}}"#, status: 429)
            }
            return await failure { try await cloud.mediaClient().run(model: "fal/x", input: [:]) }?.localizedDescription ?? ""
        }
        let media = await message(window: "30d")
        XCTAssertTrue(media.hasPrefix("Limit reached. The omp pass media budget resets "), media)
        XCTAssertTrue(media.contains("2027"), media)
        let shared = await message(window: "5h")
        XCTAssertTrue(shared.contains("This omp pass limit resets"), shared)
    }

    func testAWrongKeyIsAnAuthenticationFailure() async {
        let cloud = FakeStencilCloud { _ in .json(#"{"error": {"type": "unauthorized", "message": "Bad key"}}"#, status: 401) }
        let error = await failure { try await cloud.mediaClient().modelDetail("fal/x") }
        guard case LLMError.authenticationFailed(let message)? = error else { return XCTFail("\(String(describing: error))") }
        XCTAssertEqual(message, "Bad key")
    }

    func testAFailedJobSaysWhyAndNamesItself() async {
        let cloud = FakeStencilCloud { _ in
            .json(#"{"id": "job_7", "status": "failed", "error": {"type": "model_error", "message": "Prompt was blocked."}}"#)
        }
        let error = await failure { try await cloud.mediaClient().run(model: "fal/x", input: [:]) }
        XCTAssertEqual(error?.localizedDescription, "Prompt was blocked. (job job_7)")
    }

    func testPollingSurvivesOutagesButNotAMissingJob() async throws {
        let calls = CallCounter()
        let flaky = FakeStencilCloud { request in
            if request.method == "POST" { return .json(#"{"id": "job_1", "status": "queued"}"#) }
            return calls.next() < 9
                ? .json("down", status: 503)
                : .json(#"{"id": "job_1", "status": "succeeded"}"#)
        }
        let job = try await flaky.mediaClient().run(model: "fal/x", input: [:])
        XCTAssertEqual(job.status, .succeeded)

        let missing = FakeStencilCloud { request in
            request.method == "POST"
                ? .json(#"{"id": "job_1", "status": "queued"}"#)
                : .json(#"{"error": {"type": "not_found", "message": "No such job."}}"#, status: 404)
        }
        let error = await failure { try await missing.mediaClient().run(model: "fal/x", input: [:]) }
        XCTAssertTrue(error?.localizedDescription.contains("lost track of job job_1") == true)
        XCTAssertEqual(missing.requests("GET /v1/media/jobs/job_1").count, 1)
    }

    // MARK: - Stop

    func testStoppingARunningJobCancelsItOnCloud() async throws {
        let polled = expectation(description: "polled")
        polled.assertForOverFulfill = false
        let cloud = FakeStencilCloud { request in
            if request.method == "GET" { polled.fulfill() }
            return .json(#"{"id": "job_1", "status": "running"}"#)
        }
        let client = cloud.mediaClient()
        let run = Task { try await client.run(model: "fal/x", input: [:]) }
        await fulfillment(of: [polled], timeout: 5)
        run.cancel()
        let error = await failure { try await run.value }
        XCTAssertTrue(error is CancellationError)
        XCTAssertEqual(cloud.requests("POST /v1/media/jobs/job_1/cancel").count, 1)
    }

    /// Stop can land while Cloud is still pricing the job. The job starts all the same, so it has to be cancelled.
    func testStoppingDuringSubmissionStillCancelsTheJob() async throws {
        let submitted = expectation(description: "submitted")
        let cloud = FakeStencilCloud { request in
            if request.route == "POST /v1/media/jobs" { submitted.fulfill() }
            return .json(#"{"id": "job_1", "status": "queued"}"#, delay: 0.1)
        }
        let client = cloud.mediaClient()
        let run = Task { try await client.run(model: "fal/x", input: [:]) { _ in XCTFail("Stopped before it started") } }
        await fulfillment(of: [submitted], timeout: 5)
        run.cancel()
        let error = await failure { try await run.value }
        XCTAssertTrue(error is CancellationError)
        XCTAssertEqual(cloud.requests.map(\.route), [jobs, "POST /v1/media/jobs/job_1/cancel"])
    }

    // MARK: - Downloads

    func testResultsAreSavedWithTheirRealType() async throws {
        let attempts = CallCounter()
        let glb = Data("glTF binary".utf8)
        let cloud = FakeStencilCloud { _ in
            if attempts.next() == 1 { throw URLError(.networkConnectionLost) }
            return .file(glb, "application/octet-stream")
        }
        let output = OMPPassMediaJob.Output(
            url: URL(string: "\(cloud.fileHost)/abc/model.glb?sig=1")!, mimeType: nil, fileName: nil, field: "model_mesh"
        )
        let saved = try await cloud.mediaClient().download(output)
        defer { try? FileManager.default.removeItem(at: saved.fileURL) }
        XCTAssertEqual(saved.mimeType, "model/gltf-binary")
        XCTAssertEqual(saved.fileURL.pathExtension, "glb")
        XCTAssertEqual(try Data(contentsOf: saved.fileURL), glb)
        XCTAssertEqual(cloud.requests.count, 2)
        cloud.requests.forEach { assertAnonymous($0) }
    }
}

private typealias Answer = FakeStencilCloud.Answer
