import CoreServices
import Foundation

/// ディレクトリ配下のファイル変更を FSEvents で監視する。
/// ファイル単位の監視（kqueue）と違い、エディタのアトミック保存（別ファイルへの書き込み → 置換）にも追従する。
@MainActor
final class DirectoryWatcher {
    private let handler: @MainActor () -> Void
    private var stream: FSEventStreamRef?

    /// - Parameter latency: 連続した変更をまとめる待ち時間（秒）
    init(directory: URL, latency: TimeInterval = 0.3, handler: @escaping @MainActor () -> Void) {
        self.handler = handler
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            guard let info else { return }
            // ディスパッチキューに main を指定しているためメインスレッドで呼ばれる
            MainActor.assumeIsolated {
                Unmanaged<DirectoryWatcher>.fromOpaque(info).takeUnretainedValue().handler()
            }
        }
        stream = FSEventStreamCreate(
            nil, callback, &context, [directory.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        )
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    isolated deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}
