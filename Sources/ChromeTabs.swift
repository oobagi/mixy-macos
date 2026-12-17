import Foundation
import Darwin

struct ChromeTab: Codable, Identifiable {
    let id: Int
    let title: String
    var level: Double
}

@MainActor
final class ChromeTabs: ObservableObject {
    @Published private(set) var tabs: [ChromeTab] = []
    private var listener: DispatchSourceRead?
    private var peer: FileHandle?
    private var buffer = Data()

    init() {
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Mixy")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
        } catch { NSLog("Mixy folder error %@", error.localizedDescription); return }
        let path = folder.appendingPathComponent("control.sock").path
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        guard path.utf8.count < MemoryLayout.size(ofValue: addr.sun_path) else { return }
        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: path.utf8) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        unlink(path)
        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard result == 0, listen(fd, 2) == 0 else { close(fd); return }
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        source.setEventHandler { [weak self] in
            let client = accept(fd, nil, nil)
            guard client >= 0 else { return }
            var yes: Int32 = 1
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout.size(ofValue: yes)))
            self?.attach(FileHandle(fileDescriptor: client, closeOnDealloc: true))
        }
        source.setCancelHandler { close(fd) }
        listener = source
        source.resume()
    }

    private func attach(_ file: FileHandle?) {
        peer?.readabilityHandler = nil
        peer = file
        tabs = []
        buffer = Data()
        file?.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            DispatchQueue.main.async { [weak self] in
                guard let self, self.peer === handle else { return }
                self.receive(data)
            }
        }
    }

    private func receive(_ data: Data) {
        guard !data.isEmpty else { attach(nil); return }
        buffer.append(data)
        while buffer.count >= 4 {
            let count = Int(buffer.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
            guard count <= 65536 else { attach(nil); return }
            guard buffer.count >= count + 4 else { return }
            let payload = buffer.dropFirst(4).prefix(count)
            guard let incoming = try? JSONDecoder().decode([ChromeTab].self, from: payload),
                  Set(incoming.map(\.id)).count == incoming.count,
                  incoming.allSatisfy({ (0...1).contains($0.level) }) else { attach(nil); return }
            tabs = incoming
            buffer.removeFirst(count + 4)
        }
    }

    func set(_ id: Int, _ level: Double) {
        guard let index = tabs.firstIndex(where: { $0.id == id }), let peer else { return }
        tabs[index].level = level
        do {
            let json = try JSONSerialization.data(withJSONObject: ["id": id, "level": level])
            var length = UInt32(json.count).littleEndian
            var message = withUnsafeBytes(of: &length) { Data($0) }
            message.append(json)
            try peer.write(contentsOf: message)
        } catch { attach(nil) }
    }
}
