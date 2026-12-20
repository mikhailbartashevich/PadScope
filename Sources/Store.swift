import SwiftUI

enum SectionID: String, CaseIterable {
    case check, buttons, calibrate, profiles, info
    var title: String {
        switch self {
        case .check: L.check
        case .buttons: L.buttons
        case .info: L.info
        case .calibrate: L.calibrate
        case .profiles: L.profiles
        }
    }
    var symbol: String {
        switch self {
        case .check: "waveform.path.ecg"
        case .buttons: "gamecontroller"
        case .info: "info.circle"
        case .calibrate: "scope"
        case .profiles: "square.stack.3d.up"
        }
    }
}

@MainActor final class Session {
    nonisolated let port: Port
    var identity: Identity?
    var calibration: Calibration?
    var warning: String?
    var live = Live()
    var buttonTest = ButtonTest()
    var details: ControllerDetails?
    var readingDetails = false
    var powerSample: PowerSample?
    var nextPowerCheck = 0.0
    var nextCheckpoint = 0.0
    var observedAt: Date?
    var detailsDate: Date?
    var attemptedDetails = false
    var left = Sweep(), right = Sweep()
    var leftHistory = CenterHistory(), rightHistory = CenterHistory()
    var calibratedHere = false
    var lastTest: DriftTest?
    var temporary = false
    var active = false
    var firstTime = 0.0
    var count = 0, rate = 0
    init(_ p: Port) { port = p }

    func reading(for profile: Profile) -> ControllerReading? {
        guard let date = observedAt, identity?.key == profile.id else { return nil }
        return ControllerReading(
            owner: profile.id, date: date, live: live, rate: rate, left: left, right: right,
            leftHistory: leftHistory, rightHistory: rightHistory, lastTest: lastTest,
            buttonTest: buttonTest, calibration: calibration, calibratedHere: calibratedHere,
            temporary: temporary, threshold: profile.deadZone, firmwareDate: identity?.firmware,
            powerSample: powerSample, details: details.map(DeviceFacts.init), detailsDate: detailsDate)
    }
    func ingest(_ f: Live) {
        live = f
        left.add(f.a, f.l)
        right.add(f.b, f.r)
        leftHistory.observe(f.a)
        rightHistory.observe(f.b)
        if firstTime == 0 { firstTime = f.time }
        count += 1
        if f.time - firstTime >= 1 {
            rate = Int((Double(count) / (f.time - firstTime)).rounded())
            firstTime = f.time
            count = 0
        }
    }
}

