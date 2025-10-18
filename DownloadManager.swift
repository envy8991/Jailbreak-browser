import Foundation
import UIKit
import UniformTypeIdentifiers

/// Manages file downloads and saving in a jailbroken environment.  Handles
/// creation of default download folders and displays a file picker when
/// necessary.
class DownloadManager {
    static let shared = DownloadManager()

    private init() {}

    // MARK: Folder Utilities

    /// Returns the URL of the “MyBrowser Downloads” folder in the user’s local
    /// Documents directory.  If the folder does not yet exist, it will be
    /// created.  Files saved here are visible in the Files app under
    /// “On My iPhone › MyBrowser › MyBrowser Downloads” when
    /// `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` are set
    /// in Info.plist.
    private func localDownloadsFolder() -> URL {
        let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let folder = docsURL.appendingPathComponent("MyBrowser Downloads", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }

    /// Returns the URL of the “MyBrowser Downloads” folder in iCloud Drive.
    /// Attempts to create the folder if it does not exist.  When iCloud is
    /// unavailable, this falls back to the local folder.
    private func iCloudDownloadsFolder() -> URL {
        guard let ubiqURL = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
            // iCloud not available or disabled; fall back to local
            return localDownloadsFolder()
        }
        let docsURL = ubiqURL.appendingPathComponent("Documents")
        let folder = docsURL.appendingPathComponent("MyBrowser Downloads", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }

    /// Returns the default downloads folder according to user settings.
    func defaultDownloadsFolder() -> URL {
        switch SettingsManager.shared.defaultDownloadLocation {
        case .local:
            return localDownloadsFolder()
        case .iCloud:
            return iCloudDownloadsFolder()
        }
    }

    /// Returns a unique file URL for saving a file in the given folder.
    /// If a file with the same name already exists, a numeric suffix is
    /// appended (e.g. `file.txt`, `file 1.txt`, `file 2.txt`).
    func uniqueURL(in folder: URL, forFilename filename: String) -> URL {
        var candidate = folder.appendingPathComponent(filename, isDirectory: false)
        let pathExt = candidate.pathExtension
        var baseName = candidate.deletingPathExtension().lastPathComponent
        var index = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let newName: String
            if pathExt.isEmpty {
                newName = "\(baseName) \(index)"
            } else {
                newName = "\(baseName) \(index).\(pathExt)"
            }
            candidate = folder.appendingPathComponent(newName, isDirectory: false)
            index += 1
        }
        return candidate
    }

    /// Prepares the destination URL for automatic downloads.  When
    /// `SettingsManager.shared.askWhereToSave` is false, use this method to
    /// determine the final save location for `suggestedFilename`.
    func prepareDestinationURL(for suggestedFilename: String) -> URL {
        let folder = defaultDownloadsFolder()
        return uniqueURL(in: folder, forFilename: suggestedFilename)
    }

    /// Returns a temporary URL for downloads when the user will be prompted
    /// afterwards.  Files are saved in the application’s caches directory.
    func temporaryDownloadURL(for filename: String) -> URL {
        let cachesURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return cachesURL.appendingPathComponent(UUID().uuidString + "_" + filename)
    }

    /// When a download completes, this method moves the file to the user’s
    /// chosen location if `askWhereToSave` is enabled, or to the default
    /// destination otherwise.  The completion handler is called with the
    /// final URL of the saved file, or `nil` if the operation was cancelled.
    func handleCompletedDownload(from tempURL: URL,
                                 suggestedFilename: String,
                                 in viewController: UIViewController,
                                 completion: @escaping (URL?) -> Void) {
        let settings = SettingsManager.shared
        if !settings.askWhereToSave {
            // Move to default destination
            let destURL = prepareDestinationURL(for: suggestedFilename)
            do {
                try FileManager.default.moveItem(at: tempURL, to: destURL)
                completion(destURL)
            } catch {
                print("Failed to move downloaded file: \(error)")
                completion(nil)
            }
            return
        }
        // Ask user for destination: present a document picker for exporting the file.
        // We must perform UI presentation on the main thread.
        DispatchQueue.main.async {
            let documentPicker: UIDocumentPickerViewController
            // Use forExporting to allow the user to rename the file and pick
            // any destination, including third-party providers.  The picker
            // will copy the file on completion.
            documentPicker = UIDocumentPickerViewController(forExporting: [tempURL], asCopy: true)
            documentPicker.directoryURL = self.defaultDownloadsFolder()
            let delegate = DocumentPickerDelegate(tempURL: tempURL, completion: completion)
            documentPicker.delegate = delegate
            // Store delegate strongly so it is retained until dismissal
            objc_setAssociatedObject(documentPicker, &DocumentPickerDelegate.associatedKey, delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            viewController.present(documentPicker, animated: true, completion: nil)
        }
    }

    // MARK: UIDocumentPickerDelegate helper

    /// A private delegate object to handle document picker callbacks.  It is
    /// associated with the UIDocumentPickerViewController at runtime so that
    /// it persists until the picker is dismissed.
    private class DocumentPickerDelegate: NSObject, UIDocumentPickerDelegate {
        static var associatedKey = 0
        let tempURL: URL
        let completion: (URL?) -> Void
        init(tempURL: URL, completion: @escaping (URL?) -> Void) {
            self.tempURL = tempURL
            self.completion = completion
        }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            // The picked URL is the location where the file was saved.  Remove the temp file.
            if let destURL = urls.first {
                try? FileManager.default.removeItem(at: tempURL)
                completion(destURL)
            } else {
                // Unknown case: treat as cancelled
                try? FileManager.default.removeItem(at: tempURL)
                completion(nil)
            }
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            // Remove temp file and call completion with nil
            try? FileManager.default.removeItem(at: tempURL)
            completion(nil)
        }
    }
}