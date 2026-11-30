import Foundation

// Запросы к CRM — тот же контракт, что у Android-приложения.
enum Api {
    static let base = "https://crm.vita63.ru/"
    static let ua = "VitaVrach-iOS/1"

    private static func enc(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
    }

    // Вход по PIN: GET app.php?pincode=<PIN>&android_id=<deviceId>
    // Ответ: {"message":"OK","user_id":N} — успех.
    static func auth(pin: String, dev: String, done: @escaping (_ ok: Bool, _ uid: Int, _ err: String) -> Void) {
        guard let url = URL(string: base + "app.php?pincode=\(enc(pin))&android_id=\(enc(dev))") else {
            done(false, 0, "Ошибка адреса"); return
        }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 25
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            var ok = false
            var uid = 0
            var err = "Нет связи с CRM. Проверьте интернет."
            if code == 429 {
                err = "Слишком много попыток. Подождите 15 минут."
            } else if let data = data,
                      let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                if (j["message"] as? String) == "OK" {
                    ok = true
                    if let n = j["user_id"] as? Int { uid = n }
                    else if let s = j["user_id"] as? String { uid = Int(s) ?? 0 }
                } else if (j["err"] as? String) == "many" {
                    err = "Слишком много попыток. Подождите 15 минут."
                } else if let p = j["pin"] as? String, p.contains("android_id") {
                    err = "Этот PIN привязан к другому телефону.\nПопросите отвязать старый в CRM."
                } else {
                    err = "Неверный PIN"
                }
            }
            DispatchQueue.main.async { done(ok, uid, err) }
        }.resume()
    }

    // Загрузка записи: POST app.php?recodrs=<PIN>, multipart/form-data, поле "audio",
    // имя файла "<uid>_<hex>.m4a", тип audio/mp4 — как в Android.
    static func uploadAudio(pin: String, file: URL, done: @escaping (_ ok: Bool) -> Void) {
        guard let fileData = try? Data(contentsOf: file), fileData.count > 0 else { done(false); return }
        guard let url = URL(string: base + "app.php?recodrs=\(enc(pin))") else { done(false); return }
        let boundary = "----vita\(Int(Date().timeIntervalSince1970 * 1000))"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 180
        var body = Data()
        func add(_ s: String) { body.append(s.data(using: .utf8)!) }
        add("--\(boundary)\r\n")
        add("Content-Disposition: form-data; name=\"audio\"; filename=\"\(file.lastPathComponent)\"\r\n")
        add("Content-Type: audio/mp4\r\n\r\n")
        body.append(fileData)
        add("\r\n--\(boundary)--\r\n")
        req.httpBody = body
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            DispatchQueue.main.async { done(code >= 200 && code < 300) }
        }.resume()
    }
}