@MainActor final class Store: ObservableObject {
    @Published var language = Language.current {
        didSet {
            Language.current = language
            message = nil
        }
    }
    @Published var profiles: [Profile] = []
    @Published var selected = "" {
        didSet { if selected != oldValue { resumeButtons() } }
    }
    @Published var section = SectionID.check {
        didSet { if section != oldValue { resumeButtons() } }
    }
    @Published var busy: String?
    @Published var message: String?
    @Published var error: String?
    @Published var guide: Guide?
    @Published var drift: DriftTest?
    @Published var usbIssue: String?
    @Published private(set) var write: WriteRequest?
    @Published private(set) var historyWarning: String?
    private var history = [String: ControllerReading]()
    var offline: Bool { session == nil && profile != nil }
    var displayed: ControllerReading? {
        guard let profile else { return nil }
        if let s = session { return s.active ? s.reading(for: profile) : nil }
        return history[profile.id]
    }
    func lastSeen(_ key: String) -> Date? { history[key]?.date }
    var library: Library
    private var sessions = [UInt64: Session]()
    private var timer: Timer?
    private var frameBuffer = [Frame](repeating: Frame(), count: 512)
    private var nextScan = 0.0
    private var nextDraw = 0.0
    private var lastDrawn = Live()
    private var lastRate = -1
    private var measurementsChanged = false
    private var writable = true
    // Serialize feature reports. A second request could consume the first response.
    private let queue = DispatchQueue(label: "PadScope.features", qos: .userInitiated)
    var profile: Profile? { profiles.first { $0.id == selected } }
    var session: Session? { find(selected) }
    var frozen: Bool { busy != nil || guide != nil || write != nil }
    var reading: Live? { session.flatMap { $0.active ? $0.live : nil } }
    var canEdit: Bool { session?.calibration != nil && reading != nil && !frozen && writable }
    var online: Int { sessions.values.filter { $0.identity != nil }.count }
    var dockFinish: Finish? {
        profiles.dockFinish(selected: selected) { find($0) != nil }
    }
    func find(_ key: String) -> Session? {
        let matches = sessions.values.filter { $0.identity?.key == key }
        return matches.count == 1 ? matches.first : nil
    }
    init(library: Library = Library()) {
        self.library = library
        do {
            profiles = try library.read()
            selected = profiles.first?.id ?? ""
            for p in profiles { history[p.id] = library.lastReading(p.id) }
        } catch {
            writable = false
            self.error = error.localizedDescription
        }
    }
    func start() {
        guard timer == nil else { return }
        guard beginUSB() == 0 else {
            usbIssue = L.usbUnavailable
            return
        }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
    func select(_ key: String) {
        guard !frozen else { return }
        selected = key
        drift = session?.lastTest
        message = nil
    }
    @discardableResult func update(_ body: (inout Profile) -> Void) -> Bool {
        guard let i = profiles.firstIndex(where: { $0.id == selected }), writable else { return false }
        var copy = profiles
        body(&copy[i])
        do {
            try library.write(copy)
            profiles = copy
            return true
        } catch {
            self.error = L.writeFileError + error.localizedDescription
            return false
        }
    }
    // A separate atomic file per controller keeps display data out of calibration backups.
    private func checkpoint(_ s: Session) {
        guard let key = s.identity?.key, find(key) === s,
            let profile = profiles.first(where: { $0.id == key }),
            var value = s.reading(for: profile)
        else { return }
        s.nextCheckpoint = ProcessInfo.processInfo.systemUptime + 20
        if let previous = history[key], value.details == nil {
            value.details = previous.details
            value.detailsDate = previous.detailsDate
        }
        history[key] = value
        do {
            try library.saveReading(value)
            if historyWarning != nil { historyWarning = nil }
        } catch {
            if historyWarning == nil {
                historyWarning = L.text(
                    "Could not save offline readings.", "Не удалось сохранить данные для офлайн-просмотра.")
            }
        }
    }

    // Include input already delivered between the last timer tick and disconnect or quit.
    // Finishing a session must never advance a calibration guide.
    private func finishReading(_ s: Session) {
        let n = Int(drainUSB(s.port.handle, &frameBuffer, 512))
        let checkingButtons = session === s && section == .buttons
        for i in 0..<n {
            ingest(Live(frameBuffer[i]), into: s, first: i == 0, checkingButtons: checkingButtons)
        }
        if n > 0 {
            s.observedAt = Date(
                timeIntervalSinceNow: -max(0, ProcessInfo.processInfo.systemUptime - s.live.time))
        }
        checkpoint(s)
    }

    func flushReadings() {
        for s in sessions.values { finishReading(s) }
    }
    func resetSweep() {
        session?.left = Sweep()
        session?.right = Sweep()
        session?.leftHistory = CenterHistory()
        session?.rightHistory = CenterHistory()
        session?.lastTest = nil
        drift = nil
        if let s = session { checkpoint(s) }
        objectWillChange.send()
    }

    private func resumeButtons() {
        guard section == .buttons, let s = session else { return }
        s.buttonTest.resume(held: s.live.pressed)
    }
    func resetButtons() {
        guard let s = session else { return }
        s.buttonTest = ButtonTest(held: s.live.pressed)
        checkpoint(s)
        objectWillChange.send()
    }
    func reviewButtons() {
        guard let s = session, s.active else { return }
        if s.buttonTest.review {
            s.buttonTest.retry()
        } else {
            s.buttonTest.confirmAttempts()
        }
        checkpoint(s)
        objectWillChange.send()
    }

    // Optional reports stay out of preflight and never invalidate a calibration.
    func refreshDetails() {
        guard section == .info, let s = session else { return }
        refreshDetails(s, powerOnly: false)
    }
    private func refreshDetails(_ s: Session, powerOnly: Bool) {
        guard !frozen, s.active, !s.readingDetails, let key = s.identity?.key, find(key) === s else { return }
        s.readingDetails = true
        s.attemptedDetails = true
        if !powerOnly { objectWillChange.send() }
        queue.async { [self] in
            let d = Device(io: s.port)
            let details = powerOnly ? nil : d.details()
            let power = d.powerSample()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.sessions[s.port.id] === s else { return }
                if let details, details.firmware != nil {
                    s.details = details
                    s.detailsDate = Date()
                }
                if power.millivolts != nil || power.thermistor != nil { s.powerSample = power }
                s.readingDetails = false
                s.nextPowerCheck = ProcessInfo.processInfo.systemUptime + 10
                self.checkpoint(s)
                self.objectWillChange.send()
            }
        }
    }

