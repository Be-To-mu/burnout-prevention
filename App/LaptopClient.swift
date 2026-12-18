import BurnoutCore
import Foundation

struct LaptopCommand: Decodable, Equatable, Sendable {
    enum Name: String, Decodable, Sendable {
        case loadSamples, reset, setProfile, reviewCalendarMove, confirmCalendarMove

        var isCalendarMove: Bool { self == .reviewCalendarMove || self == .confirmCalendarMove }
    }
    var id: Int
    var name: Name
    var arg: String?
    var target: Target?

    struct Target: Decodable, Equatable, Sendable {
        let title: String
        let start: Date
    }
}

struct LaptopState: Decodable, Equatable, Sendable {
    var stress: String          // "calm" | "spike"
    var hr: Double
    var profile: ProfileID
    var at: Date
    var reading: Bool?
    var checkIn: CheckIn?

    struct CheckIn: Decodable, Equatable, Sendable {
        let id: UUID
        let at: Date
        let hr: Double
        let profile: ProfileID
    }
    var commands: [LaptopCommand]
}

struct LaptopCalendarReply: Encodable, Sendable {
    struct Proposal: Encodable, Sendable {
        let id: String
        let title: String
        let neighbour: String
        let calendarName: String
        let start: Date
        let end: Date
        let proposedStart: Date
        let proposedEnd: Date
        let timeZone: String
        let organiserEmail: String?
    }

    var proposal: Proposal?
    var message: String?
    var moved = false
}

/// Talks to the laptop controller over the hotspot. Every call fails quietly: the laptop is optional.
struct LaptopClient: Sendable {
    var baseURL: URL

    private func request(_ path: String, method: String = "GET", body: (any Encodable)? = nil) -> URLRequest {
        var r = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: 2)
        r.httpMethod = method
        if let body {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try? encoder.encode(body)
        }
        return r
    }

    func register(token: String) async {
        _ = try? await URLSession.shared.data(for: request("register", method: "POST", body: ["token": token]))
    }

    func pollState() async -> LaptopState? {
        var stateRequest = request("state")
        stateRequest.url?.append(queryItems: [.init(name: "calendar_moves", value: "true")])
        guard let (data, response) = try? await URLSession.shared.data(for: stateRequest),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(LaptopState.self, from: data)
    }

    func ack(_ id: Int, calendar: LaptopCalendarReply? = nil, failed: Bool = false) async -> Bool {
        struct Acknowledgement: Encodable {
            let id: Int
            let calendar: LaptopCalendarReply?
            let failed: Bool
        }
        let body = Acknowledgement(id: id, calendar: calendar, failed: failed)
        let response = try? await URLSession.shared.data(for: request("ack", method: "POST", body: body))
        return (response?.1 as? HTTPURLResponse)?.statusCode == 204
    }
}
