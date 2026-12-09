import Foundation
import SwiftUI

enum ModelState: Equatable {
    case notDownloaded
    case downloading(progress: Double)
    case extracting(progress: Double)
    case downloaded
}

/// Owns downloaded-model state: what's on disk, active model, download progress.
@MainActor
final class ModelStore: NSObject, ObservableObject {
    @Published var states: [String: ModelState] = [:]
    @Published var activeModelID: String? {
        didSet { UserDefaults.standard.set(activeModelID, forKey: "activeModelID") }
    }
    @Published var lastError: String?

    private var tasks: [String: URLSessionDownloadTask] = [:]
    private var resumeData: [String: Data] = [:]
    private var session: URLSession!

    /// Application Support/Models — survives app updates, excluded from iCloud backup.
    nonisolated static var modelsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Models", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    override init() {
        super.init()
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 300   // tolerate slow/stalled CDN for up to 5 min
        config.timeoutIntervalForResource = 60 * 60 * 6
        config.waitsForConnectivity = true       // pause instead of failing when network blips
        session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        // Seed states from disk (vision needs both files; image models need their extracted folder)
        for model in ModelCatalog.models {
            var complete: Bool
            if model.isArchive {
                complete = FileManager.default.fileExists(atPath: Self.extractedURL(for: model).path)
            } else {
                let main = Self.modelsDirectory.appendingPathComponent(model.filename)
                complete = FileManager.default.fileExists(atPath: main.path)
                if model.mmprojURL != nil {
                    let proj = Self.modelsDirectory.appendingPathComponent(model.mmprojFilename)
                    complete = complete && FileManager.default.fileExists(atPath: proj.path)
                }
            }
            states[model.id] = complete ? .downloaded : .notDownloaded
        }
        let saved = UserDefaults.standard.string(forKey: "activeModelID")
        if let saved, states[saved] == .downloaded {
            activeModelID = saved
        } else {
            activeModelID = ModelCatalog.models.first { $0.kind == .chat && states[$0.id] == .downloaded }?.id
        }
    }

    func localURL(for model: CatalogModel) -> URL {
        Self.modelsDirectory.appendingPathComponent(model.filename)
    }

    func mmprojURL(for model: CatalogModel) -> URL {
        Self.modelsDirectory.appendingPathComponent(model.mmprojFilename)
    }

    /// Folder an archive model lives in once extracted.
    nonisolated static func extractedURL(for model: CatalogModel) -> URL {
        modelsDirectory.appendingPathComponent(model.extractedFolderName, isDirectory: true)
    }

    func extractedURL(for model: CatalogModel) -> URL { Self.extractedURL(for: model) }

    var activeModel: CatalogModel? {
        guard let id = activeModelID else { return nil }
        return ModelCatalog.models.first { $0.id == id }
    }

    func download(_ model: CatalogModel) {
        guard tasks[model.id] == nil else { return }
        states[model.id] = .downloading(progress: 0)
        let task: URLSessionDownloadTask
        if let data = resumeData.removeValue(forKey: model.id) {
            // Continue a previously failed download from where it stopped
            task = session.downloadTask(withResumeData: data)
        } else {
            var request = URLRequest(url: model.url)
            request.setValue("OfflineAI-iOS", forHTTPHeaderField: "User-Agent")
            task = session.downloadTask(with: request)
        }
        task.taskDescription = model.id
        tasks[model.id] = task
        task.resume()
    }

    func cancelDownload(_ model: CatalogModel) {
        tasks[model.id]?.cancel()
        tasks[model.id] = nil
        states[model.id] = .notDownloaded
    }

    func delete(_ model: CatalogModel) {
        try? FileManager.default.removeItem(at: localURL(for: model))
        if model.mmprojURL != nil {
            try? FileManager.default.removeItem(at: mmprojURL(for: model))
        }
        if model.isArchive {
            try? FileManager.default.removeItem(at: extractedURL(for: model))
        }
        states[model.id] = .notDownloaded
        if activeModelID == model.id {
            activeModelID = ModelCatalog.models.first { $0.kind == .chat && states[$0.id] == .downloaded }?.id
        }
    }
}