    private func scan() {
        var ids = [UInt64](repeating: 0, count: 32)
        let count = Int(scanUSB(&ids, 32))
        let visible = Set(ids.prefix(count))
        for id in Array(sessions.keys) where !visible.contains(id) {
            if let s = sessions[id] { finishReading(s) }
            if let s = sessions.removeValue(forKey: id), s.identity?.key == selected {
                if guide != nil { error = L.lost }
                guide = nil
                drift = nil
                message = nil
            }
            objectWillChange.send()
        }
        for id in visible.sorted() where sessions[id] == nil {
            guard let p = Port(id) else { continue }
            let s = Session(p)
            sessions[id] = s
            queue.async { [self] in
                let d = Device(io: p)
                let result = Result { try d.identity() }
                let finish = d.factoryFinish()
                let params = result.flatMap { info in Result { try d.inspect(info) } }
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.sessions[id] === s else { return }
                    switch result {
                    case .failure(let e): s.warning = e.localizedDescription
                    case .success(let info):
                        s.identity = info
                        switch params {
                        case .success(let c): s.calibration = c
                        case .failure(let e): s.warning = e.localizedDescription
                        }
                        self.register(s, info, finish)
                    }
                    self.objectWillChange.send()
                }
            }
        }
        let keys = sessions.values.compactMap { $0.identity?.key }
        let issue =
            Set(keys).count != keys.count
            ? L.duplicate : sessions.values.first { $0.identity == nil && $0.warning != nil }?.warning
        if issue != usbIssue { usbIssue = issue }
        if case .verifying(let deadline) = write?.phase, Date() >= deadline { write?.expire() }
    }
    private func register(_ s: Session, _ info: Identity, _ finish: Finish?) {
        if !profiles.contains(where: { $0.id == info.key }) {
            let i = profiles.count
            let p = Profile(id: info.key, suffix: info.suffix, name: "DualSense \(i+1)", color: i % 6)
            profiles.append(p)
        }
        if let i = profiles.firstIndex(where: { $0.id == info.key }) {
            if let finish { profiles[i].factoryFinish = finish }
            if profiles[i].snapshots.isEmpty, let c = s.calibration {
                profiles[i].save("", c, origin: .initial)
            }
        }
        if writable {
            do { try library.write(profiles) } catch { self.error = error.localizedDescription }
        }
        if let w = write, case .verifying = w.phase, w.key == info.key, find(info.key) === s {
            write?.verify(key: info.key, portID: s.port.id, values: s.calibration)
            if write?.phase == .saved {
                s.calibratedHere = w.calibrated
                s.temporary = false
            }
        }
        if !frozen && session == nil { select(info.key) }
    }
    private func ingest(_ frame: Live, into s: Session, first: Bool, checkingButtons: Bool) {
        if checkingButtons {
            if (!s.active && first) || frame.time - s.live.time > 0.12 {
                s.buttonTest.resume(held: frame.pressed)
            }
            if s.buttonTest.record(frame.pressed) { measurementsChanged = true }
        }
        s.ingest(frame)
    }

    private func tick() {
        let t = ProcessInfo.processInfo.systemUptime
        if t >= nextScan {
            scan()
            nextScan = t + 0.55
        }
        let chosen = session
        for s in sessions.values {
            let n = Int(drainUSB(s.port.handle, &frameBuffer, 512))
            let was = s.active
            let power = s.live.power
            let checkingButtons = chosen === s && section == .buttons
            let tracking = chosen === s && guide != nil && busy == nil
            var g = tracking ? guide : nil
            var test = chosen === s && drift?.complete == false ? drift : nil
            var ready = false
            for i in 0..<n {
                let f = Live(frameBuffer[i])
                ingest(f, into: s, first: i == 0, checkingButtons: checkingButtons)
                if chosen === s && (f.l > 0 || f.r > 0 || f.a.radius > 0.90 || f.b.radius > 0.90) {
                    measurementsChanged = true
                }
                if g != nil { ready = g?.add(f) == true }
                test?.add(f)
            }
            if n > 0 { s.observedAt = Date(timeIntervalSinceNow: -max(0, t - s.live.time)) }
            s.active = s.live.time > 0 && abs(t - s.live.time) < 0.75
            if was && !s.active && chosen === s && drift?.complete == false {
                drift = s.lastTest
                test = nil
            }
            if was != s.active || power != s.live.power { objectWillChange.send() }
            if let test, n > 0 {
                if test.complete {
                    s.leftHistory.finish(test.left)
                    s.rightHistory.finish(test.right)
                    s.lastTest = test
                    checkpoint(s)
                }
                drift = test
            }
            if let g, n > 0 {
                guide = g
                if ready && s.active && abs(t - s.live.time) < 0.08 { takeSample(s, g) }
            }
            if s.active && s.identity != nil {
                if !s.attemptedDetails {
                    refreshDetails(s, powerOnly: false)
                } else if chosen === s && section == .info && t >= s.nextPowerCheck {
                    refreshDetails(s, powerOnly: s.details != nil)
                }
                if t >= s.nextCheckpoint || power != s.live.power || !was { checkpoint(s) }
            }
        }
        if t >= nextDraw, let chosen, chosen.active,
            section == .info || measurementsChanged || !lastDrawn.matchesInput(chosen.live)
                || lastRate != chosen.rate
        {
            lastDrawn = chosen.live
            lastRate = chosen.rate
            measurementsChanged = false
            nextDraw = t + (section == .profiles ? 0.5 : section == .info ? 0.12 : 1.0 / 30)
            objectWillChange.send()
        }
    }
    private func run<T: Sendable>(
        _ s: Session, _ text: String, _ work: @escaping @Sendable (Device) throws -> T,
        finish: @escaping @MainActor (T) -> Void
    ) {
        guard busy == nil, session === s else { return }
        busy = text
        message = nil
        queue.async { [self] in
            let result = Result { try work(Device(io: s.port)) }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.busy = nil
                guard self.session === s else {
                    self.guide = nil
                    self.operationFailed(L.unplugged)
                    return
                }
                switch result {
                case .success(let x): finish(x)
                case .failure(let e):
                    self.guide = nil
                    s.calibration = nil
                    s.warning = L.tryRestart
                    self.operationFailed(e.localizedDescription)
                }
            }
        }
    }
    private func operationFailed(_ text: String) {
        if write?.phase.running == true { write?.fail(text) } else { error = text }
    }
    private func backup(_ c: Calibration, _ origin: Snapshot.Origin) -> Bool {
        if profile?.snapshots.contains(where: { $0.calibration == c }) == true {
            do {
                try library.write(profiles)
                return true
            } catch {
                self.error = L.writeFileError + error.localizedDescription
                return false
            }
        }
        return update { $0.save("", c, origin: origin) }
    }
    func startGuide() {
        guard canEdit, let s = session, let c = s.calibration, backup(c, .before) else { return }
        let key = selected
        drift = nil
        run(s, L.preparing) { d in
            try d.preflight(key, c)
            try d.center(.begin)
        } finish: { _ in
            self.guide = Guide()
        }
    }
    private func takeSample(_ s: Session, _ g: Guide) {
        run(s, L.sampling(g.step + 1)) { d -> Calibration? in
            guard ProcessInfo.processInfo.systemUptime - g.last < 0.12 else {
                throw Failure(L.interrupted)
            }
            try d.center(.sample)
            if g.step != 3 { return nil }
            usleep(480000)
            try d.center(.finish)
            usleep(150000)
            try d.locked()
            return try d.values()
        } finish: { c in
            if let c {
                self.guide = nil
                s.temporary = true
                s.calibratedHere = true
                s.calibration = c
                _ = self.backup(c, .after)
                self.message = L.testNow
                self.resetSweep()
            } else {
                self.guide = Guide(step: g.step + 1)
            }
        }
    }
    func restore(_ snap: Snapshot) {
        guard canEdit, let p = profile, p.permits(snap), let s = session, let c = s.calibration,
            backup(c, .beforeProfile)
        else { return }
        run(s, L.applying) { d in
            try d.apply(snap.calibration, key: p.id, expected: c)
        } finish: { _ in
            s.calibration = snap.calibration
            s.temporary = true
            s.calibratedHere = false
            self.resetSweep()
            self.message = L.applied(snap.displayName)
            self.section = .calibrate
        }
    }
    func requestWrite() {
        guard canEdit, let s = session, let p = profile, s.temporary, let c = s.calibration else { return }
        write = WriteRequest(
            key: selected, label: p.name + "  ·  " + p.suffix, portID: s.port.id,
            expected: c, calibrated: s.calibratedHere)
    }
    func closeWrite() {
        guard write?.phase.running != true else { return }
        write = nil
    }
    func confirmWrite() {
        guard var request = write, request.phase == .confirm else { return }
        let current = session
        let ready =
            current?.active == true && current?.temporary == true && guide == nil && busy == nil && writable
        let accepted = request.begin(
            key: selected, portID: current?.port.id, values: current?.calibration, ready: ready)
        write = request
        guard accepted, let s = current else { return }
        let key = request.key
        let values = request.expected
        guard backup(values, .deviceSave) else {
            write?.fail(error ?? L.badLibrary)
            error = nil
            return
        }
        run(s, L.writing) { d in
            try d.persist(key: key, expected: values)
        } finish: { _ in
            self.write?.written()
            self.queue.async { Device(io: s.port).reboot() }
        }
    }
    func restart() {
        guard busy == nil, write == nil, let s = session else { return }
        guide = nil
        s.calibration = nil
        s.temporary = false
        s.warning = L.restarting
        queue.async { Device(io: s.port).reboot() }
        objectWillChange.send()
    }
}
