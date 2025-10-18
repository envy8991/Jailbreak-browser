import UIKit
import WebKit

/// A simple browser view controller that embeds a `WKWebView` and provides
/// navigation controls, an address bar, and download handling.  This is a
/// proof-of-concept for a jailbreak-enabled browser with a custom download
/// manager.
class BrowserViewController: UIViewController, UITextFieldDelegate {

    // MARK: UI Elements
    private var webView: WKWebView!
    private let addressField = UITextField()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private var backButton: UIBarButtonItem!
    private var forwardButton: UIBarButtonItem!
    private var reloadButton: UIBarButtonItem!
    private var mediaButton: UIBarButtonItem!

    // Track downloads that are waiting for a save location
    private var pendingDownloads: [WKDownload: (tempURL: URL, filename: String)] = [:]

    // MARK: View Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setupWebView()
        setupAddressBar()
        setupToolbar()
        setupObservers()
    }

    // MARK: Setup
    private func setupWebView() {
        let config = WKWebViewConfiguration()
        // Important: for downloads, we need to set the `defaultWebpagePreferences`
        // or other properties if customizing.  For now, defaults suffice.
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        if #available(iOS 14.0, *) {
            webView.configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        }
        // Enable back/forward gestures like Safari
        webView.allowsBackForwardNavigationGestures = true
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 44),
            webView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        self.webView = webView
    }

    private func setupAddressBar() {
        // Configure the text field used as an address bar
        addressField.placeholder = "Enter URL or search term"
        addressField.borderStyle = .roundedRect
        addressField.returnKeyType = .go
        addressField.autocapitalizationType = .none
        addressField.autocorrectionType = .no
        addressField.clearButtonMode = .whileEditing
        addressField.delegate = self
        addressField.translatesAutoresizingMaskIntoConstraints = false
        // Add as a subview of the navigation bar's title view container
        let container = UIView()
        container.addSubview(addressField)
        NSLayoutConstraint.activate([
            addressField.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            addressField.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            addressField.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            addressField.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4)
        ])
        navigationItem.titleView = container
        // Adjust container width to fill navigation bar minus buttons
    }

    private func setupToolbar() {
        // Use toolbar for navigation buttons
        backButton = UIBarButtonItem(image: UIImage(systemName: "chevron.backward"), style: .plain, target: self, action: #selector(goBack))
        forwardButton = UIBarButtonItem(image: UIImage(systemName: "chevron.forward"), style: .plain, target: self, action: #selector(goForward))
        reloadButton = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(reload))
        // Button to trigger media downloads
        mediaButton = UIBarButtonItem(image: UIImage(systemName: "arrow.down.to.line"), style: .plain, target: self, action: #selector(downloadMediaButtonTapped))
        mediaButton.accessibilityLabel = "Download Media"
        let flex = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        // Arrange toolbar items with flexible spaces.  The media button appears at the end.
        toolbarItems = [backButton, flex, forwardButton, flex, reloadButton, flex, mediaButton]
        navigationController?.isToolbarHidden = false
        updateNavButtons()
        // Add progress view below navigation bar but above the web view
        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.isHidden = true
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])
    }

    private func setupObservers() {
        // Observe estimated progress to update progress bar
        webView.addObserver(self, forKeyPath: "estimatedProgress", options: .new, context: nil)
        webView.addObserver(self, forKeyPath: "title", options: .new, context: nil)
    }

    deinit {
        webView.removeObserver(self, forKeyPath: "estimatedProgress")
        webView.removeObserver(self, forKeyPath: "title")
    }

    // MARK: Actions
    @objc private func goBack() {
        webView.goBack()
    }

    @objc private func goForward() {
        webView.goForward()
    }

    @objc private func reload() {
        if webView.url != nil {
            webView.reload()
        } else {
            // If no page loaded, treat reload as go action for the address bar
            _ = textFieldShouldReturn(addressField)
        }
    }

    // MARK: Helper Functions
    private func updateNavButtons() {
        backButton.isEnabled = webView.canGoBack
        forwardButton.isEnabled = webView.canGoForward
    }

    private func loadAddress(_ text: String) {
        // Trim whitespace
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        // Attempt to form a URL.  If the text lacks a scheme and a dot, treat as search.
        var url: URL?
        if let schemeURL = URL(string: trimmed), schemeURL.scheme != nil {
            url = schemeURL
        } else if trimmed.contains(".") {
            url = URL(string: "https://\(trimmed)")
        } else {
            // Treat as search query; encode query for URL
            let allowed = CharacterSet.urlQueryAllowed
            let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) ?? trimmed
            url = URL(string: "https://www.google.com/search?q=\(encodedQuery)")
        }
        guard let finalURL = url else { return }
        addressField.resignFirstResponder()
        webView.load(URLRequest(url: finalURL))
    }

    // MARK: KVO
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "estimatedProgress" {
            progressView.progress = Float(webView.estimatedProgress)
            progressView.isHidden = webView.estimatedProgress >= 1.0
        } else if keyPath == "title" {
            // Optionally update title or address bar placeholder
            addressField.text = webView.url?.absoluteString
        }
    }
}

