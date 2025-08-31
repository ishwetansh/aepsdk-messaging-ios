/*
 Copyright 2025 Adobe. All rights reserved.
 This file is licensed to you under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License. You may obtain a copy
 of the License at http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software distributed under
 the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
 OF ANY KIND, either express or implied. See the License for the specific language
 governing permissions and limitations under the License.
 */

import Foundation
import UserNotifications
import AEPServices

/// Helper for processing rich media in push notifications (Notification Service Extension).
@objc(AEPMessagingRichMedia)
public final class MessagingRichMedia: NSObject {
    /// Session used for downloading media. Tests can override this.
    public static var session: URLSession = .shared

    /// Default key looked up in `userInfo` for media URL.
    public static let defaultMediaKey = "adb_media"

    /// Maximum allowed attachment size in bytes (guardrail).
    private static let maxAttachmentBytes: Int64 = 10 * 1024 * 1024 // 10 MB

    /// Processes the notification to attach rich media (if present) and invokes `completion`.
    /// - Parameters:
    ///   - request: Incoming notification request.
    ///   - content: Mutable content to modify.
    ///   - completion: Completion to deliver the modified content.
    @objc(processWithRequest:content:completion:)
    public class func process(request: UNNotificationRequest,
                              content: UNMutableNotificationContent,
                              completion: @escaping (UNNotificationContent) -> Void) {
        // No media -> return early
        guard let mediaString = content.userInfo[defaultMediaKey] as? String,
              let mediaURL = URL(string: mediaString) else {
            completion(content)
            return
        }

        // Only allow https
        guard mediaURL.scheme?.lowercased() == "https" else {
            Log.warning(label: MessagingConstants.LOG_TAG, "RichMedia: rejecting non-HTTPS URL: \(mediaURL.absoluteString)")
            completion(content)
            return
        }

        // Download media
        let task = session.downloadTask(with: mediaURL) { tmpURL, response, error in
            defer { completion(content) }

            if let error = error {
                Log.debug(label: MessagingConstants.LOG_TAG, "RichMedia: download failed: \(error.localizedDescription)")
                return
            }
            guard let tmpURL = tmpURL else {
                Log.debug(label: MessagingConstants.LOG_TAG, "RichMedia: no temp file after download")
                return
            }

            // Basic response validation
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                Log.debug(label: MessagingConstants.LOG_TAG, "RichMedia: HTTP status \(http.statusCode) for \(mediaURL.absoluteString)")
                return
            }

            // Determine extension from URL or MIME (iOS 12-compatible header access)
            let mimeHeader = headerValue(response, for: "Content-Type")?
                .lowercased()
                .split(separator: ";").first.map(String.init)
            let ext = inferExtension(from: mediaURL, mime: mimeHeader)

            // Move to file with extension
            let fm = FileManager.default
            let dst = fm.temporaryDirectory.appendingPathComponent("aep-rich-\(UUID().uuidString).\(ext)")
            do {
                if fm.fileExists(atPath: dst.path) {
                    try fm.removeItem(at: dst)
                }
                try fm.copyItem(at: tmpURL, to: dst)

                // Size guardrail
                if let size = try? fm.attributesOfItem(atPath: dst.path)[.size] as? NSNumber,
                   size.int64Value > maxAttachmentBytes {
                    Log.warning(label: MessagingConstants.LOG_TAG, "RichMedia: attachment too large (\(size.int64Value) bytes), skipping.")
                    try? fm.removeItem(at: dst)
                    return
                }

                if let attachment = try? UNNotificationAttachment(identifier: "aep-media", url: dst, options: nil) {
                    var atts = content.attachments
                    atts.append(attachment)
                    content.attachments = atts
                } else {
                    Log.debug(label: MessagingConstants.LOG_TAG, "RichMedia: failed to create UNNotificationAttachment")
                    try? fm.removeItem(at: dst)
                }
            } catch {
                Log.debug(label: MessagingConstants.LOG_TAG, "RichMedia: file handling error: \(error.localizedDescription)")
            }
        }
        task.resume()
    }

    // MARK: - Helpers

    /// Returns the value of a header from URLResponse using iOS 12-compatible API.
    private class func headerValue(_ response: URLResponse?, for name: String) -> String? {
        guard let http = response as? HTTPURLResponse else { return nil }
        let target = name.lowercased()
        for (key, value) in http.allHeaderFields {
            let keyString = String(describing: key).lowercased()
            if keyString == target {
                return String(describing: value)
            }
        }
        return nil
    }

    private class func inferExtension(from url: URL, mime: String?) -> String {
        let urlExt = (url.path as NSString).pathExtension.lowercased()
        if !urlExt.isEmpty { return urlExt }

        switch mime {
        case "image/png": return "png"
        case "image/gif": return "gif"
        case "image/jpeg", "image/jpg": return "jpg"
        case "video/mp4": return "mp4"
        case "audio/mpeg": return "mp3"
        default: return "jpg"
        }
    }
}


