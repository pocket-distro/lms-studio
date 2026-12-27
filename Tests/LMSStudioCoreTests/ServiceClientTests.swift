import Foundation
import LMSStudioCore
import Testing

@Suite("ServiceClient")
struct ServiceClientTests {
    @Test("Encodes hello, status, sleepAll, and sleep as JSONL")
    func encodesProtocolMessages() throws {
        let helloData = try ServiceProtocol.encodeLine(ServiceProtocol.HelloMessage(app: "com.pocketdistro.lms-studio"))
        #expect(helloData.last == 0x0A)
        let helloObj = try JSONSerialization.jsonObject(with: helloData.dropLast()) as? [String: Any]
        #expect(helloObj?["type"] as? String == "hello")
        #expect(helloObj?["version"] as? Int == 1)
        #expect(helloObj?["app"] as? String == "com.pocketdistro.lms-studio")

        let statusData = try ServiceProtocol.encodeLine(ServiceProtocol.StatusMessage(request: 7))
        let statusObj = try JSONSerialization.jsonObject(with: statusData.dropLast()) as? [String: Any]
        #expect(statusObj?["type"] as? String == "status")
        #expect(statusObj?["request"] as? Int == 7)

        let sleepAllData = try ServiceProtocol.encodeLine(ServiceProtocol.SleepAllMessage(request: 9))
        let sleepAllObj = try JSONSerialization.jsonObject(with: sleepAllData.dropLast()) as? [String: Any]
        #expect(sleepAllObj?["type"] as? String == "sleepAll")
        #expect(sleepAllObj?["request"] as? Int == 9)

        let sleepOneData = try ServiceProtocol.encodeLine(ServiceProtocol.SleepMessage(request: 11, app: "model-service.llm"))
        let sleepOneObj = try JSONSerialization.jsonObject(with: sleepOneData.dropLast()) as? [String: Any]
        #expect(sleepOneObj?["type"] as? String == "sleep")
        #expect(sleepOneObj?["app"] as? String == "model-service.llm")
    }

    @Test("Decodes both legacy v1 and extended Status replies")
    func decodesStatusReplies() throws {
        let legacyJSON = """
        {"type":"status","request":1,"status":{"limit":8589934592,"used":731357568,"models":[{"app":"model-service.speech","model":"parakeet.gguf","bytes":731357568,"busy":false}]}}
        """
        let legacy = try ServiceProtocol.decodeLine(Data(legacyJSON.utf8))
        #expect(legacy.type == "status")
        #expect(legacy.status?.limit == 8_589_934_592)
        #expect(legacy.status?.pressure == "normal")
        #expect(legacy.status?.models.first?.idleSeconds == 0)
        #expect(legacy.status?.models.first?.sleeping == false)

        let extendedJSON = """
        {"type":"status","request":2,"status":{"limit":8589934592,"used":3228637824,"pressure":"warning","idleSeconds":120,"models":[{"app":"model-service.llm","model":"Qwen3-4B.gguf","bytes":2497280256,"busy":true,"idleSeconds":0,"capability":"llm","sleeping":false}]}}
        """
        let extended = try ServiceProtocol.decodeLine(Data(extendedJSON.utf8))
        #expect(extended.status?.pressure == "warning")
        #expect(extended.status?.idleSeconds == 120)
        #expect(extended.status?.models.first?.capability == "llm")
        #expect(extended.status?.models.first?.busy == true)

        let sleptJSON = """
        {"type":"slept","request":3,"requested":2}
        """
        let slept = try ServiceProtocol.decodeLine(Data(sleptJSON.utf8))
        #expect(slept.type == "slept")
        #expect(slept.requested == 2)
    }

    @Test("Gracefully reports notRunning when service socket does not exist")
    func handlesMissingSocketGracefully() async {
        let missingDir = FileManager.default.temporaryDirectory
            .appending(path: "lms-studio-missing-\(UUID().uuidString)")
        let client = ServiceClient(folder: missingDir, timeout: 1)

        await #expect(throws: ServiceClientError.notRunning) {
            _ = try await client.status()
        }
        await #expect(throws: ServiceClientError.notRunning) {
            _ = try await client.sleepAll()
        }
    }

    @Test("Normalizes app identifiers to match service rules")
    func normalizesAppNames() {
        #expect(ServiceClient.normalizeAppName("LMS Studio") == "local.lms-studio")
        #expect(ServiceClient.normalizeAppName("com.pocketdistro.lms_studio") == "com.pocketdistro.lms-studio")
    }
}