// MARK: UITextFieldDelegate
extension BrowserViewController {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let text = textField.text {
            loadAddress(text)
        }
        return true
    }
}

// MARK: WKNavigationDelegate & WKDownloadDelegate
extension BrowserViewController: WKNavigationDelegate, WKDownloadDelegate {
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        updateNavButtons()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        updateNavButtons()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        updateNavButtons()
    }

    // Decide whether to allow navigation or treat as download
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if #available(iOS 14.5, *) {
            // If the MIME type cannot be displayed, download it
            if !navigationResponse.canShowMIMEType {
                decisionHandler(.download)
                return
            }
        }
        decisionHandler(.allow)
    }

    // Called when a navigation becomes a download
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // Provide the destination for a download
    @available(iOS 14.5, *)
    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        // Determine whether to ask user or auto-save
        let settings = SettingsManager.shared
        if settings.askWhereToSave {
            // Save temporarily and prompt afterwards
            let tempURL = DownloadManager.shared.temporaryDownloadURL(for: suggestedFilename)
            pendingDownloads[download] = (tempURL, suggestedFilename)
            completionHandler(tempURL)
        } else {
            let destURL = DownloadManager.shared.prepareDestinationURL(for: suggestedFilename)
            completionHandler(destURL)
        }
    }

    // Download finished
    @available(iOS 14.5, *)
    func downloadDidFinish(_ download: WKDownload) {
        guard SettingsManager.shared.askWhereToSave else {
            // Auto-saved downloads are already moved in decideDestinationUsing
            return
        }
        guard let (tempURL, filename) = pendingDownloads.removeValue(forKey: download) else {
            return
        }
        // Prompt the user to move the file
        DownloadManager.shared.handleCompletedDownload(from: tempURL, suggestedFilename: filename, in: self) { [weak self] finalURL in
            // Optionally show a message or update UI
            if let finalURL = finalURL {
                print("Download saved to: \(finalURL.path)")
            } else {
                print("Download was cancelled or failed")
            }
            self?.updateNavButtons()
        }
    }

    @available(iOS 14.5, *)
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        // Clean up temp file if necessary
        if let (tempURL, _) = pendingDownloads.removeValue(forKey: download) {
            try? FileManager.default.removeItem(at: tempURL)
        }
        print("Download failed: \(error.localizedDescription)")
    }
}

