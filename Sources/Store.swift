import Foundation

// Простое хранилище: PIN, uid, идентификатор устройства, папка записей.
enum Store {
    private static let d = UserDefaults.standard

    static var pin: String {
        get { d.string(forKey: "pin") ?? "" }
        set { d.set(newValue, forKey: "pin") }
    }

    static var uid: Int {
        get { d.integer(forKey: "uid") }
        set { d.set(newValue, forKey: "uid") }
    }

    // UUID с дефисами — по дефису CRM понимает, что это iPhone. Генерируется один раз и хранится.
    static var deviceId: String {
        if let v = d.string(forKey: "deviceId"), !v.isEmpty { return v }
        let v = UUID().uuidString
        d.set(v, forKey: "deviceId")
        return v
    }

    static func logout() {
        d.removeObject(forKey: "pin")
        d.removeObject(forKey: "uid")
    }

    // Папка для записей, ожидающих отправки.
    static var audioDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("audio")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
