import SwiftUI

struct ContentView: View {
    @State private var loggedIn = !Store.pin.isEmpty

    var body: some View {
        if loggedIn {
            RecordView(onLogout: { Store.logout(); loggedIn = false })
        } else {
            PinView(onOk: { loggedIn = true })
        }
    }
}

struct PinView: View {
    var onOk: () -> Void
    @State private var pin = ""
    @State private var err = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 16) {
            Spacer().frame(height: 40)
            Text("ВИТА Врач").font(.largeTitle).bold()
            Text("Введите PIN-код из CRM").foregroundColor(.secondary)
            SecureField("••••••", text: $pin)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.title)
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
            if !err.isEmpty {
                Text(err).foregroundColor(.red).multilineTextAlignment(.center).font(.subheadline)
            }
            Button(action: login) {
                Text(busy ? "Вход…" : "Войти")
                    .frame(maxWidth: .infinity).padding()
                    .background(pin.count == 6 && !busy ? Color.blue : Color.gray)
                    .foregroundColor(.white).cornerRadius(12).bold()
            }
            .disabled(busy || pin.count != 6)
            Spacer()
        }
        .padding(28)
    }

    func login() {
        busy = true; err = ""
        Api.auth(pin: pin, dev: Store.deviceId) { ok, uid, e in
            busy = false
            if ok { Store.pin = pin; Store.uid = uid; onOk() } else { err = e }
        }
    }
}

struct RecordView: View {
    var onLogout: () -> Void
    @ObservedObject var rec = Recorder.shared
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 22) {
            Spacer().frame(height: 40)
            Text("Микрофон").font(.largeTitle).bold()

            if rec.recording {
                Text(String(format: "Идёт запись… %d:%02d", rec.elapsed / 60, rec.elapsed % 60))
                    .font(.title2)
                Text("Можно заблокировать экран — запись продолжится в фоне")
                    .foregroundColor(.secondary).multilineTextAlignment(.center).font(.subheadline)
                Button(action: { rec.stop() }) {
                    Text("Стоп").frame(maxWidth: .infinity).padding()
                        .background(Color.red).foregroundColor(.white).cornerRadius(14)
                        .font(.title2.bold())
                }
            } else {
                Text(rec.queued > 0 ? "Ждут отправки: \(rec.queued)" : "Запись уйдёт в CRM к текущему вызову")
                    .foregroundColor(.secondary).multilineTextAlignment(.center)
                Button(action: { rec.start() }) {
                    Text("Записать").frame(maxWidth: .infinity).padding()
                        .background(Color.blue).foregroundColor(.white).cornerRadius(14)
                        .font(.title2.bold())
                }
            }

            if !rec.lastMsg.isEmpty {
                Text(rec.lastMsg).foregroundColor(.red).font(.subheadline)
            }

            Spacer()
            Button("Выйти", action: onLogout).foregroundColor(.secondary)
        }
        .padding(28)
        .onReceive(timer) { _ in if !rec.recording { rec.refreshQueue() } }
        .onAppear { rec.refreshQueue(); rec.flush() }
    }
}