// MARK: Media Download Support
extension BrowserViewController {
    /// Action fired when the media download toolbar button is tapped.  This
    /// evaluates the current page's document for `<video>` and `<audio>`
    /// elements and presents options to download them.
    @objc private func downloadMediaButtonTapped() {
        fetchMediaSources { [weak self] sources in
            guard let self = self else { return }
            guard !sources.isEmpty else {
                let alert = UIAlertController(title: "No Media Found",
                                              message: "This page does not contain any downloadable video or audio sources.",
                                              preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
                return
            }
            // If only one source is found, prompt for confirmation then start download
            if sources.count == 1, let urlString = sources.first {
                self.confirmAndDownload(mediaURLString: urlString)
            } else {
                // Present an action sheet with all media sources
                let sheet = UIAlertController(title: "Download Media",
                                              message: "Select a media source to download",
                                              preferredStyle: .actionSheet)
                for urlString in sources {
                    // Display only the last path component to keep the list concise
                    let title = URL(string: urlString)?.lastPathComponent ?? urlString
                    sheet.addAction(UIAlertAction(title: title, style: .default) { _ in
                        self.confirmAndDownload(mediaURLString: urlString)
                    })
                }
                sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                // For iPad presentation: anchor to media button if possible
                if let pop = sheet.popoverPresentationController {
                    pop.barButtonItem = self.mediaButton
                }
                self.present(sheet, animated: true)
            }
        }
    }

    /// Presents a confirmation alert and begins downloading the selected media.
    private func confirmAndDownload(mediaURLString: String) {
        guard let url = URL(string: mediaURLString) else { return }
        let confirm = UIAlertController(title: "Download Media?",
                                        message: "Do you want to download \(url.lastPathComponent)?",
                                        preferredStyle: .alert)
        confirm.addAction(UIAlertAction(title: "Download", style: .default) { _ in
            self.startMediaDownload(from: url)
        })
        confirm.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(confirm, animated: true)
    }

    /// Evaluates JavaScript in the current page to gather all video and audio
    /// source URLs.  Only HTTP and HTTPS URLs are returned.  Duplicate URLs
    /// are filtered out.
    private func fetchMediaSources(completion: @escaping ([String]) -> Void) {
        let js = "(() => {\n" +
            "    const result = [];\n" +
            "    function extractFrom(elem) {\n" +
            "        if (elem.currentSrc) { result.push(elem.currentSrc); }\n" +
            "        const sources = elem.getElementsByTagName('source');\n" +
            "        for (let i = 0; i < sources.length; i++) {\n" +
            "            if (sources[i].src) { result.push(sources[i].src); }\n" +
            "        }\n" +
            "    }\n" +
            "    const videos = document.getElementsByTagName('video');\n" +
            "    for (let i = 0; i < videos.length; i++) { extractFrom(videos[i]); }\n" +
            "    const audios = document.getElementsByTagName('audio');\n" +
            "    for (let i = 0; i < audios.length; i++) { extractFrom(audios[i]); }\n" +
            "    return result;\n" +
            "})()"
        webView.evaluateJavaScript(js) { result, error in
            var urls: [String] = []
            if let arr = result as? [Any] {
                for case let s as String in arr {
                    urls.append(s)
                }
            }
            // Filter duplicates and keep only http/https schemes
            let filtered = Array(Set(urls)).filter { $0.hasPrefix("http://") || $0.hasPrefix("https://") }
            completion(filtered)
        }
    }

    /// Starts downloading media from the given URL.  If the URL points to an
    /// M3U8 playlist, a simple download of the text file occurs; there is
    /// currently no support for HLS downloads in this demo.  The downloaded
    /// file is passed to the `DownloadManager` for final handling.
    private func startMediaDownload(from url: URL) {
        // Determine a suggested filename based on the URL
        let suggestedFilename = url.lastPathComponent.isEmpty ? "media" : url.lastPathComponent
        let task = URLSession.shared.downloadTask(with: url) { [weak self] tempURL, response, error in
            guard let self = self else { return }
            if let error = error {
                print("Media download error: \(error)")
                return
            }
            guard let tempURL = tempURL else {
                print("Media download failed with no temporary file")
                return
            }
            // Dispatch to main thread to call handleCompletedDownload
            DispatchQueue.main.async {
                DownloadManager.shared.handleCompletedDownload(from: tempURL, suggestedFilename: suggestedFilename, in: self) { finalURL in
                    if let finalURL = finalURL {
                        print("Media saved to: \(finalURL.path)")
                    }
                }
            }
        }
        task.resume()
    }
}