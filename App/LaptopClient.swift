import BurnoutCore
import Foundation

struct LaptopCommand: Decodable, Equatable, Sendable {
    enum Name: String, Decodable, Sendable { case loadSamples, reset, setProfile }
    var id: Int
    var name: Name
    var arg: String?
}

struct LaptopState: Decodable, Equatable, Sendable {
    var stress: String          // "calm" | "spike"
    var hr: Double
    var profile: ProfileID
    var commands: [LaptopCommand]
}

/// Talks to the laptop controller over the hotspot. Every call fails quietly: the laptop is optional.
struct LaptopClient: Sendable {
    var baseURL: URL

    private func request(_ path: String, method: String = "GET", body: [String: Any]? = nil) -> URLRequest {
        var r = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: 2)
        r.httpMethod = method
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        return r
    }

    func register(token: String) async {
        _ = try? await URLSession.shared.data(for: request("register", method: "POST", body: ["token": token]))
    }

    func pollState() async -> LaptopState? {
        guard let (data, _) = try? await URLSession.shared.data(for: request("state")) else { return nil }
        return try? JSONDecoder().decode(LaptopState.self, from: data)
    }

    func ack(_ id: Int) async {
        _ = try? await URLSession.shared.data(for: request("ack", method: "POST", body: ["id": id]))
    }
}