extension ModelStore: URLSessionDownloadDelegate {
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        guard let desc = downloadTask.taskDescription else { return }
        let id = desc.hasSuffix("#mmproj") ? String(desc.dropLast("#mmproj".count)) : desc
        let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite
            : (ModelCatalog.models.first { $0.id == id }?.sizeBytes ?? 1)
        let progress = Double(totalBytesWritten) / Double(expected)
        Task { @MainActor in
            self.states[id] = .downloading(progress: min(progress, 1.0))
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        guard let desc = downloadTask.taskDescription else { return }
        let isMmproj = desc.hasSuffix("#mmproj")
        let id = isMmproj ? String(desc.dropLast("#mmproj".count)) : desc
        guard let model = ModelCatalog.models.first(where: { $0.id == id }) else { return }
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        let fm = FileManager.default
        let dest = Self.modelsDirectory.appendingPathComponent(isMmproj ? model.mmprojFilename : model.filename)

        // The temp file must be handled synchronously inside this callback.
        var moveError: String?
        if status == 200 {
            try? fm.removeItem(at: dest)
            do {
                try fm.moveItem(at: location, to: dest)
                // Exclude multi-GB model files from iCloud backup (App Review requirement)
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                var mutableDest = dest
                try? mutableDest.setResourceValues(values)
            } catch {
                moveError = error.localizedDescription
            }
        } else {
            moveError = "Server returned HTTP \(status)"
        }

        let finalError = moveError
        Task { @MainActor in
            self.tasks[id] = nil
            if let finalError {
                self.states[id] = .notDownloaded
                self.lastError = "\(model.name): \(finalError)"
                return
            }
            // An archive still has to be unpacked before the model is usable.
            if model.isArchive {
                self.states[id] = .extracting(progress: 0)
                let zipURL = dest
                let outURL = Self.extractedURL(for: model)
                Task.detached(priority: .userInitiated) {
                    do {
                        try? FileManager.default.removeItem(at: outURL)
                        try Unzip.extract(zipURL, to: outURL) { p in
                            Task { @MainActor in self.states[id] = .extracting(progress: p) }
                        }
                        try? FileManager.default.removeItem(at: zipURL)  // reclaim the space
                        var values = URLResourceValues()
                        values.isExcludedFromBackup = true
                        var mutableOut = outURL
                        try? mutableOut.setResourceValues(values)
                        await MainActor.run { self.states[id] = .downloaded }
                    } catch {
                        try? FileManager.default.removeItem(at: outURL)
                        try? FileManager.default.removeItem(at: zipURL)
                        await MainActor.run {
                            self.states[id] = .notDownloaded
                            self.lastError = "\(model.name): \(error.localizedDescription)"
                        }
                    }
                }
                return
            }

            // A vision model is complete only once its projector file is here too.
            if !isMmproj, let projRemote = model.mmprojURL,
               !fm.fileExists(atPath: self.mmprojURL(for: model).path) {
                self.states[id] = .downloading(progress: 0)
                var request = URLRequest(url: projRemote)
                request.setValue("NomadAI-iOS", forHTTPHeaderField: "User-Agent")
                let task = self.session.downloadTask(with: request)
                task.taskDescription = "\(id)#mmproj"
                self.tasks[id] = task
                task.resume()
                return
            }
            self.states[id] = .downloaded
            if self.activeModelID == nil, model.kind == .chat { self.activeModelID = id }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                didCompleteWithError error: Error?) {
        guard let error, (error as NSError).code != NSURLErrorCancelled,
              let desc = task.taskDescription else { return }
        let id = desc.hasSuffix("#mmproj") ? String(desc.dropLast("#mmproj".count)) : desc
        let nsError = error as NSError
        let resume = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        let message = error.localizedDescription
        Task { @MainActor in
            self.tasks[id] = nil
            if let resume { self.resumeData[id] = resume }
            if case .downloading = self.states[id] ?? .notDownloaded {
                self.states[id] = .notDownloaded
                self.lastError = resume != nil
                    ? "\(message) — tap download again to resume where it left off."
                    : message
            }
        }
    }
}
