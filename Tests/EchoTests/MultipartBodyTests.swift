import Foundation
import XCTest

@testable import Echo

final class MultipartBodyTests: XCTestCase {
    func testMultipartBodyContainsModelAndFileSections() {
        let boundary = "Boundary-test"
        let body = MultipartBody.make(
            boundary: boundary,
            model: "gpt-4o-mini-transcribe",
            fileName: "clip.m4a",
            fileData: Data("audio".utf8),
            mimeType: "audio/m4a"
        )

        let bodyText = String(data: body, encoding: .utf8) ?? ""

        XCTAssertTrue(bodyText.contains("Content-Disposition: form-data; name=\"model\""))
        XCTAssertTrue(bodyText.contains("gpt-4o-mini-transcribe"))
        XCTAssertTrue(bodyText.contains("Content-Disposition: form-data; name=\"file\"; filename=\"clip.m4a\""))
        XCTAssertTrue(bodyText.contains("Content-Type: audio/m4a"))
        XCTAssertTrue(bodyText.contains("--\(boundary)--"))
    }
}
